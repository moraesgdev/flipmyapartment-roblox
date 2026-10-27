--!strict
-- Short, non-blocking message for authoritative errors (docs/06 §4).

local TweenService = game:GetService("TweenService")

local Theme = require(script.Parent:WaitForChild("Theme"))

export type Toast = {
	show: (text: string, color: Color3?) -> (),
}

local VISIBLE_SECONDS = 2.5

local Toast = {}

function Toast.new(root: Instance): Toast
	local frame = Theme.panel("Toast", root)
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, 88)
	frame.Size = UDim2.fromOffset(380, 40)
	frame.Visible = false
	frame.ZIndex = 30
	local label =
		Theme.label("Text", frame, "", Theme.FONT_BOLD, Theme.TEXT, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 9))
	label.ZIndex = 31
	local stroke = frame:FindFirstChildOfClass("UIStroke") :: UIStroke

	local token = 0
	local toast = {} :: Toast

	function toast.show(text, color)
		token += 1
		local current = token
		label.Text = text
		stroke.Color = color or Theme.WARNING
		stroke.Transparency = 0.2
		frame.Visible = true
		frame.BackgroundTransparency = 1
		TweenService:Create(frame, TweenInfo.new(0.15), { BackgroundTransparency = Theme.PANEL_TRANSPARENCY }):Play()
		task.delay(VISIBLE_SECONDS, function()
			if token == current then
				frame.Visible = false
			end
		end)
	end

	return toast
end

return table.freeze(Toast)
