--!strict
--[[
	Find tagged world instances by id attribute — shared VFX anchor lookup.
	Configure tags/attrs in **`VfxAnchorConfig`** for your game.
]]

local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent:WaitForChild("VfxAnchorConfig"))

local function readAttrChain(first: Instance?, name: string): string?
	local cur: Instance? = first
	while cur do
		local v = cur:GetAttribute(name)
		if typeof(v) == "string" and v ~= "" then
			return v
		end
		cur = cur.Parent
	end
	return nil
end

local function resolveHostFromTagged(inst: Instance): Instance?
	if inst:IsA("Model") then
		return inst
	end
	local model = inst:FindFirstAncestorOfClass("Model")
	if model then
		return model
	end
	if inst:IsA("BasePart") then
		return inst
	end
	return nil
end

local function collectTaggedHosts(tagName: string): { Instance }
	local seen: { [Instance]: boolean } = {}
	local out: { Instance } = {}
	for _, inst in CollectionService:GetTagged(tagName) do
		local host = resolveHostFromTagged(inst)
		if host and not seen[host] then
			seen[host] = true
			table.insert(out, host)
		end
	end
	return out
end

local function getAdorneeBasePart(host: Instance): BasePart?
	if host:IsA("BasePart") then
		return host
	end
	if host:IsA("Model") then
		local m = host :: Model
		local hrp = m:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			return hrp
		end
		local head = m:FindFirstChild("Head")
		if head and head:IsA("BasePart") then
			return head
		end
		if m.PrimaryPart then
			return m.PrimaryPart
		end
		for _, ch in m:GetChildren() do
			if ch:IsA("BasePart") then
				return ch
			end
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") then
				return d
			end
		end
	end
	return nil
end

local function getHitPartForHost(host: Instance, tagName: string, hitPartAttr: string): BasePart?
	local tagged: Instance? = nil
	for _, inst in CollectionService:GetTagged(tagName) do
		if resolveHostFromTagged(inst) == host then
			tagged = inst
			break
		end
	end
	if tagged then
		if tagged:IsA("BasePart") then
			return tagged
		end
		if tagged:IsA("Model") then
			local m = tagged :: Model
			local hitName = m:GetAttribute(hitPartAttr)
			if typeof(hitName) == "string" and hitName ~= "" then
				local ch = m:FindFirstChild(hitName)
				if ch and ch:IsA("BasePart") then
					return ch
				end
			end
			if m.PrimaryPart then
				return m.PrimaryPart
			end
		end
	end
	return getAdorneeBasePart(host)
end

local TaggedAnchorLookup = {}

function TaggedAnchorLookup.findHostByEntityId(entityId: string, scopeId: string?): Instance?
	if entityId == "" then
		return nil
	end
	local tagName = Config.EntityTag
	local idAttr = Config.EntityIdAttr
	local scopeAttr = Config.EntityScopeAttr
	for _, h in collectTaggedHosts(tagName) do
		local sid = readAttrChain(h, scopeAttr)
		if scopeId and scopeId ~= "" and sid and sid ~= scopeId then
			continue
		end
		local eid = readAttrChain(h, idAttr)
		if eid and eid == entityId then
			return h
		end
	end
	for _, inst in workspace:GetDescendants() do
		local host = resolveHostFromTagged(inst)
		if host and readAttrChain(host, idAttr) == entityId then
			local sid = readAttrChain(host, scopeAttr)
			if scopeId == nil or scopeId == "" or sid == nil or sid == scopeId then
				return host
			end
		end
	end
	return nil
end

function TaggedAnchorLookup.resolveEntityCFrame(entityId: string, scopeId: string?): CFrame?
	local host = TaggedAnchorLookup.findHostByEntityId(entityId, scopeId)
	if not host then
		return nil
	end
	local adornee = getHitPartForHost(host, Config.EntityTag, Config.EntityHitPartAttr)
	if adornee then
		return adornee.CFrame
	end
	return nil
end

return TaggedAnchorLookup
