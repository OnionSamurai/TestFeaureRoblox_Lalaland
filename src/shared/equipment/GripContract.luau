--!strict
--[[
	Hand grip profiles for custom equipment (Motor6D snap to R15 grip attachments).

	Two weapon kinds:
	  rigged  — skinned mesh + Pivotbone (+ optional Special/ sets)
	  mesh    — pure MeshPart(s) + Grip Attachment at hilt (no bones, no Special)
]]

export type HandSlotId = "handRight" | "handLeft"

export type GripProfile = {
	slotId: HandSlotId,
	handName: string,
	gripAttachmentName: string,
	motorName: string,
	tuning: CFrame,
}

local GripContract = {}

GripContract.PIVOT_BONE_NAME = "Pivotbone"
GripContract.WEAPON_GRIP_NAME = "Grip"

GripContract.PROFILES = {
	handRight = {
		slotId = "handRight",
		handName = "RightHand",
		gripAttachmentName = "RightGripAttachment",
		motorName = "RightWeaponMotor",
		tuning = CFrame.new(),
	},
	handLeft = {
		slotId = "handLeft",
		handName = "LeftHand",
		gripAttachmentName = "LeftGripAttachment",
		motorName = "LeftWeaponMotor",
		tuning = CFrame.new(),
	},
} :: { [HandSlotId]: GripProfile }

function GripContract.getProfile(slotId: HandSlotId): GripProfile
	return GripContract.PROFILES[slotId]
end

function GripContract.withTuning(profile: GripProfile, tuning: CFrame): GripProfile
	return {
		slotId = profile.slotId,
		handName = profile.handName,
		gripAttachmentName = profile.gripAttachmentName,
		motorName = profile.motorName,
		tuning = tuning,
	}
end

return GripContract
