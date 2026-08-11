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

-- VFX dispatch (server authoritative trigger → client playback)
ensureRemote("PlayVfx", "RemoteEvent")

-- Dev Admin Menu (G — mocktest tree)
ensureRemote("DevAdmin_RequestPanel", "RemoteFunction")
ensureRemote("DevAdmin_RunServerMocktest", "RemoteFunction")

-- Live Admin (] — production operator panel)
ensureRemote("Admin_RequestPanel", "RemoteFunction")

-- Asset preload manifest (server → client ContentProvider batch)
ensureRemote("AssetPreloadManifest", "RemoteEvent")

return {}
