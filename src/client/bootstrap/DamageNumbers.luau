--[[
	V1 debug: press X to spawn a batch of rising/fading damage numbers on the local character.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local function resolveDamageNumbersModule(): any?
	local clientRoot = script.Parent.Parent
	local damageNumbersNode = clientRoot:FindFirstChild("DamageNumbers")
	if not damageNumbersNode then
		damageNumbersNode = clientRoot:WaitForChild("DamageNumbers", 5)
	end
	if not damageNumbersNode then
		warn("[DamageNumbersBootstrap] Missing Client.DamageNumbers folder")
		return nil
	end

	-- Runtime can be either:
	-- 1) ModuleScript `Client.DamageNumbers` (Rojo init style), or
	-- 2) Folder `Client.DamageNumbers` with child ModuleScript `init`.
	if damageNumbersNode:IsA("ModuleScript") then
		return require(damageNumbersNode)
	end

	local initModule = damageNumbersNode:FindFirstChild("init")
	if not initModule then
		initModule = damageNumbersNode:FindFirstChild("Init")
	end
	if not initModule then
		initModule = damageNumbersNode:WaitForChild("init", 3)
	end
	if not initModule then
		initModule = damageNumbersNode:FindFirstChildWhichIsA("ModuleScript")
	end
	if not initModule then
		warn("[DamageNumbersBootstrap] No ModuleScript found under Client.DamageNumbers")
		return nil
	end

	return require(initModule)
end

local DamageNumbers = resolveDamageNumbersModule()

local localPlayer = Players.LocalPlayer
local KEY = Enum.KeyCode.X
local NUMBERS_PER_PRESS = 3

local function onCharacterAdded(character: Model)
	local rootPart = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not rootPart then
		return
	end

	local janitor = Janitor.new()
	janitor:LinkToInstance(character)

	local conn = UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard or input.KeyCode ~= KEY then
			return
		end
		if localPlayer.Character ~= character or not rootPart.Parent then
			return
		end
		local values = table.create(NUMBERS_PER_PRESS)
		local rng = Random.new()
		for i = 1, NUMBERS_PER_PRESS do
			values[i] = tostring(rng:NextInteger(10, 999))
		end
		if DamageNumbers and DamageNumbers.spawnRow then
			DamageNumbers.spawnRow(rootPart, values, "NormalDamage", nil, janitor)
		end
	end)
	janitor:Add(conn, "Disconnect")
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
