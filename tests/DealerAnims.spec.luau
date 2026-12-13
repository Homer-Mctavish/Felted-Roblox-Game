--!strict
-- DealerAnims spec: pins the tell→clip contract and clip structure.
-- The casino's mind-game is only playable if every tell a dealer can emit
-- resolves to a real clip — a broken tell name is a silent no-op on the
-- dealer rig, and the counter-play surface dies without any error.

local DealerAnims = require("../src/hub/Casino/DealerAnims")
local CasinoData = require("../src/shared/CasinoData")

return {
	["validate reports no structural errors"] = function()
		local errors = DealerAnims.validate()
		assert(#errors == 0, table.concat(errors, "; "))
	end,

	["every tell animation in every TellSet resolves to a clip"] = function()
		for personality, set in pairs(CasinoData.TellSets) do
			for tellName, tell in pairs(set.Tells) do
				if tell.Animation then
					assert(
						DealerAnims.getClip(tell.Animation) ~= nil,
						("%s.%s references missing clip '%s'"):format(
							tostring(personality),
							tostring(tellName),
							tostring(tell.Animation)
						)
					)
				end
			end
		end
	end,

	["the Grinder's canonical Attack tell is the TapFelt clip"] = function()
		-- The learnability rule: the canonical tell must dominate the Default
		-- row — and it must EXIST as a clip, or the mind-game is silent.
		local tells = CasinoData.TellSets.Grinder.Tells
		assert(tells.TapFelt.Animation == "TapFelt", "canonical Attack tell drifted")
		assert(DealerAnims.getClip("TapFelt") ~= nil, "TapFelt clip missing")
	end,

	["every game-event clip resolves"] = function()
		for event, clipName in pairs(DealerAnims.Events) do
			assert(
				DealerAnims.getClip(clipName) ~= nil,
				("event '%s' references missing clip '%s'"):format(tostring(event), tostring(clipName))
			)
		end
	end,

	["loop clips return to their opening pose"] = function()
		for clipName, clip in pairs(DealerAnims.Clips) do
			if clip.Loop then
				local first = clip.Keyframes[1]
				local last = clip.Keyframes[#clip.Keyframes]
				for part, pose in pairs(first.poses) do
					local other = last.poses[part]
					assert(other ~= nil, ("%s: seam missing pose '%s'"):format(tostring(clipName), tostring(part)))
					if pose.r and other.r then
						for axis = 1, 3 do
							assert(
								math.abs(pose.r[axis] - other.r[axis]) < 0.01,
								("%s: seam '%s' r[%d] jumps"):format(tostring(clipName), tostring(part), axis)
							)
						end
					end
				end
			end
		end
	end,
}
