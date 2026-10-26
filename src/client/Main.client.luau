--!strict
-- Client entrypoint. F1 scope: prove shared modules resolve on the client.
-- Presentation controllers arrive in later phases.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local CustomerProfiles = require(Shared:WaitForChild("CustomerProfiles"))

print(`[Client] Shared contracts loaded: {#FurnitureCatalog.list} furniture, {#CustomerProfiles.list} customers`)
