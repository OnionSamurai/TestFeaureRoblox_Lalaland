--[[
	Process 4: Ice movement.
	Research-backed simple model: single velocity, input as acceleration (add to velocity),
	low friction (slow deceleration) on ice. Optional turn friction when input opposes velocity.
]]

-- Config
local ICE_SPEED = 38
local ICE_ACCELERATION = 100 -- Units per second added when holding input (reaches ICE_SPEED in ~0.24s)
local ICE_FRICTION = 0.1 -- Per-second decay rate on ice (low = long slide)
local TURN_FRICTION = 6 -- Extra decay when input opposes velocity (lower = stronger slip, old direction persists longer)
local OPPOSITION_ACCEL_SCALE = 0.55 -- When input opposes velocity, only this fraction of acceleration (stronger slip feel)
local FACING_TURN_SPEED = 2.0 -- Radians-ish per second for smooth facing updates on ice
local DIRECTION_DECAY_PERIOD = 1.85 -- Seconds to fully decay old velocity before averaging to new direction
local INPUT_AVERAGE_RATE = 2 -- Per-second averaging strength toward desired input velocity
local ACCELERATION_RAMP_PERIOD = 2.5 -- Seconds before accel + input-averaging reach full strength toward ICE_SPEED
local NORMAL_WALK_SPEED = 16
local MAGNITUDE_EPSILON = 0.1 -- Below this set velocity to 0
local OFF_ICE_DECAY_FACTOR = 0.9 -- Per-frame decay when not on ice so re-entry doesn't jump

local AIRBORNE_STATES = {
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
}

-- State: single horizontal velocity
local velocityX: number = 0
local velocityZ: number = 0
local normalWalkSpeed: number = NORMAL_WALK_SPEED
local wasOnIce: boolean = false
local airborneFromIceCarryActive: boolean = false
local jumpCarryVelocityX: number = 0
local jumpCarryVelocityZ: number = 0
local directionDecayActive: boolean = false
local directionDecayElapsed: number = 0
local decayStartVelocityX: number = 0
local decayStartVelocityZ: number = 0
local accelerationInputHeldTime: number = 0

local function applyVelocityToRoot(rootPart: BasePart, vx: number, vz: number)
	local currentY = rootPart.Velocity.Y
	rootPart.Velocity = Vector3.new(vx, currentY, vz)
end

local function smoothFaceDirection(rootPart: BasePart, targetFlatDir: Vector3, dt: number)
	local currentLook = rootPart.CFrame.LookVector
	local currentFlat = Vector3.new(currentLook.X, 0, currentLook.Z)
	if currentFlat.Magnitude <= MAGNITUDE_EPSILON then
		currentFlat = targetFlatDir
	end

	currentFlat = currentFlat.Unit
	local alpha = math.clamp(FACING_TURN_SPEED * dt, 0, 1)
	local blended = currentFlat:Lerp(targetFlatDir, alpha)
	if blended.Magnitude <= MAGNITUDE_EPSILON then
		blended = targetFlatDir
	end

	blended = blended.Unit
	rootPart.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + blended)
end

--[[
	Update ice movement: input as acceleration, ice friction (decay), cap at ICE_SPEED.
	Optional: turn friction when input opposes velocity for natural direction change.
]]
local function update(character: Model, onIce: boolean, dt: number)
	local humanoid = character:FindFirstChild("Humanoid") :: Humanoid?
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not rootPart then
		return
	end

	if onIce then
		airborneFromIceCarryActive = false
		if not wasOnIce then
			normalWalkSpeed = humanoid.WalkSpeed
			humanoid.WalkSpeed = 0
			velocityX = rootPart.Velocity.X
			velocityZ = rootPart.Velocity.Z
		end

		local moveDirection = humanoid.MoveDirection
		local hasInput = moveDirection.X ~= 0 or moveDirection.Z ~= 0
		if hasInput then
			accelerationInputHeldTime += dt
		else
			accelerationInputHeldTime = 0
		end
		local inputLen = math.sqrt(moveDirection.X * moveDirection.X + moveDirection.Z * moveDirection.Z)
		local inputDirX = 0
		local inputDirZ = 0
		if inputLen >= 0.01 then
			inputDirX = moveDirection.X / inputLen
			inputDirZ = moveDirection.Z / inputLen
		end

		-- If input opposes the current slide, decay the old direction first.
		local currentMag = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
		if hasInput and inputLen >= 0.01 and currentMag >= MAGNITUDE_EPSILON and not directionDecayActive then
			local velDirX = velocityX / currentMag
			local velDirZ = velocityZ / currentMag
			local dot = velDirX * inputDirX + velDirZ * inputDirZ
			if dot < 0 then
				directionDecayActive = true
				directionDecayElapsed = 0
				decayStartVelocityX = velocityX
				decayStartVelocityZ = velocityZ
			end
		end

		if directionDecayActive then
			accelerationInputHeldTime = 0
			directionDecayElapsed += dt
			local alpha = math.clamp(directionDecayElapsed / DIRECTION_DECAY_PERIOD, 0, 1)
			local remain = 1 - alpha
			velocityX = decayStartVelocityX * remain
			velocityZ = decayStartVelocityZ * remain
			if alpha >= 1 then
				directionDecayActive = false
				velocityX = 0
				velocityZ = 0
			end
		end

		-- Input as acceleration: add to velocity. Ease-out: stronger gain when slow, tapers off near ICE_SPEED. When opposing velocity, add less (slip).
		if hasInput and not directionDecayActive then
			if inputLen >= 0.01 then
				local dirX = inputDirX
				local dirZ = inputDirZ
				local mag = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
				-- Ease-out: scale acceleration by remaining headroom (1 - speed/ICE_SPEED) so initiate speed feels quick then eases off
				local easeOutScale = 1 - math.min(1, mag / ICE_SPEED)
				-- Same ramp scales both integration paths; otherwise INPUT_AVERAGE_RATE pulls to ICE_SPEED immediately.
				local rampScale = math.clamp(accelerationInputHeldTime / ACCELERATION_RAMP_PERIOD, 0, 1)
				local accel = ICE_ACCELERATION * dt * math.max(0.05, easeOutScale) * rampScale
				if mag >= MAGNITUDE_EPSILON then
					local velDirX = velocityX / mag
					local velDirZ = velocityZ / mag
					local dot = velDirX * dirX + velDirZ * dirZ
					if dot < 0 then
						accel = accel * OPPOSITION_ACCEL_SCALE
					end
				end
				velocityX = velocityX + dirX * accel
				velocityZ = velocityZ + dirZ * accel

				-- Blend toward cap in input direction; strength follows ramp so time-to-max matches ACCELERATION_RAMP_PERIOD.
				local targetX = dirX * ICE_SPEED
				local targetZ = dirZ * ICE_SPEED
				local averageAlpha = math.clamp(INPUT_AVERAGE_RATE * dt * rampScale, 0, 1)
				velocityX = velocityX + (targetX - velocityX) * averageAlpha
				velocityZ = velocityZ + (targetZ - velocityZ) * averageAlpha
			end
		end

		-- Ice friction (decay): velocity reduces over time
		local mag = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
		if mag >= MAGNITUDE_EPSILON then
			local friction = ICE_FRICTION * dt
			-- Optional turn friction: when input opposes velocity, decay faster
			if hasInput then
				local dirX = velocityX / mag
				local dirZ = velocityZ / mag
				local inputLen = math.sqrt(moveDirection.X * moveDirection.X + moveDirection.Z * moveDirection.Z)
				if inputLen >= 0.01 then
					local inX = moveDirection.X / inputLen
					local inZ = moveDirection.Z / inputLen
					local dot = dirX * inX + dirZ * inZ
					if dot < 0 then
						friction = friction + TURN_FRICTION * dt
					end
				end
			end
			local decay = math.max(0, 1 - friction)
			velocityX = velocityX * decay
			velocityZ = velocityZ * decay
			mag = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
			if mag < MAGNITUDE_EPSILON then
				velocityX = 0
				velocityZ = 0
			end
		end

		-- Cap speed at ICE_SPEED
		mag = math.sqrt(velocityX * velocityX + velocityZ * velocityZ)
		if mag > ICE_SPEED and mag >= MAGNITUDE_EPSILON then
			local scale = ICE_SPEED / mag
			velocityX = velocityX * scale
			velocityZ = velocityZ * scale
		end

		local humanoidState = humanoid:GetState()
		local isAirborne = AIRBORNE_STATES[humanoidState] == true
		if isAirborne then
			-- Snapshot exact horizontal velocity at jump start while still on ice.
			jumpCarryVelocityX = velocityX
			jumpCarryVelocityZ = velocityZ
			airborneFromIceCarryActive = true
		else
			jumpCarryVelocityX = 0
			jumpCarryVelocityZ = 0
		end

		applyVelocityToRoot(rootPart, velocityX, velocityZ)

		if hasInput then
			local lookFlat = Vector3.new(moveDirection.X, 0, moveDirection.Z)
			if lookFlat.Magnitude > 0.01 then
				smoothFaceDirection(rootPart, lookFlat.Unit, dt)
			end
		end
		wasOnIce = true
	else
		if wasOnIce then
			humanoid.WalkSpeed = normalWalkSpeed
		end
		local humanoidState = humanoid:GetState()
		local isAirborne = AIRBORNE_STATES[humanoidState] == true
		if not isAirborne then
			airborneFromIceCarryActive = false
		end
		directionDecayActive = false
		directionDecayElapsed = 0
		accelerationInputHeldTime = 0
		velocityX = velocityX * OFF_ICE_DECAY_FACTOR
		velocityZ = velocityZ * OFF_ICE_DECAY_FACTOR
		if math.sqrt(velocityX * velocityX + velocityZ * velocityZ) < MAGNITUDE_EPSILON then
			velocityX = 0
			velocityZ = 0
		end
		if airborneFromIceCarryActive and isAirborne then
			-- Apply the exact captured ice velocity from jump start.
			applyVelocityToRoot(rootPart, jumpCarryVelocityX, jumpCarryVelocityZ)
		elseif not isAirborne then
			jumpCarryVelocityX = 0
			jumpCarryVelocityZ = 0
		end
		wasOnIce = false
	end
end

return {
	update = update,
	ICE_SPEED = ICE_SPEED,
	ICE_ACCELERATION = ICE_ACCELERATION,
	ICE_FRICTION = ICE_FRICTION,
	TURN_FRICTION = TURN_FRICTION,
	OPPOSITION_ACCEL_SCALE = OPPOSITION_ACCEL_SCALE,
	FACING_TURN_SPEED = FACING_TURN_SPEED,
	DIRECTION_DECAY_PERIOD = DIRECTION_DECAY_PERIOD,
	INPUT_AVERAGE_RATE = INPUT_AVERAGE_RATE,
	ACCELERATION_RAMP_PERIOD = ACCELERATION_RAMP_PERIOD,
	OFF_ICE_DECAY_FACTOR = OFF_ICE_DECAY_FACTOR,
}
