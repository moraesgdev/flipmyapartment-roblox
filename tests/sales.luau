--!strict
-- F5 tests: offer math golden cases, listing state machine, buyer arrival,
-- the Magnate clock, negotiation and the atomic sale. Deterministic (seeded
-- and forced RNG, fake clock). Proves server logic, not Studio or UI.

local Loader = require("./support/RobloxLoader")
local SeededRng = require("./support/SeededRng")

local GameConfig = Loader.load("src/shared/GameConfig")
local OccupancyGrid = Loader.load("src/shared/Domain/OccupancyGrid")
local OfferMath = Loader.load("src/server/Domain/OfferMath")
local DataService = Loader.load("src/server/Services/DataService")
local RollService = Loader.load("src/server/Services/RollService")
local ApartmentService = Loader.load("src/server/Services/ApartmentService")
local CustomerService = Loader.load("src/server/Services/CustomerService")
local UpgradeService = Loader.load("src/server/Services/UpgradeService")
local CommandRouter = Loader.load("src/server/Network/CommandRouter")

type Test = (name: string, body: () -> ()) -> ()
type Expect = (condition: boolean, message: string) -> ()

local offers = GameConfig.offers

-- Seeded RNG whose next nextNumber() results can be forced.
local function controlledRng(seed: number)
	local base = SeededRng.new(seed)
	local forced: { number } = {}
	return {
		nextNumber = function()
			if #forced > 0 then
				return table.remove(forced, 1) :: number
			end
			return base.nextNumber()
		end,
		nextInteger = base.nextInteger,
		force = function(value: number)
			table.insert(forced, value)
		end,
	}
end

local function world()
	local now = 100
	local clock = function()
		return now
	end
	local rng = controlledRng(42)
	local data = DataService.new({ rng = SeededRng.new(5), startCoins = 1000 })
	local ids = 0
	local customers = CustomerService.new({
		data = data,
		rng = rng,
		clock = clock,
		newId = function()
			ids += 1
			return `id-{ids}`
		end,
	})
	local apartment = ApartmentService.new({ data = data })
	local roll = RollService.new({
		data = data,
		rng = SeededRng.new(9),
		clock = clock,
		newUid = function()
			return "unused"
		end,
	})
	local router = CommandRouter.new({
		data = data,
		roll = roll,
		apartment = apartment,
		customers = customers,
		upgrades = UpgradeService.new({ data = data, roll = roll, clock = clock }),
		clock = clock,
	})
	return {
		data = data,
		customers = customers,
		apartment = apartment,
		router = router,
		rng = rng,
		advance = function(seconds: number)
			now += seconds
			customers.tick(seconds)
		end,
	}
end

-- Tracked session with a plot and `catalogIds` placed in a row.
local function furnished(w: any, userId: number, catalogIds: { string }, extraInventory: number?)
	local session = w.data.load(userId)
	assert(w.apartment.assignPlot(session), "plot")
	w.customers.track(session)
	local x = 0
	for index, catalogId in catalogIds do
		local uid = `p{userId}-{index}`
		table.insert(session.data.inventory, { uid = uid, catalogId = catalogId })
		local definition = Loader.load("src/shared/FurnitureCatalog").get(catalogId)
		local width = OccupancyGrid.footprint(definition.category, 0)
		local code = w.apartment.tryPlace(session, { itemUid = uid, cellX = x, cellZ = 0, quarterTurns = 0 })
		assert(code == "OK", `setup place {catalogId}: {code}`)
		x += width
	end
	for index = 1, extraInventory or 0 do
		table.insert(session.data.inventory, { uid = `inv{userId}-{index}`, catalogId = "cozy_decor" })
	end
	return session
end

local function arriveBuyer(w: any)
	w.advance(offers.customerArrivalIntervalSeconds + 0.1)
	w.advance(offers.buyerWalkInSeconds)
end

return function(test: Test, expect: Expect)
	-- Offer math ---------------------------------------------------------------

	test("offer math: golden case 1000 base, 75% affinity -> 1200; Magnate x3 capped by budget", function()
		local rng = SeededRng.new(1)
		local quote = OfferMath.quote(rng, 1000, 0.75, 1, false, 999999, 1)
		expect(quote.amount == 1200, `regular {quote.amount}`)
		local magnate = OfferMath.quote(rng, 1000, 0.75, 1, true, 999999, 1)
		expect(magnate.amount == 3600, `magnate {magnate.amount}`)
		local capped = OfferMath.quote(rng, 1000, 0.75, 1, true, 3000, 1)
		expect(capped.amount == 3000 and capped.preSpecial == 1200, `capped {capped.amount}`)
	end)

	test("offer math: random factor stays within [randomMin, randomMax]", function()
		local rng = SeededRng.new(77)
		for _ = 1, 2000 do
			local quote = OfferMath.quote(rng, 1000, 0.5, 1, false, 999999)
			expect(quote.randomFactor >= offers.randomMin and quote.randomFactor <= offers.randomMax, "range")
		end
	end)

	test("offer math: occupancy factor is continuous at every knot and refuses overcrowding", function()
		local o = GameConfig.occupancy
		expect(math.abs(OfferMath.occupancyFactor(0) - o.minimumFactor) < 1e-9, "zero")
		expect(math.abs(OfferMath.occupancyFactor(o.idealFromRatio) - 1) < 1e-9, "idealFrom")
		expect(math.abs(OfferMath.occupancyFactor(o.idealFromRatio - 1e-9) - 1) < 1e-6, "left of idealFrom")
		expect(OfferMath.occupancyFactor(o.idealToRatio) == 1, "idealTo")
		expect(math.abs(OfferMath.occupancyFactor(o.maxRatio) - o.overcrowdedFactor) < 1e-9, "max")
		expect(OfferMath.occupancyFactor(o.maxRatio + 0.01) == nil, "over max")
	end)

	test("offer math: affinity counts units (a mismatched Legendary still counts 1)", function()
		local placed = {
			{ uid = "a", catalogId = "modern_sofa", cellX = 0, cellZ = 0, quarterTurns = 0 },
			{ uid = "b", catalogId = "modern_lamp", cellX = 0, cellZ = 0, quarterTurns = 0 },
			{ uid = "c", catalogId = "luxury_bed", cellX = 0, cellZ = 0, quarterTurns = 0 },
		}
		expect(math.abs(OfferMath.affinity(placed, "Modern") - 2 / 3) < 1e-9, "2/3")
		expect(OfferMath.affinity({}, "Modern") == 0, "empty")
	end)

	test("offer math: counter bounds and acceptance curve", function()
		expect(OfferMath.isValidCounter(1000, 5000, 1000), "equal to the offer")
		expect(OfferMath.isValidCounter(1000, 5000, 1350), "at +35%")
		expect(not OfferMath.isValidCounter(1000, 5000, 1351), "above +35%")
		expect(not OfferMath.isValidCounter(1000, 1100, 1200), "above the budget")
		expect(not OfferMath.isValidCounter(1000, 5000, 999), "below the offer")
		expect(not OfferMath.isValidCounter(1000, 5000, 1100.5), "fractional")
		expect(math.abs(OfferMath.counterAcceptance(1000, 1100) - 0.8) < 1e-9, "+10% -> 0.8")
		expect(OfferMath.counterAcceptance(1000, 1000) == offers.counterAcceptanceMax, "no raise")
		expect(OfferMath.counterAcceptance(1000, 2000) == offers.counterAcceptanceMin, "clamped low")
	end)

	-- Listing ------------------------------------------------------------------

	test("listing: empty apartment cannot list; listing locks placement; LIST again unlists", function()
		local w = world()
		local empty = w.data.load(9)
		w.apartment.assignPlot(empty)
		w.customers.track(empty)
		expect(w.customers.tryList(empty) == "LISTING_NOT_READY", "empty")
		local session = furnished(w, 1, { "modern_sofa" }, 1)
		expect(w.customers.tryList(session) == "OK" and session.apartmentState == "LISTED", "listed")
		local code = w.apartment.tryPlace(session, { itemUid = "inv1-1", cellX = 40, cellZ = 40, quarterTurns = 0 })
		expect(code == "STALE_STATE", `placement while listed -> {code}`)
		expect(w.apartment.tryRemove(session, { itemUid = "p1-1" }) == "STALE_STATE", "removal while listed")
		expect(w.customers.tryList(session) == "OK" and session.apartmentState == "EDITING", "unlisted")
	end)

	test("arrival: a regular buyer arrives after the interval; re-listing never speeds it up", function()
		local w = world()
		local session = furnished(w, 1, { "modern_sofa", "modern_lamp" })
		w.customers.tryList(session)
		w.advance(offers.customerArrivalIntervalSeconds - 1)
		expect(session.apartmentState == "LISTED", "too early")
		-- Unlist/relist spam restarts the wait instead of rolling buyers.
		for _ = 1, 10 do
			w.customers.tryList(session)
			w.customers.tryList(session)
		end
		w.advance(offers.customerArrivalIntervalSeconds - 1)
		expect(session.apartmentState == "LISTED", "spam must not produce a buyer")
		w.advance(2)
		local view = w.customers.offerView(session)
		expect(session.apartmentState == "OFFER_ACTIVE" and view ~= nil, "buyer arrived")
		expect(not view.isMagnate, "no Magnate without a pending visit")
		expect(view.amount > 0 and view.affinity >= 0 and view.affinity <= 1, "quote")
	end)

	-- Sale -----------------------------------------------------------------------

	test("sale: ACCEPT consumes exactly the placed UIDs, credits once, keeps unplaced inventory", function()
		local w = world()
		local session = furnished(w, 1, { "modern_sofa", "rustic_table" }, 2)
		local coins = session.data.coins
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		local code, receipt = w.customers.tryAccept(session, { offerId = view.offerId })
		expect(code == "OK" and receipt.amount == view.amount and receipt.itemsSold == 2, code)
		expect(session.data.coins == coins + view.amount, "credited once")
		expect(#session.data.placed == 0 and #session.data.inventory == 2, "placed consumed, inventory kept")
		expect(session.apartmentState == "EDITING", "editable again")
		local again = w.customers.tryAccept(session, { offerId = view.offerId })
		expect(again == "STALE_STATE" and session.data.coins == coins + view.amount, "second accept refused")
	end)

	test("sale: replayed and concurrent ACCEPT packets pay once", function()
		local w = world()
		local session = furnished(w, 1, { "gamer_sofa" })
		local coins = session.data.coins
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		local function accept(id: string)
			return w.router.handle(1, {
				requestId = id,
				command = "ACCEPT",
				stateRevision = session.data.revision,
				payload = { offerId = view.offerId },
			})
		end
		local first = accept("a1")
		local replay = accept("a1")
		local second = accept("a2")
		expect(first.ok and first.sale ~= nil, first.code)
		expect(replay.code == "DUPLICATE_REQUEST", replay.code)
		expect(not second.ok, `second accept -> {second.code}`)
		expect(session.data.coins == coins + view.amount, "paid exactly once")
	end)

	test("sale: forged offer ids and stale offers never pay", function()
		local w = world()
		local session = furnished(w, 1, { "cozy_sofa" })
		local coins = session.data.coins
		w.customers.tryList(session)
		expect(w.customers.tryAccept(session, { offerId = "id-1" }) == "STALE_STATE", "no offer yet")
		arriveBuyer(w)
		expect(w.customers.tryAccept(session, { offerId = "forged" }) == "STALE_STATE", "forged id")
		expect(session.data.coins == coins and #session.data.placed == 1, "nothing changed")
	end)

	test("decline and expiry return to LISTED; the next buyer waits the delay", function()
		local w = world()
		local session = furnished(w, 1, { "modern_sofa" })
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		expect(w.customers.tryDecline(session, { offerId = view.offerId }) == "OK", "decline")
		expect(session.apartmentState == "LISTED", "back to listed")
		w.advance(offers.afterDeclineDelaySeconds - 1)
		expect(session.apartmentState == "LISTED", "waiting the delay")
		w.advance(2)
		local next = w.customers.offerView(session)
		expect(next ~= nil and next.offerId ~= view.offerId, "new buyer")
		w.advance(offers.buyerWalkInSeconds + offers.offerExpireSeconds + 1)
		expect(session.apartmentState == "LISTED", "expired")
		expect(w.customers.tryAccept(session, { offerId = next.offerId }) == "STALE_STATE", "expired offer refused")
	end)

	test("walk-in: the offer cannot be answered before the buyer arrives; expiry counts from arrival", function()
		local w = world()
		local session = furnished(w, 1, { "modern_sofa" })
		w.customers.tryList(session)
		w.advance(offers.customerArrivalIntervalSeconds + 0.1)
		local view = w.customers.offerView(session)
		expect(view and view.arrivesIn > 0, "walking in")
		expect(w.customers.tryAccept(session, { offerId = view.offerId }) == "STALE_STATE", "accept while walking")
		w.advance(offers.buyerWalkInSeconds)
		view = w.customers.offerView(session)
		expect(
			view.arrivesIn == 0 and view.expiresIn > offers.offerExpireSeconds - 1,
			"full offer window after arrival"
		)
		expect(w.customers.tryAccept(session, { offerId = view.offerId }) == "OK", "accept after arrival")
	end)

	-- Negotiation ----------------------------------------------------------------

	test("counter: invalid amounts are refused without consuming patience", function()
		local w = world()
		local session = furnished(w, 1, { "modern_sofa" })
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		for _, amount in { view.amount - 1, view.amount * 10, view.amount + 0.5, -5 } do
			local code = w.customers.tryCounter(session, { offerId = view.offerId, amount = amount })
			expect(code == "INVALID_AMOUNT", `amount {amount} -> {code}`)
		end
		expect(w.customers.offerView(session).patienceRemaining == view.patienceRemaining, "patience intact")
	end)

	test("counter: rejections spend patience until the buyer leaves", function()
		local w = world()
		local session = furnished(w, 1, { "modern_sofa" })
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		local coins = session.data.coins
		-- A raised counter (P < 1) with a forced high roll is always rejected.
		local amount = OfferMath.maxCounter(view.amount, w.customers.debugState(session).offer.budget)
		for attempt = 1, view.patienceRemaining do
			w.rng.force(0.999)
			local code, receipt = w.customers.tryCounter(session, { offerId = view.offerId, amount = amount })
			expect(code == "OK" and receipt == nil, `attempt {attempt}`)
		end
		expect(session.apartmentState == "LISTED" and w.customers.offerView(session) == nil, "buyer left")
		expect(session.data.coins == coins and #session.data.placed == 1, "no sale")
	end)

	test("counter: an accepted counter sells at the counter amount", function()
		local w = world()
		local session = furnished(w, 1, { "luxury_sofa", "luxury_table" })
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		local state = w.customers.debugState(session)
		local amount = OfferMath.maxCounter(view.amount, state.offer.budget)
		local coins = session.data.coins
		w.rng.force(0.0)
		local code, receipt = w.customers.tryCounter(session, { offerId = view.offerId, amount = amount })
		expect(code == "OK" and receipt and receipt.amount == amount, code)
		expect(session.data.coins == coins + amount and #session.data.placed == 0, "sold at counter")
	end)

	-- Magnate ---------------------------------------------------------------------

	test("Magnate: active-time countdown flips one pending visit, served on the next listing", function()
		local w = world()
		local session = furnished(w, 1, { "luxury_bed" })
		w.customers.debugState(session).magnateRemaining = 5
		w.advance(6)
		expect(session.data.magnate.pendingVisit, "pending after the countdown")
		w.advance(10000)
		expect(session.data.magnate.pendingVisit, "still exactly one pending visit")
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		expect(view and view.isMagnate and view.buyerId == "magnate", "Magnate served")
		local state = w.customers.debugState(session)
		expect(view.amount <= state.offer.budget, "never above the budget")
		expect(not session.data.magnate.pendingVisit and state.magnateRemaining > 0, "next interval drawn")
	end)

	test("Magnate: the clock stops when the session is untracked and persists the remainder", function()
		local w = world()
		local session = furnished(w, 1, { "modern_sofa" })
		w.customers.debugState(session).magnateRemaining = 500
		w.advance(100)
		w.customers.untrack(session)
		expect(math.abs(session.data.magnate.remainingActiveSeconds - 400) < 1e-6, "persisted remainder")
		w.advance(10000)
		expect(not session.data.magnate.pendingVisit, "no offline progress")
	end)

	test("Magnate: mean interarrival matches the configured mean (100k draws)", function()
		local rng = SeededRng.new(2024)
		local total = 0
		local samples = 100000
		for _ = 1, samples do
			total += OfferMath.drawMagnateDelay(rng)
		end
		local mean = total / samples
		local expected = offers.magnateMeanActivePlaySeconds
		expect(math.abs(mean - expected) / expected < 0.02, `mean {mean}`)
	end)

	test("sale credit never exceeds maxCoins", function()
		local w = world()
		local session = furnished(w, 1, { "luxury_bed" })
		session.data.coins = GameConfig.currency.maxCoins - 10
		w.customers.tryList(session)
		arriveBuyer(w)
		local view = w.customers.offerView(session)
		local code = w.customers.tryAccept(session, { offerId = view.offerId })
		expect(code == "OK" and session.data.coins == GameConfig.currency.maxCoins, "capped")
	end)
end
