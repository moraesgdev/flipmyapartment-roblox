--!strict
-- Applies the scene look from GameConfig.visual.lighting: tone, bloom (makes
-- Neon glow), color correction and atmosphere. Idempotent: effects are
-- found-or-created by name. Lighting.Technology is not scriptable, so it is
-- set to Future in the Rojo project files instead (ADR-0006).

local GameConfig = require("../GameConfig")

local BLOOM_NAME = "SceneBloom"
local COLOR_CORRECTION_NAME = "SceneColorCorrection"
local ATMOSPHERE_NAME = "SceneAtmosphere"

local LightingSetup = {}

local function findOrCreate(parent: Instance, className: string, name: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

function LightingSetup.apply(lighting: Lighting)
	local settings = GameConfig.visual.lighting
	lighting.Brightness = settings.brightness
	lighting.ClockTime = settings.clockTime
	lighting.EnvironmentDiffuseScale = settings.environmentDiffuseScale
	lighting.EnvironmentSpecularScale = settings.environmentSpecularScale
	lighting.Ambient = Color3.fromHex(settings.ambient)
	lighting.OutdoorAmbient = Color3.fromHex(settings.outdoorAmbient)

	local bloom = findOrCreate(lighting, "BloomEffect", BLOOM_NAME) :: BloomEffect
	bloom.Intensity = settings.bloomIntensity
	bloom.Size = settings.bloomSize
	bloom.Threshold = settings.bloomThreshold

	local colorCorrection =
		findOrCreate(lighting, "ColorCorrectionEffect", COLOR_CORRECTION_NAME) :: ColorCorrectionEffect
	colorCorrection.Contrast = settings.colorCorrectionContrast
	colorCorrection.Saturation = settings.colorCorrectionSaturation
	colorCorrection.Brightness = settings.colorCorrectionBrightness

	local atmosphere = findOrCreate(lighting, "Atmosphere", ATMOSPHERE_NAME) :: Atmosphere
	atmosphere.Density = settings.atmosphereDensity
	atmosphere.Haze = settings.atmosphereHaze
end

return table.freeze(LightingSetup)
