--!strict
-- Studio-only visual review showroom (docs/04 §7): six style rows x five
-- category columns on rarity-trimmed podiums, labelled, idempotent. Callers
-- enforce the Studio gate; this module never touches coins, inventory or
-- DataStores. Podiums, headers and labels are presentation only and are not
-- part of any furniture model or its part budget.

local FurnitureCatalog = require("../FurnitureCatalog")
local FurnitureFactory = require("./FurnitureFactory")
local GameConfig = require("../GameConfig")
local ModelInspector = require("./ModelInspector")
local Primitives = require("./Primitives")
local Types = require("../Types")

local SHOWROOM_NAME = "Showroom"
local STYLE_ORDER = { "Modern", "Gamer", "Rustic", "Minimalist", "Luxury", "Cozy" } :: { Types.Style }
local CATEGORY_ORDER = { "Sofa", "Bed", "Table", "Lamp", "Decor" } :: { Types.Category }
local FLOOR_THICKNESS = 0.2
local FLOOR_MARGIN = 6
local TRIM_THICKNESS = 0.08
local LABEL_HEIGHT_OFFSET = 1.6
local LABEL_MAX_DISTANCE = 140
local HEADER_SIZE = UDim2.fromScale(10, 2.6)
-- Rarities whose podium trim glows (Neon); lower tiers get a matte trim.
local GLOWING_TRIM: { [string]: boolean } = { Uncommon = true, Rare = true, Epic = true, Legendary = true }
-- Rarity names with a two-tone gradient on the label text.
local GRADIENT_SECOND_COLOR: { [string]: Color3 } = {
	Epic = Color3.fromRGB(255, 120, 220),
	Legendary = Color3.fromRGB(255, 236, 140),
}

export type Result = {
	showroom: Model,
	reports: { ModelInspector.Report },
}

local ShowroomGenerator = {}
ShowroomGenerator.NAME = SHOWROOM_NAME

-- Translate every part of a model built at the origin (no PivotTo in Lune).
local function moveModel(model: Model, target: CFrame)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = target * descendant.CFrame
		end
	end
end

local function newPart(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function newAnchor(parent: Instance, name: string, position: Vector3): Part
	local anchor = newPart(
		name,
		Vector3.new(0.2, 0.2, 0.2),
		CFrame.new(position),
		Color3.new(0, 0, 0),
		Enum.Material.SmoothPlastic
	)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = parent
	return anchor
end

local function newText(
	parent: Instance,
	name: string,
	text: string,
	color: Color3,
	font: Enum.Font,
	size: UDim2,
	position: UDim2
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.Parent = parent
	return label
end

local function makePodium(parent: Instance, center: Vector3, footprint: Vector3, rarity: Types.Rarity): number
	local visual = GameConfig.visual
	local height = visual.showroomPodiumHeightStuds
	local margin = visual.showroomPodiumMarginStuds
	local size = Vector3.new(footprint.X + 2 * margin, height, footprint.Z + 2 * margin)
	local podium = Instance.new("Model")
	podium.Name = "Podium"

	local slab = newPart(
		"Slab",
		size,
		CFrame.new(center + Vector3.new(0, height / 2, 0)),
		Color3.fromHex(visual.showroomPodiumColor),
		Enum.Material.SmoothPlastic
	)
	slab.Parent = podium

	local trimColor = Color3.fromHex(visual.rarityColors[rarity])
	local trimMaterial = if GLOWING_TRIM[rarity] then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local trimY = center.Y + height - TRIM_THICKNESS / 2
	for _, sign in { -1, 1 } do
		local alongX = newPart(
			"Trim",
			Vector3.new(size.X, TRIM_THICKNESS, TRIM_THICKNESS),
			CFrame.new(center.X, trimY, center.Z + sign * (size.Z / 2 + TRIM_THICKNESS / 2)),
			trimColor,
			trimMaterial
		)
		alongX.Parent = podium
		local alongZ = newPart(
			"Trim",
			Vector3.new(TRIM_THICKNESS, TRIM_THICKNESS, size.Z + 2 * TRIM_THICKNESS),
			CFrame.new(center.X + sign * (size.X / 2 + TRIM_THICKNESS / 2), trimY, center.Z),
			trimColor,
			trimMaterial
		)
		alongZ.Parent = podium
	end
	podium.Parent = parent
	return height
end

local function makeItemLabel(parent: Instance, adornee: BasePart, definition: Types.FurnitureDefinition, height: number)
	local visual = GameConfig.visual
	local rarityColor = Color3.fromHex(visual.rarityColors[definition.rarity])
	local labelSize = visual.showroomLabelSizeStuds

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Adornee = adornee
	-- Scale is in studs: labels shrink with distance like the world does.
	gui.Size = UDim2.fromScale(labelSize[1], labelSize[2])
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = LABEL_MAX_DISTANCE
	gui.LightInfluence = 0

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.new(0, 0, 0)
	card.BackgroundTransparency = 0.35
	card.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.2, 0)
	corner.Parent = card
	local stroke = Instance.new("UIStroke")
	stroke.Color = rarityColor
	stroke.Thickness = 2
	stroke.Parent = card

	newText(
		card,
		"Title",
		definition.name,
		Color3.new(1, 1, 1),
		Enum.Font.GothamBold,
		UDim2.fromScale(0.9, 0.48),
		UDim2.fromScale(0.05, 0.06)
	)
	local secondColor = GRADIENT_SECOND_COLOR[definition.rarity]
	local rarityText = newText(
		card,
		"Rarity",
		string.upper(definition.rarity),
		if secondColor then Color3.new(1, 1, 1) else rarityColor,
		Enum.Font.GothamBlack,
		UDim2.fromScale(0.9, 0.36),
		UDim2.fromScale(0.05, 0.56)
	)
	if secondColor then
		local gradient = Instance.new("UIGradient")
		gradient.Color = ColorSequence.new(rarityColor, secondColor)
		gradient.Parent = rarityText
	end
	gui.Parent = parent
end

local function makeHeader(parent: Instance, position: Vector3, text: string, accent: Color3)
	local anchor = newAnchor(parent, "HeaderAnchor", position)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Header"
	gui.Adornee = anchor
	gui.Size = HEADER_SIZE
	gui.MaxDistance = LABEL_MAX_DISTANCE
	gui.LightInfluence = 0
	local label = newText(
		gui,
		"Text",
		text,
		Color3.new(1, 1, 1),
		Enum.Font.GothamBlack,
		UDim2.fromScale(1, 1),
		UDim2.fromScale(0, 0)
	)
	local stroke = Instance.new("UIStroke")
	stroke.Color = accent
	stroke.Thickness = 3
	stroke.Parent = label
	gui.Parent = anchor
end

function ShowroomGenerator.generate(parent: Instance, options: Primitives.BuildOptions?): Result
	local existing = parent:FindFirstChild(SHOWROOM_NAME)
	if existing then
		existing:Destroy()
	end

	local visual = GameConfig.visual
	local spacing = visual.showroomSpacingStuds
	local originValues = visual.showroomOriginStuds
	local origin = Vector3.new(originValues[1], originValues[2], originValues[3])
	local floorTop = origin.Y + FLOOR_THICKNESS

	local showroom = Instance.new("Model")
	showroom.Name = SHOWROOM_NAME

	local floorWidth = (#CATEGORY_ORDER + 1) * spacing + FLOOR_MARGIN
	local floorDepth = #STYLE_ORDER * spacing + FLOOR_MARGIN
	local floor = newPart(
		"Floor",
		Vector3.new(floorWidth, FLOOR_THICKNESS, floorDepth),
		CFrame.new(origin + Vector3.new(-spacing / 2, FLOOR_THICKNESS / 2, -(#STYLE_ORDER - 1) * spacing / 2)),
		Color3.fromHex(visual.showroomFloorColor),
		Enum.Material.SmoothPlastic
	)
	floor.Parent = showroom

	local labels = Instance.new("Folder")
	labels.Name = "Labels"
	labels.Parent = showroom
	local podiums = Instance.new("Folder")
	podiums.Name = "Podiums"
	podiums.Parent = showroom
	local headers = Instance.new("Folder")
	headers.Name = "Headers"
	headers.Parent = showroom

	local function columnX(column: number): number
		return origin.X + (column - (#CATEGORY_ORDER + 1) / 2) * spacing
	end
	local function rowZ(row: number): number
		return origin.Z - (row - 1) * spacing
	end

	for column: number, category: Types.Category in CATEGORY_ORDER do
		makeHeader(
			headers,
			Vector3.new(columnX(column), floorTop + 1.5, origin.Z + spacing * 0.6),
			string.upper(category),
			Color3.fromHex(visual.showroomPodiumColor)
		)
	end

	local reports = {}
	for row: number, style: Types.Style in STYLE_ORDER do
		makeHeader(
			headers,
			Vector3.new(columnX(0), floorTop + 2, rowZ(row)),
			string.upper(style),
			Color3.fromHex(visual.colorsByStyle[style][3])
		)
		for column: number, category: Types.Category in CATEGORY_ORDER do
			local definition: Types.FurnitureDefinition? = nil
			for _, candidate in FurnitureCatalog.list do
				if candidate.style == style and candidate.category == category then
					definition = candidate
					break
				end
			end
			assert(definition, `Showroom: no catalog item for {style}/{category}`)

			local model = FurnitureFactory.build(definition.id, options)
			table.insert(reports, ModelInspector.inspect(model, definition))

			local nominal = Primitives.nominalSize(definition.category)
			local base = Vector3.new(columnX(column), floorTop, rowZ(row))
			local podiumHeight = makePodium(podiums, base, nominal, definition.rarity)
			moveModel(model, CFrame.new(base + Vector3.new(0, podiumHeight, 0)))
			model.Parent = showroom

			makeItemLabel(labels, model.PrimaryPart :: BasePart, definition, nominal.Y + LABEL_HEIGHT_OFFSET)
		end
	end

	showroom.Parent = parent
	return { showroom = showroom, reports = reports }
end

return table.freeze(ShowroomGenerator)
