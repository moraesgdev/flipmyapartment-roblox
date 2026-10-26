--!strict
-- Published drop odds for the player's luck level, computed by the same
-- shared RarityMath the server uses (readable RNG pillar, docs/00 §2).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))

local Strings = require(script.Parent:WaitForChild("Strings"))
local Theme = require(script.Parent:WaitForChild("Theme"))

export type OddsPanel = {
	frame: Frame,
	toggle: () -> (),
	render: (luckLevel: number) -> (),
}

local ROW_HEIGHT = 30

local OddsPanel = {}

function OddsPanel.new(root: Instance): OddsPanel
	local frame = Theme.panel("Odds", root)
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -116)
	frame.Size = UDim2.fromOffset(300, 64 + ROW_HEIGHT * #RarityMath.ORDER + 40)
	frame.Visible = false

	Theme.label(
		"Title",
		frame,
		Strings.ODDS_TITLE,
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(1, -28, 0, 24),
		UDim2.fromOffset(14, 14)
	)

	local percentLabels: { [string]: TextLabel } = {}
	for index, rarity: Types.Rarity in RarityMath.ORDER do
		local y = 48 + (index - 1) * ROW_HEIGHT
		local dot = Instance.new("Frame")
		dot.BackgroundColor3 = Theme.rarityColor(rarity)
		dot.Size = UDim2.fromOffset(12, 12)
		dot.Position = UDim2.fromOffset(16, y + 8)
		Theme.corner(dot, 6)
		dot.Parent = frame
		local name = Theme.label(
			rarity,
			frame,
			string.upper(rarity),
			Theme.FONT_BOLD,
			Theme.rarityColor(rarity),
			UDim2.new(0.55, -36, 0, 20),
			UDim2.fromOffset(36, y + 4)
		)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local percent = Theme.label(
			rarity .. "Percent",
			frame,
			"",
			Theme.FONT_BOLD,
			Theme.TEXT,
			UDim2.new(0.45, -16, 0, 20),
			UDim2.new(0.55, 0, 0, y + 4)
		)
		percent.TextXAlignment = Enum.TextXAlignment.Right
		percentLabels[rarity] = percent
	end

	local footer = Theme.label(
		"Footer",
		frame,
		Strings.oddsFooter(GameConfig.rarity.pityThreshold),
		Theme.FONT_BODY,
		Theme.TEXT_MUTED,
		UDim2.new(1, -28, 0, 30),
		UDim2.new(0, 14, 1, -40)
	)
	footer.TextWrapped = true

	local panel = {} :: OddsPanel
	panel.frame = frame

	function panel.toggle()
		frame.Visible = not frame.Visible
	end

	function panel.render(luckLevel)
		local odds = RarityMath.probabilities(luckLevel)
		for rarity, label in percentLabels do
			label.Text = string.format("%.2f%%", odds[rarity :: any] * 100)
		end
	end

	return panel
end

return table.freeze(OddsPanel)
