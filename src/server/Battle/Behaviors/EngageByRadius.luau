local EngageByRadius = {}

function EngageByRadius.collectCandidates(ctx: any, players: { Player }): { any }
	local host = ctx.host
	if not host or not host:IsDescendantOf(workspace) then
		return {}
	end
	local radius = ctx.engageDistance
	local hostPos = host.Position
	local out: { any } = {}
	for _, p in players do
		local char = p.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local dist = (hrp.Position - hostPos).Magnitude
			if dist <= radius then
				table.insert(out, {
					player = p,
					position = hrp.Position,
					distance = dist,
					battleTargetId = ctx.battleTargetId,
					monsterId = ctx.monsterId,
					zoneId = ctx.zoneId,
				})
			end
		end
	end
	return out
end

return EngageByRadius
