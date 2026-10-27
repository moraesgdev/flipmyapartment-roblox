--!strict
-- Inventory tray rendered from the server snapshot (never from a local roll
-- animation). Newest first; each card shows name, rarity (text + color),
-- style and category.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local Types = require(Shared:WaitForChild("Types"))

local Strings = require(script.Parent:WaitForChild("Strings"))
local Theme = require(script.Parent:WaitForChild("Theme"))

export type InventoryPanel = {
	frame: Frame,
	toggle: () -> (),
	render: (snapshot: Types.ClientSnapshot?) -> (),
	-- Fires with the item uid when a card is tapped (starts placement).
	onSelect: (listener: (uid: string) -> ()) -> (),
}

local CARD_HEIGHT = 74

local InventoryPanel = {}

local function makeCard(parent: Instance, item: Types.InventoryItem): TextButton?
	local definition = FurnitureCatalog.get(item.catalogId)
	if definition == nil then
		return nil
	end
	local rarityColor = Theme.rarityColor(definition.rarity)
	local card = Instance.new("TextButton")
	card.Name = item.uid
	card.Text = ""
	card.AutoButtonColor = true
	card.BackgroundColor3 = Theme.PANEL_LIGHT
	card.BorderSizePixel = 0
	card.Size = UDim2.new(1, -8, 0, CARD_HEIGHT)
	Theme.corner(card, 10)
	Theme.stroke(card, rarityColor, 1.5, 0.35)
	card.Parent = parent

	local bar = Instance.new("Frame")
	bar.Name = "RarityBar"
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = rarityColor
	bar.Size = UDim2.new(0, 6, 1, -16)
	bar.Position = UDim2.fromOffset(8, 8)
	Theme.corner(bar, 3)
	bar.Parent = card

	local name = Theme.label(
		"Name",
		card,
		definition.name,
		Theme.FONT_BOLD,
		Theme.TEXT,
		UDim2.new(1, -32, 0, 22),
		UDim2.fromOffset(22, 8)
	)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local rarity = Theme.label(
		"Rarity",
		card,
		string.upper(definition.rarity),
		Theme.FONT_TITLE,
		rarityColor,
		UDim2.new(1, -32, 0, 16),
		UDim2.fromOffset(22, 32)
	)
	rarity.TextXAlignment = Enum.TextXAlignment.Left
	local detail = Theme.label(
		"Detail",
		card,
		`{definition.style} · {definition.category}`,
		Theme.FONT_BODY,
		Theme.TEXT_MUTED,
		UDim2.new(1, -32, 0, 14),
		UDim2.fromOffset(22, 52)
	)
	detail.TextXAlignment = Enum.TextXAlignment.Left
	return card
end

function InventoryPanel.new(root: Instance): InventoryPanel
	local frame = Theme.panel("InventoryPanel", root)
	frame.AnchorPoint = Vector2.new(0, 0.5)
	frame.Position = UDim2.new(0, 16, 0.5, 0)
	frame.Size = UDim2.new(0, 280, 0.6, 0)
	frame.Visible = false

	local title = Theme.label(
		"Title",
		frame,
		Strings.INVENTORY,
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(0.6, -14, 0, 24),
		UDim2.fromOffset(14, 14)
	)
	title.TextXAlignment = Enum.TextXAlignment.Left
	local count = Theme.label(
		"Count",
		frame,
		"",
		Theme.FONT_BOLD,
		Theme.TEXT_MUTED,
		UDim2.new(0.4, -14, 0, 20),
		UDim2.new(0.6, 0, 0, 16)
	)
	count.TextXAlignment = Enum.TextXAlignment.Right

	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(10, 50)
	list.Size = UDim2.new(1, -20, 1, -60)
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local empty = Theme.label(
		"Empty",
		frame,
		Strings.EMPTY_INVENTORY,
		Theme.FONT_BODY,
		Theme.TEXT_MUTED,
		UDim2.new(1, -40, 0, 40),
		UDim2.fromOffset(20, 60)
	)
	empty.TextWrapped = true

	-- Incremental: one card per uid; only new items create instances.
	local cards: { [string]: TextButton } = {}
	local selectListeners: { (uid: string) -> () } = {}
	local panel = {} :: InventoryPanel
	panel.frame = frame

	function panel.onSelect(listener)
		table.insert(selectListeners, listener)
	end

	function panel.toggle()
		frame.Visible = not frame.Visible
	end

	function panel.render(snapshot)
		if snapshot == nil then
			return
		end
		count.Text = Strings.inventoryCount(#snapshot.inventory, snapshot.inventoryCap)
		empty.Visible = #snapshot.inventory == 0
		local present: { [string]: boolean } = {}
		local total = #snapshot.inventory
		for index, item in snapshot.inventory do
			present[item.uid] = true
			local card: TextButton? = cards[item.uid]
			if card == nil then
				card = makeCard(list, item)
				if card then
					local uid = item.uid
					card.Activated:Connect(function()
						for _, listener in selectListeners do
							task.spawn(listener, uid)
						end
					end)
					cards[item.uid] = card
				end
			end
			if card then
				card.LayoutOrder = total - index
			end
		end
		for uid, card in cards do
			if not present[uid] then
				card:Destroy()
				cards[uid] = nil
			end
		end
	end

	return panel
end

return table.freeze(InventoryPanel)
