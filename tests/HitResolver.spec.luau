--!strict
-- Pins the contact rules: what a landed hitbox means for each defender
-- state. Where the check order changes an outcome, the order is pinned too.
local HitResolver = require("../src/shared/Fight/HitResolver")

local MOVE = {
	Level = "Mid",
	Damage = 7,
	HitstunFrames = 13,
	BlockstunFrames = 9,
	HitstopFrames = 6,
	Knockback = { Forward = 10, Up = 3 },
	BlockKnockback = { Forward = 4, Up = 0 },
	Knockdown = false,
}

local function defender(opts)
	local profile = opts.profile or "Standing"
	return {
		isInvulnerable = function()
			return opts.invulnerable == true
		end,
		isArmored = function()
			return opts.armored == true
		end,
		isBlockingNow = function()
			return opts.blocking == true
		end,
		getHurtboxProfileKey = function()
			return profile
		end,
	}
end

local function variant(overrides)
	local out = table.clone(MOVE)
	for key, value in overrides do
		out[key] = value
	end
	return out
end

return {
	["a downed or rising fighter is unhittable"] = function()
		local out = HitResolver.resolve(MOVE, defender({ invulnerable = true }), true)
		assert(out.Outcome == "Invulnerable", "knockdown and getup must eat the contact")
		assert(out.Damage == 0 and out.HitstunFrames == 0 and out.Knockback.Forward == 0,
			"an unhittable fighter takes nothing at all")
	end,

	["a High attack sails over a crouching fighter"] = function()
		local high = variant({ Level = "High" })
		local out = HitResolver.resolve(high, defender({ profile = "Crouching" }), true)
		assert(out.Outcome == "LevelMiss", "a High attack must whiff over a crouch")
		assert(out.Damage == 0, "a whiffed level does no damage")
	end,

	["a Mid attack reaches a crouching fighter"] = function()
		local out = HitResolver.resolve(MOVE, defender({ profile = "Crouching" }), true)
		assert(out.Outcome == "Hit", "a Mid attack must reach a crouching fighter")
		assert(out.Damage == 7, "the crouching fighter takes the move's damage")
	end,

	["a Low attack misses the airborne"] = function()
		local low = variant({ Level = "Low" })
		local out = HitResolver.resolve(low, defender({ profile = "Airborne" }), true)
		assert(out.Outcome == "LevelMiss", "a Low attack must sweep under an airborne fighter")
	end,

	["armor takes the damage but holds the state"] = function()
		local out = HitResolver.resolve(MOVE, defender({ armored = true }), true)
		assert(out.Outcome == "Armored", "an armored defender must not take a reaction")
		assert(out.Damage == 7, "armor does not reduce the damage, it removes the flinch")
		assert(out.HitstunFrames == 0, "an armored fighter does not stagger")
		assert(out.Knockback.Forward == 0, "an armored fighter is not pushed")
	end,

	["blocking toward the attacker turns the hit into blockstun"] = function()
		local out = HitResolver.resolve(MOVE, defender({ blocking = true }), true)
		assert(out.Outcome == "Blocked", "a front hit on a blocker must be blocked")
		assert(out.Damage == 0, "a manual block takes no damage")
		assert(out.BlockstunFrames == 9, "the blocker staggers for the move's blockstun")
		assert(out.Knockback.Forward == 4, "block pushback comes from BlockKnockback")
	end,

	["a cross-up lands: blocking away from the attacker does not guard"] = function()
		local out = HitResolver.resolve(MOVE, defender({ blocking = true }), false)
		assert(out.Outcome == "Hit", "a hit from behind must beat the block")
		assert(out.Damage == 7, "the cross-up deals full damage")
	end,

	["a clean hit passes the reaction package through"] = function()
		local launcher = variant({ Knockdown = true, Knockback = { Forward = 6, Up = 30 } })
		local out = HitResolver.resolve(launcher, defender({}), true)
		assert(out.Outcome == "Hit", "a clean contact on a standing fighter must hit")
		assert(out.Damage == 7, "damage passes through from the move")
		assert(out.HitstunFrames == 13, "hitstun passes through from the move")
		assert(out.Knockdown == true, "the knockdown flag passes through from the move")
		assert(out.HitstopFrames == 6, "hitstop passes through from the move")
		assert(out.Knockback.Up == 30, "the knockback vector passes through from the move")
	end,

	["blocked hitstop is shorter than a clean hit's, but never zero"] = function()
		local clean = HitResolver.resolve(MOVE, defender({}), true)
		local blocked = HitResolver.resolve(MOVE, defender({ blocking = true }), true)
		assert(blocked.HitstopFrames < clean.HitstopFrames, "a block must not freeze like a hit")
		assert(blocked.HitstopFrames >= 2, "but it must still read as a block")
	end,

	["invulnerability is decided before blocking"] = function()
		local out = HitResolver.resolve(MOVE, defender({ invulnerable = true, blocking = true }), true)
		assert(out.Outcome == "Invulnerable", "a blocking fighter who is down is still unhittable")
	end,

	["a High attack whiffs over a crouch-blocker: level is decided before block"] = function()
		local high = variant({ Level = "High" })
		local out = HitResolver.resolve(high, defender({ profile = "Crouching", blocking = true }), true)
		assert(out.Outcome == "LevelMiss", "the level check must run before the block check")
	end,
}
