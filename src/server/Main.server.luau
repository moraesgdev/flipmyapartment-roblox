--!strict
-- Server composition root. Validates config + catalogs (fails startup loudly
-- when invalid) and applies the scene lighting. No gameplay services yet.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local CustomerProfiles = require(Shared:WaitForChild("CustomerProfiles"))
local DataValidator = require(Shared:WaitForChild("DataValidator"))

local errors = DataValidator.validateAll(GameConfig, FurnitureCatalog.list, CustomerProfiles.list)
if #errors > 0 then
	error(`[Boot] Data validation failed ({#errors}):\n  ` .. table.concat(errors, "\n  "))
end

print(
	`[Boot] Data valid: config v{GameConfig.schemaVersion}, {#FurnitureCatalog.list} furniture, {#CustomerProfiles.list} customers`
)

-- Scene look (bloom, color correction, atmosphere) comes from GameConfig.
local LightingSetup = require(Shared:WaitForChild("Visual"):WaitForChild("LightingSetup"))
LightingSetup.apply(game:GetService("Lighting"))
