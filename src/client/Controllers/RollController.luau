--!strict
-- Wires ROLL input to the server and renders authoritative results. The
-- button state is derived from the last server snapshot; the reveal shows
-- only what the server's ack returned.

local RunService = game:GetService("RunService")

local App = script.Parent.Parent:WaitForChild("App")
local UI = script.Parent.Parent:WaitForChild("UI")
local ClientNet = require(App:WaitForChild("ClientNet"))
local ClientState = require(App:WaitForChild("ClientState"))
local Hud = require(UI:WaitForChild("Hud"))
local InventoryPanel = require(UI:WaitForChild("InventoryPanel"))
local OddsPanel = require(UI:WaitForChild("OddsPanel"))
local RevealPanel = require(UI:WaitForChild("RevealPanel"))
local Strings = require(UI:WaitForChild("Strings"))
local Theme = require(UI:WaitForChild("Theme"))
local Toast = require(UI:WaitForChild("Toast"))

export type RollControllerDeps = {
	state: ClientState.ClientState,
	net: ClientNet.ClientNet,
	hud: Hud.Hud,
	inventory: InventoryPanel.InventoryPanel,
	odds: OddsPanel.OddsPanel,
	reveal: RevealPanel.RevealPanel,
	toast: Toast.Toast,
}

local RollController = {}

function RollController.start(deps: RollControllerDeps)
	local state, net, hud = deps.state, deps.net, deps.hud

	local function cooldownRemaining(): number
		return math.max(0, state.cooldownEndsAt - os.clock())
	end

	local function rollState(): Hud.RollState
		local snapshot = state.snapshot
		if snapshot == nil then
			return "LOADING"
		elseif net.isPending("ROLL") then
			return "PENDING"
		elseif cooldownRemaining() > 0 then
			return "COOLDOWN"
		elseif snapshot.coins < snapshot.rollCost then
			return "NO_FUNDS"
		elseif #snapshot.inventory >= snapshot.inventoryCap then
			return "FULL"
		end
		return "READY"
	end

	local lastKey = ""
	local function renderHud(force: boolean?)
		local current: Hud.RollState = rollState()
		local remaining = cooldownRemaining()
		local snapshot = state.snapshot
		local key = `{current}|{math.ceil(remaining * 10)}|{if snapshot then snapshot.revision else -1}`
		if force or key ~= lastKey then
			lastKey = key
			hud.render(snapshot, current, remaining)
		end
	end

	state.onChanged(function()
		local snapshot = state.snapshot
		deps.inventory.render(snapshot)
		if snapshot then
			deps.odds.render(snapshot.luckLevel)
		end
		renderHud(true)
	end)

	hud.rollButton.Activated:Connect(function()
		local current: Hud.RollState = rollState()
		if current == "READY" then
			if net.send("ROLL") then
				deps.reveal.showPending()
				renderHud(true)
			end
		elseif current == "NO_FUNDS" then
			deps.toast.show(Strings.result("INSUFFICIENT_FUNDS"))
		elseif current == "FULL" then
			deps.toast.show(Strings.result("INVENTORY_FULL"))
		end
	end)
	hud.oddsButton.Activated:Connect(deps.odds.toggle)
	hud.inventoryButton.Activated:Connect(deps.inventory.toggle)

	net.onAck(function(ack)
		if ack.command ~= "ROLL" then
			return
		end
		if ack.ok and ack.roll then
			deps.reveal.showResult(ack.roll)
		else
			deps.reveal.hide()
			deps.toast.show(Strings.result(ack.code), if ack.code == "SERVER_ERROR" then Theme.DANGER else nil)
		end
		renderHud(true)
	end)

	net.onTimeout(function(command)
		if command == "ROLL" then
			deps.reveal.hide()
			deps.toast.show(Strings.NO_RESPONSE, Theme.DANGER)
		end
	end)

	-- Cheap: re-renders only when the visible state or the 0.1s cooldown step changes.
	RunService.Heartbeat:Connect(function()
		renderHud(false)
	end)
	renderHud(true)
end

return table.freeze(RollController)
