--!strict
-- CasinoData spec: pins the house-stake faucet.
-- The stake is the only way chips enter the economy — its semantics ARE the
-- economy. It must be a floor (never a bonus), heal broken fields, and stay
-- big enough to matter at the cheapest table.

local CasinoData = require("../src/shared/CasinoData")

return {
	["a cleaned-out player is topped up to the stake"] = function()
		local data = CasinoData.applyHouseStake({ currency = 0 })
		assert(data.currency == CasinoData.Economy.HouseStake, "0 should floor up to the stake")
	end,

	["the stake is a floor, not a grant — rich players keep their balance"] = function()
		local rich = CasinoData.Economy.HouseStake * 10
		local data = CasinoData.applyHouseStake({ currency = rich })
		assert(data.currency == rich, "a balance above the stake must not change")
	end,

	["a missing currency field is healed to the stake"] = function()
		local data = CasinoData.applyHouseStake({ casino = { mastery = {} } })
		assert(data.currency == CasinoData.Economy.HouseStake, "nil currency should become the stake")
	end,

	["the stake buys at least five hands at the lobby minimum ante"] = function()
		-- The designer boundary: too small and a losing streak re-locks the
		-- player out; the floor must cover a bad session's worth of hands.
		local hands = math.floor(CasinoData.Economy.HouseStake / CasinoData.LobbyTable.MinAnte)
		assert(
			hands >= 5,
			("stake of %d only buys %d hands at ante %d"):format(
				CasinoData.Economy.HouseStake,
				hands,
				CasinoData.LobbyTable.MinAnte
			)
		)
	end,
}
