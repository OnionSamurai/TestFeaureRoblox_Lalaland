--[[
	Temporary mocktest input for summon switching (dev tree only).

	**Two server paths (by design):**
	| Mode | `BattleSwitchSummon` payload | Server | Cost / gates |
	|------|------------------------------|--------|----------------|
	| **Battle** | Summon **entity** id `sum_…` (bench slot) | `BattleSession:trySwitchSummon` | Energy + **6s switch cooldown** |
	| **Overworld (OOB)** | Summon **def** id `summon_…` | Profile `Battle.activeSummonId` | None; **no-op** if profile already that def |

	OOB **J** cycles `DEFAULT_DEV_ROSTER` in order. `oobCycleIndex` starts at **0** so the first press
	sends roster **[1]** (fox), not **[2]** (ice). You still get a **no-op** if your saved profile
	`activeSummonId` already matches that def (server prints `overworld switch: no-op`).

	Keys:
	- J: in battle → bench[1] entity (skipped while `switchCooldownRemaining` > 0); OOB → cycle def ids
	- 1–3: battle → entity for roster slot; OOB → def for slot / default roster

	World models: `SummonWorldVisuals` + `SummonVisualSmoother`.

	**Disable without removing script:** Workspace attribute `Mocktest_SummonSwitch` = false
	(see `MocktestPolicy.featureEnabled`).
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local handSessionStore = require(
	script.Parent.Parent:WaitForChild("Client"):WaitForChild("ui"):WaitForChild("CardHand"):WaitForChild("HandSessionStore")
)

local REMOTE_NAME = "BattleSwitchSummon"
local KEY_CYCLE = Enum.KeyCode.J
local KEY_TO_SLOT = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
}
local INPUT_COOLDOWN = 0.2

--- Matches server `PlayerProfileSheet` / Profile template when HandStore has no roster (out of battle).
local DEFAULT_DEV_ROSTER = { "summon_starter_fox", "summon_ice_sprite", "summon_stone_wisp" }
--- Start at 0 so first J does `(0 % n) + 1` → 1 (fox). Starting at 1 made first press slot **2** (ice),
--- which often matched an already-saved profile → confusing overworld no-op.
local oobCycleIndex = 0

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.SummonSwitch) then
	return
end

local remote = ReplicatedStorage:WaitForChild(REMOTE_NAME) :: RemoteEvent
local janitor = Janitor.new()
local lastFireAt = 0
local lastActiveEntityId: string? = nil

local function canFire(): boolean
	local now = os.clock()
	if now - lastFireAt < INPUT_COOLDOWN then
		return false
	end
	lastFireAt = now
	return true
end

local function fireSwitch(targetId: string)
	if targetId == "" then
		print("[SummonSwitchMocktest] skip: empty target id")
		return
	end
	if not canFire() then
		print("[SummonSwitchMocktest] skip: input cooldown")
		return
	end
	print(("[SummonSwitchMocktest] fire switch -> %s"):format(targetId))
	remote:FireServer(HttpService:GenerateGUID(false), targetId)
end

local function switchToNextBench()
	local view = handSessionStore.getBattleView()
	if not view.battleSessionId then
		oobCycleIndex = (oobCycleIndex % #DEFAULT_DEV_ROSTER) + 1
		local defId = DEFAULT_DEV_ROSTER[oobCycleIndex]
		print(("[SummonSwitchMocktest] OOB cycle -> def %s"):format(defId))
		fireSwitch(defId)
		return
	end

	local bench = view.benchSummonEntityIds
	if not bench or #bench == 0 then
		print(
			("[SummonSwitchMocktest] no bench target. roster=%d summons=%d active=%s"):format(
				if view.rosterSummonDefIds then #view.rosterSummonDefIds else 0,
				if view.summons then #view.summons else 0,
				tostring(view.activeSummonEntityId)
			)
		)
		return
	end
	local cd = view.switchCooldownRemaining or 0
	if cd > 0.05 then
		print(("[SummonSwitchMocktest] skip: battle switch cooldown %.1fs left (server rejects until 0)"):format(cd))
		return
	end
	print(("[SummonSwitchMocktest] J pressed. bench[1]=%s"):format(bench[1]))
	fireSwitch(bench[1])
end

local function switchToSlot(slot: number)
	local view = handSessionStore.getBattleView()
	if not view.battleSessionId then
		local roster = view.rosterSummonDefIds
		local defId = if roster and roster[slot] and roster[slot] ~= "" then roster[slot] else DEFAULT_DEV_ROSTER[slot]
		if type(defId) ~= "string" or defId == "" then
			print(("[SummonSwitchMocktest] OOB slot %d invalid"):format(slot))
			return
		end
		print(("[SummonSwitchMocktest] OOB slot %d -> def %s"):format(slot, defId))
		fireSwitch(defId)
		return
	end

	local roster = view.rosterSummonDefIds
	if not roster or slot < 1 or slot > #roster then
		print(("[SummonSwitchMocktest] slot %d invalid for roster size %d"):format(slot, if roster then #roster else 0))
		return
	end
	local targetDefId = roster[slot]
	if type(targetDefId) ~= "string" or targetDefId == "" then
		return
	end

	local activeEntityId = view.activeSummonEntityId
	local targetEntityId = nil :: string?
	for _, row in view.summons do
		if row.summonDefId == targetDefId then
			targetEntityId = row.summonEntityId
			if row.summonEntityId ~= activeEntityId then
				break
			end
		end
	end
	if not targetEntityId or targetEntityId == activeEntityId then
		print(
			("[SummonSwitchMocktest] slot %d no switch target (defId=%s active=%s resolved=%s)"):format(
				slot,
				targetDefId,
				tostring(activeEntityId),
				tostring(targetEntityId)
			)
		)
		return
	end
	print(("[SummonSwitchMocktest] slot %d -> entity %s"):format(slot, targetEntityId))
	local cd = view.switchCooldownRemaining or 0
	if cd > 0.05 then
		print(("[SummonSwitchMocktest] skip: battle switch cooldown %.1fs left"):format(cd))
		return
	end
	fireSwitch(targetEntityId)
end

janitor:Add(game:GetService("RunService").RenderStepped:Connect(function()
	local view = handSessionStore.getBattleView()
	local cur = view.activeSummonEntityId
	if cur ~= lastActiveEntityId then
		lastActiveEntityId = cur
		print(
			("[SummonSwitchMocktest] active changed -> %s | bench=%d | cooldown=%.2f | cost=%d"):format(
				tostring(cur),
				if view.benchSummonEntityIds then #view.benchSummonEntityIds else 0,
				view.switchCooldownRemaining or 0,
				view.switchEnergyCost or 0
			)
		)
	end
end), "Disconnect")

janitor:Add(UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessedEvent: boolean)
	if gameProcessedEvent then
		return
	end
	if input.KeyCode == KEY_CYCLE then
		switchToNextBench()
		return
	end
	local slot = KEY_TO_SLOT[input.KeyCode]
	if slot then
		switchToSlot(slot)
	end
end), "Disconnect")

janitor:LinkToInstance(script)

print("[SummonSwitchMocktest] loaded. Keys: J / 1–3 (battle=entity, OOB=def id)")
