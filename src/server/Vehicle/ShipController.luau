--!strict

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local ShipConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Vehicle"):WaitForChild("ShipConfig"))
local ShipMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Vehicle"):WaitForChild("ShipMath"))

type ShipConfigT = typeof(ShipConfig)

local INPUT_DEADZONE = 0.08
local SHIP_COLLIDER_GROUP = "ShipCollider"
local CHARACTER_GROUP = "Characters"
local SHIP_PHYSICAL_PROPERTIES = PhysicalProperties.new(1, 0.6, 0, 1, 0)

local collisionBootstrapped = false

local function moveToward(current: number, target: number, maxDelta: number): number
	local delta = target - current
	if math.abs(delta) <= maxDelta then
		return target
	end
	return current + math.sign(delta) * maxDelta
end

local function expSmoothing(rate: number, dt: number): number
	return 1 - math.exp(-math.max(rate, 0) * math.max(dt, 0))
end

local function planarUnit(v: Vector3, fallback: Vector3): Vector3
	local planar = Vector3.new(v.X, 0, v.Z)
	if planar.Magnitude < 1e-4 then
		return fallback
	end
	return planar.Unit
end

local function computeUprightCorrection(cframe: CFrame, response: number): Vector3
	local up = cframe.UpVector
	local axis = up:Cross(Vector3.yAxis)
	local sinTheta = axis.Magnitude
	if sinTheta < 1e-4 then
		return Vector3.zero
	end
	local theta = math.asin(math.clamp(sinTheta, -1, 1))
	local dir = axis / sinTheta
	return dir * (theta * response)
end

local function ensureCollisionGroup(name: string)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(name)
	end)
end

local function setCharacterCollisionGroup(character: Model)
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			d.CollisionGroup = CHARACTER_GROUP
		end
	end
end

local function bootstrapCollisionGroups()
	if collisionBootstrapped then
		return
	end
	collisionBootstrapped = true

	ensureCollisionGroup(SHIP_COLLIDER_GROUP)
	ensureCollisionGroup(CHARACTER_GROUP)
	PhysicsService:CollisionGroupSetCollidable(SHIP_COLLIDER_GROUP, CHARACTER_GROUP, false)

	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(setCharacterCollisionGroup)
		if player.Character then
			setCharacterCollisionGroup(player.Character)
		end
	end)
	for _, player in Players:GetPlayers() do
		player.CharacterAdded:Connect(setCharacterCollisionGroup)
		if player.Character then
			setCharacterCollisionGroup(player.Character)
		end
	end
end

local function setAssemblyNetworkOwner(model: Model, owner: Player?)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			pcall(function()
				d:SetNetworkOwner(owner)
			end)
		end
	end
end

local ShipController = {}
ShipController.__index = ShipController

export type ShipController = typeof(setmetatable({} :: {
	_model: Model,
	_seat: VehicleSeat,
	_janitor: any,
	_config: ShipConfigT,
	_forwardSpeedState: number,
	_yawRateState: number,
	_floatBaseY: number,
	_floatClock: number,
}, ShipController))

function ShipController.new(model: Model): ShipController?
	local primary = if model.PrimaryPart then model.PrimaryPart else model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		warn(("[ShipController] Missing BasePart on %s"):format(model:GetFullName()))
		return nil
	end
	if not model.PrimaryPart then
		model.PrimaryPart = primary
	end

	local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
	if not seat then
		warn(("[ShipController] Missing VehicleSeat on %s"):format(model:GetFullName()))
		return nil
	end

	bootstrapCollisionGroups()
	primary.CustomPhysicalProperties = SHIP_PHYSICAL_PROPERTIES
	primary.CollisionGroup = SHIP_COLLIDER_GROUP

	local self = setmetatable({
		_model = model,
		_seat = seat,
		_janitor = Janitor.new(),
		_config = ShipConfig,
		_forwardSpeedState = 0,
		_yawRateState = 0,
		_floatBaseY = primary.Position.Y,
		_floatClock = math.random() * math.pi * 2,
	}, ShipController)

	setAssemblyNetworkOwner(model, nil)
	self._janitor:Add(seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		setAssemblyNetworkOwner(model, nil)
		local root = model.PrimaryPart
		if not root then
			return
		end
		local fwd = planarUnit(root.CFrame.LookVector, Vector3.zAxis)
		self._forwardSpeedState = root.AssemblyLinearVelocity:Dot(fwd)
		self._yawRateState = root.AssemblyAngularVelocity.Y
		self._floatBaseY = root.Position.Y
	end), "Disconnect")

	self._janitor:Add(RunService.Heartbeat:Connect(function(dt: number)
		self:_step(dt)
	end), "Disconnect")
	self._janitor:LinkToInstance(model)
	return self
end

function ShipController:_step(dt: number)
	local model = self._model
	local root = model.PrimaryPart
	if not root then
		return
	end
	if self._seat.Occupant == nil then
		-- Idle behavior: hold base height without sine bobbing.
		self._forwardSpeedState = 0
		self._yawRateState = 0
		local v = root.AssemblyLinearVelocity
		local yError = self._floatBaseY - root.Position.Y
		local holdVy = math.clamp(yError * self._config.floatVerticalResponse, -self._config.floatMaxVerticalSpeed, self._config.floatMaxVerticalSpeed)
		root.AssemblyLinearVelocity = Vector3.new(v.X * 0.85, holdVy, v.Z * 0.85)
		local correction = computeUprightCorrection(root.CFrame, self._config.uprightSnapResponse)
		root.AssemblyAngularVelocity = Vector3.new(correction.X, 0, correction.Z)
		return
	end

	local velocity = root.AssemblyLinearVelocity
	local forward = planarUnit(root.CFrame.LookVector, Vector3.zAxis)
	local right = planarUnit(root.CFrame.RightVector, Vector3.xAxis)
	local forwardSpeed = velocity:Dot(forward)
	local sideSpeed = velocity:Dot(right)
	local speedRatio = math.clamp(math.abs(forwardSpeed) / self._config.maxSpeed, 0, 1)

	local throttle = ShipMath.throttleCurve(self._seat.ThrottleFloat)
	local steer = -ShipMath.steerCurve(self._seat.SteerFloat)
	if math.abs(throttle) < INPUT_DEADZONE then
		throttle = 0
	end
	if math.abs(steer) < INPUT_DEADZONE then
		steer = 0
	end
	if self._config.reverseSteerAssist and throttle < -INPUT_DEADZONE then
		steer = -steer
	end

	local targetMax = self._config.maxSpeed
	if throttle < 0 then
		targetMax = self._config.reverseSpeed
	end
	local targetForwardSpeed = throttle * targetMax
	local accelRate = self._config.accelStudsPerSec2
	if targetForwardSpeed * self._forwardSpeedState < 0 then
		accelRate = self._config.brakeStudsPerSec2
	end
	self._forwardSpeedState = moveToward(self._forwardSpeedState, targetForwardSpeed, accelRate * dt)

	local alphaSide = expSmoothing(self._config.lateralDamping, dt)
	local planarVelocity = forward * self._forwardSpeedState + right * (sideSpeed * (1 - alphaSide))
	local planarMag = planarVelocity.Magnitude
	if planarMag > self._config.maxTotalSpeed and planarMag > 0 then
		local alpha = expSmoothing(self._config.overspeedResponse, dt)
		local reduced = planarMag + (self._config.maxTotalSpeed - planarMag) * alpha
		planarVelocity = planarVelocity.Unit * math.max(reduced, 0)
	end

	local nextVelocity = Vector3.new(planarVelocity.X, velocity.Y, planarVelocity.Z)
	if self._config.floatEnabled then
		self._floatClock += dt
		local phase = self._floatClock * math.pi * 2 * self._config.floatFrequencyHz
		local targetY = self._floatBaseY + math.sin(phase) * self._config.floatAmplitude
		local yError = targetY - root.Position.Y
		local vy = math.clamp(
			yError * self._config.floatVerticalResponse,
			-self._config.floatMaxVerticalSpeed,
			self._config.floatMaxVerticalSpeed
		)
		nextVelocity = Vector3.new(nextVelocity.X, vy, nextVelocity.Z)
	end
	nextVelocity = Vector3.new(
		nextVelocity.X,
		math.clamp(nextVelocity.Y, -self._config.maxDownwardSpeed, self._config.maxUpwardBounceSpeed),
		nextVelocity.Z
	)
	root.AssemblyLinearVelocity = nextVelocity

	local steerFactor = ShipMath.speedSteerFactor(speedRatio, self._config.steerAtHighSpeedFactor)
	local targetYawRate = steer * steerFactor * self._config.maxYawRate
	self._yawRateState = moveToward(self._yawRateState, targetYawRate, self._config.yawRateAccel * dt)
	local correction = computeUprightCorrection(root.CFrame, self._config.uprightSnapResponse)
	root.AssemblyAngularVelocity =
		Vector3.new(correction.X, self._yawRateState, correction.Z)
end

function ShipController:Destroy()
	self._janitor:Destroy()
end

return ShipController
