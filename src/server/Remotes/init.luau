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
ensureRemote("JumpForCoins", "RemoteEvent")

-- Battle mock (Keypoint v1): see Devlog/Feature/CoreLog/Keypointv1.md
ensureRemote("BattleEnterTest", "RemoteEvent")
ensureRemote("BattleExitTest", "RemoteEvent")
ensureRemote("BattleStateUpdated", "RemoteEvent")
ensureRemote("BattlePlayCard", "RemoteEvent")

return {}
