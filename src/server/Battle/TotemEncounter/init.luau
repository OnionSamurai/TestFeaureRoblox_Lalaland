--[[
	When Rojo syncs TotemEncounter/, this file becomes the *body* of ModuleScript TotemEncounter.
	`script` is that module; children: Director, TotemRegistry, TotemLogic, TotemBattleMutator.
]]

local director = script:FindFirstChild("Director")
assert(director, "[TotemEncounter] child ModuleScript Director missing")
return require(director)
