--!strict
-- Runtime-only Legendary idle animation (Roblox, not Lune). Animates the one
-- isolated part tagged by Primitives, never the model's placement transform.
-- The tween is cancelled when the model is destroyed, so nothing leaks.

local TweenService = game:GetService("TweenService")

local GameConfig = require("../GameConfig")
local Primitives = require("./Primitives")

local RarityVfx = {}

function RarityVfx.startIdle(model: Model): number
	local visual = GameConfig.visual
	local started = 0
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute(Primitives.ATTR_IDLE_PART) == true then
			local part = descendant :: BasePart
			local info = TweenInfo.new(
				1 / (2 * visual.legendaryIdleHzMax),
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.InOut,
				-1,
				true
			)
			local tween = TweenService:Create(part, info, {
				CFrame = part.CFrame + Vector3.new(0, visual.legendaryIdleAmplitudeStudsMax, 0),
			})
			tween:Play()
			model.Destroying:Once(function()
				tween:Cancel()
			end)
			started += 1
		end
	end
	return started
end

-- Cycles the hue of every RGB-tagged part under `root` from ONE central loop
-- at GameConfig.visual.rgbUpdateHz (docs/04 §5: no per-instance Heartbeat).
-- Stops when `root` is destroyed or the returned function is called.
function RarityVfx.startRgbCycle(root: Instance): () -> ()
	local visual = GameConfig.visual
	local entries: { { part: BasePart, phase: number } } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute(Primitives.ATTR_RGB) == true then
			local phase = descendant:GetAttribute(Primitives.ATTR_RGB_PHASE)
			table.insert(entries, { part = descendant, phase = if type(phase) == "number" then phase else 0 })
		end
	end
	local running = #entries > 0
	local function stop()
		running = false
	end
	if not running then
		return stop
	end
	root.Destroying:Once(stop)
	task.spawn(function()
		local interval = 1 / visual.rgbUpdateHz
		while running and root.Parent ~= nil do
			local cycle = os.clock() * visual.rgbCycleHz
			for _, entry in entries do
				entry.part.Color = Color3.fromHSV((cycle + entry.phase) % 1, visual.rgbSaturation, visual.rgbValue)
			end
			task.wait(interval)
		end
	end)
	return stop
end

return table.freeze(RarityVfx)
