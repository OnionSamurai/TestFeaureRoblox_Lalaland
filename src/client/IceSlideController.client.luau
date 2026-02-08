--[[
	Client loop: orchestrates Process 3 (movement mode) and Process 4 (ice movement).
	When coasting on ice (velocity decaying, no input), plays idle animation so character is in slide-idle pose instead of run.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local World = Shared:WaitForChild("World")
local Environmment = World:WaitForChild("Environmment")
local IceSlide = Environmment:WaitForChild("IceSlide")
local MovementMode = require(IceSlide:WaitForChild("MovementMode"))
local IceMovement = require(IceSlide:WaitForChild("IceMovement"))

local localPlayer = Players.LocalPlayer

-- Default Roblox idle animation; override with a custom "slide idle" asset ID if desired
local IDLE_ANIMATION_ID = "rbxassetid://507766666"

local function onCharacterAdded(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	local rootPart = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not humanoid or not rootPart then
		return
	end

	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	local janitor = Janitor.new()
	janitor:LinkToInstance(character)

	local idleAnimation = Instance.new("Animation")
	idleAnimation.AnimationId = IDLE_ANIMATION_ID
	janitor:Add(idleAnimation, "Destroy")

	local idleTrack = animator:LoadAnimation(idleAnimation)
	idleTrack.Looped = true
	idleTrack.Priority = Enum.AnimationPriority.Action -- Override default run when playing
	local coastingIdlePlaying = false

	local connection = RunService.Heartbeat:Connect(function(dt: number)
		if not character.Parent or not humanoid.Parent or humanoid.Health <= 0 then
			if coastingIdlePlaying then
				idleTrack:Stop()
				coastingIdlePlaying = false
			end
			janitor:Cleanup()
			return
		end

		-- Process 3: movement mode (ground detection + surface tag check)
		local result = MovementMode.getMovementMode(character, "Ice")
		local onIce = result.onIce

		-- Process 4: ice movement
		IceMovement.update(character, onIce, dt)

		-- When coasting on ice (velocity decaying, no input), play idle so character is in slide-idle pose
		local moveDirection = humanoid.MoveDirection
		local hasInput = moveDirection.X ~= 0 or moveDirection.Z ~= 0
		local coasting = onIce and not hasInput
		if coasting then
			if not coastingIdlePlaying then
				idleTrack:Play()
				coastingIdlePlaying = true
			end
		else
			if coastingIdlePlaying then
				idleTrack:Stop()
				coastingIdlePlaying = false
			end
		end
	end)
	janitor:Add(connection, "Disconnect")
end

local function onCharacterRemoving()
	-- Per-character Janitor (LinkToInstance + early Cleanup on death) handles disconnect and Animation destroy
end

if localPlayer.Character then
	task.spawn(onCharacterAdded, localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(onCharacterAdded)
localPlayer.CharacterRemoving:Connect(onCharacterRemoving)
