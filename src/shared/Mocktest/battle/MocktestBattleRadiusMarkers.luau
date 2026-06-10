--!strict
--[[
	Reusable **building block** for battleradius proximity mocktests: creates tagged world parts only.

	**Ownership split**
	- **This module:** pure geometry + tags + attributes on instances (no remotes, no Players loop).
	- **`src/server_mocktest/battle/*`:** remotes, `MocktestPolicy`, per-player cleanup, when to call this.

	Production builds still sync `ReplicatedStorage.Shared` — **do not** `require` this from `Server/**` or
	`Client/**` production features; only mocktest / dev wiring may depend on it.
]]

local CollectionService = game:GetService("CollectionService")

export type RingConfig = {
	markerCount: number?,
	radiusStuds: number?,
	zoneId: string?,
}

local BATTLERADIUS_TAG = "battleradius"

local function resolvedConfig(c: RingConfig?): { markerCount: number, radiusStuds: number, zoneId: string }
	return {
		markerCount = if c and type(c.markerCount) == "number" and c.markerCount > 0
			then math.floor(c.markerCount)
			else 6,
		radiusStuds = if c and type(c.radiusStuds) == "number" and c.radiusStuds > 0 then c.radiusStuds else 14,
		zoneId = if c and type(c.zoneId) == "string" and c.zoneId ~= "" then c.zoneId else "zone_forest_1",
	}
end

local MocktestBattleRadiusMarkers = {}

MocktestBattleRadiusMarkers.BATTLERADIUS_TAG = BATTLERADIUS_TAG

--- Parents new parts under `parent`, returns them for the caller to track / destroy.
function MocktestBattleRadiusMarkers.createRingMarkers(
	parent: Folder,
	center: Vector3,
	ownerUserId: number,
	config: RingConfig?
): { BasePart }
	local cfg = resolvedConfig(config)
	local count = cfg.markerCount
	local r = cfg.radiusStuds
	local out: { BasePart } = table.create(count)

	for i = 1, count do
		local angle = ((i - 1) / count) * math.pi * 2
		local offset = Vector3.new(math.cos(angle) * r, 0, math.sin(angle) * r)
		local pos = center + offset

		local p = Instance.new("Part")
		p.Name = ("MocktestBattleRadius_%d"):format(i)
		p.Anchored = true
		p.CanCollide = false
		p.Size = Vector3.new(2.5, 8, 2.5)
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(163, 106, 255)
		p.Shape = Enum.PartType.Cylinder
		p.Orientation = Vector3.new(0, 0, 90)
		p.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0))
		p:SetAttribute("ZoneId", cfg.zoneId)
		p:SetAttribute("MocktestBattleRadius", true)
		p:SetAttribute("MocktestOwnerUserId", ownerUserId)
		p.Parent = parent

		CollectionService:AddTag(p, BATTLERADIUS_TAG)
		table.insert(out, p)
	end

	return out
end

return MocktestBattleRadiusMarkers
