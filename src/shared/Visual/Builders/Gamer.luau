--!strict
-- Gamer: crisp angles, segmented "pixel" forms, electric accents kept sparse
-- (true Neon only on Epic+). Palette: body = near-black, secondary = indigo,
-- highlight = cyan, contrast = violet.

local Primitives = require("../Primitives")

type Kit = Primitives.Kit

local v3 = Vector3.new
local rad = math.rad
local M = Enum.Material

local Builders = {}

-- Pixel Sofa: pixel-like segmented armrests, distinct seams.
function Builders.gamer_sofa(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local footH = 0.15
	for _, x in { -W / 2 + 0.5, W / 2 - 0.5 } do
		for _, z in { -D / 2 + 0.35, D / 2 - 0.35 } do
			kit.box("Foot", v3(0.3, footH, 0.3), v3(x, footH / 2, z), c.contrast, M.SmoothPlastic)
		end
	end
	local baseTop = footH + 0.6
	kit.box("Base", v3(W - 1.2, 0.6, D), v3(0, footH + 0.3, 0), c.body, M.Fabric)
	for _, side in { -1, 1 } do
		local x = side * (W / 2 - 0.3)
		kit.box("ArmBlock", v3(0.6, 1.0, D), v3(x, footH + 0.5, 0), c.secondary, M.Fabric)
		kit.box("ArmStep", v3(0.6, 0.4, D - 0.6), v3(x, footH + 1.2, -0.3), c.secondary, M.Fabric)
		kit.box("ArmPixel", v3(0.6, 0.3, 0.6), v3(x, footH + 1.15, D / 2 - 0.3), c.highlight, M.SmoothPlastic)
		kit.box("ArmSeam", v3(0.62, 0.05, D + 0.02), v3(x, footH + 1.0, 0), c.highlight, M.SmoothPlastic)
	end
	local seatW = (W - 1.2) / 2
	for index = 1, 2 do
		local x = -W / 2 + 0.6 + seatW * (index - 0.5)
		kit.box("Seat", v3(seatW - 0.06, 0.38, D - 0.55), v3(x, baseTop + 0.19, 0.27), c.body, M.Fabric)
	end
	kit.box("SeatSeam", v3(0.06, 0.4, D - 0.55), v3(0, baseTop + 0.19, 0.27), c.highlight, M.SmoothPlastic)
	local backW = (W - 1.2) / 3
	local backHeights = { 1.15, 1.45, 1.15 }
	for index = 1, 3 do
		local x = -W / 2 + 0.6 + backW * (index - 0.5)
		local height = backHeights[index]
		kit.box(
			"BackPixel",
			v3(backW - 0.1, height, 0.5),
			v3(x, baseTop + height / 2, -D / 2 + 0.25),
			c.secondary,
			M.Fabric
		)
	end
	kit.box("BackStripe", v3(W - 1.3, 0.06, 0.04), v3(0, baseTop + 0.9, -D / 2 + 0.52), c.contrast, M.SmoothPlastic)
end

-- Neon Pod Bed: RGB headboard, framed pod silhouette (Rare).
function Builders.gamer_bed(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local railH = 0.6
	kit.box("Underglow", v3(W - 0.8, 0.12, D - 0.8), v3(0.2, 0.06, 0), c.highlight, M.SmoothPlastic)
	kit.box("Plinth", v3(W - 0.5, 0.25, D - 0.5), v3(0.2, 0.245, 0), c.body, M.SmoothPlastic)
	for _, z in { -D / 2 + 0.15, D / 2 - 0.15 } do
		kit.box("SideRail", v3(W - 0.4, railH, 0.3), v3(0.2, 0.12 + railH / 2, z), c.body, M.SmoothPlastic)
		kit.box(
			"RailStripe",
			v3(W - 0.6, 0.06, 0.02),
			v3(0.25, 0.12 + railH * 0.7, z + (if z > 0 then 0.16 else -0.16)),
			c.contrast,
			M.SmoothPlastic
		)
	end
	kit.box(
		"FootRail",
		v3(0.3, railH + 0.15, D),
		v3(W / 2 - 0.15, 0.12 + (railH + 0.15) / 2, 0),
		c.body,
		M.SmoothPlastic
	)
	kit.box("Mattress", v3(W - 1.0, 0.4, D - 0.6), v3(0.15, 0.72 + 0.2, 0), c.secondary, M.Fabric)
	kit.box("Headboard", v3(0.4, 2.05, D), v3(-W / 2 + 0.2, 1.025, 0), c.body, M.SmoothPlastic)
	for _, side in { -1, 1 } do
		kit.wedge(
			"PodWing",
			v3(0.3, 1.6, 0.9),
			v3(-W / 2 + 0.85, 0.8 + 0.12, side * (D / 2 - 0.15)),
			c.body,
			M.SmoothPlastic,
			CFrame.Angles(0, rad(-90), 0)
		)
	end
	local stripeColors = { c.highlight, c.contrast, c.secondary }
	for index, color in stripeColors do
		kit.box(
			"RgbStripe",
			v3(0.05, 0.12, D - 0.5),
			v3(-W / 2 + 0.425, 1.95 - index * 0.28, 0),
			color,
			M.SmoothPlastic
		)
	end
	for _, z in { -D / 4, D / 4 } do
		kit.box(
			"Pillow",
			v3(0.6, 0.3, D / 2 - 0.5),
			v3(-W / 2 + 0.85, 1.27, z),
			c.contrast,
			M.Fabric,
			CFrame.Angles(0, 0, rad(-12))
		)
	end
	kit.box("Blanket", v3(2.6, 0.08, D - 0.5), v3(W / 2 - 1.75, 1.16, 0), c.body, M.Fabric)
	kit.box("BlanketStripe", v3(0.18, 0.09, D - 0.48), v3(W / 2 - 2.2, 1.165, 0), c.highlight, M.Fabric)
end

-- Arena Desk: console desk with cable channel and support riser.
function Builders.gamer_table(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local topY = 1.85
	kit.box("Top", v3(W, 0.15, D), v3(0, topY, 0), c.body, M.SmoothPlastic)
	kit.box("EdgeStrip", v3(W, 0.08, 0.05), v3(0, topY, D / 2 + 0.025), c.highlight, M.SmoothPlastic)
	for _, side in { -1, 1 } do
		local x = side * (W / 2 - 0.25)
		kit.box(
			"PanelLeg",
			v3(0.16, topY - 0.075 - 0.1, D - 0.4),
			v3(x, (topY - 0.075 + 0.1) / 2, 0),
			c.secondary,
			M.SmoothPlastic
		)
		kit.box("FootBar", v3(0.4, 0.1, D), v3(x, 0.05, 0), c.body, M.SmoothPlastic)
		kit.wedge(
			"LegBrace",
			v3(0.12, 0.6, 0.6),
			v3(x - side * 0.14, topY - 0.38, -D / 2 + 0.5),
			c.contrast,
			M.SmoothPlastic,
			CFrame.Angles(0, rad(180), 0)
		)
	end
	kit.box(
		"CableChannel",
		v3(W - 0.9, 0.22, 0.3),
		v3(0, topY - 0.19, -D / 2 + 0.3),
		kit.darken(c.body, 0.3),
		M.SmoothPlastic
	)
	local riserTop = topY + 0.075 + 0.3
	for _, x in { -0.7, 0.7 } do
		kit.box("RiserPost", v3(0.3, 0.3, 0.4), v3(x, topY + 0.075 + 0.15, -D / 2 + 0.45), c.secondary, M.SmoothPlastic)
	end
	kit.box("Riser", v3(W * 0.55, 0.12, 0.65), v3(0, riserTop + 0.06, -D / 2 + 0.45), c.body, M.SmoothPlastic)
	kit.box("RiserGlow", v3(W * 0.55, 0.04, 0.02), v3(0, riserTop + 0.06, -D / 2 + 0.78), c.contrast, M.SmoothPlastic)
	kit.box("Console", v3(0.8, 0.14, 0.5), v3(-W / 2 + 1.0, topY + 0.145, 0.45), c.secondary, M.SmoothPlastic)
	for _, x in { -W / 2 + 0.8, -W / 2 + 1.2 } do
		kit.cyl("Button", 0.05, 0.12, v3(x, topY + 0.24, 0.45), "Y", c.highlight, M.SmoothPlastic)
	end
end

-- Pulse Light: hexagonal pulse light column (Epic).
function Builders.gamer_lamp(kit: Kit)
	local c = kit.colors
	local function hexPrism(
		name: string,
		width: number,
		height: number,
		y: number,
		color: Color3,
		material: Enum.Material
	)
		for index = 0, 2 do
			kit.box(
				name,
				v3(width, height, width * 0.577),
				v3(0, y, 0),
				color,
				material,
				CFrame.Angles(0, rad(60 * index), 0)
			)
		end
	end
	hexPrism("Base", 1.2, 0.25, 0.125, c.body, M.SmoothPlastic)
	hexPrism("BaseTrim", 1.05, 0.06, 0.28, c.secondary, M.SmoothPlastic)
	local columnBottom, columnTop = 0.31, 4.5
	kit.neon(
		"Core",
		v3(columnTop - columnBottom, 0.38, 0.38),
		v3(0, (columnBottom + columnTop) / 2, 0),
		c.highlight,
		Enum.PartType.Cylinder
	).CFrame = CFrame.new(
		0,
		(columnBottom + columnTop) / 2,
		0
	) * CFrame.Angles(0, 0, rad(90))
	for index = 0, 5 do
		local angle = rad(60 * index + 30)
		local position = v3(math.cos(angle) * 0.5, (columnBottom + columnTop) / 2, math.sin(angle) * 0.5)
		kit.box("CageBar", v3(0.09, columnTop - columnBottom, 0.09), position, c.body, M.Metal)
	end
	for _, y in { 1.4, 2.6, 3.8 } do
		hexPrism("Band", 1.1, 0.1, y, c.secondary, M.SmoothPlastic)
	end
	hexPrism("Cap", 1.2, 0.2, columnTop + 0.1, c.body, M.SmoothPlastic)
	kit.neon("CapGlow", v3(0.06, 0.6, 0.6), v3(0, columnTop + 0.23, 0), c.contrast, Enum.PartType.Cylinder).CFrame = CFrame.new(
		0,
		columnTop + 0.23,
		0
	) * CFrame.Angles(0, 0, rad(90))
end

-- Holo Totem: multi-level holo totem with a floating element (Legendary).
function Builders.gamer_decor(kit: Kit)
	local c = kit.colors
	local tiers = {
		{ size = 1.8, color = c.body },
		{ size = 1.4, color = c.secondary },
		{ size = 1.0, color = c.body },
	}
	local y = 0
	for _, tier in tiers do
		kit.box("Tier", v3(tier.size, 0.22, tier.size), v3(0, y + 0.11, 0), tier.color, M.SmoothPlastic)
		y += 0.22
	end
	kit.neon("TierGlow", v3(1.42, 0.04, 1.42), v3(0, 0.44, 0), c.highlight)
	for _, x in { -0.75, 0.75 } do
		for _, z in { -0.75, 0.75 } do
			kit.box("Pylon", v3(0.16, 0.5, 0.16), v3(x, 0.22 + 0.25, z), c.contrast, M.SmoothPlastic)
			kit.ball("PylonTip", 0.12, v3(x, 0.78, z), c.highlight, M.SmoothPlastic)
		end
	end
	for index = 0, 2 do
		kit.box(
			"Spine",
			v3(0.3, 1.25, 0.17),
			v3(0, y + 0.625, 0),
			c.secondary,
			M.Metal,
			CFrame.Angles(0, rad(60 * index), 0)
		)
	end
	local plates = { { 1.0, 1.1 }, { 1.4, 0.85 }, { 1.75, 0.6 } }
	for index, plate in plates do
		local part = kit.box(
			"HoloPlate",
			v3(plate[2], 0.05, plate[2]),
			v3(0, plate[1], 0),
			if index == 2 then c.contrast else c.highlight,
			M.Glass,
			CFrame.Angles(0, rad(45 + index * 15), 0)
		)
		part.Transparency = 0.35
	end
	local orbitY = 2.1
	kit.ring(
		"Orbit",
		CFrame.new(0, orbitY, 0) * CFrame.Angles(rad(90), 0, 0),
		0.62,
		0.07,
		10,
		c.contrast,
		M.SmoothPlastic
	)
	local crystal = kit.neon("Crystal", v3(0.42, 0.42, 0.42), v3(0, orbitY, 0), c.highlight)
	crystal.CFrame = CFrame.new(0, orbitY, 0) * CFrame.Angles(rad(45), 0, rad(35))
	kit.legendaryEffects(crystal, crystal)
end

return Builders
