--!strict
-- Buyer NPCs: each offer is carried by an avatar of one of the owner's
-- Roblox friends (fallback: a generic avatar) that walks from the street,
-- looks at some furniture, then stops next to the player. Pure presentation:
-- the offer itself lives in CustomerService; the NPC only mirrors it.
--
-- The client reads three model attributes:
--   ownerUserId (number), offerId (string), npcName (string),
--   say (string, short speech bubble; changes trigger a new bubble).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OccupancyGrid = require(Shared:WaitForChild("Domain"):WaitForChild("OccupancyGrid"))
local Types = require(Shared:WaitForChild("Types"))

local DataService = require(script.Parent.Parent:WaitForChild("Services"):WaitForChild("DataService"))
local ApartmentLayout = require(script.Parent.Parent:WaitForChild("Domain"):WaitForChild("ApartmentLayout"))

type Session = DataService.Session

local FOLDER_NAME = "Buyers"
local MAX_FRIENDS = 50
local LOOK_AT_ITEMS = 2
local MOVE_TIMEOUT_SECONDS = 4
local LOOK_SECONDS = 1.2
local WALK_SPEED = 14
local LOVE = "😍"
local MEH = "😐"
local SOLD = "🤑 DEAL!"
local BYE = "👋"
-- Roblox default R15 animations (the generated rig has no Animate script).
local WALK_ANIMATION = "rbxassetid://507777826"
local IDLE_ANIMATION = "rbxassetid://507766388"

export type Friend = { userId: number, displayName: string }

export type BuyerNpcsDeps = {
	-- Street-side spawn in front of the door (ApartmentWorld.spawnCFrame).
	spawnCFrame: (session: Session) -> CFrame,
	offerView: (session: Session) -> Types.OfferView?,
	log: ((message: string) -> ())?,
}

export type BuyerNpcs = {
	loadFriends: (player: Player) -> (),
	forget: (userId: number) -> (),
	sync: (session: Session) -> (),
}

type Npc = {
	offerId: string,
	model: Model?,
	placedAtSpawn: number,
	leaving: boolean,
}

local BuyerNpcs = {}

local function folder(): Folder
	local existing = Workspace:FindFirstChild(FOLDER_NAME)
	if existing and existing:IsA("Folder") then
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Parent = Workspace
	return created
end

local function fetchFriends(userId: number): { Friend }
	local friends: { Friend } = {}
	local ok, pages = pcall(function()
		return Players:GetFriendsAsync(userId)
	end)
	if not ok then
		return friends
	end
	while #friends < MAX_FRIENDS do
		for _, entry in pages:GetCurrentPage() do
			table.insert(friends, { userId = entry.Id, displayName = entry.DisplayName })
		end
		if pages.IsFinished then
			break
		end
		local advanced = pcall(function()
			pages:AdvanceToNextPageAsync()
		end)
		if not advanced then
			break
		end
	end
	return friends
end

local function buildAvatar(friend: Friend?): Model?
	local description: HumanoidDescription? = nil
	if friend then
		local ok, result = pcall(function()
			return Players:GetHumanoidDescriptionFromUserId(friend.userId)
		end)
		if ok then
			description = result
		end
	end
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(
			description or Instance.new("HumanoidDescription"),
			Enum.HumanoidRigType.R15
		)
	end)
	if not ok then
		return nil
	end
	return model
end

-- World points (floor height) the NPC walks through inside the room.
local function roomPoint(session: Session, localPoint: Vector3): Vector3
	local corner = ApartmentLayout.roomCorner(session.plotIndex)
	return Vector3.new(corner.X + localPoint.X, ApartmentLayout.FLOOR_TOP, corner.Z + localPoint.Z)
end

-- Walk/idle tracks on the server-side Animator replicate to every client.
local function loadTracks(humanoid: Humanoid): (AnimationTrack?, AnimationTrack?)
	local existing = humanoid:FindFirstChildOfClass("Animator")
	local animator: Animator
	if existing then
		animator = existing
	else
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local function load(id: string, priority: Enum.AnimationPriority): AnimationTrack?
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(animation)
		end)
		if not ok then
			return nil
		end
		track.Priority = priority
		track.Looped = true
		return track
	end
	return load(WALK_ANIMATION, Enum.AnimationPriority.Movement), load(IDLE_ANIMATION, Enum.AnimationPriority.Idle)
end

local function walkTo(humanoid: Humanoid, target: Vector3)
	local done = false
	local connection = humanoid.MoveToFinished:Connect(function()
		done = true
	end)
	humanoid:MoveTo(target)
	local started = os.clock()
	while not done and os.clock() - started < MOVE_TIMEOUT_SECONDS and humanoid.Parent do
		task.wait(0.1)
	end
	connection:Disconnect()
end

function BuyerNpcs.new(deps: BuyerNpcsDeps): BuyerNpcs
	local friendsByUser: { [number]: { Friend } } = {}
	local npcs: { [number]: Npc } = {}
	local service = {} :: BuyerNpcs

	function service.loadFriends(player)
		local userId = player.UserId
		task.spawn(function()
			friendsByUser[userId] = fetchFriends(userId)
		end)
	end

	local function despawn(npc: Npc)
		if npc.model then
			npc.model:Destroy()
			npc.model = nil
		end
	end

	function service.forget(userId)
		local npc = npcs[userId]
		if npc then
			despawn(npc)
		end
		npcs[userId] = nil
		friendsByUser[userId] = nil
	end

	local function walkIn(session: Session, npc: Npc, view: Types.OfferView)
		local friends = friendsByUser[session.userId] or {}
		local friend = if #friends > 0 then friends[math.random(1, #friends)] else nil
		local model = buildAvatar(friend)
		if model == nil or npc.leaving or npcs[session.userId] ~= npc then
			if model then
				model:Destroy()
			end
			return
		end
		npc.model = model
		local name = if friend then friend.displayName else view.buyerName
		model.Name = `Buyer_{session.userId}`
		model:SetAttribute("ownerUserId", session.userId)
		model:SetAttribute("offerId", view.offerId)
		model:SetAttribute("npcName", name)
		model:SetAttribute("say", "")
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.WalkSpeed = WALK_SPEED
		model:PivotTo(deps.spawnCFrame(session))
		model.Parent = folder()
		local root = model.PrimaryPart
		if root then
			root:SetNetworkOwner(nil)
		end
		local walk, idle = loadTracks(humanoid)
		if idle then
			idle:Play()
		end
		humanoid.Running:Connect(function(speed: number)
			if walk == nil then
				return
			end
			if speed > 0.5 then
				if not walk.IsPlaying then
					walk:Play(0.15)
				end
				walk:AdjustSpeed(speed / 16)
			elseif walk.IsPlaying then
				walk:Stop(0.2)
			end
		end)

		-- Through the door, then a look at a few items.
		local room = OccupancyGrid.room(session.data.apartmentTier)
		if room == nil then
			return
		end
		local grid = GameConfig.placement.gridSizeStuds
		local doorX = (room.entranceX0 + room.entranceX1) / 2 * grid
		walkTo(humanoid, roomPoint(session, Vector3.new(doorX, 0, (room.depthCells - 4) * grid)))
		local placed = table.clone(session.data.placed)
		for index = 1, math.min(LOOK_AT_ITEMS, #placed) do
			if npc.leaving then
				return
			end
			local item = table.remove(placed, math.random(1, #placed)) :: Types.PlacedItem
			local center = OccupancyGrid.localCenter(item.catalogId, item.cellX, item.cellZ, item.quarterTurns)
			walkTo(humanoid, roomPoint(session, center))
			local definition = FurnitureCatalog.get(item.catalogId)
			local liked = definition ~= nil and definition.style == view.preferredStyle
			model:SetAttribute("say", if liked then LOVE else MEH)
			task.wait(LOOK_SECONDS)
			if index == LOOK_AT_ITEMS then
				break
			end
		end
		if npc.leaving then
			return
		end
		-- Stop in front of the owner when they are home, else mid-room.
		local player = Players:GetPlayerByUserId(session.userId)
		local character = player and player.Character
		local target = roomPoint(session, Vector3.new(room.widthCells * grid / 2, 0, room.depthCells * grid / 2))
		if character and character.PrimaryPart then
			local position = character.PrimaryPart.Position
			if (position - target).Magnitude < room.widthCells * grid then
				target = position + (target - position).Unit * 5
			end
		end
		walkTo(humanoid, target)
		model:SetAttribute("say", `💸 ${view.amount}`)
	end

	local function walkOut(session: Session, npc: Npc, sold: boolean)
		npc.leaving = true
		local model = npc.model
		if model == nil then
			return
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		model:SetAttribute("say", if sold then SOLD else BYE)
		task.spawn(function()
			if humanoid then
				if sold then
					humanoid.Jump = true
					task.wait(1)
				end
				walkTo(humanoid, deps.spawnCFrame(session).Position)
			end
			model:Destroy()
		end)
	end

	function service.sync(session)
		local view = deps.offerView(session)
		local current = npcs[session.userId]
		if current and (view == nil or view.offerId ~= current.offerId) then
			npcs[session.userId] = nil
			local sold = #session.data.placed < current.placedAtSpawn
			walkOut(session, current, sold)
		end
		if view and npcs[session.userId] == nil then
			local npc: Npc = {
				offerId = view.offerId,
				model = nil,
				placedAtSpawn = #session.data.placed,
				leaving = false,
			}
			npcs[session.userId] = npc
			task.spawn(walkIn, session, npc, view)
		end
	end

	return service
end

return table.freeze(BuyerNpcs)
