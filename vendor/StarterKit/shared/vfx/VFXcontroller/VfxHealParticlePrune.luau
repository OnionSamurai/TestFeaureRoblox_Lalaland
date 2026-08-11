--!strict
--[[
	Strip trail-only RS content from particle (VFXset Folder) workspace clones.
	Trail playback uses RS templates via TaggedTrailSpiralOrchestrator — not the particle clone.
]]

local CollectionService = game:GetService("CollectionService")

local PROFILE_TAG = "TrailSpiralProfile"
local DUAL_ORBIT_MOUNT_NAME = "Asset_VFX_Dual_orbit_trail"

local VfxHealParticlePrune = {}

function VfxHealParticlePrune.pruneTrailContentFromParticleClone(clone: Instance): { string }
	local removed: { string } = {}
	local profileFolder = clone:FindFirstChild("Profile")
	local orbitFolder = if profileFolder then profileFolder:FindFirstChild("Orbit") else nil
	if not orbitFolder then
		return removed
	end

	local dualMount = orbitFolder:FindFirstChild(DUAL_ORBIT_MOUNT_NAME)
	if dualMount then
		table.insert(removed, dualMount:GetFullName())
		dualMount:Destroy()
	end

	for _, mount in orbitFolder:GetChildren() do
		local pending: { Instance } = {}
		for _, descendant in mount:GetDescendants() do
			if CollectionService:HasTag(descendant, PROFILE_TAG) then
				table.insert(pending, descendant)
			end
		end
		for _, inst in pending do
			table.insert(removed, inst:GetFullName())
			inst:Destroy()
		end
	end

	for _, descendant in clone:GetDescendants() do
		if descendant:IsA("Trail") then
			descendant.Enabled = false
		end
	end

	return removed
end

return VfxHealParticlePrune
