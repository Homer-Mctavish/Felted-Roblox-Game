--!strict
-- Pins the buffer window: the latency compensation that makes
-- server-authoritative input feel responsive. The boundary of the window is
-- the whole question here.
local InputBuffer = require("../src/shared/Fight/InputBuffer")

local WINDOW = 10

local function newBuffer()
	return InputBuffer.new(WINDOW)
end

return {
	["an input is consumable for exactly the window frames"] = function()
		local b = newBuffer()
		b:push("Jab", 5)
		local atWindow = b:pending(15)
		assert(#atWindow == 1 and atWindow[1] == "Jab", "an age equal to the window must count")
		local pastWindow = b:pending(16)
		assert(#pastWindow == 0, "an age past the window must expire")
	end,

	["pending returns oldest first"] = function()
		local b = newBuffer()
		b:push("Jab", 0)
		b:push("Heavy", 0)
		b:push("Sweep", 0)
		local pending = b:pending(0)
		assert(pending[1] == "Jab" and pending[2] == "Heavy" and pending[3] == "Sweep",
			"the machine must try presses in the order they arrived")
	end,

	["consume removes only the first matching entry"] = function()
		local b = newBuffer()
		b:push("Jab", 0)
		b:push("Heavy", 0)
		b:push("Jab", 0)
		assert(b:consume("Jab") == true, "consuming a buffered name must report success")
		local pending = b:pending(0)
		assert(#pending == 2 and pending[1] == "Heavy" and pending[2] == "Jab",
			"the second Jab press must survive for its own landing")
		assert(b:consume("Sweep") == false, "consuming a name that was never pressed must report failure")
	end,

	["a full buffer drops the oldest, not the newest"] = function()
		local b = newBuffer()
		for i = 1, 12 do
			b:push(("m%d"):format(i), 0)
		end
		local pending = b:pending(0)
		assert(#pending == 8, ("expected the buffer capped at 8, got %d"):format(#pending))
		assert(pending[1] == "m5", "the oldest entries are the ones dropped")
		assert(pending[8] == "m12", "the newest press must survive a full buffer")
	end,

	["clear empties everything"] = function()
		local b = newBuffer()
		b:push("Jab", 0)
		b:clear()
		assert(#b:pending(0) == 0, "clear must leave nothing pending")
	end,
}
