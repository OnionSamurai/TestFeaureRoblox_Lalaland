--[[

	Card hand: ScreenGui + React root (grid hand, hover spring, deck stack decoration).



	Battle-only: do not call start() from generic client init. Invoke when a battle

	session begins; destroy the ScreenGui (or unmount) when battle ends. See

	Devlog/Feature/CoreLog/Card-Summon-Battle-Core.md §0.



	Battle test: server drives hand via BattleStateUpdated; CardHand.start fires

	BattleEnterTest and subscribes to snapshots (Keypoint v1).

]]



local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")



local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))



local cardHandFolder = script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand")

local HandApp = require(cardHandFolder:WaitForChild("HandApp"))

local HandSessionStore = require(cardHandFolder:WaitForChild("HandSessionStore"))



local SCREEN_GUI_NAME = "CardHand"



local function start()

	local localPlayer = Players.LocalPlayer

	local playerGui = localPlayer:WaitForChild("PlayerGui")



	if playerGui:FindFirstChild(SCREEN_GUI_NAME) then

		return

	end



	HandSessionStore.resetBattle()



	local battleStateUpdated = ReplicatedStorage:WaitForChild("BattleStateUpdated") :: RemoteEvent

	local battleEnterTest = ReplicatedStorage:WaitForChild("BattleEnterTest") :: RemoteEvent

	local screenGui = Instance.new("ScreenGui")

	screenGui.Name = SCREEN_GUI_NAME

	screenGui.ResetOnSpawn = false

	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	screenGui.IgnoreGuiInset = false

	screenGui.Parent = playerGui



	local root = ReactRoblox.createRoot(screenGui)

	root:render(React.createElement(HandApp))



	local janitor = Janitor.new()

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

	janitor:LinkToInstance(screenGui)



	battleEnterTest:FireServer()

end



local function stop()

	local exitRemote = ReplicatedStorage:FindFirstChild("BattleExitTest")

	if exitRemote and exitRemote:IsA("RemoteEvent") then

		(exitRemote :: RemoteEvent):FireServer()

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

	HandSessionStore.resetBattle()

end



return {

	start = start,

	stop = stop,

}


