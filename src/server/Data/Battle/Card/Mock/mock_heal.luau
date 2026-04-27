return {
	id = "mock_heal",
	cost = 1,
	label = "Heal",
	type = "heal",
	targetMode = "Self+Allies",
	effects = {
		{
			type = "heal_flat",
			amount = 18,
		},
		{
			type = "play_vfx",
			targetType = "self",
			vfxSetId = "TaggedVfxOrchestrator",
			sourcePath = "Assets/VFXs/VFXset/Skills/Heal",
			includeTrail = true,
			trailSourcePath = "Assets/VFXs/VFXset/Skills/Heal",
		},
	},
}
