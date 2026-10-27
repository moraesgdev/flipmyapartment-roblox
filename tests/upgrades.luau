--!strict
-- F6 upgrade tests: price curve, atomic purchase, caps, gameplay effects,
-- apartment tiers and auto-roll. Deterministic; proves server logic only.

local Loader = require("./support/RobloxLoader")
local SeededRng = require("./support/SeededRng")

local GameConfig = Loader.load("src/shared/GameConfig")
local OccupancyGrid = Loader.load("src/shared/Domain/OccupancyGrid")
local RarityMath = Loader.load("src/shared/Domain/RarityMath")
local UpgradeMath = Loader.load("src/shared/Domain/UpgradeMath")
local DataService = Loader.load("src/server/Services/DataService")
local RollService = Loader.load("src/server/Services/RollService")
local UpgradeService = Loader.load("src/server/Services/UpgradeService")

type Test = (name: string, body: () -> ()) -> ()
type Expect = (condition: boolean, message: string) -> ()

local function world(coins: number)
	local now = 0
	local clock = function()
		return now
	end
	local data = DataService.new({ rng = SeededRng.new(3), startCoins = coins })
	local ids = 0
	local roll = RollService.new({
		data = data,
		rng = SeededRng.new(7),
		clock = clock,
		newUid = function()
			ids += 1
			return `u{ids}`
		end,
	})
	local upgrades = UpgradeService.new({ data = data, roll = roll, clock = clock })
	return {
		data = data,
		upgrades = upgrades,
		session = data.load(1),
		advance = function(seconds: number)
			now += seconds
		end,
	}
end

return function(test: Test, expect: Expect)
	test("upgrade price: ceil(baseCost * multiplier^level), nil at max", function()
		local luck = GameConfig.upgrades.luck
		expect(UpgradeMath.nextCost("luck", 0) == luck.baseCost, "level 0")
		expect(UpgradeMath.nextCost("luck", 3) == math.ceil(luck.baseCost * luck.costMultiplier ^ 3), "level 3")
		expect(UpgradeMath.nextCost("luck", luck.maxLevel) == nil, "maxed")
		expect(UpgradeMath.nextCost("autoRoll", 0) == GameConfig.upgrades.autoRoll.unlockCost, "auto-roll unlock")
		expect(UpgradeMath.nextCost("autoRoll", 1) == nil, "auto-roll owned")
	end)

	test("roll speed: every purchasable level still shortens the cooldown", function()
		local maxLevel = UpgradeMath.maxLevel("rollSpeed")
		for level = 1, maxLevel do
			local before = RarityMath.rollCooldownSeconds(level - 1)
			local after = RarityMath.rollCooldownSeconds(level)
			expect(after < before, `level {level} buys nothing ({before} -> {after})`)
		end
		expect(RarityMath.rollCooldownSeconds(maxLevel) == GameConfig.rolling.minCooldownSeconds, "ends at min")
	end)

	test("buy upgrade: debits the exact price once and raises the level", function()
		local w = world(100000)
		local cost = UpgradeMath.nextCost("luck", 0) :: number
		expect(w.upgrades.tryBuyUpgrade(w.session, { upgradeId = "luck" }) == "OK", "bought")
		expect(w.session.data.coins == 100000 - cost and w.session.data.upgrades.luck == 1, "debited + level")
	end)

	test("buy upgrade: insufficient funds and caps change nothing", function()
		local w = world(10)
		local revision = w.session.data.revision
		expect(w.upgrades.tryBuyUpgrade(w.session, { upgradeId = "luck" }) == "INSUFFICIENT_FUNDS", "funds")
		expect(w.session.data.revision == revision and w.session.data.coins == 10, "untouched")
		local rich = world(GameConfig.currency.maxCoins)
		for _ = 1, UpgradeMath.maxLevel("placementSlots") do
			expect(rich.upgrades.tryBuyUpgrade(rich.session, { upgradeId = "placementSlots" }) == "OK", "level")
		end
		local coins = rich.session.data.coins
		local code = rich.upgrades.tryBuyUpgrade(rich.session, { upgradeId = "placementSlots" })
		expect(code == "CAP_REACHED" and rich.session.data.coins == coins, code)
		expect(
			OccupancyGrid.placementCapacity(rich.session.data.upgrades.placementSlots)
				== GameConfig.placement.maxPlacementSlots,
			"capacity reaches the configured max"
		)
	end)

	test("buy upgrade: unknown or forged ids are refused", function()
		local w = world(100000)
		for _, id in { "coins", "", 5, "luck ", "LUCK" } do
			expect(w.upgrades.tryBuyUpgrade(w.session, { upgradeId = id }) == "INVALID_PAYLOAD", tostring(id))
		end
		expect(w.session.data.coins == 100000, "nothing spent")
	end)

	test("luck upgrade raises the Epic+ probability", function()
		local base = RarityMath.probabilities(0)
		local lucky = RarityMath.probabilities(UpgradeMath.maxLevel("luck"))
		expect(lucky.Epic + lucky.Legendary > base.Epic + base.Legendary, "more Epic+")
	end)

	test("apartment tier: bought in order, only while editing", function()
		local w = world(100000)
		expect(w.upgrades.tryBuyTier(w.session, { tier = 3 }) == "INVALID_PAYLOAD", "skip a tier")
		expect(w.upgrades.tryBuyTier(w.session, { tier = 1 }) == "CAP_REACHED", "already owned")
		w.session.apartmentState = "LISTED"
		expect(w.upgrades.tryBuyTier(w.session, { tier = 2 }) == "STALE_STATE", "listed")
		w.session.apartmentState = "EDITING"
		local cost = UpgradeMath.tierCost(2) :: number
		expect(w.upgrades.tryBuyTier(w.session, { tier = 2 }) == "OK", "tier 2")
		expect(w.session.data.apartmentTier == 2 and w.session.data.coins == 100000 - cost, "applied")
	end)

	test("auto-roll: needs the unlock, rolls on cooldown, stops when broke", function()
		local w = world(GameConfig.upgrades.autoRoll.unlockCost + GameConfig.currency.rollCost * 3)
		expect(w.upgrades.trySetAutoRoll(w.session, { enabled = true }) == "NOT_OWNER", "locked")
		expect(w.upgrades.tryBuyUpgrade(w.session, { upgradeId = "autoRoll" }) == "OK", "unlock")
		expect(w.upgrades.trySetAutoRoll(w.session, { enabled = true }) == "OK", "on")
		local rolls = 0
		for _ = 1, 40 do
			local outcome = w.upgrades.autoRollTick(w.session)
			if outcome and outcome.code == "OK" then
				rolls += 1
			end
			w.advance(0.25)
		end
		expect(rolls == 3, `rolled {rolls}`)
		expect(not w.session.autoRollEnabled, "turned itself off when out of money")
	end)
end
