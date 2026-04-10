--[[
	Client inventory snapshot store for React UI.
	Server is source of truth via GetInventory + InventoryUpdated.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local localPlayer = Players.LocalPlayer

type InventorySnapshot = {
	coins: number,
	experience: number,
	itemStash: { [string]: number },
}

local subs: { (InventorySnapshot) -> () } = {}

local state: InventorySnapshot = {
	coins = 0,
	experience = 0,
	itemStash = {},
}

local function notify()
	for _, fn in ipairs(subs) do
		fn(state)
	end
end

local function applyPayload(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local stash0 = payload.itemStash
	local stash: { [string]: number } = {}
	if type(stash0) == "table" then
		for k, v in pairs(stash0) do
			if type(k) == "string" and type(v) == "number" then
				stash[k] = math.max(0, math.floor(v))
			end
		end
	end
	state = {
		coins = tonumber(payload.coins) or 0,
		experience = tonumber(payload.experience) or 0,
		itemStash = stash,
	}
	notify()
end

local started = false

local function start()
	if started then
		return
	end
	started = true

	local invUpdated = ReplicatedStorage:WaitForChild("InventoryUpdated") :: RemoteEvent
	invUpdated.OnClientEvent:Connect(function(payload)
		applyPayload(payload)
	end)

	local getInv = ReplicatedStorage:WaitForChild("GetInventory") :: RemoteFunction
	task.spawn(function()
		local ok, res = pcall(function()
			return getInv:InvokeServer()
		end)
		if ok then
			applyPayload(res)
		end
	end)
end

local function subscribe(fn: (InventorySnapshot) -> ()): () -> ()
	table.insert(subs, fn)
	fn(state)
	return function()
		for i, f in ipairs(subs) do
			if f == fn then
				table.remove(subs, i)
				break
			end
		end
	end
end

local function get(): InventorySnapshot
	return state
end

return {
	start = start,
	subscribe = subscribe,
	get = get,
}

