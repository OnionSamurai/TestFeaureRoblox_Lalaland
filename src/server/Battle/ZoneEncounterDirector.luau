--[[
	Legacy module path: forwards to TotemEncounter (Rojo: folder+init.luau becomes ModuleScript "TotemEncounter", not a child named "init").
]]

local totemEncounter = script.Parent:FindFirstChild("TotemEncounter")
assert(totemEncounter, "[ZoneEncounterDirector] Battle.TotemEncounter missing (sync Rojo)")
return require(totemEncounter)
