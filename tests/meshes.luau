--!strict
-- Blender mesh integration tests (ADR-0008) against the real imported asset
-- file assets/FurnitureMeshes.rbxm. Proves assembly, orientation and QA
-- contracts headless; how the meshes render is still a Studio check.

local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Loader = require("./support/RobloxLoader")

local FurnitureCatalog = Loader.load("src/shared/FurnitureCatalog")
local FurnitureFactory = Loader.load("src/shared/Visual/FurnitureFactory")
local MeshSlots = Loader.load("src/shared/Visual/MeshSlots")
local ModelInspector = Loader.load("src/shared/Visual/ModelInspector")
local Primitives = Loader.load("src/shared/Visual/Primitives")
local ShowroomGenerator = Loader.load("src/shared/Visual/ShowroomGenerator")

type Test = (name: string, body: () -> ()) -> ()
type Expect = (condition: boolean, message: string) -> ()

local ASSET_FILE = "assets/FurnitureMeshes.rbxm"

local function partCenter(model: any, name: string): any
	local part = model:FindFirstChild(name)
	assert(part, `missing part {name}`)
	return part.CFrame.Position
end

return function(test: Test, expect: Expect)
	local library = roblox.deserializeModel(fs.readFile(ASSET_FILE))[1]
	FurnitureFactory.setMeshLibrary(library)

	test("mesh library: 30 templates whose meshes match MeshSlots exactly", function()
		expect(#library:GetChildren() == 30, `templates {#library:GetChildren()}`)
		for _, definition in FurnitureCatalog.list do
			local template = library:FindFirstChild(definition.id)
			expect(template ~= nil, `missing template {definition.id}`)
			local names = {}
			for _, part in template:GetDescendants() do
				if part:IsA("BasePart") then
					names[part.Name] = true
				end
			end
			for slot in MeshSlots[definition.id].slots do
				expect(names[slot] == true, `{definition.id} lacks mesh "{slot}"`)
			end
		end
	end)

	test("mesh build: all 30 assemble from meshes and pass inspection", function()
		local failures = {}
		for _, definition in FurnitureCatalog.list do
			local model = FurnitureFactory.build(definition.id, { effectsEnabled = true })
			if model:GetAttribute(FurnitureFactory.SOURCE_ATTRIBUTE) ~= "mesh" then
				table.insert(failures, `{definition.id}: built from parts`)
			end
			local report = ModelInspector.inspect(model, definition)
			if #report.errors > 0 then
				table.insert(failures, `{definition.id}: {table.concat(report.errors, "; ")}`)
			end
		end
		local issues = FurnitureFactory.meshIssues()
		for id, reason in issues do
			table.insert(failures, `{id}: {reason}`)
		end
		expect(#failures == 0, table.concat(failures, " | "))
	end)

	test("mesh build: front faces +Z and headboards sit at -X (import rotation)", function()
		local desk = FurnitureFactory.build("gamer_table")
		expect(partCenter(desk, "rgb0").Z > 0.8, "desk RGB edge strip must be at the front (+Z)")
		expect(partCenter(desk, "channel").Z < -0.8, "desk cable channel must be at the back (-Z)")
		local bed = FurnitureFactory.build("luxury_bed")
		expect(partCenter(bed, "tufting").X < -2, "tufted headboard must be at -X")
		local root = bed.PrimaryPart
		expect(root ~= nil and root.CFrame.Position.Magnitude < 1e-4, "Root pivot at the origin")
	end)

	test("mesh build: colors and materials come from config, RGB only on Gamer", function()
		local sofa = FurnitureFactory.build("modern_sofa")
		local colors = Primitives.colorsForStyle("Modern")
		expect(sofa:FindFirstChild("body").Color == colors.body, "body uses the style body swatch")
		expect(sofa:FindFirstChild("metal").Material == roblox.Enum.Material.Metal, "metal slot material")
		expect(
			sofa:FindFirstChild("body").Material == roblox.Enum.Material.SmoothPlastic,
			"mesh upholstery renders smooth, not with the Fabric texture"
		)
		for _, definition in FurnitureCatalog.list do
			local report = ModelInspector.inspect(FurnitureFactory.build(definition.id), definition)
			if definition.style == "Gamer" then
				expect(report.rgbCount > 0, `{definition.id} needs RGB meshes`)
			else
				expect(report.rgbCount == 0, `{definition.id} must not cycle RGB`)
			end
		end
	end)

	test("mesh build: a broken template falls back to parts and is reported", function()
		local broken = roblox.Instance.new("Folder")
		local template = library:FindFirstChild("modern_sofa"):Clone()
		template:FindFirstChild("metal"):Destroy()
		template.Parent = broken
		FurnitureFactory.setMeshLibrary(broken)
		local model = FurnitureFactory.build("modern_sofa")
		expect(model:GetAttribute(FurnitureFactory.SOURCE_ATTRIBUTE) == "parts", "fallback to parts")
		expect(FurnitureFactory.meshIssues().modern_sofa ~= nil, "issue recorded")
		FurnitureFactory.setMeshLibrary(library)
	end)

	test("mesh build: furniture is scaled to the game scale (studsPerMeter)", function()
		local definition = FurnitureCatalog.get("modern_sofa")
		local report = ModelInspector.inspect(FurnitureFactory.build("modern_sofa"), definition)
		local expected = 6.6 * Primitives.scaleFactor()
		expect(math.abs(report.measured.X - expected) < 0.05, `sofa width {report.measured.X}, expected {expected}`)
	end)

	test("mesh showroom: 30 mesh items, all passing QA", function()
		local workspace = roblox.Instance.new("Model")
		local result = ShowroomGenerator.generate(workspace)
		for _, report in result.reports do
			expect(#report.errors == 0, `{report.catalogId}: {table.concat(report.errors, "; ")}`)
		end
		expect(#result.reports == 30, "reports")
	end)

	FurnitureFactory.setMeshLibrary(nil)
end
