--[[
	Server inventory service (profile-backed).
	- GetInventory: RemoteFunction -> returns ItemStash (map itemId -> count) + Experience/Coins snapshot
	- InventoryUpdated: RemoteEvent -> pushed when stash changes (monster drops, etc.)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local INVENTORY_UPDATED_NAME = "InventoryUpdated"
local GET_INVENTORY_NAME = "GetInventory"

local ProfilesRef: { [Player]: any }? = nil

local function safeCloneStash(stash: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(stash) ~= "table" then
		return out
	end
	for k, v in pairs(stash) do
		if type(k) == "string" and type(v) == "number" then
			out[k] = math.max(0, math.floor(v))
		end
	end
	return out
end

local function fireInventory(player: Player, profile: any)
	local ev = ReplicatedStorage:FindFirstChild(INVENTORY_UPDATED_NAME)
	if not (ev and ev:IsA("RemoteEvent")) then
		return
	end
	local data = profile.Data
	ev:FireClient(player, {
		coins = data.Coins or 0,
		experience = data.Experience or 0,
		itemStash = safeCloneStash(data.ItemStash),
	})
end

local Inventory = {}

function Inventory.start(Profiles: { [Player]: any })
	ProfilesRef = Profiles

	local rf = ReplicatedStorage:FindFirstChild(GET_INVENTORY_NAME)
	if rf and rf:IsA("RemoteFunction") then
		rf.OnServerInvoke = function(player: Player)
			local P = ProfilesRef
			local profile = if P then P[player] else nil
			if not profile then
				return nil
			end
			local data = profile.Data
			return {
				coins = data.Coins or 0,
				experience = data.Experience or 0,
				itemStash = safeCloneStash(data.ItemStash),
			}
		end
	end
end

function Inventory.onProfileLoaded(player: Player, profile: any)
	fireInventory(player, profile)
end

function Inventory.push(player: Player, profile: any)
	fireInventory(player, profile)
end

return Inventory

