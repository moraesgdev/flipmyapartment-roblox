--!strict
-- Studio-only visual review showroom (docs/04 §7): six style rows x five
-- category columns, labelled, idempotent. Callers enforce the Studio gate;
-- this module never touches coins, inventory or DataStores.

local FurnitureCatalog = require("../FurnitureCatalog")
local FurnitureFactory = require("./FurnitureFactory")
local GameConfig = require("../GameConfig")
local ModelInspector = require("./ModelInspector")
local Primitives = require("./Primitives")

local SHOWROOM_NAME = "Showroom"
local STYLE_ORDER = { "Modern", "Gamer", "Rustic", "Minimalist", "Luxury", "Cozy" }
local CATEGORY_ORDER = { "Sofa", "Bed", "Table", "Lamp", "Decor" }
local FLOOR_THICKNESS = 0.2
local FLOOR_MARGIN = 3
local LABEL_SIZE = UDim2.fromOffset(190, 46)
local LABEL_MAX_DISTANCE = 90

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

local function makeLabel(
	parent: Instance,
	adornee: BasePart,
	title: string,
	subtitle: string,
	accent: Color3,
	height: number
)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Adornee = adornee
	gui.Size = LABEL_SIZE
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = LABEL_MAX_DISTANCE
	gui.LightInfluence = 0

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.fromScale(1, 0.55)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextScaled = true
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.TextStrokeTransparency = 0.4
	titleLabel.Text = title
	titleLabel.Parent = gui

	local subtitleLabel = Instance.new("TextLabel")
	subtitleLabel.Name = "Subtitle"
	subtitleLabel.Position = UDim2.fromScale(0, 0.58)
	subtitleLabel.Size = UDim2.fromScale(1, 0.42)
	subtitleLabel.BackgroundTransparency = 1
	subtitleLabel.Font = Enum.Font.Gotham
	subtitleLabel.TextScaled = true
	subtitleLabel.TextColor3 = accent
	subtitleLabel.TextStrokeTransparency = 0.4
	subtitleLabel.Text = subtitle
	subtitleLabel.Parent = gui

	gui.Parent = parent
	return gui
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

	local showroom = Instance.new("Model")
	showroom.Name = SHOWROOM_NAME

	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Material = Enum.Material.SmoothPlastic
	floor.Color = Color3.fromHex(visual.showroomFloorColor)
	floor.Size =
		Vector3.new(#CATEGORY_ORDER * spacing + FLOOR_MARGIN, FLOOR_THICKNESS, #STYLE_ORDER * spacing + FLOOR_MARGIN)
	floor.CFrame = CFrame.new(origin + Vector3.new(0, FLOOR_THICKNESS / 2, -(#STYLE_ORDER - 1) * spacing / 2))
	floor.TopSurface = Enum.SurfaceType.Smooth
	floor.Parent = showroom

	local labels = Instance.new("Folder")
	labels.Name = "Labels"
	labels.Parent = showroom

	local reports = {}
	for row, style in STYLE_ORDER do
		for column, category in CATEGORY_ORDER do
			local definition = nil
			for _, candidate in FurnitureCatalog.list do
				if candidate.style == style and candidate.category == category then
					definition = candidate
					break
				end
			end
			assert(definition, `Showroom: no catalog item for {style}/{category}`)

			local model = FurnitureFactory.build(definition.id, options)
			table.insert(reports, ModelInspector.inspect(model, definition))

			local position = origin
				+ Vector3.new((column - (#CATEGORY_ORDER + 1) / 2) * spacing, FLOOR_THICKNESS, -(row - 1) * spacing)
			moveModel(model, CFrame.new(position))
			model.Parent = showroom

			local nominal = Primitives.nominalSize(definition.category)
			local accent = Color3.fromHex(visual.rarityLabelColors[definition.rarity])
			makeLabel(
				labels,
				model.PrimaryPart :: BasePart,
				definition.name,
				`{definition.rarity} · {definition.style} · {definition.category}`,
				accent,
				nominal.Y + 1.4
			)
		end
	end

	showroom.Parent = parent
	return { showroom = showroom, reports = reports }
end

return table.freeze(ShowroomGenerator)
