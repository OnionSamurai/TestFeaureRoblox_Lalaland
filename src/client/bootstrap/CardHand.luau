--[[

	Card hand: ScreenGui + React root (grid hand, hover spring, deck stack decoration).



	Battle-only: do not call start() from generic client init. Invoke when a battle

	session begins; destroy the ScreenGui (or unmount) when battle ends. See

	Devlog/Feature/CoreLog/Card-Summon-Battle-Core.md §0.



	Battle test: server drives hand via BattleStateUpdated; CardHand.start(optionalMonsterId)

	fires BattleEnterTest and subscribes to snapshots (Keypoint v1). Optional catalog id must

	be validated on the server (see BattleProfile / BattleNetwork).

]]



local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")



local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))



local cardHandFolder = script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand")

local HandApp = require(cardHandFolder:WaitForChild("HandApp"))

local HandSessionStore = require(cardHandFolder:WaitForChild("HandSessionStore"))
local SessionStoreContext = require(cardHandFolder:WaitForChild("SessionStoreContext"))

local MonsterWorldHud = require(cardHandFolder:WaitForChild("MonsterWorldHud"))

local BattleDamageVizClient = require(cardHandFolder:WaitForChild("BattleDamageVizClient"))
local BattleSkillVfxClient = require(cardHandFolder:WaitForChild("BattleSkillVfxClient"))



local SCREEN_GUI_NAME = "CardHand"
local activeJanitor: any = nil

local stop: (opts: { suppressServerExit: boolean? }?) -> ()

local function start(encounterMonsterId: string?, enterHint: { [string]: any }?)

	local localPlayer = Players.LocalPlayer

	local playerGui = localPlayer:WaitForChild("PlayerGui")

	do
		local prevMod = script.Parent:FindFirstChild("CardHandPreview")
		if prevMod and prevMod:IsA("ModuleScript") then
			local ok, m = pcall(function()
				return require(prevMod :: ModuleScript)
			end)
			if ok and type(m) == "table" and m.stop then
				m.stop()
			end
		end
	end

	local existingGui = playerGui:FindFirstChild(SCREEN_GUI_NAME)
	if existingGui then
		stop({ suppressServerExit = true })
	end

	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end

	HandSessionStore.resetBattle()



	local battleStateUpdated = ReplicatedStorage:WaitForChild("BattleStateUpdated") :: RemoteEvent

	local battleSessionEnded = ReplicatedStorage:WaitForChild("BattleSessionEnded") :: RemoteEvent

	local battleEnterTest = ReplicatedStorage:WaitForChild("BattleEnterTest") :: RemoteEvent

	local screenGui = Instance.new("ScreenGui")

	screenGui.Name = SCREEN_GUI_NAME

	screenGui.ResetOnSpawn = false

	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	screenGui.IgnoreGuiInset = false

	screenGui.Parent = playerGui



	local root = ReactRoblox.createRoot(screenGui)

	root:render(React.createElement(SessionStoreContext.Provider :: any, {
		value = HandSessionStore :: any,
	}, React.createElement(HandApp)))



	local janitor = Janitor.new()
	activeJanitor = janitor

	janitor:Add(function()

		root:unmount()

	end)

	janitor:Add(

		battleStateUpdated.OnClientEvent:Connect(function(payload)

			if typeof(payload) == "table" then

				HandSessionStore.applySnapshot(payload :: any)

			end

		end),

		"Disconnect"

	)
	janitor:Add(
		battleSessionEnded.OnClientEvent:Connect(function(_reason: any, endedSessionId: any)
			local currentSessionId = HandSessionStore.getBattleView().battleSessionId
			if typeof(endedSessionId) == "string" and endedSessionId ~= "" and currentSessionId ~= endedSessionId then
				return
			end
			task.defer(function()
				stop({
					suppressServerExit = true,
				})
			end)
		end),
		"Disconnect"
	)

	janitor:Add(function()

		MonsterWorldHud.stop()

		BattleDamageVizClient.stop()
		BattleSkillVfxClient.stop()

	end)

	janitor:LinkToInstance(screenGui)



	MonsterWorldHud.start()

	BattleDamageVizClient.start()
	BattleSkillVfxClient.start()

	if enterHint and typeof(enterHint.initialBattleSnapshot) == "table" then
		HandSessionStore.applySnapshot(enterHint.initialBattleSnapshot :: any)
	end

	local suppressBattleEnter = enterHint and enterHint.suppressBattleEnterTest == true
	if not suppressBattleEnter then
		if encounterMonsterId and encounterMonsterId ~= "" then
			battleEnterTest:FireServer(encounterMonsterId, enterHint)
		else
			battleEnterTest:FireServer(nil, enterHint)
		end
	end
end



stop = function(opts: { suppressServerExit: boolean? }?)

	MonsterWorldHud.stop()

	BattleDamageVizClient.stop()
	BattleSkillVfxClient.stop()

	if not (opts and opts.suppressServerExit == true) then
		local exitRemote = ReplicatedStorage:FindFirstChild("BattleExitTest")
		if exitRemote and exitRemote:IsA("RemoteEvent") then
			(exitRemote :: RemoteEvent):FireServer()
		end
	end



	local localPlayer = Players.LocalPlayer

	local playerGui = localPlayer:FindFirstChild("PlayerGui")

	if not playerGui then

		return

	end

	local gui = playerGui:FindFirstChild(SCREEN_GUI_NAME)

	if gui and gui:IsA("ScreenGui") then

		gui:Destroy()

	end

	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end

	HandSessionStore.resetBattle()

end



return {

	start = start,

	stop = stop,

}


