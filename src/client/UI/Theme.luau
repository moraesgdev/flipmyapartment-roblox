--!strict
-- Visual language for the HUD: dark glass panels, rounded corners, rarity
-- colors from GameConfig (the same colors as podiums, sparkles and lights).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))

local Theme = {}

Theme.PANEL = Color3.fromRGB(16, 19, 26)
Theme.PANEL_TRANSPARENCY = 0.12
Theme.PANEL_LIGHT = Color3.fromRGB(30, 35, 46)
Theme.TEXT = Color3.fromRGB(245, 247, 250)
Theme.TEXT_MUTED = Color3.fromRGB(160, 168, 182)
Theme.COIN = Color3.fromRGB(255, 196, 61)
-- Money is shown as a green dollar sign, never a coin icon.
Theme.MONEY = Color3.fromRGB(80, 255, 120)
Theme.WARNING = Color3.fromRGB(255, 154, 61)
Theme.DANGER = Color3.fromRGB(255, 92, 92)
Theme.ACCENT_A = Color3.fromRGB(123, 92, 255)
Theme.ACCENT_B = Color3.fromRGB(0, 201, 232)
Theme.DISABLED = Color3.fromRGB(70, 76, 90)
Theme.FONT_TITLE = Enum.Font.GothamBlack
Theme.FONT_BOLD = Enum.Font.GothamBold
Theme.FONT_BODY = Enum.Font.Gotham
-- Minimum touch target edge in pixels (docs/06 §7).
Theme.TOUCH_TARGET = 48

function Theme.rarityColor(rarity: Types.Rarity): Color3
	return Color3.fromHex(GameConfig.visual.rarityColors[rarity])
end

-- Saturated rainbow stops shared by the ROLL button and deal card.
local RAINBOW = {
	Color3.fromRGB(255, 59, 92),
	Color3.fromRGB(255, 159, 28),
	Color3.fromRGB(255, 230, 0),
	Color3.fromRGB(60, 230, 90),
	Color3.fromRGB(0, 200, 255),
	Color3.fromRGB(140, 80, 255),
	Color3.fromRGB(255, 70, 220),
}

function Theme.vivid(index: number): Color3
	return RAINBOW[(index - 1) % #RAINBOW + 1]
end

-- Rainbow UIGradient; callers animate Rotation or Offset for motion.
function Theme.rainbow(parent: Instance): UIGradient
	local keypoints = {}
	for index, color in RAINBOW do
		table.insert(keypoints, ColorSequenceKeypoint.new((index - 1) / (#RAINBOW - 1), color))
	end
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(keypoints)
	gradient.Parent = parent
	return gradient
end

function Theme.corner(parent: GuiObject, radius: number?): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 12)
	corner.Parent = parent
	return corner
end

function Theme.stroke(parent: GuiObject, color: Color3, thickness: number?, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness or 1
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function Theme.gradient(parent: Instance, first: Color3, second: Color3, rotation: number?): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(first, second)
	gradient.Rotation = rotation or 0
	gradient.Parent = parent
	return gradient
end

function Theme.panel(name: string, parent: Instance): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = Theme.PANEL
	frame.BackgroundTransparency = Theme.PANEL_TRANSPARENCY
	frame.BorderSizePixel = 0
	Theme.corner(frame, 14)
	Theme.stroke(frame, Color3.new(1, 1, 1), 1, 0.88)
	frame.Parent = parent
	return frame
end

function Theme.label(
	name: string,
	parent: Instance,
	text: string,
	font: Enum.Font,
	color: Color3,
	size: UDim2,
	position: UDim2?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Text = text
	label.Font = font
	label.TextColor3 = color
	label.TextScaled = true
	label.Size = size
	label.Position = position or UDim2.new()
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 40
	limit.Parent = label
	label.Parent = parent
	return label
end

function Theme.button(name: string, parent: Instance, text: string, size: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BackgroundColor3 = Theme.PANEL_LIGHT
	button.BorderSizePixel = 0
	button.Text = text
	button.Font = Theme.FONT_BOLD
	button.TextColor3 = Theme.TEXT
	button.TextScaled = true
	button.Size = size
	Theme.corner(button, 12)
	Theme.stroke(button, Color3.new(1, 1, 1), 1, 0.85)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.22, 0)
	padding.PaddingBottom = UDim.new(0.22, 0)
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = button
	button.Parent = parent
	return button
end

return table.freeze(Theme)
