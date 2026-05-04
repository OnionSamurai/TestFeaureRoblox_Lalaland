--[[
	World engage proximity: player within `ctx.engageDistance` of the monster host **or**
	the closest of `slotAnchorWorld` (spawn fan) and `MonsterSlotFinalPos` (may move during engage layout)
	so portal wander / battle tweens do not hide the prompt at the totem.
]]
local EngageByRadius = {}

function EngageByRadius.minHrpDistanceToEngagePoint(ctx: any, hrpPos: Vector3): number
	local host = ctx.host
	if not host or not host:IsA("BasePart") then
		return math.huge
	end
	local d = (hrpPos - host.Position).Magnitude
	local sw = ctx.slotAnchorWorld
	if typeof(sw) == "Vector3" then
		d = math.min(d, (hrpPos - (sw :: Vector3)).Magnitude)
	end
	local anchor = host:GetAttribute("MonsterSlotFinalPos")
	if typeof(anchor) == "Vector3" then
		d = math.min(d, (hrpPos - (anchor :: Vector3)).Magnitude)
	end
	return d
end

function EngageByRadius.collectCandidates(ctx: any, players: { Player }): { any }
	local host = ctx.host
	if not host or not host:IsDescendantOf(workspace) then
		return {}
	end
	local radius = ctx.engageDistance
	local out: { any } = {}
	for _, p in players do
		local char = p.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if hrp and hrp:IsA("BasePart") then
			local dist = EngageByRadius.minHrpDistanceToEngagePoint(ctx, hrp.Position)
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
