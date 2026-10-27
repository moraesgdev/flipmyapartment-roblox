--!strict
-- Loads src modules under Lune with Roblox datatypes (Instance, Vector3, ...)
-- injected as globals. Resolves both require styles used in src:
--   * relative string requires ("./X", "../X"), as in src/shared;
--   * Instance requires through a small virtual DataModel mirroring
--     default.project.json: game:GetService("ReplicatedStorage").Shared ->
--     src/shared, game:GetService("ServerScriptService").GameServer -> src/server,
--     plus script / script.Parent / :WaitForChild / :FindFirstChild.
-- Test-only infrastructure: any other service (Players, TweenService, ...)
-- errors on purpose, so tests catch modules that touch live Roblox state.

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

-- Mirrors default.project.json.
local SERVICE_ROOTS: { [string]: { [string]: string } } = {
	ReplicatedStorage = { Shared = "src/shared" },
	ServerScriptService = { GameServer = "src/server" },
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

-- Virtual instance: a directory (Folder) or a module file (ModuleScript).
type Node = { __path: string, __isFile: boolean }

local nodeMeta = {}
local function newNode(path: string, isFile: boolean): any
	return setmetatable({ __path = path, __isFile = isFile }, nodeMeta)
end

local function childOf(node: Node, name: string): any
	if node.__isFile then
		return nil
	end
	local base = node.__path .. "/" .. name
	if fs.isFile(base .. ".luau") then
		return newNode(base .. ".luau", true)
	elseif fs.isDir(base) then
		return newNode(base, false)
	end
	return nil
end

nodeMeta.__index = function(node: Node, key: string): any
	if key == "Parent" then
		return newNode(directoryOf(node.__path), false)
	elseif key == "Name" then
		return (string.gsub(string.match(node.__path, "[^/]+$") or node.__path, "%.luau$", ""))
	elseif key == "WaitForChild" or key == "FindFirstChild" then
		return function(self: Node, name: string)
			local child = childOf(self, name)
			if child == nil and key == "WaitForChild" then
				error(`RobloxLoader: {self.__path} has no child "{name}"`, 2)
			end
			return child
		end
	end
	local child = childOf(node, key)
	if child == nil then
		error(`RobloxLoader: {key} is not a valid member of {node.__path}`, 2)
	end
	return child
end

local function serviceNode(name: string): any
	local roots = SERVICE_ROOTS[name]
	if roots == nil then
		error(`RobloxLoader: service {name} is not available in Lune tests`, 3)
	end
	local service = {}
	for childName, path in roots do
		service[childName] = newNode(path, false)
	end
	function service.WaitForChild(_self: any, childName: string)
		return service[childName] or error(`RobloxLoader: {name} has no child "{childName}"`)
	end
	service.FindFirstChild = function(_self: any, childName: string)
		return service[childName]
	end
	return service
end

local fakeGame = {
	GetService = function(_self: any, name: string)
		return serviceNode(name)
	end,
}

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
	environment.game = fakeGame
	environment.script = newNode(resolved, true)
	environment.require = function(request: any)
		if type(request) == "string" then
			return load(directoryOf(resolved) .. "/" .. request)
		elseif type(request) == "table" and getmetatable(request) == nodeMeta and request.__isFile then
			return load(request.__path)
		end
		error(`RobloxLoader: unsupported require target in {resolved}`, 2)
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
