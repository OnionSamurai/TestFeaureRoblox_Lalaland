--!strict
--[[
	Listens for BattlePlayVfx and forwards to shared VfxManager.
	Summon switch uses **`SummonSwitchOrbVfx`** so death-fade deferral stays in **`SummonVisualSmoother`**.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxManager = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager"))

local Registrar = require(script.Parent:WaitForChild("VfxClientOrchestratorRegister"))
local SkillOrchestratorVfxUtil = require(script.Parent:WaitForChild("SkillOrchestratorVfxUtil"))
local SummonSwitchOrbVfx = require(script.Parent:WaitForChild("SummonSwitchOrbVfx"))
local VfxBundleLoadService = require(
	script.Parent.Parent.Parent:WaitForChild("vfx"):WaitForChild("VfxBundleLoadService")
)

local janitor: any = nil

local function start()
	if janitor then
		return
	end

	janitor = Janitor.new()
	VfxBundleLoadService.start()
	Registrar.ensure()
	local remote = ReplicatedStorage:WaitForChild("BattlePlayVfx") :: RemoteEvent
	janitor:Add(remote.OnClientEvent:Connect(function(rawPayload: any)
		if typeof(rawPayload) ~= "table" then
			return
		end
		local payload = rawPayload :: SkillOrchestratorVfxUtil.SkillVfxPayload
		if SummonSwitchOrbVfx.isSummonSwitchPayload(payload) then
			SummonSwitchOrbVfx.playFromSkillPayload(payload)
			return
		end
		local vfxSetId = if typeof(payload.vfxSetId) == "string" and payload.vfxSetId ~= ""
			then payload.vfxSetId
			else "TaggedVfxOrchestrator"
		local orchestratorPayload = SkillOrchestratorVfxUtil.buildOrchestratorPayload(payload)
		local sourcePath = if typeof(orchestratorPayload.sourcePath) == "string" then orchestratorPayload.sourcePath else nil
		local trailSourcePath = if typeof(orchestratorPayload.trailSourcePath) == "string"
			then orchestratorPayload.trailSourcePath
			else sourcePath

		local function playWhenReady()
			VfxManager.play(vfxSetId, orchestratorPayload)
		end

		if sourcePath then
			VfxBundleLoadService.ensureLoaded(sourcePath, function()
				if trailSourcePath and trailSourcePath ~= sourcePath then
					VfxBundleLoadService.ensureLoaded(trailSourcePath, playWhenReady)
				else
					playWhenReady()
				end
			end)
		else
			playWhenReady()
		end
	end), "Disconnect")
end

local function stop()
	if janitor then
		janitor:Destroy()
		janitor = nil
	end
end

return {
	start = start,
	stop = stop,
}
