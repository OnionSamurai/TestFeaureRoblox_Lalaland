--!strict

local RunService = game:GetService("RunService")

local GripContract = require(script.Parent.GripContract)

export type SnapMode = "pivotBone" | "gripAttachment"

export type WeaponSnapAnchor = {
	mode: SnapMode,
	handle: BasePart,
	pivot: Bone?,
	weaponGrip: Attachment?,
}

export type AttachResult = {
	ok: boolean,
	reason: string?,
	snapMode: SnapMode?,
}

local WeaponGripAttach = {}

local function getPivotOffset(handle: BasePart, pivot: Bone): CFrame
	local ok, boneWorld = pcall(function()
		return (pivot :: any).WorldCFrame
	end)
	if ok and typeof(boneWorld) == "CFrame" then
		return handle.CFrame:ToObjectSpace(boneWorld)
	end
	return pivot.Transform
end

local function getGripOffset(handle: BasePart, weaponGrip: Attachment): CFrame
	return handle.CFrame:ToObjectSpace(weaponGrip.WorldCFrame)
end

function WeaponGripAttach.resolveSnapAnchor(weapon: Model): (WeaponSnapAnchor?, string?)
	local pivot = weapon:FindFirstChild(GripContract.PIVOT_BONE_NAME, true)
	if pivot and pivot:IsA("Bone") then
		local handle = weapon:FindFirstChildWhichIsA("BasePart", true)
		if handle then
			return {
				mode = "pivotBone",
				handle = handle,
				pivot = pivot,
				weaponGrip = nil,
			}
		end
		return nil, "Pivotbone found but no MeshPart handle"
	end

	local grip = weapon:FindFirstChild(GripContract.WEAPON_GRIP_NAME, true)
	if grip and grip:IsA("Attachment") then
		local handle = grip.Parent
		if handle and handle:IsA("BasePart") then
			return {
				mode = "gripAttachment",
				handle = handle,
				pivot = nil,
				weaponGrip = grip,
			}
		end
		return nil, `{GripContract.WEAPON_GRIP_NAME} must be parented to a BasePart`
	end

	return nil, `Need {GripContract.PIVOT_BONE_NAME} (rigged) or {GripContract.WEAPON_GRIP_NAME} Attachment on mesh (static)`
end

function WeaponGripAttach.isWeaponModel(model: Instance): boolean
	if not model:IsA("Model") then
		return false
	end
	local anchor = WeaponGripAttach.resolveSnapAnchor(model)
	return anchor ~= nil
end

function WeaponGripAttach.ensureWeaponAnimator(weapon: Model): Animator
	local ac = weapon:FindFirstChildOfClass("AnimationController")
	if not ac then
		ac = Instance.new("AnimationController")
		ac.Parent = weapon
	end
	local animator = ac:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = ac
	end
	return animator
end

function WeaponGripAttach.attach(char: Model, weapon: Model, profile: GripContract.GripProfile): AttachResult
	local hand = char:FindFirstChild(profile.handName, true) :: BasePart?
	local handGrip = hand and hand:FindFirstChild(profile.gripAttachmentName) :: Attachment?
	if not hand or not handGrip then
		return {
			ok = false,
			reason = `Need R15 {profile.handName} + {profile.gripAttachmentName}`,
		}
	end

	local anchor, resolveErr = WeaponGripAttach.resolveSnapAnchor(weapon)
	if not anchor then
		return {
			ok = false,
			reason = resolveErr,
		}
	end

	local handle = anchor.handle

	for _, part in weapon:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
		end
	end

	weapon.Parent = char
	RunService.Heartbeat:Wait()

	local jointWorld = handGrip.WorldCFrame * profile.tuning
	local snapOffset: CFrame

	if anchor.mode == "pivotBone" then
		snapOffset = getPivotOffset(handle, anchor.pivot :: Bone)
	elseif anchor.mode == "gripAttachment" then
		snapOffset = getGripOffset(handle, anchor.weaponGrip :: Attachment)
	else
		return { ok = false, reason = "Unknown snap mode" }
	end

	handle.CFrame = jointWorld * snapOffset:Inverse()

	local oldMotor = hand:FindFirstChild(profile.motorName)
	if oldMotor then
		oldMotor:Destroy()
	end

	local motor = Instance.new("Motor6D")
	motor.Name = profile.motorName
	motor.Part0 = hand
	motor.Part1 = handle
	motor.C0 = hand.CFrame:ToObjectSpace(jointWorld)
	motor.C1 = handle.CFrame:ToObjectSpace(jointWorld)
	motor.Parent = hand

	for _, part in weapon:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end

	return {
		ok = true,
		snapMode = anchor.mode,
	}
end

return WeaponGripAttach
