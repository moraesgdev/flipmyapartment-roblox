--!strict
-- F3 tests: rarity math, pity, profile schema, atomic mutations, RollService
-- and the hostile-client command pipeline. Deterministic (seeded RNG, fake
-- clock). Proves server logic only, not Studio networking or UI.

local Loader = require("./support/RobloxLoader")
local SeededRng = require("./support/SeededRng")

local GameConfig = Loader.load("src/shared/GameConfig")
local FurnitureCatalog = Loader.load("src/shared/FurnitureCatalog")
local RarityMath = Loader.load("src/shared/Domain/RarityMath")
local ProfileSchema = Loader.load("src/server/Domain/ProfileSchema")
local DataService = Loader.load("src/server/Services/DataService")
local RollService = Loader.load("src/server/Services/RollService")
local ApartmentService = Loader.load("src/server/Services/ApartmentService")
local CustomerService = Loader.load("src/server/Services/CustomerService")
local UpgradeService = Loader.load("src/server/Services/UpgradeService")
local CommandRouter = Loader.load("src/server/Network/CommandRouter")
local ProtocolValidator = Loader.load("src/server/Network/ProtocolValidator")

type Test = (name: string, body: () -> ()) -> ()
type Expect = (condition: boolean, message: string) -> ()

local ORDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary" }
local COST = GameConfig.currency.rollCost

-- Fresh world: data + roll + router with a fake clock and counter UIDs.
local function world(options: { coins: number?, seed: number?, rng: any?, newUid: (() -> string)? }?)
	local opts = options or {}
	local now = 0
	local uidCounter = 0
	local rng = opts.rng or SeededRng.new(opts.seed or 1234)
	local data = DataService.new({ rng = rng, startCoins = opts.coins or 100000 })
	local clock = function()
		return now
	end
	local roll = RollService.new({
		data = data,
		rng = rng,
		clock = clock,
		newUid = opts.newUid or function()
			uidCounter += 1
			return `uid-{uidCounter}`
		end,
	})
	local apartment = ApartmentService.new({ data = data })
	local router = CommandRouter.new({
		data = data,
		roll = roll,
		apartment = apartment,
		customers = CustomerService.new({
			data = data,
			rng = SeededRng.new(11),
			clock = clock,
			newId = function()
				return "id"
			end,
		}),
		upgrades = UpgradeService.new({ data = data, roll = roll, clock = clock }),
		clock = clock,
	})
	return {
		data = data,
		roll = roll,
		apartment = apartment,
		router = router,
		advance = function(seconds: number)
			now += seconds
		end,
	}
end

local function packet(requestId: string, command: string, revision: number, payload: { [string]: any }?)
	return { requestId = requestId, command = command, stateRevision = revision, payload = payload or {} }
end

return function(test: Test, expect: Expect)
	-- Rarity math ---------------------------------------------------------------

	test("odds: level 0 equals base 60/25/10/4/1; every level sums to 1", function()
		local base = RarityMath.probabilities(0)
		local expected = { Common = 0.6, Uncommon = 0.25, Rare = 0.1, Epic = 0.04, Legendary = 0.01 }
		for name, value in expected do
			expect(math.abs(base[name] - value) < 1e-12, `{name} = {base[name]}`)
		end
		for level = 0, GameConfig.upgrades.luck.maxLevel do
			local sum = 0
			for _, value in RarityMath.probabilities(level) do
				sum += value
			end
			expect(math.abs(sum - 1) < 1e-12, `level {level} sums to {sum}`)
		end
	end)

	test("odds: luck raises every upper tier's relative share monotonically", function()
		local previous = RarityMath.probabilities(0)
		for level = 1, GameConfig.upgrades.luck.maxLevel do
			local current = RarityMath.probabilities(level)
			expect(current.Common < previous.Common, `Common should fall at level {level}`)
			expect(current.Legendary > previous.Legendary, `Legendary should rise at level {level}`)
			previous = current
		end
	end)

	test("distribution: 200k draws per level match odds within 5 sigma (pity excluded)", function()
		local samples = 200000
		for _, level in { 0, 5, 15 } do
			local rng = SeededRng.new(level * 7919 + 17)
			local counts = { Common = 0, Uncommon = 0, Rare = 0, Epic = 0, Legendary = 0 }
			for _ = 1, samples do
				local rarity = RarityMath.drawRarity(rng, level, 0)
				counts[rarity] += 1
			end
			local odds = RarityMath.probabilities(level)
			for _, name in ORDER do
				local p = odds[name]
				local sigma = math.sqrt(samples * p * (1 - p))
				local delta = math.abs(counts[name] - samples * p)
				expect(delta <= 5 * sigma, `L{level} {name}: observed {counts[name]}, expected {samples * p}`)
			end
		end
	end)

	test("pity: the 50th roll only draws Epic/Legendary in their relative ratio", function()
		local rng = SeededRng.new(99)
		local epic, legendary = 0, 0
		for _ = 1, 50000 do
			local rarity, pityApplied = RarityMath.drawRarity(rng, 0, GameConfig.rarity.pityThreshold - 1)
			expect(pityApplied, "pity flag must be set")
			expect(rarity == "Epic" or rarity == "Legendary", `pity drew {rarity}`)
			if rarity == "Epic" then
				epic += 1
			else
				legendary += 1
			end
		end
		-- Base weights 4:1 -> Legendary share 0.2.
		local share = legendary / (epic + legendary)
		expect(math.abs(share - 0.2) < 0.01, `Legendary share under pity {share}`)
	end)

	test("pity streak: Epic and Legendary reset, others increment, never exceeds 49", function()
		expect(RarityMath.nextPityStreak(30, "Epic") == 0, "Epic resets")
		expect(RarityMath.nextPityStreak(48, "Legendary") == 0, "Legendary resets")
		expect(RarityMath.nextPityStreak(10, "Rare") == 11, "Rare increments")
		expect(RarityMath.nextPityStreak(49, "Common") == 49, "clamped at 49")
		expect(RarityMath.epicGuaranteeIn(0) == 50 and RarityMath.epicGuaranteeIn(49) == 1, "guarantee counter")
	end)

	test("cooldown: base at level 0, reaches the configured minimum at max level", function()
		local rolling = GameConfig.rolling
		expect(RarityMath.rollCooldownSeconds(0) == rolling.baseCooldownSeconds, "level 0")
		expect(
			math.abs(
				RarityMath.rollCooldownSeconds(GameConfig.upgrades.rollSpeed.maxLevel) - rolling.minCooldownSeconds
			) < 1e-9,
			"max level"
		)
	end)

	-- Profile schema & atomic mutation ---------------------------------------------

	test("profile: new profile is valid; tampered fields are each reported", function()
		local data = ProfileSchema.new(SeededRng.new(5), GameConfig.currency.startCoins)
		expect(#ProfileSchema.validate(data) == 0, table.concat(ProfileSchema.validate(data), "; "))
		expect(data.magnate.remainingActiveSeconds > 0, "magnate timer drawn from RNG")

		local cases = {
			function(d)
				d.coins = -1
			end,
			function(d)
				d.coins = 10.5
			end,
			function(d)
				d.pityNonEpicStreak = GameConfig.rarity.pityThreshold
			end,
			function(d)
				d.inventory = { { uid = "a", catalogId = "not_a_real_item" } }
			end,
			function(d)
				d.inventory = { { uid = "a", catalogId = "modern_sofa" } }
				d.placed = { { uid = "a", catalogId = "modern_sofa", cellX = 0, cellZ = 0, quarterTurns = 0 } }
			end,
			function(d)
				d.magnate.remainingActiveSeconds = 0 / 0
			end,
			function(d)
				d.upgrades.luck = GameConfig.upgrades.luck.maxLevel + 1
			end,
		}
		for index, tamper in cases do
			local copy = ProfileSchema.copy(data)
			tamper(copy)
			expect(#ProfileSchema.validate(copy) > 0, `tamper case {index} not detected`)
		end
	end)

	test("mutate: error, yield or invalid result leaves the profile untouched", function()
		local w = world()
		local session = w.data.load(1)
		local before = ProfileSchema.copy(session.data)
		local function unchanged(): boolean
			return session.data.coins == before.coins
				and session.data.revision == before.revision
				and #session.data.inventory == #before.inventory
		end
		expect(w.data.mutate(session, function(draft)
			draft.coins -= 1
			error("boom")
		end) == "SERVER_ERROR" and unchanged(), "error must discard the draft")
		expect(w.data.mutate(session, function(draft)
			draft.coins -= 1
			coroutine.yield()
			return "OK"
		end) == "SERVER_ERROR" and unchanged(), "yield must discard the draft")
		expect(w.data.mutate(session, function(draft)
			draft.coins = -500
			return "OK"
		end) == "SERVER_ERROR" and unchanged(), "invariant violation must discard the draft")
		expect(w.data.mutate(session, function(draft)
			draft.coins -= 1
			return "OK"
		end) == "OK", "valid mutation commits")
		expect(session.data.revision == before.revision + 1, "revision bumps once per commit")
		w.data.release(1)
		expect(w.data.mutate(session, function(_draft)
			return "OK"
		end) == "PROFILE_NOT_READY", "released session rejects writes")
	end)

	-- RollService -----------------------------------------------------------------

	test("roll: success debits once, issues one unique UID, bumps revision, starts cooldown", function()
		local w = world()
		local session = w.data.load(1)
		local coins, revision = session.data.coins, session.data.revision
		local outcome = w.roll.tryRoll(session)
		expect(outcome.code == "OK" and outcome.result ~= nil, `code {outcome.code}`)
		expect(session.data.coins == coins - COST, "debited exactly rollCost")
		expect(
			#session.data.inventory == 1 and session.data.inventory[1].uid == outcome.result.item.uid,
			"item granted"
		)
		expect(session.data.revision == revision + 1, "one revision per roll")
		expect(
			FurnitureCatalog.get(outcome.result.item.catalogId).rarity == outcome.result.rarity,
			"catalog matches rarity"
		)
		expect(w.roll.tryRoll(session).code == "COOLDOWN", "second roll inside cooldown")
		expect(session.data.coins == coins - COST, "cooldown roll must not debit")
	end)

	test("roll: no funds at streak 49 leaves coins, pity and inventory unchanged", function()
		local w = world({ coins = COST - 1 })
		local session = w.data.load(1)
		session.data.pityNonEpicStreak = GameConfig.rarity.pityThreshold - 1
		local outcome = w.roll.tryRoll(session)
		expect(outcome.code == "INSUFFICIENT_FUNDS", outcome.code)
		expect(session.data.pityNonEpicStreak == GameConfig.rarity.pityThreshold - 1, "pity must not move")
		expect(session.data.coins == COST - 1 and #session.data.inventory == 0, "no debit, no item")
	end)

	test("roll: full inventory is refused without debit", function()
		local w = world()
		local session = w.data.load(1)
		for index = 1, GameConfig.placement.maxInventoryItems do
			session.data.inventory[index] = { uid = `pre-{index}`, catalogId = "modern_sofa" }
		end
		local coins = session.data.coins
		expect(w.roll.tryRoll(session).code == "INVENTORY_FULL", "full inventory")
		expect(session.data.coins == coins, "no debit")
	end)

	test("roll: 49 non-Epic rolls then the 50th is Epic+ and resets the streak", function()
		-- Unit 0.0 always selects the first candidate: Common normally, Epic under pity.
		local w = world({ rng = SeededRng.scripted({ 0 }) })
		local session = w.data.load(1)
		for index = 1, GameConfig.rarity.pityThreshold - 1 do
			local outcome = w.roll.tryRoll(session)
			expect(outcome.code == "OK" and outcome.result.rarity == "Common", `roll {index}`)
			w.advance(10)
		end
		expect(session.data.pityNonEpicStreak == GameConfig.rarity.pityThreshold - 1, "streak at 49")
		local outcome = w.roll.tryRoll(session)
		expect(outcome.result.rarity == "Epic" and outcome.result.pityApplied, "50th roll must be Epic+")
		expect(session.data.pityNonEpicStreak == 0, "streak reset")
	end)

	test("roll: across seeds no player ever sees 50 consecutive non-Epic+ rolls", function()
		for seed = 1, 10 do
			local w = world({ seed = seed * 104729 })
			local session = w.data.load(1)
			local run, longest = 0, 0
			for _ = 1, 400 do
				local outcome = w.roll.tryRoll(session)
				expect(outcome.code == "OK", outcome.code)
				if RarityMath.isPityEligible(outcome.result.rarity) then
					run = 0
				else
					run += 1
					longest = math.max(longest, run)
				end
				w.advance(10)
				-- Keep the inventory below the cap for the long run.
				if #session.data.inventory >= GameConfig.placement.maxInventoryItems - 1 then
					session.data.inventory = {}
				end
			end
			expect(longest <= GameConfig.rarity.pityThreshold - 1, `seed {seed}: run of {longest}`)
		end
	end)

	test("roll: same catalog item twice gets distinct UIDs; UID collisions are retried", function()
		local w = world({ rng = SeededRng.scripted({ 0 }) })
		local session = w.data.load(1)
		w.roll.tryRoll(session)
		w.advance(10)
		w.roll.tryRoll(session)
		local a, b = session.data.inventory[1], session.data.inventory[2]
		expect(a.catalogId == b.catalogId and a.uid ~= b.uid, "distinct UIDs for duplicate items")

		local issued = 0
		local colliding = world({
			newUid = function()
				issued += 1
				return if issued <= 2 then "fixed" else `fresh-{issued}`
			end,
		})
		local s2 = colliding.data.load(2)
		expect(colliding.roll.tryRoll(s2).code == "OK", "first roll")
		colliding.advance(10)
		local second = colliding.roll.tryRoll(s2)
		expect(second.code == "OK" and second.result.item.uid ~= "fixed", "collision retried with a fresh UID")

		local stuck = world({
			newUid = function()
				return "always-same"
			end,
		})
		local s3 = stuck.data.load(3)
		stuck.roll.tryRoll(s3)
		stuck.advance(10)
		local coins = s3.data.coins
		expect(
			stuck.roll.tryRoll(s3).code == "SERVER_ERROR" and s3.data.coins == coins,
			"no debit when UID unavailable"
		)
	end)

	-- Command pipeline ---------------------------------------------------------------

	test("router: SYNC returns a sanitized snapshot with exactly the documented keys", function()
		local w = world()
		w.data.load(1)
		local reply = w.router.handle(1, packet("sync-1", "SYNC", 0))
		expect(reply.ok and reply.snapshot ~= nil, reply.code)
		local expectedKeys = {
			"revision",
			"coins",
			"inventory",
			"inventoryCap",
			"pityNonEpicStreak",
			"epicGuaranteeIn",
			"luckLevel",
			"rollCost",
			"rollCooldownSeconds",
			"cooldownRemaining",
			"ephemeral",
			"placed",
			"apartment",
			"upgrades",
			"autoRollEnabled",
		}
		local count = 0
		for key in reply.snapshot do
			count += 1
			expect(table.find(expectedKeys, key) ~= nil, `unexpected snapshot key {key}`)
		end
		expect(count == #expectedKeys, `snapshot has {count} keys`)
		expect(reply.snapshot.ephemeral == true, "ephemeral profiles are labelled")
	end)

	test("router: 10 replays of one ROLL request debit once", function()
		local w = world()
		local session = w.data.load(1)
		local coins = session.data.coins
		local codes = {}
		for _ = 1, 10 do
			local reply = w.router.handle(1, packet("roll-same", "ROLL", 0))
			codes[reply.code] = (codes[reply.code] or 0) + 1
			w.advance(1)
		end
		expect(codes.OK == 1, `OK count {codes.OK}`)
		expect(session.data.coins == coins - COST and #session.data.inventory == 1, "exactly one debit and item")
	end)

	test("router: spam of fresh ROLL ids during cooldown yields one roll", function()
		local w = world()
		local session = w.data.load(1)
		local coins = session.data.coins
		local okCount = 0
		for index = 1, 10 do
			local reply = w.router.handle(1, packet(`spam-{index}`, "ROLL", session.data.revision))
			if reply.ok then
				okCount += 1
			else
				expect(reply.code == "COOLDOWN" or reply.code == "RATE_LIMIT", `unexpected {reply.code}`)
			end
		end
		expect(okCount == 1 and session.data.coins == coins - COST, `{okCount} rolls succeeded`)
	end)

	test("router: forged and malformed packets are rejected without any state change", function()
		local w = world()
		local session = w.data.load(1)
		local before = ProfileSchema.copy(session.data)
		local longId = string.rep("a", GameConfig.remoteLimits.maxRequestIdLength + 1)
		local forged = {
			"not a table",
			{ requestId = "x1", command = "ROLL", stateRevision = 0, payload = {}, rarity = "Legendary" },
			packet("x2", "ROLL", 0, { rarity = "Legendary" }),
			packet("x3", "ROLL", 0, { coins = 999999 }),
			packet("x4", "ROLL", 0 / 0),
			packet("x5", "ROLL", 1.5),
			packet("x6", "ROLL", -1),
			packet(longId, "ROLL", 0),
			packet("bad id!", "ROLL", 0),
			packet("x7", "GIVE_LEGENDARY", 0),
			{ requestId = "x8", command = "ROLL", stateRevision = 0, payload = { nested = { a = 1 } } },
			{ requestId = "x9", command = "ROLL", stateRevision = 0 },
		}
		for index, bad in forged do
			local reply = w.router.handle(1, bad)
			expect(reply.code == "INVALID_PAYLOAD", `case {index} -> {reply.code}`)
		end
		expect(
			session.data.coins == before.coins
				and session.data.revision == before.revision
				and #session.data.inventory == 0,
			"forged packets changed state"
		)
		local _, reason = ProtocolValidator.validate(packet("ok-1", "ROLL", 0))
		expect(reason == nil, "a clean packet must validate")
	end)

	test("router: stale revision returns STALE_STATE with a refresh snapshot, no roll", function()
		local w = world()
		local session = w.data.load(1)
		local reply = w.router.handle(1, packet("stale-1", "ROLL", 7))
		expect(reply.code == "STALE_STATE" and reply.snapshot ~= nil, reply.code)
		expect(#session.data.inventory == 0, "no roll on stale revision")
	end)

	test("router: no session -> PROFILE_NOT_READY; unknown upgrade id -> INVALID_PAYLOAD", function()
		local w = world()
		expect(w.router.handle(42, packet("p-1", "ROLL", 0)).code == "PROFILE_NOT_READY", "no session")
		local session = w.data.load(1)
		local reply = w.router.handle(1, packet("p-2", "BUY_UPGRADE", 0, { upgradeId = "infiniteMoney" }))
		expect(reply.code == "INVALID_PAYLOAD" and session.data.revision == 0, reply.code)
	end)

	test("router: players are isolated; one player's rolls never touch another", function()
		local w = world()
		local a = w.data.load(1)
		local b = w.data.load(2)
		local bCoins = b.data.coins
		expect(w.router.handle(1, packet("a-1", "ROLL", 0)).ok, "player A rolls")
		expect(b.data.coins == bCoins and #b.data.inventory == 0, "player B unchanged")
		expect(#a.data.inventory == 1, "player A got the item")
		-- Same requestId from another player is independent.
		expect(w.router.handle(2, packet("a-1", "ROLL", 0)).ok, "player B may reuse an id string")
	end)

	test("router: rate limit refills with time; forget() clears per-player state", function()
		local w = world()
		w.data.load(1)
		local limited = 0
		for index = 1, 10 do
			if w.router.handle(1, packet(`s-{index}`, "SYNC", 0)).code == "RATE_LIMIT" then
				limited += 1
			end
		end
		expect(limited >= 8, `expected most SYNC spam limited, got {limited}`)
		w.advance(5)
		expect(w.router.handle(1, packet("s-after", "SYNC", 0)).ok, "bucket refilled")
		w.router.forget(1)
		expect(w.router.handle(1, packet("s-1", "SYNC", 0)).ok, "forget clears replay memory and buckets")
	end)
end
