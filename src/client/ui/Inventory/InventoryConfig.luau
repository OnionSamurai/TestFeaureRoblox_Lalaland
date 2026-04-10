--[[
	Merged runtime config: master layout + device scaling preset.
]]

local UserInputService = game:GetService("UserInputService")

local Master = require(script.Parent:WaitForChild("InventoryMaster"))
local DeviceProfile = require(script.Parent:WaitForChild("InventoryDeviceProfile"))

local Config: { [string]: any } = {}
for k, v in pairs(Master) do
	Config[k] = v
end

Config.Master = Master
Config.DeviceProfile = DeviceProfile

function Config.computeUiScale(viewport: Vector2): number
	local vw = viewport.X
	local vh = viewport.Y
	if vw <= 0 or vh <= 0 then
		return 1
	end
	local base = math.min(vw / Master.REFERENCE_WIDTH, vh / Master.REFERENCE_HEIGHT)
	local preset = DeviceProfile.resolvePreset(vw, UserInputService.TouchEnabled)
	Config.ACTIVE_SCALE_PRESET = preset.name
	return math.clamp(base * preset.scaleMultiplier, preset.clampMin, preset.clampMax)
end

return Config

