--!strict
-- Loads src modules under Lune with Roblox datatypes (Instance, Vector3, ...)
-- injected as globals, resolving relative string requires like Roblox does.
-- Test-only infrastructure: modules that need live services (TweenService,
-- RunService) are not loadable here by design.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local ROBLOX_GLOBALS = {
	"Instance",
	"Vector3",
	"CFrame",
	"Color3",
	"Enum",
	"UDim",
	"UDim2",
	"NumberRange",
	"NumberSequence",
	"ColorSequence",
	"NumberSequenceKeypoint",
}

local cache: { [string]: any } = {}

local function directoryOf(path: string): string
	return string.match(path, "^(.*)/[^/]*$") or "."
end

local function normalize(path: string): string
	local parts = {}
	for segment in string.gmatch(path, "[^/]+") do
		if segment == ".." and #parts > 0 and parts[#parts] ~= ".." then
			table.remove(parts)
		elseif segment ~= "." then
			table.insert(parts, segment)
		end
	end
	return table.concat(parts, "/")
end

local load: (path: string) -> any

load = function(path: string): any
	local resolved = normalize(path)
	if not string.match(resolved, "%.luau$") then
		resolved ..= ".luau"
	end
	if cache[resolved] ~= nil then
		return cache[resolved]
	end
	local environment: { [string]: any } = {}
	for _, name in ROBLOX_GLOBALS do
		environment[name] = (roblox :: any)[name]
	end
	environment.require = function(request: string)
		return load(directoryOf(resolved) .. "/" .. request)
	end
	local chunk = luau.load(fs.readFile(resolved), {
		debugName = resolved,
		environment = environment,
	})
	local result = chunk()
	cache[resolved] = result
	return result
end

return { load = load }
