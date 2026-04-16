local CollectionService = game:GetService("CollectionService")

local ReinforcementSelector = {}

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

local function resolveHostFromTagged(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		if inst.PrimaryPart then
			return inst.PrimaryPart
		end
		local p = inst:FindFirstChildWhichIsA("BasePart", true)
		if p then
			return p
		end
	end
	local m = inst:FindFirstAncestorOfClass("Model")
	if m and m.PrimaryPart then
		return m.PrimaryPart
	end
	return nil
end

function ReinforcementSelector.selectForPlayer(player: Player, existingTargetSet: { [string]: boolean }, maxCount: number): { any }
	if maxCount <= 0 then
		return {}
	end
	local char = player.Character
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not hrp or not hrp:IsA("BasePart") then
		return {}
	end
	local rows: { any } = {}
	for _, tagged in CollectionService:GetTagged("monster") do
		local host = resolveHostFromTagged(tagged)
		if host then
			local tid = readAttrChain(host, "BattleTargetId")
			local mid = readAttrChain(host, "MonsterId")
			local sid = readAttrChain(host, "BattleSessionId")
			if tid and mid and not existingTargetSet[tid] and (not sid or sid == "") then
				local dist = (host.Position - hrp.Position).Magnitude
				if dist <= 32 then
					table.insert(rows, {
						battleTargetId = tid,
						monsterId = mid,
						host = host,
						distance = dist,
					})
				end
			end
		end
	end
	table.sort(rows, function(a, b)
		if a.distance == b.distance then
			return a.battleTargetId < b.battleTargetId
		end
		return a.distance < b.distance
	end)
	local out: { any } = {}
	for i = 1, math.min(maxCount, #rows) do
		table.insert(out, rows[i])
	end
	return out
end

return ReinforcementSelector

