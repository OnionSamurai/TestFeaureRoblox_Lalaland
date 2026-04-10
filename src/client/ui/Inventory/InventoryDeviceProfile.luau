--[[
	Simple device presets for Inventory UI scaling.
]]

export type Preset = {
	name: string,
	scaleMultiplier: number,
	clampMin: number,
	clampMax: number,
}

local PHONE: Preset = { name = "phone", scaleMultiplier = 0.92, clampMin = 0.65, clampMax = 0.95 }
local TABLET: Preset = { name = "tablet", scaleMultiplier = 1.0, clampMin = 0.75, clampMax = 1.05 }
local DESKTOP: Preset = { name = "desktop", scaleMultiplier = 1.0, clampMin = 0.85, clampMax = 1.2 }

local function resolvePreset(viewportW: number, touchEnabled: boolean): Preset
	if touchEnabled or viewportW < 900 then
		return PHONE
	end
	if viewportW < 1300 then
		return TABLET
	end
	return DESKTOP
end

return {
	resolvePreset = resolvePreset,
	PHONE = PHONE,
	TABLET = TABLET,
	DESKTOP = DESKTOP,
}

