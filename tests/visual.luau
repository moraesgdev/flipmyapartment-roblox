--!strict
-- F2 visual factory tests. Builds real Roblox Instances through Lune; this
-- proves geometry contracts, not how the models look (owner review in Studio).

local roblox = require("@lune/roblox")
local Loader = require("./support/RobloxLoader")

local FurnitureCatalog = Loader.load("src/shared/FurnitureCatalog")
local FurnitureFactory = Loader.load("src/shared/Visual/FurnitureFactory")
local GameConfig = Loader.load("src/shared/GameConfig")
local ModelInspector = Loader.load("src/shared/Visual/ModelInspector")
local Primitives = Loader.load("src/shared/Visual/Primitives")
local ShowroomGenerator = Loader.load("src/shared/Visual/ShowroomGenerator")

type Test = (name: string, body: () -> ()) -> ()
type Expect = (condition: boolean, message: string) -> ()

local function countClass(model: any, className: string): number
	local count = 0
	for _, descendant in model:GetDescendants() do
		if descendant.ClassName == className then
			count += 1
		end
	end
	return count
end

return function(test: Test, expect: Expect)
	test("factory registers exactly the 30 catalog builder ids", function()
		local ids = FurnitureFactory.registeredIds()
		expect(#ids == 30, `registered {#ids}`)
		for _, definition in FurnitureCatalog.list do
			expect(table.find(ids, definition.builderId) ~= nil, definition.builderId)
		end
	end)

	test("all 30 models pass automatic inspection (budget, pivot, bounds, materials)", function()
		local failures = {}
		for _, definition in FurnitureCatalog.list do
			local report = ModelInspector.inspect(FurnitureFactory.build(definition.id), definition)
			if #report.errors > 0 then
				table.insert(failures, `{definition.id}: {table.concat(report.errors, "; ")}`)
			end
		end
		expect(#failures == 0, table.concat(failures, " | "))
	end)

	test("no two models share the same geometry signature (no palette swaps)", function()
		local seen: { [string]: string } = {}
		for _, definition in FurnitureCatalog.list do
			local report = ModelInspector.inspect(FurnitureFactory.build(definition.id), definition)
			expect(seen[report.signature] == nil, `{definition.id} duplicates {seen[report.signature]}`)
			seen[report.signature] = definition.id
		end
	end)

	test("same-category models differ in part count or composition across styles", function()
		local byCategory: { [string]: { [number]: number } } = {}
		for _, definition in FurnitureCatalog.list do
			local report = ModelInspector.inspect(FurnitureFactory.build(definition.id), definition)
			byCategory[definition.category] = byCategory[definition.category] or {}
			local counts = byCategory[definition.category]
			counts[report.partCount] = (counts[report.partCount] or 0) + 1
		end
		for category, counts in byCategory do
			local distinct = 0
			for _ in counts do
				distinct += 1
			end
			-- At least four distinct part counts among six styles per category.
			expect(distinct >= 4, `{category} has only {distinct} distinct part counts`)
		end
	end)

	test("effects off: no lights or particles on any model", function()
		for _, definition in FurnitureCatalog.list do
			local model = FurnitureFactory.build(definition.id, { effectsEnabled = false })
			expect(countClass(model, "PointLight") == 0 and countClass(model, "ParticleEmitter") == 0, definition.id)
		end
	end)

	test("effects on: each rarity gets exactly its configured sparkles and light", function()
		local visual = GameConfig.visual
		-- Roblox stores these as float32; allow representation error only.
		local epsilon = 1e-6
		for _, definition in FurnitureCatalog.list do
			local effect = visual.rarityEffects[definition.rarity]
			local model = FurnitureFactory.build(definition.id, { effectsEnabled = true })
			local lights, emitters = countClass(model, "PointLight"), countClass(model, "ParticleEmitter")
			local expectedEmitters = if effect.particlesPerSecond > 0 then 1 else 0
			local expectedLights = if effect.lightRangeStuds > 0 then 1 else 0
			expect(
				emitters == expectedEmitters and lights == expectedLights,
				`{definition.id} ({definition.rarity}) lights={lights} emitters={emitters}`
			)
			local rarityColor = roblox.Color3.fromHex(visual.rarityColors[definition.rarity])
			for _, descendant in model:GetDescendants() do
				if descendant.ClassName == "PointLight" then
					expect(math.abs(descendant.Range - effect.lightRangeStuds) < epsilon, "light range")
					expect(math.abs(descendant.Brightness - effect.lightBrightness) < epsilon, "light brightness")
					expect(descendant.Color == rarityColor, `{definition.id} light must use the rarity color`)
				elseif descendant.ClassName == "ParticleEmitter" then
					expect(math.abs(descendant.Rate - effect.particlesPerSecond) < epsilon, "particle rate")
				end
			end
		end
	end)

	test("rarity effects strictly escalate: Common/Uncommon none, Rare sparkles, Epic+ light", function()
		local effects = GameConfig.visual.rarityEffects
		expect(effects.Common.particlesPerSecond == 0 and effects.Uncommon.particlesPerSecond == 0, "low tiers quiet")
		expect(effects.Rare.particlesPerSecond > 0 and effects.Rare.lightRangeStuds == 0, "Rare: sparkles only")
		expect(effects.Epic.lightRangeStuds > 0, "Epic: light")
		expect(
			effects.Legendary.particlesPerSecond > effects.Epic.particlesPerSecond
				and effects.Legendary.lightRangeStuds > effects.Epic.lightRangeStuds,
			"Legendary strongest"
		)
	end)

	test("Neon caps: rarity cap plus Gamer RGB bonus, enforced at build time", function()
		local v3 = roblox.Vector3.new
		local common = Primitives.newKit(FurnitureCatalog.get("modern_sofa"))
		local ok = pcall(common.neon, "Bad", v3(1, 1, 1), v3(0, 1, 0), common.colors.highlight)
		expect(not ok, "non-Gamer Common item accepted a Neon part")

		local gamerCommon = Primitives.newKit(FurnitureCatalog.get("gamer_sofa"))
		local bonus = GameConfig.visual.gamerStyleNeonBonusParts
		for index = 1, bonus do
			gamerCommon.rgb("Rgb", v3(1, 1, 1), v3(0, 1, 0), index / bonus)
		end
		local okExtraRgb = pcall(gamerCommon.rgb, "Extra", v3(1, 1, 1), v3(0, 1, 0), 0)
		expect(not okExtraRgb, "Gamer Common exceeded its RGB allowance")

		local epic = Primitives.newKit(FurnitureCatalog.get("modern_decor"))
		for _ = 1, GameConfig.visual.neonMaxPartsByRarity.Epic do
			epic.neon("Ok", v3(1, 1, 1), v3(0, 1, 0), epic.colors.highlight)
		end
		local okExtra = pcall(epic.neon, "Extra", v3(1, 1, 1), v3(0, 1, 0), epic.colors.highlight)
		expect(not okExtra, "Epic item exceeded the Neon cap")
	end)

	test("every Gamer item has animated RGB accents; no other style does", function()
		for _, definition in FurnitureCatalog.list do
			local report = ModelInspector.inspect(FurnitureFactory.build(definition.id), definition)
			if definition.style == "Gamer" then
				expect(report.rgbCount > 0, `{definition.id} has no RGB parts`)
			else
				expect(report.rgbCount == 0, `{definition.id} should not cycle RGB`)
			end
		end
	end)

	test("metal and glass parts get configured reflectance", function()
		local visual = GameConfig.visual
		local model = FurnitureFactory.build("luxury_lamp")
		local metals, glasses = 0, 0
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") and descendant.Name ~= "Root" then
				if descendant.Material == roblox.Enum.Material.Metal then
					metals += 1
					expect(math.abs(descendant.Reflectance - visual.metalReflectance) < 1e-6, "metal reflectance")
				elseif descendant.Material == roblox.Enum.Material.Glass then
					glasses += 1
					expect(math.abs(descendant.Reflectance - visual.glassReflectance) < 1e-6, "glass reflectance")
				end
			end
		end
		expect(metals > 0 and glasses > 0, "luxury_lamp should mix metal and glass")
	end)

	test("lighting setup applies config and is idempotent", function()
		local LightingSetup = Loader.load("src/shared/Visual/LightingSetup")
		local lighting = roblox.Instance.new("Lighting")
		LightingSetup.apply(lighting)
		LightingSetup.apply(lighting)
		local settings = GameConfig.visual.lighting
		expect(math.abs(lighting.Brightness - settings.brightness) < 1e-6, "brightness")
		for _, className in { "BloomEffect", "ColorCorrectionEffect", "Atmosphere" } do
			expect(countClass(lighting, className) == 1, `{className} must exist exactly once`)
		end
		local bloom = lighting:FindFirstChildOfClass("BloomEffect")
		expect(math.abs(bloom.Threshold - settings.bloomThreshold) < 1e-6, "bloom threshold")
	end)

	test("inspector flags tampered models (budget, pivot, sunk geometry, NaN)", function()
		local definition = FurnitureCatalog.get("modern_sofa")
		local model = FurnitureFactory.build(definition.id)
		model.PrimaryPart.CFrame = roblox.CFrame.new(0, 1, 0)
		local sunk = roblox.Instance.new("Part")
		sunk.Anchored = true
		sunk.Size = roblox.Vector3.new(1, 1, 1)
		sunk.CFrame = roblox.CFrame.new(0, -1, 0)
		sunk.Parent = model
		for _ = 1, 30 do
			local extra = roblox.Instance.new("Part")
			extra.Anchored = true
			extra.Size = roblox.Vector3.new(0.2, 0.2, 0.2)
			extra.CFrame = roblox.CFrame.new(0, 1, 0)
			extra.Parent = model
		end
		local nan = roblox.Instance.new("Part")
		nan.Anchored = true
		nan.CFrame = roblox.CFrame.new(0 / 0, 1, 0)
		nan.Parent = model
		local errors = table.concat(ModelInspector.inspect(model, definition).errors, " | ")
		expect(string.find(errors, "exceeds Common budget", 1, true) ~= nil, "budget not flagged: " .. errors)
		expect(string.find(errors, "pivot", 1, true) ~= nil, "pivot not flagged: " .. errors)
		expect(string.find(errors, "below floor", 1, true) ~= nil, "sunk part not flagged: " .. errors)
		expect(string.find(errors, "non-finite", 1, true) ~= nil, "NaN not flagged: " .. errors)
	end)

	test("stress: 100 builds and destroys without errors", function()
		local ids = FurnitureFactory.registeredIds()
		for index = 1, 100 do
			local model = FurnitureFactory.build(ids[(index - 1) % #ids + 1], { effectsEnabled = true })
			model:Destroy()
		end
	end)

	test("showroom: 30 labelled models, 6x5 grid, idempotent regeneration", function()
		local workspace = roblox.Instance.new("Model")
		ShowroomGenerator.generate(workspace)
		local result = ShowroomGenerator.generate(workspace)
		local showrooms = 0
		for _, child in workspace:GetChildren() do
			if child.Name == ShowroomGenerator.NAME then
				showrooms += 1
			end
		end
		expect(showrooms == 1, `expected 1 showroom after regeneration, got {showrooms}`)
		local models = 0
		for _, child in result.showroom:GetChildren() do
			if child.ClassName == "Model" then
				models += 1
			end
		end
		expect(models == 30, `models {models}`)
		expect(#result.showroom:FindFirstChild("Labels"):GetChildren() == 30, "labels")
		expect(#result.reports == 30, "reports")
		for _, report in result.reports do
			expect(#report.errors == 0, report.catalogId)
		end
	end)
end
