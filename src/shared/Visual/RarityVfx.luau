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

return table.freeze(RarityVfx)
