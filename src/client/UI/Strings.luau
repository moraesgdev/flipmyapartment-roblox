--!strict
-- Player-facing text in one place (localization-ready keys, docs/06 §7).
-- Error copy is generic on purpose: no internal reasons are shown (docs/03 §8).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))

local Strings = {}

Strings.ROLL = "ROLL"
Strings.ROLLING = "ROLLING..."
Strings.ODDS = "ODDS"
Strings.INVENTORY = "INVENTORY"
Strings.COINS = "COINS"
Strings.TEST_PROFILE = "TEST PROFILE · NOT SAVED"
Strings.TAP_TO_CONTINUE = "Tap to continue"
Strings.PITY_HIT = "PITY GUARANTEE"
Strings.ODDS_TITLE = "DROP ODDS"
Strings.EMPTY_INVENTORY = "Roll to get your first piece of furniture."
Strings.NO_RESPONSE = "No response from the server. Syncing..."
Strings.ROOM = "ROOM"
Strings.PLACE = "PLACE"
Strings.ROTATE = "ROTATE"
Strings.CANCEL = "CANCEL"
Strings.MOVE = "MOVE"
Strings.STORE = "STORE"
Strings.CLOSE = "CLOSE"
Strings.SPOT_OK = "Good spot - tap PLACE"
Strings.PLACING_HINT = "Click to place · R rotate · Esc cancel"
Strings.SELECTED_HINT = "Move it or store it in your inventory"

function Strings.roomInfo(placed: number, capacity: number, ratio: number): string
	return `ROOM {placed}/{capacity} · {math.floor(ratio * 100 + 0.5)}% FLOOR`
end

function Strings.cost(amount: number): string
	return `{amount} coins`
end

function Strings.cooldown(seconds: number): string
	return string.format("Ready in %.1fs", seconds)
end

function Strings.epicGuarantee(rolls: number): string
	return if rolls <= 1 then "EPIC+ GUARANTEED NEXT" else `EPIC+ IN {rolls}`
end

function Strings.inventoryCount(count: number, cap: number): string
	return `{count} / {cap}`
end

function Strings.oddsFooter(threshold: number): string
	return `Epic or better is guaranteed at least once every {threshold} rolls.`
end

local RESULT_MESSAGES: { [string]: string } = {
	PROFILE_NOT_READY = "Your profile is still loading.",
	RATE_LIMIT = "Slow down a little.",
	COOLDOWN = "Rolling is on cooldown.",
	INVALID_PAYLOAD = "That action is not available.",
	INSUFFICIENT_FUNDS = "Not enough coins.",
	INVENTORY_FULL = "Inventory is full.",
	STALE_STATE = "State refreshed. Try again.",
	DUPLICATE_REQUEST = "Already processed.",
	NOT_OWNER = "That item is not available.",
	INVALID_POSITION = "Can't place it here.",
	OCCUPIED = "Something is already there.",
	CAP_REACHED = "All placement slots are in use.",
	SERVER_ERROR = "Something went wrong. Nothing was charged.",
}

function Strings.result(code: Types.ResultCode): string
	return RESULT_MESSAGES[code] or "Something went wrong."
end

function Strings.formatNumber(value: number): string
	local text = tostring(math.floor(value))
	local formatted = string.reverse((string.gsub(string.reverse(text), "(%d%d%d)", "%1,")))
	return (string.gsub(formatted, "^,", ""))
end

return table.freeze(Strings)
