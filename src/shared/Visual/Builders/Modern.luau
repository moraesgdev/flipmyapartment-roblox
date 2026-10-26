--!strict
-- Modern: horizontal silhouettes, cool contrast, narrow metal accents.
-- Palette: body = navy, secondary = light grey, highlight = steel, contrast = tan.

local Primitives = require("../Primitives")

type Kit = Primitives.Kit

local v3 = Vector3.new
local rad = math.rad
local M = Enum.Material

local Builders = {}

-- Linear Sofa: low modular silhouette, metal feet and split cushions.
function Builders.modern_sofa(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local footH, baseH = 0.35, 0.5
	local seatY = footH + baseH
	for _, x in { -W / 2 + 0.45, W / 2 - 0.45 } do
		for _, z in { -D / 2 + 0.35, D / 2 - 0.35 } do
			kit.cyl("Foot", footH, 0.16, v3(x, footH / 2, z), "Y", c.highlight, M.Metal)
		end
	end
	kit.box("Plinth", v3(W, baseH, D), v3(0, footH + baseH / 2, 0), c.body, M.Fabric)
	kit.box("FrontRail", v3(W - 0.6, 0.07, 0.06), v3(0, footH + 0.12, D / 2 + 0.03), c.highlight, M.Metal)
	kit.box("Back", v3(W, 1.3, 0.42), v3(0, seatY + 0.65, -D / 2 + 0.21), c.body, M.Fabric)
	for _, side in { -1, 1 } do
		kit.box("Arm", v3(0.38, 0.45, D - 0.42), v3(side * (W / 2 - 0.19), seatY + 0.225, 0.21), c.body, M.Fabric)
	end
	local seatW = (W - 0.76) / 3
	for index = 1, 3 do
		local x = -W / 2 + 0.38 + seatW * (index - 0.5)
		kit.cushion("Seat", v3(seatW - 0.08, 0.4, D - 0.5), v3(x, seatY + 0.2, 0.17), c.secondary)
		kit.box(
			"BackCushion",
			v3(seatW - 0.14, 0.8, 0.32),
			v3(x, seatY + 0.4 + 0.42, -D / 2 + 0.6),
			c.secondary,
			M.Fabric,
			CFrame.Angles(rad(-8), 0, 0)
		)
	end
end

-- Platform Bed: floating frame, thin headboard, layered pillows.
function Builders.modern_bed(kit: Kit)
	local W, D = kit.W, kit.D
	local c = kit.colors
	local baseTop = 0.35
	local slabTop = baseTop + 0.3
	kit.box(
		"FloatBase",
		v3(W - 1.2, baseTop, D - 1.2),
		v3(0.2, baseTop / 2, 0),
		kit.darken(c.body, 0.4),
		M.SmoothPlastic
	)
	kit.box("Platform", v3(W, 0.3, D), v3(0, baseTop + 0.15, 0), c.body, M.SmoothPlastic)
	for _, z in { -D / 2, D / 2 } do
		kit.box("Seam", v3(W - 0.3, 0.05, 0.04), v3(0.15, slabTop - 0.06, z), c.highlight, M.Metal)
	end
	kit.box("Mattress", v3(W - 0.55, 0.45, D - 0.3), v3(0.27, slabTop + 0.225, 0), c.secondary, M.Fabric)
	kit.box("Headboard", v3(0.22, 1.6, D), v3(-W / 2 + 0.11, slabTop + 0.8, 0), c.body, M.SmoothPlastic)
	kit.box("HeadInset", v3(0.05, 1.05, D - 0.7), v3(-W / 2 + 0.245, slabTop + 0.85, 0), c.highlight, M.SmoothPlastic)
	local pillowY = slabTop + 0.45 + 0.17
	for _, z in { -D / 4, D / 4 } do
		kit.box(
			"Pillow",
			v3(0.75, 0.34, D / 2 - 0.35),
			v3(-W / 2 + 0.75, pillowY, z),
			c.secondary,
			M.Fabric,
			CFrame.Angles(0, 0, rad(-14))
		)
		kit.box(
			"AccentPillow",
			v3(0.42, 0.3, 0.9),
			v3(-W / 2 + 1.25, pillowY - 0.02, z * 0.8),
			c.contrast,
			M.Fabric,
			CFrame.Angles(0, 0, rad(-10))
		)
	end
	kit.box("Throw", v3(1.3, 0.07, D - 0.1), v3(W / 2 - 0.95, slabTop + 0.48, 0), c.body, M.Fabric)
end

-- Glassline Table: angled tubular base and translucent inset.
function Builders.modern_table(kit: Kit)
	local W, D, H = kit.W, kit.D, kit.H
	local c = kit.colors
	local frameH = 0.14
	local topY = H - frameH / 2
	for _, z in { -D / 2 + 0.09, D / 2 - 0.09 } do
		kit.box("FrameLong", v3(W, frameH, 0.18), v3(0, topY, z), c.body, M.SmoothPlastic)
	end
	for _, x in { -W / 2 + 0.09, W / 2 - 0.09 } do
		kit.box("FrameShort", v3(0.18, frameH, D - 0.36), v3(x, topY, 0), c.body, M.SmoothPlastic)
	end
	local glass = kit.box("GlassInset", v3(W - 0.36, 0.05, D - 0.36), v3(0, H - 0.05, 0), c.highlight, M.Glass)
	glass.Transparency = 0.45
	local tube = 0.13
	for _, x in { -1, 1 } do
		local footX = x * (W / 2 - 0.85)
		local foot = v3(footX, 0.12, 0)
		kit.cyl("FloorPad", 0.08, 0.34, v3(footX, 0.04, 0), "Y", c.contrast, M.Metal)
		for _, z in { -1, 1 } do
			kit.rod("Leg", foot, v3(x * (W / 2 - 0.3), H - frameH, z * (D / 2 - 0.3)), tube, c.highlight, M.Metal)
		end
		kit.ball("Joint", 0.2, foot, c.highlight, M.Metal)
	end
	kit.rod("Stretcher", v3(-(W / 2 - 0.85), 0.12, 0), v3(W / 2 - 0.85, 0.12, 0), tube, c.highlight, M.Metal)
	kit.box("Shelf", v3(W * 0.42, 0.06, D * 0.45), v3(0, 0.2, 0), c.contrast, M.Wood)
end

-- Arc Lamp: curved arm and dome shade.
function Builders.modern_lamp(kit: Kit)
	local c = kit.colors
	local poleX = -0.38
	kit.cyl("Base", 0.18, 0.86, v3(-0.22, 0.09, 0), "Y", c.body, M.SmoothPlastic)
	kit.cyl("BaseRim", 0.04, 0.9, v3(-0.22, 0.2, 0), "Y", c.highlight, M.Metal)
	local points = {
		v3(poleX, 0.2, 0),
		v3(poleX, 3.3, 0),
		v3(-0.3, 4.15, 0),
		v3(-0.05, 4.62, 0),
		v3(0.22, 4.7, 0),
		v3(0.3, 4.48, 0),
	}
	for index = 1, #points - 1 do
		kit.rod("Arc", points[index], points[index + 1], 0.09, c.highlight, M.Metal)
		if index > 1 then
			kit.ball("ArcJoint", 0.11, points[index], c.highlight, M.Metal)
		end
	end
	kit.ball("Dome", 0.66, v3(0.3, 4.2, 0), c.body, M.SmoothPlastic)
	kit.cyl("DomeRim", 0.07, 0.7, v3(0.3, 4.03, 0), "Y", c.contrast, M.Metal)
	kit.ball("Bulb", 0.3, v3(0.3, 3.97, 0), c.secondary, M.SmoothPlastic)
end

-- Mono Sculpture: asymmetric intersecting rings and pedestal (Epic).
function Builders.modern_decor(kit: Kit)
	local c = kit.colors
	local pedestalH = 1.0
	kit.box("Pedestal", v3(1.2, pedestalH, 1.2), v3(0, pedestalH / 2, 0), c.body, M.SmoothPlastic)
	kit.box("PedestalCap", v3(1.32, 0.08, 1.32), v3(0, pedestalH + 0.04, 0), c.highlight, M.Metal)
	kit.neon("PedestalLine", v3(1.22, 0.04, 0.02), v3(0, pedestalH - 0.2, 0.61), c.highlight)
	local capTop = pedestalH + 0.08
	local bigCenter = CFrame.new(-0.08, capTop + 0.66, 0) * CFrame.Angles(0, rad(25), 0)
	kit.ring("RingLarge", bigCenter, 0.6, 0.11, 12, c.secondary, M.SmoothPlastic)
	local smallCenter = CFrame.new(0.2, capTop + 0.55, 0.05) * CFrame.Angles(rad(65), rad(-35), 0)
	kit.ring("RingSmall", smallCenter, 0.42, 0.1, 10, c.contrast, M.Metal)
	kit.neon("Core", v3(0.18, 0.18, 0.18), v3(0.05, capTop + 0.6, 0.02), c.highlight, Enum.PartType.Ball)
	kit.cyl("Stem", 0.12, 0.16, v3(-0.08, capTop + 0.04, 0), "Y", c.highlight, M.Metal)
end

return Builders
