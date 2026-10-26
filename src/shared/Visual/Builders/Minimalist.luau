--!strict
-- Minimalist: smooth continuous surfaces, negative space, low part counts.
-- Palette: body = off-white, secondary = greige, highlight = charcoal,
-- contrast = oak.

local Primitives = require("../Primitives")

type Kit = Primitives.Kit

local v3 = Vector3.new
local M = Enum.Material

local Builders = {}

-- Cloud Line Sofa: organic continuous cushion silhouette.
function Builders.minimalist_sofa(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local plinthH = 0.18
	kit.box("Plinth", v3(W - 0.7, plinthH, D - 0.7), v3(0, plinthH / 2, 0), c.contrast, M.Wood)
	local baseH = 0.7
	local baseY = plinthH + baseH / 2
	kit.box("Base", v3(W - 1.1, baseH, D - baseH / 2), v3(0, baseY, -baseH / 4), c.body, M.Fabric)
	kit.cyl("BaseRoll", W - 1.1, baseH, v3(0, baseY, D / 2 - baseH / 2), "X", c.body, M.Fabric)
	local backTop = 2.3
	kit.box(
		"Back",
		v3(W - 1.1, backTop - plinthH - 0.6 - 0.25, 0.5),
		v3(0, (plinthH + 0.6 + backTop - 0.25) / 2, -D / 2 + 0.25),
		c.body,
		M.Fabric
	)
	kit.cyl("BackRoll", W - 1.1, 0.5, v3(0, backTop - 0.25, -D / 2 + 0.25), "X", c.body, M.Fabric)
	for _, side in { -1, 1 } do
		local x = side * (W / 2 - 0.3)
		kit.box("Arm", v3(0.6, 1.05, D - 0.3), v3(x, plinthH + 0.525, -0.15), c.body, M.Fabric)
		kit.cyl("ArmRoll", D - 0.3, 0.6, v3(x, plinthH + 1.05, -0.15), "Z", c.body, M.Fabric)
		kit.cyl("ArmFront", 1.05, 0.6, v3(x, plinthH + 0.525, D / 2 - 0.3), "Y", c.body, M.Fabric)
	end
	kit.cushion("Seat", v3(W - 1.2, 0.32, D - 0.8), v3(0, plinthH + baseH + 0.16, 0.15), c.secondary)
end

-- Zen Platform: extra-low platform with one strong edge line.
function Builders.minimalist_bed(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	kit.box("Platform", v3(W, 0.3, D), v3(0, 0.15, 0), c.contrast, M.WoodPlanks)
	kit.box("EdgeLine", v3(W, 0.06, 0.06), v3(0, 0.27, D / 2 + 0.03), c.highlight, M.SmoothPlastic)
	kit.box("Mattress", v3(W - 0.9, 0.4, D - 0.6), v3(0.2, 0.5, 0), c.body, M.Fabric)
	kit.box("Headboard", v3(0.14, 1.5, D - 0.2), v3(-W / 2 + 0.07, 0.3 + 0.75, 0), c.highlight, M.SmoothPlastic)
	for _, z in { -D / 4 + 0.05, D / 4 - 0.05 } do
		kit.box("Pillow", v3(0.6, 0.18, D / 2 - 0.55), v3(-W / 2 + 0.85, 0.79, z), c.body, M.Fabric)
	end
	kit.box("FoldedThrow", v3(0.9, 0.12, D - 0.6), v3(W / 2 - 0.9, 0.76, 0), c.secondary, M.Fabric)
end

-- Taper Table: very thin top on tapered rounded legs.
function Builders.minimalist_table(kit: Kit)
	local W, D, H = kit.W, kit.D, kit.H
	local c = kit.colors
	local topH = 0.08
	kit.box("Top", v3(W - D * 0.4, topH, D), v3(0, H - topH / 2, 0), c.contrast, M.Wood)
	for _, side in { -1, 1 } do
		kit.cyl("RoundEnd", D * 0.4, topH, v3(side * (W / 2 - D * 0.4), H - topH / 2, 0), "Y", c.contrast, M.Wood).Size =
			v3(topH, D * 0.8, D * 0.8)
	end
	local legH = H - topH
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local x, z = sx * (W / 2 - 0.55), sz * (D / 2 - 0.35)
			kit.cyl("LegUpper", legH * 0.55, 0.2, v3(x, legH * 0.725, z), "Y", c.contrast, M.Wood)
			kit.cyl("LegLower", legH * 0.45, 0.13, v3(x, legH * 0.225, z), "Y", c.contrast, M.Wood)
		end
	end
	kit.cyl("Vase", 0.2, 0.22, v3(W / 4, H + 0.1, 0), "Y", c.body, M.SmoothPlastic)
end

-- Halo Lamp: cantilever arm with a halo ring (Rare).
function Builders.minimalist_lamp(kit: Kit)
	local c = kit.colors
	local poleX = -0.38
	kit.box("Base", v3(0.9, 0.1, 0.9), v3(-0.18, 0.05, 0), c.highlight, M.SmoothPlastic)
	kit.cyl("Counterweight", 0.22, 0.42, v3(-0.18, 0.21, 0), "Y", c.contrast, M.Wood)
	kit.cyl("Pole", 4.25, 0.08, v3(poleX, 0.1 + 2.125, 0), "Y", c.highlight, M.Metal)
	local armY = 4.35
	kit.cyl("Arm", 0.8, 0.07, v3(poleX + 0.4, armY, 0), "X", c.highlight, M.Metal)
	kit.cyl("Drop", 0.3, 0.05, v3(0.28, armY - 0.15, 0), "Y", c.highlight, M.Metal)
	local haloY = armY - 0.35
	kit.ring(
		"Halo",
		CFrame.new(0.28, haloY, 0) * CFrame.Angles(math.rad(90), 0, 0),
		0.4,
		0.06,
		14,
		c.body,
		M.SmoothPlastic
	)
	kit.cyl("Diffuser", 0.04, 0.72, v3(0.28, haloY, 0), "Y", c.secondary, M.SmoothPlastic)
end

-- Balance Stones: stacked balanced stones (Epic).
function Builders.minimalist_decor(kit: Kit)
	local c = kit.colors
	kit.box("Plinth", v3(1.6, 0.12, 1.3), v3(0, 0.06, 0), c.contrast, M.Wood)
	local stones = {
		{ size = v3(1.35, 0.55, 1.1), x = 0.0, z = 0.0, color = c.highlight },
		{ size = v3(1.1, 0.48, 0.92), x = 0.08, z = 0.04, color = c.secondary },
		{ size = v3(0.88, 0.42, 0.76), x = -0.05, z = -0.03, color = c.body },
		{ size = v3(0.68, 0.36, 0.6), x = 0.06, z = 0.02, color = c.secondary },
		{ size = v3(0.48, 0.32, 0.44), x = -0.03, z = 0.0, color = c.highlight },
	}
	local y = 0.12
	for index, stone in stones do
		local size = stone.size
		local overlap = if index == 1 then 0 else 0.06
		y -= overlap
		kit.ellipsoid(
			"Stone",
			size,
			v3(stone.x, y + size.Y / 2, stone.z),
			stone.color,
			M.SmoothPlastic,
			CFrame.Angles(0, math.rad(index * 23), math.rad((index % 2) * 4 - 2))
		)
		y += size.Y
	end
	kit.neon("Glint", v3(0.03, 0.6, 0.6), v3(0, 1.36, 0), c.body, Enum.PartType.Cylinder).CFrame = CFrame.new(
		0.02,
		1.42,
		0
	) * CFrame.Angles(0, 0, math.rad(90))
end

return Builders
