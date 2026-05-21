--[[
	Merged runtime config: **layout** from `CardHandMaster`, helpers for viewport + raycasts.

	Battle HUD WYSIWYG: **`computeUniformDesignScale`** — `min(vwp/REFERENCE)` only (no profile upscaling).
	Optional legacy: **`computeUiScale`** keeps `CardHandDeviceProfile` tweaks (inventory-style tuning).
]]

local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Master = require(script.Parent:WaitForChild("CardHandMaster"))
local DeviceProfile = require(script.Parent:WaitForChild("CardHandDeviceProfile"))

local Config: { [string]: any } = {}
for key, value in pairs(Master) do
	Config[key] = value
end

--- Stable refs for tools / debugging (same tables as modules).
Config.Master = Master
Config.DeviceProfile = DeviceProfile

Config.HAND_BAR_WIDTH = Config.HAND_SIZE * Config.CELL_WIDTH
	+ math.max(0, Config.HAND_SIZE - 1) * Config.CELL_PADDING_X
	+ Config.HAND_BAR_EXTRA_PAD

--[[
	Scale for **`HudBattleDesignCanvas`** (1920×1080 subtree): identical to authoring “fit smallest axis”.
	Matches scraper **`design_1080p`** mapping and avoids edit vs Play drift from device presets.
]]
function Config.computeUniformDesignScale(viewport: Vector2): number
	local vw = viewport.X
	local vh = viewport.Y
	if vw <= 0 or vh <= 0 then
		return 1
	end
	return math.clamp(
		math.min(vw / Master.REFERENCE_WIDTH, vh / Master.REFERENCE_HEIGHT),
		0.28,
		4
	)
end

--[[
	Legacy: profile-based multiplier (inventory / tooling). Prefer **`computeUniformDesignScale`** for `HandApp`.
]]
function Config.computeUiScale(viewport: Vector2): number
	local vw = viewport.X
	local vh = viewport.Y
	if vw <= 0 or vh <= 0 then
		return 1
	end

	local base = math.min(vw / Master.REFERENCE_WIDTH, vh / Master.REFERENCE_HEIGHT)
	local preset = DeviceProfile.resolvePreset(vw, UserInputService.TouchEnabled)
	Config.ACTIVE_SCALE_PRESET = preset.name

	local mult = preset.scaleMultiplier
	--- Presets may use **>1** to help small windows / phones. At **full design resolution or larger**
	--- (`REFERENCE_WIDTH`×`REFERENCE_HEIGHT`), extra upscale breaks 1080p layout (HUD overflows).
	if vw >= Master.REFERENCE_WIDTH and vh >= Master.REFERENCE_HEIGHT and mult > 1 then
		mult = 1
	end

	local s = base * mult
	return math.clamp(s, preset.clampMin, preset.clampMax)
end

function Config.findTaggedMonsterName(hitInstance: Instance?): string?
	if not hitInstance then
		return nil
	end
	local inst: Instance? = hitInstance
	while inst do
		if CollectionService:HasTag(inst, Config.MONSTER_TAG) then
			if inst:IsA("Model") then
				return inst.Name
			end
			local model = inst:FindFirstAncestorOfClass("Model")
			if model then
				return model.Name
			end
			return inst.Name
		end
		inst = inst.Parent
	end
	return nil
end

--- Prefer `BattleTargetId`; then derive `bt_<MonsterId>` from `MonsterId`; else monster **Name** (legacy).
function Config.findTaggedMonsterTargetId(hitInstance: Instance?): string?
	if not hitInstance then
		return nil
	end
	local inst: Instance? = hitInstance
	while inst do
		if CollectionService:HasTag(inst, Config.MONSTER_TAG) then
			local model: Model?
			if inst:IsA("Model") then
				model = inst
			else
				model = inst:FindFirstAncestorOfClass("Model")
			end
			if model then
				local bt = model:GetAttribute("BattleTargetId")
				if typeof(bt) == "string" and bt ~= "" then
					return bt
				end
				local mid = model:GetAttribute("MonsterId")
				if typeof(mid) == "string" and mid ~= "" then
					return ("bt_%s"):format(mid)
				end
				return model.Name
			end
			local midPart = inst:GetAttribute("MonsterId")
			if typeof(midPart) == "string" and midPart ~= "" then
				return ("bt_%s"):format(midPart)
			end
			return inst.Name
		end
		inst = inst.Parent
	end
	return nil
end

--- True when `host` is a Model tagged `monster` that **also** contains another tagged monster (creature under encounter shell).
local function hostHasInnerExclusiveMonsterTag(host: Instance): boolean
	if not host:IsA("Model") then
		return false
	end
	for _, d in (host :: Model):GetDescendants() do
		if d ~= host and CollectionService:HasTag(d, Config.MONSTER_TAG) then
			return true
		end
	end
	return false
end

--- Encounter `Model` tagged `monster` with a **nested** tagged monster: outer shell tag is ignored for card ray / highlight.
function Config.computeSkipOuterEncounterShell(host: Instance): boolean
	return host:IsA("Model")
		and CollectionService:HasTag(host, Config.MONSTER_TAG)
		and hostHasInnerExclusiveMonsterTag(host)
end

--- Like `findTaggedMonsterTargetId`, but only walks **up from `hit` within `host`**. Skips a shell `Model` tag when a nested
--- creature is tagged (otherwise pillars/baseplate under the same Model all “become” monsters).
--- `skipOuterEncounterShell`: pass from `raycastMonsterHostFirst` after computing once to avoid scanning descendants every step.
function Config.findTaggedMonsterTargetIdWithinHost(
	hit: Instance?,
	host: Instance?,
	skipOuterEncounterShell: boolean?
): string?
	if not hit or not host then
		return nil
	end
	local skipOuter: boolean
	if skipOuterEncounterShell ~= nil then
		skipOuter = skipOuterEncounterShell
	else
		skipOuter = host:IsA("Model")
			and CollectionService:HasTag(host, Config.MONSTER_TAG)
			and hostHasInnerExclusiveMonsterTag(host)
	end

	local inst: Instance? = hit
	while inst do
		if inst == host.Parent then
			break
		end
		if not (inst == host or inst:IsDescendantOf(host)) then
			break
		end
		if CollectionService:HasTag(inst, Config.MONSTER_TAG) then
			if inst == host and host:IsA("Model") and skipOuter then
				--- Tagged encounter wrapper only; wait for inner creature (or nothing).
			else
				return Config.findTaggedMonsterTargetId(inst)
			end
		end
		inst = inst.Parent
	end
	return nil
end

--- World shell inside a big encounter `Model` (floor / terrain): pierce so Include(host) does not stop on baseplate first.
--- Optional per-part: set attribute **CardHandPierceTarget** = true on floors, platforms, etc.
function Config.shouldPierceCardRayHit(inst: Instance): boolean
	if inst:IsA("Terrain") then
		return true
	end
	if inst:IsA("BasePart") then
		if inst.Name:lower() == "baseplate" then
			return true
		end
		if inst:GetAttribute("CardHandPierceTarget") == true then
			return true
		end
	end
	return false
end

--- Punch-through ray: only counts hits whose `BasePart` is in `allowParts` (monster hit boundary).
--- Returns target id and the hit **allowlisted** part (for debug hover / tooling).
function Config.raycastFirstAllowlistedMonsterPart(
	origin: Vector3,
	direction: Vector3,
	maxDistance: number,
	allowParts: { [BasePart]: boolean },
	params: RaycastParams
): (string?, BasePart?)
	local unit = direction.Unit
	local traveled = 0.0
	local pos = origin
	local passes = 0

	while traveled < maxDistance and passes < Config.DRAG_RAY_MAX_PASSES do
		passes = passes + 1
		local remaining = maxDistance - traveled
		if remaining <= 0 then
			break
		end
		local result = Workspace:Raycast(pos, unit * remaining, params)
		if not result then
			return nil, nil
		end

		local inst = result.Instance
		if inst:IsA("BasePart") and allowParts[inst] then
			local tid = Config.findTaggedMonsterTargetId(inst)
			if tid then
				return tid, inst
			end
			--- Allowlisted volume but no `monster` tag in ancestry (misconfigured rig): keep punching through.
		end

		local advance = math.max(result.Distance, 0.001) + Config.DRAG_RAY_SKIN
		traveled = traveled + advance
		pos = pos + unit * advance
	end

	return nil, nil
end

--- Ray **only** intersects `host` (Model or BasePart) and descendants — ignores baseplate / world.
--- Punches through untagged parts inside the host until a `monster`-tag lineage resolves (same skin as drag pierce).
function Config.raycastMonsterHostFirst(
	origin: Vector3,
	direction: Vector3,
	maxDistance: number,
	host: Instance
): (string?, BasePart?)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { host }

	local skipOuterEncounterShell = Config.computeSkipOuterEncounterShell(host)

	local unit = direction.Unit
	local traveled = 0.0
	local pos = origin
	local passes = 0

	while traveled < maxDistance and passes < Config.DRAG_RAY_MAX_PASSES do
		passes = passes + 1
		local remaining = maxDistance - traveled
		if remaining <= 0 then
			break
		end
		local result = Workspace:Raycast(pos, unit * remaining, params)
		if not result then
			return nil, nil
		end

		local inst = result.Instance
		if not Config.shouldPierceCardRayHit(inst) and inst:IsA("BasePart") then
			local tid = Config.findTaggedMonsterTargetIdWithinHost(inst, host, skipOuterEncounterShell)
			if tid then
				return tid, inst
			end
		end

		local advance = math.max(result.Distance, 0.001) + Config.DRAG_RAY_SKIN
		traveled = traveled + advance
		pos = pos + unit * advance
	end

	return nil, nil
end

local function hostContainingPartAmongForRay(part: BasePart, hosts: { Instance }): Instance?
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

--- Same as `raycastMonsterHostFirst`, but **Include** is the union of several session-matched roots (multiple tagged rigs).
function Config.raycastSessionMonsterIncludesFirst(
	origin: Vector3,
	direction: Vector3,
	maxDistance: number,
	hosts: { Instance }
): (string?, BasePart?)
	if #hosts == 0 then
		return nil, nil
	end
	if #hosts == 1 then
		return Config.raycastMonsterHostFirst(origin, direction, maxDistance, hosts[1])
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = hosts

	local unit = direction.Unit
	local traveled = 0.0
	local pos = origin
	local passes = 0

	while traveled < maxDistance and passes < Config.DRAG_RAY_MAX_PASSES do
		passes = passes + 1
		local remaining = maxDistance - traveled
		if remaining <= 0 then
			break
		end
		local result = Workspace:Raycast(pos, unit * remaining, params)
		if not result then
			return nil, nil
		end

		local inst = result.Instance
		if not Config.shouldPierceCardRayHit(inst) and inst:IsA("BasePart") then
			local partHost = hostContainingPartAmongForRay(inst, hosts)
			if partHost then
				local skipOuter = Config.computeSkipOuterEncounterShell(partHost)
				local tid = Config.findTaggedMonsterTargetIdWithinHost(inst, partHost, skipOuter)
				if tid then
					return tid, inst
				end
			end
		end

		local advance = math.max(result.Distance, 0.001) + Config.DRAG_RAY_SKIN
		traveled = traveled + advance
		pos = pos + unit * advance
	end

	return nil, nil
end

function Config.raycastFirstMonsterAlongRay(
	origin: Vector3,
	direction: Vector3,
	maxDistance: number,
	params: RaycastParams
): string?
	local unit = direction.Unit
	local traveled = 0.0
	local pos = origin
	local passes = 0

	while traveled < maxDistance and passes < Config.DRAG_RAY_MAX_PASSES do
		passes = passes + 1
		local remaining = maxDistance - traveled
		if remaining <= 0 then
			break
		end
		local result = Workspace:Raycast(pos, unit * remaining, params)
		if not result then
			return nil
		end

		local targetId = Config.findTaggedMonsterTargetId(result.Instance)
		if targetId then
			return targetId
		end

		local advance = math.max(result.Distance, 0.001) + Config.DRAG_RAY_SKIN
		traveled = traveled + advance
		pos = pos + unit * advance
	end

	return nil
end

return Config
