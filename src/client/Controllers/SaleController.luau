--!strict
-- SELL/UNLIST button, buyer NPC bubbles and the deal card (docs/06 §5).
-- Presentation only: the server owns listing, offers, budgets and the sale.
-- The offer is negotiated with the buyer NPC once it has walked in: the card
-- opens on arrival, and a ProximityPrompt on the NPC reopens it if closed.
-- Counter buttons propose +10/+20/+30% capped by maxCounterRatio; the hidden
-- budget can still refuse them (INVALID_AMOUNT, no patience spent).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local App = script.Parent.Parent:WaitForChild("App")
local UI = script.Parent.Parent:WaitForChild("UI")
local ClientNet = require(App:WaitForChild("ClientNet"))
local ClientState = require(App:WaitForChild("ClientState"))
local Strings = require(UI:WaitForChild("Strings"))
local Theme = require(UI:WaitForChild("Theme"))
local Toast = require(UI:WaitForChild("Toast"))

local COUNTER_PERCENTS = { 10, 20, 30 }
local BUYERS_FOLDER = "Buyers"

export type SaleDeps = {
	state: ClientState.ClientState,
	net: ClientNet.ClientNet,
	toast: Toast.Toast,
	sellButton: TextButton,
	root: Instance,
}

local SaleController = {}

-- Name tag + speech bubble above a buyer NPC, driven by its attributes.
local function decorate(model: Model)
	local head = model:WaitForChild("Head", 10)
	if head == nil or not head:IsA("BasePart") then
		return
	end
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "BuyerTag"
	billboard.Size = UDim2.fromOffset(220, 110)
	billboard.StudsOffset = Vector3.new(0, 3.2, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 140
	billboard.Adornee = head
	local nameLabel = Theme.label(
		"Name",
		billboard,
		tostring(model:GetAttribute("npcName") or ""),
		Theme.FONT_TITLE,
		Theme.TEXT,
		UDim2.new(1, 0, 0, 26),
		UDim2.new(0, 0, 1, -26)
	)
	nameLabel.TextStrokeTransparency = 0.3
	local bubble = Theme.panel("Bubble", billboard)
	bubble.AnchorPoint = Vector2.new(0.5, 1)
	bubble.Position = UDim2.new(0.5, 0, 1, -30)
	bubble.BackgroundColor3 = Color3.new(1, 1, 1)
	bubble.BackgroundTransparency = 0
	local bubbleText = Theme.label(
		"Text",
		bubble,
		"",
		Theme.FONT_TITLE,
		Color3.fromRGB(20, 20, 30),
		UDim2.new(1, -12, 1, -8),
		UDim2.fromOffset(6, 4)
	)
	bubbleText.TextScaled = true
	billboard.Parent = model

	local function say()
		local text = tostring(model:GetAttribute("say") or "")
		bubbleText.Text = text
		bubble.Visible = text ~= ""
		bubble.Size = UDim2.fromOffset(40, 30)
		TweenService:Create(
			bubble,
			TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(math.clamp(utf8.len(text) or #text, 3, 12) * 18, 56) }
		):Play()
	end
	model:GetAttributeChangedSignal("say"):Connect(say)
	model:GetAttributeChangedSignal("npcName"):Connect(function()
		nameLabel.Text = tostring(model:GetAttribute("npcName") or "")
	end)
	say()
end

function SaleController.start(deps: SaleDeps)
	local localUserId = Players.LocalPlayer.UserId

	-- Deal card ----------------------------------------------------------------
	local card = Theme.panel("Deal", deps.root)
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -120)
	card.Size = UDim2.fromOffset(420, 196)
	card.Visible = false
	card.ZIndex = 20
	local stroke = card:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Thickness = 3
	stroke.Transparency = 0
	stroke.Color = Color3.new(1, 1, 1)
	local rainbow = Theme.rainbow(stroke)

	local function text(name: string, font: Enum.Font, color: Color3, y: number, height: number): TextLabel
		local label = Theme.label(name, card, "", font, color, UDim2.new(1, -28, 0, height), UDim2.fromOffset(14, y))
		label.ZIndex = 21
		return label
	end
	local nameLabel = text("Buyer", Theme.FONT_TITLE, Theme.TEXT, 10, 24)
	local amountLabel = text("Amount", Theme.FONT_TITLE, Theme.MONEY, 34, 46)
	local timerTrack = Instance.new("Frame")
	timerTrack.Name = "Timer"
	timerTrack.BackgroundColor3 = Theme.PANEL_LIGHT
	timerTrack.BorderSizePixel = 0
	timerTrack.Position = UDim2.fromOffset(14, 84)
	timerTrack.Size = UDim2.new(1, -28, 0, 6)
	timerTrack.ZIndex = 21
	Theme.corner(timerTrack, 3)
	timerTrack.Parent = card
	local timerFill = Instance.new("Frame")
	timerFill.BorderSizePixel = 0
	timerFill.BackgroundColor3 = Theme.MONEY
	timerFill.Size = UDim2.fromScale(1, 1)
	timerFill.ZIndex = 22
	Theme.corner(timerFill, 3)
	timerFill.Parent = timerTrack

	local function button(name: string, label: string, x: number, y: number, width: number, color: Color3): TextButton
		local b = Theme.button(name, card, label, UDim2.fromOffset(width, Theme.TOUCH_TARGET))
		b.Position = UDim2.fromOffset(x, y)
		b.BackgroundColor3 = color
		b.ZIndex = 21
		return b
	end
	local counterButtons: { TextButton } = {}
	for index, percent in COUNTER_PERCENTS do
		counterButtons[index] = button(`Counter{percent}`, "", 14 + (index - 1) * 134, 96, 124, Theme.vivid(index + 1))
	end
	local acceptButton = button("Accept", Strings.ACCEPT, 14, 146, 192, Color3.fromRGB(30, 200, 90))
	local declineButton = button("Decline", Strings.DECLINE, 214, 146, 192, Theme.DANGER)

	local offerId: string? = nil
	local arrivesAt = 0
	local expiresAt = 0
	local window = 1
	local dismissed = false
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
		if offer == nil then
			offerId = nil
			return
		end
		if offer.offerId ~= offerId then
			offerId = offer.offerId
			dismissed = false
			arrivesAt = os.clock() + offer.arrivesIn
			expiresAt = os.clock() + offer.expiresIn
			window = math.max(1, expiresAt - arrivesAt)
		end
		nameLabel.Text = if offer.isMagnate then `👑 {Strings.MAGNATE}` else Strings.OFFER_TITLE
		amountLabel.Text = Strings.money(offer.amount)
		local cap = math.floor(offer.amount * offer.maxCounterRatio)
		for index, percent in COUNTER_PERCENTS do
			local amount = math.min(cap, math.floor(offer.amount * (1 + percent / 100)))
			counterAmounts[index] = amount
			counterButtons[index].Text = Strings.money(amount)
		end
	end

	deps.state.onChanged(render)
	render()

	-- Buyer NPCs: bubbles on everyone's buyers, a prompt on our own ---------
	local function ownPrompt(model: Model)
		local root = model:WaitForChild("HumanoidRootPart", 10)
		if root == nil or not root:IsA("BasePart") then
			return
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = Strings.NEGOTIATE
		prompt.ObjectText = tostring(model:GetAttribute("npcName") or "")
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt.HoldDuration = 0
		prompt.Parent = root
		prompt.Triggered:Connect(function()
			dismissed = false
		end)
	end
	local function onBuyer(child: Instance)
		if not child:IsA("Model") then
			return
		end
		task.spawn(decorate, child)
		if child:GetAttribute("ownerUserId") == localUserId then
			task.spawn(ownPrompt, child)
		end
	end
	task.spawn(function()
		local buyers = Workspace:WaitForChild(BUYERS_FOLDER)
		buyers.ChildAdded:Connect(onBuyer)
		for _, child in buyers:GetChildren() do
			onBuyer(child)
		end
	end)

	RunService.Heartbeat:Connect(function()
		card.Visible = current() ~= nil and offerId ~= nil and os.clock() >= arrivesAt and not dismissed
		if card.Visible then
			local left = math.max(0, expiresAt - os.clock())
			timerFill.Size = UDim2.fromScale(left / window, 1)
			rainbow.Rotation = (os.clock() * 120) % 360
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
			deps.toast.show(Strings.sold(ack.sale.amount), Theme.MONEY)
		elseif not ack.ok then
			deps.toast.show(Strings.result(ack.code))
		elseif ack.command == "COUNTER" then
			deps.toast.show(Strings.COUNTER_REJECTED)
		end
		render()
	end)
end

return table.freeze(SaleController)
