--!strict
--[[
	Server-side asset loader: InsertService models, bundle readiness, batch tiers.
]]

local InsertService = game:GetService("InsertService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Promise = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("promise"))
local AssetBundle = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("asset"):WaitForChild("AssetBundle"))

type EntityAssetDef = AssetBundle.EntityAssetDef
type LoadState = AssetBundle.LoadState

local AssetLoadService = {}

local entityRegistry: { [string]: EntityAssetDef } = {}
local entityState: { [string]: LoadState } = {}
local entityReadyPromises: { [string]: any } = {}

local assetCacheFolder: Folder? = nil
local assetIdCache: { [number]: Model } = {}
local assetIdInflight: { [number]: any } = {}
local fallbackModel: Model? = nil

local preloadRemote: RemoteEvent? = nil

local function getCacheFolder(): Folder
	if assetCacheFolder then
		return assetCacheFolder
	end
	local existing = ServerStorage:FindFirstChild("AssetLoadCache")
	if existing and existing:IsA("Folder") then
		assetCacheFolder = existing
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "AssetLoadCache"
	folder.Parent = ServerStorage
	assetCacheFolder = folder
	return folder
end

local function getFallbackModel(): Model
	if fallbackModel then
		return fallbackModel
	end
	local model = Instance.new("Model")
	model.Name = "AssetLoadFallback"

	local part = Instance.new("Part")
	part.Name = "Body"
	part.Size = Vector3.new(2, 2, 2)
	part.Color = Color3.fromRGB(255, 0, 255)
	part.Anchored = true
	part.Parent = model
	model.PrimaryPart = part

	fallbackModel = model
	return model
end

local function getPreloadRemote(): RemoteEvent
	if preloadRemote then
		return preloadRemote
	end
	local remote = ReplicatedStorage:WaitForChild("AssetPreloadManifest") :: RemoteEvent
	preloadRemote = remote
	return remote
end

local function collectClientPreloadIds(def: EntityAssetDef): { number }
	local ids: { number } = {}
	local seen: { [number]: boolean } = {}

	for _, raw in ipairs(AssetBundle.collectBundleAssetIds(def.assetBundle)) do
		local numeric = AssetBundle.parseNumericAssetId(raw)
		if numeric and not seen[numeric] then
			seen[numeric] = true
			local path = AssetBundle.resolveBundlePath(def.assetBundle, "model")
			local modelNumeric = if path then AssetBundle.parseNumericAssetId(path) else nil
			if numeric ~= modelNumeric then
				table.insert(ids, numeric)
			end
		end
	end

	return ids
end

local function fireClientPreload(player: Player?, ids: { number })
	if #ids == 0 then
		return
	end
	local remote = getPreloadRemote()
	if player then
		remote:FireClient(player, ids)
	else
		remote:FireAllClients(ids)
	end
end

local function loadModelByAssetId(assetId: number): any
	local cached = assetIdCache[assetId]
	if cached then
		return Promise.resolve(cached)
	end

	local inflight = assetIdInflight[assetId]
	if inflight then
		return inflight
	end

	local promise = Promise.new(function(resolve, reject)
		local ok, result = pcall(function()
			return InsertService:LoadAsset(assetId)
		end)
		if not ok or not result then
			reject(result or "LoadAsset failed")
			return
		end

		local root = result:GetChildren()[1]
		if not root or not root:IsA("Model") then
			result:Destroy()
			reject("LoadAsset did not return a Model")
			return
		end

		root.Name = "Asset_" .. tostring(assetId)
		root.Parent = getCacheFolder()
		assetIdCache[assetId] = root
		result:Destroy()
		resolve(root)
	end):finally(function()
		assetIdInflight[assetId] = nil
	end)

	assetIdInflight[assetId] = promise
	return promise
end

local function resolveEntityReady(entityKey: string, ready: boolean, state: LoadState)
	entityState[entityKey] = state
	local pending = entityReadyPromises[entityKey]
	entityReadyPromises[entityKey] = nil
	if pending then
		if ready then
			pending:resolve(true)
		else
			pending:reject(state)
		end
	end
end

function AssetLoadService.registerEntity(def: EntityAssetDef)
	entityRegistry[def.entityKey] = def
	if entityState[def.entityKey] == nil then
		entityState[def.entityKey] = "pending"
	end
end

function AssetLoadService.registerEntities(defs: { EntityAssetDef })
	for _, def in ipairs(defs) do
		AssetLoadService.registerEntity(def)
	end
end

function AssetLoadService.getEntityState(entityKey: string): LoadState
	return entityState[entityKey] or "pending"
end

function AssetLoadService.waitForEntityReady(entityKey: string): any
	local state = entityState[entityKey]
	if state == "ready" then
		return Promise.resolve(true)
	end
	if state == "failed" then
		return Promise.resolve(false)
	end

	local existing = entityReadyPromises[entityKey]
	if existing then
		return existing
	end

	local promise = Promise.new(function(resolve, reject)
		entityReadyPromises[entityKey] = {
			resolve = resolve,
			reject = reject,
		}
	end):andThen(function()
		return true
	end):catch(function()
		return false
	end)

	return promise
end

function AssetLoadService.ensureEntityReady(entityKey: string): any
	local def = entityRegistry[entityKey]
	if not def then
		return Promise.reject("Unknown entityKey: " .. entityKey)
	end

	local state = entityState[entityKey]
	if state == "ready" or state == "failed" then
		return AssetLoadService.waitForEntityReady(entityKey)
	end
	if state == "loading" then
		return AssetLoadService.waitForEntityReady(entityKey)
	end

	entityState[entityKey] = "loading"

	local modelPath = AssetBundle.resolveBundlePath(def.assetBundle, "model")
	local modelId = if modelPath then AssetBundle.parseNumericAssetId(modelPath) else nil

	local needsModel = false
	for _, path in ipairs(def.requiredForSpawn) do
		if path == "model" then
			needsModel = true
			break
		end
	end

	local promises: { any } = {}

	if needsModel and modelId then
		table.insert(
			promises,
			loadModelByAssetId(modelId):catch(function()
				return getFallbackModel()
			end)
		)
	end

	if #promises == 0 then
		resolveEntityReady(entityKey, true, "ready")
		return Promise.resolve(true)
	end

	return Promise.all(promises)
		:andThen(function()
			resolveEntityReady(entityKey, true, "ready")
			return true
		end)
		:catch(function()
			resolveEntityReady(entityKey, false, "failed")
			return false
		end)
end

function AssetLoadService.loadEntities(defs: { EntityAssetDef }, player: Player?)
	local preloadIds: { number } = {}
	local seen: { [number]: boolean } = {}

	local promises: { any } = {}
	for _, def in ipairs(defs) do
		AssetLoadService.registerEntity(def)
		table.insert(promises, AssetLoadService.ensureEntityReady(def.entityKey))

		for _, numeric in ipairs(collectClientPreloadIds(def)) do
			if not seen[numeric] then
				seen[numeric] = true
				table.insert(preloadIds, numeric)
			end
		end
	end

	return Promise.all(promises):andThen(function()
		fireClientPreload(player, preloadIds)
		return true
	end)
end

function AssetLoadService.loadCoreBatch(defs: { EntityAssetDef })
	local coreDefs: { EntityAssetDef } = {}
	for _, def in ipairs(defs) do
		if AssetBundle.isCoreEntity(def) then
			table.insert(coreDefs, def)
		end
	end
	return AssetLoadService.loadEntities(coreDefs, nil)
end

function AssetLoadService.loadProfileBatch(player: Player, entityKeys: { string })
	local defs: { EntityAssetDef } = {}
	for _, entityKey in ipairs(entityKeys) do
		local def = entityRegistry[entityKey]
		if def and AssetBundle.isProfileEntity(def) then
			table.insert(defs, def)
		end
	end
	return AssetLoadService.loadEntities(defs, player)
end

function AssetLoadService.loadZoneBatch(player: Player?, zoneId: string)
	local defs: { EntityAssetDef } = {}
	for _, def in pairs(entityRegistry) do
		if AssetBundle.entityMatchesZone(def, zoneId) then
			table.insert(defs, def)
		end
	end
	return AssetLoadService.loadEntities(defs, player)
end

function AssetLoadService.cloneCachedModel(entityKey: string): Model?
	local def = entityRegistry[entityKey]
	if not def then
		return nil
	end

	local modelPath = AssetBundle.resolveBundlePath(def.assetBundle, "model")
	local modelId = if modelPath then AssetBundle.parseNumericAssetId(modelPath) else nil
	if modelId and assetIdCache[modelId] then
		return assetIdCache[modelId]:Clone()
	end

	return getFallbackModel():Clone()
end

return AssetLoadService
