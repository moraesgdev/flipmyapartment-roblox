--!strict
-- Roll reveal (docs/06 §4-5). While a roll is pending it shows a NEUTRAL
-- anticipation (cycling every rarity color) so the animation never hints at
-- an outcome the server has not returned. The result card shows the real 3D
-- model, rarity in text and color, and escalates for Epic and Legendary.
-- Skip-safe: tapping the card closes it; closing never sends another roll.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local RarityMath = require(Shared:WaitForChild("Domain"):WaitForChild("RarityMath"))
local Types = require(Shared:WaitForChild("Types"))
local Visual = Shared:WaitForChild("Visual")
local FurnitureFactory = require(Visual:WaitForChild("FurnitureFactory"))
local Primitives = require(Visual:WaitForChild("Primitives"))

local Strings = require(script.Parent:WaitForChild("Strings"))
local Theme = require(script.Parent:WaitForChild("Theme"))

export type RevealPanel = {
	showPending: () -> (),
	showResult: (result: Types.RollResult) -> (),
	hide: () -> (),
}

local CARD_SIZE = Vector2.new(360, 470)
local SPIN_SPEED = 0.6 -- camera orbit, radians per second
local CYCLE_SPEED = 6 -- anticipation color changes per second
local AUTO_CLOSE_SECONDS: { [string]: number } = {
	Common = 3,
	Uncommon = 3,
	Rare = 4,
	Epic = 5,
	Legendary = 6,
}
local EXCEPTIONAL: { [string]: boolean } = { Epic = true, Legendary = true }

local RevealPanel = {}

function RevealPanel.new(root: Instance): RevealPanel
	local dim = Instance.new("Frame")
	dim.Name = "RevealDim"
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 0.55
	dim.Size = UDim2.fromScale(1, 1)
	dim.Active = false
	dim.Visible = false
	dim.ZIndex = 20
	dim.Parent = root

	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = 21
	flash.Parent = dim

	-- Rays behind the card for exceptional tiers.
	local rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromOffset(CARD_SIZE.X * 1.9, CARD_SIZE.X * 1.9)
	rays.BackgroundColor3 = Color3.new(1, 1, 1)
	rays.BorderSizePixel = 0
	rays.ZIndex = 22
	rays.Visible = false
	rays.Parent = dim
	local raysGradient = Instance.new("UIGradient")
	raysGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.45, 0.55),
		NumberSequenceKeypoint.new(0.5, 0.2),
		NumberSequenceKeypoint.new(0.55, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	raysGradient.Parent = rays
	Theme.corner(rays, math.floor(CARD_SIZE.X))

	local card = Instance.new("TextButton")
	card.Name = "Card"
	card.AutoButtonColor = false
	card.Text = ""
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
	card.BackgroundColor3 = Theme.PANEL
	card.BorderSizePixel = 0
	card.ZIndex = 23
	Theme.corner(card, 20)
	card.Parent = dim
	local cardScale = Instance.new("UIScale")
	cardScale.Parent = card
	local cardStroke = Theme.stroke(card, Color3.new(1, 1, 1), 4, 0)
	local strokeGradient = Theme.gradient(cardStroke, Color3.new(1, 1, 1), Color3.new(1, 1, 1), 0)

	local header = Theme.label(
		"Header",
		card,
		Strings.ROLLING,
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(1, -40, 0, 40),
		UDim2.fromOffset(20, 18)
	)
	header.ZIndex = 24
	local headerGradient = Theme.gradient(header, Color3.new(1, 1, 1), Color3.new(1, 1, 1), 0)

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Viewport"
	viewport.BackgroundTransparency = 1
	viewport.Position = UDim2.fromOffset(20, 66)
	viewport.Size = UDim2.new(1, -40, 0, 240)
	viewport.Ambient = Color3.fromRGB(150, 150, 165)
	viewport.LightColor = Color3.fromRGB(255, 250, 240)
	viewport.LightDirection = Vector3.new(-1, -2, -1)
	viewport.ZIndex = 24
	viewport.Parent = card
	local camera = Instance.new("Camera")
	camera.FieldOfView = 35
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local nameLabel =
		Theme.label("Name", card, "", Theme.FONT_TITLE, Theme.TEXT, UDim2.new(1, -40, 0, 36), UDim2.fromOffset(20, 318))
	nameLabel.ZIndex = 24
	local detailLabel = Theme.label(
		"Detail",
		card,
		"",
		Theme.FONT_BOLD,
		Theme.TEXT_MUTED,
		UDim2.new(1, -40, 0, 20),
		UDim2.fromOffset(20, 358)
	)
	detailLabel.ZIndex = 24
	local pityTag = Theme.label(
		"PityTag",
		card,
		Strings.PITY_HIT,
		Theme.FONT_TITLE,
		Theme.rarityColor("Legendary"),
		UDim2.new(1, -40, 0, 20),
		UDim2.fromOffset(20, 386)
	)
	pityTag.ZIndex = 24
	local hint = Theme.label(
		"Hint",
		card,
		Strings.TAP_TO_CONTINUE,
		Theme.FONT_BODY,
		Theme.TEXT_MUTED,
		UDim2.new(1, -40, 0, 16),
		UDim2.new(0, 20, 1, -34)
	)
	hint.ZIndex = 24

	local renderConnection: RBXScriptConnection? = nil
	local currentModel: Model? = nil
	local pending = false
	local orbitAngle = 0
	local orbitCenter = Vector3.zero
	local orbitDistance = 10
	local cycleClock = 0
	local closeToken = 0

	local function stopLoop()
		if renderConnection then
			renderConnection:Disconnect()
			renderConnection = nil
		end
	end

	local function clearModel()
		if currentModel then
			currentModel:Destroy()
			currentModel = nil
		end
	end

	local panel = {} :: RevealPanel

	function panel.hide()
		closeToken += 1
		pending = false
		stopLoop()
		clearModel()
		dim.Visible = false
	end

	local function startLoop()
		if renderConnection then
			return
		end
		renderConnection = RunService.RenderStepped:Connect(function(dt: number)
			if pending then
				cycleClock += dt * CYCLE_SPEED
				local rarity: Types.Rarity = RarityMath.ORDER[math.floor(cycleClock) % #RarityMath.ORDER + 1]
				local color = Theme.rarityColor(rarity)
				strokeGradient.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
				strokeGradient.Rotation = (strokeGradient.Rotation + dt * 360) % 360
				return
			end
			strokeGradient.Rotation = (strokeGradient.Rotation + dt * 90) % 360
			rays.Rotation = (rays.Rotation + dt * 25) % 360
			orbitAngle += dt * SPIN_SPEED
			local offset = Vector3.new(math.sin(orbitAngle), 0.45, math.cos(orbitAngle)).Unit * orbitDistance
			camera.CFrame = CFrame.lookAt(orbitCenter + offset, orbitCenter)
		end)
	end

	function panel.showPending()
		closeToken += 1
		pending = true
		clearModel()
		rays.Visible = false
		header.Text = Strings.ROLLING
		headerGradient.Enabled = false
		header.TextColor3 = Theme.TEXT
		nameLabel.Text = ""
		detailLabel.Text = ""
		pityTag.Visible = false
		hint.Visible = false
		cardScale.Scale = 0.85
		dim.Visible = true
		TweenService:Create(cardScale, TweenInfo.new(0.15), { Scale = 1 }):Play()
		startLoop()
	end

	function panel.showResult(result)
		local definition = FurnitureCatalog.get(result.item.catalogId)
		if definition == nil then
			panel.hide()
			return
		end
		pending = false
		local rarityColor = Theme.rarityColor(result.rarity)
		local exceptional = EXCEPTIONAL[result.rarity] == true

		clearModel()
		local model = FurnitureFactory.build(definition.id, { effectsEnabled = false })
		model.Parent = viewport
		currentModel = model
		local nominal = Primitives.nominalSize(definition.category)
		orbitCenter = Vector3.new(0, nominal.Y / 2, 0)
		local radius = math.max(nominal.X, nominal.Y, nominal.Z) * 0.6
		orbitDistance = radius / math.tan(math.rad(camera.FieldOfView / 2)) * 1.05
		orbitAngle = math.rad(25)

		header.Text = string.upper(result.rarity)
		header.TextColor3 = if exceptional then Color3.new(1, 1, 1) else rarityColor
		headerGradient.Enabled = exceptional
		headerGradient.Color = ColorSequence.new(rarityColor, Color3.new(1, 1, 1))
		strokeGradient.Color = ColorSequence.new(rarityColor, rarityColor:Lerp(Color3.new(1, 1, 1), 0.5))
		nameLabel.Text = definition.name
		detailLabel.Text = `{definition.style} · {definition.category}`
		pityTag.Visible = result.pityApplied
		hint.Visible = true
		rays.Visible = exceptional
		rays.BackgroundColor3 = rarityColor

		dim.Visible = true
		cardScale.Scale = if exceptional then 0.6 else 0.85
		TweenService:Create(
			cardScale,
			TweenInfo.new(if exceptional then 0.45 else 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Scale = 1 }
		):Play()
		if exceptional then
			flash.BackgroundColor3 = rarityColor
			flash.BackgroundTransparency = if result.rarity == "Legendary" then 0.15 else 0.45
			TweenService:Create(flash, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		end
		startLoop()

		closeToken += 1
		local token = closeToken
		task.delay(AUTO_CLOSE_SECONDS[result.rarity] or 3, function()
			if closeToken == token then
				panel.hide()
			end
		end)
	end

	card.Activated:Connect(function()
		if not pending then
			panel.hide()
		end
	end)

	return panel
end

return table.freeze(RevealPanel)
