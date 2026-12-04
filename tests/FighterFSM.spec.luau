--!strict
-- Drives the state machine by calling step() and pins exact frame outcomes.
-- Synthetic frame data, not FightData, on purpose: these pins are about
-- machine behavior, and a balance retune must not turn them red.
local FighterFSM = require("../src/shared/Fight/FighterFSM")
local HitResolver = require("../src/shared/Fight/HitResolver")
local InputBuffer = require("../src/shared/Fight/InputBuffer")

local CFG = {
	INPUT_BUFFER_FRAMES = 10,
	KNOCKDOWN_FRAMES = 30,
	GETUP_FRAMES = 10,
	Moves = {
		Jab = {
			StartupFrames = 4, ActiveFrames = 3, RecoveryFrames = 9,
			Level = "Mid", Damage = 5,
			HitstunFrames = 13, BlockstunFrames = 9, HitstopFrames = 6,
			Knockback = { Forward = 10, Up = 3 },
			BlockKnockback = { Forward = 4, Up = 0 },
			Knockdown = false,
			Hitbox = { OffsetX = 0, OffsetY = 0, OffsetZ = -3, SizeX = 3, SizeY = 3, SizeZ = 3 },
			AllowedFrom = { "Standing", "Crouching" },
			Cancels = { { FromFrame = 8, ToFrame = 12, Into = { "Sweep" } } },
			ArmorFrames = 0,
		},
		Heavy = {
			StartupFrames = 10, ActiveFrames = 4, RecoveryFrames = 16,
			Level = "Mid", Damage = 12,
			HitstunFrames = 20, BlockstunFrames = 12, HitstopFrames = 10,
			Knockback = { Forward = 24, Up = 6 },
			BlockKnockback = { Forward = 8, Up = 0 },
			Knockdown = false,
			AllowedFrom = { "Standing" },
			ArmorFrames = 0,
		},
		Sweep = {
			StartupFrames = 8, ActiveFrames = 3, RecoveryFrames = 20,
			Level = "Low", Damage = 8,
			HitstunFrames = 16, BlockstunFrames = 10, HitstopFrames = 8,
			Knockback = { Forward = 12, Up = 2 },
			BlockKnockback = { Forward = 4, Up = 0 },
			Knockdown = true,
			AllowedFrom = { "Standing", "Crouching" },
			ArmorFrames = 0,
		},
		Dive = {
			StartupFrames = 6, ActiveFrames = 4, RecoveryFrames = 12,
			Level = "Mid", Damage = 9,
			HitstunFrames = 15, BlockstunFrames = 10, HitstopFrames = 8,
			Knockback = { Forward = 8, Up = 2 },
			BlockKnockback = { Forward = 4, Up = 0 },
			Knockdown = false,
			AllowedFrom = { "Airborne" },
			ArmorFrames = 0,
		},
		Shoulder = {
			StartupFrames = 12, ActiveFrames = 4, RecoveryFrames = 16,
			Level = "Mid", Damage = 10,
			HitstunFrames = 18, BlockstunFrames = 10, HitstopFrames = 8,
			Knockback = { Forward = 18, Up = 4 },
			BlockKnockback = { Forward = 6, Up = 0 },
			Knockdown = false,
			AllowedFrom = { "Standing" },
			ArmorFrames = 12,
		},
	},
}

local HIT = { Outcome = "Hit", HitstunFrames = 13, BlockstunFrames = 9, Knockdown = false }
local KNOCKDOWN = { Outcome = "Hit", HitstunFrames = 13, BlockstunFrames = 9, Knockdown = true }
local BLOCKED = { Outcome = "Blocked", HitstunFrames = 13, BlockstunFrames = 9, Knockdown = false }

local function newFighter()
	return FighterFSM.new(CFG, InputBuffer.new(CFG.INPUT_BUFFER_FRAMES))
end

local function stepFrames(fsm, count)
	for _ = 1, count do
		fsm:step()
	end
end

return {
	["a pressed move starts on the frame it lands"] = function()
		local f = newFighter()
		f:pushInput("Jab")
		f:step()
		assert(f:getState() == "Attacking", "the press should start the move")
		assert(f:getMoveId() == "Jab", "the machine should be running Jab")
		assert(f:getFrame() == 1, "the landing frame is frame 1 of the move")
		assert(f:getPhase() == "Startup", "frame 1 of a 4-frame startup is startup")
	end,

	["the hitbox exists only during the active window"] = function()
		local f = newFighter()
		f:pushInput("Jab")
		-- 4 startup, 3 active, 9 recovery: the hitbox lives on steps 5, 6, 7
		-- after the press and nowhere else
		local activeSteps = {}
		for i = 1, 20 do
			f:step()
			if f:getActiveHitbox() then
				table.insert(activeSteps, i)
			end
		end
		assert(#activeSteps == 3, ("expected 3 active steps, got %d"):format(#activeSteps))
		assert(activeSteps[1] == 5 and activeSteps[2] == 6 and activeSteps[3] == 7,
			("active window is steps 5-7, got %s"):format(table.concat(activeSteps, ",")))
	end,

	["recovery is commitment: a move outside the cancel list waits for it"] = function()
		local f = newFighter()
		f:pushInput("Jab")
		stepFrames(f, 14) -- frame 14: recovery, past the 8..12 cancel window
		f:pushInput("Heavy") -- Heavy is not in Jab's cancel list
		f:step() -- frame 15
		assert(f:getMoveId() == "Jab", "recovery must reject a move the cancel list does not name")
		f:step() -- frame 16: the last recovery frame
		assert(f:getMoveId() == "Jab", "the last recovery frame is still the move")
		f:step() -- control returns, and the buffered press lands now
		assert(f:getMoveId() == "Heavy", "the buffered move fires the first free frame")
		assert(f:getFrame() == 1, "the waiting press starts on its landing frame")
	end,

	["a cancel window trades recovery for the follow-up"] = function()
		local f = newFighter()
		f:pushInput("Jab")
		stepFrames(f, 7) -- frame 7: the last active frame
		f:pushInput("Sweep")
		f:step() -- frame 8: the cancel window opens
		assert(f:getMoveId() == "Sweep", "the cancel should interrupt recovery")
		assert(f:getFrame() == 1, "the cancel starts the follow-up fresh")
		assert(f:getPhase() == "Startup", "the follow-up begins in its own startup")
	end,

	["a hit interrupts an attack and kills its hitbox"] = function()
		local f = newFighter()
		f:pushInput("Jab")
		stepFrames(f, 6) -- frame 6: mid-active
		assert(f:getActiveHitbox() ~= nil, "precondition: the hitbox is alive in active")
		local changed = f:applyReaction(HIT)
		assert(changed == true, "a clean hit changes the defender's state")
		assert(f:getState() == "Hitstun", "the interrupted attacker goes to hitstun")
		assert(f:getActiveHitbox() == nil, "hitstun must kill the hitbox with the attack")
		assert(f:getMoveId() == nil, "hitstun must clear the interrupted move")
	end,

	["hitstun lasts exactly its duration, and a buffered reversal lands right after"] = function()
		local f = newFighter()
		f:applyReaction(HIT) -- 13 frames of hitstun
		stepFrames(f, 5)
		f:pushInput("Jab") -- pressed mid-stun: the reversal
		stepFrames(f, 8) -- 13 stunned frames in total
		assert(f:getState() == "Hitstun", "the 13th stun frame is still stun")
		f:step()
		assert(f:getState() == "Attacking", "the reversal lands the first frame after stun")
		assert(f:getFrame() == 1, "the reversal starts on its landing frame")
	end,

	["knockdown is invulnerable, hands off to getup, then free"] = function()
		local f = newFighter()
		f:applyReaction(KNOCKDOWN)
		assert(f:isInvulnerable() == true, "knockdown is invulnerable: no okizeme")
		assert(f:getState() == "Knockdown", "the reaction should enter knockdown")
		stepFrames(f, CFG.KNOCKDOWN_FRAMES)
		assert(f:getState() == "Knockdown", "the last knockdown frame is still knockdown")
		f:step()
		assert(f:getState() == "Getup", "the frame after knockdown is getup")
		assert(f:isInvulnerable() == true, "getup is invulnerable: no wake-up meaty")
		stepFrames(f, CFG.GETUP_FRAMES)
		assert(f:getState() == "Getup", "the last getup frame is still getup")
		f:step()
		assert(f:getState() == "Idle", "the frame after getup is free")
		assert(f:isInvulnerable() == false, "a standing fighter is hittable again")
	end,

	["blockstun holds blocking and recovers like hitstun"] = function()
		local f = newFighter()
		f:applyReaction(BLOCKED) -- 9 frames
		assert(f:getState() == "Blockstun", "the blocked reaction should enter blockstun")
		assert(f:isBlockingNow() == true, "blockstun still counts as blocking: block strings hold")
		stepFrames(f, 9)
		assert(f:getState() == "Blockstun", "the 9th blockstun frame is still blockstun")
		f:step()
		assert(f:getState() == "Idle", "the frame after blockstun is free")
	end,

	["hitstop freezes the frame counter and keeps buffered inputs fresh"] = function()
		local f = newFighter()
		f:pushInput("Jab")
		stepFrames(f, 6) -- frame 6: mid-active
		f:applyHitstop(6)
		stepFrames(f, 6)
		assert(f:getFrame() == 6, "six hitstop frames must not advance the move")
		assert(f:getPhase() == "Active", "the active window stretches across hitstop")
		f:pushInput("Sweep") -- pressed during the freeze, stamped at the frozen clock
		f:step() -- frame 7: the last active frame
		assert(f:getMoveId() == "Jab", "the hitstop must not silently cancel the move")
		f:step() -- frame 8: the cancel window opens and the press is still fresh
		assert(f:getMoveId() == "Sweep", "the freeze-time press cancels once play resumes")
		assert(f:getFrame() == 1, "the cancel starts the follow-up fresh")
	end,

	["crouching changes stance and the hurtbox profile"] = function()
		local f = newFighter()
		f:setHolds(false, true)
		f:step()
		assert(f:getState() == "Crouching", "holding crouch should enter the crouch state")
		assert(f:getStance() == "Crouching", "the stance follows the state")
		assert(f:getHurtboxProfileKey() == "Crouching", "crouching must use the shrunken profile")
		f:pushInput("Sweep")
		f:step()
		assert(f:getMoveId() == "Sweep", "a crouch-legal move starts from crouch")
	end,

	["airborne fighters use the Airborne profile and cannot start ground moves"] = function()
		local f = newFighter()
		f:setAirborne(true)
		f:step()
		assert(f:getState() == "Airborne", "leaving the ground should enter the airborne state")
		assert(f:getHurtboxProfileKey() == "Airborne", "airborne fighters use the Airborne profile")
		f:pushInput("Jab") -- Standing and Crouching only
		f:step()
		assert(f:getMoveId() == nil, "a ground move must not start in the air")
		f:pushInput("Dive") -- Airborne-legal
		f:step()
		assert(f:getMoveId() == "Dive", "an airborne-legal move starts in the air")
	end,

	["blocking engages while held, drops when released, and attacks come out of it"] = function()
		local f = newFighter()
		f:setHolds(true, false)
		f:step()
		assert(f:getState() == "Blocking", "holding block should enter the block state")
		assert(f:isBlockingNow() == true, "the blocking state reads as blocking")
		assert(f:getHurtboxProfileKey() == "Standing", "standing block keeps the standing profile")
		f:pushInput("Jab")
		f:step()
		assert(f:getMoveId() == "Jab", "an attack must come out of block")
		f:setHolds(false, false)
		stepFrames(f, 16)
		f:step()
		assert(f:getState() == "Idle", "control returns unblocked when the move ends")
	end,

	["a crouch-block keeps the low profile"] = function()
		local f = newFighter()
		f:setHolds(true, true)
		f:step()
		assert(f:getState() == "Blocking", "block takes precedence over crouch as a state")
		assert(f:getHurtboxProfileKey() == "Crouching", "crouch-block uses the crouching box")
	end,

	["armor eats the state change but not the contact"] = function()
		local f = newFighter()
		f:pushInput("Shoulder")
		stepFrames(f, 3) -- frame 3: inside the 12 armor frames
		assert(f:isArmored() == true, "precondition: Shoulder is armored this early")
		local resolved = HitResolver.resolve(CFG.Moves.Heavy, f, true)
		assert(resolved.Outcome == "Armored", "the resolver routes an armored defender away from Hit")
		local changed = f:applyReaction(resolved)
		assert(changed == false, "an Armored outcome changes no state")
		assert(f:getState() == "Attacking", "the armored move continues")
		assert(f:getMoveId() == "Shoulder", "the armored move is still Shoulder")
	end,

	["armor expires with its frames"] = function()
		local f = newFighter()
		f:pushInput("Shoulder")
		stepFrames(f, 13) -- frame 13: past the 12 armor frames
		assert(f:isArmored() == false, "armor must expire with its frames")
		local resolved = HitResolver.resolve(CFG.Moves.Heavy, f, true)
		assert(resolved.Outcome == "Hit", "past its armor frames the move takes the hit")
		local changed = f:applyReaction(resolved)
		assert(changed == true, "an unarmored hit changes the state")
		assert(f:getState() == "Hitstun", "the expired armor leaves the fighter stunned")
	end,

	["an unknown move name never starts anything"] = function()
		local f = newFighter()
		f:pushInput("NotAMove")
		f:step()
		assert(f:getState() == "Idle", "a name with no data behind it must be ignored")
	end,
}
