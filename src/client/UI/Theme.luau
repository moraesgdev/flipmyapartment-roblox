--!strict
-- Visual language for the HUD, after Apple's Human Interface Guidelines:
-- dark translucent materials, generous continuous-looking corners, quiet
-- hairline strokes, system colors and medium-weight type. Rarity colors come
-- from GameConfig (the same as podiums, sparkles and lights).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Types = require(Shared:WaitForChild("Types"))

local Theme = {}

Theme.PANEL = Color3.fromRGB(28, 28, 30)
Theme.PANEL_TRANSPARENCY = 0.15
Theme.PANEL_LIGHT = Color3.fromRGB(58, 58, 60)
Theme.TEXT = Color3.fromRGB(255, 255, 255)
Theme.TEXT_MUTED = Color3.fromRGB(152, 152, 159)
Theme.COIN = Color3.fromRGB(255, 196, 61)
-- Money is shown as a green dollar sign, never a coin icon.
Theme.MONEY = Color3.fromRGB(48, 209, 88)
Theme.WARNING = Color3.fromRGB(255, 159, 10)
Theme.DANGER = Color3.fromRGB(255, 69, 58)
Theme.ACCENT_A = Color3.fromRGB(10, 132, 255)
Theme.ACCENT_B = Color3.fromRGB(94, 92, 230)
Theme.DISABLED = Color3.fromRGB(72, 72, 74)
Theme.FONT_TITLE = Enum.Font.GothamBold
Theme.FONT_BOLD = Enum.Font.GothamMedium
Theme.FONT_BODY = Enum.Font.Gotham
-- Minimum touch target edge in pixels (docs/06 §7).
Theme.TOUCH_TARGET = 48

function Theme.rarityColor(rarity: Types.Rarity): Color3
	return Color3.fromHex(GameConfig.visual.rarityColors[rarity])
end

-- Apple system colors (dark appearance); also the deal card's glow.
local RAINBOW = {
	Color3.fromRGB(255, 69, 58),
	Color3.fromRGB(255, 159, 10),
	Color3.fromRGB(255, 214, 10),
	Color3.fromRGB(48, 209, 88),
	Color3.fromRGB(100, 210, 255),
	Color3.fromRGB(10, 132, 255),
	Color3.fromRGB(191, 90, 242),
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
	Theme.corner(frame, 20)
	Theme.stroke(frame, Color3.new(1, 1, 1), 1, 0.9)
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
	Theme.corner(button, 14)
	Theme.stroke(button, Color3.new(1, 1, 1), 1, 0.92)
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
