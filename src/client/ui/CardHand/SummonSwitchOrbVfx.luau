--!strict
--[[
	Central summon-switch **`BattlePlayVfx`** presentation ( **`TaggedVfxOrchestrator` + SummonSwitch set** ).
	- **Manual / server-driven:** `BattleSkillVfxClient` routes matching payloads here (`playFromSkillPayload`).
	- **Death-promote:** `SummonVisualSmoother` defers playback until outgoing death fade completes (`playDeferredAfterDeathFade`).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))
local Registrar = require(script.Parent:WaitForChild("VfxClientOrchestratorRegister"))
local SkillOrchestratorVfxUtil = require(script.Parent:WaitForChild("SkillOrchestratorVfxUtil"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxManager = require(Shared:WaitForChild("vfx"):WaitForChild("VFXcontroller"):WaitForChild("VfxManager"))
local SummonFollowerConfig = require(Shared:WaitForChild("config"):WaitForChild("SummonFollowerConfig"))

local SUMMON_WORLD_FOLDER = "SummonWorldVisuals"

export type SkillVfxPayload = SkillOrchestratorVfxUtil.SkillVfxPayload

--- Must match **`BattleNetwork`** summon switch payloads.
local SOURCE_PATH = "Assets/VFXs/VFXset/Core/SummonSwitch"
local DEFAULT_VFX_SET_ID = "TaggedVfxOrchestrator"

--- Dedupe deferred death bursts per **orb owner** (witnesses share the same transition token shape).
local lastPlayedDeferredKey: string? = nil
local handQuietUntilOsClock = 0

local function extendHandQuietUntil(secondsFromNow: number)
	local dur = math.max(0, secondsFromNow)
	handQuietUntilOsClock = math.max(handQuietUntilOsClock, os.clock() + dur)
end

local function summonEntityIdStringFromOrb(orb: BasePart): string?
	local raw = orb:GetAttribute("SummonEntityId")
	return if typeof(raw) == "string" and raw ~= "" then raw elseif typeof(raw) == "number" then tostring(raw) else nil
end

--- Same selection as **`BattleNetwork.findPlayerCompanionOrb`** but for **`player`** from this client env.
local function findCompanionOrbForOwnerUserId(ownerUserId: number): BasePart?
	local folder = Workspace:FindFirstChild(SUMMON_WORLD_FOLDER)
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local fallbackByOwner: BasePart? = nil
	for _, ch in folder:GetChildren() do
		if not ch:IsA("BasePart") then
			continue
		end
		local p = ch :: BasePart
		local uid = p:GetAttribute("SummonOwnerUserId")
		if typeof(uid) ~= "number" or uid ~= ownerUserId then
			continue
		end
		if CollectionService:HasTag(p, "summon") then
			return p
		end
		if fallbackByOwner == nil then
			fallbackByOwner = p
		end
	end
	return fallbackByOwner
end

local function findPlayerCompanionOrb(player: Player): BasePart?
	return findCompanionOrbForOwnerUserId(player.UserId)
end

local SummonSwitchOrbVfx = {}

function SummonSwitchOrbVfx.summonSwitchSourcePath(): string
	return SOURCE_PATH
end

function SummonSwitchOrbVfx.isSummonSwitchPayload(payload: SkillVfxPayload): boolean
	local sp = payload.sourcePath
	return typeof(sp) == "string" and sp == SOURCE_PATH
end

--- Reserved while death farewell runs into deferred burst (**`SummonVisualSmoother`**); keeps hand redraw intros behind full fade+burst tail.
function SummonSwitchOrbVfx.armDeathFarewellDeferredSwitchBurstHandQuiet(): ()
	local cfg = SummonFollowerConfig.get()
	local fade = math.max(0.01, cfg.clientSummonDeathFadeSec)
	local hold = math.max(0.01, cfg.clientSummonSwitchBurstHandHoldSec)
	extendHandQuietUntil(fade + hold)
end

function SummonSwitchOrbVfx.remainingHandQuietSeconds(): number
	return math.max(0, handQuietUntilOsClock - os.clock())
end

--- @param deferHandBurstHold When true (**`SummonVisualSmoother` defer path**) hand timing was already armed by **`armDeathFarewellDeferredSwitchBurstHandQuiet`**.
function SummonSwitchOrbVfx.playFromSkillPayload(payload: SkillVfxPayload, deferHandBurstHold: boolean?)
	Registrar.ensure()
	local lp = Players.LocalPlayer
	local uid = payload.resolvedAllyUserId
	local isLocalPerformer = lp ~= nil and typeof(uid) == "number" and uid == lp.UserId
	if SummonSwitchOrbVfx.isSummonSwitchPayload(payload) and deferHandBurstHold ~= true and isLocalPerformer then
		local cfg = SummonFollowerConfig.get()
		local hold = cfg.clientSummonSwitchBurstHandHoldSec
		if typeof(hold) == "number" and hold > 0 then
			extendHandQuietUntil(hold)
		end
	end
	local vfxSetId = if typeof(payload.vfxSetId) == "string" and payload.vfxSetId ~= "" then payload.vfxSetId else DEFAULT_VFX_SET_ID
	VfxManager.play(vfxSetId, SkillOrchestratorVfxUtil.buildOrchestratorPayload(payload))
end

--- After death-outgoing **farewell dissolve** (opaque): one SummonSwitch burst on **that player's** companion orb (owner + witnesses).
--- **`summonOwnerUserId`**: replicated **`SummonOwnerUserId`** on the server orb whose mesh just finished farewell.
function SummonSwitchOrbVfx.playDeferredAfterDeathFade(transitionToken: number, summonOwnerUserId: number)
	local orb = findCompanionOrbForOwnerUserId(summonOwnerUserId)
	if not orb or orb:GetAttribute("SummonDeferSwitchBurstAfterFarewell") ~= true then
		return
	end
	local dedupeKey = `{summonOwnerUserId}_{transitionToken}`
	if lastPlayedDeferredKey == dedupeKey then
		return
	end
	lastPlayedDeferredKey = dedupeKey

	local summonWorldCenter: Vector3? = orb.Position
	local summonEntityId = summonEntityIdStringFromOrb(orb)

	local view = HandSessionStore.getBattleView()
	local battleSessionId = view.battleSessionId

	SummonSwitchOrbVfx.playFromSkillPayload({
		battleSessionId = battleSessionId,
		vfxSetId = DEFAULT_VFX_SET_ID,
		targetType = "ally",
		sourcePath = SOURCE_PATH,
		includeTrail = false,
		parentToSummonOrb = true,
		resolvedTargetKind = "ally",
		resolvedAllyUserId = summonOwnerUserId,
		resolvedAllyIsHumanoid = false,
		resolvedAllyWorldCenter = summonWorldCenter,
		resolvedSummonEntityId = summonEntityId,
	}, true)
end

return SummonSwitchOrbVfx
