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
	createdServerTime: number,
}

export type Offer = {
	offerId: string,
	listingId: string,
	buyerId: string,
	amount: number,
	budget: number,
	expiresAt: number,
	patienceRemaining: number,
	state: OfferState,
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

export type ServerAck = {
	requestId: string,
	ok: boolean,
	code: ResultCode,
	stateRevision: number,
	snapshot: { [string]: unknown }?,
}

return nil
