--!strict
-- Client half of fighting: capture input, ship presses and hold states to
-- the server, and mirror the server's authoritative state machine as
-- animation. It never decides outcomes: the server owns hits, the client
-- owns display.
--
-- TODO(studio-blocked): no animation assets exist yet, so state changes are
-- invisible. Author clips whose keyframes land on FightData's frame counts,
-- add each move's AnimationId to FightData, and play them here. Local input
-- prediction, so swings start before the server echo arrives, and touch
-- buttons for mobile are playtest decisions too.

local ContextActionService = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FightData = require(ReplicatedStorage.Modules.Fight.FightData)

local Remotes = ReplicatedStorage.Remotes
local FightInput = Remotes.FightInput
local FightState = Remotes.FightState

-- Enum members cannot be indexed by a runtime string under strict types, so
-- the parse table is written out. A binding name missing from here warns
-- once at bind time instead of failing silently.
local MOUSE_BUTTONS: { [string]: Enum.UserInputType } = {
	MouseButton1 = Enum.UserInputType.MouseButton1,
	MouseButton2 = Enum.UserInputType.MouseButton2,
	MouseButton3 = Enum.UserInputType.MouseButton3,
}

local KEY_CODES: { [string]: Enum.KeyCode } = {
	C = Enum.KeyCode.C,
	E = Enum.KeyCode.E,
	F = Enum.KeyCode.F,
	Q = Enum.KeyCode.Q,
	R = Enum.KeyCode.R,
	T = Enum.KeyCode.T,
	LeftControl = Enum.KeyCode.LeftControl,
}

local function parseBinding(binding: string): (Enum.UserInputType | Enum.KeyCode)?
	local button = MOUSE_BUTTONS[binding]
	if button then
		return button
	end
	return KEY_CODES[binding]
end

local function sendMove(moveName: string)
	FightInput:FireServer({ Kind = "Move", Name = moveName })
end

-- =========================================================================
-- MOVE BINDINGS
-- =========================================================================

-- the cast settles the heterogeneous literal-keyed table into a map the
-- iterator can type
local moveKeys = FightData.ClientBindings.MoveKeys :: { [string]: { string } }
for moveName, bindings in moveKeys do
	local inputs = {}
	for _, binding in bindings do
		local parsed = parseBinding(binding)
		if parsed then
			table.insert(inputs, parsed)
		else
			warn(("[FightControls] unknown binding '%s' for %s"):format(binding, moveName))
		end
	end
	if #inputs > 0 then
		ContextActionService:BindAction(("Fight%s"):format(moveName), function(_, inputState)
			if inputState == Enum.UserInputState.Begin then
				sendMove(moveName)
			end
			-- Pass: the click still reaches the card UI, which owns its own
			-- input
			return Enum.ContextActionResult.Pass
		end, false, table.unpack(inputs))
	end
end

-- =========================================================================
-- HOLD BINDINGS (block, crouch)
-- =========================================================================

local blockHeld = false
local crouchHeld = false

local function sendHolds()
	FightInput:FireServer({ Kind = "Holds", Block = blockHeld, Crouch = crouchHeld })
end

local function bindHold(actionName: string, key: Enum.KeyCode, onBegin: () -> (), onEnd: () -> ())
	ContextActionService:BindAction(actionName, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			onBegin()
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			onEnd()
		end
		sendHolds()
		return Enum.ContextActionResult.Pass
	end, false, key)
end

local function parseKey(binding: string): Enum.KeyCode?
	return KEY_CODES[binding]
end

local blockKey = parseKey(FightData.ClientBindings.BlockKey)
if blockKey then
	bindHold("FightBlock", blockKey, function()
		blockHeld = true
	end, function()
		blockHeld = false
	end)
end

local crouchKey = parseKey(FightData.ClientBindings.CrouchKey)
if crouchKey then
	bindHold("FightCrouch", crouchKey, function()
		crouchHeld = true
	end, function()
		crouchHeld = false
	end)
end

-- =========================================================================
-- STATE MIRROR
-- =========================================================================

--[[
	The animation seam. The server has already changed state when this
	arrives; nothing here may decide anything, only display it.
	TODO(studio-blocked): on Attacking, play the move's clip (keyed by
	moveId, priority Action) and stop it on any other state; the frame data
	in FightData is what the clips are authored against.
]]
FightState.OnClientEvent:Connect(function(msg)
	if typeof(msg) ~= "table" then
		return
	end
	local who = msg.player
	if typeof(who) ~= "Instance" or not who:IsA("Player") then
		return
	end
	-- Display only. Nothing renders yet; see the TODO above.
end)
