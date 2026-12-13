-- CasinoServer: seat manager + remote surface for casino tables.
-- Self-wiring ModuleScript, required from hub Boot (this file lives beside
-- its dependencies now — the old copy under client/hub never ran: a server
-- Script in StarterPlayerScripts is dead code).
--
-- Owns one TableSession per seated player and bridges its callbacks onto
-- the CasinoAction remote. Presentation goes through DealerNPC: animation
-- tells play server-side on the dealer rig and replicate; Text tells toast
-- client-side.
--
-- Anti-cheat invariants (from TableSession, restated because they matter):
--   * the dealer's move is committed at clash START, before the player's
--     choice arrives — the player can never affect it;
--   * the client sends only a PLAYABLE SLOT INDEX (1..3);
--   * all chip movement runs through PlayerData (ProfileService lock).
--
-- Studio-side expectation: DealerNPC builds workspace.Casino.<tableId>
-- stations (Seat + dealer) for the tables listed in CasinoData.Dealer.
-- Stations; tables without one are still playable via the remote (the
-- client has a Studio-only debug sit) but warn at boot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CasinoData = require(ReplicatedStorage.Modules.CasinoData)
local PlayerData = require(ReplicatedStorage.Modules.PlayerData)
local DealerAnims = require(script.Parent.DealerAnims)
local DealerNPC = require(script.Parent.DealerNPC)
local TableSession = require(script.Parent.TableSession)

local CasinoAction = ReplicatedStorage.Remotes:WaitForChild("CasinoAction")

local seats = {} -- [Player] = TableSession
local lastAction = {} -- [UserId] = os.clock(), crude rate limit

-- ============================================================================
-- UNLOCK GATING (reads PlayerData; v0 effectively only LobbyTable is open)
-- ============================================================================
local function isUnlocked(player, tableId)
	local info = CasinoData[tableId]
	if not info then
		return false
	end
	local unlock = info.Unlock or {}
	if unlock.Free then
		return true
	end

	local data = PlayerData.get(player)
	local casino = data.casino or {}
	local mastery = casino.mastery or {}

	if unlock.PrevTable and (mastery[unlock.PrevTable] or 0) < (unlock.MinMastery or 0) then
		return false
	end
	if unlock.MinLifetimeWon and (casino.lifetimeChipsWon or 0) < (unlock.MinLifetimeWon or 0) then
		return false
	end
	return true
end

-- ============================================================================
-- SESSIONS
-- ============================================================================
local function closeSeat(player)
	local session = seats[player]
	if not session then
		return
	end
	seats[player] = nil
	session:cleanup() -- fires onClosed → client hide; PlayerRemoving path too
end

local function openSeat(player, tableId)
	closeSeat(player) -- one seat per player, always

	local callbacks = {}
	callbacks.onState = function(s)
		CasinoAction:FireClient(player, { Type = "State", State = s:getState() })
	end
	callbacks.onTell = function(info)
		-- Animation tells: play on the dealer rig (server-side Play()
		-- replicates to every client). Text tells: client toast.
		if info.Animation then
			DealerNPC.play(tableId, info.Animation)
		end
		CasinoAction:FireClient(player, { Type = "Tell", Tell = info })
	end
	callbacks.onReveal = function(payload)
		CasinoAction:FireClient(player, { Type = "Reveal", Reveal = payload })
	end
	callbacks.onHandEnd = function(payload)
		-- Player-perspective result → dealer reaction (cosmetic, fail inert).
		local event = payload.Result == "Win" and "PlayerWon"
			or payload.Result == "Loss" and "PlayerLost"
			or "PlayerTied"
		local clip = DealerAnims.Events[event]
		if clip then
			DealerNPC.play(tableId, clip)
		end
		CasinoAction:FireClient(player, { Type = "HandEnd", Hand = payload })
	end
	callbacks.onClosed = function()
		if seats[player] then
			seats[player] = nil
		end
		CasinoAction:FireClient(player, { Type = "Closed" })
	end

	local session = TableSession.new(player, tableId, callbacks)
	seats[player] = session
	callbacks.onState(session) -- initial snapshot
	return session
end

-- ============================================================================
-- REMOTE HANDLER
-- ============================================================================
CasinoAction.OnServerEvent:Connect(function(player, payload)
	-- validation
	if type(payload) ~= "table" or type(payload.Type) ~= "string" then
		return
	end
	local now = os.clock()
	if lastAction[player.UserId] and now - lastAction[player.UserId] < 0.15 then
		return
	end
	lastAction[player.UserId] = now

	local session = seats[player]

	if payload.Type == "Sit" then
		if session then
			return
		end -- already seated
		local tableId = payload.TableId
		if type(tableId) ~= "string" or not CasinoData.isValidTable(tableId) then
			return
		end
		if not isUnlocked(player, tableId) then
			CasinoAction:FireClient(player, { Type = "Denied", Reason = "Table locked" })
			return
		end
		openSeat(player, tableId)
		return
	end

	if not session then
		return
	end -- everything below requires a seat

	if payload.Type == "Ante" then
		local ok = session:setAnte(payload.Amount)
		if not ok then
			CasinoAction:FireClient(player, { Type = "Denied", Reason = "Invalid ante (bounds or phase)" })
		end
	elseif payload.Type == "Deal" then
		local ok, err = session:startHand()
		if ok then
			-- The deal itself is the dealer's moment: cards go out.
			local clip = DealerAnims.Events.Deal
			if clip then
				DealerNPC.play(session.tableId, clip)
			end
		else
			CasinoAction:FireClient(player, { Type = "Denied", Reason = err or "Cannot deal now" })
		end
	elseif payload.Type == "Choose" then
		local ok, err = session:choose(payload.Slot)
		if not ok then
			CasinoAction:FireClient(player, { Type = "Denied", Reason = err or "Invalid choice" })
		end
	elseif payload.Type == "Rematch" then
		session:rematch()
	elseif payload.Type == "Ride" then
		local ok, err = session:ride()
		if not ok and err then
			CasinoAction:FireClient(player, { Type = "Denied", Reason = err })
		end
	elseif payload.Type == "Leave" then
		closeSeat(player)
	end
end)

-- ============================================================================
-- BOOT: dealers + seat prompts, then cleanup hooks
-- ============================================================================
DealerNPC.start()

local casinoFolder = workspace:FindFirstChild("Casino")
if casinoFolder then
	for _, tableId in ipairs(CasinoData.Order) do
		local model = casinoFolder:FindFirstChild(tableId)
		local seat = model and model:FindFirstChild("Seat")
		if seat and seat:IsA("BasePart") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Play"
			prompt.ObjectText = CasinoData[tableId].Name
			prompt.HoldDuration = 0.25
			prompt.Parent = seat
			prompt.Triggered:Connect(function(playerWhoTriggered)
				if seats[playerWhoTriggered] then
					return
				end -- already seated
				if not isUnlocked(playerWhoTriggered, tableId) then
					CasinoAction:FireClient(playerWhoTriggered, { Type = "Denied", Reason = "Table locked" })
					return
				end
				openSeat(playerWhoTriggered, tableId)
			end)
		else
			warn(("[Casino] No station for table '%s' — no prompt; sit via remote/debug button"):format(tableId))
		end
	end
else
	warn("[Casino] workspace.Casino folder missing — no dealer stations built")
end

Players.PlayerRemoving:Connect(function(player)
	lastAction[player.UserId] = nil
	closeSeat(player)
end)

-- Boot stamp: if this line is not in Output, the casino is not running.
print(("[CasinoServer] up: %d tables, %d dealers, remotes wired"):format(
	#CasinoData.Order,
	(function()
		local n = 0
		for _ in pairs(workspace:FindFirstChild("Casino") and workspace.Casino:GetChildren() or {}) do
			n += 1
		end
		return n
	end)()
))

local CasinoServer = {}
return CasinoServer
