--!strict
-- CustomAnims spec: pins the card→clip contract and the punch's structure.
-- A card whose AnimationId is a clip name that doesn't resolve would play
-- instantly with no animation and no lock — a silent gameplay change, not
-- a cosmetic one, so the contract is worth a spec.

local CustomAnims = require("../src/shared/CustomAnims")

-- CardData's FX blocks construct Roblox datatypes (Vector3, Color3,
-- ColorSequence) at module scope; Lune has no such globals. Inject inert
-- stand-ins so the card table itself loads — this spec only reads
-- AnimationId fields, the FX values are opaque data.
-- selene: allow(incorrect_standard_library_use)
Vector3 = {
	new = function(x, y, z)
		return { X = x, Y = y, Z = z }
	end,
}
-- selene: allow(incorrect_standard_library_use)
Color3 = {
	fromRGB = function(r, g, b)
		return { R = r, G = g, B = b }
	end,
}
-- selene: allow(incorrect_standard_library_use)
ColorSequence = {
	new = function(...)
		return { keypoints = { ... } }
	end,
}
-- selene: allow(incorrect_standard_library_use)
ColorSequenceKeypoint = {
	new = function(t, c)
		return { Time = t, Value = c }
	end,
}

local CardData = require("../src/shared/CardData")

return {
	["validate reports no structural errors"] = function()
		local errors = CustomAnims.validate()
		assert(#errors == 0, table.concat(errors, "; "))
	end,

	["every non-cloud AnimationId in CardData resolves to a clip"] = function()
		for cardName, card in pairs(CardData) do
			if type(card) == "table" and type(card.AnimationId) == "string" then
				if not card.AnimationId:find("^rbxassetid://") then
					assert(
						CustomAnims.getClip(card.AnimationId) ~= nil,
						("card '%s' references missing clip '%s'"):format(
							tostring(cardName),
							tostring(card.AnimationId)
						)
					)
				end
			end
		end
	end,

	["the Strike card plays the Punch clip"] = function()
		assert(CardData.Strike.AnimationId == "Punch", "Strike's AnimationId drifted from Punch")
	end,

	["the Dodge card plays the Dodge clip"] = function()
		assert(CardData.Dodge.AnimationId == "Dodge", "Dodge's AnimationId drifted from Dodge")
	end,

	["the dodge is a 0.5s clip with a contact-ordered spine"] = function()
		local dodge = CustomAnims.getClip("Dodge")
		assert(dodge ~= nil, "Dodge clip missing")
		local kfs = dodge.Keyframes
		assert(kfs[1].t == 0, "first keyframe must be t=0")
		assert(math.abs(kfs[#kfs].t - 0.5) < 0.001, "dodge must last 0.5s")
		for i = 2, #kfs do
			assert(kfs[i].t > kfs[i - 1].t, ("keyframe %d out of order"):format(i))
		end
	end,

	["the dodge carries its evade marker at the snap-back"] = function()
		local dodge = CustomAnims.getClip("Dodge")
		local found = false
		for _, k in ipairs(dodge.Keyframes) do
			if k.m and table.find(k.m, "evade") and math.abs(k.t - 0.2) < 0.001 then
				found = true
			end
		end
		assert(found, "no 'evade' marker at t=0.2")
	end,

	["the dodge opens in the same guard as the punch so cards chain"] = function()
		-- Both clips begin from one stance; a mismatch would pop between cards.
		local punchGuard = CustomAnims.getClip("Punch").Keyframes[1].poses
		local dodgeGuard = CustomAnims.getClip("Dodge").Keyframes[1].poses
		for part, pose in pairs(punchGuard) do
			local other = dodgeGuard[part]
			assert(other ~= nil, ("dodge guard is missing '%s'"):format(part))
			for axis = 1, 3 do
				assert(
					math.abs(pose.r[axis] - other.r[axis]) < 0.01,
					("guard '%s' r[%d] differs between punch and dodge"):format(part, axis)
				)
			end
		end
	end,

	["the dodge returns to its opening guard"] = function()
		local dodge = CustomAnims.getClip("Dodge")
		local first, last = dodge.Keyframes[1].poses, dodge.Keyframes[#dodge.Keyframes].poses
		for part, pose in pairs(first) do
			local other = last[part]
			assert(other ~= nil, ("guard pose '%s' missing at end"):format(part))
			if pose.r and other.r then
				for axis = 1, 3 do
					assert(
						math.abs(pose.r[axis] - other.r[axis]) < 0.01,
						("guard '%s' r[%d] differs between start and end"):format(part, axis)
					)
				end
			end
		end
	end,

	["the punch is a 0.5s clip rooted at t=0 with strictly ordered keyframes"] = function()
		local punch = CustomAnims.getClip("Punch")
		assert(punch ~= nil, "Punch clip missing")
		local kfs = punch.Keyframes
		assert(kfs[1].t == 0, "first keyframe must be t=0")
		assert(math.abs(kfs[#kfs].t - 0.5) < 0.001, ("punch must last 0.5s, got %.2f"):format(kfs[#kfs].t))
		for i = 2, #kfs do
			assert(kfs[i].t > kfs[i - 1].t, ("keyframe %d out of order"):format(i))
		end
	end,

	["the punch carries a contact marker"] = function()
		-- The 'hit' marker is the timing hook future FX/hit-sync will read;
		-- losing it silently would desync presentation from frame data.
		local punch = CustomAnims.getClip("Punch")
		local found = false
		for _, k in ipairs(punch.Keyframes) do
			if k.m then
				for _, marker in ipairs(k.m) do
					if marker == "hit" then
						found = true
					end
				end
			end
		end
		assert(found, "no 'hit' marker in any keyframe")
	end,

	["the punch starts and ends in the same guard (chains into itself)"] = function()
		local punch = CustomAnims.getClip("Punch")
		local first, last = punch.Keyframes[1].poses, punch.Keyframes[#punch.Keyframes].poses
		for part, pose in pairs(first) do
			local other = last[part]
			assert(other ~= nil, ("guard pose '%s' missing at end"):format(part))
			if pose.r and other.r then
				for axis = 1, 3 do
					assert(
						math.abs(pose.r[axis] - other.r[axis]) < 0.01,
						("guard '%s' r[%d] differs between start and end"):format(part, axis)
					)
				end
			end
		end
	end,
}
