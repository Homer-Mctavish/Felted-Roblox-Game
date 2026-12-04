--!strict
-- FightRunner: the server-authoritative fighting driver, one per match
-- session. Owns the fixed 60 Hz step, the per-fighter FighterFSMs, spatial
-- hit detection during active frames only, contact reactions, knockback
-- physics with network-ownership handoff, and replication of state changes.
--
-- Authority split:
--   The server advances every fighter's frame counter from its own clock.
--   Client animation mirrors the same frame data in FightData; the server
--   never reads Animator track times, because track position is
--   presentation, not truth.
--   The client simulates its own character normally. During a knockback the
--   server claims the assembly, sets velocity, and hands ownership back the
--   frame the fighter can act again.
--
-- TODO(studio-blocked): everything about FEEL (knockback arcs, ownership
-- handoff smoothness, hitstop presentation, walk speed while blocking)
-- needs a runtime playtest once Studio access is back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FightData = require(ReplicatedStorage.Modules.Fight.FightData)
local FighterFSM = require(ReplicatedStorage.Modules.Fight.FighterFSM)
local HitResolver = require(ReplicatedStorage.Modules.Fight.HitResolver)
local InputBuffer = require(ReplicatedStorage.Modules.Fight.InputBuffer)

local Remotes = ReplicatedStorage.Remotes
local FightInput = Remotes.FightInput
local FightState = Remotes.FightState
local CombatUpdate = Remotes.CombatUpdate

local FRAME_DT = 1 / FightData.FRAME_RATE

-- A stalled server drops time instead of spiraling through a burst of
-- catch-up frames: 12 steps is 200ms of make-up, past which the fight is
-- better off skipping forward.
local MAX_CATCHUP_STEPS = 12

-- The buffer already bounds what a flooded remote can do; this keeps the
-- handler itself cheap under a hostile client.
local PRESS_LIMIT_PER_SECOND = 30

type CombatResult = {
	Dodged: boolean?,
	Blocked: boolean?,
	Damage: number?,
	RemainingHealth: number?,
}

type CombatLike = {
	takeDamage: (self: CombatLike, amount: number) -> CombatResult,
}

type SessionPlayer = {
	alive: boolean,
	combat: CombatLike?,
}

export type SessionLike = {
	players: { [Player]: SessionPlayer },
	phase: string,
}

type FighterRecord = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	fsm: FighterFSM.FighterFSM,
	hitThisActivation: { [Player]: boolean },
	ownershipTaken: boolean,
	pressCount: number,
	pressWindowStart: number,
}

type RunnerFields = {
	session: SessionLike,
	fighters: { [Player]: FighterRecord },
	started: boolean,
	accumulator: number,
	heartConn: RBXScriptConnection?,
	connections: { RBXScriptConnection },
	overlapParams: OverlapParams,
}

local FightRunner = {}
FightRunner.__index = FightRunner

export type FightRunner = typeof(setmetatable({} :: RunnerFields, FightRunner))

-- =========================================================================
-- PRIVATE HELPERS (records and remotes only: no receiver state)
-- =========================================================================

local function isFacingAttacker(attacker: FighterRecord, defender: FighterRecord): boolean
	local toAttacker = attacker.root.Position - defender.root.Position
	local flat = Vector3.new(toAttacker.X, 0, toAttacker.Z)
	if flat.Magnitude < 0.01 then
		return true
	end
	return defender.root.CFrame.LookVector:Dot(flat.Unit) > 0
end

local function takeOwnership(f: FighterRecord)
	f.ownershipTaken = true
	-- SetNetworkOwner errors on anchored roots, which an unusual map or a
	-- card effect can produce: warn and let the client's simulation carry
	-- the knock instead of failing the hit.
	local ok, err = pcall(function()
		f.root:SetNetworkOwner(nil)
	end)
	if not ok then
		warn(("[FightRunner] could not take physics ownership: %s"):format(tostring(err)))
	end
end

local function restoreControl(f: FighterRecord)
	if f.ownershipTaken and f.root.Parent then
		f.ownershipTaken = false
		pcall(function()
			f.root:SetNetworkOwner(f.player)
		end)
	end
	if f.humanoid.Parent then
		f.humanoid.WalkSpeed = FightData.COMBAT_WALK_SPEED
		f.humanoid.AutoRotate = true
	end
end

--[[
	Server-side knockback with a consistent physics handoff. A grounded
	humanoid actively brakes scripted velocity, so the knock lifts it into
	Freefall first. TODO(studio-blocked): verify the handoff reads smoothly
	in a playtest.
]]
local function applyKnockback(defender: FighterRecord, attacker: FighterRecord, knockback: { Forward: number, Up: number })
	local away = defender.root.Position - attacker.root.Position
	local flat = Vector3.new(away.X, 0, away.Z)
	if flat.Magnitude < 0.01 then
		-- exactly overlapping: send them the way the attacker faces
		local look = attacker.root.CFrame.LookVector
		flat = Vector3.new(-look.X, 0, -look.Z)
	end
	local velocity = flat.Unit * knockback.Forward + Vector3.new(0, knockback.Up, 0)
	takeOwnership(defender)
	defender.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	defender.root.AssemblyLinearVelocity = velocity
end

local function notifyContact(
	attacker: FighterRecord,
	defender: FighterRecord,
	outcome: HitResolver.Outcome,
	result: CombatResult?
)
	-- the defender keeps the card-combat message shape, so the existing hit
	-- spark in HandController renders fighting hits unchanged
	CombatUpdate:FireClient(defender.player, {
		Type = "Hit",
		Data = {
			Dodged = false,
			Blocked = outcome.Outcome == "Blocked",
			Damage = if result then (result.Damage or 0) else 0,
			RemainingHealth = if result then result.RemainingHealth else nil,
		},
	})
	CombatUpdate:FireClient(attacker.player, {
		Type = "FightConfirm",
		Data = {
			Defender = defender.player,
			Outcome = outcome.Outcome,
			Damage = if result then (result.Damage or 0) else 0,
		},
	})
end

local function currentMoveOf(attacker: FighterRecord): HitResolver.MoveDef?
	local moveId = attacker.fsm:getMoveId()
	if not moveId then
		return nil
	end
	return FightData.Moves[moveId]
end

function FightRunner.new(session: SessionLike): FightRunner
	local self = setmetatable({
		session = session,
		fighters = {},
		started = false,
		accumulator = 0,
		heartConn = nil,
		connections = {},
		overlapParams = OverlapParams.new(),
	}, FightRunner)
	self.overlapParams.FilterType = Enum.RaycastFilterType.Include

	table.insert(self.connections, FightInput.OnServerEvent:Connect(function(player, payload: unknown)
		self:onInput(player, payload)
	end))
	table.insert(self.connections, Players.PlayerRemoving:Connect(function(player)
		self:removeFighter(player)
	end))

	return self
end

-- =========================================================================
-- LIFECYCLE
-- =========================================================================

function FightRunner.start(self: FightRunner)
	if self.started then
		return
	end
	self.started = true
	self.heartConn = RunService.Heartbeat:Connect(function(dt)
		self:onHeartbeat(dt)
	end)
	for player in self.session.players do
		self:trackFighter(player)
	end
end

function FightRunner.stop(self: FightRunner)
	local heartConn = self.heartConn
	if heartConn then
		heartConn:Disconnect()
	end
	for _, connection in self.connections do
		connection:Disconnect()
	end
	table.clear(self.connections)
	self.started = false
	for _, f in self.fighters do
		restoreControl(f)
	end
	table.clear(self.fighters)
	self:rebuildWhitelist()
end

function FightRunner.trackFighter(self: FightRunner, player: Player)
	if self.fighters[player] then
		return
	end
	local data = self.session.players[player]
	if not data or not data.alive then
		return
	end
	local character = player.Character
	if not character or not character.Parent then
		return -- spawned late; retried every frame until it exists
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return
	end

	self.fighters[player] = {
		player = player,
		character = character,
		humanoid = humanoid,
		root = root,
		fsm = FighterFSM.new(FightData, InputBuffer.new(FightData.INPUT_BUFFER_FRAMES)),
		hitThisActivation = {},
		ownershipTaken = false,
		pressCount = 0,
		pressWindowStart = os.clock(),
	}
	self:rebuildWhitelist()
end

function FightRunner.removeFighter(self: FightRunner, player: Player)
	local f = self.fighters[player]
	if not f then
		return
	end
	-- restoring on a leaving player's character can error; nothing to save
	if f.ownershipTaken and f.root.Parent then
		pcall(function()
			f.root:SetNetworkOwner(f.player)
		end)
	end
	self.fighters[player] = nil
	self:rebuildWhitelist()
end

function FightRunner.rebuildWhitelist(self: FightRunner)
	local whitelist: { Instance } = {}
	for _, f in self.fighters do
		if f.character.Parent then
			table.insert(whitelist, f.character)
		end
	end
	self.overlapParams.FilterDescendantsInstances = whitelist
end

-- =========================================================================
-- THE STEP
-- =========================================================================

function FightRunner.onHeartbeat(self: FightRunner, dt: number)
	if not self.started then
		return
	end
	if self.session.phase ~= "Combat" then
		return
	end
	for player in self.session.players do
		if not self.fighters[player] then
			self:trackFighter(player)
		end
	end
	self.accumulator = math.min(self.accumulator + dt, MAX_CATCHUP_STEPS * FRAME_DT)
	while self.accumulator >= FRAME_DT do
		self.accumulator -= FRAME_DT
		self:stepFrame()
	end
end

function FightRunner.stepFrame(self: FightRunner)
	debug.profilebegin("FightRunner:Step")

	-- 1. the machines read what the world says about the bodies
	for _, f in self.fighters do
		if f.character.Parent then
			f.fsm:setAirborne(f.humanoid.FloorMaterial == Enum.Material.Air)
		end
	end

	-- 2. every machine advances one frame
	for _, f in self.fighters do
		if f.character.Parent then
			local prevState = f.fsm:getState()
			local prevPhase = f.fsm:getPhase()
			local prevMove = f.fsm:getMoveId()
			f.fsm:step()
			self:afterStep(f, prevState, prevPhase, prevMove)
		end
	end

	-- 3. only active windows are queried. Every live hitbox is snapshotted
	--    before any contact resolves, so two fighters whose active frames
	--    share this frame trade hits instead of racing iteration order.
	local active = {}
	for _, attacker in self.fighters do
		if attacker.character.Parent then
			local hitbox = attacker.fsm:getActiveHitbox()
			if hitbox then
				table.insert(active, { attacker = attacker, hitbox = hitbox })
			end
		end
	end
	for _, entry in active do
		self:queryHits(entry.attacker, entry.hitbox)
	end

	debug.profileend()
end

function FightRunner.queryHits(self: FightRunner, attacker: FighterRecord, hitbox: FighterFSM.HitboxDef)
	local boxCFrame = attacker.root.CFrame * CFrame.new(hitbox.OffsetX, hitbox.OffsetY, hitbox.OffsetZ)
	local size = Vector3.new(hitbox.SizeX, hitbox.SizeY, hitbox.SizeZ)
	local parts = workspace:GetPartBoundsInBox(boxCFrame, size, self.overlapParams)
	for _, part in parts do
		local defender = self:fighterForPart(part, attacker)
		if defender and not attacker.hitThisActivation[defender.player] then
			attacker.hitThisActivation[defender.player] = true
			self:resolveContact(attacker, defender)
		end
	end
end

function FightRunner.fighterForPart(self: FightRunner, part: BasePart, attacker: FighterRecord): FighterRecord?
	for _, f in self.fighters do
		-- accessory handles sit under an Accessory model; descendant matching
		-- sidesteps the walk up
		if f ~= attacker and part:IsDescendantOf(f.character) then
			return f
		end
	end
	return nil
end

-- =========================================================================
-- CONTACT
-- =========================================================================

function FightRunner.resolveContact(self: FightRunner, attacker: FighterRecord, defender: FighterRecord)
	local move = currentMoveOf(attacker)
	if not move then
		return
	end
	local data = self.session.players[defender.player]
	if not data or not data.alive then
		return
	end

	local outcome = HitResolver.resolve(move, defender.fsm, isFacingAttacker(attacker, defender))
	if outcome.Outcome == "Invulnerable" or outcome.Outcome == "LevelMiss" then
		return
	end

	-- Damage flows through the session's CombatState: card-granted dodge
	-- i-frames and block stacks, the health pool, and the win check all stay
	-- authoritative in one place. A card block absorbs the damage; the
	-- fighter still staggers.
	local combat = data.combat
	local result: CombatResult? = nil
	if combat and (outcome.Outcome == "Hit" or outcome.Outcome == "Armored") then
		local takeResult = combat:takeDamage(outcome.Damage)
		result = takeResult
		if takeResult and takeResult.Dodged then
			return -- the dodge card's i-frames ate the whole contact
		end
	end

	local reactionApplied = defender.fsm:applyReaction(outcome)

	-- both parties freeze for the impact; an armored defender keeps moving
	attacker.fsm:applyHitstop(outcome.HitstopFrames)
	if reactionApplied then
		defender.fsm:applyHitstop(outcome.HitstopFrames)
		applyKnockback(defender, attacker, outcome.Knockback)
	end

	notifyContact(attacker, defender, outcome, result)
end

-- =========================================================================
-- AFTER EACH STEP
-- =========================================================================

function FightRunner.afterStep(self: FightRunner, f: FighterRecord, prevState: string, prevPhase: string?, prevMove: string?)
	local state = f.fsm:getState()

	-- frame 1 of an attack is the activation marker (start or cancel): a
	-- fresh activation may hit everyone once more
	if state == "Attacking" and f.fsm:getFrame() == 1 then
		table.clear(f.hitThisActivation)
	end

	-- humanoid control follows the machine: committed or stunned fighters
	-- do not walk.
	-- TODO(studio-blocked): CardServer also writes WalkSpeed when a card
	-- play ends; this frame-frequent writer wins, but the two owners should
	-- be unified once the feel can be tested.
	if f.humanoid.Parent then
		if state == "Blocking" then
			f.humanoid.WalkSpeed = FightData.BLOCK_WALK_SPEED
		elseif state == "Idle" or state == "Crouching" or state == "Airborne" then
			f.humanoid.WalkSpeed = FightData.COMBAT_WALK_SPEED
		else
			f.humanoid.WalkSpeed = 0
		end
		f.humanoid.AutoRotate = state == "Idle" or state == "Crouching" or state == "Airborne"
	end

	-- physics handoff back the frame the fighter can act again
	if f.ownershipTaken
		and state ~= "Hitstun"
		and state ~= "Blockstun"
		and state ~= "Knockdown"
		and state ~= "Getup"
	then
		if f.root.Parent then
			f.ownershipTaken = false
			pcall(function()
				f.root:SetNetworkOwner(f.player)
			end)
		end
	end

	local phase = f.fsm:getPhase()
	local move = f.fsm:getMoveId()
	if state ~= prevState or phase ~= prevPhase or move ~= prevMove then
		self:replicateState(f)
	end
end

-- =========================================================================
-- REPLICATION
-- =========================================================================

function FightRunner.replicateState(self: FightRunner, f: FighterRecord)
	local msg = {
		player = f.player,
		state = f.fsm:getState(),
		phase = f.fsm:getPhase(),
		moveId = f.fsm:getMoveId(),
		frame = f.fsm:getFrame(),
	}
	for target in self.session.players do
		FightState:FireClient(target, msg)
	end
end

-- =========================================================================
-- INPUT
-- =========================================================================

function FightRunner.onInput(self: FightRunner, player: Player, payload: unknown)
	if not self.started or self.session.phase ~= "Combat" then
		return
	end
	local f = self.fighters[player]
	if not f then
		return
	end
	if typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: any }

	local kind = data.Kind
	if kind == "Move" then
		local name = data.Name
		if typeof(name) ~= "string" then
			return
		end
		if not FightData.Moves[name] then
			return
		end
		local now = os.clock()
		if now - f.pressWindowStart >= 1 then
			f.pressWindowStart = now
			f.pressCount = 0
		end
		f.pressCount += 1
		if f.pressCount > PRESS_LIMIT_PER_SECOND then
			return
		end
		f.fsm:pushInput(name)
	elseif kind == "Holds" then
		local block = data.Block
		local crouch = data.Crouch
		if typeof(block) ~= "boolean" or typeof(crouch) ~= "boolean" then
			return
		end
		f.fsm:setHolds(block, crouch)
	end
end

return FightRunner
