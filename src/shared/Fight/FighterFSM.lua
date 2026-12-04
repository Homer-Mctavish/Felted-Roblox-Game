--!strict
-- FighterFSM: the real-time fighting state machine, one per fighter,
-- advanced exactly one frame per server step. Reactions are transitions
-- here, not ad-hoc responses: hitstun, blockstun, knockdown, getup and
-- armor all enter through applyReaction with data-driven parameters, and
-- every move runs startup, active, recovery, with the hitbox alive only in
-- the active window.
--
-- Pure Luau: no Instances, no services, no clock reads. Frame counting
-- happens in step(), so a spec drives time by calling step(). The frame
-- data and the input buffer are injected because a module that requires
-- its siblings cannot load in both Roblox (script.Parent paths) and Lune
-- (relative paths), and this one must load in both.

local FighterFSM = {}
FighterFSM.__index = FighterFSM

export type Phase = "Startup" | "Active" | "Recovery"

export type State =
	"Idle"
	| "Crouching"
	| "Airborne"
	| "Attacking"
	| "Blocking"
	| "Blockstun"
	| "Hitstun"
	| "Knockdown"
	| "Getup"

export type StanceName = "Standing" | "Crouching" | "Airborne"

export type HitboxDef = {
	OffsetX: number,
	OffsetY: number,
	OffsetZ: number,
	SizeX: number,
	SizeY: number,
	SizeZ: number,
}

export type MoveDef = {
	StartupFrames: number,
	ActiveFrames: number,
	RecoveryFrames: number,
	Level: string,
	Damage: number,
	HitstunFrames: number,
	BlockstunFrames: number,
	HitstopFrames: number,
	Knockback: { Forward: number, Up: number },
	BlockKnockback: { Forward: number, Up: number }?,
	Knockdown: boolean?,
	Hitbox: HitboxDef?,
	AllowedFrom: { string }?,
	Cancels: { { FromFrame: number, ToFrame: number, Into: { string } } }?,
	ArmorFrames: number?,
}

export type FightConfig = {
	INPUT_BUFFER_FRAMES: number,
	KNOCKDOWN_FRAMES: number,
	GETUP_FRAMES: number,
	Moves: { [string]: MoveDef? },
}

-- The buffer is injected, so its type is structural. Selves are `any` so a
-- metatable-typed InputBuffer satisfies it without circular self types.
export type Buffer = {
	push: (self: any, name: string, frame: number) -> (),
	pending: (self: any, nowFrame: number) -> { string },
	consume: (self: any, name: string) -> boolean,
	clear: (self: any) -> (),
}

export type Reaction = {
	Outcome: "Hit" | "Blocked" | "Armored" | "Invulnerable" | "LevelMiss",
	HitstunFrames: number,
	BlockstunFrames: number,
	Knockdown: boolean,
}

type Fields = {
	config: FightConfig,
	buffer: any,
	state: State,
	frame: number,
	clock: number,
	moveId: string?,
	attackStance: StanceName,
	airborne: boolean,
	blockHeld: boolean,
	crouchHeld: boolean,
	hitstopFrames: number,
	stunFrames: number,
}

export type FighterFSM = typeof(setmetatable({} :: Fields, FighterFSM))

--[[
	Both dependencies are injected, so their parameter types are `any`: a
	FightData-shaped table and an InputBuffer. Their expected shapes are
	documented by FightConfig and Buffer above, and pinned by the specs; the
	analyzer cannot check them here because the injected modules carry
	literal-keyed table types that do not survive exact metatype matching.
]]
function FighterFSM.new(config: any, buffer: any): FighterFSM
	return setmetatable({
		config = config,
		buffer = buffer,
		state = "Idle" :: State,
		frame = 0,
		clock = 0,
		moveId = nil :: string?,
		attackStance = "Standing" :: StanceName,
		airborne = false,
		blockHeld = false,
		crouchHeld = false,
		hitstopFrames = 0,
		stunFrames = 0,
	}, FighterFSM)
end

-- =========================================================================
-- STEP
-- =========================================================================

--[[
	Advance exactly one frame. The order is part of the contract:
	1. Hitstop only counts down. Nothing else moves, but inputs still record
	   (the runner pushes before step), and against the frozen clock they
	   arrive fresh: buffer-through-hitstop.
	2. Timed states count and expire. Expiry hands control back this same
	   frame, so a buffered input can start the first frame control returns.
	3. Stance settles from the environment and the holds.
	4. One buffered input may fire a transition.
]]
function FighterFSM.step(self: FighterFSM)
	if self.hitstopFrames > 0 then
		self.hitstopFrames -= 1
		return
	end

	self.clock += 1
	self:progress()
	self:settleStance()
	self:tryStartMove()
end

function FighterFSM.progress(self: FighterFSM)
	local state = self.state

	if state == "Attacking" then
		local move = self:currentMove()
		if move then
			self.frame += 1
			local total = move.StartupFrames + move.ActiveFrames + move.RecoveryFrames
			if self.frame > total then
				self:enterFree()
			end
		else
			-- a moveId with no data behind it is corrupt state: recover
			self:enterFree()
		end
	elseif state == "Hitstun" or state == "Blockstun" then
		self.frame += 1
		if self.frame > self.stunFrames then
			self:enterFree()
		end
	elseif state == "Knockdown" then
		self.frame += 1
		if self.frame > self.config.KNOCKDOWN_FRAMES then
			self:enter("Getup")
		end
	elseif state == "Getup" then
		self.frame += 1
		if self.frame > self.config.GETUP_FRAMES then
			self:enterFree()
		end
	else
		-- free states and Blocking have no expiry: stance and holds rule them
		self.frame += 1
	end
end

function FighterFSM.settleStance(self: FighterFSM)
	local state = self.state
	if state == "Idle" or state == "Crouching" or state == "Airborne" or state == "Blocking" then
		local target = self:freeTarget()
		if target ~= state then
			-- the cast keeps the widened literal a State for the invariant
			-- field check
			self:enter(target :: State)
		end
	end
end

function FighterFSM.freeTarget(self: FighterFSM): State
	if self.airborne then
		return "Airborne"
	elseif self.blockHeld then
		return "Blocking"
	elseif self.crouchHeld then
		return "Crouching"
	end
	return "Idle"
end

function FighterFSM.tryStartMove(self: FighterFSM)
	local state = self.state
	if state == "Hitstun" or state == "Blockstun" or state == "Knockdown" or state == "Getup" then
		return
	end

	local pending = self.buffer:pending(self.clock)
	if #pending == 0 then
		return
	end

	local stance = self:getStance()

	for _, name in pending do
		local move = self.config.Moves[name]
		if not move then
			continue
		end

		if state == "Attacking" then
			-- commitment: only a cancel window opens recovery back up
			if not self:inCancelWindow(name) then
				continue
			end
		else
			if not table.find(move.AllowedFrom or { "Standing" }, stance) then
				continue
			end
		end

		self.buffer:consume(name)
		self.state = "Attacking"
		self.frame = 1 -- the frame the input lands is frame 1 of the move
		self.moveId = name
		self.attackStance = stance :: StanceName
		return
	end
end

function FighterFSM.inCancelWindow(self: FighterFSM, moveName: string): boolean
	local move = self:currentMove()
	if not move or not move.Cancels then
		return false
	end
	for _, cancel in move.Cancels do
		if self.frame >= cancel.FromFrame and self.frame <= cancel.ToFrame then
			if table.find(cancel.Into, moveName) then
				return true
			end
		end
	end
	return false
end

function FighterFSM.currentMove(self: FighterFSM): MoveDef?
	local moveId = self.moveId
	if not moveId then
		return nil
	end
	return self.config.Moves[moveId]
end

function FighterFSM.enter(self: FighterFSM, state: State)
	self.state = state
	self.frame = 0
	if state ~= "Attacking" then
		self.moveId = nil
	end
end

function FighterFSM.enterFree(self: FighterFSM)
	self:enter(self:freeTarget())
end

-- =========================================================================
-- REACTIONS
-- =========================================================================

--[[
	Apply a contact reaction resolved by HitResolver. Returns whether the
	fighter's state changed; armor absorbs the contact and returns false.
	Knockback is physics, so applying it is FightRunner's job, not the
	machine's.
]]
function FighterFSM.applyReaction(self: FighterFSM, reaction: Reaction): boolean
	local outcome = reaction.Outcome
	if outcome == "Blocked" then
		self.stunFrames = reaction.BlockstunFrames
		self:enter("Blockstun")
		return true
	elseif outcome == "Hit" then
		if reaction.Knockdown then
			self:enter("Knockdown")
		else
			self.stunFrames = reaction.HitstunFrames
			self:enter("Hitstun")
		end
		return true
	end
	return false
end

--[[
	Freeze this fighter for the flash frames of an impact. The clock stops
	with the frame counter, so inputs recorded during the freeze stay fresh:
	the classic route to a punish that lands the frame hitstop releases.
]]
function FighterFSM.applyHitstop(self: FighterFSM, frames: number)
	self.hitstopFrames = math.max(self.hitstopFrames, frames)
end

-- =========================================================================
-- INPUT AND ENVIRONMENT
-- =========================================================================

--[[
	Airborne comes from the humanoid's floor contact, read by the runner each
	frame. It takes effect at the next settle, so being lifted mid-attack
	does not cancel a committed move.
]]
function FighterFSM.setAirborne(self: FighterFSM, airborne: boolean)
	self.airborne = airborne
end

function FighterFSM.setHolds(self: FighterFSM, blockHeld: boolean, crouchHeld: boolean)
	self.blockHeld = blockHeld
	self.crouchHeld = crouchHeld
end

function FighterFSM.pushInput(self: FighterFSM, name: string)
	self.buffer:push(name, self.clock)
end

-- =========================================================================
-- QUERIES
-- =========================================================================

function FighterFSM.getState(self: FighterFSM): State
	return self.state
end

function FighterFSM.getFrame(self: FighterFSM): number
	return self.frame
end

function FighterFSM.getClock(self: FighterFSM): number
	return self.clock
end

function FighterFSM.getMoveId(self: FighterFSM): string?
	return self.moveId
end

function FighterFSM.getStance(self: FighterFSM): StanceName
	local state = self.state
	if state == "Airborne" then
		return "Airborne"
	elseif state == "Attacking" then
		return self.attackStance
	elseif state == "Crouching" then
		return "Crouching"
	elseif state == "Blocking" then
		return if self.crouchHeld then "Crouching" else "Standing"
	end
	return "Standing"
end

--[[
	Hurtbox profile for the current vulnerability: downed fighters use the
	flat Knockdown profile (and are invulnerable anyway), crouching shrinks
	the box, attacking keeps the stance the move started from.
]]
function FighterFSM.getHurtboxProfileKey(self: FighterFSM): string
	local state = self.state
	if state == "Knockdown" or state == "Getup" then
		return "Knockdown"
	end
	local stance = self:getStance()
	if stance == "Airborne" then
		return "Airborne"
	elseif stance == "Crouching" then
		return "Crouching"
	end
	return "Standing"
end

function FighterFSM.getPhase(self: FighterFSM): Phase?
	if self.state ~= "Attacking" then
		return nil
	end
	local move = self:currentMove()
	if not move then
		return nil
	end
	if self.frame <= move.StartupFrames then
		return "Startup"
	elseif self.frame <= move.StartupFrames + move.ActiveFrames then
		return "Active"
	end
	return "Recovery"
end

--[[
	The hitbox exists only during the active window: this returns nil
	everywhere else, which is the single rule FightRunner's spatial queries
	hang on.
]]
function FighterFSM.getActiveHitbox(self: FighterFSM): HitboxDef?
	if self.state ~= "Attacking" then
		return nil
	end
	if self:getPhase() ~= "Active" then
		return nil
	end
	local move = self:currentMove()
	if not move then
		return nil
	end
	return move.Hitbox
end

function FighterFSM.isInvulnerable(self: FighterFSM): boolean
	local state = self.state
	return state == "Knockdown" or state == "Getup"
end

function FighterFSM.isArmored(self: FighterFSM): boolean
	if self.state ~= "Attacking" then
		return false
	end
	local move = self:currentMove()
	if not move then
		return false
	end
	local armor = move.ArmorFrames or 0
	return armor >= 1 and self.frame <= armor
end

function FighterFSM.isBlockingNow(self: FighterFSM): boolean
	local state = self.state
	return state == "Blocking" or state == "Blockstun"
end

return FighterFSM
