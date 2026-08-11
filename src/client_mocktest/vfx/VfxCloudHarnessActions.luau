--!strict
--[[
	Cloud VFX harness actions (no UI — shared by mocktest shell + panel).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClientRoot = script.Parent.Parent.Parent:WaitForChild("Client")
local VfxBundleLoadService = require(ClientRoot:WaitForChild("vfx"):WaitForChild("VfxBundleLoadService"))
local VfxClientOrchestratorRegister =
	require(ClientRoot:WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("VfxClientOrchestratorRegister"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxManager = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager"))

local HEAL_SOURCE_PATH = "Assets/VFXs/VFXset/Skills/Heal"

local VfxCloudHarnessActions = {}

local function getSpawnCFrame(): CFrame?
	local player = Players.LocalPlayer
	local character = player.Character
	if not character then
		return nil
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp.CFrame
	end
	return nil
end

function VfxCloudHarnessActions.ensureServices()
	VfxBundleLoadService.start()
	VfxClientOrchestratorRegister.ensure()
end

function VfxCloudHarnessActions.playHealAtCharacter(): { ok: boolean, code: string? }
	VfxCloudHarnessActions.ensureServices()
	local spawnCF = getSpawnCFrame()
	if not spawnCF then
		return { ok = false, code = "NO_CHARACTER" }
	end

	local payload = {
		sourcePath = HEAL_SOURCE_PATH,
		tagName = "VFXset",
		includeTrail = true,
		trailSourcePath = HEAL_SOURCE_PATH,
		spawnCFrame = spawnCF,
		-- false so TargetResolver uses HRP follow (Target/TargetFollow on cloud Heal root).
		preferResolvedTarget = false,
		-- Stage knobs only — color stays asset default unless you pass colorProfileId / tiltOverlayProfileId.
		vfxStyle = {
			radius = 12,
			speed = 1.15,
			count = 1,
		},
	}

	local played = false
	VfxBundleLoadService.ensureLoaded(HEAL_SOURCE_PATH, function()
		if VfxBundleLoadService.getState(HEAL_SOURCE_PATH) ~= "Ready" then
			return
		end
		played = true
		local VfxSpawnDebug = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxSpawnDebug"))
		VfxSpawnDebug.info("mocktestPlayHeal", "VfxCloudHarness firing TaggedVfxOrchestrator", {
			sourcePath = HEAL_SOURCE_PATH,
			spawnCFrame = VfxSpawnDebug.summarizeCFrame(spawnCF),
			preferResolvedTarget = payload.preferResolvedTarget,
			vfxStyle = payload.vfxStyle,
		})
		VfxManager.play("TaggedVfxOrchestrator", payload)
	end)

	if not played then
		return { ok = true, code = "QUEUED" }
	end
	return { ok = true }
end

function VfxCloudHarnessActions.reloadCloudHeal(onDone: (() -> ())?): { ok: boolean, code: string? }
	VfxCloudHarnessActions.ensureServices()
	VfxBundleLoadService.reload(HEAL_SOURCE_PATH, onDone)
	return { ok = true, code = "RELOADING" }
end

function VfxCloudHarnessActions.preloadHeal(): { ok: boolean }
	VfxCloudHarnessActions.ensureServices()
	VfxBundleLoadService.ensureLoaded(HEAL_SOURCE_PATH)
	return { ok = true }
end

function VfxCloudHarnessActions.healSourcePath(): string
	return HEAL_SOURCE_PATH
end

return VfxCloudHarnessActions
