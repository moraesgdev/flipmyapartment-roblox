--!strict
-- Upgrades sheet: luck, roll speed, placement slots, auto-roll and the next
-- apartment tier. Prices are recomputed with the shared UpgradeMath for
-- display only; the server charges its own price and may refuse.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local UpgradeMath = require(Shared:WaitForChild("Domain"):WaitForChild("UpgradeMath"))

local App = script.Parent.Parent:WaitForChild("App")
local UI = script.Parent.Parent:WaitForChild("UI")
local ClientNet = require(App:WaitForChild("ClientNet"))
local ClientState = require(App:WaitForChild("ClientState"))
local Strings = require(UI:WaitForChild("Strings"))
local Theme = require(UI:WaitForChild("Theme"))
local Toast = require(UI:WaitForChild("Toast"))

local ROW_HEIGHT = 58
local UPGRADE_ROWS: { Types.UpgradeId } = { "luck", "rollSpeed", "placementSlots", "autoRoll" }

export type UpgradeDeps = {
	state: ClientState.ClientState,
	net: ClientNet.ClientNet,
	toast: Toast.Toast,
	button: TextButton,
	root: Instance,
}

type Row = { level: TextLabel, buy: TextButton }

local UpgradeController = {}

function UpgradeController.start(deps: UpgradeDeps)
	local frame = Theme.panel("Upgrades", deps.root)
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.new(1, -16, 0.5, 0)
	frame.Size = UDim2.fromOffset(340, 64 + ROW_HEIGHT * (#UPGRADE_ROWS + 1) + 12)
	frame.Visible = false
	frame.ZIndex = 15

	local title = Theme.label(
		"Title",
		frame,
		Strings.UPGRADES_TITLE,
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(1, -28, 0, 26),
		UDim2.fromOffset(16, 16)
	)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 16

	local function row(index: number, name: string): Row
		local y = 56 + (index - 1) * ROW_HEIGHT
		local nameLabel = Theme.label(
			`{name}Name`,
			frame,
			name,
			Theme.FONT_BOLD,
			Theme.TEXT,
			UDim2.fromOffset(170, 20),
			UDim2.fromOffset(16, y + 6)
		)
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.ZIndex = 16
		local level = Theme.label(
			`{name}Level`,
			frame,
			"",
			Theme.FONT_BODY,
			Theme.TEXT_MUTED,
			UDim2.fromOffset(170, 16),
			UDim2.fromOffset(16, y + 28)
		)
		level.TextXAlignment = Enum.TextXAlignment.Left
		level.ZIndex = 16
		local buy = Theme.button(`{name}Buy`, frame, "", UDim2.fromOffset(124, 44))
		buy.Position = UDim2.fromOffset(200, y + 2)
		buy.ZIndex = 16
		return { level = level, buy = buy }
	end

	local rows: { [Types.UpgradeId]: Row } = {}
	for index, id in UPGRADE_ROWS do
		rows[id] = row(index, Strings.upgradeName(id))
	end
	local tierRow = row(#UPGRADE_ROWS + 1, Strings.BIGGER_PLACE)

	local function render()
		local snapshot = deps.state.snapshot
		if snapshot == nil then
			return
		end
		for _, id in UPGRADE_ROWS do
			local level = snapshot.upgrades[id]
			local cost = UpgradeMath.nextCost(id, level)
			local current = rows[id]
			if id == "autoRoll" and level >= UpgradeMath.maxLevel(id) then
				current.level.Text = Strings.OWNED
				current.buy.Text = if snapshot.autoRollEnabled then Strings.AUTO_ON else Strings.AUTO_OFF
				current.buy.BackgroundColor3 = if snapshot.autoRollEnabled then Theme.MONEY else Theme.PANEL_LIGHT
			else
				current.level.Text = Strings.upgradeLevel(level, UpgradeMath.maxLevel(id))
				current.buy.Text = if cost then Strings.money(cost) else Strings.MAXED
				local affordable = cost ~= nil and snapshot.coins >= cost
				current.buy.BackgroundColor3 = if affordable then Theme.ACCENT_A else Theme.PANEL_LIGHT
			end
		end
		local nextTier = snapshot.apartment.tier + 1
		local tierCost = UpgradeMath.tierCost(nextTier)
		tierRow.level.Text = Strings.tierLevel(snapshot.apartment.tier)
		tierRow.buy.Text = if tierCost then Strings.money(tierCost) else Strings.MAXED
		tierRow.buy.BackgroundColor3 = if tierCost and snapshot.coins >= tierCost
			then Theme.ACCENT_A
			else Theme.PANEL_LIGHT
	end
	deps.state.onChanged(render)
	render()

	for _, id in UPGRADE_ROWS do
		rows[id].buy.Activated:Connect(function()
			local snapshot = deps.state.snapshot
			if snapshot == nil then
				return
			end
			if id == "autoRoll" and snapshot.upgrades.autoRoll >= UpgradeMath.maxLevel(id) then
				local payload: { [string]: unknown } = { enabled = not snapshot.autoRollEnabled }
				deps.net.send("SET_AUTO_ROLL", payload)
				return
			end
			local payload: { [string]: unknown } = { upgradeId = id }
			deps.net.send("BUY_UPGRADE", payload)
		end)
	end
	tierRow.buy.Activated:Connect(function()
		local snapshot = deps.state.snapshot
		if snapshot then
			local payload: { [string]: unknown } = { tier = snapshot.apartment.tier + 1 }
			deps.net.send("BUY_APARTMENT_TIER", payload)
		end
	end)

	deps.button.Activated:Connect(function()
		frame.Visible = not frame.Visible
	end)

	deps.net.onAck(function(ack)
		if ack.command ~= "BUY_UPGRADE" and ack.command ~= "BUY_APARTMENT_TIER" and ack.command ~= "SET_AUTO_ROLL" then
			return
		end
		if not ack.ok then
			deps.toast.show(Strings.result(ack.code))
		elseif ack.command ~= "SET_AUTO_ROLL" then
			deps.toast.show(Strings.UPGRADED, Theme.MONEY)
		end
		render()
	end)
end

return table.freeze(UpgradeController)
