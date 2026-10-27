--!strict
-- Authoritative shared type contracts (docs/11-DATA-DICTIONARY.md).
-- Type-only module: it holds no gameplay values.

export type Rarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary"
export type Style = "Modern" | "Gamer" | "Rustic" | "Minimalist" | "Luxury" | "Cozy"
export type Category = "Sofa" | "Bed" | "Table" | "Lamp" | "Decor"
export type UpgradeId = "luck" | "rollSpeed" | "autoRoll" | "placementSlots"
export type QuarterTurns = number -- integer in [0, 3]; validated at the protocol boundary

export type ApartmentState = "EDITING" | "LISTED" | "OFFER_ACTIVE" | "SOLD"
export type OfferState = "PENDING" | "ACCEPTED" | "DECLINED" | "EXPIRED" | "BUYER_LEFT"
export type SessionState = "LOADING" | "READY" | "CLOSING" | "CLOSED"

export type ResultCode =
	"OK"
	| "PROFILE_NOT_READY"
	| "RATE_LIMIT"
	| "COOLDOWN"
	| "INVALID_PAYLOAD"
	| "INVALID_AMOUNT"
	| "INSUFFICIENT_FUNDS"
	| "INVENTORY_FULL"
	| "NOT_OWNER"
	| "INVALID_POSITION"
	| "OCCUPIED"
	| "STALE_STATE"
	| "DUPLICATE_REQUEST"
	| "LISTING_NOT_READY"
	| "OFFER_EXPIRED"
	| "CAP_REACHED"
	| "SERVER_ERROR"

export type CommandName =
	"ROLL"
	| "PLACE"
	| "REMOVE"
	| "LIST"
	| "ACCEPT"
	| "DECLINE"
	| "COUNTER"
	| "BUY_UPGRADE"
	| "BUY_APARTMENT_TIER"
	| "SET_AUTO_ROLL"
	-- Read-only state fetch (ADR-0007): never mutates, rate-limited.
	| "SYNC"

-- Catalog -------------------------------------------------------------------

-- Authored catalog row; carries no economic numbers.
export type FurnitureRecord = {
	id: string,
	name: string,
	style: Style,
	category: Category,
	rarity: Rarity,
	builderId: string,
	visualBrief: string,
}

export type FurnitureDefinition = {
	id: string,
	name: string,
	style: Style,
	category: Category,
	rarity: Rarity,
	baseValue: number, -- resolved from GameConfig.furnitureBaseValues[id]
	builderId: string,
	visualBrief: string,
}

-- Authored buyer row; carries no budget or patience numbers.
export type CustomerRecord = {
	id: string,
	name: string,
	preferredStyle: Style,
	rare: boolean,
	dialogue: string,
}

export type CustomerProfile = {
	id: string,
	name: string,
	preferredStyle: Style,
	rare: boolean,
	dialogue: string,
	budgetMin: number, -- resolved from GameConfig.customers.settingsById[id]
	budgetMax: number,
	patience: number,
}

-- Player profile (persistence schema v1) --------------------------------------

export type InventoryItem = {
	uid: string,
	catalogId: string,
}

export type PlacedItem = {
	uid: string,
	catalogId: string,
	cellX: number,
	cellZ: number,
	quarterTurns: QuarterTurns,
}

export type UpgradeLevels = {
	luck: number,
	rollSpeed: number,
	autoRoll: number,
	placementSlots: number,
}

export type MagnateState = {
	remainingActiveSeconds: number,
	pendingVisit: boolean,
}

export type PlayerProfileData = {
	schemaVersion: number,
	coins: number,
	inventory: { InventoryItem },
	placed: { PlacedItem },
	pityNonEpicStreak: number,
	upgrades: UpgradeLevels,
	apartmentTier: number,
	magnate: MagnateState,
	revision: number,
}

-- Grid ----------------------------------------------------------------------

export type GridCell = {
	x: number,
	z: number,
}

export type GridFootprint = {
	widthCells: number,
	depthCells: number,
}

-- Listing / offers (server-only records) --------------------------------------

export type ListingSnapshot = {
	listingId: string,
	apartmentRevision: number,
	placedUids: { string },
	sumBaseValue: number,
	occupancyRatio: number,
	createdServerTime: number,
}

export type Offer = {
	offerId: string,
	listingId: string,
	buyerId: string,
	amount: number,
	budget: number,
	arrivesAt: number,
	expiresAt: number,
	patienceRemaining: number,
	state: OfferState,
	affinity: number,
	styleMultiplier: number,
	occupancyFactor: number,
}

-- Client view of the current offer: no budget, no RNG state.
export type OfferView = {
	offerId: string,
	buyerId: string,
	buyerName: string,
	preferredStyle: Style,
	dialogue: string,
	isMagnate: boolean,
	amount: number,
	-- Seconds until the buyer NPC reaches the player (0 = can negotiate).
	arrivesIn: number,
	expiresIn: number,
	patienceRemaining: number,
	affinity: number,
	styleMultiplier: number,
	occupancyFactor: number,
	-- Counter cap as a ratio of the offer (the budget stays secret).
	maxCounterRatio: number,
}

export type SaleReceipt = {
	buyerId: string,
	amount: number,
	itemsSold: number,
}

-- Protocol ------------------------------------------------------------------

export type ClientCommand = {
	requestId: string,
	command: CommandName,
	stateRevision: number,
	payload: { [string]: unknown },
}

export type PlacePayload = {
	itemUid: string,
	cellX: number,
	cellZ: number,
	quarterTurns: QuarterTurns,
}

-- Full sanitized player state (join, SYNC, STALE_STATE). Never contains
-- session internals, RNG state or other players' data.
export type ClientSnapshot = {
	revision: number,
	coins: number,
	inventory: { InventoryItem },
	inventoryCap: number,
	pityNonEpicStreak: number,
	-- Rolls until Epic+ is guaranteed, counting the guaranteed roll itself.
	epicGuaranteeIn: number,
	luckLevel: number,
	rollCost: number,
	rollCooldownSeconds: number,
	cooldownRemaining: number,
	-- True while profiles are pre-F6 test data that is not saved.
	ephemeral: boolean,
	placed: { PlacedItem },
	-- Levels only; prices are recomputed client-side from UpgradeMath.
	upgrades: UpgradeLevels,
	autoRollEnabled: boolean,
	apartment: ApartmentView,
	offer: OfferView?,
}

-- Client view of the player's apartment (render + local preview only; the
-- server recomputes every placement from its own grid).
export type ApartmentView = {
	state: ApartmentState,
	tier: number,
	plotIndex: number,
	-- World position of the room's floor corner (cell 0,0), floor top height.
	originX: number,
	originY: number,
	originZ: number,
	widthCells: number,
	depthCells: number,
	placementCapacity: number,
	occupancyRatio: number,
	maxOccupancyRatio: number,
}

-- Small post-command state; the full snapshot is only sent when needed.
export type StateSummary = {
	revision: number,
	coins: number,
	inventoryCount: number,
	pityNonEpicStreak: number,
	epicGuaranteeIn: number,
	cooldownRemaining: number,
}

export type RollResult = {
	item: InventoryItem,
	rarity: Rarity,
	pityApplied: boolean,
}

export type ServerAck = {
	kind: "ack",
	requestId: string,
	command: string,
	ok: boolean,
	code: ResultCode,
	stateRevision: number,
	summary: StateSummary?,
	snapshot: ClientSnapshot?,
	roll: RollResult?,
	sale: SaleReceipt?,
}

export type ServerPush = {
	kind: "snapshot",
	snapshot: ClientSnapshot,
}

export type ServerMessage = ServerAck | ServerPush

return nil
