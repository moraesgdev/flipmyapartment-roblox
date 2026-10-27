--!strict
-- Room camera (docs/06 §6): a bounded overhead orbit of the player's own
-- apartment for decorating. Q/E (or the on-screen arrows) turn it by 90°,
-- the wheel / pinch zooms within limits. Purely local presentation.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local App = script.Parent.Parent:WaitForChild("App")
local UI = script.Parent.Parent:WaitForChild("UI")
local ClientState = require(App:WaitForChild("ClientState"))
local Theme = require(UI:WaitForChild("Theme"))

local PITCH = math.rad(52)
local ZOOM_MIN, ZOOM_MAX = 0.45, 1.4
local ZOOM_STEP = 0.1
local TURN_SPEED = 8 -- smoothing rate toward the target yaw

export type CameraController = {
	isActive: () -> boolean,
	toggle: () -> (),
}

local CameraController = {}

function CameraController.start(
	state: ClientState.ClientState,
	root: Instance,
	toggleButton: TextButton
): CameraController
	local active = false
	local targetYaw, yaw = 0, 0
	local zoom = 1
	local connection: RBXScriptConnection? = nil

	-- On-screen turn arrows, visible only in room view (touch friendly).
	local arrows = Instance.new("Frame")
	arrows.Name = "RoomArrows"
	arrows.BackgroundTransparency = 1
	arrows.AnchorPoint = Vector2.new(1, 1)
	arrows.Position = UDim2.new(1, -16, 1, -120)
	arrows.Size = UDim2.fromOffset(2 * Theme.TOUCH_TARGET + 10, Theme.TOUCH_TARGET)
	arrows.Visible = false
	arrows.Parent = root
	local left = Theme.button("TurnLeft", arrows, "<", UDim2.fromOffset(Theme.TOUCH_TARGET, Theme.TOUCH_TARGET))
	local right = Theme.button("TurnRight", arrows, ">", UDim2.fromOffset(Theme.TOUCH_TARGET, Theme.TOUCH_TARGET))
	right.Position = UDim2.fromOffset(Theme.TOUCH_TARGET + 10, 0)

	local controller = {} :: CameraController

	local function roomFrame(): (Vector3?, number)
		local snapshot = state.snapshot
		if snapshot == nil or snapshot.apartment.plotIndex == 0 then
			return nil, 0
		end
		local apartment = snapshot.apartment
		local grid = GameConfig.placement.gridSizeStuds
		local width, depth = apartment.widthCells * grid, apartment.depthCells * grid
		local center = Vector3.new(apartment.originX + width / 2, apartment.originY, apartment.originZ + depth / 2)
		return center, math.max(width, depth)
	end

	local function stop()
		active = false
		arrows.Visible = false
		if connection then
			connection:Disconnect()
			connection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			camera.CameraType = Enum.CameraType.Custom
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				camera.CameraSubject = humanoid
			end
		end
	end

	local function startView()
		if roomFrame() == nil then
			return
		end
		active = true
		arrows.Visible = true
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		connection = RunService.RenderStepped:Connect(function(dt: number)
			local center, size = roomFrame()
			if center == nil then
				stop()
				return
			end
			yaw += (targetYaw - yaw) * math.min(1, dt * TURN_SPEED)
			local distance = size * zoom
			local offset =
				Vector3.new(math.sin(yaw) * math.cos(PITCH), math.sin(PITCH), math.cos(yaw) * math.cos(PITCH))
			camera.CFrame = CFrame.lookAt(center + offset * distance, center)
		end)
	end

	function controller.isActive()
		return active
	end

	function controller.toggle()
		if active then
			stop()
		else
			startView()
		end
	end

	local function turn(direction: number)
		if active then
			targetYaw += direction * math.pi / 2
		end
	end

	toggleButton.Activated:Connect(controller.toggle)
	left.Activated:Connect(function()
		turn(-1)
	end)
	right.Activated:Connect(function()
		turn(1)
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not active then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			turn(-1)
		elseif input.KeyCode == Enum.KeyCode.E then
			turn(1)
		end
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if active and not processed and input.UserInputType == Enum.UserInputType.MouseWheel then
			zoom = math.clamp(zoom - input.Position.Z * ZOOM_STEP, ZOOM_MIN, ZOOM_MAX)
		end
	end)
	UserInputService.TouchPinch:Connect(
		function(_positions: { Vector2 }, scale: number, _velocity: number, inputState: Enum.UserInputState)
			if active and inputState == Enum.UserInputState.Change then
				zoom = math.clamp(zoom / math.max(scale, 0.01) ^ 0.05, ZOOM_MIN, ZOOM_MAX)
			end
		end
	)

	return controller
end

return table.freeze(CameraController)
