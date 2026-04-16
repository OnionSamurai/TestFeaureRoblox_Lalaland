--!strict

local Effects = script.Parent:WaitForChild("Effects")

local EffectRegistry = {
	heal_flat = require(Effects:WaitForChild("heal_flat")),
	heal_missing_pct = require(Effects:WaitForChild("heal_missing_pct")),
	cure_debuff = require(Effects:WaitForChild("cure_debuff")),
	play_vfx = require(Effects:WaitForChild("play_vfx")),
}

return EffectRegistry
