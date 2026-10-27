--!strict
-- Cozy: rounded soft volumes, fabrics, warm palette, layered textiles.
-- Palette: body = terracotta, secondary = peach, highlight = cream,
-- contrast = sage.

local Primitives = require("../Primitives")

type Kit = Primitives.Kit

local v3 = Vector3.new
local rad = math.rad
local M = Enum.Material

local Builders = {}

-- Cloud Sofa: plump cloud cushions and oversoft arms (Rare).
function Builders.cozy_sofa(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	for _, x in { -W / 2 + 0.6, W / 2 - 0.6 } do
		for _, z in { -D / 2 + 0.4, D / 2 - 0.4 } do
			kit.cyl("Foot", 0.2, 0.22, v3(x, 0.1, z), "Y", kit.darken(c.body, 0.35), M.Wood)
		end
	end
	kit.box("Base", v3(W - 0.9, 0.55, D - 0.3), v3(0, 0.2 + 0.275, 0), c.body, M.Fabric)
	for _, side in { -1, 1 } do
		kit.ellipsoid("Arm", v3(1.0, 1.35, D), v3(side * (W / 2 - 0.5), 0.2 + 0.675, 0), c.body, M.Fabric)
	end
	local backW = (W - 1.4) / 3
	for index = 1, 3 do
		local x = -W / 2 + 0.7 + backW * (index - 0.5)
		kit.ellipsoid("BackPuff", v3(backW + 0.25, 1.3, 0.85), v3(x, 0.75 + 0.6, -D / 2 + 0.42), c.body, M.Fabric)
		kit.ellipsoid("SeatPuff", v3(backW + 0.15, 0.55, D - 0.7), v3(x, 0.75 + 0.2, 0.25), c.secondary, M.Fabric)
	end
	kit.ellipsoid(
		"Pillow",
		v3(0.8, 0.75, 0.32),
		v3(-W / 2 + 1.35, 1.35, -D / 2 + 1.0),
		c.highlight,
		M.Fabric,
		CFrame.Angles(rad(-15), rad(10), rad(12))
	)
	kit.ellipsoid(
		"Pillow",
		v3(0.7, 0.65, 0.3),
		v3(W / 2 - 1.35, 1.32, -D / 2 + 1.0),
		c.contrast,
		M.Fabric,
		CFrame.Angles(rad(-15), rad(-10), rad(-10))
	)
	kit.box(
		"KnitThrow",
		v3(0.06, 0.95, D * 0.6),
		v3(W / 2 - 0.04, 0.95, 0.15),
		c.contrast,
		M.Fabric,
		CFrame.Angles(0, 0, rad(-6))
	)
	kit.box("ThrowTop", v3(0.9, 0.06, D * 0.6), v3(W / 2 - 0.45, 1.56, 0.15), c.contrast, M.Fabric)
end

-- Snuggle Bed: thick bedding and a pillow pile (Uncommon).
function Builders.cozy_bed(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	kit.box("Frame", v3(W - 0.4, 0.5, D), v3(0.2, 0.25, 0), c.body, M.Fabric)
	for _, z in { -D / 2 + 0.25, D / 2 - 0.25 } do
		kit.cyl("FrameRoll", W - 0.4, 0.5, v3(0.2, 0.5, z), "X", c.body, M.Fabric)
	end
	kit.box("Headboard", v3(0.45, 1.55, D), v3(-W / 2 + 0.225, 0.775, 0), c.body, M.Fabric)
	kit.cyl("HeadRoll", D, 0.45, v3(-W / 2 + 0.225, 1.55, 0), "Z", c.body, M.Fabric)
	kit.box("HeadSeam", v3(0.04, 0.05, D + 0.02), v3(-W / 2 + 0.47, 1.1, 0), c.secondary, M.Fabric)
	kit.box("Mattress", v3(W - 0.7, 0.4, D - 0.4), v3(0.3, 0.7, 0), c.highlight, M.Fabric)
	kit.ellipsoid("Duvet", v3(W - 1.6, 0.6, D - 0.1), v3(0.75, 0.95, 0), c.secondary, M.Fabric)
	local pile = {
		{ size = v3(0.75, 0.55, 1.6), position = v3(-W / 2 + 0.85, 1.12, -0.85), color = c.highlight },
		{ size = v3(0.75, 0.55, 1.6), position = v3(-W / 2 + 0.85, 1.12, 0.85), color = c.highlight },
		{ size = v3(0.6, 0.45, 1.1), position = v3(-W / 2 + 1.2, 1.3, -0.4), color = c.secondary },
		{ size = v3(0.55, 0.45, 1.0), position = v3(-W / 2 + 1.25, 1.3, 0.55), color = c.contrast },
		{ size = v3(0.4, 0.4, 0.6), position = v3(-W / 2 + 1.55, 1.45, 0.05), color = c.body },
	}
	for _, pillow in pile do
		kit.ellipsoid("Pillow", pillow.size, pillow.position, pillow.color, M.Fabric, CFrame.Angles(0, 0, rad(-12)))
	end
	kit.box("FoldedBlanket", v3(0.7, 0.22, D - 0.2), v3(W / 2 - 0.55, 1.0, 0), c.contrast, M.Fabric)
end

-- Hearth Table: organic rounded top on drum legs, with candles.
function Builders.cozy_table(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local topY = 1.9
	local topH = 0.2
	kit.box("TopCenter", v3(W - D, topH, D), v3(0, topY, 0), c.body, M.WoodPlanks)
	for _, side in { -1, 1 } do
		kit.cyl("TopEnd", topH, D, v3(side * (W / 2 - D / 2), topY, 0), "Y", c.body, M.WoodPlanks)
		kit.cyl(
			"Drum",
			topY - topH / 2 - 0.15,
			0.85,
			v3(side * (W / 2 - 1.1), (topY - topH / 2 + 0.15) / 2, 0),
			"Y",
			c.secondary,
			M.Wood
		)
		kit.cyl("DrumFoot", 0.15, 1.05, v3(side * (W / 2 - 1.1), 0.075, 0), "Y", kit.darken(c.body, 0.3), M.Wood)
	end
	local candles = { { -0.35, 0.42 }, { 0, 0.3 }, { 0.32, 0.36 } }
	for index, candle in candles do
		local height = candle[2]
		kit.cyl(
			"Candle",
			height,
			0.2,
			v3(candle[1], topY + topH / 2 + height / 2, -0.15 + index * 0.08),
			"Y",
			if index == 2 then c.contrast else c.highlight,
			M.SmoothPlastic
		)
	end
end

-- Linen Lamp: fabric cylindrical shade with a warm hue (Uncommon).
function Builders.cozy_lamp(kit: Kit)
	local c = kit.colors
	local apex = v3(0, 3.3, 0)
	for index = 0, 2 do
		local angle = rad(120 * index + 90)
		kit.rod(
			"TripodLeg",
			v3(math.cos(angle) * 0.55, 0.06, math.sin(angle) * 0.55),
			apex,
			0.11,
			kit.darken(c.body, 0.3),
			M.Wood
		)
		kit.cyl(
			"FootPad",
			0.06,
			0.18,
			v3(math.cos(angle) * 0.55, 0.03, math.sin(angle) * 0.55),
			"Y",
			kit.darken(c.body, 0.45),
			M.Wood
		)
	end
	kit.ball("Hub", 0.2, apex, c.body, M.Wood)
	kit.cyl("Stem", 0.4, 0.08, v3(0, 3.5, 0), "Y", c.body, M.Wood)
	local shadeY, shadeH = 4.25, 1.1
	kit.cyl("Shade", shadeH, 1.25, v3(0, shadeY, 0), "Y", c.secondary, M.Fabric)
	for _, sign in { -1, 1 } do
		kit.cyl("ShadeTrim", 0.06, 1.28, v3(0, shadeY + sign * (shadeH / 2 - 0.03), 0), "Y", c.body, M.Fabric)
	end
	kit.ball("WarmBulb", 0.35, v3(0, shadeY - 0.25, 0), c.highlight, M.SmoothPlastic)
end

-- Reading Nook Stack: stacked books with a folded blanket and mug.
function Builders.cozy_decor(kit: Kit)
	local c = kit.colors
	local books = {
		{ size = v3(1.6, 0.3, 1.2), turnDegrees = 4, color = c.body },
		{ size = v3(1.45, 0.28, 1.1), turnDegrees = -6, color = c.contrast },
		{ size = v3(1.55, 0.26, 1.05), turnDegrees = 9, color = c.secondary },
		{ size = v3(1.3, 0.3, 0.95), turnDegrees = -3, color = c.body },
	}
	local y = 0
	for _, book in books do
		local size = book.size
		local rotation = CFrame.Angles(0, rad(book.turnDegrees), 0)
		kit.box("Book", size, v3(0, y + size.Y / 2, 0), book.color, M.SmoothPlastic, rotation)
		kit.box(
			"Pages",
			v3(size.X - 0.08, size.Y - 0.08, size.Z + 0.01),
			v3(0.04, y + size.Y / 2, 0),
			c.highlight,
			M.SmoothPlastic,
			rotation
		)
		y += size.Y
	end
	for layer = 0, 2 do
		kit.box("BlanketLayer", v3(1.15, 0.1, 0.9), v3(-0.05, y + 0.05 + layer * 0.1, 0), c.contrast, M.Fabric)
	end
	kit.cyl("BlanketFold", 0.9, 0.3, v3(0.52, y + 0.15, 0), "Z", c.contrast, M.Fabric)
	y += 0.3
	kit.cyl("Mug", 0.36, 0.3, v3(-0.2, y + 0.18, 0.1), "Y", c.highlight, M.SmoothPlastic)
	kit.cyl("MugHandle", 0.06, 0.2, v3(-0.02, y + 0.2, 0.1), "Z", c.highlight, M.SmoothPlastic)
end

return Builders
