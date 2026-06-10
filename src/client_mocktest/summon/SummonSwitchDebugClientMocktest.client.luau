--!strict
--[[
	MOCKTEST (temporary): Tiny client listener for `BattleDebugEvent` switch traces.

	Goal:
	- Confirm switch request/result correlation on client quickly (requestId/sessionId/switchSeq).
	- Keep logs structured via central `DebugLog` instead of ad-hoc print spam.

	Disable:
	- Workspace `Mocktest_SummonSwitchDebugClient` = false (see `MocktestPolicy`).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.SummonSwitchDebugClient) then
	return
end

local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))
local Log = DebugLog.scope("SummonSwitchDebugClient")
local battleDebugEvent = ReplicatedStorage:FindFirstChild("BattleDebugEvent")
if not battleDebugEvent or not battleDebugEvent:IsA("RemoteEvent") then
	Log:warn("battleDebugEventMissing", "BattleDebugEvent remote missing; switch debug listener idle")
	return
end

battleDebugEvent.OnClientEvent:Connect(function(eventName: any, payload: any)
	if typeof(eventName) ~= "string" then
		return
	end
	if eventName ~= "summon_switch_applied" and eventName ~= "summon_switch_rejected" then
		return
	end
	local ctx: { [string]: any } = {
		eventName = eventName,
	}
	if type(payload) == "table" then
		ctx.sessionId = payload.sessionId
		ctx.requestId = payload.requestId
		ctx.switchSeq = payload.switchSeq
		ctx.targetSummonEntityId = payload.targetSummonEntityId
		ctx.activeSummonEntityId = payload.activeSummonEntityId
		ctx.fromSummonEntityId = payload.fromSummonEntityId
		ctx.toSummonEntityId = payload.toSummonEntityId
		ctx.activeSummonDefId = payload.activeSummonDefId
		ctx.energyAfterSwitch = payload.energyAfterSwitch
		ctx.reason = payload.reason
	end
	Log:debug("battleSwitchDebugEvent", "Received battle summon switch debug payload", ctx)
end)

Log:debug("battleSwitchDebugListenerReady", "Summon switch debug listener active")
