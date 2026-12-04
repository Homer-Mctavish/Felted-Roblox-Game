--!strict
-- Pins FightData's invariants: the shape every module in Fight/ assumes, and
-- the design decisions a balance retune must consciously break.
local FightData = require("../src/shared/Fight/FightData")

local VALID_LEVELS = { High = true, Mid = true, Low = true }
local VALID_PROFILES = { Standing = true, Crouching = true, Airborne = true, Knockdown = true }
local VALID_STANCES = { Standing = true, Crouching = true, Airborne = true }

return {
	["every move has positive startup, active and recovery frames"] = function()
		for name, move in FightData.Moves do
			assert(move.StartupFrames >= 1, ("%s startup must be at least 1"):format(name))
			assert(move.ActiveFrames >= 1, ("%s active must be at least 1"):format(name))
			assert(move.RecoveryFrames >= 1, ("%s recovery must be at least 1"):format(name))
		end
	end,

	["every move carries a full reaction package and a hitbox"] = function()
		for name, move in FightData.Moves do
			assert(move.Damage >= 0, ("%s damage must be >= 0"):format(name))
			assert(move.HitstunFrames >= 1, ("%s hitstun must be at least 1"):format(name))
			assert(move.BlockstunFrames >= 1, ("%s blockstun must be at least 1"):format(name))
			assert(move.HitstopFrames >= 1, ("%s hitstop must be at least 1"):format(name))
			assert(move.Knockback and move.Knockback.Forward >= 0 and move.Knockback.Up >= 0,
				("%s knockback must be a nonnegative vector"):format(name))
			assert(move.BlockKnockback ~= nil, ("%s needs BlockKnockback for block pushback"):format(name))
			assert(move.Hitbox ~= nil, ("%s needs a hitbox or it can never connect"):format(name))
		end
	end,

	["hit levels are only High, Mid or Low"] = function()
		for name, move in FightData.Moves do
			assert(VALID_LEVELS[move.Level] == true, ("%s has level '%s'"):format(name, tostring(move.Level)))
		end
	end,

	["allowed stances are only Standing, Crouching or Airborne"] = function()
		for name, move in FightData.Moves do
			for _, stance in move.AllowedFrom or {} do
				assert(VALID_STANCES[stance] == true,
					("%s allows unknown stance '%s'"):format(name, tostring(stance)))
			end
		end
	end,

	["cancel windows only name moves that exist"] = function()
		for name, move in FightData.Moves do
			for _, cancel in move.Cancels or {} do
				assert(cancel.FromFrame <= cancel.ToFrame,
					("%s has an empty cancel window"):format(name))
				for _, into in cancel.Into do
					assert(FightData.Moves[into] ~= nil,
						("%s cancels into unknown move '%s'"):format(name, tostring(into)))
				end
			end
		end
	end,

	["the input buffer is at least five frames: no frame-tight links"] = function()
		-- The server is authoritative; tighter links than this do not
		-- survive real latency and must not be designed in.
		assert(FightData.INPUT_BUFFER_FRAMES >= 5, "the buffer window must be 5+ frames")
	end,

	["hurtbox profiles cover all four vulnerability states with real sizes"] = function()
		for key, profile in FightData.HurtboxProfiles do
			assert(VALID_PROFILES[key] == true, ("unknown profile '%s'"):format(key))
			assert(profile.SizeX > 0 and profile.SizeY > 0 and profile.SizeZ > 0,
				("%s hurtbox must have positive extents"):format(key))
		end
		for _, key in { "Standing", "Crouching", "Airborne", "Knockdown" } do
			assert(FightData.HurtboxProfiles[key] ~= nil, ("missing profile '%s'"):format(key))
		end
	end,

	["crouching shrinks the hurtbox and knockdown flattens it"] = function()
		local standing = FightData.HurtboxProfiles.Standing
		local crouching = FightData.HurtboxProfiles.Crouching
		local knockdown = FightData.HurtboxProfiles.Knockdown
		assert(crouching.SizeY < standing.SizeY, "crouching must be harder to hit high")
		assert(knockdown.SizeY < crouching.SizeY, "knockdown must be the flattest profile")
	end,
}
