--!strict
--[[
	Listens for **`PlayVfx`** and forwards to shared **`VfxManager`**.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxManager = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager"))
local VfxOrchestratorPayload = require(Shared:WaitForChild("vfx"):WaitForChild("VfxOrchestratorPayload"))

local Registrar = require(script.Parent:WaitForChild("VfxClientOrchestratorRegister"))

local janitor: any = nil

local VfxDispatchClient = {}

function VfxDispatchClient.start()
	if janitor then
		return
	end

	janitor = Janitor.new()
	Registrar.ensure()
	local remote = ReplicatedStorage:WaitForChild("PlayVfx") :: RemoteEvent
	janitor:Add(remote.OnClientEvent:Connect(function(rawPayload: any)
		if typeof(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: VfxOrchestratorPayload.PlayVfxPayload
		local vfxSetId = if typeof(payload.vfxSetId) == "string" and payload.vfxSetId ~= ""
			then payload.vfxSetId
			else "TaggedVfxOrchestrator"
		VfxManager.play(vfxSetId, VfxOrchestratorPayload.buildOrchestratorPayload(payload))
	end), "Disconnect")
end

function VfxDispatchClient.stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return VfxDispatchClient
