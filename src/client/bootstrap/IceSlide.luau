--[[
	IceSlide client: orchestrates MovementMode and IceMovement.
	When coasting on ice (velocity decaying, no input), plays idle animation.

	Requirement: Tag parts with "Ice" in CollectionService (View > Tags) for ice sliding to work.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local IceSlide = Shared:WaitForChild("World"):WaitForChild("Environmment"):WaitForChild("IceSlide")
local MovementMode = require(IceSlide:WaitForChild("MovementMode"))
local IceMovement = require(IceSlide:WaitForChild("IceMovement"))

local localPlayer = Players.LocalPlayer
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
	idleTrack.Priority = Enum.AnimationPriority.Action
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

		local result = MovementMode.getMovementMode(character, "Ice")
		local onIce = result.onIce

		IceMovement.update(character, onIce, dt)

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

local function start()
	if localPlayer.Character then
		task.spawn(onCharacterAdded, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(onCharacterAdded)
end

return {
	start = start,
}
