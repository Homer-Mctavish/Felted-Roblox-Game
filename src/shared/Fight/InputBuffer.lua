--!strict
-- Pure input ring buffer. Attack presses are edge events: the client fires
-- one remote per press, the server stamps it with the fighter's frame clock,
-- and it stays consumable for a fixed window. Generous buffering is the
-- designed compensation for server-side input latency: no rollback, no
-- 1-frame links, a press within the window lands on the first frame the
-- state machine can accept it.

local InputBuffer = {}
InputBuffer.__index = InputBuffer

-- A held key would flood the buffer if the client ever regressed to sending
-- level events; this keeps a hostile or buggy client bounded either way.
local MAX_ENTRIES = 8

export type InputBuffer = typeof(setmetatable(
	{} :: { window: number, entries: { { name: string, frame: number } } },
	InputBuffer
))

function InputBuffer.new(windowFrames: number): InputBuffer
	assert(windowFrames >= 1, "InputBuffer window must be at least one frame")
	return setmetatable({ window = windowFrames, entries = {} }, InputBuffer)
end

--[[
	Record a press at `frame` (the fighter's frame clock).
]]
function InputBuffer:push(name: string, frame: number)
	if #self.entries >= MAX_ENTRIES then
		table.remove(self.entries, 1)
	end
	table.insert(self.entries, { name = name, frame = frame })
end

--[[
	Entries still inside the window at `nowFrame`, oldest first: the order
	the state machine should try them.
]]
function InputBuffer:pending(nowFrame: number): { string }
	local out = {}
	for _, entry in self.entries do
		if nowFrame - entry.frame <= self.window then
			table.insert(out, entry.name)
		end
	end
	return out
end

--[[
	Drop the first buffered entry with this name: the one being consumed.
	Other inputs stay buffered, because a press meant for after the current
	move should not be eaten by it.
]]
function InputBuffer:consume(name: string): boolean
	for i, entry in self.entries do
		if entry.name == name then
			table.remove(self.entries, i)
			return true
		end
	end
	return false
end

function InputBuffer:clear()
	table.clear(self.entries)
end

return InputBuffer
