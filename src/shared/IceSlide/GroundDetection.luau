--[[
	Process 1: Ground detection.
	Returns the part the character is standing on (raycast downward from HumanoidRootPart).
]]

local Workspace = game:GetService("Workspace")

local DEFAULT_RAY_LENGTH = 4

export type GroundDetectionParams = {
	rayLength: number?,
}

--[[
	Get the part the character is standing on by casting a ray downward from HumanoidRootPart.

	@param character Model -- Character model with Humanoid and HumanoidRootPart
	@param raycastParams RaycastParams? -- Optional; if nil, creates params that filter the character
	@param params GroundDetectionParams? -- Optional config (e.g. rayLength)
	@return BasePart? -- The hit part, or nil if no hit
]]
local function getGroundPart(
	character: Model,
	raycastParams: RaycastParams?,
	params: GroundDetectionParams?
): BasePart?
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not rootPart then
		return nil
	end

	local rayLength = (params and params.rayLength) or DEFAULT_RAY_LENGTH
	local origin = rootPart.Position
	local direction = Vector3.new(0, -1, 0)
	local raycastParamsToUse = raycastParams

	if not raycastParamsToUse then
		raycastParamsToUse = RaycastParams.new()
		raycastParamsToUse.FilterDescendantsInstances = { character }
		raycastParamsToUse.FilterType = Enum.RaycastFilterType.Exclude
	end

	local result = Workspace:Raycast(origin, direction * rayLength, raycastParamsToUse)
	if result then
		return result.Instance
	end
	return nil
end

return {
	getGroundPart = getGroundPart,
	DEFAULT_RAY_LENGTH = DEFAULT_RAY_LENGTH,
}
