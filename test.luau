--[[
	Lune test entry point.
	Run with: lune run test
]]

local process = require("@lune/process")
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local projectRoot = process.cwd
local lootPath = projectRoot .. "/src/shared/Battle/MonsterLootRoll.luau"
if not fs.isFile(lootPath) then
	print("Error: MonsterLootRoll not found at " .. lootPath)
	process.exit(1)
end
local content = fs.readFile(lootPath)
local chunk = luau.load(content, { debugName = "MonsterLootRoll" })
local MonsterLootRoll = chunk()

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

-- pickCount 0 never touches RNG
assertEqual(#MonsterLootRoll.rollItemIds({ { itemId = "x", weight = 1 } }, 0, nil), 0, "zero picks")

local mockRng = { t = 0.75 }
function mockRng:NextNumber(minV, maxV)
	return minV + (maxV - minV) * self.t
end

local entries = {
	{ itemId = "first", weight = 1 },
	{ itemId = "second", weight = 3 },
}
local picks = MonsterLootRoll.rollItemIds(entries, 1, mockRng)
assertEqual(#picks, 1, "one pick")
assertEqual(picks[1], "second", "roll lands in second weighted bucket at t=0.75")

if failed > 0 then
	print(string.format("\n%d passed, %d failed", passed, failed))
	process.exit(1)
else
	print(string.format("\nAll %d tests passed.", passed))
end
