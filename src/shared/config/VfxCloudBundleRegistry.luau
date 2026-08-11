--!strict
--[[
	Central registry for cloud-hosted VFX bundles (rbxassetid via InsertService).
	Maps orchestrator `sourcePath` keys to one bundle or a composed multi-profile mount.
]]

export type ComposePart = {
	bundleId: number,
	mountName: string,
}

export type OrchestrationDefaults = {
	defaultTarget: string?,
	defaultTargetFollow: boolean?,
}

export type SourceMapping = {
	-- Single uploaded bundle becomes the full source root.
	singleBundleId: number?,
	-- Multiple bundles mounted under `parentMountPath` (e.g. Orbit profile1 + profile2).
	compose: { ComposePart }?,
	parentMountPath: string?,
	preloadBatch: "core" | "profile"?,
	-- Stamped on cloud-mounted VFXset root when attrs are missing (TargetResolver follow).
	orchestrationDefaults: OrchestrationDefaults?,
}

local VfxCloudBundleRegistry = {
	useCloudBundles = true,
	fallbackToReplicatedStorage = true,
	sourcePaths = {
		["Assets/VFXs/VFXset/Skills/Heal"] = {
			compose = {
				{ bundleId = 123719867968939, mountName = "profile1" },
				{ bundleId = 84212077050400, mountName = "Asset_VFX_Dual_orbit_trail" },
			},
			parentMountPath = "Profile/Orbit",
			preloadBatch = "core",
			orchestrationDefaults = {
				defaultTarget = "self",
				defaultTargetFollow = true,
			},
		},
	},
}

function VfxCloudBundleRegistry.getMapping(sourcePath: string): SourceMapping?
	return VfxCloudBundleRegistry.sourcePaths[sourcePath]
end

function VfxCloudBundleRegistry.getAllSourcePaths(): { string }
	local out: { string } = {}
	for sourcePath in VfxCloudBundleRegistry.sourcePaths do
		table.insert(out, sourcePath)
	end
	table.sort(out)
	return out
end

function VfxCloudBundleRegistry.getCorePreloadSourcePaths(): { string }
	local out: { string } = {}
	for sourcePath, mapping in VfxCloudBundleRegistry.sourcePaths do
		if mapping.preloadBatch == "core" then
			table.insert(out, sourcePath)
		end
	end
	return out
end

return VfxCloudBundleRegistry
