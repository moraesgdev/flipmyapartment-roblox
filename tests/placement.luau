--!strict
-- F4 tests: grid math, rotation, bounds, doorway, overlap, capacity,
-- occupancy cap, UID ownership/round trip, plot allocation and the PLACE /
-- REMOVE command pipeline. Deterministic; proves server logic, not Studio.

local Loader = require("./support/RobloxLoader")
local SeededRng = require("./support/SeededRng")

local GameConfig = Loader.load("src/shared/GameConfig")
local OccupancyGrid = Loader.load("src/shared/Domain/OccupancyGrid")
local ProfileSchema = Loader.load("src/server/Domain/ProfileSchema")
local DataService = Loader.load("src/server/Services/DataService")
local RollService = Loader.load("src/server/Services/RollService")
local ApartmentService = Loader.load("src/server/Services/ApartmentService")
local CustomerService = Loader.load("src/server/Services/CustomerService")
local UpgradeService = Loader.load("src/server/Services/UpgradeService")
local CommandRouter = Loader.load("src/server/Network/CommandRouter")

type Test = (name: string, body: () -> ()) -> ()
type Expect = (condition: boolean, message: string) -> ()

local function world()
	local now = 0
	local data = DataService.new({ rng = SeededRng.new(7), startCoins = 1000 })
	local clock = function()
		return now
	end
	local counter = 0
	local roll = RollService.new({
		data = data,
		rng = SeededRng.new(9),
		clock = clock,
		newUid = function()
			counter += 1
			return `r-{counter}`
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
	return { data = data, apartment = apartment, router = router }
end

-- Ready session with a plot and the given items in its inventory.
local function readySession(w: any, userId: number, items: { { uid: string, catalogId: string } })
	local session = w.data.load(userId)
	assert(w.apartment.assignPlot(session), "plot")
	for _, item in items do
		table.insert(session.data.inventory, { uid = item.uid, catalogId = item.catalogId })
	end
	return session
end

local function place(uid: string, x: number, z: number, turns: number)
	return { itemUid = uid, cellX = x, cellZ = z, quarterTurns = turns }
end

return function(test: Test, expect: Expect)
	test("grid: tier rooms match config and reserve a doorway", function()
		local grid = GameConfig.placement.gridSizeStuds
		for tier, config in GameConfig.placement.apartmentTiers do
			local room = OccupancyGrid.room(tier)
			expect(room.widthCells == config.widthStuds / grid, `tier {tier} width`)
			expect(room.depthCells == config.depthStuds / grid, `tier {tier} depth`)
			expect(room.entranceX1 > room.entranceX0 and room.entranceZ0 < room.depthCells, "doorway reserved")
			local reserved = (room.entranceX1 - room.entranceX0) * (room.depthCells - room.entranceZ0)
			expect(room.usableCells == room.widthCells * room.depthCells - reserved, "usable excludes doorway")
		end
		expect(OccupancyGrid.room(99) == nil, "unknown tier")
	end)

	test("grid: four quarter turns return the original footprint; odd turns swap", function()
		for _, category in { "Sofa", "Bed", "Table", "Lamp", "Decor" } do
			local w0, d0 = OccupancyGrid.footprint(category, 0)
			local w1, d1 = OccupancyGrid.footprint(category, 1)
			local w4, d4 = OccupancyGrid.footprint(category, 4)
			expect(w1 == d0 and d1 == w0, `{category} 90 degrees swaps`)
			expect(w4 == w0 and d4 == d0, `{category} 360 degrees is the identity`)
		end
	end)

	test("grid: bounds hold after rotation (rotated sofa on the room border)", function()
		local room = OccupancyGrid.room(1)
		local w = OccupancyGrid.footprint("Sofa", 1)
		expect(OccupancyGrid.check(room, {}, "modern_sofa", room.widthCells - w, 0, 1) == "OK", "flush right")
		expect(
			OccupancyGrid.check(room, {}, "modern_sofa", room.widthCells - w + 1, 0, 1) == "INVALID_POSITION",
			"one cell past the wall"
		)
		expect(OccupancyGrid.check(room, {}, "modern_sofa", -1, 0, 0) == "INVALID_POSITION", "negative x")
	end)

	test("grid: doorway, non-integers, NaN and bad turns are refused", function()
		local room = OccupancyGrid.room(1)
		expect(
			OccupancyGrid.check(room, {}, "cozy_decor", room.entranceX0, room.entranceZ0, 0) == "INVALID_POSITION",
			"doorway"
		)
		for _, bad in { { 1.5, 0, 0 }, { 0, 0 / 0, 0 }, { 0, 0, 4 }, { 0, 0, -1 }, { 0, 0, 0.5 } } do
			local code = OccupancyGrid.check(room, {}, "cozy_decor", bad[1], bad[2], bad[3])
			expect(code == "INVALID_POSITION", `bad input {tostring(bad[1])},{tostring(bad[2])},{tostring(bad[3])}`)
		end
	end)

	test("grid: overlap is OCCUPIED; touching edges is fine", function()
		local room = OccupancyGrid.room(1)
		local w = OccupancyGrid.footprint("Table", 0)
		local placed = { { uid = "a", catalogId = "modern_table", cellX = 0, cellZ = 0, quarterTurns = 0 } }
		local occupancy = OccupancyGrid.occupancy(placed)
		expect(OccupancyGrid.check(room, occupancy, "rustic_table", w - 1, 0, 0) == "OCCUPIED", "overlap")
		expect(OccupancyGrid.check(room, occupancy, "rustic_table", w, 0, 0) == "OK", "adjacent")
	end)

	test("place/remove: one UID moves inventory -> placed -> inventory exactly once", function()
		local w = world()
		local session = readySession(w, 1, { { uid = "u1", catalogId = "modern_sofa" } })
		local revision = session.data.revision
		expect(w.apartment.tryPlace(session, place("u1", 2, 2, 0)) == "OK", "place")
		expect(#session.data.inventory == 0 and #session.data.placed == 1, "moved to placed")
		expect(session.data.revision == revision + 1, "one revision")
		expect(w.apartment.tryPlace(session, place("u1", 40, 2, 0)) == "NOT_OWNER", "cannot place twice")
		expect(w.apartment.tryRemove(session, { itemUid = "u1" }) == "OK", "remove")
		expect(#session.data.placed == 0 and session.data.inventory[1].uid == "u1", "same UID back")
		expect(w.apartment.tryRemove(session, { itemUid = "u1" }) == "NOT_OWNER", "cannot remove twice")
	end)

	test("place: another player's UID or an unknown UID is NOT_OWNER", function()
		local w = world()
		local a = readySession(w, 1, { { uid = "a1", catalogId = "modern_sofa" } })
		local b = readySession(w, 2, {})
		expect(w.apartment.tryPlace(b, place("a1", 2, 2, 0)) == "NOT_OWNER", "cross-player")
		expect(w.apartment.tryPlace(b, place("ghost", 2, 2, 0)) == "NOT_OWNER", "unknown")
		expect(#a.data.inventory == 1 and #b.data.placed == 0, "nothing moved")
	end)

	test("place: rejected positions leave inventory and placed untouched", function()
		local w = world()
		local session = readySession(w, 1, {
			{ uid = "u1", catalogId = "modern_table" },
			{ uid = "u2", catalogId = "rustic_table" },
		})
		expect(w.apartment.tryPlace(session, place("u1", 0, 0, 0)) == "OK", "first")
		local revision = session.data.revision
		expect(w.apartment.tryPlace(session, place("u2", 1, 1, 0)) == "OCCUPIED", "overlap")
		expect(w.apartment.tryPlace(session, place("u2", 9999, 0, 0)) == "INVALID_POSITION", "outside")
		expect(session.data.revision == revision and #session.data.inventory == 1, "untouched")
	end)

	test("place: capacity (placement slots) is enforced", function()
		local w = world()
		local items = {}
		for index = 1, 12 do
			table.insert(items, { uid = `d{index}`, catalogId = "cozy_decor" })
		end
		local session = readySession(w, 1, items)
		local capacity = OccupancyGrid.placementCapacity(0)
		local fw = OccupancyGrid.footprint("Decor", 0)
		for index = 1, capacity do
			expect(w.apartment.tryPlace(session, place(`d{index}`, (index - 1) * fw, 0, 0)) == "OK", `slot {index}`)
		end
		expect(
			w.apartment.tryPlace(session, place(`d{capacity + 1}`, capacity * fw, 0, 0)) == "CAP_REACHED",
			"over capacity"
		)
	end)

	test("place: the occupancy cap stops placement while floor space is still free", function()
		local w = world()
		local items = {}
		for index = 1, 40 do
			table.insert(items, { uid = `b{index}`, catalogId = "modern_bed" })
		end
		local session = readySession(w, 1, items)
		session.data.upgrades.placementSlots = GameConfig.upgrades.placementSlots.maxLevel
		local room = OccupancyGrid.room(1)
		local bw, bd = OccupancyGrid.footprint("Bed", 0)
		local capped = false
		local next = 1
		for z = 0, room.depthCells - bd, bd do
			for x = 0, room.widthCells - bw, bw do
				local occupancy = OccupancyGrid.occupancy(session.data.placed)
				if OccupancyGrid.check(room, occupancy, "modern_bed", x, z, 0) ~= "OK" then
					continue
				end
				local code = w.apartment.tryPlace(session, place(`b{next}`, x, z, 0))
				if code == "OK" then
					next += 1
				elseif code == "INVALID_POSITION" then
					capped = true
				end
			end
		end
		local _, occupied = OccupancyGrid.occupancy(session.data.placed)
		local ratio = OccupancyGrid.occupancyRatio(room, occupied)
		expect(ratio <= GameConfig.placement.maxOccupancyRatio, `ratio {ratio}`)
		expect(capped, "the ratio cap should refuse a geometrically free spot")
	end)

	test("profile schema rejects overlapping or out-of-room placed items", function()
		local data = ProfileSchema.new(SeededRng.new(3), 100)
		data.placed = {
			{ uid = "x", catalogId = "modern_table", cellX = 0, cellZ = 0, quarterTurns = 0 },
			{ uid = "y", catalogId = "rustic_table", cellX = 1, cellZ = 1, quarterTurns = 0 },
		}
		expect(#ProfileSchema.validate(data) > 0, "overlap must be invalid")
		data.placed = { { uid = "x", catalogId = "modern_table", cellX = 5000, cellZ = 0, quarterTurns = 0 } }
		expect(#ProfileSchema.validate(data) > 0, "outside must be invalid")
		data.placed = { { uid = "x", catalogId = "modern_table", cellX = 0, cellZ = 0, quarterTurns = 0 } }
		expect(#ProfileSchema.validate(data) == 0, "legal placement is valid")
	end)

	test("plots: unique per player, freed on release, capped by maxPlots", function()
		local w = world()
		local a = w.data.load(1)
		local b = w.data.load(2)
		expect(w.apartment.assignPlot(a) and w.apartment.assignPlot(b), "assigned")
		expect(a.plotIndex ~= b.plotIndex and a.plotIndex > 0, "distinct plots")
		local freed = a.plotIndex
		w.apartment.releasePlot(a)
		local c = w.data.load(3)
		expect(w.apartment.assignPlot(c) and c.plotIndex == freed, "freed plot reused")
		for userId = 10, 10 + GameConfig.apartment.maxPlots do
			w.apartment.assignPlot(w.data.load(userId))
		end
		expect(not w.apartment.assignPlot(w.data.load(999)), "no plot beyond maxPlots")
	end)

	test("router: PLACE/REMOVE round trip with snapshot, replay and forged payloads", function()
		local w = world()
		local session = readySession(w, 1, { { uid = "u1", catalogId = "gamer_sofa" } })
		local function packet(id: string, command: string, payload: any)
			return { requestId = id, command = command, stateRevision = session.data.revision, payload = payload }
		end
		local reply = w.router.handle(1, packet("p1", "PLACE", place("u1", 3, 3, 1)))
		expect(reply.ok and reply.snapshot and #reply.snapshot.placed == 1, reply.code)
		expect(reply.snapshot.apartment.plotIndex == session.plotIndex, "apartment view")
		expect(w.router.handle(1, packet("p1", "PLACE", place("u1", 3, 3, 1))).code == "DUPLICATE_REQUEST", "replay")
		local forged = {
			{ itemUid = "u1", cellX = "3", cellZ = 3, quarterTurns = 0 },
			{ itemUid = "u1", cellX = 3, cellZ = 3 },
			{ itemUid = "u1", cellX = 3, cellZ = 3, quarterTurns = 0, cframe = "0,0,0" },
			{ itemUid = "", cellX = 3, cellZ = 3, quarterTurns = 0 },
			{ itemUid = "u1", cellX = 1e9, cellZ = 3, quarterTurns = 0 },
		}
		for index, payload in forged do
			local code = w.router.handle(1, packet(`f{index}`, "PLACE", payload)).code
			expect(code == "INVALID_PAYLOAD", `forged {index} -> {code}`)
		end
		local removed = w.router.handle(1, packet("r1", "REMOVE", { itemUid = "u1" }))
		expect(removed.ok and #removed.snapshot.inventory == 1 and #removed.snapshot.placed == 0, removed.code)
	end)
end
