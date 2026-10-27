--!strict
-- Placement UX (docs/06 §6). Pick an inventory card -> a ghost of the item
-- follows the pointer, snapped to the grid and tinted valid/invalid with the
-- shared OccupancyGrid; R / ROTATE turns it 90°, click / PLACE sends PLACE
-- with integer cells, Esc / CANCEL stops. Tapping placed furniture in your
-- own apartment selects it for MOVE or STORE (REMOVE). The client only
-- proposes integer coordinates; the server decides. Nothing is shown as
-- placed until the server snapshot says so.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local OccupancyGrid = require(Shared:WaitForChild("Domain"):WaitForChild("OccupancyGrid"))
local Types = require(Shared:WaitForChild("Types"))
local Visual = Shared:WaitForChild("Visual")
local FurnitureFactory = require(Visual:WaitForChild("FurnitureFactory"))

local App = script.Parent.Parent:WaitForChild("App")
local UI = script.Parent.Parent:WaitForChild("UI")
local ClientNet = require(App:WaitForChild("ClientNet"))
local ClientState = require(App:WaitForChild("ClientState"))
local InventoryPanel = require(UI:WaitForChild("InventoryPanel"))
local Strings = require(UI:WaitForChild("Strings"))
local Theme = require(UI:WaitForChild("Theme"))
local Toast = require(UI:WaitForChild("Toast"))

local GHOST_TRANSPARENCY = 0.45
local VALID_COLOR = Color3.fromRGB(80, 220, 120)
local INVALID_COLOR = Color3.fromRGB(255, 80, 80)
local SELECT_COLOR = Color3.fromRGB(80, 170, 255)
local APARTMENTS_FOLDER = "Apartments"

export type PlacementDeps = {
	state: ClientState.ClientState,
	net: ClientNet.ClientNet,
	inventory: InventoryPanel.InventoryPanel,
	toast: Toast.Toast,
	root: Instance,
}

type Ghost = {
	uid: string,
	catalogId: string,
	model: Model,
	offsets: { [BasePart]: CFrame },
	highlight: Highlight,
	turns: number,
	cellX: number,
	cellZ: number,
	code: Types.ResultCode,
}

local PlacementController = {}

function PlacementController.start(deps: PlacementDeps)
	local state, net = deps.state, deps.net
	local ghost: Ghost? = nil
	local selected: Model? = nil
	local selectHighlight: Highlight? = nil
	local pointer: Vector2? = nil
	local moveAfterRemove: string? = nil

	-- Action bar shown while placing or with a selection --------------------
	local bar = Theme.panel("PlacementBar", deps.root)
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -112)
	bar.Size = UDim2.fromOffset(460, 104)
	bar.Visible = false
	local hint =
		Theme.label("Hint", bar, "", Theme.FONT_BOLD, Theme.TEXT, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 8))
	local buttons = Instance.new("Frame")
	buttons.BackgroundTransparency = 1
	buttons.Position = UDim2.fromOffset(12, 36)
	buttons.Size = UDim2.new(1, -24, 0, 56)
	buttons.Parent = bar
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = buttons
	local function actionButton(name: string, text: string, order: number): TextButton
		local button = Theme.button(name, buttons, text, UDim2.fromOffset(130, 56))
		button.LayoutOrder = order
		return button
	end
	local rotateButton = actionButton("Rotate", Strings.ROTATE, 1)
	local placeButton = actionButton("Place", Strings.PLACE, 2)
	local cancelButton = actionButton("Cancel", Strings.CANCEL, 3)
	local moveButton = actionButton("Move", Strings.MOVE, 4)
	local storeButton = actionButton("Store", Strings.STORE, 5)
	local closeButton = actionButton("Close", Strings.CLOSE, 6)

	local function showButtons(placing: boolean)
		bar.Visible = true
		rotateButton.Visible = placing
		placeButton.Visible = placing
		cancelButton.Visible = placing
		moveButton.Visible = not placing
		storeButton.Visible = not placing
		closeButton.Visible = not placing
	end

	-- Helpers ---------------------------------------------------------------
	local function apartmentView(): Types.ApartmentView?
		local snapshot = state.snapshot
		if snapshot == nil or snapshot.apartment.plotIndex == 0 then
			return nil
		end
		return snapshot.apartment
	end

	local function plotFurnitureFolder(): Instance?
		local apartment = apartmentView()
		local root = Workspace:FindFirstChild(APARTMENTS_FOLDER)
		if apartment == nil or root == nil then
			return nil
		end
		local plot = root:FindFirstChild(`Apartment_{apartment.plotIndex}`)
		return if plot then plot:FindFirstChild("Furniture") else nil
	end

	local function pointerPosition(): Vector2
		if pointer and UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			return pointer
		end
		return UserInputService:GetMouseLocation()
	end

	local function clearSelection()
		selected = nil
		if selectHighlight then
			selectHighlight:Destroy()
			selectHighlight = nil
		end
		if ghost == nil then
			bar.Visible = false
		end
	end

	local function stopPlacing()
		if ghost then
			ghost.model:Destroy()
			ghost = nil
		end
		bar.Visible = selected ~= nil
	end

	local function beginPlacing(uid: string)
		local snapshot = state.snapshot
		if snapshot == nil or apartmentView() == nil then
			return
		end
		local catalogId: string? = nil
		for _, item in snapshot.inventory do
			if item.uid == uid then
				catalogId = item.catalogId
			end
		end
		if catalogId == nil then
			return
		end
		clearSelection()
		stopPlacing()
		local model = FurnitureFactory.build(catalogId, { effectsEnabled = false })
		local offsets: { [BasePart]: CFrame } = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				offsets[part] = part.CFrame
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.Transparency = math.max(part.Transparency, GHOST_TRANSPARENCY)
			end
		end
		local highlight = Instance.new("Highlight")
		highlight.FillTransparency = 0.7
		highlight.OutlineTransparency = 0
		highlight.Parent = model
		model.Parent = Workspace
		ghost = {
			uid = uid,
			catalogId = catalogId,
			model = model,
			offsets = offsets,
			highlight = highlight,
			turns = 0,
			cellX = 0,
			cellZ = 0,
			code = "INVALID_POSITION",
		}
		showButtons(true)
		hint.Text = Strings.PLACING_HINT
	end

	-- Ghost update (local preview only) -------------------------------------
	local function updateGhost()
		local current = ghost
		local apartment = apartmentView()
		local snapshot = state.snapshot
		local camera = Workspace.CurrentCamera
		if current == nil or apartment == nil or snapshot == nil or camera == nil then
			return
		end
		local definition = FurnitureCatalog.get(current.catalogId)
		local room = OccupancyGrid.room(apartment.tier)
		if definition == nil or room == nil then
			return
		end
		local screen = pointerPosition()
		local ray = camera:ViewportPointToRay(screen.X, screen.Y)
		if math.abs(ray.Direction.Y) < 1e-4 then
			return
		end
		local t = (apartment.originY - ray.Origin.Y) / ray.Direction.Y
		if t <= 0 then
			return
		end
		local hit = ray.Origin + ray.Direction * t
		local grid = GameConfig.placement.gridSizeStuds
		local w, d = OccupancyGrid.footprint(definition.category, current.turns)
		local cellX = math.clamp(math.floor((hit.X - apartment.originX) / grid - w / 2 + 0.5), 0, room.widthCells - w)
		local cellZ = math.clamp(math.floor((hit.Z - apartment.originZ) / grid - d / 2 + 0.5), 0, room.depthCells - d)
		current.cellX, current.cellZ = cellX, cellZ

		local occupancy, occupied = OccupancyGrid.occupancy(snapshot.placed)
		local code: Types.ResultCode, cells =
			OccupancyGrid.check(room, occupancy, current.catalogId, cellX, cellZ, current.turns)
		if code == "OK" and #snapshot.placed >= apartment.placementCapacity then
			code = "CAP_REACHED"
		elseif code == "OK" and OccupancyGrid.occupancyRatio(room, occupied + cells) > apartment.maxOccupancyRatio then
			code = "INVALID_POSITION"
		end
		current.code = code

		local corner = Vector3.new(apartment.originX, apartment.originY, apartment.originZ)
		local target = CFrame.new(corner + OccupancyGrid.localCenter(current.catalogId, cellX, cellZ, current.turns))
			* CFrame.Angles(0, OccupancyGrid.yaw(current.turns), 0)
		for part, offset in current.offsets do
			part.CFrame = target * offset
		end
		local color = if code == "OK" then VALID_COLOR else INVALID_COLOR
		current.highlight.FillColor = color
		current.highlight.OutlineColor = color
		hint.Text = if code == "OK" then Strings.SPOT_OK else Strings.result(code)
		hint.TextColor3 = color
	end

	local function rotate()
		if ghost then
			ghost.turns = (ghost.turns + 1) % 4
		end
	end

	-- The server locks the room while it is for sale (ADR-0010); say so
	-- instead of letting the command bounce as STALE_STATE.
	local function lockedForSale(): boolean
		local snapshot = deps.state.snapshot
		if snapshot and snapshot.apartment.state ~= "EDITING" then
			deps.toast.show(Strings.LOCKED_FOR_SALE)
			return true
		end
		return false
	end

	local function commit()
		local current = ghost
		if current == nil or net.isPending("PLACE") then
			return
		end
		if lockedForSale() then
			return
		end
		if current.code ~= "OK" then
			deps.toast.show(Strings.result(current.code))
			return
		end
		local payload: { [string]: unknown } = {
			itemUid = current.uid,
			cellX = current.cellX,
			cellZ = current.cellZ,
			quarterTurns = current.turns,
		}
		net.send("PLACE", payload)
	end

	-- Selection of placed furniture (own apartment only) -------------------
	local function trySelect(screen: Vector2)
		local folder = plotFurnitureFolder()
		local camera = Workspace.CurrentCamera
		if folder == nil or camera == nil then
			return
		end
		local ray = camera:ViewportPointToRay(screen.X, screen.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { folder }
		local result = Workspace:Raycast(ray.Origin, ray.Direction * 500, params)
		if result == nil then
			clearSelection()
			return
		end
		local node: Instance? = result.Instance
		while node and not (node:IsA("Model") and node:GetAttribute("itemUid")) do
			node = node.Parent
		end
		if node == nil then
			clearSelection()
			return
		end
		clearSelection()
		local model = node :: Model
		selected = model
		local highlight = Instance.new("Highlight")
		highlight.FillTransparency = 0.8
		highlight.FillColor = SELECT_COLOR
		highlight.OutlineColor = SELECT_COLOR
		highlight.Parent = model
		selectHighlight = highlight
		showButtons(false)
		hint.Text = Strings.SELECTED_HINT
		hint.TextColor3 = Theme.TEXT
	end

	local function removeSelected(thenMove: boolean)
		local model = selected
		if model == nil or net.isPending("REMOVE") then
			return
		end
		if lockedForSale() then
			return
		end
		local uid = model:GetAttribute("itemUid")
		if type(uid) ~= "string" then
			return
		end
		moveAfterRemove = if thenMove then uid else nil
		local payload: { [string]: unknown } = { itemUid = uid }
		net.send("REMOVE", payload)
	end

	-- Wiring ------------------------------------------------------------------
	deps.inventory.onSelect(beginPlacing)
	rotateButton.Activated:Connect(rotate)
	placeButton.Activated:Connect(commit)
	cancelButton.Activated:Connect(stopPlacing)
	moveButton.Activated:Connect(function()
		removeSelected(true)
	end)
	storeButton.Activated:Connect(function()
		removeSelected(false)
	end)
	closeButton.Activated:Connect(clearSelection)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.R then
			rotate()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			stopPlacing()
			clearSelection()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			if ghost then
				commit()
			else
				trySelect(UserInputService:GetMouseLocation())
			end
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local position = Vector2.new(input.Position.X, input.Position.Y)
			pointer = position
			if ghost == nil then
				trySelect(position)
			end
		end
	end)
	UserInputService.TouchMoved:Connect(function(input: InputObject, processed: boolean)
		if not processed and ghost then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)

	net.onAck(function(ack)
		if ack.command == "PLACE" then
			if ack.ok then
				stopPlacing()
			else
				deps.toast.show(Strings.result(ack.code))
			end
		elseif ack.command == "REMOVE" then
			clearSelection()
			if not ack.ok then
				deps.toast.show(Strings.result(ack.code))
				moveAfterRemove = nil
			elseif moveAfterRemove then
				local uid = moveAfterRemove
				moveAfterRemove = nil
				beginPlacing(uid)
			end
		end
	end)

	RunService.RenderStepped:Connect(function()
		if ghost then
			updateGhost()
		end
	end)
end

return table.freeze(PlacementController)
