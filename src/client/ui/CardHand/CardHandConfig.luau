--[[
	Merged runtime config: **layout** from `CardHandMaster`, **viewport scaling** from
	`CardHandDeviceProfile` via `computeUiScale`. Helpers for raycast / tags at bottom.

	- Author layout at master resolution → edit `CardHandMaster.luau`.
	- Tweak phones / ultrawide / touch → edit `CardHandDeviceProfile.luau`.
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
	Uniform UIScale for the card-hand layer: design pixels in Config match REFERENCE_* after scaling.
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

	local s = base * preset.scaleMultiplier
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

		local name = Config.findTaggedMonsterName(result.Instance)
		if name then
			return name
		end

		local advance = math.max(result.Distance, 0.001) + Config.DRAG_RAY_SKIN
		traveled = traveled + advance
		pos = pos + unit * advance
	end

	return nil
end

return Config
