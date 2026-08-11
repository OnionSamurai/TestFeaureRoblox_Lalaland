--[[
	Weapon set test (CLIENT) → StarterPlayerScripts

	Keys:
	  L           → equip + Set1 (attach only if no Special)
	  1-9         → Set1..Set9
	  0  -  =     → Set10, Set11, Set12
	  F1-F12      → Set13..Set24
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponSpecialContract = require(Shared.equipment.WeaponSpecialContract)

local REMOTE_NAME = "LHandSwordTest"
local LOG_PREFIX = "[WeaponTest Client]"

local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME, 10)
if not remote then
	warn(LOG_PREFIX, "Missing server script in ServerScriptService")
	return
end

local KEY_TO_SET: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.Zero] = 10,
	[Enum.KeyCode.Minus] = 11,
	[Enum.KeyCode.Equals] = 12,
	[Enum.KeyCode.F1] = 13,
	[Enum.KeyCode.F2] = 14,
	[Enum.KeyCode.F3] = 15,
	[Enum.KeyCode.F4] = 16,
	[Enum.KeyCode.F5] = 17,
	[Enum.KeyCode.F6] = 18,
	[Enum.KeyCode.F7] = 19,
	[Enum.KeyCode.F8] = 20,
	[Enum.KeyCode.F9] = 21,
	[Enum.KeyCode.F10] = 22,
	[Enum.KeyCode.F11] = 23,
	[Enum.KeyCode.F12] = 24,
}

local function requestSet(setIndex: number)
	remote:FireServer(setIndex)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.L then
		requestSet(1)
		return
	end

	local setIndex = KEY_TO_SET[input.KeyCode]
	if setIndex then
		requestSet(setIndex)
	end
end)

print(
	LOG_PREFIX,
	"L=Set1 | 1-9,0,-,= → Set1-12 | F1-F12 → Set13-",
	WeaponSpecialContract.MAX_SET_INDEX
)
