--[[
	Lune test entry point for JumpCoin.
	Run with: lune run test

	Note: TestEZ uses script.Parent (Roblox Instance) internally, so full TestEZ
	runs in Roblox Studio via runTests.server.lua. This script runs a minimal
	assertion-based check for quick local feedback in Lune.
]]

local process = require("@lune/process")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

-- Project root: cwd when running "lune run test" from project root
local projectRoot = process.cwd

-- Load JumpCoin via fs.readFile + luau.load (Lune uses @lune/luau, not global load/loadfile)
local jumpCoinPath = projectRoot .. "/src/shared/JumpCoin/init.luau"
if not fs.isFile(jumpCoinPath) then
	print("Error: JumpCoin init not found at " .. jumpCoinPath)
	process.exit(1)
end
local content = fs.readFile(jumpCoinPath)
local chunk = luau.load(content, { debugName = "JumpCoin" })
local JumpCoin = chunk()

local passed = 0
local failed = 0

local function assertEqual(actual, expected, name)
	if actual == expected then
		passed += 1
		return true
	else
		failed += 1
		print(string.format("FAIL [%s]: expected %s, got %s", name, tostring(expected), tostring(actual)))
		return false
	end
end

local function assertThrows(fn, name)
	local ok, err = pcall(fn)
	if not ok then
		passed += 1
		return true
	else
		failed += 1
		print(string.format("FAIL [%s]: expected throw, but succeeded", name))
		return false
	end
end

-- Run JumpCoin tests
assertEqual(JumpCoin.BONUS, 50, "BONUS should be 50")

do
	local data = { Coins = 100 }
	local result = JumpCoin.addCoins(data, 50)
	assertEqual(result, 150, "addCoins result")
	assertEqual(data.Coins, 150, "addCoins mutates data")
end

assertThrows(function()
	local data = { Coins = 100 }
	JumpCoin.addCoins(data, 0)
end, "addCoins rejects amount <= 0")

assertEqual(JumpCoin.canGrantJumpReward(0, 1, 2), true, "canGrantJumpReward when cooldown passed")
assertEqual(JumpCoin.canGrantJumpReward(1, 1, 1.5), false, "canGrantJumpReward blocks within cooldown")

-- Report
if failed > 0 then
	print(string.format("\n%d passed, %d failed", passed, failed))
	process.exit(1)
else
	print(string.format("\nAll %d tests passed.", passed))
end
