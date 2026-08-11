-- Roblox Studio: paste into Command Bar (View → Command Bar).
-- Requires: sword MeshPart/BasePart selected, child Attachment named "Grip".
-- Rig: Workspace Model with Humanoid; R15 LeftHand + LeftGripAttachment (or first Attachment).

local Selection = game:GetService("Selection")

local CHARACTER_PATH: Instance? = nil -- e.g. workspace:WaitForChild("MyRig")

local LOCAL_YAW_DEG = 90 -- rotation around sword’s own local Y after snap-to-hand
local MOTOR_NAME = "LeftWeaponMotor"

local sel = Selection:Get()
local sword = sel[1]
if not sword or not sword:IsA("BasePart") then
	warn("Select the sword MeshPart/BasePart.")
	return
end
local grip = sword:FindFirstChild("Grip")
if not grip or not grip:IsA("Attachment") then
	warn('Sword needs a child Attachment named "Grip".')
	return
end

local rig: Model?
if CHARACTER_PATH and CHARACTER_PATH:IsA("Model") then
	rig = CHARACTER_PATH
elseif CHARACTER_PATH then
	rig = CHARACTER_PATH:FindFirstAncestorWhichIsA("Model")
else
	rig = nil
end

if not rig then
	for _, m in workspace:GetChildren() do
		if m:IsA("Model") and m:FindFirstChildOfClass("Humanoid") then
			rig = m
			break
		end
	end
end
if not rig then
	warn("No character Model with Humanoid in Workspace (set CHARACTER_PATH).")
	return
end

local hand = rig:FindFirstChild("LeftHand", true)
if not hand or not hand:IsA("BasePart") then
	warn("Rig has no LeftHand (need R15 or adjust script for Left Arm / R6).")
	return
end

local handAttach = hand:FindFirstChild("LeftGripAttachment") :: Attachment?
if not handAttach then
	handAttach = hand:FindFirstChildWhichIsA("Attachment")
end
if not handAttach then
	warn("LeftHand has no LeftGripAttachment or any Attachment.")
	return
end

-- Snap: grip matches hand attachment; then twist around part local Y
sword.CFrame = handAttach.WorldCFrame * grip.CFrame:Inverse()
sword.CFrame = sword.CFrame * CFrame.Angles(0, math.rad(LOCAL_YAW_DEG), 0)

-- Build/update Motor6D so animation drives the sword from LeftHand.
-- We solve C0/C1 from current world alignment so the joint starts exactly at this pose.
local jointWorld = handAttach.WorldCFrame
local c0 = hand.CFrame:ToObjectSpace(jointWorld)
local c1 = sword.CFrame:ToObjectSpace(jointWorld)

local existing = hand:FindFirstChild(MOTOR_NAME)
if existing and not existing:IsA("Motor6D") then
	existing:Destroy()
	existing = nil
end

local motor = existing :: Motor6D?
if not motor then
	motor = Instance.new("Motor6D")
	motor.Name = MOTOR_NAME
	motor.Parent = hand
end

sword.Anchored = false
sword.CanCollide = false
sword.CanQuery = false
sword.CanTouch = false

motor.Part0 = hand
motor.Part1 = sword
motor.C0 = c0
motor.C1 = c1
motor.Transform = CFrame.new()

print(
	string.format(
		"[Snap LH + Motor6D] rig=%s hand=%s attach=%s localY=%s° motor=%s",
		rig.Name,
		hand.Name,
		handAttach.Name,
		tostring(LOCAL_YAW_DEG),
		MOTOR_NAME
	)
)
