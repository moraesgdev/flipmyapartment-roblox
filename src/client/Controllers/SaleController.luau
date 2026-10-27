--!strict
-- SELL button and buyer offer panel (docs/06 §5). Presentation only: the
-- server owns listing, offers, budgets and the sale. Counter buttons propose
-- +10/+20/+30% capped by the offer's maxCounterRatio; the hidden budget can
-- still refuse them (INVALID_AMOUNT, no patience spent).

local RunService = game:GetService("RunService")

local App = script.Parent.Parent:WaitForChild("App")
local UI = script.Parent.Parent:WaitForChild("UI")
local ClientNet = require(App:WaitForChild("ClientNet"))
local ClientState = require(App:WaitForChild("ClientState"))
local Strings = require(UI:WaitForChild("Strings"))
local Theme = require(UI:WaitForChild("Theme"))
local Toast = require(UI:WaitForChild("Toast"))

local COUNTER_PERCENTS = { 10, 20, 30 }

export type SaleDeps = {
	state: ClientState.ClientState,
	net: ClientNet.ClientNet,
	toast: Toast.Toast,
	sellButton: TextButton,
	root: Instance,
}

local SaleController = {}

function SaleController.start(deps: SaleDeps)
	local panel = Theme.panel("Offer", deps.root)
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -16, 0.5, 0)
	panel.Size = UDim2.fromOffset(340, 300)
	panel.Visible = false
	panel.ZIndex = 20
	local stroke = panel:FindFirstChildOfClass("UIStroke") :: UIStroke

	local function text(name: string, font: Enum.Font, color: Color3, y: number, height: number): TextLabel
		local label = Theme.label(name, panel, "", font, color, UDim2.new(1, -28, 0, height), UDim2.fromOffset(14, y))
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextWrapped = true
		label.ZIndex = 21
		return label
	end
	local nameLabel = text("Buyer", Theme.FONT_TITLE, Theme.TEXT, 12, 26)
	local dialogueLabel = text("Dialogue", Theme.FONT_BODY, Theme.TEXT_MUTED, 42, 34)
	local amountLabel = text("Amount", Theme.FONT_TITLE, Theme.COIN, 80, 36)
	local breakdownLabel = text("Breakdown", Theme.FONT_BODY, Theme.TEXT_MUTED, 120, 18)
	local footerLabel = text("Footer", Theme.FONT_BOLD, Theme.TEXT_MUTED, 142, 18)

	local function button(name: string, label: string, x: number, y: number, width: number): TextButton
		local b = Theme.button(name, panel, label, UDim2.fromOffset(width, Theme.TOUCH_TARGET))
		b.Position = UDim2.fromOffset(x, y)
		b.ZIndex = 21
		return b
	end
	local counterButtons: { TextButton } = {}
	for index, percent in COUNTER_PERCENTS do
		counterButtons[index] = button(`Counter{percent}`, "", 14 + (index - 1) * 106, 172, 98)
	end
	local acceptButton = button("Accept", Strings.ACCEPT, 14, 234, 152)
	acceptButton.BackgroundColor3 = Color3.fromRGB(38, 160, 90)
	local declineButton = button("Decline", Strings.DECLINE, 174, 234, 152)
	declineButton.BackgroundColor3 = Theme.DANGER

	-- Local deadline for the countdown; the server enforces the real one.
	local offerId: string? = nil
	local expiresAt = 0
	local counterAmounts: { number } = {}

	local function current()
		local snapshot = deps.state.snapshot
		return snapshot and snapshot.offer
	end

	local function render()
		local snapshot = deps.state.snapshot
		local offer = snapshot and snapshot.offer
		local listed = snapshot ~= nil and snapshot.apartment.state ~= "EDITING"
		deps.sellButton.Text = if listed then Strings.UNLIST else Strings.SELL
		deps.sellButton.Visible = offer == nil
		panel.Visible = offer ~= nil
		if offer == nil then
			offerId = nil
			return
		end
		if offer.offerId ~= offerId then
			offerId = offer.offerId
			expiresAt = os.clock() + offer.expiresIn
		end
		nameLabel.Text = if offer.isMagnate then `{Strings.MAGNATE} - {offer.buyerName}` else offer.buyerName
		dialogueLabel.Text = offer.dialogue
		amountLabel.Text = Strings.formatNumber(offer.amount)
		breakdownLabel.Text = Strings.offerBreakdown(offer.preferredStyle, offer.affinity, offer.occupancyFactor)
		stroke.Color = if offer.isMagnate then Theme.COIN else Color3.new(1, 1, 1)
		stroke.Transparency = if offer.isMagnate then 0.1 else 0.88
		local cap = math.floor(offer.amount * offer.maxCounterRatio)
		for index, percent in COUNTER_PERCENTS do
			local amount = math.min(cap, math.floor(offer.amount * (1 + percent / 100)))
			counterAmounts[index] = amount
			counterButtons[index].Text = Strings.counter(percent, amount)
		end
	end

	deps.state.onChanged(render)
	render()

	RunService.Heartbeat:Connect(function()
		local offer = current()
		if offer and panel.Visible then
			footerLabel.Text = Strings.offerFooter(math.max(0, expiresAt - os.clock()), offer.patienceRemaining)
		end
	end)

	deps.sellButton.Activated:Connect(function()
		deps.net.send("LIST")
	end)
	acceptButton.Activated:Connect(function()
		local offer = current()
		if offer then
			local payload: { [string]: unknown } = { offerId = offer.offerId }
			deps.net.send("ACCEPT", payload)
		end
	end)
	declineButton.Activated:Connect(function()
		local offer = current()
		if offer then
			local payload: { [string]: unknown } = { offerId = offer.offerId }
			deps.net.send("DECLINE", payload)
		end
	end)
	for index, counterButton in counterButtons do
		counterButton.Activated:Connect(function()
			local offer = current()
			if offer then
				local payload: { [string]: unknown } = { offerId = offer.offerId, amount = counterAmounts[index] }
				deps.net.send("COUNTER", payload)
			end
		end)
	end

	deps.net.onAck(function(ack)
		if
			ack.command ~= "LIST"
			and ack.command ~= "ACCEPT"
			and ack.command ~= "COUNTER"
			and ack.command ~= "DECLINE"
		then
			return
		end
		if ack.sale then
			deps.toast.show(Strings.sold(ack.sale.amount, ack.sale.itemsSold), Theme.COIN)
		elseif not ack.ok then
			deps.toast.show(Strings.result(ack.code))
		elseif ack.command == "COUNTER" then
			deps.toast.show(Strings.COUNTER_REJECTED)
		end
		render()
	end)
end

return table.freeze(SaleController)
