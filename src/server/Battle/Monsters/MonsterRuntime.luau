local Janitor = require(game:GetService("ReplicatedStorage"):WaitForChild("Packages"):WaitForChild("janitor"))

export type MonsterRuntime = {
	host: BasePart,
	monsterId: string,
	battleTargetId: string,
	zoneId: string,
	packId: string,
	engageDistance: number,
	patrolRadius: number,
	--- Immutable spawn fan slot center (world). Wandering uses only this, not `MonsterSlotFinalPos` on the part.
	slotAnchorWorld: Vector3,
	homePosition: Vector3,
	rng: Random,
	nextPatrolAt: number,
	janitor: any,
	inSession: boolean,
	escapeAt: number?,
	preSpawnComplete: boolean,
	--- Fan-local portal wander (`FanPortalWander`); optional until first tick.
	nextFanPortalAt: number?,
	escapeBurstActive: boolean?,
	--- Original part color (restored when not engaged).
	baseColor: Color3,
	syncWorldAppearance: (self: MonsterRuntime) -> (),
	destroy: (self: MonsterRuntime) -> (),
}

local MonsterRuntime = {}
MonsterRuntime.__index = MonsterRuntime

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
		slotAnchorWorld = if typeof(opts.slotAnchorWorld) == "Vector3" then opts.slotAnchorWorld :: Vector3 else host.Position,
		homePosition = host.Position,
		rng = Random.new(),
		nextPatrolAt = 0,
		janitor = Janitor.new(),
		inSession = false,
		escapeAt = nil,
		preSpawnComplete = if opts.preSpawnComplete == true then true else false,
		nextFanPortalAt = nil,
		escapeBurstActive = nil,
		baseColor = baseColor,
	}, MonsterRuntime)
	return self
end

function MonsterRuntime:syncWorldAppearance()
	local host = self.host
	if not host or not host:IsA("BasePart") then
		return
	end
	local spriteGui = host:FindFirstChild("MonsterSpriteGui", true)
	local img = if spriteGui then spriteGui:FindFirstChild("Sprite") else nil
	if img and img:IsA("ImageLabel") then
		img.ImageColor3 = Color3.new(1, 1, 1)
		return
	end
	host.Color = self.baseColor
end

function MonsterRuntime:destroy()
	self.janitor:Destroy()
end

return MonsterRuntime

