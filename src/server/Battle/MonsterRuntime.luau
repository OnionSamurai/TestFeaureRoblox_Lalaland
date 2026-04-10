local Janitor = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("janitor"))

export type MonsterRuntime = {
	host: BasePart,
	monsterId: string,
	battleTargetId: string,
	zoneId: string,
	packId: string,
	engageDistance: number,
	patrolRadius: number,
	homePosition: Vector3,
	rng: Random,
	nextPatrolAt: number,
	janitor: any,
	inSession: boolean,
	escapeAt: number?,
	--- Original part color (restored when not engaged).
	baseColor: Color3,
	syncWorldAppearance: (self: MonsterRuntime) -> (),
	destroy: (self: MonsterRuntime) -> (),
}

local MonsterRuntime = {}
MonsterRuntime.__index = MonsterRuntime

local ENGAGED_TINT = Color3.fromRGB(0, 220, 255)

function MonsterRuntime.new(host: BasePart, opts: any): MonsterRuntime
	local baseColor = if typeof(opts.baseColor) == "Color3" then opts.baseColor else host.Color
	local self = setmetatable({
		host = host,
		monsterId = opts.monsterId,
		battleTargetId = opts.battleTargetId,
		zoneId = opts.zoneId,
		packId = opts.packId,
		engageDistance = opts.engageDistance,
		patrolRadius = opts.patrolRadius,
		homePosition = host.Position,
		rng = Random.new(),
		nextPatrolAt = 0,
		janitor = Janitor.new(),
		inSession = false,
		escapeAt = nil,
		baseColor = baseColor,
	}, MonsterRuntime)
	return self
end

function MonsterRuntime:syncWorldAppearance()
	local host = self.host
	if not host or not host:IsA("BasePart") then
		return
	end
	-- Cyan from first engage through battle until world escape (despawn after escape countdown).
	local keepEngagedTint = self.inSession or self.escapeAt ~= nil
	if keepEngagedTint then
		host:SetAttribute("MonsterWorldState", if self.inSession then "Engaged" else "OnSurface")
		host.Color = ENGAGED_TINT
	else
		host:SetAttribute("MonsterWorldState", "Beneath")
		host.Color = self.baseColor
	end
end

function MonsterRuntime:destroy()
	self.janitor:Destroy()
end

return MonsterRuntime
