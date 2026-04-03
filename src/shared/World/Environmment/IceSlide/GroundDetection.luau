--[[
	Ground detection: raycast from character down to find the part we're standing on.
]]

local RAY_DOWN_OFFSET = 0.1
local RAY_LENGTH = 4

local function getGroundPart(character: Model): BasePart?
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not rootPart then
		return nil
	end
	local origin = rootPart.Position + Vector3.new(0, RAY_DOWN_OFFSET, 0)
	local direction = Vector3.new(0, -RAY_LENGTH, 0)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { character }
	params.FilterType = Enum.RaycastFilterType.Exclude
	local result = workspace:Raycast(origin, direction, params)
	if result then
		return result.Instance :: BasePart
	end
	return nil
end

return {
	getGroundPart = getGroundPart,
}
