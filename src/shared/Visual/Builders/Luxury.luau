--!strict
-- Luxury: rich trim and tufting, reflective gold, crystal and warm glow.
-- Palette: body = deep navy, secondary = cream, highlight = gold, contrast = slate.

local Primitives = require("../Primitives")

type Kit = Primitives.Kit

local v3 = Vector3.new
local rad = math.rad
local M = Enum.Material

local Builders = {}

-- Chesterfield Sofa: rounded form with tuft details (Epic).
function Builders.luxury_sofa(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local footH = 0.3
	for _, x in { -W / 2 + 0.45, W / 2 - 0.45 } do
		for _, z in { -D / 2 + 0.35, D / 2 - 0.35 } do
			kit.cyl("Foot", footH - 0.08, 0.16, v3(x, (footH - 0.08) / 2, z), "Y", c.highlight, M.Metal)
			kit.ball("FootCap", 0.2, v3(x, footH - 0.06, z), c.highlight, M.Metal)
		end
	end
	local baseH = 0.6
	kit.box("Base", v3(W - 0.5, baseH, D), v3(0, footH + baseH / 2, 0), c.body, M.Fabric)
	kit.box("GoldSkirt", v3(W - 0.5, 0.06, 0.04), v3(0, footH + 0.04, D / 2 + 0.02), c.highlight, M.Metal)
	kit.neon("Piping", v3(W - 0.7, 0.03, 0.02), v3(0, footH + baseH - 0.02, D / 2 + 0.01), c.highlight)
	local seatY = footH + baseH
	local backH = 1.15
	kit.box("Back", v3(W - 0.5, backH, 0.5), v3(0, seatY + backH / 2, -D / 2 + 0.25), c.body, M.Fabric)
	kit.cyl("BackRoll", W - 0.5, 0.55, v3(0, seatY + backH, -D / 2 + 0.28), "X", c.body, M.Fabric)
	kit.neon("BackPiping", v3(W - 0.7, 0.03, 0.02), v3(0, seatY + backH - 0.24, -D / 2 + 0.565), c.highlight)
	for row = 1, 2 do
		for column = 1, 6 do
			local x = -W / 2 + 0.25 + (W - 0.5) / 6 * (column - 0.5)
			kit.ball("Tuft", 0.11, v3(x, seatY + 0.42 + row * 0.3, -D / 2 + 0.5), c.highlight, M.Metal)
		end
	end
	for _, side in { -1, 1 } do
		local x = side * (W / 2 - 0.4)
		kit.box("Arm", v3(0.65, 0.95, D), v3(x, seatY + 0.475 - 0.2, 0), c.body, M.Fabric)
		kit.cyl("ArmRoll", D, 0.8, v3(side * (W / 2 - 0.4), seatY + 0.85 - 0.2, 0), "Z", c.body, M.Fabric)
		kit.cyl("ArmMedallion", 0.04, 0.5, v3(x, seatY + 0.65, D / 2 + 0.02), "Z", c.highlight, M.Metal)
	end
	local seatW = (W - 2.1) / 3
	for index = 1, 3 do
		local x = -W / 2 + 1.05 + seatW * (index - 0.5)
		kit.cushion("Seat", v3(seatW - 0.05, 0.36, D - 0.55), v3(x, seatY + 0.18, 0.2), c.body)
	end
end

-- Imperial Bed: tall tufted headboard (Legendary).
function Builders.luxury_bed(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	kit.box("Plinth", v3(W - 0.35, 0.5, D), v3(0.175, 0.25, 0), c.body, M.Fabric)
	kit.box("PlinthTrim", v3(W - 0.35, 0.05, D + 0.04), v3(0.175, 0.47, 0), c.highlight, M.Metal)
	kit.box("Mattress", v3(W - 0.6, 0.45, D - 0.2), v3(0.3, 0.5 + 0.225, 0), c.secondary, M.Fabric)
	kit.box("Duvet", v3(3.4, 0.12, D - 0.1), v3(W / 2 - 1.85, 0.98, 0), c.contrast, M.Fabric)
	kit.box("DuvetFold", v3(0.35, 0.16, D - 0.08), v3(W / 2 - 3.5, 1.0, 0), c.secondary, M.Fabric)
	local headTop = 2.0
	kit.box("Headboard", v3(0.35, headTop, D), v3(-W / 2 + 0.175, headTop / 2, 0), c.body, M.Fabric)
	kit.box("HeadPanel", v3(0.06, 1.25, D - 0.7), v3(-W / 2 + 0.37, 1.25, 0), c.secondary, M.Fabric)
	for row = 1, 3 do
		for column = 1, 5 do
			local z = -D / 2 + 0.35 + (D - 0.7) / 5 * (column - 0.5)
			kit.ball("Tuft", 0.1, v3(-W / 2 + 0.4, 0.72 + row * 0.3, z), c.highlight, M.Metal)
		end
	end
	kit.cyl("CrownRail", D + 0.1, 0.18, v3(-W / 2 + 0.175, headTop + 0.06, 0), "Z", c.highlight, M.Metal)
	for _, z in { -D / 2 - 0.02, D / 2 + 0.02 } do
		kit.ball("Finial", 0.24, v3(-W / 2 + 0.175, headTop + 0.12, z), c.highlight, M.Metal)
	end
	for index, z in { -D / 4, D / 4 } do
		kit.box(
			"Pillow",
			v3(0.7, 0.36, D / 2 - 0.4),
			v3(-W / 2 + 0.8, 1.15, z),
			c.secondary,
			M.Fabric,
			CFrame.Angles(0, 0, rad(-14))
		)
		kit.box(
			"Bolster",
			v3(0.35, 0.3, D / 2 - 0.9),
			v3(-W / 2 + 1.25, 1.12, z * 0.9),
			if index == 1 then c.highlight else c.contrast,
			M.Fabric,
			CFrame.Angles(0, 0, rad(-10))
		)
	end
	for _, z in { -D / 2 + 0.15, D / 2 - 0.15 } do
		kit.cyl("FootPost", 1.9, 0.18, v3(W / 2 - 0.15, 0.95, z), "Y", c.highlight, M.Metal)
		local crystal = kit.ball("PostCrystal", 0.28, v3(W / 2 - 0.15, 2.02, z), c.secondary, M.Glass)
		crystal.Transparency = 0.2
		kit.neon("GoldGlow", v3(W - 0.5, 0.05, 0.04), v3(0.175, 0.03, z + (if z > 0 then 0.17 else -0.17)), c.highlight)
	end
	kit.neon("GoldGlowFoot", v3(0.04, 0.05, D - 0.3), v3(W / 2 + 0.02, 0.03, 0), c.highlight)
	local orb = kit.ball("CrownOrb", 0.22, v3(-W / 2 + 0.175, headTop + 0.3, 0), c.highlight, M.Metal)
	kit.idle(orb)
end

-- Marble Gala Table: pale stone top on a metallic base (Rare).
function Builders.luxury_table(kit: Kit)
	local W, D, H = kit.W, kit.D, kit.H
	local c = kit.colors
	local topH = 0.18
	kit.box("StoneTop", v3(W - 0.08, topH, D - 0.08), v3(0, H - topH / 2, 0), c.secondary, M.SmoothPlastic)
	for _, z in { -D / 2 + 0.02, D / 2 - 0.02 } do
		kit.box("EdgeBand", v3(W, 0.06, 0.04), v3(0, H - topH / 2, z), c.highlight, M.Metal)
	end
	for _, x in { -W / 2 + 0.02, W / 2 - 0.02 } do
		kit.box("EdgeBand", v3(0.04, 0.06, D), v3(x, H - topH / 2, 0), c.highlight, M.Metal)
	end
	local columnH = H - topH - 0.14
	for _, side in { -1, 1 } do
		local x = side * (W / 2 - 0.9)
		kit.box("Foot", v3(0.8, 0.14, D - 0.6), v3(x, 0.07, 0), c.contrast, M.Metal)
		kit.cyl("ColumnLow", columnH * 0.3, 0.55, v3(x, 0.14 + columnH * 0.15, 0), "Y", c.highlight, M.Metal)
		kit.cyl("ColumnNeck", columnH * 0.4, 0.26, v3(x, 0.14 + columnH * 0.5, 0), "Y", c.highlight, M.Metal)
		kit.cyl("ColumnHigh", columnH * 0.3, 0.5, v3(x, 0.14 + columnH * 0.85, 0), "Y", c.highlight, M.Metal)
	end
	kit.cyl("Crossbar", W - 1.8, 0.14, v3(0, 0.14 + columnH * 0.5, 0), "X", c.contrast, M.Metal)
	kit.cyl("CenterBase", 0.04, 0.3, v3(0, H + 0.02, 0), "Y", c.highlight, M.Metal)
	local centerpiece = kit.ball("Centerpiece", 0.16, v3(0, H + 0.12, 0), c.secondary, M.Glass)
	centerpiece.Transparency = 0.15
end

-- Crystal Lamp: faceted crystal lampshade (Epic).
function Builders.luxury_lamp(kit: Kit)
	local c = kit.colors
	kit.cyl("BaseLow", 0.14, 1.0, v3(0, 0.07, 0), "Y", c.highlight, M.Metal)
	kit.cyl("BaseHigh", 0.12, 0.7, v3(0, 0.2, 0), "Y", c.body, M.SmoothPlastic)
	kit.cyl("Stem", 2.4, 0.12, v3(0, 0.26 + 1.2, 0), "Y", c.contrast, M.Metal)
	kit.ball("Knot", 0.26, v3(0, 1.5, 0), c.highlight, M.Metal)
	kit.cyl("Collar", 0.12, 0.3, v3(0, 2.7, 0), "Y", c.highlight, M.Metal)
	local shadeY, shadeH = 3.45, 1.3
	for index = 0, 2 do
		local facet = kit.box(
			"Facet",
			v3(1.15, shadeH, 0.66),
			v3(0, shadeY, 0),
			c.secondary,
			M.Glass,
			CFrame.Angles(0, rad(60 * index), 0)
		)
		facet.Transparency = 0.35
	end
	for _, sign in { -1, 1 } do
		local cap = kit.box(
			"FacetCap",
			v3(0.6, 0.6, 0.6),
			v3(0, shadeY + sign * shadeH / 2, 0),
			c.secondary,
			M.Glass,
			CFrame.Angles(rad(45), rad(30), rad(35))
		)
		cap.Transparency = 0.3
	end
	kit.neon("Bulb", v3(0.38, 0.38, 0.38), v3(0, shadeY, 0), c.secondary, Enum.PartType.Ball)
	for _, sign in { -1, 1 } do
		kit.cyl("GoldRim", 0.05, 1.22, v3(0, shadeY + sign * (shadeH / 2 - 0.03), 0), "Y", c.highlight, M.Metal)
	end
	for index = 0, 5 do
		local angle = rad(60 * index)
		local drop = kit.ball(
			"Drop",
			0.13,
			v3(math.cos(angle) * 0.52, shadeY - shadeH / 2 - 0.12, math.sin(angle) * 0.52),
			c.secondary,
			M.Glass
		)
		drop.Transparency = 0.2
	end
	kit.cyl("Finial", 0.18, 0.1, v3(0, shadeY + shadeH / 2 + 0.47, 0), "Y", c.highlight, M.Metal)
end

-- Gilded Crown: gilded ring crown and floating centerpiece (Legendary).
function Builders.luxury_decor(kit: Kit)
	local c = kit.colors
	kit.box("Plinth", v3(1.5, 0.14, 1.5), v3(0, 0.07, 0), c.contrast, M.SmoothPlastic)
	local columnH = 1.15
	kit.cyl("Column", columnH, 0.95, v3(0, 0.14 + columnH / 2, 0), "Y", c.body, M.SmoothPlastic)
	for _, y in { 0.25, 0.14 + columnH - 0.08 } do
		kit.cyl("Band", 0.08, 1.0, v3(0, y, 0), "Y", c.highlight, M.Metal)
	end
	local ringY = 0.14 + columnH + 0.1
	kit.ring("CrownRing", CFrame.new(0, ringY, 0) * CFrame.Angles(rad(90), 0, 0), 0.55, 0.12, 12, c.highlight, M.Metal)
	for index = 0, 5 do
		local angle = rad(60 * index)
		local x, z = math.cos(angle) * 0.55, math.sin(angle) * 0.55
		kit.wedge(
			"Spike",
			v3(0.12, 0.42, 0.22),
			v3(x, ringY + 0.27, z),
			c.highlight,
			M.Metal,
			CFrame.Angles(0, -angle + rad(90), 0)
		)
		kit.ball("Jewel", 0.12, v3(x, ringY + 0.52, z), if index % 2 == 0 then c.secondary else c.contrast, M.Glass)
	end
	local gem = kit.neon("Centerpiece", v3(0.36, 0.36, 0.36), v3(0, ringY + 0.7, 0), c.highlight)
	gem.CFrame = CFrame.new(0, ringY + 0.72, 0) * CFrame.Angles(rad(45), 0, rad(35))
	kit.neon("CrownGlow", v3(0.04, 0.9, 0.9), v3(0, ringY + 0.02, 0), c.highlight, Enum.PartType.Cylinder).CFrame = CFrame.new(
		0,
		ringY + 0.02,
		0
	) * CFrame.Angles(0, 0, rad(90))
	kit.idle(gem)
end

return Builders
