--!strict
-- Client entrypoint: builds the HUD and connects it to the server. The client
-- is input + presentation only; every outcome comes from the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FurnitureCatalog = require(Shared:WaitForChild("FurnitureCatalog"))
local CustomerProfiles = require(Shared:WaitForChild("CustomerProfiles"))

local App = script.Parent:WaitForChild("App")
local UI = script.Parent:WaitForChild("UI")
local ClientNet = require(App:WaitForChild("ClientNet"))
local ClientState = require(App:WaitForChild("ClientState"))
local Controllers = script.Parent:WaitForChild("Controllers")
local CameraController = require(Controllers:WaitForChild("CameraController"))
local PlacementController = require(Controllers:WaitForChild("PlacementController"))
local RollController = require(Controllers:WaitForChild("RollController"))
local SaleController = require(Controllers:WaitForChild("SaleController"))
local UpgradeController = require(Controllers:WaitForChild("UpgradeController"))
local Hud = require(UI:WaitForChild("Hud"))
local InventoryPanel = require(UI:WaitForChild("InventoryPanel"))
local OddsPanel = require(UI:WaitForChild("OddsPanel"))
local RevealPanel = require(UI:WaitForChild("RevealPanel"))
local Toast = require(UI:WaitForChild("Toast"))

-- Layout is authored for 1280x720 and scaled to the device (mobile too).
local DESIGN_SIZE = Vector2.new(1280, 720)
local MIN_SCALE, MAX_SCALE = 0.55, 1.2

print(`[Client] Shared contracts loaded: {#FurnitureCatalog.list} furniture, {#CustomerProfiles.list} customers`)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local screen = Instance.new("ScreenGui")
screen.Name = "FlipHud"
screen.ResetOnSpawn = false
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screen.Parent = playerGui

local root = Instance.new("Frame")
root.Name = "Root"
root.BackgroundTransparency = 1
root.AnchorPoint = Vector2.new(0.5, 0.5)
root.Position = UDim2.fromScale(0.5, 0.5)
root.Parent = screen
local uiScale = Instance.new("UIScale")
uiScale.Parent = root

-- Root keeps the design aspect inside the screen; UIScale shrinks it on phones.
local function fitToScreen()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local viewport = camera.ViewportSize
	local scale = math.clamp(math.min(viewport.X / DESIGN_SIZE.X, viewport.Y / DESIGN_SIZE.Y), MIN_SCALE, MAX_SCALE)
	uiScale.Scale = scale
	root.Size = UDim2.fromOffset(viewport.X / scale, viewport.Y / scale)
end
fitToScreen()
if Workspace.CurrentCamera then
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitToScreen)
end

local state = ClientState.new()
local net = ClientNet.new(state)
local hud = Hud.new(root)
local inventory = InventoryPanel.new(root)
local toast = Toast.new(root)
RollController.start({
	state = state,
	hud = hud,
	inventory = inventory,
	odds = OddsPanel.new(root),
	reveal = RevealPanel.new(root),
	toast = toast,
	net = net,
})
PlacementController.start({ state = state, net = net, inventory = inventory, toast = toast, root = root })
CameraController.start(state, root, hud.roomButton)
SaleController.start({ state = state, net = net, toast = toast, sellButton = hud.sellButton, root = root })
UpgradeController.start({ state = state, net = net, toast = toast, button = hud.upgradesButton, root = root })
