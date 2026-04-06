--[[
	Device profile presets: keep master layout pixels in `CardHandMaster`,
	then choose one of these safe multipliers based on viewport + touch.

	Tune only these values first before changing master card/HUD dimensions.
]]

export type ScalePreset = {
	name: string,
	minWidth: number,
	maxWidth: number,
	touchOnly: boolean,
	scaleMultiplier: number,
	clampMin: number,
	clampMax: number,
}

export type DeviceProfileModule = {
	PRESETS: { ScalePreset },
	resolvePreset: (viewportWidth: number, isTouch: boolean) -> ScalePreset,
}

local DeviceProfile: DeviceProfileModule = {
	PRESETS = {
		{
			name = "phoneTouchSmall",
			minWidth = 0,
			maxWidth = 700,
			touchOnly = true,
			scaleMultiplier = 1.22,
			clampMin = 0.72,
			clampMax = 1.45,
		},
		{
			name = "smallLaptopOrWindow",
			minWidth = 0,
			maxWidth = 1500,
			touchOnly = false,
			scaleMultiplier = 1.7,
			clampMin = 0.72,
			clampMax = 1.35,
		},
		{
			name = "desktopDefault",
			minWidth = 1501,
			maxWidth = 2199,
			touchOnly = false,
			scaleMultiplier = 2.0,
			clampMin = 0.65,
			clampMax = 1.85,
		},
		{
			name = "ultrawide",
			minWidth = 2200,
			maxWidth = 10000,
			touchOnly = false,
			scaleMultiplier = 0.95,
			clampMin = 0.62,
			clampMax = 1.2,
		},
	},
}

function DeviceProfile.resolvePreset(viewportWidth: number, isTouch: boolean): ScalePreset
	for _, preset in DeviceProfile.PRESETS do
		if viewportWidth >= preset.minWidth and viewportWidth <= preset.maxWidth then
			if not preset.touchOnly or isTouch then
				return preset
			end
		end
	end

	return DeviceProfile.PRESETS[3]
end

return DeviceProfile
