--!strict
-- Client-side mirror of the last authoritative server state. The UI renders
-- only from here; nothing in this module decides an economic outcome.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))

type ClientSnapshot = Types.ClientSnapshot
type InventoryItem = Types.InventoryItem
type StateSummary = Types.StateSummary

export type ClientState = {
	snapshot: ClientSnapshot?,
	-- Local os.clock() time when the roll cooldown ends.
	cooldownEndsAt: number,
	onChanged: (listener: () -> ()) -> (),
	applySnapshot: (snapshot: ClientSnapshot) -> (),
	-- Returns false when the summary disagrees with local state (caller SYNCs).
	applySummary: (summary: StateSummary) -> boolean,
	addItem: (item: InventoryItem) -> (),
	revision: () -> number,
}

local ClientState = {}

function ClientState.new(): ClientState
	local listeners: { () -> () } = {}
	local state = {} :: ClientState
	state.snapshot = nil
	state.cooldownEndsAt = 0

	local function notify()
		for _, listener in listeners do
			task.spawn(listener)
		end
	end

	function state.onChanged(listener)
		table.insert(listeners, listener)
	end

	function state.applySnapshot(snapshot)
		state.snapshot = snapshot
		state.cooldownEndsAt = os.clock() + snapshot.cooldownRemaining
		notify()
	end

	function state.applySummary(summary)
		local snapshot = state.snapshot
		if snapshot == nil then
			return false
		end
		snapshot.revision = summary.revision
		snapshot.coins = summary.coins
		snapshot.pityNonEpicStreak = summary.pityNonEpicStreak
		snapshot.epicGuaranteeIn = summary.epicGuaranteeIn
		state.cooldownEndsAt = os.clock() + summary.cooldownRemaining
		notify()
		return #snapshot.inventory == summary.inventoryCount
	end

	function state.addItem(item)
		local snapshot = state.snapshot
		if snapshot == nil then
			return
		end
		for _, existing in snapshot.inventory do
			if existing.uid == item.uid then
				return
			end
		end
		table.insert(snapshot.inventory, { uid = item.uid, catalogId = item.catalogId })
	end

	function state.revision()
		local snapshot = state.snapshot
		return if snapshot then snapshot.revision else 0
	end

	return state
end

return table.freeze(ClientState)
