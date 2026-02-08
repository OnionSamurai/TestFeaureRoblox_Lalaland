--[[
	Process 4: Ice movement.
	Single horizontal velocity vector; coasting decays only magnitude (direction unchanged);
	driving lerps toward MoveDirection * ICE_SPEED. No Flipper; avoids decay-derivative spike on direction change.
]]

-- Config
local ICE_SPEED = 24
local DECAY_DURATION = 5 -- Seconds for magnitude to reach ~0 when coasting (no input)
local BLEND_FACTOR = 0.25 -- Per-frame blend toward desired velocity when has input
local NORMAL_WALK_SPEED = 16
local MAGNITUDE_EPSILON = 0.01 -- Below this we set velocity to 0
local OFF_ICE_DECAY_FACTOR = 0.9 -- Per-frame decay when not on ice so re-entry doesn't jump

-- Per-caller state (single local player character)
local velocityX: number = 0
local velocityZ: number = 0
local normalWalkSpeed: number = NORMAL_WALK_SPEED
local wasOnIce: boolean = false

-- Coasting: decay factor so magnitude ~5% after DECAY_DURATION (exponential)
local function getCoastingDecayFactor(dt: number): number
	local tau = DECAY_DURATION / 3
	return math.exp(-dt / tau)
end

local function applyVelocityToRoot(rootPart: BasePart, vx: number, vz: number)
	local currentY = rootPart.Velocity.Y
	rootPart.Velocity = Vector3.new(vx, currentY, vz)
end

--[[
	Update ice movement: when onIce, drive or coast with single horizontal velocity;
	coasting decays only magnitude (direction unchanged). When not onIce, restore WalkSpeed and decay stored velocity.
]]
local function update(character: Model, onIce: boolean, dt: number)
	local humanoid = character:FindFirstChild("Humanoid") :: Humanoid?
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart then
		return
	end

	if onIce then
		if not wasOnIce then
			normalWalkSpeed = humanoid.WalkSpeed
			humanoid.WalkSpeed = 0
		end
		local moveDirection = humanoid.MoveDirection
		local hasInput = moveDirection.X ~= 0 or moveDirection.Z ~= 0

		if hasInput then
			-- Driving: lerp "along" desired direction toward ICE_SPEED; decay "lateral" (previous axis) so switching X to Z doesn't kill X instantly
			local desiredDirX = moveDirection.X
			local desiredDirZ = moveDirection.Z
			local desiredLen = math.sqrt(desiredDirX * desiredDirX + desiredDirZ * desiredDirZ)
			if desiredLen < 0.01 then
				-- Fallback: treat as coasting (decay magnitude only)
				local magnitude = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
				if magnitude < MAGNITUDE_EPSILON then
					velocityX = 0
					velocityZ = 0
				else
					local dirX = velocityX / magnitude
					local dirZ = velocityZ / magnitude
					local decayFactor = getCoastingDecayFactor(dt)
					local newMagnitude = magnitude * decayFactor
					velocityX = dirX * newMagnitude
					velocityZ = dirZ * newMagnitude
				end
			else
				desiredDirX = desiredDirX / desiredLen
				desiredDirZ = desiredDirZ / desiredLen
				local along = velocityX * desiredDirX + velocityZ * desiredDirZ
				local lateralX = velocityX - along * desiredDirX
				local lateralZ = velocityZ - along * desiredDirZ
				local lateralMagnitude = math.sqrt(lateralX * lateralX + lateralZ * lateralZ)
				-- Lerp speed along desired direction toward ICE_SPEED
				local newAlong = along + (ICE_SPEED - along) * BLEND_FACTOR
				-- Decay lateral (previous axis) so switching X to Z doesn't kill X instantly
				local lateralDecayFactor = getCoastingDecayFactor(dt)
				local newLateralMagnitude = lateralMagnitude * lateralDecayFactor
				local newLateralX: number
				local newLateralZ: number
				if lateralMagnitude < MAGNITUDE_EPSILON then
					newLateralX = 0
					newLateralZ = 0
				else
					newLateralX = (lateralX / lateralMagnitude) * newLateralMagnitude
					newLateralZ = (lateralZ / lateralMagnitude) * newLateralMagnitude
				end
				velocityX = newAlong * desiredDirX + newLateralX
				velocityZ = newAlong * desiredDirZ + newLateralZ
			end
		else
			-- Coasting: decay only magnitude, direction unchanged
			local magnitude = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
			if magnitude < MAGNITUDE_EPSILON then
				velocityX = 0
				velocityZ = 0
			else
				local dirX = velocityX / magnitude
				local dirZ = velocityZ / magnitude
				local decayFactor = getCoastingDecayFactor(dt)
				local newMagnitude = magnitude * decayFactor
				velocityX = dirX * newMagnitude
				velocityZ = dirZ * newMagnitude
			end
		end

		applyVelocityToRoot(rootPart, velocityX, velocityZ)

		-- When WalkSpeed is 0 the default controller doesn't rotate; manually face MoveDirection so the character can turn on ice
		if hasInput then
			local lookFlat = Vector3.new(moveDirection.X, 0, moveDirection.Z)
			if lookFlat.Magnitude > 0.01 then
				rootPart.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + lookFlat.Unit)
			end
		end
		wasOnIce = true
	else
		if wasOnIce then
			humanoid.WalkSpeed = normalWalkSpeed
		end
		-- Decay stored velocity toward 0 so re-entering ice doesn't jump (magnitude decay, direction unchanged)
		local magnitude = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
		if magnitude < MAGNITUDE_EPSILON then
			velocityX = 0
			velocityZ = 0
		else
			local dirX = velocityX / magnitude
			local dirZ = velocityZ / magnitude
			local newMagnitude = magnitude * OFF_ICE_DECAY_FACTOR
			velocityX = dirX * newMagnitude
			velocityZ = dirZ * newMagnitude
		end
		wasOnIce = false
	end
end

return {
	update = update,
	ICE_SPEED = ICE_SPEED,
	BLEND_FACTOR = BLEND_FACTOR,
	DECAY_DURATION = DECAY_DURATION,
}
