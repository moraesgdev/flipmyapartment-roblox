--!strict
-- Listing, buyers, the Magnate clock, offers and negotiation (docs/02 §5-§7,
-- docs/15 §6-§7). Offers, budgets and quotes live only here on the server;
-- money moves only through EconomyService.settleSale inside one DataService
-- mutation, so a sale consumes the listed UIDs and credits exactly once.
--
-- Apartment state machine (session.apartmentState):
--   EDITING -LIST-> LISTED -buyer arrives-> OFFER_ACTIVE
--   OFFER_ACTIVE -ACCEPT / accepted COUNTER-> (sale) -> EDITING
--   OFFER_ACTIVE -DECLINE / expiry / patience out-> LISTED
--   LISTED -LIST (again, no offer)-> EDITING   (unlist, ADR-0010)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CustomerProfiles = require(Shared:WaitForChild("CustomerProfiles"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OccupancyGrid = require(Shared:WaitForChild("Domain"):WaitForChild("OccupancyGrid"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local EconomyService = require(script.Parent:WaitForChild("EconomyService"))
local OfferMath = require(script.Parent.Parent:WaitForChild("Domain"):WaitForChild("OfferMath"))

type ResultCode = Types.ResultCode
type Session = DataService.Session
type SaleReceipt = Types.SaleReceipt

local MAGNATE_ID = "magnate"

type BuyerState = {
	listing: Types.ListingSnapshot?,
	offer: Types.Offer?,
	nextBuyerAt: number,
	-- Active-play countdown, in memory; persisted on pending flips and leave.
	magnateRemaining: number,
}

export type CustomerServiceDeps = {
	data: DataService.DataService,
	rng: RarityMath.Rng,
	clock: () -> number,
	newId: () -> string,
	-- Called when a tick changed what a player should see (new/expired offer).
	onChanged: ((userId: number) -> ())?,
}

export type CustomerService = {
	track: (session: Session) -> (),
	untrack: (session: Session) -> (),
	tryList: (session: Session) -> ResultCode,
	tryAccept: (session: Session, payload: { [string]: unknown }) -> (ResultCode, SaleReceipt?),
	tryDecline: (session: Session, payload: { [string]: unknown }) -> ResultCode,
	tryCounter: (session: Session, payload: { [string]: unknown }) -> (ResultCode, SaleReceipt?),
	tick: (dt: number) -> (),
	offerView: (session: Session) -> Types.OfferView?,
	-- Test/diagnostic view of the hidden state (never sent to clients).
	debugState: (session: Session) -> BuyerState?,
}

local CustomerService = {}

local function regularBuyers(): { Types.CustomerProfile }
	local list = {}
	for _, profile in CustomerProfiles.list do
		if not profile.rare then
			table.insert(list, profile)
		end
	end
	return list
end

function CustomerService.new(deps: CustomerServiceDeps): CustomerService
	local states: { [number]: BuyerState } = {}
	local tracked: { [number]: Session } = {}
	local regular = regularBuyers()
	local offers = GameConfig.offers
	local service = {} :: CustomerService

	local function notify(session: Session)
		if deps.onChanged then
			deps.onChanged(session.userId)
		end
	end

	function service.track(session)
		if states[session.userId] then
			return
		end
		tracked[session.userId] = session
		states[session.userId] = {
			listing = nil,
			offer = nil,
			nextBuyerAt = 0,
			magnateRemaining = session.data.magnate.remainingActiveSeconds,
		}
	end

	function service.untrack(session)
		local state = states[session.userId]
		if state and session.state == "READY" then
			-- Persist the active-play countdown (no offline decay, docs/02 §6).
			local remaining = math.max(0, state.magnateRemaining)
			deps.data.mutate(session, function(draft)
				draft.magnate.remainingActiveSeconds = remaining
				return "OK"
			end)
		end
		states[session.userId] = nil
		tracked[session.userId] = nil
	end

	function service.debugState(session)
		return states[session.userId]
	end

	local function closeOffer(session: Session, state: BuyerState, delay: number)
		state.offer = nil
		session.apartmentState = "LISTED"
		state.nextBuyerAt = deps.clock() + delay
	end

	function service.tryList(session)
		local state = states[session.userId]
		if session.state ~= "READY" or state == nil then
			return "PROFILE_NOT_READY"
		end
		if session.apartmentState == "LISTED" and state.offer == nil then
			-- Unlist: editing resumes, nothing else changes.
			state.listing = nil
			session.apartmentState = "EDITING"
			return "OK"
		end
		if session.apartmentState ~= "EDITING" then
			return "STALE_STATE"
		end
		local data = session.data
		if #data.placed == 0 then
			return "LISTING_NOT_READY"
		end
		local room = OccupancyGrid.room(data.apartmentTier)
		if room == nil then
			return "SERVER_ERROR"
		end
		local _, occupied = OccupancyGrid.occupancy(data.placed)
		local ratio = OccupancyGrid.occupancyRatio(room, occupied)
		if OfferMath.occupancyFactor(ratio) == nil then
			return "LISTING_NOT_READY"
		end
		local uids = {}
		for _, item in data.placed do
			table.insert(uids, item.uid)
		end
		table.sort(uids)
		state.listing = {
			listingId = deps.newId(),
			apartmentRevision = data.revision,
			placedUids = uids,
			sumBaseValue = OfferMath.sumBaseValue(data.placed),
			occupancyRatio = ratio,
			createdServerTime = deps.clock(),
		}
		state.offer = nil
		state.nextBuyerAt = deps.clock() + offers.customerArrivalIntervalSeconds
		session.apartmentState = "LISTED"
		return "OK"
	end

	local function makeOffer(session: Session, state: BuyerState)
		local listing = state.listing :: Types.ListingSnapshot
		local data = session.data
		local magnate = data.magnate.pendingVisit
		local profile = if magnate
			then CustomerProfiles.get(MAGNATE_ID) :: Types.CustomerProfile
			else regular[deps.rng.nextInteger(1, #regular)]
		local affinity = OfferMath.affinity(data.placed, profile.preferredStyle)
		local occupancyFactor = OfferMath.occupancyFactor(listing.occupancyRatio) :: number
		local budget = OfferMath.drawBudget(deps.rng, profile)
		local quote = OfferMath.quote(deps.rng, listing.sumBaseValue, affinity, occupancyFactor, magnate, budget)
		if magnate then
			-- The pending visit is consumed and the next interval drawn (no queue).
			state.magnateRemaining = OfferMath.drawMagnateDelay(deps.rng)
			local remaining = state.magnateRemaining
			deps.data.mutate(session, function(draft)
				draft.magnate.pendingVisit = false
				draft.magnate.remainingActiveSeconds = remaining
				return "OK"
			end)
		end
		if quote.amount <= 0 then
			state.nextBuyerAt = deps.clock() + offers.afterDeclineDelaySeconds
			return
		end
		-- The buyer NPC walks in first; the offer clock starts on arrival.
		local arrivesAt = deps.clock() + offers.buyerWalkInSeconds
		state.offer = {
			offerId = deps.newId(),
			listingId = listing.listingId,
			buyerId = profile.id,
			amount = quote.amount,
			budget = budget,
			arrivesAt = arrivesAt,
			expiresAt = arrivesAt + offers.offerExpireSeconds,
			patienceRemaining = profile.patience,
			state = "PENDING",
			affinity = affinity,
			styleMultiplier = quote.styleMultiplier,
			occupancyFactor = occupancyFactor,
		}
		session.apartmentState = "OFFER_ACTIVE"
	end

	function service.tick(dt)
		local now = deps.clock()
		for userId, session in tracked do
			local state = states[userId]
			if state == nil or session.state ~= "READY" then
				continue
			end
			local changed = false
			-- Magnate clock: only while this session is active; one pending max.
			if not session.data.magnate.pendingVisit then
				state.magnateRemaining -= dt
				if state.magnateRemaining <= 0 then
					state.magnateRemaining = 0
					deps.data.mutate(session, function(draft)
						draft.magnate.pendingVisit = true
						draft.magnate.remainingActiveSeconds = 0
						return "OK"
					end)
					-- The revision moved: push a fresh snapshot to the client.
					changed = true
				end
			end
			if session.apartmentState == "OFFER_ACTIVE" and state.offer and now >= state.offer.expiresAt then
				state.offer.state = "EXPIRED"
				closeOffer(session, state, offers.afterDeclineDelaySeconds)
				changed = true
			elseif session.apartmentState == "LISTED" and state.offer == nil and now >= state.nextBuyerAt then
				makeOffer(session, state)
				changed = state.offer ~= nil
			end
			if changed then
				notify(session)
			end
		end
	end

	local function currentOffer(session: Session, payload: { [string]: unknown }): (ResultCode, BuyerState?)
		local state = states[session.userId]
		if session.state ~= "READY" or state == nil then
			return "PROFILE_NOT_READY", nil
		end
		local offer = state.offer
		if session.apartmentState ~= "OFFER_ACTIVE" or offer == nil or offer.offerId ~= payload.offerId then
			return "STALE_STATE", nil
		end
		if deps.clock() < offer.arrivesAt then
			-- Still walking in: nothing to answer yet.
			return "STALE_STATE", nil
		end
		if deps.clock() >= offer.expiresAt then
			offer.state = "EXPIRED"
			closeOffer(session, state, offers.afterDeclineDelaySeconds)
			return "OFFER_EXPIRED", nil
		end
		return "OK", state
	end

	local function settle(session: Session, state: BuyerState, amount: number): (ResultCode, SaleReceipt?)
		local listing = state.listing :: Types.ListingSnapshot
		local offer = state.offer :: Types.Offer
		local code: ResultCode = deps.data.mutate(session, function(draft)
			return EconomyService.settleSale(draft, listing.placedUids, amount)
		end)
		if code ~= "OK" then
			return code, nil
		end
		offer.state = "ACCEPTED"
		state.offer = nil
		state.listing = nil
		session.apartmentState = "EDITING"
		return "OK", { buyerId = offer.buyerId, amount = amount, itemsSold = #listing.placedUids }
	end

	function service.tryAccept(session, payload)
		local code: ResultCode, state = currentOffer(session, payload)
		if state == nil then
			return code, nil
		end
		return settle(session, state, (state.offer :: Types.Offer).amount)
	end

	function service.tryDecline(session, payload)
		local code: ResultCode, state = currentOffer(session, payload)
		if state == nil then
			return code
		end
		local offer = state.offer :: Types.Offer
		offer.state = "DECLINED"
		closeOffer(session, state, offers.afterDeclineDelaySeconds)
		return "OK"
	end

	function service.tryCounter(session, payload)
		local code: ResultCode, state = currentOffer(session, payload)
		if state == nil then
			return code, nil
		end
		local offer = state.offer :: Types.Offer
		local amount = payload.amount :: number
		if not OfferMath.isValidCounter(offer.amount, offer.budget, amount) then
			-- Invalid counters never consume patience.
			return "INVALID_AMOUNT", nil
		end
		if deps.rng.nextNumber() < OfferMath.counterAcceptance(offer.amount, amount) then
			return settle(session, state, amount)
		end
		offer.patienceRemaining -= 1
		if offer.patienceRemaining <= 0 then
			offer.state = "BUYER_LEFT"
			closeOffer(session, state, offers.afterDeclineDelaySeconds)
		end
		return "OK", nil
	end

	function service.offerView(session)
		local state = states[session.userId]
		local offer = state and state.offer
		if offer == nil or session.apartmentState ~= "OFFER_ACTIVE" then
			return nil
		end
		local profile = CustomerProfiles.get(offer.buyerId) :: Types.CustomerProfile
		return {
			offerId = offer.offerId,
			buyerId = offer.buyerId,
			buyerName = profile.name,
			preferredStyle = profile.preferredStyle,
			dialogue = profile.dialogue,
			isMagnate = profile.rare,
			amount = offer.amount,
			arrivesIn = math.max(0, offer.arrivesAt - deps.clock()),
			expiresIn = math.max(0, offer.expiresAt - deps.clock()),
			patienceRemaining = offer.patienceRemaining,
			affinity = offer.affinity,
			styleMultiplier = offer.styleMultiplier,
			occupancyFactor = offer.occupancyFactor,
			maxCounterRatio = offers.maxCounterRatio,
		}
	end

	return service
end

return table.freeze(CustomerService)
