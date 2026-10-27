--!strict
-- Always-visible HUD, kept minimal: money ($) at the top, a rainbow ROLL
-- button with the Epic+ pity bar under it, and small side actions. Pure
-- presentation of ClientState.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
	render: (snapshot: Types.ClientSnapshot?, rollState: RollState, cooldownRemaining: number) -> (),
}

-- Rainbow scroll speed (gradient offset cycles per second) and idle pulse.
local RAINBOW_SPEED = 0.35
local PULSE_SPEED = 3
local PULSE_SCALE = 0.04

local Hud = {}

function Hud.new(root: Instance): Hud
	-- Money -------------------------------------------------------------------
	local moneyPill = Theme.panel("Money", root)
	moneyPill.AnchorPoint = Vector2.new(0.5, 0)
	moneyPill.Position = UDim2.new(0.5, 0, 0, 12)
	moneyPill.Size = UDim2.fromOffset(240, 56)
	local moneyLabel = Theme.label(
		"Amount",
		moneyPill,
		"—",
		Theme.FONT_TITLE,
		Theme.MONEY,
		UDim2.new(1, -24, 1, -12),
		UDim2.fromOffset(12, 6)
	)
	moneyLabel.TextStrokeTransparency = 0.4

	local badge = Theme.label(
		"TestBadge",
		root,
		Strings.TEST_PROFILE,
		Theme.FONT_BOLD,
		Theme.WARNING,
		UDim2.fromOffset(260, 14),
		UDim2.new(0.5, -130, 0, 72)
	)
	badge.Visible = false

	-- Action bar --------------------------------------------------------------
	local actions = Instance.new("Frame")
	actions.Name = "Actions"
	actions.BackgroundTransparency = 1
	actions.AnchorPoint = Vector2.new(0.5, 1)
	actions.Position = UDim2.new(0.5, 0, 1, -18)
	actions.Size = UDim2.fromOffset(760, 100)
	actions.Parent = root
	local actionLayout = Instance.new("UIListLayout")
	actionLayout.FillDirection = Enum.FillDirection.Horizontal
	actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	actionLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	actionLayout.Padding = UDim.new(0, 12)
	actionLayout.SortOrder = Enum.SortOrder.LayoutOrder
	actionLayout.Parent = actions

	local function sideButton(name: string, text: string, order: number, colorIndex: number): TextButton
		local button = Theme.button(name, actions, text, UDim2.fromOffset(92, 64))
		button.LayoutOrder = order
		button.BackgroundColor3 = Theme.vivid(colorIndex)
		button.TextStrokeTransparency = 0.5
		return button
	end
	local inventoryButton = sideButton("Inventory", Strings.INVENTORY, 1, 6)
	local oddsButton = sideButton("Odds", Strings.ODDS, 2, 5)

	local rollButton = Instance.new("TextButton")
	rollButton.Name = "Roll"
	rollButton.LayoutOrder = 3
	rollButton.AutoButtonColor = false
	rollButton.Text = ""
	rollButton.BorderSizePixel = 0
	rollButton.BackgroundColor3 = Color3.new(1, 1, 1)
	rollButton.Size = UDim2.fromOffset(250, 96)
	Theme.corner(rollButton, 22)
	local rollStroke = Theme.stroke(rollButton, Color3.new(1, 1, 1), 3, 0.2)
	local rollGradient = Theme.rainbow(rollButton)
	local rollScale = Instance.new("UIScale")
	rollScale.Parent = rollButton
	rollButton.Parent = actions
	local rollTitle = Theme.label(
		"Title",
		rollButton,
		Strings.ROLL,
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(1, -24, 0, 44),
		UDim2.fromOffset(12, 8)
	)
	rollTitle.TextStrokeTransparency = 0
	local rollStatus = Theme.label(
		"Status",
		rollButton,
		"",
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(1, -24, 0, 22),
		UDim2.fromOffset(12, 52)
	)
	rollStatus.TextStrokeTransparency = 0.2
	-- Epic+ pity: a thin bar, the label only when it is close.
	local pityTrack = Instance.new("Frame")
	pityTrack.Name = "Pity"
	pityTrack.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	pityTrack.BackgroundTransparency = 0.5
	pityTrack.BorderSizePixel = 0
	pityTrack.Position = UDim2.new(0, 16, 1, -14)
	pityTrack.Size = UDim2.new(1, -32, 0, 6)
	Theme.corner(pityTrack, 3)
	pityTrack.Parent = rollButton
	local pityFill = Instance.new("Frame")
	pityFill.BorderSizePixel = 0
	pityFill.BackgroundColor3 = Theme.rarityColor("Legendary")
	pityFill.Size = UDim2.fromScale(0, 1)
	Theme.corner(pityFill, 3)
	pityFill.Parent = pityTrack

	local roomButton = sideButton("Room", Strings.ROOM, 4, 3)
	roomButton.TextColor3 = Color3.fromRGB(30, 30, 40)
	local sellButton = sideButton("Sell", Strings.SELL, 5, 4)

	local active = false
	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		rollGradient.Offset = Vector2.new(((now * RAINBOW_SPEED) % 2) - 1, 0)
		rollScale.Scale = if active then 1 + PULSE_SCALE * math.sin(now * PULSE_SPEED) else 1
	end)

	local hud = {} :: Hud
	hud.rollButton = rollButton
	hud.oddsButton = oddsButton
	hud.inventoryButton = inventoryButton
	hud.roomButton = roomButton
	hud.sellButton = sellButton

	function hud.render(snapshot, rollState, cooldownRemaining)
		if snapshot then
			moneyLabel.Text = Strings.money(snapshot.coins)
			local threshold = GameConfig.rarity.pityThreshold
			pityFill.Size = UDim2.fromScale(snapshot.pityNonEpicStreak / (threshold - 1), 1)
			badge.Visible = snapshot.ephemeral
		end

		active = rollState == "READY"
		rollGradient.Enabled = active or rollState == "PENDING"
		rollButton.BackgroundColor3 = if rollGradient.Enabled then Color3.new(1, 1, 1) else Theme.DISABLED
		rollStroke.Transparency = if active then 0.1 else 0.8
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
			rollStatus.Text = if snapshot.epicGuaranteeIn <= 1
				then Strings.epicGuarantee(1)
				else Strings.cost(snapshot.rollCost)
		end
	end

	return hud
end

return table.freeze(Hud)
