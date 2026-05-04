--[[
	Tag `monster` may be on a Model **or** on a lone BasePart (no Model parent).
	This module resolves a stable host Instance and a BasePart adornee for HUD / damage FX.

	**Hit / HUD boundary** follows the tagged instance:
	- Tag on a **BasePart** → only that part (drag ray + Billboard adornee).
	- Tag on a **Model** → `MonsterHitPart` (child name string attr) if set, else `PrimaryPart`,
	  else same fallback chain as `getAdorneeBasePart` (single part).
]]

local CollectionService = game:GetService("CollectionService")

--- Child `BasePart` name under a Model-tagged monster; optional.
local MONSTER_HIT_PART_ATTR = "MonsterHitPart"
export type MonsterPreviewLike = {
	monsterId: string,
	battleTargetId: string,
	battleSessionId: string?,
}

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
	--- SpritePart (etc.) under a Model: treat as that Model. Lone SpritePart cannot host BillboardGui.Adornee.
	if inst:IsA("SpritePart") then
		local m2 = inst:FindFirstAncestorOfClass("Model")
		if m2 then
			return m2
		end
		return nil
	end
	return nil
end

local function collectTaggedHosts(): { Instance }
	local seen: { [Instance]: boolean } = {}
	local out: { Instance } = {}
	for _, inst in CollectionService:GetTagged("monster") do
		local host = resolveHostFromTagged(inst)
		if host and not seen[host] then
			seen[host] = true
			table.insert(out, host)
		end
	end
	return out
end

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

local function readAttrChainVector3(first: Instance?, name: string): Vector3?
	local cur: Instance? = first
	while cur do
		local v = cur:GetAttribute(name)
		if typeof(v) == "Vector3" then
			return v
		end
		cur = cur.Parent
	end
	return nil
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

local function getPrimaryTaggedForHost(host: Instance): Instance?
	for _, inst in CollectionService:GetTagged("monster") do
		if resolveHostFromTagged(inst) == host then
			return inst
		end
	end
	return nil
end

local function expandModelToHitParts(m: Model): { BasePart }
	local hitName = m:GetAttribute(MONSTER_HIT_PART_ATTR)
	if typeof(hitName) == "string" and hitName ~= "" then
		local ch = m:FindFirstChild(hitName)
		if ch and ch:IsA("BasePart") then
			return { ch }
		end
	end
	if m.PrimaryPart then
		return { m.PrimaryPart }
	end
	local ad = getAdorneeBasePart(m)
	if ad then
		return { ad }
	end
	return {}
end

local function getHitPartsForTagged(tagged: Instance): { BasePart }
	if tagged:IsA("BasePart") then
		return { tagged }
	end
	if tagged:IsA("Model") then
		return expandModelToHitParts(tagged)
	end
	return {}
end

local function collectMonsterHitParts(): { BasePart }
	local seen: { [BasePart]: boolean } = {}
	local out: { BasePart } = {}
	for _, inst in CollectionService:GetTagged("monster") do
		for _, p in getHitPartsForTagged(inst) do
			if not seen[p] then
				seen[p] = true
				table.insert(out, p)
			end
		end
	end
	return out
end

local function getMonsterHudAdornee(host: Instance): BasePart?
	local tagged = getPrimaryTaggedForHost(host)
	if tagged then
		local parts = getHitPartsForTagged(tagged)
		if parts[1] then
			return parts[1]
		end
	end
	return getAdorneeBasePart(host)
end

--- Point for engage camera + character facing: after battle starts, use the live adornee (matches
--- world CFrame once replicated). Before / during pre-spawn stagger, use `MonsterSlotFinalPos`.
local function getMonsterLayoutWorldPosition(host: Instance?, battleSessionId: string?): Vector3?
	if not host then
		return nil
	end
	local ad = getMonsterHudAdornee(host)
	local sid = readAttrChain(host, "BattleSessionId")
	local inSession = typeof(battleSessionId) == "string"
		and battleSessionId ~= ""
		and sid == battleSessionId
	local slotFinal = readAttrChainVector3(host, "MonsterSlotFinalPos")
	if inSession then
		-- Server sets `MonsterSlotFinalPos` in the same step as engage-slot CFrame; it may replicate
		-- before the part moves on the client, so prefer it over a stale world position.
		if slotFinal then
			return slotFinal
		end
		if ad then
			return ad.Position
		end
		return nil
	end
	if slotFinal then
		return slotFinal
	end
	if ad then
		return ad.Position
	end
	return nil
end

local function findMatchingHost(mp: MonsterPreviewLike?): Instance?
	if not mp then
		return nil
	end
	local hosts = collectTaggedHosts()
	if #hosts == 0 then
		return nil
	end
	for _, h in hosts do
		local sid = readAttrChain(h, "BattleSessionId")
		if mp.battleSessionId and sid and sid ~= mp.battleSessionId then
			continue
		end
		local bt = readAttrChain(h, "BattleTargetId")
		if bt and bt == mp.battleTargetId then
			return h
		end
	end
	return nil
end

--- Fallback host lookup that does not require CollectionService `monster` tag.
--- Useful during death/despawn windows where tag is removed before visuals are fully gone.
local function findHostByBattleTargetIdAny(targetId: string, battleSessionId: string?): Instance?
	if targetId == "" then
		return nil
	end
	local taggedTry = findMatchingHost({
		monsterId = "",
		battleTargetId = targetId,
		battleSessionId = battleSessionId,
	})
	if taggedTry then
		return taggedTry
	end
	for _, inst in workspace:GetDescendants() do
		local host = resolveHostFromTagged(inst)
		if host and readAttrChain(host, "BattleTargetId") == targetId then
			local sid = readAttrChain(host, "BattleSessionId")
			if battleSessionId == nil or battleSessionId == "" or sid == nil or sid == battleSessionId then
				return host
			end
		end
	end
	return nil
end

--- Every tagged monster **host** whose attrs match the session (not only the first). Fallback: same as `findMatchingHost`.
local function collectSessionMonsterIncludeRoots(mp: MonsterPreviewLike?): { Instance }
	if not mp then
		return {}
	end
	local hosts = collectTaggedHosts()
	local seen: { [Instance]: boolean } = {}
	local out: { Instance } = {}
	local btMatches: { Instance } = {}
	for _, h in hosts do
		local sid = readAttrChain(h, "BattleSessionId")
		if mp.battleSessionId and sid and sid ~= mp.battleSessionId then
			continue
		end
		local bt = readAttrChain(h, "BattleTargetId")
		if bt and bt == mp.battleTargetId and not seen[h] then
			seen[h] = true
			table.insert(btMatches, h)
		end
	end
	if #btMatches > 0 then
		return btMatches
	end
	return {}
end

local function hostContainingPartAmong(part: BasePart, hosts: { Instance }): Instance?
	for _, h in hosts do
		if h:IsA("BasePart") and part == h then
			return h
		end
		if h:IsA("Model") and part:IsDescendantOf(h :: Model) then
			return h
		end
	end
	return nil
end

return {
	collectTaggedHosts = collectTaggedHosts,
	collectMonsterHitParts = collectMonsterHitParts,
	collectSessionMonsterIncludeRoots = collectSessionMonsterIncludeRoots,
	hostContainingPartAmong = hostContainingPartAmong,
	findMatchingHost = findMatchingHost,
	findHostByBattleTargetIdAny = findHostByBattleTargetIdAny,
	getAdorneeBasePart = getAdorneeBasePart,
	getMonsterHudAdornee = getMonsterHudAdornee,
	getMonsterLayoutWorldPosition = getMonsterLayoutWorldPosition,
}
