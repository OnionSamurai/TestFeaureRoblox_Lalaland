--[[
	RemoteEvent/RemoteFunction creation.
	Central place to track all remotes. Create early so clients can find them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local function ensureRemote(name: string, className: "RemoteEvent" | "RemoteFunction")
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing then
		return existing
	end

	local remote = Instance.new(className)
	remote.Name = name
	remote.Parent = ReplicatedStorage
	return remote
end

-- Economy remotes (bootstrap/Economy/Coin.luau)
ensureRemote("CoinsUpdated", "RemoteEvent")
ensureRemote("GetCoins", "RemoteFunction")
ensureRemote("MonsterRewardsEarned", "RemoteEvent")
ensureRemote("InventoryUpdated", "RemoteEvent")
ensureRemote("GetInventory", "RemoteFunction")

-- Battle mock (Keypoint v1): see Devlog/Product/Feature/CoreLog/Keypointv1.md
ensureRemote("BattleEnterTest", "RemoteEvent")
ensureRemote("BattleExitTest", "RemoteEvent")
ensureRemote("BattleStateUpdated", "RemoteEvent")
ensureRemote("BattleSessionEnded", "RemoteEvent")
ensureRemote("BattlePlayCard", "RemoteEvent")
ensureRemote("BattleSwitchSummon", "RemoteEvent")
ensureRemote("BattleCastSpell", "RemoteEvent")
ensureRemote("BattleDamageViz", "RemoteEvent")
ensureRemote("BattlePlayVfx", "RemoteEvent")
ensureRemote("BattleDebugEvent", "RemoteEvent")
ensureRemote("BattleEngageStateUpdated", "RemoteEvent")
ensureRemote("BattleradiusProximityRaceResult", "RemoteEvent")
ensureRemote("BattleradiusProximityWinnerBattle", "RemoteEvent")
ensureRemote("BattleRadiusSpawnMocktest", "RemoteEvent")
ensureRemote("MocktestKillActiveSummonSwitch", "RemoteEvent")

-- Summon roster (owned + belt + active companion).
ensureRemote("SummonRosterStateUpdated", "RemoteEvent")
ensureRemote("GetSummonRosterState", "RemoteFunction")
ensureRemote("SummonRosterSetBelt", "RemoteEvent")

-- VFX dispatch (kit / PlayVfx pipeline)
ensureRemote("PlayVfx", "RemoteEvent")

-- Dev Admin Menu (G - mocktest tree)
ensureRemote("DevAdmin_RequestPanel", "RemoteFunction")
ensureRemote("DevAdmin_RunServerMocktest", "RemoteFunction")

-- Live admin (operator panel). Handlers: bootstrap/LiveAdmin/LiveAdminNetwork.luau
ensureRemote("Admin_RequestPanel", "RemoteFunction")
ensureRemote("Admin_ApplyModifier", "RemoteFunction")

-- Cloud VFX bundles (server InsertService -> ReplicatedStorage). Handlers: bootstrap/VfxBundleLoadNetwork.luau
ensureRemote("VfxEnsureBundle", "RemoteFunction")
ensureRemote("VfxInvalidateBundle", "RemoteFunction")

return {}
