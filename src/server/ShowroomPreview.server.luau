--!strict
-- F2 visual review showroom. Runs only inside Roblox Studio AND when enabled,
-- either by GameConfig.debug.showroomEnabled or by the Workspace attribute
-- "ShowroomPreview" that only showroom.project.json sets. Never in live games.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PREVIEW_ATTRIBUTE = "ShowroomPreview"

if not RunService:IsStudio() then
	return
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
if not (GameConfig.debug.showroomEnabled or Workspace:GetAttribute(PREVIEW_ATTRIBUTE) == true) then
	return
end

local Visual = Shared:WaitForChild("Visual")
local ShowroomGenerator = require(Visual:WaitForChild("ShowroomGenerator"))
local ModelInspector = require(Visual:WaitForChild("ModelInspector"))
local RarityVfx = require(Visual:WaitForChild("RarityVfx"))
local FurnitureFactory = require(Visual:WaitForChild("FurnitureFactory"))

local startedAt = os.clock()
local result = ShowroomGenerator.generate(Workspace, { effectsEnabled = true })
local elapsedMs = (os.clock() - startedAt) * 1000

local idleCount = 0
local failures = 0
local totalParts = 0
local rgbParts = 0
for _, model in result.showroom:GetChildren() do
	if model:IsA("Model") then
		idleCount += RarityVfx.startIdle(model)
	end
end
RarityVfx.startRgbCycle(result.showroom)

for _, report in result.reports do
	totalParts += report.partCount
	rgbParts += report.rgbCount
	if #report.errors > 0 then
		failures += 1
	end
end

print(
	`[Showroom] Built {#result.reports} items in {string.format("%.1f", elapsedMs)} ms, {totalParts} furniture parts, {rgbParts} RGB parts, {idleCount} idle animations, {failures} QA failures`
)
local meshBuilt, partBuilt = 0, 0
for _, model in result.showroom:GetChildren() do
	if model:IsA("Model") then
		local source = model:GetAttribute(FurnitureFactory.SOURCE_ATTRIBUTE)
		if source == "mesh" then
			meshBuilt += 1
		elseif source == "parts" then
			partBuilt += 1
		end
	end
end
print(`[Showroom] Sources: {meshBuilt} from Blender meshes, {partBuilt} from Part builders`)
for catalogId, reason in FurnitureFactory.meshIssues() do
	warn(`[Showroom] Mesh fallback {catalogId}: {reason}`)
end
print("[Showroom] Inspection:\n" .. ModelInspector.formatReport(result.reports))
if failures > 0 then
	warn(`[Showroom] {failures} item(s) failed automatic QA; see inspection above`)
end
