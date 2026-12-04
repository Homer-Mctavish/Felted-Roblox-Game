--!strict
-- HitResolver: what a landed hitbox MEANS for the defender, as a pure
-- function of move data and defender state. Spatial overlap (does the box
-- touch the body) is the engine's job in FightRunner; this is the rules
-- layer the state machine consumes: invulnerability, hit levels against
-- stance, armor, and block direction.
--
-- Pure Luau, same contract as its siblings: config in, decision out, no
-- Instances and no requires, so Lune specs load it directly.

local HitResolver = {}

export type MoveDef = {
	Level: string,
	Damage: number,
	HitstunFrames: number,
	BlockstunFrames: number,
	HitstopFrames: number,
	Knockback: { Forward: number, Up: number },
	BlockKnockback: { Forward: number, Up: number }?,
	Knockdown: boolean?,
}

-- Structural interface over any fighter state machine. Selves are `any` so
-- a metatable-typed FSM satisfies it without circular self types.
export type Defender = {
	isInvulnerable: (self: any) -> boolean,
	isArmored: (self: any) -> boolean,
	isBlockingNow: (self: any) -> boolean,
	getHurtboxProfileKey: (self: any) -> string,
}

export type OutcomeKind = "Hit" | "Blocked" | "Armored" | "Invulnerable" | "LevelMiss"

export type Outcome = {
	Outcome: OutcomeKind,
	Damage: number,
	HitstunFrames: number,
	BlockstunFrames: number,
	HitstopFrames: number,
	Knockback: { Forward: number, Up: number },
	Knockdown: boolean,
}

local NO_KNOCKBACK = { Forward = 0, Up = 0 }

local function contact(outcome: OutcomeKind, damage: number, hitstun: number, blockstun: number, hitstop: number, knockback: { Forward: number, Up: number }, knockdown: boolean): Outcome
	return {
		Outcome = outcome,
		Damage = damage,
		HitstunFrames = hitstun,
		BlockstunFrames = blockstun,
		HitstopFrames = hitstop,
		Knockback = knockback,
		Knockdown = knockdown,
	}
end

--[[
	Resolve one hitbox contact. `defender` is any fighter state machine with
	Defender's shape (the FSM passes itself; metatype matching cannot check
	that here, the specs do). `defenderFacingAttacker` is true when the
	attacker stands in front of the defender: blocking only guards the
	front, so a cross-up lands clean. Check order is part of the rules:
	invulnerability, then hit level against stance, then armor, then block.
]]
function HitResolver.resolve(move: MoveDef, defender: any, defenderFacingAttacker: boolean): Outcome
	if defender:isInvulnerable() then
		return contact("Invulnerable", 0, 0, 0, 0, NO_KNOCKBACK, false)
	end

	local profile = defender:getHurtboxProfileKey()
	local level = move.Level
	-- High sails over a crouching fighter; Low sweeps under an airborne one
	if (level == "High" and profile == "Crouching") or (level == "Low" and profile == "Airborne") then
		return contact("LevelMiss", 0, 0, 0, 0, NO_KNOCKBACK, false)
	end

	if defender:isArmored() then
		-- armor trades damage taken for the move continuing
		return contact("Armored", move.Damage, 0, 0, 0, NO_KNOCKBACK, false)
	end

	if defender:isBlockingNow() and defenderFacingAttacker then
		-- blocked contacts hit about half as hard, but never zero: a block
		-- needs its own freeze to read as a block
		local hitstop = math.max(2, math.floor(move.HitstopFrames / 2))
		return contact("Blocked", 0, 0, move.BlockstunFrames, hitstop, move.BlockKnockback or NO_KNOCKBACK, false)
	end

	return contact(
		"Hit",
		move.Damage,
		move.HitstunFrames,
		move.BlockstunFrames,
		move.HitstopFrames,
		move.Knockback,
		move.Knockdown == true
	)
end

return HitResolver
