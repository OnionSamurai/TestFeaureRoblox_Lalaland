--[[
	Critical damage number wiggle — optional Client Output trace (preset vs spawn options vs merged).

	Lives under **Shared** so `Client.DamageNumbers` can `require` it without relying on Rojo sibling layout
	(some trees expose `DamageNumbers` as a script under `Client` with no `CritWiggleDebugTrace` child).

	---------------------------------------------------------------------------
	Preferred: shared trace **filter** (one attribute, many features)
	---------------------------------------------------------------------------
	Workspace attribute `DebugTraceChannels` (string), comma-separated, e.g.:
	  "DamageNumbers.CritWiggle"
	Include multiple: "DamageNumbers.CritWiggle,Battle.SomethingElse"

	From code (any ModuleScript):
	  local Gate = require(ReplicatedStorage.Shared.Debug.DebugTraceGate)
	  Gate.setChannelEnabled(Gate.Channels.DamageNumbersCritWiggle, true)

	Console:
	  game.Workspace:SetAttribute("DebugTraceChannels", "DamageNumbers.CritWiggle")

	---------------------------------------------------------------------------
	Mocktest: press **V** — toggles this channel via `DebugTraceGate` (prints ON/OFF + current CSV).

	Legacy (still honored if set): Workspace boolean `Debug_DamageNumberCritWiggle`.
	Using `setEnabled` / `toggle` clears the legacy attribute so only the CSV filter applies.
	---------------------------------------------------------------------------
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local DebugTraceGate = require(script.Parent:WaitForChild("DebugTraceGate"))

local LEGACY_ATTRIBUTE = "Debug_DamageNumberCritWiggle"

local function legacyIsEnabled(): boolean
	local v = Workspace:GetAttribute(LEGACY_ATTRIBUTE)
	if v == true then
		return true
	end
	if typeof(v) == "number" and v ~= 0 then
		return true
	end
	if typeof(v) == "string" then
		local s = string.lower(v :: string)
		return s == "true" or s == "1" or s == "yes"
	end
	return false
end

local function isEnabled(): boolean
	if DebugTraceGate.isEnabled(DebugTraceGate.Channels.DamageNumbersCritWiggle) then
		return true
	end
	return legacyIsEnabled()
end

local function setEnabled(on: boolean): ()
	Workspace:SetAttribute(LEGACY_ATTRIBUTE, nil)
	DebugTraceGate.setChannelEnabled(DebugTraceGate.Channels.DamageNumbersCritWiggle, on)
end

--- Flips this channel via `DebugTraceGate`; clears legacy attribute. Returns new on/off.
local function toggle(): boolean
	Workspace:SetAttribute(LEGACY_ATTRIBUTE, nil)
	return DebugTraceGate.toggleChannel(DebugTraceGate.Channels.DamageNumbersCritWiggle)
end

return {
	--- Prefer `DebugTraceGate.Channels.DamageNumbersCritWiggle` in new code.
	TRACE_CHANNEL = DebugTraceGate.Channels.DamageNumbersCritWiggle,
	LEGACY_ATTRIBUTE_NAME = LEGACY_ATTRIBUTE,
	GATE_ATTRIBUTE_NAME = DebugTraceGate.ATTRIBUTE_NAME,
	isEnabled = isEnabled,
	setEnabled = setEnabled,
	toggle = toggle,
}
