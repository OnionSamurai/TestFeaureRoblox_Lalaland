--!strict
--[[
	Ensures trail-spiral clones have CollectionService tag `orbit` on mover BaseParts.
	Cloud/RS assets only need TrailBeam + Trail wiring; orbit is applied at play time
	so artists do not hand-tag uploaded bundles.
]]

local CollectionService = game:GetService("CollectionService")

local ORBIT_TAG = "orbit"
local TRAIL_BEAM_TAG = "TrailBeam"

local TrailOrbitEnsure = {}

local function isUnderTaggedAncestor(inst: Instance, tagName: string): boolean
	local current: Instance? = inst
	while current do
		if CollectionService:HasTag(current, tagName) then
			return true
		end
		current = current.Parent
	end
	return false
end

local function collectTrailOwnedAttachments(root: Instance): { [Attachment]: boolean }
	local owned: { [Attachment]: boolean } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("Trail") then
			local trail = descendant :: Trail
			if trail.Attachment0 then
				owned[trail.Attachment0] = true
			end
			if trail.Attachment1 then
				owned[trail.Attachment1] = true
			end
		end
	end
	return owned
end

local function partOwnsTrailAttachment(part: BasePart, trailAttachments: { [Attachment]: boolean }): boolean
	for _, child in part:GetChildren() do
		if child:IsA("Attachment") and trailAttachments[child] then
			return true
		end
	end
	return false
end

local function tagPart(part: BasePart): boolean
	if CollectionService:HasTag(part, ORBIT_TAG) then
		return false
	end
	CollectionService:AddTag(part, ORBIT_TAG)
	return true
end

local function countOrbitMovers(root: Instance): number
	local count = 0
	for _, descendant in root:GetDescendants() do
		if CollectionService:HasTag(descendant, ORBIT_TAG) then
			if descendant:IsA("BasePart") or descendant:IsA("Attachment") then
				count += 1
			end
		end
	end
	return count
end

--[[
	Returns how many new `orbit` tags were added.
	If movers already exist, returns 0 and leaves tags alone.
]]
function TrailOrbitEnsure.ensureOnClone(root: Instance): number
	if countOrbitMovers(root) > 0 then
		return 0
	end

	local trailAttachments = collectTrailOwnedAttachments(root)
	local added = 0

	-- Prefer BaseParts under a TrailBeam-tagged ancestor (Asset_VFX_Dual_orbit_trail layout).
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and isUnderTaggedAncestor(descendant, TRAIL_BEAM_TAG) then
			if tagPart(descendant) then
				added += 1
			end
		end
	end
	if added > 0 then
		return added
	end

	-- Next: BaseParts that own Trail Attachment0/1.
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and partOwnsTrailAttachment(descendant, trailAttachments) then
			if tagPart(descendant) then
				added += 1
			end
		end
	end
	if added > 0 then
		return added
	end

	-- Last resort: any BasePart that already has an Attachment (typical trail carrier).
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:FindFirstChildWhichIsA("Attachment") ~= nil then
			if tagPart(descendant) then
				added += 1
			end
		end
	end

	return added
end

return TrailOrbitEnsure
