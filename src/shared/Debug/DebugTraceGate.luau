--!strict
--[[
	Central **filter** for optional dev traces (prints / warns) so features do not each need a hotkey or a
	unique Workspace boolean.

	Workspace string attribute: `DebugTraceChannels`
	  - Comma-separated channel ids, e.g. `"DamageNumbers.CritWiggle,Battle.Session"`.
	  - Missing or empty = all gated traces OFF (unless a feature still reads a legacy attribute).

	Any ModuleScript (client or server):
	  local Gate = require(ReplicatedStorage.Shared.Debug.DebugTraceGate)
	  if Gate.isEnabled(Gate.Channels.DamageNumbersCritWiggle) then warn("[MyScope] ...") end

	Studio command bar:
	  game.Workspace:SetAttribute("DebugTraceChannels", "DamageNumbers.CritWiggle")

	A single mocktest key can call `Gate.toggleChannel(Gate.Channels.X)` per session instead of one key per system.

	For a proper "window" UI later: bind checkboxes to `setChannelEnabled` / `toggleChannel` and display `getCsv()`.
]]

local Workspace = game:GetService("Workspace")

local ATTRIBUTE_NAME = "DebugTraceChannels"

export type ChannelId = string

local Gate = {}

Gate.ATTRIBUTE_NAME = ATTRIBUTE_NAME

--- Stable ids for `isEnabled` / `setChannelEnabled` / `toggleChannel`.
Gate.Channels = table.freeze({
	DamageNumbersCritWiggle = "DamageNumbers.CritWiggle" :: ChannelId,
})

local lastCsv: string? = nil
local activeSet: { [string]: boolean } = {}

local function normalize(s: string): string
	return string.lower((string.gsub(string.gsub(s, "^%s+", ""), "%s+$", "")))
end

local function rebuildFromWorkspace(): ()
	local raw = Workspace:GetAttribute(ATTRIBUTE_NAME)
	local csv = if typeof(raw) == "string" then raw else ""
	lastCsv = csv
	table.clear(activeSet)
	for part in string.gmatch(csv, "[^,]+") do
		local n = normalize(part)
		if n ~= "" then
			activeSet[n] = true
		end
	end
end

local function ensureFresh(): ()
	local raw = Workspace:GetAttribute(ATTRIBUTE_NAME)
	local csv = if typeof(raw) == "string" then raw else ""
	if csv ~= lastCsv then
		rebuildFromWorkspace()
	end
end

function Gate.isEnabled(channel: ChannelId): boolean
	local key = normalize(channel)
	if key == "" then
		return false
	end
	ensureFresh()
	return activeSet[key] == true
end

function Gate.getCsv(): string
	local raw = Workspace:GetAttribute(ATTRIBUTE_NAME)
	return if typeof(raw) == "string" then raw else ""
end

function Gate.setCsv(csv: string): ()
	Workspace:SetAttribute(ATTRIBUTE_NAME, csv)
	rebuildFromWorkspace()
end

function Gate.setChannelEnabled(channel: ChannelId, on: boolean): ()
	local key = normalize(channel)
	if key == "" then
		return
	end
	local parts: { string } = {}
	for part in string.gmatch(Gate.getCsv(), "[^,]+") do
		local n = normalize(part)
		if n ~= "" and n ~= key then
			table.insert(parts, n)
		end
	end
	if on then
		table.insert(parts, key)
	end
	Gate.setCsv(table.concat(parts, ","))
end

function Gate.toggleChannel(channel: ChannelId): boolean
	local on = not Gate.isEnabled(channel)
	Gate.setChannelEnabled(channel, on)
	return on
end

return Gate
