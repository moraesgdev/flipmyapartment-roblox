--!strict
-- Rustic: visible wood grain, thick joins, small constructive details.
-- Palette: body = dark wood, secondary = mid wood, highlight = linen,
-- contrast = sage.

local Primitives = require("../Primitives")

type Kit = Primitives.Kit

local v3 = Vector3.new
local rad = math.rad
local M = Enum.Material

local Builders = {}

-- Timber Sofa: exposed timber frame and deep soft cushions.
function Builders.rustic_sofa(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local post = 0.34
	local frontH, backH = 1.35, 2.3
	for _, side in { -1, 1 } do
		local x = side * (W / 2 - post / 2)
		kit.box("FrontPost", v3(post, frontH, post), v3(x, frontH / 2, D / 2 - post / 2), c.body, M.Wood)
		kit.box("BackPost", v3(post, backH, post), v3(x, backH / 2, -D / 2 + post / 2), c.body, M.Wood)
		kit.box("ArmRail", v3(post + 0.06, 0.2, D), v3(x, frontH + 0.1, 0), c.secondary, M.Wood)
		kit.box("SideStretcher", v3(0.2, 0.2, D - 2 * post), v3(x, 0.45, 0), c.body, M.Wood)
		kit.cyl("Peg", 0.08, 0.1, v3(x, frontH - 0.15, D / 2 + 0.01), "Z", c.highlight, M.Wood)
	end
	kit.box("BackRail", v3(W - 2 * post, 0.28, 0.3), v3(0, backH - 0.2, -D / 2 + 0.17), c.secondary, M.Wood)
	kit.box("FrontRail", v3(W - 2 * post, 0.28, 0.3), v3(0, 0.45, D / 2 - 0.17), c.body, M.Wood)
	kit.box("SeatDeck", v3(W - 2 * post, 0.16, D - 0.3), v3(0, 0.67, 0), c.secondary, M.WoodPlanks)
	local seatW = (W - 2 * post) / 2
	for index = 1, 2 do
		local x = -W / 2 + post + seatW * (index - 0.5)
		kit.cushion("Seat", v3(seatW - 0.06, 0.55, D - 0.55), v3(x, 0.75 + 0.275, 0.12), c.highlight)
		kit.box(
			"BackCushion",
			v3(seatW - 0.12, 1.0, 0.42),
			v3(x, 1.3 + 0.5, -D / 2 + 0.55),
			c.highlight,
			M.Fabric,
			CFrame.Angles(rad(-10), 0, 0)
		)
		kit.box(
			"ThrowPillow",
			v3(0.7, 0.6, 0.22),
			v3(x + (if index == 1 then -0.6 else 0.6), 1.55, -D / 2 + 0.85),
			c.contrast,
			M.Fabric,
			CFrame.Angles(rad(-15), 0, rad(if index == 1 then 8 else -8))
		)
	end
end

-- Farmhouse Bed: plank headboard and quilt strip.
function Builders.rustic_bed(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local plankCount = 5
	local plankD = D / plankCount
	local headHeights = { 1.85, 2.05, 2.2, 2.05, 1.85 }
	for index = 1, plankCount do
		local z = -D / 2 + plankD * (index - 0.5)
		local height = headHeights[index]
		local shade = if index % 2 == 0 then c.secondary else c.body
		kit.box("HeadPlank", v3(0.26, height, plankD - 0.04), v3(-W / 2 + 0.13, height / 2, z), shade, M.WoodPlanks)
	end
	for index = 1, 3 do
		local z = -D / 2 + D / 3 * (index - 0.5)
		kit.box(
			"FootPlank",
			v3(0.24, 1.05, D / 3 - 0.04),
			v3(W / 2 - 0.12, 0.525, z),
			if index == 2 then c.secondary else c.body,
			M.WoodPlanks
		)
	end
	kit.box("HeadCap", v3(0.36, 0.12, D + 0.1), v3(-W / 2 + 0.13, 2.26, 0), c.body, M.Wood)
	for _, z in { -D / 2 + 0.13, D / 2 - 0.13 } do
		kit.box("SideRail", v3(W - 0.5, 0.38, 0.26), v3(0, 0.45, z), c.body, M.Wood)
	end
	kit.box("Mattress", v3(W - 0.55, 0.42, D - 0.3), v3(0, 0.85, 0), c.highlight, M.Fabric)
	kit.box("Quilt", v3(2.6, 0.08, D - 0.2), v3(W / 2 - 1.7, 1.07, 0), c.contrast, M.Fabric)
	kit.box("QuiltStrip", v3(0.3, 0.09, D - 0.18), v3(W / 2 - 2.2, 1.075, 0), c.secondary, M.Fabric)
	for _, z in { -D / 4, D / 4 } do
		kit.box(
			"Pillow",
			v3(0.7, 0.3, D / 2 - 0.4),
			v3(-W / 2 + 0.75, 1.2, z),
			c.highlight,
			M.Fabric,
			CFrame.Angles(0, 0, rad(-12))
		)
	end
end

-- Trestle Table: solid top with diagonal cross braces.
function Builders.rustic_table(kit: Kit)
	local W, D, H = kit.W, kit.D, kit.H
	local c = kit.colors
	local topH = 0.25
	kit.box("Top", v3(W - 0.5, topH, D), v3(0, H - topH / 2, 0), c.secondary, M.WoodPlanks)
	for _, side in { -1, 1 } do
		kit.box("Breadboard", v3(0.25, topH + 0.02, D), v3(side * (W / 2 - 0.125), H - topH / 2, 0), c.body, M.Wood)
	end
	local legX = W / 2 - 0.45
	local legZ = D / 2 - 0.3
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			kit.box("Leg", v3(0.3, H - topH, 0.3), v3(sx * legX, (H - topH) / 2, sz * legZ), c.body, M.Wood)
		end
		for _, sz in { -1, 1 } do
			kit.beam(
				"CrossBrace",
				v3(sx * legX, 0.3, -sz * (legZ - 0.15)),
				v3(sx * legX, H - topH - 0.25, sz * (legZ - 0.15)),
				v3(0.16, 0.14, 0),
				c.secondary,
				M.Wood
			)
		end
	end
	kit.box("Stretcher", v3(2 * legX - 0.3, 0.2, 0.2), v3(0, 0.75, 0), c.body, M.Wood)
end

-- Lantern Lamp: wood lantern with cage and diffuser.
function Builders.rustic_lamp(kit: Kit)
	local c = kit.colors
	kit.box("FootA", v3(1.2, 0.2, 0.24), v3(0, 0.1, 0), c.body, M.Wood)
	kit.box("FootB", v3(0.24, 0.2, 1.2), v3(0, 0.1, 0), c.body, M.Wood)
	kit.box("Post", v3(0.24, 3.0, 0.24), v3(0, 0.2 + 1.5, 0), c.secondary, M.Wood)
	local bottom, top = 3.2, 4.4
	kit.box("LanternFloor", v3(0.95, 0.14, 0.95), v3(0, bottom + 0.07, 0), c.body, M.Wood)
	kit.box("LanternCeiling", v3(1.0, 0.14, 1.0), v3(0, top + 0.07, 0), c.body, M.Wood)
	local mid = (bottom + top) / 2 + 0.07
	for _, x in { -0.4, 0.4 } do
		for _, z in { -0.4, 0.4 } do
			kit.box("CagePost", v3(0.13, top - bottom - 0.14, 0.13), v3(x, mid, z), c.body, M.Wood)
		end
	end
	for _, y in { bottom + 0.5, bottom + 0.85 } do
		for _, z in { -0.42, 0.42 } do
			kit.box("CageBarX", v3(0.8, 0.05, 0.05), v3(0, y, z), c.contrast, M.Metal)
		end
		for _, x in { -0.42, 0.42 } do
			kit.box("CageBarZ", v3(0.05, 0.05, 0.8), v3(x, y, 0), c.contrast, M.Metal)
		end
	end
	kit.box("Diffuser", v3(0.56, 0.95, 0.56), v3(0, mid, 0), c.highlight, M.SmoothPlastic)
	for _, side in { -1, 1 } do
		kit.wedge(
			"Roof",
			v3(1.05, 0.32, 0.52),
			v3(0, top + 0.3, side * 0.26),
			c.secondary,
			M.WoodPlanks,
			CFrame.Angles(0, if side > 0 then 0 else rad(180), 0)
		)
	end
	kit.cyl("HangRing", 0.06, 0.24, v3(0, top + 0.56, 0), "Z", c.contrast, M.Metal)
end

-- Timber Totem: sculpted stacked timber with stone band (Rare).
function Builders.rustic_decor(kit: Kit)
	local c = kit.colors
	kit.cyl("Stump", 0.35, 1.5, v3(0, 0.175, 0), "Y", c.body, M.Wood)
	kit.cyl("StumpRing", 0.06, 1.4, v3(0, 0.37, 0), "Y", c.secondary, M.Wood)
	local y = 0.4
	local blocks = { { 1.0, 0.42, 0 }, { 0.82, 0.38, 45 }, { 0.92, 0.36, 15 } }
	for index, block in blocks do
		local size, height, angle = block[1], block[2], block[3]
		kit.box(
			"Carved",
			v3(size, height, size),
			v3(0, y + height / 2, 0),
			if index % 2 == 0 then c.secondary else c.body,
			M.Wood,
			CFrame.Angles(0, rad(angle), 0)
		)
		y += height
	end
	kit.cyl("StoneBand", 0.16, 1.02, v3(0, y + 0.08, 0), "Y", c.contrast, M.SmoothPlastic)
	y += 0.16
	kit.box("Head", v3(0.8, 0.55, 0.7), v3(0, y + 0.275, 0), c.secondary, M.Wood)
	for _, side in { -1, 1 } do
		kit.cyl("Eye", 0.06, 0.16, v3(side * 0.18, y + 0.33, 0.36), "Z", c.highlight, M.SmoothPlastic)
		kit.wedge(
			"Wing",
			v3(0.15, 0.5, 0.45),
			v3(side * 0.52, y - 0.35, 0),
			c.body,
			M.Wood,
			CFrame.Angles(0, rad(side * 90), 0)
		)
		kit.wedge("Ear", v3(0.18, 0.3, 0.3), v3(side * 0.28, y + 0.7, 0), c.body, M.Wood)
	end
	kit.box("Mouth", v3(0.36, 0.06, 0.04), v3(0, y + 0.13, 0.36), c.body, M.Wood)
end

return Builders
