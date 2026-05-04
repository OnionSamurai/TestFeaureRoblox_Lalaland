local CollectionService = game:GetService("CollectionService")

local ServerRoot = script.Parent.Parent.Parent
local StateManager =
	require(ServerRoot:WaitForChild("Battle"):WaitForChild("StateManager"):WaitForChild("StateManager"))

local TAG_NAME = "base_fountain"
local PROMPT_NAME = "RestoreBattleHpPrompt"
local MAX_DISTANCE = 14

local function resolvePart(inst: Instance): BasePart?
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		if inst.PrimaryPart then
			return inst.PrimaryPart
		end
		return inst:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function getOrCreatePrompt(part: BasePart): ProximityPrompt
	local existing = part:FindFirstChild(PROMPT_NAME)
	if existing and existing:IsA("ProximityPrompt") then
		return existing
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = PROMPT_NAME
	prompt.ObjectText = "Fountain"
	prompt.ActionText = "Restore Battle HP"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = MAX_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	return prompt
end

local function restoreBattleHp(profile: any): boolean
	if not profile or type(profile.Data) ~= "table" then
		return false
	end
	local data = profile.Data
	local battle = data.Battle
	if type(battle) ~= "table" then
		battle = {}
		data.Battle = battle
	end
	local hpMax = battle.playerBattleHpMax
	if type(hpMax) ~= "number" or hpMax <= 0 then
		hpMax = 100
	end
	battle.playerBattleHpMax = hpMax
	battle.playerBattleHpCurrent = hpMax
	return true
end

local BattleFountain = {}

function BattleFountain.start(profiles: { [Player]: any })
	local function bind(inst: Instance)
		local part = resolvePart(inst)
		if not part then
			return
		end
		local prompt = getOrCreatePrompt(part)
		prompt.Triggered:Connect(function(player: Player)
			local profile = profiles[player]
			if not profile then
				return
			end
			if not restoreBattleHp(profile) then
				return
			end
			local revivedBelt = StateManager.revivePlayerBeltVitality(profile, player)
			print(
				("[BattleFountain] restored battle HP for %s; belt summons revived=%s"):format(player.Name, tostring(revivedBelt))
			)
		end)
	end

	for _, inst in CollectionService:GetTagged(TAG_NAME) do
		bind(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG_NAME):Connect(bind)
end

return BattleFountain
