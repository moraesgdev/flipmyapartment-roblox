--!strict
-- Always-visible HUD: coins, pity meter, test-profile badge and the action
-- bar (inventory, ROLL, odds). Pure presentation of ClientState.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))

local Strings = require(script.Parent:WaitForChild("Strings"))
local Theme = require(script.Parent:WaitForChild("Theme"))

export type RollState = "LOADING" | "READY" | "PENDING" | "COOLDOWN" | "NO_FUNDS" | "FULL"

export type Hud = {
	rollButton: TextButton,
	oddsButton: TextButton,
	inventoryButton: TextButton,
	roomButton: TextButton,
	sellButton: TextButton,
	upgradesButton: TextButton,
	render: (snapshot: Types.ClientSnapshot?, rollState: RollState, cooldownRemaining: number) -> (),
}

local Hud = {}

local function pill(name: string, parent: Instance, width: number): Frame
	local frame = Theme.panel(name, parent)
	frame.Size = UDim2.fromOffset(width, 48)
	return frame
end

function Hud.new(root: Instance): Hud
	-- Top bar ---------------------------------------------------------------
	local topBar = Instance.new("Frame")
	topBar.Name = "TopBar"
	topBar.BackgroundTransparency = 1
	topBar.AnchorPoint = Vector2.new(0.5, 0)
	topBar.Position = UDim2.new(0.5, 0, 0, 12)
	topBar.Size = UDim2.fromOffset(720, 48)
	topBar.Parent = root
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 10)
	layout.Parent = topBar

	local coinsPill = pill("Coins", topBar, 200)
	local moneyIcon = Theme.label(
		"MoneyIcon",
		coinsPill,
		"💵",
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.fromOffset(28, 28),
		UDim2.fromOffset(12, 10)
	)
	moneyIcon.TextXAlignment = Enum.TextXAlignment.Center
	local coinsLabel = Theme.label(
		"Amount",
		coinsPill,
		"—",
		Theme.FONT_TITLE,
		Theme.MONEY,
		UDim2.new(1, -56, 0, 26),
		UDim2.fromOffset(46, 11)
	)
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left

	local pityPill = pill("Pity", topBar, 250)
	local pityLabel = Theme.label(
		"Label",
		pityPill,
		"",
		Theme.FONT_BOLD,
		Theme.rarityColor("Epic"),
		UDim2.new(1, -24, 0, 20),
		UDim2.fromOffset(12, 6)
	)
	pityLabel.TextXAlignment = Enum.TextXAlignment.Left
	local pityTrack = Instance.new("Frame")
	pityTrack.Name = "Track"
	pityTrack.BackgroundColor3 = Theme.PANEL_LIGHT
	pityTrack.BorderSizePixel = 0
	pityTrack.Position = UDim2.fromOffset(12, 32)
	pityTrack.Size = UDim2.new(1, -24, 0, 8)
	Theme.corner(pityTrack, 4)
	pityTrack.Parent = pityPill
	local pityFill = Instance.new("Frame")
	pityFill.Name = "Fill"
	pityFill.BorderSizePixel = 0
	pityFill.BackgroundColor3 = Color3.new(1, 1, 1)
	pityFill.Size = UDim2.fromScale(0, 1)
	Theme.corner(pityFill, 4)
	Theme.gradient(pityFill, Theme.rarityColor("Epic"), Theme.rarityColor("Legendary"))
	pityFill.Parent = pityTrack

	local roomPill = pill("Room", topBar, 240)
	local roomLabel = Theme.label(
		"Label",
		roomPill,
		"",
		Theme.FONT_BOLD,
		Theme.TEXT,
		UDim2.new(1, -24, 0, 22),
		UDim2.fromOffset(12, 13)
	)

	local badge = Theme.label(
		"TestBadge",
		root,
		Strings.TEST_PROFILE,
		Theme.FONT_BOLD,
		Theme.WARNING,
		UDim2.fromOffset(260, 16),
		UDim2.new(0.5, -130, 0, 66)
	)
	badge.Visible = false

	-- Action bar -------------------------------------------------------------
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.AnchorPoint = Vector2.new(0.5, 1)
	actions.Position = UDim2.new(0.5, 0, 1, -18)
	actions.Size = UDim2.fromOffset(800, 84)
	actions.Parent = root
	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	actionLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actionLayout.Padding = UDim.new(0, 14)
	actionLayout.SortOrder = Enum.SortOrder.LayoutOrder
	actionLayout.Parent = actions

	local inventoryButton = Theme.button("Inventory", actions, Strings.INVENTORY, UDim2.fromOffset(84, 64))
	inventoryButton.LayoutOrder = 1

	local rollButton = Instance.new("TextButton")
	rollButton.Name = "Roll"
	rollButton.LayoutOrder = 2
	rollButton.AutoButtonColor = false
	rollButton.Text = ""
	rollButton.BorderSizePixel = 0
	rollButton.BackgroundColor3 = Color3.new(1, 1, 1)
	rollButton.Size = UDim2.fromOffset(232, 80)
	Theme.corner(rollButton, 18)
	local rollStroke = Theme.stroke(rollButton, Color3.new(1, 1, 1), 2, 0.6)
	local rollGradient = Theme.gradient(rollButton, Theme.ACCENT_A, Theme.ACCENT_B, 0)
	rollButton.Parent = actions
	local rollTitle = Theme.label(
		"Title",
		rollButton,
		Strings.ROLL,
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(1, -24, 0, 38),
		UDim2.fromOffset(12, 8)
	)
	local rollStatus = Theme.label(
		"Status",
		rollButton,
		"",
		Theme.FONT_BOLD,
		Theme.TEXT,
		UDim2.new(1, -24, 0, 22),
		UDim2.fromOffset(12, 48)
	)

	local oddsButton = Theme.button("Odds", actions, Strings.ODDS, UDim2.fromOffset(84, 64))
	oddsButton.LayoutOrder = 3

	local roomButton = Theme.button("Room", actions, Strings.ROOM, UDim2.fromOffset(84, 64))
	roomButton.LayoutOrder = 4

	local sellButton = Theme.button("Sell", actions, Strings.SELL, UDim2.fromOffset(96, 64))
	sellButton.LayoutOrder = 5
	sellButton.BackgroundColor3 = Theme.MONEY

	local upgradesButton = Theme.button("Upgrades", actions, Strings.UPGRADES, UDim2.fromOffset(104, 64))
	upgradesButton.LayoutOrder = 6

	local hud = {} :: Hud
	hud.rollButton = rollButton
	hud.oddsButton = oddsButton
	hud.inventoryButton = inventoryButton
	hud.roomButton = roomButton
	hud.sellButton = sellButton
	hud.upgradesButton = upgradesButton

	function hud.render(snapshot, rollState, cooldownRemaining)
		if snapshot then
			coinsLabel.Text = Strings.money(snapshot.coins)
			pityLabel.Text = Strings.epicGuarantee(snapshot.epicGuaranteeIn)
			local threshold = GameConfig.rarity.pityThreshold
			pityFill.Size = UDim2.fromScale(snapshot.pityNonEpicStreak / (threshold - 1), 1)
			badge.Visible = snapshot.ephemeral
			local apartment = snapshot.apartment
			roomLabel.Text = Strings.roomInfo(#snapshot.placed, apartment.placementCapacity, apartment.occupancyRatio)
		end

		local active = rollState == "READY"
		rollGradient.Enabled = active or rollState == "PENDING"
		rollButton.BackgroundColor3 = if rollGradient.Enabled then Color3.new(1, 1, 1) else Theme.DISABLED
		rollStroke.Transparency = if active then 0.4 else 0.85
		rollTitle.Text = if rollState == "PENDING" then Strings.ROLLING else Strings.ROLL
		if rollState == "LOADING" then
			rollStatus.Text = Strings.result("PROFILE_NOT_READY")
		elseif rollState == "COOLDOWN" then
			rollStatus.Text = Strings.cooldown(cooldownRemaining)
		elseif rollState == "NO_FUNDS" then
			rollStatus.Text = Strings.result("INSUFFICIENT_FUNDS")
		elseif rollState == "FULL" then
			rollStatus.Text = Strings.result("INVENTORY_FULL")
		elseif snapshot then
			rollStatus.Text = Strings.cost(snapshot.rollCost)
		end
	end

	return hud
end

return table.freeze(Hud)
