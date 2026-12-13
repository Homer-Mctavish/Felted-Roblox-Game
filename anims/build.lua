local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KSP = game:GetService("KeyframeSequenceProvider")
local TREE = {{"LowerTorso","HumanoidRootPart"},{"UpperTorso","LowerTorso"},{"Head","UpperTorso"},{"LeftUpperArm","UpperTorso"},{"LeftLowerArm","LeftUpperArm"},{"LeftHand","LeftLowerArm"},{"RightUpperArm","UpperTorso"},{"RightLowerArm","RightUpperArm"},{"RightHand","RightLowerArm"},{"LeftUpperLeg","LowerTorso"},{"LeftLowerLeg","LeftUpperLeg"},{"LeftFoot","LeftLowerLeg"},{"RightUpperLeg","LowerTorso"},{"RightLowerLeg","RightUpperLeg"},{"RightFoot","RightLowerLeg"}}
local PARENT = {}
for _, pair in ipairs(TREE) do PARENT[pair[1]] = pair[2] end
local function build(name, priority, loopAnim, KFS)
	local seq = Instance.new("KeyframeSequence")
	seq.Name, seq.Priority, seq.Loop = name, Enum.AnimationPriority[priority], loopAnim
	for _, k in ipairs(KFS) do
		local kf = Instance.new("Keyframe")
		kf.Name, kf.Time = "KF" .. tostring(k.t), k.t
		local poses = {}
		local root = Instance.new("Pose")
		root.Name, root.CFrame = "HumanoidRootPart", CFrame.new()
		poses.HumanoidRootPart = root
		for _, pair in ipairs(TREE) do
			local p = Instance.new("Pose")
			p.Name = pair[1]
			if not k.poses[pair[1]] then p.Weight = 0 end
			local d, cf = k.poses[pair[1]], CFrame.new()
			if d then
				if d.r then
					cf = CFrame.Angles(0,0,math.rad(d.r[3])) * CFrame.Angles(0,math.rad(d.r[2]),0) * CFrame.Angles(math.rad(d.r[1]),0,0)
				end
				if d.p then
					cf = CFrame.new(d.p[1], d.p[2], d.p[3]) * cf
				end
			end
			p.CFrame = cf
			p.EasingStyle = Enum.PoseEasingStyle[k.s]
			p.EasingDirection = Enum.PoseEasingDirection[k.d]
			poses[pair[1]] = p
		end
		-- A joint the clip never keys gets NO Pose. The old builder wrote the full
		-- tree at identity, so an upper-body clip at Action priority pinned both legs
		-- straight and froze the default walk. Keep only keyed joints plus the
		-- ancestors that hold them (those as Weight-0 containers).
		local keep = {}
		for _, pair in ipairs(TREE) do
			if k.poses[pair[1]] then
				local j = pair[1]
				while j and j ~= "HumanoidRootPart" do keep[j] = true j = PARENT[j] end
			end
		end
		for _, pair in ipairs(TREE) do
			if keep[pair[1]] then poses[pair[1]].Parent = poses[pair[2]] else poses[pair[1]]:Destroy() end
		end
		root.Parent = kf
		if k.m then
			for _, mname in ipairs(k.m) do
				local mk = Instance.new("KeyframeMarker")
				mk.Name, mk.Value = mname, ""
				kf:AddMarker(mk)
			end
		end
		kf.Parent = seq
	end
	return seq
end
local folder = ReplicatedStorage
for _, seg in ipairs({"CustomAnims"}) do
	local nxt = folder:FindFirstChild(seg)
	if not nxt then
		nxt = Instance.new("Folder")
		nxt.Name = seg
		nxt.Parent = folder
	end
	folder = nxt
end
local report = {}
local built = {}
do local s = build("Punch","Action",false,{{t=0,s="Cubic",d="Out",poses={["Head"]={r={0,16,0}},["LeftFoot"]={r={-2,0,0}},["LeftLowerArm"]={r={72,0,0}},["LeftLowerLeg"]={r={-8,0,0}},["LeftUpperArm"]={r={34,0,18}},["LeftUpperLeg"]={r={10,0,-6}},["LowerTorso"]={r={0,-12,0},p={0,0,0}},["RightFoot"]={r={6,0,0}},["RightLowerArm"]={r={70,0,0}},["RightLowerLeg"]={r={6,0,0}},["RightUpperArm"]={r={40,0,-20}},["RightUpperLeg"]={r={-12,0,8}},["UpperTorso"]={r={0,-14,0}}}},{t=0.09,s="Cubic",d="Out",poses={["Head"]={r={0,26,0}},["LeftFoot"]={r={4,0,0}},["LeftLowerArm"]={r={78,0,0}},["LeftLowerLeg"]={r={-12,0,0}},["LeftUpperArm"]={r={38,0,20}},["LeftUpperLeg"]={r={8,0,-6}},["LowerTorso"]={r={0,-24,0},p={0,-0.08,0}},["RightFoot"]={r={6,0,0}},["RightLowerArm"]={r={86,0,0}},["RightLowerLeg"]={r={10,0,0}},["RightUpperArm"]={r={28,0,-26}},["RightUpperLeg"]={r={-16,0,8}},["UpperTorso"]={r={-4,-30,0}}}},{t=0.25,s="Cubic",d="In",poses={["Head"]={r={0,-6,0}},["LeftFoot"]={r={2,0,0}},["LeftLowerArm"]={r={70,0,0}},["LeftLowerLeg"]={r={-10,0,0}},["LeftUpperArm"]={r={30,0,22}},["LeftUpperLeg"]={r={8,0,-6}},["LowerTorso"]={r={0,14,0},p={0,0.05,0}},["RightFoot"]={r={2,0,0}},["RightLowerArm"]={r={6,0,0}},["RightLowerLeg"]={r={4,0,0}},["RightUpperArm"]={r={92,0,-6}},["RightUpperLeg"]={r={-6,0,8}},["UpperTorso"]={r={-5,30,0}}},m={"hit"}},{t=0.33,s="Cubic",d="InOut",poses={["Head"]={r={0,-10,0}},["LeftFoot"]={r={2,0,0}},["LeftLowerArm"]={r={68,0,0}},["LeftLowerLeg"]={r={-10,0,0}},["LeftUpperArm"]={r={28,0,22}},["LeftUpperLeg"]={r={8,0,-6}},["LowerTorso"]={r={0,18,0},p={0,0.03,0}},["RightFoot"]={r={2,0,0}},["RightLowerArm"]={r={12,0,0}},["RightLowerLeg"]={r={2,0,0}},["RightUpperArm"]={r={86,0,-4}},["RightUpperLeg"]={r={-4,0,8}},["UpperTorso"]={r={-6,34,0}}}},{t=0.5,s="Cubic",d="InOut",poses={["Head"]={r={0,16,0}},["LeftFoot"]={r={-2,0,0}},["LeftLowerArm"]={r={72,0,0}},["LeftLowerLeg"]={r={-8,0,0}},["LeftUpperArm"]={r={34,0,18}},["LeftUpperLeg"]={r={10,0,-6}},["LowerTorso"]={r={0,-12,0},p={0,0,0}},["RightFoot"]={r={6,0,0}},["RightLowerArm"]={r={70,0,0}},["RightLowerLeg"]={r={6,0,0}},["RightUpperArm"]={r={40,0,-20}},["RightUpperLeg"]={r={-12,0,8}},["UpperTorso"]={r={0,-14,0}}}}}) local old = folder:FindFirstChild(s.Name) while old do old:Destroy() old = folder:FindFirstChild(s.Name) end s.Parent = folder table.insert(built, s) end
-- VERIFY: each sequence must load at its authored duration. Length reads 0 until
-- the asset loads, so wait before believing it.
local rig
for _, m in ipairs(workspace:GetDescendants()) do
	if m:IsA("Humanoid") and m:FindFirstChildOfClass("Animator") then rig = m break end
end
if rig then
	for _, seq in ipairs(built) do
		local a = Instance.new("Animation")
		a.AnimationId = KSP:RegisterKeyframeSequence(seq)   -- BARE id; hash:// and rbxasset:// both fail
		local t = rig:FindFirstChildOfClass("Animator"):LoadAnimation(a)
		local w = 0
		while t.Length == 0 and w < 3 do task.wait(0.1) w += 0.1 end
		table.insert(report, ("%s: %d kf, loads %.2fs"):format(seq.Name, #seq:GetChildren(), t.Length))
		t:Destroy() a:Destroy()
	end
else
	table.insert(report, "no Humanoid+Animator in Workspace to verify against")
end
return table.concat(report, " | ")
