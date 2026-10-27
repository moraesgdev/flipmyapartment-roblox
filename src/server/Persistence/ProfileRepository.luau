--!strict
-- Storage boundary for player profiles (ADR-0003). DataService only sees a
-- ProfileHandle: the raw saved table, whether it is durable, a write hook and
-- the session lifecycle. Two implementations:
--
--   memory()        in-process store with a session lock; used by tests and
--                   as the "nothing is saved" fallback (ephemeral profiles).
--   profileStore()  pinned ProfileStore (vendor/), session-locked DataStore
--                   with internal autosave; Mock in Studio (ADR-0003).

export type ProfileHandle = {
	-- Raw saved table; nil for a brand-new profile.
	data: { [string]: any }?,
	-- True when writes survive a server shutdown (real DataStore).
	durable: boolean,
	-- False once the session lock is lost; economic writes must stop.
	isActive: () -> boolean,
	-- Replaces the persisted table with a committed profile snapshot.
	write: (data: { [string]: any }) -> (),
	release: () -> (),
	onSessionEnd: (listener: () -> ()) -> (),
}

export type ProfileRepository = {
	-- May yield (DataStore). nil when the session could not be started.
	open: (userId: number) -> ProfileHandle?,
}

local ProfileRepository = {}

local function key(userId: number): string
	return `Player_{userId}`
end

function ProfileRepository.memory(): ProfileRepository
	local saved: { [string]: { [string]: any } } = {}
	local locked: { [string]: boolean } = {}

	return {
		open = function(userId)
			local profileKey = key(userId)
			if locked[profileKey] then
				-- Another live session owns it (no stealing in memory).
				return nil
			end
			locked[profileKey] = true
			local active = true
			local listeners: { () -> () } = {}
			local handle: ProfileHandle = {
				data = saved[profileKey],
				durable = false,
				isActive = function()
					return active
				end,
				write = function(data)
					if active then
						saved[profileKey] = data
					end
				end,
				release = function()
					if not active then
						return
					end
					active = false
					locked[profileKey] = nil
					for _, listener in listeners do
						listener()
					end
				end,
				onSessionEnd = function(listener)
					table.insert(listeners, listener)
				end,
			}
			return handle
		end,
	}
end

-- `store` is ProfileStore.New(...) or its .Mock; `durable` says which.
function ProfileRepository.profileStore(store: any, durable: boolean): ProfileRepository
	return {
		open = function(userId)
			local player = game:GetService("Players"):GetPlayerByUserId(userId)
			local profile = store:StartSessionAsync(key(userId), {
				Cancel = function()
					-- Stop retrying when the player already left.
					return player ~= nil and player.Parent == nil
				end,
			})
			if profile == nil then
				return nil
			end
			profile:AddUserId(userId)
			local raw = profile.Data
			local isNew = type(raw) ~= "table" or raw.schemaVersion == nil
			local handle: ProfileHandle = {
				data = if isNew then nil else raw,
				durable = durable,
				isActive = function()
					return profile:IsActive()
				end,
				write = function(data)
					if profile:IsActive() then
						profile.Data = data
					end
				end,
				release = function()
					if profile:IsActive() then
						profile:EndSession()
					end
				end,
				onSessionEnd = function(listener)
					profile.OnSessionEnd:Connect(listener)
				end,
			}
			return handle
		end,
	}
end

return table.freeze(ProfileRepository)
