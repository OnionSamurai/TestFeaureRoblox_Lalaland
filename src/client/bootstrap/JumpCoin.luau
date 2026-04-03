--[[
	JumpCoin client: detects jumps via Humanoid.Jumping and fires JumpForCoins to server.
	Uses RemoteEvent for reliable delivery (avoids Humanoid state replication drops).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JUMP_FOR_COINS_NAME = "JumpForCoins"

local localPlayer = Players.LocalPlayer

local function onCharacterAdded(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	if not humanoid then
		return
	end

	local jumpForCoins = ReplicatedStorage:WaitForChild(JUMP_FOR_COINS_NAME, 5)
	if not jumpForCoins or not jumpForCoins:IsA("RemoteEvent") then
		warn("[JumpCoin] JumpForCoins remote not found")
		return
	end

	humanoid.Jumping:Connect(function(isJumping: boolean)
		if not isJumping then
			return
		end
		jumpForCoins:FireServer()
	end)
end

local function start()
	if localPlayer.Character then
		task.spawn(onCharacterAdded, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(onCharacterAdded)
end

return {
	start = start,
}
