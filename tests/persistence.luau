--!strict
-- F6 persistence tests against the in-memory ProfileRepository: rejoin keeps
-- progress, session locking, lock loss stops writes, and schema migration
-- refuses unreadable profiles instead of overwriting them. The real
-- ProfileStore/DataStore path is not exercised here (Studio/staging QA).

local Loader = require("./support/RobloxLoader")
local SeededRng = require("./support/SeededRng")

local GameConfig = Loader.load("src/shared/GameConfig")
local ProfileSchema = Loader.load("src/server/Domain/ProfileSchema")
local ProfileRepository = Loader.load("src/server/Persistence/ProfileRepository")
local DataService = Loader.load("src/server/Services/DataService")
local EconomyService = Loader.load("src/server/Services/EconomyService")

type Test = (name: string, body: () -> ()) -> ()
type Expect = (condition: boolean, message: string) -> ()

local function service(repository: any, lost: { number }?)
	return DataService.new({
		rng = SeededRng.new(1),
		startCoins = 500,
		repository = repository,
		onSessionLost = function(userId: number)
			if lost then
				table.insert(lost, userId)
			end
		end,
	})
end

local function spend(data: any, session: any, amount: number): string
	return data.mutate(session, function(draft)
		local ok, code = EconomyService.debit(draft, amount)
		return if ok then "OK" else code
	end)
end

return function(test: Test, expect: Expect)
	test("persistence: progress survives leave and rejoin (new server, same store)", function()
		local repository = ProfileRepository.memory()
		local first = service(repository)
		local session = first.load(7)
		expect(spend(first, session, 120) == "OK", "spend")
		local revision = session.data.revision
		first.release(7)
		local second = service(repository)
		local again = second.load(7)
		expect(again ~= nil and again.data.coins == 380 and again.data.revision == revision, "restored")
		expect(again.ephemeral, "memory repository is labelled ephemeral")
	end)

	test("persistence: a second server cannot open a locked profile", function()
		local repository = ProfileRepository.memory()
		local a = service(repository)
		local b = service(repository)
		expect(a.load(7) ~= nil, "first owner")
		local session, code = b.load(7)
		expect(session == nil and code == "PROFILE_NOT_READY", code)
		a.release(7)
		expect(b.load(7) ~= nil, "free after release")
	end)

	test("persistence: losing the lock stops writes and notifies once", function()
		local handle: any = nil
		local inner = ProfileRepository.memory()
		local repository = {
			open = function(userId: number)
				handle = inner.open(userId)
				return handle
			end,
		}
		local lost = {}
		local data = service(repository, lost)
		local session = data.load(7)
		handle.release()
		expect(#lost == 1 and lost[1] == 7, "notified")
		expect(session.state == "CLOSED", "closed")
		expect(spend(data, session, 10) == "PROFILE_NOT_READY", "write refused")
	end)

	test("persistence: failed mutations never reach storage", function()
		local repository = ProfileRepository.memory()
		local data = service(repository)
		local session = data.load(7)
		expect(spend(data, session, 999999) == "INSUFFICIENT_FUNDS", "refused")
		data.release(7)
		local again = service(repository).load(7)
		expect(again.data.coins == 500 and again.data.revision == 0, "storage untouched")
	end)

	test("migration: current version round-trips; newer, unknown or corrupt profiles are refused", function()
		local fresh = ProfileSchema.new(SeededRng.new(2), 100)
		local copy, problem = ProfileSchema.migrate(fresh)
		expect(copy ~= nil and copy.coins == 100, problem or "")
		local newer = table.clone(fresh)
		newer.schemaVersion = GameConfig.data.profileSchemaVersion + 1
		expect(ProfileSchema.migrate(newer) == nil, "newer build data is never downgraded")
		local corrupt = table.clone(fresh)
		corrupt.coins = -5
		expect(ProfileSchema.migrate(corrupt) == nil, "invalid coins")
		local broken = table.clone(fresh)
		broken.upgrades = nil
		expect(ProfileSchema.migrate(broken) == nil, "malformed shape")
		expect(ProfileSchema.migrate({}) == nil, "no version")
	end)

	test("migration: an unreadable saved profile is not overwritten", function()
		local store = { schemaVersion = 99, coins = 1 }
		local released = false
		local repository = {
			open = function(_userId: number)
				return {
					data = store,
					durable = true,
					isActive = function()
						return true
					end,
					write = function(_data: any)
						store = { overwritten = true } :: any
					end,
					release = function()
						released = true
					end,
					onSessionEnd = function(_listener: () -> ()) end,
				}
			end,
		}
		local session, code = service(repository).load(7)
		expect(session == nil and code == "SERVER_ERROR", code)
		expect(store.schemaVersion == 99 and released, "kept intact and released")
	end)
end
