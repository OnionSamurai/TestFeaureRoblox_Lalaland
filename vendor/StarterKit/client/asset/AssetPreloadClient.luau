--!strict
--[[
	Client-side preload worker for textures, sounds, and animation assets.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local AssetPreloadClient = {}

local janitor: any = nil
local preloaded: { [number]: boolean } = {}
local started = false

local function preloadAssetIds(ids: { number })
	local pending: { number } = {}
	for _, assetId in ipairs(ids) do
		if not preloaded[assetId] then
			preloaded[assetId] = true
			table.insert(pending, assetId)
		end
	end
	if #pending == 0 then
		return
	end

	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync(pending)
		end)
	end)
end

function AssetPreloadClient.start()
	if started then
		return
	end
	started = true
	janitor = Janitor.new()

	local remote = ReplicatedStorage:WaitForChild("AssetPreloadManifest") :: RemoteEvent
	janitor:Add(remote.OnClientEvent:Connect(function(ids: { number })
		if typeof(ids) ~= "table" then
			return
		end
		preloadAssetIds(ids)
	end), "Disconnect")
end

return AssetPreloadClient
