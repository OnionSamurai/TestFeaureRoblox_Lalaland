--[[
	CardHand ScreenGui — **world party HUD** (player HP mirror) mounts on join (`startWorldHud`);
	battle overlays hand + generators when **`BattleEnterTest`** + snapshots apply.

	Teardown **`stop()`** removes everything (tests / leaving experience). Leaving a battle restores
	world HUD via **`exitBattleRetainPartyHud`** (+ server **`BattleSessionEnded`** when configured).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local ReactRoblox = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("reactroblox"))

local cardHandFolder = script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand")
local HandApp = require(cardHandFolder:WaitForChild("HandApp"))
local HandSessionStore = require(cardHandFolder:WaitForChild("HandSessionStore"))
local SessionStoreContext = require(cardHandFolder:WaitForChild("SessionStoreContext"))
local MonsterWorldHud = require(cardHandFolder:WaitForChild("MonsterWorldHud"))
local SummonRosterStore =
	require(script.Parent.Parent:WaitForChild("ui"):WaitForChild("SummonRoster"):WaitForChild("SummonRosterStore"))

local SCREEN_GUI_NAME = "CardHand"

--- When true, **`BattleSessionEnded`** keeps **`CardHand`** mounted and restores humanoid-driven HP rows.
local PERSIST_PARTY_HUD_AFTER_BATTLE = true

local activeJanitor: any = nil

local stop: (opts: { suppressServerExit: boolean? }?) -> ()
local maybeApplyExplorationPartyMirror: () -> ()

local function rosterSnapshotAsExplorationMirrorInput(): any
	local s = SummonRosterStore.get()
	return {
		explorationEnergyMax = s.explorationEnergyMax,
		explorationRegenPeriod = s.explorationRegenPeriod,
		summonLoadoutIds = s.summonLoadoutIds,
		summonHpCurrentByDefId = s.summonHpCurrentByDefId,
		beltSlots = s.beltSlots,
		activeSummonId = s.activeSummonId,
		playerBattleHpMax = s.playerBattleHpMax,
		playerBattleHpCurrent = s.playerBattleHpCurrent,
	}
end

--- After battle: keep **`HandSessionStore`** player HP from the last combat snapshot (session truth), not **`Humanoid`** (often still full during card combat).
local function restorePartyHudAfterBattleExit()
	local v = HandSessionStore.getBattleView()
	local hpCur = v.playerHpCurrent
	local hpMax = math.max(1, v.playerHpMax)
	HandSessionStore.resetBattle()
	HandSessionStore.setWorldPlayerHp(hpCur, hpMax)
	maybeApplyExplorationPartyMirror()
end

function maybeApplyExplorationPartyMirror()
	local v = HandSessionStore.getBattleView()
	local sid = v.battleSessionId
	if typeof(sid) == "string" and sid ~= "" then
		return
	end
	HandSessionStore.applyExplorationPartyMirror(rosterSnapshotAsExplorationMirrorInput())
end

local function syncHumanoidHpToStore()
	local lp = Players.LocalPlayer
	local char = lp.Character
	local hum = char and char:FindFirstChildWhichIsA("Humanoid")
	if not hum then
		return
	end
	local maxHp = math.max(1, math.floor(hum.MaxHealth + 0.5))
	local cur = math.clamp(math.floor(hum.Health + 0.5), 0, maxHp)
	HandSessionStore.setWorldPlayerHp(cur, maxHp)
end

local function bindHumanoidHp(janitor: any)
	local lp = Players.LocalPlayer
	local function maybePushWorldHp()
		local v = HandSessionStore.getBattleView()
		local sid = v.battleSessionId
		if typeof(sid) == "string" and sid ~= "" then
			return
		end
		syncHumanoidHpToStore()
	end
	local function attachHumanoid(h: Humanoid)
		maybePushWorldHp()
		janitor:Add(h.HealthChanged:Connect(maybePushWorldHp), "Disconnect")
		janitor:Add(h:GetPropertyChangedSignal("MaxHealth"):Connect(maybePushWorldHp), "Disconnect")
	end
	local function onCharacter(char: Model)
		task.defer(function()
			local hum = char:WaitForChild("Humanoid", 15)
			if hum and hum:IsA("Humanoid") then
				attachHumanoid(hum)
			end
		end)
	end
	if lp.Character then
		onCharacter(lp.Character)
	end
	janitor:Add(lp.CharacterAdded:Connect(onCharacter), "Disconnect")
end

local function createScreenGui(localPlayer: Player): ScreenGui
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = SCREEN_GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.IgnoreGuiInset = true
	screenGui.ClipToDeviceSafeArea = false
	pcall(function()
		(screenGui :: any).ScreenInsets = Enum.ScreenInsets.None
	end)
	screenGui.Parent = localPlayer:WaitForChild("PlayerGui")
	return screenGui
end

local function wireRemotes(screenGui: ScreenGui)
	local janitor = Janitor.new()

	SummonRosterStore.start()
	local rosterUnsub = SummonRosterStore.subscribe(function()
		maybeApplyExplorationPartyMirror()
	end)
	janitor:Add(function()
		rosterUnsub()
	end)

	local battleStateUpdated = ReplicatedStorage:WaitForChild("BattleStateUpdated") :: RemoteEvent
	local battleSessionEnded = ReplicatedStorage:WaitForChild("BattleSessionEnded") :: RemoteEvent

	janitor:Add(
		battleStateUpdated.OnClientEvent:Connect(function(payload)
			if typeof(payload) == "table" then
				HandSessionStore.applySnapshot(payload :: any)
			end
		end),
		"Disconnect"
	)

	janitor:Add(
		battleSessionEnded.OnClientEvent:Connect(function(_reason: any, endedSessionId: any)
			local currentSessionId = HandSessionStore.getBattleView().battleSessionId
			if typeof(endedSessionId) == "string" and endedSessionId ~= "" and currentSessionId ~= endedSessionId then
				return
			end
			if PERSIST_PARTY_HUD_AFTER_BATTLE and activeJanitor ~= nil then
				task.defer(restorePartyHudAfterBattleExit)
				return
			end
			task.defer(function()
				stop({ suppressServerExit = true })
			end)
		end),
		"Disconnect"
	)

	janitor:Add(function()
		MonsterWorldHud.stop()
	end)

	janitor:LinkToInstance(screenGui)
	return janitor
end

--- Mount once: explorer party plate + (**empty** battle layers until snapshots). Hooks humanoid HP when **`battleSessionId` is nil**.
function startWorldHud()
	if activeJanitor then
		return
	end
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	do
		local prevMod = script.Parent:FindFirstChild("CardHandPreview")
		if prevMod and prevMod:IsA("ModuleScript") then
			local ok, m = pcall(function()
				return require(prevMod :: ModuleScript)
			end)
			if ok and type(m) == "table" and m.stop then
				m.stop()
			end
		end
	end

	local orphan = playerGui:FindFirstChild(SCREEN_GUI_NAME)
	if orphan and orphan:IsA("ScreenGui") then
		orphan:Destroy()
	end

	local screenGui = createScreenGui(localPlayer)
	local root = ReactRoblox.createRoot(screenGui)

	root:render(React.createElement(SessionStoreContext.Provider :: any, {
		value = HandSessionStore :: any,
	}, React.createElement(HandApp)))

	HandSessionStore.resetBattle()
	syncHumanoidHpToStore()

	activeJanitor = wireRemotes(screenGui)
	activeJanitor:Add(function()
		root:unmount()
	end)

	bindHumanoidHp(activeJanitor)

	maybeApplyExplorationPartyMirror()

	MonsterWorldHud.start()
end

--- Enter / refresh battle (**reuses mount** when already showing world HUD).
local function beginBattleSession(encounterMonsterId: string?, enterHint: { [string]: any }?)
	local hint = enterHint or {}
	local battleEnterTest = ReplicatedStorage:WaitForChild("BattleEnterTest") :: RemoteEvent

	HandSessionStore.resetBattle()
	-- Keep world summon strip order visible until the first combat snapshot arrives.
	maybeApplyExplorationPartyMirror()

	if typeof(hint.initialBattleSnapshot) == "table" then
		HandSessionStore.applySnapshot(hint.initialBattleSnapshot :: any)
	end

	local suppressBattleEnter = hint.suppressBattleEnterTest == true
	if suppressBattleEnter then
		return
	end
	if encounterMonsterId and encounterMonsterId ~= "" then
		battleEnterTest:FireServer(encounterMonsterId, hint)
	else
		battleEnterTest:FireServer(nil, hint)
	end
end

function start(encounterMonsterId: string?, enterHint: { [string]: any }?)
	local hint = enterHint or {}
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	do
		local prevMod = script.Parent:FindFirstChild("CardHandPreview")
		if prevMod and prevMod:IsA("ModuleScript") then
			local ok, m = pcall(function()
				return require(prevMod :: ModuleScript)
			end)
			if ok and type(m) == "table" and m.stop then
				m.stop()
			end
		end
	end

	if activeJanitor then
		local sidValue = HandSessionStore.getBattleView().battleSessionId
		local idle = typeof(sidValue) ~= "string" or sidValue == ""
		if idle then
			beginBattleSession(encounterMonsterId, hint)
			MonsterWorldHud.start()
			return
		end
	end

	stop({ suppressServerExit = true })

	local screenGui = createScreenGui(localPlayer)
	local root = ReactRoblox.createRoot(screenGui)

	root:render(React.createElement(SessionStoreContext.Provider :: any, {
		value = HandSessionStore :: any,
	}, React.createElement(HandApp)))

	activeJanitor = wireRemotes(screenGui)
	activeJanitor:Add(function()
		root:unmount()
	end)

	bindHumanoidHp(activeJanitor)

	MonsterWorldHud.start()

	beginBattleSession(encounterMonsterId, hint)
end

--- After defeat / early exit UI: clears battle snapshot state; restores humanoid-synced **`playerHp*`** for the explorer plate.
local function exitBattleRetainPartyHud()
	if not activeJanitor then
		return
	end
	restorePartyHudAfterBattleExit()
end

--- Leave combat but keep **`CardHand`** mounted (party column + summon strips). Fires **`BattleExitTest`** unless already ending via server.
local function exitBattle()
	if not activeJanitor then
		return
	end
	local exitRemote = ReplicatedStorage:FindFirstChild("BattleExitTest")
	if exitRemote and exitRemote:IsA("RemoteEvent") then
		(exitRemote :: RemoteEvent):FireServer()
	end
	if PERSIST_PARTY_HUD_AFTER_BATTLE then
		exitBattleRetainPartyHud()
	else
		stop({ suppressServerExit = true })
	end
end

stop = function(opts: { suppressServerExit: boolean? }?)
	MonsterWorldHud.stop()

	if not (opts and opts.suppressServerExit == true) then
		local exitRemote = ReplicatedStorage:FindFirstChild("BattleExitTest")
		if exitRemote and exitRemote:IsA("RemoteEvent") then
			(exitRemote :: RemoteEvent):FireServer()
		end
	end

	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		local gui = playerGui:FindFirstChild(SCREEN_GUI_NAME)
		if gui and gui:IsA("ScreenGui") then
			gui:Destroy()
		end
	end

	if activeJanitor then
		activeJanitor:Destroy()
		activeJanitor = nil
	end

	HandSessionStore.resetBattle()
end

return {
	start = start,
	startWorldHud = startWorldHud,
	stop = stop,
	exitBattle = exitBattle,
	exitBattleRetainPartyHud = exitBattleRetainPartyHud,
}
