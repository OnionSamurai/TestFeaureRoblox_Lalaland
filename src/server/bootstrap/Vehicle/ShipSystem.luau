--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local ShipController = require(ServerScriptService:WaitForChild("Server"):WaitForChild("Vehicle"):WaitForChild("ShipController"))

local SHIP_TAG = "ride_ship"

local started = false
local controllers: { [Instance]: any } = {}
local janitor: any = nil

local function bind(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	if controllers[inst] then
		return
	end

	local controller = ShipController.new(inst)
	if not controller then
		return
	end
	controllers[inst] = controller
end

local function unbind(inst: Instance)
	local controller = controllers[inst]
	if not controller then
		return
	end
	controller:Destroy()
	controllers[inst] = nil
end

local ShipSystem = {}

function ShipSystem.start()
	if started then
		return
	end
	started = true
	janitor = Janitor.new()

	for _, inst in CollectionService:GetTagged(SHIP_TAG) do
		bind(inst)
	end

	janitor:Add(CollectionService:GetInstanceAddedSignal(SHIP_TAG):Connect(bind), "Disconnect")
	janitor:Add(CollectionService:GetInstanceRemovedSignal(SHIP_TAG):Connect(unbind), "Disconnect")
end

return ShipSystem
