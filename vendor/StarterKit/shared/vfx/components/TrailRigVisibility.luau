--!strict
--[[
	Hide TrailBeam / mover BasePart meshes so only Trail strokes are visible during orbit.
	Attachments + Trail instances keep working on transparent parts.
]]

local HIDE_MOVER_MESH_ATTR = "HideMoverMesh"
local TRAIL_BEHAVIOR_HEAL = "heal"

local TrailRigVisibility = {}

function TrailRigVisibility.shouldHideRig(instance: Instance): boolean
	local value = instance:GetAttribute(HIDE_MOVER_MESH_ATTR)
	if typeof(value) == "boolean" then
		return value
	end
	local behavior = instance:GetAttribute("TrailBehavior")
	if typeof(behavior) == "string" and string.lower(behavior) == TRAIL_BEHAVIOR_HEAL then
		return true
	end
	return false
end

function TrailRigVisibility.hideRig(instance: Instance)
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = 1
			descendant.CastShadow = false
			descendant.CanQuery = false
		elseif descendant:IsA("Decal") or descendant:IsA("Texture") then
			descendant.Transparency = 1
		elseif descendant:IsA("SurfaceGui") or descendant:IsA("BillboardGui") then
			descendant.Enabled = false
		end
	end
end

return TrailRigVisibility
