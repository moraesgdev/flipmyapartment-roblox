--!strict
-- Server composition root. F1 scope: validate config + catalogs and fail
-- startup loudly when invalid. No gameplay services are wired yet.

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
