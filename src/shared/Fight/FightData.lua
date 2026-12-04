--!strict
-- Frame data and every fighting tunable. The modules beside this file are
-- code; the numbers live here so a balance pass is a data edit, never a code
-- edit.
--
-- Frames are counted at 60 fps on the server's fixed step (FightRunner).
-- Move timelines mirror the animation clips: a clip is authored so its
-- keyframes land on these counts, which is what makes "the hitbox exists
-- only during the active window" true in the world and not just in data.
-- Moves gain an AnimationId field when clips exist; FightControls reads it.

local FightData = {}

-- =========================================================================
-- GLOBALS
-- =========================================================================

FightData.FRAME_RATE = 60

-- Pressed inputs stay consumable this many frames after arrival. The server
-- is authoritative, so every press carries 100ms or more of latency: 1-2
-- frame links are unworkable by design. Ten frames (~167ms) makes 5+ frame
-- gaps land reliably. Design rule: no mechanic may depend on tighter timing.
FightData.INPUT_BUFFER_FRAMES = 10

-- A knocked-down fighter stays down this long, then gets up (still
-- invulnerable) for GETUP_FRAMES more.
FightData.KNOCKDOWN_FRAMES = 40
FightData.GETUP_FRAMES = 14

-- 16 is the engine default the rest of the codebase already assumes
-- (MatchSession, CardServer, CombatState).
FightData.COMBAT_WALK_SPEED = 16
FightData.BLOCK_WALK_SPEED = 6

-- =========================================================================
-- HURTBOX PROFILES
-- =========================================================================

-- AABB extents in studs around the character's root part. X = right, Y = up,
-- Z = behind (the Roblox look vector points along -Z). Scalars only:
-- FightRunner builds the world-space box at the Instance edge, which keeps
-- this module loadable by the Lune specs.
FightData.HurtboxProfiles = {
	Standing = { OffsetY = 0, SizeX = 4, SizeY = 6, SizeZ = 4 },
	Crouching = { OffsetY = -1, SizeX = 4, SizeY = 4, SizeZ = 4 },
	Airborne = { OffsetY = 0, SizeX = 4, SizeY = 6, SizeZ = 4 },
	Knockdown = { OffsetY = -2.2, SizeX = 5, SizeY = 1.6, SizeZ = 7 },
}

-- =========================================================================
-- MOVES
-- =========================================================================

-- Frame counting: the frame an input lands is frame 1 of the move. Frames
-- 1..StartupFrames are startup, the next ActiveFrames are active (the only
-- window the hitbox exists), the rest are recovery. Cancels name a window in
-- move frames during which those follow-ups may interrupt.
FightData.Moves = {
	Jab = {
		StartupFrames = 4,
		ActiveFrames = 3,
		RecoveryFrames = 9,
		Level = "Mid",
		Damage = 5,
		HitstunFrames = 13,
		BlockstunFrames = 9,
		HitstopFrames = 6,
		Knockback = { Forward = 10, Up = 3 },
		BlockKnockback = { Forward = 4, Up = 0 },
		Knockdown = false,
		Hitbox = { OffsetX = 0, OffsetY = 0, OffsetZ = -3.2, SizeX = 3.2, SizeY = 3.2, SizeZ = 3.5 },
		AllowedFrom = { "Standing", "Crouching" },
		Cancels = { { FromFrame = 8, ToFrame = 12, Into = { "Sweep" } } },
		ArmorFrames = 0,
	},

	Heavy = {
		StartupFrames = 11,
		ActiveFrames = 4,
		RecoveryFrames = 20,
		Level = "Mid",
		Damage = 14,
		HitstunFrames = 22,
		BlockstunFrames = 14,
		HitstopFrames = 10,
		Knockback = { Forward = 26, Up = 8 },
		BlockKnockback = { Forward = 8, Up = 0 },
		Knockdown = false,
		Hitbox = { OffsetX = 0, OffsetY = 0, OffsetZ = -4, SizeX = 3.5, SizeY = 4, SizeZ = 4.5 },
		AllowedFrom = { "Standing" },
		ArmorFrames = 0,
	},

	Sweep = {
		StartupFrames = 9,
		ActiveFrames = 3,
		RecoveryFrames = 22,
		Level = "Low",
		Damage = 9,
		HitstunFrames = 18,
		BlockstunFrames = 12,
		HitstopFrames = 8,
		Knockback = { Forward = 14, Up = 2 },
		BlockKnockback = { Forward = 4, Up = 0 },
		Knockdown = true,
		Hitbox = { OffsetX = 0, OffsetY = -1.5, OffsetZ = -3, SizeX = 3.2, SizeY = 2.2, SizeZ = 4 },
		AllowedFrom = { "Standing", "Crouching" },
		ArmorFrames = 0,
	},

	Launcher = {
		StartupFrames = 12,
		ActiveFrames = 4,
		RecoveryFrames = 22,
		Level = "Mid",
		Damage = 10,
		HitstunFrames = 24,
		BlockstunFrames = 12,
		HitstopFrames = 8,
		Knockback = { Forward = 6, Up = 30 },
		BlockKnockback = { Forward = 2, Up = 0 },
		Knockdown = false,
		Hitbox = { OffsetX = 0, OffsetY = 0.5, OffsetZ = -3.4, SizeX = 3.2, SizeY = 4.5, SizeZ = 3.5 },
		AllowedFrom = { "Standing" },
		ArmorFrames = 0,
	},

	-- Armor trades damage taken for the move continuing: frames
	-- 1..ArmorFrames absorb one hit without a state change.
	Shoulder = {
		StartupFrames = 14,
		ActiveFrames = 5,
		RecoveryFrames = 20,
		Level = "Mid",
		Damage = 12,
		HitstunFrames = 20,
		BlockstunFrames = 12,
		HitstopFrames = 8,
		Knockback = { Forward = 20, Up = 5 },
		BlockKnockback = { Forward = 6, Up = 0 },
		Knockdown = false,
		Hitbox = { OffsetX = 0, OffsetY = 0, OffsetZ = -2, SizeX = 3.5, SizeY = 4, SizeZ = 3 },
		AllowedFrom = { "Standing" },
		ArmorFrames = 12,
	},
}

-- =========================================================================
-- CLIENT BINDINGS
-- =========================================================================

-- Physical inputs, client side. Move names double as input names; each
-- string is parsed by FightControls into a key or mouse button. Mouse
-- buttons are "MouseButton1" style; keys are KeyCode names like "E".
FightData.ClientBindings = {
	MoveKeys = {
		Jab = { "MouseButton1", "E" },
		Heavy = { "R" },
		Sweep = { "F" },
		Launcher = { "Q" },
		Shoulder = { "T" },
	},
	BlockKey = "LeftControl",
	CrouchKey = "C",
}

return FightData
