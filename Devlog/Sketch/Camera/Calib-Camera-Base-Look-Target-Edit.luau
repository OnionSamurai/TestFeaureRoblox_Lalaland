--[[
	EDIT ONLY — Command Bar. Stop Play. Select **one** BasePart → Run.

	One part, two roles:
	  Base   = part center (camera position)
	  Target = Front face outward (same rotation as part → view = −LookVector)

	Consistent rule (same idea as Calib-Camera-Snap-Viewport-Edit):
	  camera.CFrame = part.CFrame
	  → center of part, part rotation, looks straight out the Front.

	Studio edit quirk: restoring CameraType to Fixed re-blends the viewport with your
	last manual orbit. This script leaves CameraType = Scriptable so every run matches.

	Debug: CalibCameraDebug — GREEN = intended Target | RED = actual camera view

	FOV: change FIELD_OF_VIEW below (degrees). nil = keep CurrentCamera FOV as-is.
]]

local Selection = game:GetService("Selection")
local RunService = game:GetService("RunService")

local FIELD_OF_VIEW: number? = 70 -- degrees; nil = do not change
local ARROW_LEN = 8
local LOG = "[CalibCamera]"

if RunService:IsRunning() then
	warn(LOG, "Stop Play first.")
	return
end

local part = Selection:Get()[1]
if not part or not part:IsA("BasePart") then
	warn(LOG, "Select exactly one BasePart (center = Base, front = Target).")
	return
end

local origin = part.CFrame.Position
local partLook = part.CFrame.LookVector
local partUp = part.CFrame.UpVector
local halfZ = part.Size.Z / 2
local frontFace = part.CFrame:PointToWorldSpace(Vector3.new(0, 0, -halfZ))
local targetDir = -partLook

-- Part rotation only — never CFrame.lookAt (no roll ambiguity, no prior-camera coupling).
local intendedLens = part.CFrame

local cam = workspace.CurrentCamera
if not cam then
	cam = Instance.new("Camera")
	cam.Parent = workspace
end

local prevType = cam.CameraType
local prevCFrame = cam.CFrame
local prevView = -prevCFrame.LookVector

cam.CameraType = Enum.CameraType.Scriptable
cam.CFrame = intendedLens
cam.CFrame = intendedLens
if FIELD_OF_VIEW ~= nil then
	cam.FieldOfView = FIELD_OF_VIEW
end
task.defer(function()
	if cam.Parent then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = intendedLens
		if FIELD_OF_VIEW ~= nil then
			cam.FieldOfView = FIELD_OF_VIEW
		end
	end
end)

local actualPos = cam.CFrame.Position
local actualLookVector = cam.CFrame.LookVector
local actualViewDir = -actualLookVector

local function unit(v: Vector3): Vector3
	local m = v.Magnitude
	return if m > 1e-6 then v / m else Vector3.zero
end

local targetU = unit(targetDir)
local viewU = unit(actualViewDir)
local dotTargetVsView = targetU:Dot(viewU)
local dotPrevViewVsNew = unit(prevView):Dot(viewU)
local angleDeg = math.deg(math.acos(math.clamp(dotTargetVsView, -1, 1)))
local posDelta = (actualPos - origin).Magnitude
local lensPosDelta = (intendedLens.Position - origin).Magnitude

local folder = workspace:FindFirstChild("CalibCameraDebug")
if folder then
	folder:Destroy()
end
folder = Instance.new("Folder")
folder.Name = "CalibCameraDebug"
folder.Parent = workspace

local function ball(name: string, pos: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.4, 0.4, 0.4)
	p.Anchored = true
	p.CanCollide = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.CFrame = CFrame.new(pos)
	p.Parent = folder
end

local function arrow(name: string, fromPos: Vector3, dir: Vector3, color: Color3, upRef: Vector3)
	local u = unit(dir)
	if u.Magnitude < 1e-6 then
		return
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = Vector3.new(ARROW_LEN, 0.12, 0.12)
	p.CFrame = CFrame.lookAt(fromPos + u * (ARROW_LEN / 2), fromPos + u * ARROW_LEN, upRef)
	p.Parent = folder
end

ball("Base_Center", origin, Color3.fromRGB(0, 220, 255))
ball("Front_Face", frontFace, Color3.fromRGB(255, 220, 0))
arrow("GREEN_Target", origin, targetDir, Color3.fromRGB(80, 255, 80), partUp)
arrow("RED_CameraView", actualPos, actualViewDir, Color3.fromRGB(255, 60, 60), cam.CFrame.UpVector)

print(LOG, "=== Intent (part-only, no prior camera) ===")
print(" ", part:GetFullName())
print("  Rule:                  camera.CFrame = part.CFrame")
print("  Base (camera origin):  ", origin)
print("  Target (Front outward):", targetDir)
print("  Intended lens:         ", intendedLens)

print(LOG, "=== Before run (why results used to vary) ===")
print("  Prior CameraType:      ", prevType.Name)
print("  Prior camera CFrame:   ", prevCFrame)
print("  Prior view (−LookVector):", prevView)
print(
	"  Note: Fixed edit viewport keeps its own orbit; restoring Fixed after set",
	"re-mixed the view with wherever you last panned."
)

print(LOG, "=== After run (CurrentCamera) ===")
print("  CameraType (kept):     ", cam.CameraType.Name, "(was", prevType.Name .. "; left Scriptable)")
print("  FieldOfView:           ", cam.FieldOfView, if FIELD_OF_VIEW ~= nil then "(set from script)" else "(unchanged)")
print("  Camera position:       ", actualPos, "| delta from Base:", string.format("%.4f", posDelta))
print("  Camera view:           ", actualViewDir)
print("  dot(Target, view):     ", string.format("%.4f", dotTargetVsView), "| angle:", string.format("%.2f°", angleDeg))
print("  dot(prior view, new):  ", string.format("%.4f", dotPrevViewVsNew), "(only similar if you panned to same place)")

print(LOG, "=== Diagnosis ===")
if lensPosDelta > 0.001 then
	warn(LOG, "part.CFrame position is not part center — using pivot?", string.format("%.4f", lensPosDelta))
end
if posDelta > 0.01 then
	warn(LOG, "Camera position drifted from Base center by", string.format("%.3f", posDelta), "studs.")
end

if dotTargetVsView > 0.999 then
	print(" ", "OK — CurrentCamera matches part-only rule. Same part → same CFrame every run.")
	if prevType ~= Enum.CameraType.Scriptable then
		print(
			" ",
			"Viewport should now match; if not, click inside the 3D view once.",
			"Do not switch CameraType back to Fixed until done calibrating."
		)
	end
else
	warn(
		LOG,
		"MISMATCH — CurrentCamera properties differ from part.CFrame.",
		"Something else overwrote the camera after this script."
	)
end

print(LOG, "=== Scene markers ===")
print("  GREEN  Target (Front outward)")
print("  RED    Actual camera view — should match GREEN")
