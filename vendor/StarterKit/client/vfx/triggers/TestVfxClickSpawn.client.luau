--!strict
-- Click tagged object (testVFX) to spawn Trail_model and play preview animation.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxManager = require(
	Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager")
)

local TAG_NAME = "testVFX"
local VFX_ID = "TrailSpiral"
local TARGET_PROFILE_ID_ATTR = "TrailProfileId"
local TARGET_PROFILE_TAG_ATTR = "TrailProfileTag"

local localPlayer = Players.LocalPlayer
local mouse = localPlayer:GetMouse()

local function findTaggedAncestor(inst: Instance?): Instance?
	local cur = inst
	while cur do
		if CollectionService:HasTag(cur, TAG_NAME) then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

mouse.Button1Down:Connect(function()
	local clicked = mouse.Target
	local taggedRoot = findTaggedAncestor(clicked)
	if not taggedRoot then
		return
	end

	local profileId = taggedRoot:GetAttribute(TARGET_PROFILE_ID_ATTR)
	local profileTag = taggedRoot:GetAttribute(TARGET_PROFILE_TAG_ATTR)
	if typeof(profileId) ~= "string" then
		profileId = nil
	end
	if typeof(profileTag) ~= "string" then
		profileTag = nil
	end
	local clickPosition = mouse.Hit.Position

	VfxManager.play(VFX_ID, {
		target = taggedRoot,
		spawnPosition = clickPosition,
		profileId = profileId,
		profileTag = profileTag,
	})
end)

