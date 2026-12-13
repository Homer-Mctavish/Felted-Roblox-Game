-- DealerNPC: the physical dealer character at each casino table station.
-- Server-only edge module (Instances live here; pose DATA lives in
-- DealerAnims so it stays headlessly testable).
--
-- What it does at start():
--   * builds the station model workspace.Casino.<tableId> with a Seat part
--     (the contract CasinoServer's proximity prompts bind to),
--   * possesses a map rig (R6) configured per table — clones it, strips
--     scripts, anchors it behind the table facing the seat,
--   * registers every DealerAnims clip via KeyframeSequenceProvider and
--     preloads the tracks on the rig's Animator, then loops the idle.
--
-- Cosmetic-only by design (cosmetics can never break gameplay): every play
-- path fails inert — missing rig, missing clip, unknown table all no-op
-- with a single warn. Card game logic (TableSession/DealerAI) is untouched.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

local CasinoData = require(ReplicatedStorage.Modules.CasinoData)
local DealerAnims = require(script.Parent.DealerAnims)

local DealerNPC = {}

-- ============================================================================
-- POSE DATA → KEYFRAMESEQUENCE (R6 flavor of anims/build.lua)
-- ============================================================================
-- The pose tree mirrors the Motor6D tree (HRP -> Torso -> limbs). Joints a
-- clip never keys get NO pose — an identity pose would pin them (build.lua
-- lesson). Ancestors of keyed joints stay as Weight-0 identity containers.

local R6_TREE = {
	{ "Torso", "HumanoidRootPart" },
	{ "Head", "Torso" },
	{ "Left Arm", "Torso" },
	{ "Right Arm", "Torso" },
	{ "Left Leg", "Torso" },
	{ "Right Leg", "Torso" },
}

local PARENT = {}
for _, pair in ipairs(R6_TREE) do
	PARENT[pair[1]] = pair[2]
end

local function poseCFrame(d)
	local cf = CFrame.new()
	if d.r then
		cf = CFrame.Angles(0, 0, math.rad(d.r[3]))
			* CFrame.Angles(0, math.rad(d.r[2]), 0)
			* CFrame.Angles(math.rad(d.r[1]), 0, 0)
	end
	if d.p then
		cf = CFrame.new(d.p[1], d.p[2], d.p[3]) * cf
	end
	return cf
end

local function buildSequence(clipName, meta)
	local seq = Instance.new("KeyframeSequence")
	seq.Name = "Dealer_" .. clipName
	seq.Priority = Enum.AnimationPriority[meta.Priority]
	seq.Loop = meta.Loop

	for i, k in ipairs(meta.Keyframes) do
		local kf = Instance.new("Keyframe")
		kf.Name, kf.Time = "KF" .. tostring(i), k.t

		local poses = {}
		local root = Instance.new("Pose")
		root.Name, root.CFrame = "HumanoidRootPart", CFrame.new()
		poses.HumanoidRootPart = root

		for _, pair in ipairs(R6_TREE) do
			local p = Instance.new("Pose")
			p.Name = pair[1]
			local keyed = k.poses[pair[1]]
			if not keyed then
				p.Weight = 0
			end
			p.CFrame = poseCFrame(keyed or {})
			p.EasingStyle = Enum.PoseEasingStyle[k.s or "Cubic"]
			p.EasingDirection = Enum.PoseEasingDirection[k.d or "InOut"]
			poses[pair[1]] = p
		end

		-- Keep keyed joints plus their ancestors; the Torso trunk always
		-- stays so limbs have something to hang from.
		local keep = { Torso = true }
		for _, pair in ipairs(R6_TREE) do
			if k.poses[pair[1]] then
				local j = pair[1]
				while j and j ~= "HumanoidRootPart" do
					keep[j] = true
					j = PARENT[j]
				end
			end
		end
		for _, pair in ipairs(R6_TREE) do
			if keep[pair[1]] then
				poses[pair[1]].Parent = poses[pair[2]]
			else
				poses[pair[1]]:Destroy()
			end
		end

		root.Parent = kf
		kf.Parent = seq
	end
	return seq
end

-- ============================================================================
-- RIG POSSESSION + STATION
-- ============================================================================

local dealers = {} -- [tableId] = { rig, animator, tracks, action }
local started = false

local function resolvePath(path)
	local node = game
	for seg in string.gmatch(path, "[^%.]+") do
		node = node:FindFirstChild(seg)
		if not node then
			return nil
		end
	end
	return node
end

local function ensureStationModel(tableId)
	local folder = workspace:FindFirstChild("Casino")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Casino"
		folder.Parent = workspace
	end
	local old = folder:FindFirstChild(tableId)
	if old then
		old:Destroy() -- idempotent rebuild of OUR station only
	end
	local model = Instance.new("Model")
	model.Name = tableId
	model.Parent = folder
	return model
end

local function findAttachPart(attach)
	if not attach or not attach.Path then
		return nil
	end
	local parent = resolvePath(attach.Path)
	if not parent then
		return nil
	end
	local matches = {}
	for _, child in ipairs(parent:GetChildren()) do
		if child.Name == (attach.Child or "") and child:IsA("BasePart") then
			table.insert(matches, child)
		end
	end
	return matches[attach.Index or 1]
end

local function possessRig(rigCandidates, dealerName)
	local source
	for _, path in ipairs(rigCandidates or {}) do
		source = resolvePath(path)
		if source then
			break
		end
	end
	if not source then
		return nil
	end

	local rig = source:Clone()
	rig.Name = dealerName or "Dealer"

	-- Strip anything scriptable: an NPC is dumb geometry + an Animator.
	for _, d in ipairs(rig:GetDescendants()) do
		if d:IsA("BaseScript") then
			d:Destroy()
		end
	end

	local humanoid = rig:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.MaxHealth, humanoid.Health = 100, 100
	end

	local animator
	if humanoid then
		animator = humanoid:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = humanoid
		end
	else
		animator = rig:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = rig
		end
	end

	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.Anchored = true -- static NPC; the whole assembly freezes with it
	end

	return rig, animator
end

local function loadTracks(animator)
	local tracks = {}
	for clipName, meta in pairs(DealerAnims.Clips) do
		local ok, trackOrErr, anim, seq = pcall(function()
			local s = buildSequence(clipName, meta)
			local a = Instance.new("Animation")
			a.Name = "DealerAnim_" .. clipName
			-- BARE id: hash:// and rbxasset:// forms both fail (build.lua lesson)
			a.AnimationId = KeyframeSequenceProvider:RegisterKeyframeSequence(s)
			local t = animator:LoadAnimation(a)
			return t, a, s
		end)
		if ok and trackOrErr then
			tracks[clipName] = { track = trackOrErr, anim = anim, seq = seq }
		else
			warn(("[DealerNPC] clip '%s' failed to register: %s"):format(clipName, tostring(trackOrErr)))
		end
	end
	return tracks
end

local function buildStation(tableId, cfg)
	local info = CasinoData[tableId]
	if not info then
		warn(("[DealerNPC] station for unknown table '%s'"):format(tostring(tableId)))
		return
	end

	local base = findAttachPart(cfg.Attach)
	if not base then
		warn(("[DealerNPC] no attach part for '%s' — station skipped"):format(tableId))
		return
	end

	local model = ensureStationModel(tableId)

	-- Seat: the CasinoServer prompt contract (a marker, not a weld — the
	-- player plays standing; physical sitting can come later).
	local seat = Instance.new("Part")
	seat.Name = "Seat"
	seat.Size = Vector3.new(cfg.SeatSize[1], cfg.SeatSize[2], cfg.SeatSize[3])
	seat.CFrame = base.CFrame * CFrame.new(cfg.SeatOffset[1], cfg.SeatOffset[2], cfg.SeatOffset[3])
	seat.Anchored = true
	seat.Material = Enum.Material.Fabric
	seat.Color = Color3.fromRGB(96, 32, 32)
	seat.Parent = model

	-- Dealer rig, anchored behind the table, facing the seat.
	local rig, animator = possessRig(CasinoData.Dealer.RigCandidates, info.DealerName)
	if not rig then
		warn(("[DealerNPC] no rig candidate for '%s' — table is playable, dealer is absent"):format(tableId))
		return
	end
	local dealerPos = base.CFrame * CFrame.new(cfg.DealerOffset[1], cfg.DealerOffset[2], cfg.DealerOffset[3])
	local seatPos = seat.Position
	local desired = CFrame.lookAt(dealerPos.Position, Vector3.new(seatPos.X, dealerPos.Position.Y, seatPos.Z))
	-- A map rig's pivot and HRP orientations can differ (Gamble Gary's do);
	-- land the HRP exactly on `desired` so facing is measured from the part
	-- the player actually sees rotate.
	local hrp = rig:FindFirstChild("HumanoidRootPart")
	if hrp then
		local rel = hrp.CFrame:ToObjectSpace(rig:GetPivot())
		rig:PivotTo(desired * rel)
	else
		rig:PivotTo(desired)
	end
	rig.Parent = model

	local tracks = loadTracks(animator)
	local idle = tracks.DealerIdle
	if idle then
		idle.track.Looped = true
		idle.track:Play(0.3)
	end

	dealers[tableId] = {
		rig = rig,
		animator = animator,
		tracks = tracks,
		action = nil,
	}
end

-- ============================================================================
-- PUBLIC API
-- ============================================================================

-- Idempotent. Call once from CasinoServer (or Boot) before prompts wire.
function DealerNPC.start()
	if started then
		return
	end
	started = true

	local cfg = CasinoData.Dealer
	if not cfg then
		warn("[DealerNPC] CasinoData.Dealer section missing — no dealers")
		return
	end
	for tableId, stationCfg in pairs(cfg.Stations or {}) do
		local ok, err = pcall(buildStation, tableId, stationCfg)
		if not ok then
			warn(("[DealerNPC] station '%s' failed: %s"):format(tostring(tableId), tostring(err)))
		end
	end
end

-- Play a clip on a table's dealer. Fails inert (returns false) when the
-- table has no dealer or the clip is unknown — never throws into gameplay.
function DealerNPC.play(tableId, clipName)
	local dealer = dealers[tableId]
	if not dealer then
		return false
	end
	local entry = dealer.tracks[clipName]
	if not entry then
		warn(("[DealerNPC] unknown clip '%s' for '%s'"):format(tostring(clipName), tostring(tableId)))
		return false
	end

	if clipName == "DealerIdle" then
		entry.track.Looped = true
		entry.track:Play(0.3)
		return true
	end

	-- One action track at a time so overlapping gestures don't blend mud;
	-- the idle keeps running underneath at lower priority.
	if dealer.action and dealer.action ~= entry.track and dealer.action.IsPlaying then
		dealer.action:Stop(CasinoData.Dealer.Timing.ActionFade)
	end
	dealer.action = entry.track
	entry.track:Play(CasinoData.Dealer.Timing.TellFade)
	return true
end

-- Edit-mode/verification helper: per-table clip load report.
function DealerNPC.debugStatus()
	local out = {}
	for tableId, d in pairs(dealers) do
		local clips = {}
		for name, entry in pairs(d.tracks) do
			clips[name] = ("%.2fs"):format(entry.track.Length)
		end
		out[tableId] = { rig = d.rig.Name, clips = clips }
	end
	return out
end

return DealerNPC
