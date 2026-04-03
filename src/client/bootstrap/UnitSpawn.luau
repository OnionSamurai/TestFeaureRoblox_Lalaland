--[[
	On left click or touch tap, raycast from camera through that screen position
	into the world and request the server to spawn the unit (e.g. Goblin) at the hit.
	Supports both mouse (desktop) and touch (emulator/mobile).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SPAWN_REMOTE_NAME = "SpawnUnitAtPosition"
local DEFAULT_UNIT_NAME = "Goblin"
local RAYCAST_MAX_DISTANCE = 1000

local camera = workspace.CurrentCamera

local function getWorldTargetAtScreenPosition(screenPos: Vector2): Vector3?
	if not camera then return nil end
	local ray = camera:ViewportPointToRay(screenPos.X, screenPos.Y)
	local result = workspace:Raycast(ray.Origin, ray.Direction * RAYCAST_MAX_DISTANCE)
	if result then
		return result.Position
	end
	return nil
end

local function onSpawnRequest(screenPos: Vector2?)
	local position
	if screenPos then
		position = getWorldTargetAtScreenPosition(screenPos)
	else
		position = getWorldTargetAtScreenPosition(UserInputService:GetMouseLocation())
	end
	if not position then return end
	local remote = ReplicatedStorage:FindFirstChild(SPAWN_REMOTE_NAME)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(position, DEFAULT_UNIT_NAME)
	end
end

local function start()
	local remote = ReplicatedStorage:WaitForChild(SPAWN_REMOTE_NAME, 10)
	if remote and remote:IsA("RemoteEvent") then
		UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then return end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				onSpawnRequest(nil)
			elseif input.UserInputType == Enum.UserInputType.Touch then
				onSpawnRequest(input.Position :: Vector2)
			end
		end)
	end
end

return {
	start = start,
}
