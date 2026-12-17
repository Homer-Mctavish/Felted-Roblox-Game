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

	-- -----------------------------------------------------------------------
	-- Block
	-- -----------------------------------------------------------------------

	["the Block card plays the Block clip"] = function()
		-- Block had NO AnimationId until 2026-12-14: it played instantly with
		-- no lock and its displacement delay was dead time. Losing the field
		-- would silently revert the card to that behaviour.
		assert(CardData.Block.AnimationId == "Block", "Block's AnimationId drifted from Block")
	end,

	["the block is a 0.5s clip with an ordered spine"] = function()
		local block = CustomAnims.getClip("Block")
		assert(block ~= nil, "Block clip missing")
		local kfs = block.Keyframes
		assert(kfs[1].t == 0, "first keyframe must be t=0")
		assert(math.abs(kfs[#kfs].t - 0.5) < 0.001, "block must last 0.5s")
		for i = 2, #kfs do
			assert(kfs[i].t > kfs[i - 1].t, ("keyframe %d out of order"):format(i))
		end
	end,

	["the brace is up before the card's step back begins"] = function()
		-- Choreography contract: CardData.Block.Displacement.Delay is 0.15s, so
		-- the guard MUST be raised at or before that instant — the wall leads
		-- the retreat. A slower brace would step back while still open.
		local block = CustomAnims.getClip("Block")
		local braceT = nil
		for _, k in ipairs(block.Keyframes) do
			if k.m and table.find(k.m, "brace") then
				braceT = k.t
			end
		end
		assert(braceT ~= nil, "no 'brace' marker in any keyframe")
		local stepDelay = CardData.Block.Displacement.Delay
		assert(stepDelay ~= nil, "Block card has no Displacement.Delay to sync against")
		assert(braceT <= stepDelay + 0.001, ("brace at %.2fs is after the step at %.2fs"):format(braceT, stepDelay))
	end,

	["the block raises both forearms above the chin"] = function()
		-- A high brace IS forearms in front of the face. CustomAnims stores
		-- ROBLOX-converted angles, where forearm flexion is POSITIVE forward
		-- (the proven punch's guard elbow is +70). Past +120 the forearm folds
		-- back up past vertical; with the shoulder forward that puts the fists
		-- at brow height. Anything less is the ordinary guard, not a brace.
		local block = CustomAnims.getClip("Block")
		local brace = block.Keyframes[2].poses
		for _, part in ipairs({ "RightLowerArm", "LeftLowerArm" }) do
			local elbow = brace[part].r[1]
			assert(elbow >= 120, ("%s elbow at %.0f is not a raised brace"):format(part, elbow))
		end
		-- Chin tucks BEHIND the guard: head pitches down (negative X).
		assert(brace.Head.r[1] < 0, "head should tuck behind the brace")
	end,

	["the block opens in the same guard as the punch so cards chain"] = function()
		local punchGuard = CustomAnims.getClip("Punch").Keyframes[1].poses
		local blockGuard = CustomAnims.getClip("Block").Keyframes[1].poses
		for part, pose in pairs(punchGuard) do
			local other = blockGuard[part]
			assert(other ~= nil, ("block guard is missing '%s'"):format(part))
			for axis = 1, 3 do
				assert(
					math.abs(pose.r[axis] - other.r[axis]) < 0.01,
					("guard '%s' r[%d] differs between punch and block"):format(part, axis)
				)
			end
		end
	end,

	["the block returns to its opening guard"] = function()
		local block = CustomAnims.getClip("Block")
		local first, last = block.Keyframes[1].poses, block.Keyframes[#block.Keyframes].poses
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

	-- -----------------------------------------------------------------------
	-- HeavyStrike
	-- -----------------------------------------------------------------------

	["the HeavyStrike card plays the HeavyStrike clip"] = function()
		assert(CardData.HeavyStrike.AnimationId == "HeavyStrike", "HeavyStrike's AnimationId drifted")
	end,

	["the heavy strike is a 0.7s clip with an ordered spine"] = function()
		-- Longer than the 0.5s cards: a jump needs launch, flight and landing.
		local hs = CustomAnims.getClip("HeavyStrike")
		assert(hs ~= nil, "HeavyStrike clip missing")
		local kfs = hs.Keyframes
		assert(kfs[1].t == 0, "first keyframe must be t=0")
		assert(math.abs(kfs[#kfs].t - 0.7) < 0.001, "flying kick must last 0.7s")
		for i = 2, #kfs do
			assert(kfs[i].t > kfs[i - 1].t, ("keyframe %d out of order"):format(i))
		end
	end,

	["the heavy strike is a kick, not a punch"] = function()
		-- Roblox-converted space: limb X POSITIVE swings forward. At contact
		-- the KICKING leg is the extended weapon — thigh past horizontal and
		-- shin straight — while both arms stay bent, nowhere near a punch's
		-- extension. If this fails, the clip has reverted to an arm strike.
		local hs = CustomAnims.getClip("HeavyStrike")
		local contact, windup = nil, nil
		for _, k in ipairs(hs.Keyframes) do
			if math.abs(k.t - 0.35) < 0.001 then
				contact = k.poses
			elseif math.abs(k.t - 0.22) < 0.001 then
				windup = k.poses
			end
		end
		assert(contact and windup, "contact/chamber keyframes missing")

		-- Contact: leg snapped straight. Thigh must clear ~120 or, on a blocky
		-- rig, the leg sits at hip height and merges with the torso silhouette.
		assert(contact.RightUpperLeg.r[1] >= 120, "kicking thigh is not high at contact")
		assert(math.abs(contact.RightLowerLeg.r[1]) <= 10, "kicking shin is not straight at contact")
		assert(math.abs(contact.RightUpperArm.r[1]) < 60, "arm is extended: this reads as a punch")

		-- Chamber: knee high with the shin folded hard.
		assert(windup.RightUpperLeg.r[1] >= 95, "knee is not driven up in the chamber")
		assert(windup.RightLowerLeg.r[1] <= -95, "shin is not folded in the chamber")
	end,

	["the heavy strike is airborne"] = function()
		-- A FLYING kick: at the chamber and at contact the body is off the
		-- floor (LowerTorso raised — height is p[2], Roblox is Y-up) and the
		-- support leg is TUCKED rather than
		-- planted. The launch dips first; the landing drops below standing.
		local function poseAt(t)
			for _, k in ipairs(CustomAnims.getClip("HeavyStrike").Keyframes) do
				if math.abs(k.t - t) < 0.001 then
					return k.poses
				end
			end
			return nil
		end
		local launch, chamber, contact, landing = poseAt(0.12), poseAt(0.22), poseAt(0.35), poseAt(0.5)
		assert(launch and chamber and contact and landing, "a beat keyframe is missing")

		assert(chamber.LowerTorso.p[2] >= 0.25, "not off the floor at the chamber")
		assert(contact.LowerTorso.p[2] >= 0.2, "not off the floor at contact")
		assert(launch.LowerTorso.p[2] <= -0.2, "no launch crouch")
		assert(landing.LowerTorso.p[2] <= -0.15, "no landing squat")

		-- Support leg tucked: thigh forward with the shin folded under.
		assert(chamber.LeftUpperLeg.r[1] >= 50, "support thigh is not tucked at the chamber")
		assert(chamber.LeftLowerLeg.r[1] <= -70, "support shin is not folded at the chamber")
		assert(contact.LeftUpperLeg.r[1] > 0, "support leg is hanging straight at contact")
	end,

	["the kick lands at the apex of the card's jump arc"] = function()
		-- Choreography contract. CardServer draws the arc as
		--   startY + Height * sin(pi * eased(horizontal progress))
		-- so the apex sits where eased = 0.5. Only a SYMMETRIC easing puts
		-- that at the time midpoint — hence the card's InOutQuad. The contact
		-- marker must land on that apex, and the apex inside the dash window.
		local disp = CardData.HeavyStrike.Displacement
		assert(disp.Easing == "InOutQuad", "arc apex only sits at mid-duration under symmetric easing")
		assert(disp.Height and disp.Height > 0, "the card has no jump arc")

		local apexT = disp.Delay + disp.Duration / 2
		local hitT = nil
		for _, k in ipairs(CustomAnims.getClip("HeavyStrike").Keyframes) do
			if k.m and table.find(k.m, "hit") then
				hitT = k.t
			end
		end
		assert(hitT ~= nil, "no 'hit' marker in any keyframe")
		assert(math.abs(hitT - apexT) <= 0.03, ("hit at %.2fs is off the arc apex at %.2fs"):format(hitT, apexT))
	end,

	["the heavy strike travels farther than the punch"] = function()
		-- The user's requirement, as data: the flying kick is the longest
		-- travel in the set and the only card that leaves the ground.
		local hs = CardData.HeavyStrike.Displacement
		local punch = CardData.Strike.Displacement
		assert(math.abs(hs.Distance) > math.abs(punch.Distance), "kick does not outrange the punch")
		assert((hs.Height or 0) > 0 and (punch.Height or 0) == 0, "kick should be the airborne one")
		for name, card in pairs(CardData) do
			if type(card) == "table" and card.Displacement and name ~= "HeavyStrike" then
				local d = math.abs(card.Displacement.Distance or 0)
				assert(d < math.abs(hs.Distance), ("%s travels as far as the flying kick"):format(tostring(name)))
			end
		end
	end,

	["the heavy strike opens in the same guard as the punch so cards chain"] = function()
		local punchGuard = CustomAnims.getClip("Punch").Keyframes[1].poses
		local hsGuard = CustomAnims.getClip("HeavyStrike").Keyframes[1].poses
		for part, pose in pairs(punchGuard) do
			local other = hsGuard[part]
			assert(other ~= nil, ("heavy guard is missing '%s'"):format(part))
			for axis = 1, 3 do
				assert(
					math.abs(pose.r[axis] - other.r[axis]) < 0.01,
					("guard '%s' r[%d] differs between punch and heavy"):format(part, axis)
				)
			end
		end
	end,

	["the heavy strike returns to its opening guard"] = function()
		local hs = CustomAnims.getClip("HeavyStrike")
		local first, last = hs.Keyframes[1].poses, hs.Keyframes[#hs.Keyframes].poses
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
