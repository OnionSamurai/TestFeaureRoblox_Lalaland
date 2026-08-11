--!strict
--[[
	Shared asset bundle types and pure helpers.
]]

export type AssetBundle = {
	model: string?,
	anims: { [string]: string }?,
	vfx: { [string]: string }?,
	sfx: { [string]: string }?,
	icon: string?,
}

export type EntityAssetDef = {
	entityKey: string,
	assetBundle: AssetBundle,
	requiredForSpawn: { string },
	batchTags: { string },
}

export type LoadState = "pending" | "loading" | "ready" | "failed"

export type BatchTier = "core" | "profile" | "zone"

local PLACEHOLDER_NUMERIC_ID = 0

local function parseNumericAssetId(raw: string | number?): number?
	if raw == nil then
		return nil
	end
	if typeof(raw) == "number" then
		return if raw > 0 then raw else nil
	end
	local text = raw :: string
	local digits = string.match(text, "(%d+)")
	if not digits then
		return nil
	end
	local numeric = tonumber(digits)
	if numeric == nil or numeric <= 0 then
		return nil
	end
	return numeric
end

local function isPlaceholderAssetId(raw: string | number?): boolean
	if raw == nil then
		return true
	end
	if typeof(raw) == "number" then
		return raw <= 0
	end
	return parseNumericAssetId(raw) == nil
end

local function resolveBundlePath(bundle: AssetBundle, path: string): string?
	local head, tail = string.match(path, "^([^%.]+)%.(.+)$")
	if head and tail then
		if head == "anims" and bundle.anims then
			return bundle.anims[tail]
		end
		if head == "vfx" and bundle.vfx then
			return bundle.vfx[tail]
		end
		if head == "sfx" and bundle.sfx then
			return bundle.sfx[tail]
		end
		return nil
	end

	if path == "model" then
		return bundle.model
	end
	if path == "icon" then
		return bundle.icon
	end
	return nil
end

local function collectBundleAssetIds(bundle: AssetBundle): { string }
	local ids: { string } = {}

	local function push(raw: string?)
		if raw and not isPlaceholderAssetId(raw) then
			table.insert(ids, raw)
		end
	end

	push(bundle.model)
	push(bundle.icon)

	local function walk(group: { [string]: string }?)
		if not group then
			return
		end
		for _, raw in pairs(group) do
			push(raw)
		end
	end

	walk(bundle.anims)
	walk(bundle.vfx)
	walk(bundle.sfx)

	return ids
end

local function collectRequiredAssetIds(bundle: AssetBundle, requiredForSpawn: { string }): { string }
	local ids: { string } = {}
	for _, path in ipairs(requiredForSpawn) do
		local raw = resolveBundlePath(bundle, path)
		if raw and not isPlaceholderAssetId(raw) then
			table.insert(ids, raw)
		end
	end
	return ids
end

local function hasBatchTag(batchTags: { string }, tag: string): boolean
	for _, entry in ipairs(batchTags) do
		if entry == tag then
			return true
		end
	end
	return false
end

local function isCoreEntity(def: EntityAssetDef): boolean
	return hasBatchTag(def.batchTags, "core")
end

local function isProfileEntity(def: EntityAssetDef): boolean
	return hasBatchTag(def.batchTags, "profile")
end

local function getZoneIdsFromTags(batchTags: { string }): { string }
	local zoneIds: { string } = {}
	for _, tag in ipairs(batchTags) do
		local zoneId = string.match(tag, "^zone:(.+)$")
		if zoneId then
			table.insert(zoneIds, zoneId)
		end
	end
	return zoneIds
end

local function entityMatchesZone(def: EntityAssetDef, zoneId: string): boolean
	return hasBatchTag(def.batchTags, "zone:" .. zoneId)
end

return {
	PLACEHOLDER_NUMERIC_ID = PLACEHOLDER_NUMERIC_ID,
	parseNumericAssetId = parseNumericAssetId,
	isPlaceholderAssetId = isPlaceholderAssetId,
	resolveBundlePath = resolveBundlePath,
	collectBundleAssetIds = collectBundleAssetIds,
	collectRequiredAssetIds = collectRequiredAssetIds,
	hasBatchTag = hasBatchTag,
	isCoreEntity = isCoreEntity,
	isProfileEntity = isProfileEntity,
	getZoneIdsFromTags = getZoneIdsFromTags,
	entityMatchesZone = entityMatchesZone,
}
