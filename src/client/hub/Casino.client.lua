-- CasinoUI: minimal client for casino tables. Renders TableSession state
-- snapshots, sends choices. Deliberately plain — polish later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local CardData = require(ReplicatedStorage.Modules.CardData)
local CasinoAction = ReplicatedStorage.Remotes:WaitForChild("CasinoAction")

local gui -- built below
local currentState = nil

local function fire(typ, extra)
	local payload = extra or {}
	payload.Type = typ
	CasinoAction:FireServer(payload)
end

-- ============================================================================
-- UI CONSTRUCTION (plain frames, no assets)
-- ============================================================================
local function buildGui()
	local old = playerGui:FindFirstChild("CasinoGui")
	if old then old:Destroy() end

	gui = {}
	local screen = Instance.new("ScreenGui")
	screen.Name = "CasinoGui"
	screen.ResetOnSpawn = false
	screen.Enabled = false
	screen.Parent = playerGui
	gui.screen = screen

	local main = Instance.new("Frame")
	main.Size = UDim2.new(0, 520, 0, 360)
	main.Position = UDim2.new(0.5, -260, 0.5, -180)
	main.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	main.BorderSizePixel = 0
	main.Parent = screen
	gui.main = main

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0, 30)
	title.BackgroundTransparency = 1
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 18
	title.Text = "Casino"
	title.Parent = main
	gui.title = title

	-- health bars
	local function healthBar(y, labelText)
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(0, 70, 0, 22)
		label.Position = UDim2.new(0, 8, 0, y)
		label.BackgroundTransparency = 1
		label.TextColor3 = Color3.fromRGB(200, 200, 200)
		label.Font = Enum.Font.Gotham
		label.TextSize = 13
		label.Text = labelText
		label.Parent = main

		local back = Instance.new("Frame")
		back.Size = UDim2.new(0, 300, 0, 14)
		back.Position = UDim2.new(0, 84, 0, y + 4)
		back.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
		back.BorderSizePixel = 0
		back.Parent = main

		local fill = Instance.new("Frame")
		fill.Size = UDim2.new(1, 0, 1, 0)
		fill.BackgroundColor3 = Color3.fromRGB(90, 200, 110)
		fill.BorderSizePixel = 0
		fill.Parent = back
		return fill
	end
	gui.playerHealth = healthBar(40, "You")
	gui.dealerHealth = healthBar(68, "Dealer")

	local info = Instance.new("TextLabel")
	info.Size = UDim2.new(1, -16, 0, 22)
	info.Position = UDim2.new(0, 8, 0, 96)
	info.BackgroundTransparency = 1
	info.TextColor3 = Color3.fromRGB(220, 200, 120)
	info.Font = Enum.Font.Gotham
	info.TextSize = 13
	info.Text = ""
	info.Parent = main
	gui.info = info -- clash count, ante, chips, focus

	local banner = Instance.new("TextLabel")
	banner.Size = UDim2.new(1, -16, 0, 26)
	banner.Position = UDim2.new(0, 8, 0, 122)
	banner.BackgroundTransparency = 1
	banner.TextColor3 = Color3.fromRGB(255, 255, 255)
	banner.Font = Enum.Font.GothamBold
	banner.TextSize = 15
	banner.Text = ""
	banner.Parent = main
	gui.banner = banner -- tells / reveals / hand results

	-- dealer public hand
	gui.dealerCards = {}
	for i = 1, 3 do
		local c = Instance.new("ImageLabel")
		c.Size = UDim2.new(0, 52, 0, 72)
		c.Position = UDim2.new(0.5, -86 + (i - 1) * 60, 0, 154)
		c.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
		c.BorderSizePixel = 0
		c.ScaleType = Enum.ScaleType.Fit
		c.Parent = main
		gui.dealerCards[i] = c
	end

	-- player hand (clickable)
	gui.playerCards = {}
	for i = 1, 5 do
		local b = Instance.new("ImageButton")
		b.Size = UDim2.new(0, 64, 0, 90)
		b.Position = UDim2.new(0.5, -170 + (i - 1) * 70, 0, 240)
		b.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
		b.BorderSizePixel = 0
		b.AutoButtonColor = false
		b.ScaleType = Enum.ScaleType.Fit
		b.Parent = main
		b.MouseButton1Click:Connect(function()
			if currentState and currentState.Phase == "Choose" and i <= currentState.PlayerPlayableCount then
				fire("Choose", { Slot = i })
			end
		end)
		gui.playerCards[i] = b
	end

	-- controls
	local function button(text, x, w)
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0, w, 0, 26)
		b.Position = UDim2.new(0, x, 1, -32)
		b.BackgroundColor3 = Color3.fromRGB(45, 45, 55)
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 13
		b.Text = text
		b.BorderSizePixel = 0
		b.Parent = main
		return b
	end

	gui.dealBtn = button("Deal", 8, 70)
	gui.dealBtn.MouseButton1Click:Connect(function()
		if currentState and (currentState.Phase == "Ante") then fire("Deal") end
	end)

	gui.rematchBtn = button("Rematch", 86, 80)
	gui.rematchBtn.MouseButton1Click:Connect(function() fire("Rematch") end)

	gui.rideBtn = button("Ride", 174, 60)
	gui.rideBtn.MouseButton1Click:Connect(function() fire("Ride") end)

	gui.leaveBtn = button("Leave", 242, 70)
	gui.leaveBtn.MouseButton1Click:Connect(function() fire("Leave") end)

	-- Studio-only debug sit (when no seat models exist yet)
	if RunService:IsStudio() then
		local sit = button("Sit: Lobby", 320, 100)
		sit.MouseButton1Click:Connect(function()
			if not currentState then fire("Sit", { TableId = "LobbyTable" }) end
		end)
		gui.debugSit = sit
	end

	return gui
end

-- ============================================================================
-- RENDERING
-- ============================================================================
local function setBanner(text, color)
	gui.banner.Text = text
	gui.banner.TextColor3 = color or Color3.new(1, 1, 1)
end

local function render(state)
	currentState = state
	gui.screen.Enabled = true
	gui.title.Text = state.TableId

	gui.playerHealth.Size = UDim2.new(math.clamp((state.PlayerHealth or 0) / 100, 0, 1), 0, 1, 0)
	gui.dealerHealth.Size = UDim2.new(math.clamp((state.DealerHealth or 0) / 100, 0, 1), 0, 1, 0)

	gui.info.Text = string.format(
		"Chips ante %d   Clash %d/3%s   Focus %d%s",
		state.Ante or 0,
		math.min(state.ClashIndex or 0, 3),
		state.SuddenDeath and " (sudden death)" or "",
		state.PlayerFocus or 0,
		state.DodgeReady and "   [dodge buff ready]" or ""
	)

	-- hands
	for i = 1, 3 do
		local id = state.DealerPublic and state.DealerPublic[i]
		gui.dealerCards[i].Image = (id and CardData[id] and CardData[id].Image) or ""
	end
	for i = 1, 5 do
		local b = gui.playerCards[i]
		local id = state.PlayerHand and state.PlayerHand[i]
		b.Image = (id and CardData[id] and CardData[id].Image) or ""
		local playable = state.Phase == "Choose" and i <= (state.PlayerPlayableCount or 0)
		b.BackgroundColor3 = playable and Color3.fromRGB(60, 60, 75) or Color3.fromRGB(30, 30, 35)
	end

	-- controls by phase
	gui.dealBtn.Visible = state.Phase == "Ante"
	gui.rematchBtn.Visible = state.Phase == "HandEnd"
	gui.rideBtn.Visible = state.Phase == "HandEnd"
	gui.leaveBtn.Visible = true
	if gui.debugSit then gui.debugSit.Visible = false end
end

-- ============================================================================
-- REMOTE EVENTS
-- ============================================================================
CasinoAction.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then return end

	if payload.Type == "State" then
		render(payload.State)
	elseif payload.Type == "Tell" then
		local tell = payload.Tell or {}
		if tell.Text then
			setBanner(tell.Text, Color3.fromRGB(180, 220, 255))
		end
		-- Animation tells: the server plays them on the dealer NPC's Animator;
		-- nothing to do client-side (they replicate).
	elseif payload.Type == "Reveal" then
		local r = payload.Reveal or {}
		local winnerText = r.Winner == "A" and "You win the clash!" or r.Winner == "B" and "Dealer wins the clash" or "Clash whiffs"
		setBanner(string.format("%s  (%s vs %s)", winnerText, r.PlayerMove or "?", r.DealerMove or "?"),
			r.Winner == "A" and Color3.fromRGB(140, 255, 160) or r.Winner == "B" and Color3.fromRGB(255, 140, 140) or Color3.new(1, 1, 1))
	elseif payload.Type == "HandEnd" then
		local h = payload.Hand or {}
		local resultText = h.Result == "Win" and ("You win! +"..tostring(h.ChipsDelta))
			or h.Result == "Tie" and "Tie — ante returned"
			or "Dealer takes the hand"
		setBanner(resultText .. string.format("   (mastery %d/%d)", h.Mastery or 0, h.MaxMastery or 100),
			h.Result == "Win" and Color3.fromRGB(140, 255, 160) or h.Result == "Tie" and Color3.new(1, 1, 1) or Color3.fromRGB(255, 140, 140))
	elseif payload.Type == "Denied" then
		setBanner(tostring(payload.Reason or "Denied"), Color3.fromRGB(255, 200, 100))
	elseif payload.Type == "Closed" then
		currentState = nil
		gui.screen.Enabled = false
	end
end)

buildGui()