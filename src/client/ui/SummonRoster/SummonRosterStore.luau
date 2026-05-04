--[[
	Read-only summon roster snapshot: owned ids, belt, active. Server-authored.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type OwnedEntry = {
	id: string,
	label: string,
	worldVisualAsset: string?,
}

export type BeltSlot = {
	slotIndex: number,
	summonDefId: string,
	label: string,
}

export type SummonRosterSnapshot = {
	ownedSummonIds: { string },
	ownedEntries: { OwnedEntry },
	summonLoadoutIds: { string },
	summonHpCurrentByDefId: { [string]: number },
	beltSlots: { BeltSlot },
	activeSummonId: string,
	activeSummonLabel: string,
	devBypassOwnership: boolean,
}

local subs: { (SummonRosterSnapshot) -> () } = {}

local state: SummonRosterSnapshot = {
	ownedSummonIds = {},
	ownedEntries = {},
	summonLoadoutIds = {},
	summonHpCurrentByDefId = {},
	beltSlots = {},
	activeSummonId = "",
	activeSummonLabel = "",
	devBypassOwnership = false,
}

local function notify()
	for _, fn in ipairs(subs) do
		fn(state)
	end
end

local function coerceOwnedEntries(raw: any): { OwnedEntry }
	local out: { OwnedEntry } = {}
	if type(raw) ~= "table" then
		return out
	end
	for _, row in ipairs(raw :: { any }) do
		if type(row) ~= "table" then
			continue
		end
		local id = row.id
		local label = row.label
		if type(id) ~= "string" or id == "" or type(label) ~= "string" then
			continue
		end
		local wav = row.worldVisualAsset
		table.insert(out, {
			id = id,
			label = label,
			worldVisualAsset = if typeof(wav) == "string" and wav ~= "" then wav else nil,
		})
	end
	return out
end

local function coerceBeltSlots(raw: any): { BeltSlot }
	local out: { BeltSlot } = {}
	if type(raw) ~= "table" then
		return out
	end
	for _, row in ipairs(raw :: { any }) do
		if type(row) ~= "table" then
			continue
		end
		local idx = row.slotIndex
		local summonDefId = row.summonDefId
		local label = row.label
		if typeof(idx) ~= "number" or type(summonDefId) ~= "string" or type(label) ~= "string" then
			continue
		end
		table.insert(out, {
			slotIndex = math.floor(idx),
			summonDefId = summonDefId,
			label = label,
		})
	end
	table.sort(out, function(a, b)
		return a.slotIndex < b.slotIndex
	end)
	return out
end

local function coerceStrArray(raw: any): { string }
	local out: { string } = {}
	if type(raw) ~= "table" then
		return out
	end
	for _, id in ipairs(raw :: { any }) do
		if type(id) == "string" and id ~= "" then
			table.insert(out, id)
		end
	end
	return out
end

local function coerceSummonHpMap(raw: any): { [string]: number }
	local out: { [string]: number } = {}
	if type(raw) ~= "table" then
		return out
	end
	for k, v in raw :: { [string]: any } do
		if type(k) == "string" and k ~= "" and type(v) == "number" then
			out[k] = math.max(0, math.floor(v))
		end
	end
	return out
end

local function applyPayload(payload: any)
	if typeof(payload) ~= "table" then
		return
	end

	state = {
		ownedSummonIds = coerceStrArray(payload.ownedSummonIds),
		ownedEntries = coerceOwnedEntries(payload.ownedEntries),
		summonLoadoutIds = coerceStrArray(payload.summonLoadoutIds),
		summonHpCurrentByDefId = coerceSummonHpMap(payload.summonHpCurrentByDefId),
		beltSlots = coerceBeltSlots(payload.beltSlots),
		activeSummonId = if type(payload.activeSummonId) == "string" then payload.activeSummonId else "",
		activeSummonLabel = if type(payload.activeSummonLabel) == "string" then payload.activeSummonLabel else "",
		devBypassOwnership = payload.devBypassOwnership == true,
	}
	notify()
end

local started = false

local function start()
	if started then
		return
	end
	started = true

	local updated = ReplicatedStorage:WaitForChild("SummonRosterStateUpdated", 15) :: RemoteEvent
	if not updated then
		return
	end
	updated.OnClientEvent:Connect(function(payload)
		applyPayload(payload)
	end)

	local getState = ReplicatedStorage:WaitForChild("GetSummonRosterState", 15) :: RemoteFunction?
	if getState then
		task.spawn(function()
			local ok, res = pcall(function()
				return getState:InvokeServer()
			end)
			if ok then
				applyPayload(res)
			end
		end)
	end
end

local function subscribe(fn: (SummonRosterSnapshot) -> ()): () -> ()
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

local function get(): SummonRosterSnapshot
	return state
end

return {
	start = start,
	subscribe = subscribe,
	get = get,
}
