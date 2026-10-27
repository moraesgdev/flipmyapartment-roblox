--!strict
-- F6 economy simulation (docs/02 §9). Runs the REAL server services
-- (DataService, RollService, ApartmentService, CustomerService,
-- UpgradeService) on a fake clock with a scripted player policy, then writes
-- docs/reports/F6-SIMULATION.md.
--
--   lune run tools/simulate.luau [sessions] [minutes]
--
-- Simulated behavior is NOT measured player behavior: every number depends
-- on the policy below. Deterministic: session i uses seed 1000 + i.

local fs = require("@lune/fs")
local process = require("@lune/process")

local Loader = require("../tests/support/RobloxLoader")
local SeededRng = require("../tests/support/SeededRng")

local GameConfig = Loader.load("src/shared/GameConfig")
local FurnitureCatalog = Loader.load("src/shared/FurnitureCatalog")
local OccupancyGrid = Loader.load("src/shared/Domain/OccupancyGrid")
local UpgradeMath = Loader.load("src/shared/Domain/UpgradeMath")
local OfferMath = Loader.load("src/server/Domain/OfferMath")
local DataService = Loader.load("src/server/Services/DataService")
local RollService = Loader.load("src/server/Services/RollService")
local ApartmentService = Loader.load("src/server/Services/ApartmentService")
local CustomerService = Loader.load("src/server/Services/CustomerService")
local UpgradeService = Loader.load("src/server/Services/UpgradeService")

local SESSIONS = tonumber(process.args[1]) or 100
local MINUTES = tonumber(process.args[2]) or 60
local STEP = 0.5
local POLICY = {
	-- Rolls keep this many roll costs in reserve once upgrades are possible.
	reserveRolls = 5,
	-- Stop placing above this occupancy ratio (inside the ideal band).
	targetOccupancy = GameConfig.occupancy.idealToRatio,
	-- List when slots are full or nothing is left to place.
	-- Counter once at +10% when patience allows, else accept.
	counterRaise = 0.10,
	-- Upgrade priority when affordable after the reserve.
	upgradeOrder = { "rollSpeed", "placementSlots", "luck", "autoRoll" },
}

type SessionStats = {
	rolls: number,
	sales: number,
	earned: number,
	spent: number,
	finalCoins: number,
	firstSaleAt: number?,
	upgradeTimes: { [string]: number },
	tierTimes: { [number]: number },
	magnateAt: { number },
	rarity: { [string]: number },
	counters: number,
	counterWins: number,
}

local function runSession(index: number): SessionStats
	local now = 0
	local clock = function()
		return now
	end
	local seed = 1000 + index
	local rng = SeededRng.new(seed)
	local data = DataService.new({ rng = SeededRng.new(seed + 1), startCoins = GameConfig.currency.startCoins })
	local uid = 0
	local roll = RollService.new({
		data = data,
		rng = rng,
		clock = clock,
		newUid = function()
			uid += 1
			return `u{uid}`
		end,
	})
	local apartment = ApartmentService.new({ data = data })
	local customers = CustomerService.new({
		data = data,
		rng = SeededRng.new(seed + 2),
		clock = clock,
		newId = function()
			uid += 1
			return `o{uid}`
		end,
	})
	local upgrades = UpgradeService.new({ data = data, roll = roll, clock = clock })
	local session = data.load(1)
	assert(session and apartment.assignPlot(session), "session setup")
	customers.track(session)

	local stats: SessionStats = {
		rolls = 0,
		sales = 0,
		earned = 0,
		spent = 0,
		finalCoins = 0,
		firstSaleAt = nil,
		upgradeTimes = {},
		tierTimes = {},
		magnateAt = {},
		rarity = {},
		counters = 0,
		counterWins = 0,
	}
	local countered: { [string]: boolean } = {}

	local function reserve(): number
		return GameConfig.currency.rollCost * POLICY.reserveRolls
	end

	local function tryPlaceAll()
		local key = tostring(session.data.revision)
		if key == placeKey then
			return
		end
		placeKey = key
		local d = session.data
		local room = OccupancyGrid.room(d.apartmentTier)
		if room == nil then
			return
		end
		-- Highest base value first.
		local items = table.clone(d.inventory)
		table.sort(items, function(a, b)
			local va = (FurnitureCatalog.get(a.catalogId) :: any).baseValue
			local vb = (FurnitureCatalog.get(b.catalogId) :: any).baseValue
			return va > vb
		end)
		for _, item in items do
			if #session.data.placed >= OccupancyGrid.placementCapacity(session.data.upgrades.placementSlots) then
				return
			end
			local occupancy, occupied = OccupancyGrid.occupancy(session.data.placed)
			if OccupancyGrid.occupancyRatio(room, occupied) >= POLICY.targetOccupancy then
				return
			end
			local definition = FurnitureCatalog.get(item.catalogId) :: any
			local w, depth = OccupancyGrid.footprint(definition.category, 0)
			local placedIt = false
			for z = 0, room.depthCells - depth, depth do
				for x = 0, room.widthCells - w, w do
					local code, cells = OccupancyGrid.check(room, occupancy, item.catalogId, x, z, 0)
					if code == "OK" then
						local ratio = OccupancyGrid.occupancyRatio(room, occupied + cells)
						if ratio <= GameConfig.occupancy.maxRatio then
							placedIt = apartment.tryPlace(
								session,
								{ itemUid = item.uid, cellX = x, cellZ = z, quarterTurns = 0 }
							) == "OK"
						end
						break
					end
				end
				if placedIt then
					break
				end
			end
		end
	end

	local function buyUpgrades()
		for _, id in POLICY.upgradeOrder do
			local cost = UpgradeMath.nextCost(id, session.data.upgrades[id])
			if cost and session.data.coins - cost >= reserve() then
				if upgrades.tryBuyUpgrade(session, { upgradeId = id }) == "OK" then
					stats.spent += cost
					if stats.upgradeTimes[`{id}1`] == nil then
						stats.upgradeTimes[`{id}1`] = now
					end
					stats.upgradeTimes[`{id}{session.data.upgrades[id]}`] = now
					if id == "autoRoll" then
						upgrades.trySetAutoRoll(session, { enabled = true })
					end
				end
			end
		end
		local nextTier = session.data.apartmentTier + 1
		local tierCost = UpgradeMath.tierCost(nextTier)
		if
			tierCost
			and session.apartmentState == "EDITING"
			and session.data.coins - tierCost >= reserve()
			and upgrades.tryBuyTier(session, { tier = nextTier }) == "OK"
		then
			stats.spent += tierCost
			stats.tierTimes[nextTier] = now
		end
	end

	local endAt = MINUTES * 60
	while now < endAt do
		now += STEP
		customers.tick(STEP)

		-- Rolls (manual policy also covers auto-roll: same server path).
		if not session.autoRollEnabled then
			local mayRoll = #session.data.inventory < GameConfig.placement.maxInventoryItems
				and session.data.coins >= GameConfig.currency.rollCost
				and now >= session.rollCooldownEndsAt
			if mayRoll then
				local outcome = roll.tryRoll(session)
				if outcome.code == "OK" and outcome.result then
					stats.rolls += 1
					stats.spent += GameConfig.currency.rollCost
					local rarity = outcome.result.rarity
					stats.rarity[rarity] = (stats.rarity[rarity] or 0) + 1
				end
			end
		else
			local before = #session.data.inventory
			local outcome = upgrades.autoRollTick(session)
			if outcome and outcome.code == "OK" and outcome.result then
				stats.rolls += 1
				stats.spent += GameConfig.currency.rollCost
				local rarity = outcome.result.rarity
				stats.rarity[rarity] = (stats.rarity[rarity] or 0) + 1
			end
			if not session.autoRollEnabled and #session.data.inventory == before then
				-- Turned itself off (broke/full); re-enable later when it can roll.
				if session.data.coins >= GameConfig.currency.rollCost * 2 then
					upgrades.trySetAutoRoll(session, { enabled = true })
				end
			end
		end

		if session.apartmentState == "EDITING" then
			buyUpgrades()
			tryPlaceAll()
			local capacity = OccupancyGrid.placementCapacity(session.data.upgrades.placementSlots)
			local full = #session.data.placed >= capacity
			local nothingLeft = #session.data.inventory == 0 and session.data.coins < GameConfig.currency.rollCost
			if #session.data.placed > 0 and (full or nothingLeft or #session.data.placed >= 3) then
				customers.tryList(session)
			end
		end

		local view = customers.offerView(session)
		if view and view.arrivesIn <= 0 then
			if view.isMagnate and not countered[view.offerId] then
				table.insert(stats.magnateAt, now)
			end
			local state = customers.debugState(session)
			local coinsBefore = session.data.coins
			if not countered[view.offerId] and view.patienceRemaining > 1 then
				countered[view.offerId] = true
				local amount = math.min(
					math.floor(view.amount * (1 + POLICY.counterRaise)),
					OfferMath.maxCounter(view.amount, state.offer.budget)
				)
				stats.counters += 1
				local code, receipt = customers.tryCounter(session, { offerId = view.offerId, amount = amount })
				if code == "OK" and receipt then
					stats.counterWins += 1
				end
			elseif customers.offerView(session) then
				customers.tryAccept(session, { offerId = view.offerId })
			end
			local gained = session.data.coins - coinsBefore
			if gained > 0 then
				stats.sales += 1
				stats.earned += gained
				stats.firstSaleAt = stats.firstSaleAt or now
			end
		end
	end
	stats.finalCoins = session.data.coins
	return stats
end

-- Report ------------------------------------------------------------------------

local function percentile(values: { number }, p: number): number?
	if #values == 0 then
		return nil
	end
	local sorted = table.clone(values)
	table.sort(sorted)
	local rank = math.clamp(math.ceil(p * #sorted), 1, #sorted)
	return sorted[rank]
end

local function fmtTime(seconds: number?): string
	if seconds == nil then
		return "—"
	end
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local all: { SessionStats } = {}
for index = 1, SESSIONS do
	table.insert(all, runSession(index))
end

local lines: { string } = {}
local function line(text: string)
	table.insert(lines, text)
end

line("# F6 economy simulation")
line("")
line(`> Generated by \`lune run tools/simulate.luau {SESSIONS} {MINUTES}\`. Simulated, not measured player behavior.`)
line("")
line("## Assumptions (player policy)")
line("")
line("- Rolls whenever the cooldown allows and coins cover the roll; switches to auto-roll once bought.")
line(
	`- Places highest-value items first, first free spot, until slots are full or occupancy reaches {POLICY.targetOccupancy}.`
)
line("- Lists once at least 3 items are placed; never unlists.")
line(`- Counters once at +{POLICY.counterRaise * 100}% when the buyer has patience > 1, then accepts the next offer.`)
line(
	`- Buys upgrades in order {table.concat(POLICY.upgradeOrder, ", ")} and the next tier, keeping {POLICY.reserveRolls} rolls of reserve.`
)
line("- Plays continuously with no idle time, menus or travel; real players are slower.")
line("")
line(`## Results ({SESSIONS} sessions × {MINUTES} min, seeds 1001–{1000 + SESSIONS})`)
line("")
line("| Metric | p10 | median | p90 |")
line("| --- | --- | --- | --- |")

local function metric(name: string, values: { number }, format: (number?) -> string)
	line(
		`| {name} | {format(percentile(values, 0.1))} | {format(percentile(values, 0.5))} | {format(
			percentile(values, 0.9)
		)} |`
	)
end
local function num(value: number?): string
	return if value then tostring(math.floor(value)) else "—"
end
local function collect(read: (SessionStats) -> number?): { number }
	local values = {}
	for _, s in all do
		local value = read(s)
		if value then
			table.insert(values, value)
		end
	end
	return values
end

metric(
	"Rolls",
	collect(function(s)
		return s.rolls
	end),
	num
)
metric(
	"Sales",
	collect(function(s)
		return s.sales
	end),
	num
)
metric(
	"$ earned from sales",
	collect(function(s)
		return s.earned
	end),
	num
)
metric(
	"$ held at the end",
	collect(function(s)
		return s.finalCoins
	end),
	num
)
metric(
	"Time to first sale",
	collect(function(s)
		return s.firstSaleAt
	end),
	fmtTime
)
for _, key in { "rollSpeed1", "placementSlots1", "luck1", "autoRoll1", "rollSpeed10" } do
	local values = collect(function(s)
		return s.upgradeTimes[key]
	end)
	metric(`Time to {key} ({#values}/{SESSIONS} reached)`, values, fmtTime)
end
for tier = 2, #GameConfig.placement.apartmentTiers do
	local values = collect(function(s)
		return s.tierTimes[tier]
	end)
	metric(`Time to apartment tier {tier} ({#values}/{SESSIONS} reached)`, values, fmtTime)
end

local totalRolls, magnates, counters, wins = 0, 0, 0, 0
local rarityTotals: { [string]: number } = {}
for _, s in all do
	totalRolls += s.rolls
	magnates += #s.magnateAt
	counters += s.counters
	wins += s.counterWins
	for rarity, count in s.rarity do
		rarityTotals[rarity] = (rarityTotals[rarity] or 0) + count
	end
end
line("")
line("## Rarity frequency (all rolls)")
line("")
line("| Rarity | Rolls | Share |")
line("| --- | --- | --- |")
for _, rarity in { "Common", "Uncommon", "Rare", "Epic", "Legendary" } do
	local count = rarityTotals[rarity] or 0
	line(`| {rarity} | {count} | {string.format("%.2f%%", 100 * count / math.max(1, totalRolls))} |`)
end
line("")
line("## Other")
line("")
line(
	`- Magnate visits: {magnates} across {SESSIONS} sessions ({string.format("%.2f", magnates / SESSIONS)} per hour of continuous play).`
)
line(`- Counters: {counters}, accepted {wins} ({string.format("%.0f%%", 100 * wins / math.max(1, counters))}).`)
line("")
line("## Trace (seed 1001)")
line("")
local trace = all[1]
line(
	`Rolls {trace.rolls}, sales {trace.sales}, earned \${trace.earned}, ended with \${trace.finalCoins}, first sale at {fmtTime(
		trace.firstSaleAt
	)}.`
)
local keys = {}
for key in trace.upgradeTimes do
	table.insert(keys, key)
end
table.sort(keys, function(a, b)
	return trace.upgradeTimes[a] < trace.upgradeTimes[b]
end)
local parts = {}
for _, key in keys do
	table.insert(parts, `{key} @ {fmtTime(trace.upgradeTimes[key])}`)
end
line("")
line(`Upgrades: {table.concat(parts, ", ")}.`)

local report = table.concat(lines, "\n") .. "\n"
fs.writeFile("docs/reports/F6-SIMULATION.md", report)
print(report)
