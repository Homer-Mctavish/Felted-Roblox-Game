-- DealerAnims: R6 keyframe pose data for the casino dealer NPC.
--
-- PURE DATA — no Roblox services, no Instances. Validated headlessly by
-- tests/DealerAnims.spec.luau; the KeyframeSequence builder lives in
-- DealerNPC (the Instance edge).
--
-- Schema (same conventions as anims/build.lua, R6 flavor):
--   Keyframes = { { t = seconds, s = easing style, d = easing direction,
--                   poses = { ["Right Arm"] = { r = {x,y,z} degrees, p = {x,y,z} studs } } } }
--   * r is applied Z * Y * X (see build.lua's CFrame.Angles order).
--   * Pose names are R6 limbs: Torso, Head, Left/Right Arm, Left/Right Leg.
--   * Unkeyed joints get NO pose (they stay free — see build.lua's
--     keep-only-keyed rule: an identity pose would pin the joint).
--   * Arms: X negative swings the arm forward; Z positive swings the
--     character's RIGHT arm outward (mirror for the left).
--
-- Clips are registered at runtime via KeyframeSequenceProvider and played
-- server-side on the dealer's Animator (replicates to all clients), so no
-- animation asset ids are needed anywhere.

local R6_LIMBS = {
	"Torso",
	"Head",
	"Left Arm",
	"Right Arm",
	"Left Leg",
	"Right Leg",
}

local DealerAnims = {}

DealerAnims.R6Limbs = R6_LIMBS

-- Game events → clip names, keyed by the PLAYER's hand result (the server
-- only knows player-perspective results). CasinoServer maps session events
-- through this table; unknown clip names fail inert (cosmetics never break
-- gameplay).
DealerAnims.Events = {
	Deal = "DealerDeal",
	PlayerWon = "DealerLoss", -- player took the hand → dealer deflates
	PlayerLost = "DealerWin", -- house took the hand → dealer smug
	PlayerTied = "PlantFeet",
}

-- The resting dealer stance every clip starts and ends at. Kept as data so
-- idle, tells, and reactions share one posture (no popping between clips).
local function stance(armX, armZ, headY)
	return {
		["Torso"] = { r = { 0, 0, 0 } },
		["Head"] = { r = { 0, headY or 6, 0 } },
		["Left Arm"] = { r = { -armX, 0, -(armZ or 8) } },
		["Right Arm"] = { r = { -armX, 0, armZ or 8 } },
	}
end

local STANCE = stance(36, 8, 6)

DealerAnims.Clips = {

	-- -----------------------------------------------------------------------
	-- Idle: looped dealer rest. Weight shifts, a small head turn, a breath.
	-- -----------------------------------------------------------------------
	DealerIdle = {
		Priority = "Idle",
		Loop = true,
		Keyframes = {
			{
				t = 0,
				s = "Cubic",
				d = "InOut",
				poses = STANCE,
			},
			{
				t = 1.6,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 0, 3, 0 }, p = { 0, -0.05, 0 } },
					["Head"] = { r = { -2, -7, 0 } },
					["Left Arm"] = { r = { -33, 0, -6 } },
					["Right Arm"] = { r = { -33, 0, 6 } },
				},
			},
			{
				t = 3.2,
				s = "Cubic",
				d = "InOut",
				poses = STANCE,
			},
		},
	},

	-- -----------------------------------------------------------------------
	-- Deal: gather the cards center, sweep the right arm out across the
	-- felt, recover. Played when a hand starts.
	-- -----------------------------------------------------------------------
	DealerDeal = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{ t = 0, s = "Cubic", d = "Out", poses = STANCE },
			{
				t = 0.2,
				s = "Cubic",
				d = "In",
				poses = {
					["Torso"] = { r = { 0, -8, 0 } },
					["Head"] = { r = { 0, -4, 0 } },
					["Left Arm"] = { r = { -52, 0, -10 } },
					["Right Arm"] = { r = { -52, 0, 10 } },
				},
			},
			{
				t = 0.5,
				s = "Cubic",
				d = "Out",
				poses = {
					["Torso"] = { r = { 0, 14, 0 } },
					["Head"] = { r = { 0, -8, 0 } },
					["Left Arm"] = { r = { -40, 0, -8 } },
					["Right Arm"] = { r = { -88, 10, 6 } },
				},
			},
			{
				t = 0.8,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 0, 8, 0 } },
					["Head"] = { r = { 0, -2, 0 } },
					["Left Arm"] = { r = { -38, 0, -8 } },
					["Right Arm"] = { r = { -70, 0, 4 } },
				},
			},
			{ t = 1.15, s = "Cubic", d = "InOut", poses = STANCE },
		},
	},

	-- -----------------------------------------------------------------------
	-- Tells (Grinder set). Short, readable upper-body gestures. Tells are
	-- the counter-play surface: what the player learns to read.
	-- -----------------------------------------------------------------------

	-- TapFelt: the classic double card-knock. Canonical Attack tell.
	TapFelt = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{
				t = 0,
				s = "Linear",
				d = "Out",
				poses = {
					["Torso"] = { r = { 0, 0, 0 } },
					["Right Arm"] = { r = { -58, 0, 8 } },
				},
			},
			{ t = 0.14, s = "Linear", d = "Out", poses = { ["Right Arm"] = { r = { -76, 0, 6 } } } },
			{ t = 0.28, s = "Linear", d = "Out", poses = { ["Right Arm"] = { r = { -60, 0, 8 } } } },
			{ t = 0.42, s = "Linear", d = "Out", poses = { ["Right Arm"] = { r = { -76, 0, 6 } } } },
			{
				t = 0.75,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 0, 0, 0 } },
					["Right Arm"] = { r = { -58, 0, 8 } },
				},
			},
		},
	},

	-- WindUp: torso twists right, right arm cocks back. HeavyAttack tell.
	WindUp = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{ t = 0, s = "Cubic", d = "Out", poses = STANCE },
			{
				t = 0.35,
				s = "Cubic",
				d = "In",
				poses = {
					["Torso"] = { r = { 0, -16, 0 }, p = { 0, -0.08, 0 } },
					["Head"] = { r = { 0, -10, 0 } },
					["Left Arm"] = { r = { -48, 0, -12 } },
					["Right Arm"] = { r = { 18, 0, 20 } },
				},
			},
			{
				t = 0.8,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 0, -6, 0 } },
					["Right Arm"] = { r = { -20, 0, 12 } },
				},
			},
		},
	},

	-- PlantFeet: weight settles, arms square up. Block tell.
	PlantFeet = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{ t = 0, s = "Cubic", d = "Out", poses = STANCE },
			{
				t = 0.3,
				s = "Cubic",
				d = "Out",
				poses = {
					["Torso"] = { r = { 4, 0, 0 }, p = { 0, -0.3, 0 } },
					["Head"] = { r = { 8, 0, 0 } },
					["Left Arm"] = { r = { -44, 0, -14 } },
					["Right Arm"] = { r = { -44, 0, 14 } },
				},
			},
			{
				t = 0.9,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 4, 0, 0 }, p = { 0, -0.3, 0 } },
					["Head"] = { r = { 8, 0, 0 } },
					["Left Arm"] = { r = { -44, 0, -14 } },
					["Right Arm"] = { r = { -44, 0, 14 } },
				},
			},
		},
	},

	-- RollShoulders: loose torso roll. Dodge tell.
	RollShoulders = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{ t = 0, s = "Cubic", d = "InOut", poses = STANCE },
			{
				t = 0.25,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 0, 0, 4 } },
					["Head"] = { r = { 0, 0, -5 } },
				},
			},
			{
				t = 0.5,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 0, 0, -4 } },
					["Head"] = { r = { 0, 0, 5 } },
				},
			},
			{
				t = 0.75,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { 0, 0, 2 } },
					["Head"] = { r = { 0, 0, -2 } },
				},
			},
			{ t = 1.0, s = "Cubic", d = "InOut", poses = STANCE },
		},
	},

	-- -----------------------------------------------------------------------
	-- Hand-end reactions (tells are per-clash; these are per-hand).
	-- -----------------------------------------------------------------------

	-- DealerWin: the house took the hand — lean back, spread, a smug nod.
	DealerWin = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{ t = 0, s = "Cubic", d = "Out", poses = STANCE },
			{
				t = 0.35,
				s = "Cubic",
				d = "Out",
				poses = {
					["Torso"] = { r = { -8, 0, 0 } },
					["Head"] = { r = { -8, 0, 0 } },
					["Left Arm"] = { r = { -24, 0, -22 } },
					["Right Arm"] = { r = { -24, 0, 22 } },
				},
			},
			{
				t = 0.7,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Torso"] = { r = { -6, 0, 0 } },
					["Head"] = { r = { 10, 0, 0 } },
					["Left Arm"] = { r = { -26, 0, -20 } },
					["Right Arm"] = { r = { -26, 0, 20 } },
				},
			},
			{ t = 1.2, s = "Cubic", d = "InOut", poses = STANCE },
		},
	},

	-- DealerLoss: the player took the hand — slump, head shake, recover.
	DealerLoss = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{ t = 0, s = "Cubic", d = "Out", poses = STANCE },
			{
				t = 0.4,
				s = "Cubic",
				d = "Out",
				poses = {
					["Torso"] = { r = { 12, 0, 0 }, p = { 0, -0.15, 0 } },
					["Head"] = { r = { 20, 0, 0 } },
					["Left Arm"] = { r = { -12, 0, -4 } },
					["Right Arm"] = { r = { -12, 0, 4 } },
				},
			},
			{ t = 0.7, s = "Linear", d = "InOut", poses = { ["Head"] = { r = { 16, 12, 0 } } } },
			{ t = 0.9, s = "Linear", d = "InOut", poses = { ["Head"] = { r = { 16, -12, 0 } } } },
			{ t = 1.1, s = "Cubic", d = "InOut", poses = { ["Head"] = { r = { 14, 0, 0 } } } },
			{ t = 1.4, s = "Cubic", d = "InOut", poses = STANCE },
		},
	},
}

-- ============================================================================
-- ACCESS + VALIDATION (pure; used by the spec and by DealerNPC's warn path)
-- ============================================================================

function DealerAnims.getClip(name)
	return DealerAnims.Clips[name]
end

-- Structural validation. Returns a list of error strings (empty = valid).
function DealerAnims.validate()
	local errors = {}
	local function check(ok, msg)
		if not ok then
			table.insert(errors, msg)
		end
	end

	local validLimbs = {}
	for _, name in ipairs(R6_LIMBS) do
		validLimbs[name] = true
	end

	for clipName, clip in pairs(DealerAnims.Clips) do
		local label = ("clip '%s'"):format(clipName)
		check(type(clip.Priority) == "string", label .. ": Priority must be a string")
		check(
			clip.Priority == "Idle" or clip.Priority == "Movement" or clip.Priority == "Action",
			label .. ": Priority must be Idle, Movement or Action"
		)
		check(type(clip.Loop) == "boolean", label .. ": Loop must be a boolean")

		local kfs = clip.Keyframes
		check(type(kfs) == "table" and #kfs > 0, label .. ": no keyframes")

		local prevT = -1
		for i, k in ipairs(kfs) do
			local klabel = ("%s kf %d"):format(label, i)
			local t = k.t
			check(type(t) == "number" and t >= 0, klabel .. ": t must be a non-negative number")
			check(t > prevT, klabel .. ": times must be strictly increasing")
			prevT = t

			check(type(k.poses) == "table" and next(k.poses) ~= nil, klabel .. ": no poses")
			for part, pose in pairs(k.poses) do
				check(validLimbs[part], klabel .. (": pose '%s' is not an R6 limb"):format(part))
				if pose.r then
					check(
						type(pose.r) == "table" and #pose.r == 3,
						klabel .. (": pose '%s' r must be {x,y,z}"):format(part)
					)
				end
				if pose.p then
					check(
						type(pose.p) == "table" and #pose.p == 3,
						klabel .. (": pose '%s' p must be {x,y,z}"):format(part)
					)
				end
			end
		end

		if type(kfs) == "table" and #kfs > 0 then
			check(kfs[1].t == 0, label .. ": first keyframe must be at t=0")
			check(kfs[#kfs].t > 0, label .. ": last keyframe must be after t=0")

			-- Loop seam: a looping clip must return to its opening pose or
			-- the loop pops every cycle.
			if clip.Loop then
				local first, last = kfs[1].poses, kfs[#kfs].poses
				for part, pose in pairs(first) do
					local other = last[part]
					check(other ~= nil, label .. (": loop seam — pose '%s' missing at end"):format(part))
					if other and pose.r and other.r then
						for axis = 1, 3 do
							check(
								math.abs(pose.r[axis] - other.r[axis]) < 0.01,
								label .. (": loop seam — '%s' r[%d] differs"):format(part, axis)
							)
						end
					end
				end
				for part in pairs(last) do
					check(first[part] ~= nil, label .. (": loop seam — pose '%s' missing at start"):format(part))
				end
			end
		end
	end

	for event, clipName in pairs(DealerAnims.Events) do
		check(
			DealerAnims.Clips[clipName] ~= nil,
			("event '%s' references missing clip '%s'"):format(event, tostring(clipName))
		)
	end

	return errors
end

function DealerAnims.selftest()
	return DealerAnims.validate()
end

return DealerAnims
