-- CustomAnims: R15 clips for player characters, authored as pose data
-- (same schema as hub/Casino/DealerAnims; provenance: anims/punch.json,
-- rendered + verified in the animation session, data lifted verbatim from
-- anims/build.lua).
--
-- PURE DATA + validate() (headless); apply() is the only Instance edge:
-- it builds KeyframeSequences, registers them via
-- KeyframeSequenceProvider:RegisterKeyframeSequence (runtime ids, NO cloud
-- uploads — same mechanism as the dealer's clips) and swaps clip-NAME
-- AnimationIds in CardData for the registered ids. CardServer.start calls
-- it once per place.
--
-- CardData contract: a card's AnimationId is either a real cloud asset
-- ("rbxassetid://...") or a clip NAME resolved here (e.g. "Punch").
-- Cards whose clip fails to register fall back to nil (play instantly,
-- no lock) — cosmetics never break gameplay.

local CustomAnims = {}

-- R15 pose tree, root → limbs (matches the standard R15 rig).
local R15_TREE = {
	{ "LowerTorso", "HumanoidRootPart" },
	{ "UpperTorso", "LowerTorso" },
	{ "Head", "UpperTorso" },
	{ "LeftUpperArm", "UpperTorso" },
	{ "LeftLowerArm", "LeftUpperArm" },
	{ "LeftHand", "LeftLowerArm" },
	{ "RightUpperArm", "UpperTorso" },
	{ "RightLowerArm", "RightUpperArm" },
	{ "RightHand", "RightLowerArm" },
	{ "LeftUpperLeg", "LowerTorso" },
	{ "LeftLowerLeg", "LeftUpperLeg" },
	{ "LeftFoot", "LeftLowerLeg" },
	{ "RightUpperLeg", "LowerTorso" },
	{ "RightLowerLeg", "RightUpperLeg" },
	{ "RightFoot", "RightLowerLeg" },
}

CustomAnims.R15Tree = R15_TREE

CustomAnims.Clips = {
	-- Punch — right cross: guard-to-guard, contact marker "hit" at t=0.25.
	-- 0.5s @ 30fps; fists at chin height in guard, hips snap left through
	-- contact, recovery returns to the same guard so the move chains.
	Punch = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{
				t = 0,
				s = "Cubic",
				d = "Out",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
			{
				t = 0.09,
				s = "Cubic",
				d = "Out",
				poses = {
					["Head"] = { r = { 0, 26, 0 } },
					["LeftFoot"] = { r = { 4, 0, 0 } },
					["LeftLowerArm"] = { r = { 78, 0, 0 } },
					["LeftLowerLeg"] = { r = { -12, 0, 0 } },
					["LeftUpperArm"] = { r = { 38, 0, 20 } },
					["LeftUpperLeg"] = { r = { 8, 0, -6 } },
					["LowerTorso"] = { r = { 0, -24, 0 }, p = { 0, -0.08, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 86, 0, 0 } },
					["RightLowerLeg"] = { r = { 10, 0, 0 } },
					["RightUpperArm"] = { r = { 28, 0, -26 } },
					["RightUpperLeg"] = { r = { -16, 0, 8 } },
					["UpperTorso"] = { r = { -4, -30, 0 } },
				},
			},
			{
				t = 0.25,
				s = "Cubic",
				d = "In",
				poses = {
					["Head"] = { r = { 0, -6, 0 } },
					["LeftFoot"] = { r = { 2, 0, 0 } },
					["LeftLowerArm"] = { r = { 70, 0, 0 } },
					["LeftLowerLeg"] = { r = { -10, 0, 0 } },
					["LeftUpperArm"] = { r = { 30, 0, 22 } },
					["LeftUpperLeg"] = { r = { 8, 0, -6 } },
					["LowerTorso"] = { r = { 0, 14, 0 }, p = { 0, 0.05, 0 } },
					["RightFoot"] = { r = { 2, 0, 0 } },
					["RightLowerArm"] = { r = { 6, 0, 0 } },
					["RightLowerLeg"] = { r = { 4, 0, 0 } },
					["RightUpperArm"] = { r = { 92, 0, -6 } },
					["RightUpperLeg"] = { r = { -6, 0, 8 } },
					["UpperTorso"] = { r = { -5, 30, 0 } },
				},
				m = { "hit" },
			},
			{
				t = 0.33,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { 0, -10, 0 } },
					["LeftFoot"] = { r = { 2, 0, 0 } },
					["LeftLowerArm"] = { r = { 68, 0, 0 } },
					["LeftLowerLeg"] = { r = { -10, 0, 0 } },
					["LeftUpperArm"] = { r = { 28, 0, 22 } },
					["LeftUpperLeg"] = { r = { 8, 0, -6 } },
					["LowerTorso"] = { r = { 0, 18, 0 }, p = { 0, 0.03, 0 } },
					["RightFoot"] = { r = { 2, 0, 0 } },
					["RightLowerArm"] = { r = { 12, 0, 0 } },
					["RightLowerLeg"] = { r = { 2, 0, 0 } },
					["RightUpperArm"] = { r = { 86, 0, -4 } },
					["RightUpperLeg"] = { r = { -4, 0, 8 } },
					["UpperTorso"] = { r = { -6, 34, 0 } },
				},
			},
			{
				t = 0.5,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
		},
	},

	-- Dodge — backstep evade: opens in the SAME guard as the punch so cards
	-- chain. Quick dip to load the legs, snap back out of range (torso leans
	-- away, lead leg braced, rear leg folded and driving, guard stays up),
	-- weight caught in a low crouch, then recovery to the guard. 0.5s @ 30fps;
	-- evade marker at t=0.2. Pairs with the card's 6-stud backdash (0.18s).
	Dodge = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{
				t = 0,
				s = "Cubic",
				d = "Out",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
			{
				t = 0.07,
				s = "Cubic",
				d = "Out",
				poses = {
					["Head"] = { r = { 0, 12, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 84, 0, 0 } },
					["LeftLowerLeg"] = { r = { -22, 0, 0 } },
					["LeftUpperArm"] = { r = { 30, 0, 22 } },
					["LeftUpperLeg"] = { r = { 24, 0, -6 } },
					["LowerTorso"] = { r = { 0, -8, 0 }, p = { 0, -0.12, 0 } },
					["RightFoot"] = { r = { -4, 0, 0 } },
					["RightLowerArm"] = { r = { 84, 0, 0 } },
					["RightLowerLeg"] = { r = { 30, 0, 0 } },
					["RightUpperArm"] = { r = { 34, 0, -26 } },
					["RightUpperLeg"] = { r = { -26, 0, 8 } },
					["UpperTorso"] = { r = { 6, -10, 0 } },
				},
			},
			{
				t = 0.2,
				s = "Cubic",
				d = "In",
				poses = {
					["Head"] = { r = { 12, 10, 0 } },
					["LeftFoot"] = { r = { 10, 0, 0 } },
					["LeftLowerArm"] = { r = { 80, 0, 0 } },
					["LeftLowerLeg"] = { r = { 38, 0, 0 } },
					["LeftUpperArm"] = { r = { 40, 0, 16 } },
					["LeftUpperLeg"] = { r = { -46, 0, -6 } },
					["LowerTorso"] = { r = { 0, -6, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { -16, 0, 0 } },
					["RightLowerArm"] = { r = { 78, 0, 0 } },
					["RightLowerLeg"] = { r = { -14, 0, 0 } },
					["RightUpperArm"] = { r = { 46, 0, -18 } },
					["RightUpperLeg"] = { r = { 30, 0, 8 } },
					["UpperTorso"] = { r = { -22, -10, 0 } },
				},
				m = { "evade" },
			},
			{
				t = 0.32,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { 16, 4, 0 } },
					["LeftFoot"] = { r = { -12, 0, 0 } },
					["LeftLowerArm"] = { r = { 74, 0, 0 } },
					["LeftLowerLeg"] = { r = { 62, 0, 0 } },
					["LeftUpperArm"] = { r = { 46, 0, 12 } },
					["LeftUpperLeg"] = { r = { -52, 0, -6 } },
					["LowerTorso"] = { r = { 0, -4, 0 }, p = { 0, -0.1, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 72, 0, 0 } },
					["RightLowerLeg"] = { r = { -26, 0, 0 } },
					["RightUpperArm"] = { r = { 52, 0, -14 } },
					["RightUpperLeg"] = { r = { 22, 0, 8 } },
					["UpperTorso"] = { r = { -18, -16, 0 } },
				},
			},
			{
				t = 0.5,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
		},
	},

	-- Block — high brace: opens in the SAME guard as the punch and dodge so
	-- cards chain. Both forearms snap up into a tight high guard with the chin
	-- tucked behind, then the fighter steps back behind it, the guard
	-- compresses on impact, and releases to the guard. 0.5s @ 30fps; brace
	-- marker at t=0.15 — the instant the wall is up. Pairs with the card's
	-- 4-stud step back (delay 0.15s), so the guard leads the retreat.
	Block = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{
				t = 0,
				s = "Cubic",
				d = "Out",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
			{
				t = 0.15,
				s = "Cubic",
				d = "In",
				poses = {
					["Head"] = { r = { -14, 6, 0 } },
					["LeftFoot"] = { r = { 0, 0, 0 } },
					["LeftLowerArm"] = { r = { 130, 0, 0 } },
					["LeftLowerLeg"] = { r = { -12, 0, 0 } },
					["LeftUpperArm"] = { r = { 50, 0, 6 } },
					["LeftUpperLeg"] = { r = { 6, 0, -6 } },
					["LowerTorso"] = { r = { 0, -6, 0 }, p = { 0, -0.06, 0 } },
					["RightFoot"] = { r = { 2, 0, 0 } },
					["RightLowerArm"] = { r = { 128, 0, 0 } },
					["RightLowerLeg"] = { r = { 14, 0, 0 } },
					["RightUpperArm"] = { r = { 52, 0, -8 } },
					["RightUpperLeg"] = { r = { -16, 0, 8 } },
					["UpperTorso"] = { r = { 10, -4, 0 } },
				},
				m = { "brace" },
			},
			{
				t = 0.27,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { -16, 4, 0 } },
					["LeftFoot"] = { r = { 10, 0, 0 } },
					["LeftLowerArm"] = { r = { 128, 0, 0 } },
					["LeftLowerLeg"] = { r = { 24, 0, 0 } },
					["LeftUpperArm"] = { r = { 52, 0, 4 } },
					["LeftUpperLeg"] = { r = { -34, 0, -6 } },
					["LowerTorso"] = { r = { 0, -4, 0 }, p = { 0, -0.1, 0 } },
					["RightFoot"] = { r = { -10, 0, 0 } },
					["RightLowerArm"] = { r = { 126, 0, 0 } },
					["RightLowerLeg"] = { r = { -16, 0, 0 } },
					["RightUpperArm"] = { r = { 54, 0, -6 } },
					["RightUpperLeg"] = { r = { 26, 0, 8 } },
					["UpperTorso"] = { r = { 14, -2, 0 } },
				},
			},
			{
				t = 0.38,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { -18, 2, 0 } },
					["LeftFoot"] = { r = { 10, 0, 0 } },
					["LeftLowerArm"] = { r = { 134, 0, 0 } },
					["LeftLowerLeg"] = { r = { 28, 0, 0 } },
					["LeftUpperArm"] = { r = { 44, 0, 8 } },
					["LeftUpperLeg"] = { r = { -38, 0, -6 } },
					["LowerTorso"] = { r = { 0, -4, 0 }, p = { 0, -0.14, 0 } },
					["RightFoot"] = { r = { -10, 0, 0 } },
					["RightLowerArm"] = { r = { 132, 0, 0 } },
					["RightLowerLeg"] = { r = { -20, 0, 0 } },
					["RightUpperArm"] = { r = { 46, 0, -10 } },
					["RightUpperLeg"] = { r = { 30, 0, 8 } },
					["UpperTorso"] = { r = { 18, 0, 0 } },
				},
			},
			{
				t = 0.5,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
		},
	},

	-- HeavyStrike — flying jump kick: opens in the shared guard, dips to
	-- load both legs, launches (support leg tucked, kicking knee driven high
	-- in a chamber, torso leaning back), then at the top of the flight the
	-- kicking leg snaps straight with the foot at chest height — the heaviest
	-- travel in the card set. 0.7s @ 30fps; hit marker at t=0.35, landing at
	-- the PEAK of the card's 9-stud / 4-stud arc dash (0.09–0.61s).
	HeavyStrike = {
		Priority = "Action",
		Loop = false,
		Keyframes = {
			{
				t = 0,
				s = "Cubic",
				d = "In",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
			{
				t = 0.12,
				s = "Cubic",
				d = "Out",
				poses = {
					["Head"] = { r = { 0, 26, 0 } },
					["LeftFoot"] = { r = { 8, 0, 0 } },
					["LeftLowerArm"] = { r = { 40, 0, 0 } },
					["LeftLowerLeg"] = { r = { -24, 0, 0 } },
					["LeftUpperArm"] = { r = { -30, 0, 25 } },
					["LeftUpperLeg"] = { r = { 16, 0, -6 } },
					["LowerTorso"] = { r = { -8, -26, 0 }, p = { 0, -0.3, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 40, 0, 0 } },
					["RightLowerLeg"] = { r = { 28, 0, 0 } },
					["RightUpperArm"] = { r = { -30, 0, -25 } },
					["RightUpperLeg"] = { r = { -34, 0, 14 } },
					["UpperTorso"] = { r = { -8, -30, 0 } },
				},
			},
			{
				t = 0.22,
				s = "Cubic",
				d = "Out",
				poses = {
					["Head"] = { r = { -4, 12, 0 } },
					["LeftFoot"] = { r = { 20, 0, 0 } },
					["LeftLowerArm"] = { r = { 66, 0, 0 } },
					["LeftLowerLeg"] = { r = { -80, 0, 0 } },
					["LeftUpperArm"] = { r = { 42, 0, 38 } },
					["LeftUpperLeg"] = { r = { 60, 0, -4 } },
					["LowerTorso"] = { r = { 6, 6, 0 }, p = { 0, 0.35, 0 } },
					["RightFoot"] = { r = { 34, 0, 0 } },
					["RightLowerArm"] = { r = { 56, 0, 0 } },
					["RightLowerLeg"] = { r = { -110, 0, 0 } },
					["RightUpperArm"] = { r = { 14, 0, -40 } },
					["RightUpperLeg"] = { r = { 108, 0, 14 } },
					["UpperTorso"] = { r = { 16, 10, 0 } },
				},
			},
			{
				t = 0.35,
				s = "Cubic",
				d = "In",
				poses = {
					["Head"] = { r = { -8, -14, 0 } },
					["LeftFoot"] = { r = { 14, 0, 0 } },
					["LeftLowerArm"] = { r = { 50, 0, 0 } },
					["LeftLowerLeg"] = { r = { -40, 0, 0 } },
					["LeftUpperArm"] = { r = { 40, 0, 46 } },
					["LeftUpperLeg"] = { r = { 20, 0, -8 } },
					["LowerTorso"] = { r = { 10, 26, 0 }, p = { 0, 0.3, 0 } },
					["RightFoot"] = { r = { 56, 0, 0 } },
					["RightLowerArm"] = { r = { 20, 0, 0 } },
					["RightLowerLeg"] = { r = { -4, 0, 0 } },
					["RightUpperArm"] = { r = { -38, 0, -34 } },
					["RightUpperLeg"] = { r = { 132, 0, 8 } },
					["UpperTorso"] = { r = { 30, 44, 0 } },
				},
				m = { "hit" },
			},
			{
				t = 0.5,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { 6, 4, 0 } },
					["LeftFoot"] = { r = { 10, 0, 0 } },
					["LeftLowerArm"] = { r = { 62, 0, 0 } },
					["LeftLowerLeg"] = { r = { -18, 0, 0 } },
					["LeftUpperArm"] = { r = { 36, 0, 24 } },
					["LeftUpperLeg"] = { r = { 8, 0, -6 } },
					["LowerTorso"] = { r = { 4, 14, 0 }, p = { 0, -0.25, 0 } },
					["RightFoot"] = { r = { 24, 0, 0 } },
					["RightLowerArm"] = { r = { 56, 0, 0 } },
					["RightLowerLeg"] = { r = { -30, 0, 0 } },
					["RightUpperArm"] = { r = { 30, 0, -26 } },
					["RightUpperLeg"] = { r = { 50, 0, 6 } },
					["UpperTorso"] = { r = { -12, 16, 0 } },
				},
			},
			{
				t = 0.7,
				s = "Cubic",
				d = "InOut",
				poses = {
					["Head"] = { r = { 0, 16, 0 } },
					["LeftFoot"] = { r = { -2, 0, 0 } },
					["LeftLowerArm"] = { r = { 72, 0, 0 } },
					["LeftLowerLeg"] = { r = { -8, 0, 0 } },
					["LeftUpperArm"] = { r = { 34, 0, 18 } },
					["LeftUpperLeg"] = { r = { 10, 0, -6 } },
					["LowerTorso"] = { r = { 0, -12, 0 }, p = { 0, 0, 0 } },
					["RightFoot"] = { r = { 6, 0, 0 } },
					["RightLowerArm"] = { r = { 70, 0, 0 } },
					["RightLowerLeg"] = { r = { 6, 0, 0 } },
					["RightUpperArm"] = { r = { 40, 0, -20 } },
					["RightUpperLeg"] = { r = { -12, 0, 8 } },
					["UpperTorso"] = { r = { 0, -14, 0 } },
				},
			},
		},
	},
}

function CustomAnims.getClip(name)
	return CustomAnims.Clips[name]
end

-- ============================================================================
-- VALIDATION (pure; used by tests/CustomAnims.spec.luau)
-- ============================================================================
function CustomAnims.validate()
	local errors = {}
	local function check(ok, msg)
		if not ok then
			table.insert(errors, msg)
		end
	end

	local validLimbs = {}
	for _, pair in ipairs(R15_TREE) do
		validLimbs[pair[1]] = true
	end

	for clipName, clip in pairs(CustomAnims.Clips) do
		local label = ("clip '%s'"):format(clipName)
		check(
			clip.Priority == "Action" or clip.Priority == "Idle" or clip.Priority == "Movement",
			label .. ": bad Priority"
		)
		check(type(clip.Loop) == "boolean", label .. ": Loop must be boolean")

		local kfs = clip.Keyframes
		check(type(kfs) == "table" and #kfs > 0, label .. ": no keyframes")
		local prevT = -1
		for i, k in ipairs(kfs) do
			local klabel = ("%s kf %d"):format(label, i)
			check(type(k.t) == "number" and k.t >= 0, klabel .. ": bad t")
			check(k.t > prevT, klabel .. ": times must strictly increase")
			prevT = k.t
			for part, pose in pairs(k.poses or {}) do
				check(validLimbs[part], klabel .. (": pose '%s' not an R15 part"):format(part))
				if pose.r then
					check(#pose.r == 3, klabel .. (": pose '%s' r must be {x,y,z}"):format(part))
				end
				if pose.p then
					check(#pose.p == 3, klabel .. (": pose '%s' p must be {x,y,z}"):format(part))
				end
			end
		end
		if #kfs > 0 then
			check(kfs[1].t == 0, label .. ": first keyframe must be t=0")
			check(kfs[#kfs].t > 0, label .. ": last keyframe must be > 0")
		end
	end

	return errors
end

-- ============================================================================
-- APPLY (server edge; called once from CardServer.start)
-- ============================================================================
local applied = false

function CustomAnims.apply(cardData)
	if applied then
		return
	end
	applied = true

	local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")

	local PARENT = {}
	for _, pair in ipairs(R15_TREE) do
		PARENT[pair[1]] = pair[2]
	end

	local function poseCFrame(d)
		local cf = CFrame.new()
		if d.r then
			cf = CFrame.Angles(0, 0, math.rad(d.r[3]))
				* CFrame.Angles(0, math.rad(d.r[2]), 0)
				* CFrame.Angles(math.rad(d.r[1]), 0, 0)
		end
		if d.p then
			cf = CFrame.new(d.p[1], d.p[2], d.p[3]) * cf
		end
		return cf
	end

	local function buildSequence(clipName, meta)
		local seq = Instance.new("KeyframeSequence")
		seq.Name = "Custom_" .. clipName
		seq.Priority = Enum.AnimationPriority[meta.Priority]
		seq.Loop = meta.Loop

		for i, k in ipairs(meta.Keyframes) do
			local kf = Instance.new("Keyframe")
			kf.Name, kf.Time = "KF" .. tostring(i), k.t

			local poses = {}
			local root = Instance.new("Pose")
			root.Name, root.CFrame = "HumanoidRootPart", CFrame.new()
			poses.HumanoidRootPart = root

			for _, pair in ipairs(R15_TREE) do
				local p = Instance.new("Pose")
				p.Name = pair[1]
				local keyed = k.poses[pair[1]]
				if not keyed then
					p.Weight = 0
				end
				p.CFrame = poseCFrame(keyed or {})
				p.EasingStyle = Enum.PoseEasingStyle[k.s or "Cubic"]
				p.EasingDirection = Enum.PoseEasingDirection[k.d or "InOut"]
				poses[pair[1]] = p
			end

			-- Keyed joints + their ancestors only; an identity pose on an
			-- unkeyed joint would pin it (build.lua lesson).
			local keep = {}
			for _, pair in ipairs(R15_TREE) do
				if k.poses[pair[1]] then
					local j = pair[1]
					while j and j ~= "HumanoidRootPart" do
						keep[j] = true
						j = PARENT[j]
					end
				end
			end
			for _, pair in ipairs(R15_TREE) do
				if keep[pair[1]] then
					poses[pair[1]].Parent = poses[pair[2]]
				else
					poses[pair[1]]:Destroy()
				end
			end

			root.Parent = kf

			if k.m then
				for _, markerName in ipairs(k.m) do
					local mk = Instance.new("KeyframeMarker")
					mk.Name, mk.Value = markerName, ""
					kf:AddMarker(mk)
				end
			end

			kf.Parent = seq
		end
		return seq
	end

	local wired, failed = 0, 0
	for cardName, card in pairs(cardData) do
		if type(card) == "table" and type(card.AnimationId) == "string" then
			local clipName = card.AnimationId
			local clip = CustomAnims.Clips[clipName]
			if clip then
				local ok, result = pcall(function()
					local seq = buildSequence(clipName, clip)
					local id = KeyframeSequenceProvider:RegisterKeyframeSequence(seq)
					return id
				end)
				if ok and type(result) == "string" then
					card.AnimationId = result
					wired += 1
				else
					-- Fail inert: no animation, the card plays instantly.
					card.AnimationId = nil
					failed += 1
					warn(
						("[CustomAnims] clip '%s' for card '%s' failed to register: %s"):format(
							clipName,
							tostring(cardName),
							tostring(result)
						)
					)
				end
			end
		end
	end
	print(("[CustomAnims] %d card clips wired (%d failed) — runtime ids, no cloud assets"):format(wired, failed))
end

return CustomAnims
