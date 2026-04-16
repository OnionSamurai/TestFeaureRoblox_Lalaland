--[[
	Server: compute per-kill gold/exp/weighted items and persist to profile; notify client.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonsterLootRoll = require(Shared:WaitForChild("Battle"):WaitForChild("MonsterLootRoll"))
local CatalogIndex = require(script.Parent.Parent.Parent:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))

local Server = script.Parent.Parent.Parent
local Coin = require(Server:WaitForChild("bootstrap"):WaitForChild("Economy"):WaitForChild("Coin"))
local Inventory = require(Server:WaitForChild("bootstrap"):WaitForChild("Inventory"):WaitForChild("Inventory"))

local rng = Random.new()

local REMOTE_NAME = "MonsterRewardsEarned"
local DEBUG_PRINT = true

local function setLeaderstatExp(player: Player, exp: number)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	local v = ls:FindFirstChild("Exp")
	if v and v:IsA("IntValue") then
		v.Value = math.max(0, math.floor(exp))
	end
end

local function mergeStash(data: any, itemIds: { string })
	if type(data.ItemStash) ~= "table" then
		data.ItemStash = {}
	end
	local stash = data.ItemStash :: { [string]: number }
	for _, itemId in itemIds do
		stash[itemId] = (stash[itemId] or 0) + 1
	end
end

local function fireClient(player: Player, goldGained: number, expGained: number, items: { string })
	local ev = ReplicatedStorage:FindFirstChild(REMOTE_NAME)
	if ev and ev:IsA("RemoteEvent") then
		ev:FireClient(player, goldGained, expGained, items)
	end
end

local MonsterRewardGrant = {}

local function countItemIds(items: { string }): { [string]: number }
	local out: { [string]: number } = {}
	for _, id in ipairs(items) do
		out[id] = (out[id] or 0) + 1
	end
	return out
end

local function formatItemCounts(items: { string }): string
	if #items == 0 then
		return "(none)"
	end
	local counts = countItemIds(items)
	local parts: { string } = {}
	for id, n in pairs(counts) do
		table.insert(parts, ("%s x%d"):format(id, n))
	end
	table.sort(parts)
	return table.concat(parts, ", ")
end

function MonsterRewardGrant.computeKillRewards(
	monsterId: string,
	goldMul: number,
	expMul: number
): (number, number, { string })
	local def = CatalogIndex.MonsterDefs.get(monsterId)
	if not def then
		return 0, 0, {}
	end
	local baseGold = (def :: any).killRewardGold
	local baseExp = (def :: any).killRewardExp
	local g0 = if type(baseGold) == "number" then baseGold else 0
	local e0 = if type(baseExp) == "number" then baseExp else 0
	local gold = math.max(0, math.floor(g0 * goldMul + 0.5))
	local exp = math.max(0, math.floor(e0 * expMul + 0.5))
	local lootTable = (def :: any).lootTable :: { MonsterLootRoll.LootEntry }?
	local pickCount = (def :: any).lootPickCount
	-- Multiple independent rolls per kill (typical: 3–5). Keep configurable per monster.
	local n = if type(pickCount) == "number" and pickCount > 0 then math.floor(pickCount) else 3
	local items = if lootTable and #lootTable > 0 then MonsterLootRoll.rollItemIds(lootTable, n, rng) else {}
	return gold, exp, items
end

--- Mutates profile.Data (Coins, Experience, ItemStash). Fires coin + reward summary to client.
function MonsterRewardGrant.applyKill(
	player: Player,
	profile: any,
	monsterId: string,
	goldMul: number,
	expMul: number
)
	local gold, exp, items = MonsterRewardGrant.computeKillRewards(monsterId, goldMul, expMul)
	if gold <= 0 and exp <= 0 and #items == 0 then
		return
	end
	if DEBUG_PRINT then
		local rollCount = 0
		local def = CatalogIndex.MonsterDefs.get(monsterId)
		if def then
			local pc = (def :: any).lootPickCount
			rollCount = if type(pc) == "number" and pc > 0 then math.floor(pc) else 3
		end
		print(
			"[MonsterRewardGrant] kill rewards",
			player.Name,
			monsterId,
			("gold=%d exp=%d rolls=%d items=%s"):format(gold, exp, rollCount, formatItemCounts(items))
		)
	end

	local data = profile.Data
	if exp > 0 then
		local cur = data.Experience
		data.Experience = (if type(cur) == "number" then cur else 0) + exp
		setLeaderstatExp(player, data.Experience)
	end
	if #items > 0 then
		mergeStash(data, items)
	end
	if gold > 0 then
		Coin.addCoins(player, profile, gold)
	end
	Inventory.push(player, profile)
	fireClient(player, gold, exp, items)
end

return MonsterRewardGrant

