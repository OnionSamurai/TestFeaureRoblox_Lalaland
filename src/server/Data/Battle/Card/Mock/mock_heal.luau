return {
	id = "mock_heal",
	cost = 1,
	label = "Heal",
	type = "heal",
	effects = {
		{
			type = "heal_flat",
			amount = 18,
		},
		{
			type = "play_vfx",
			targetType = "self",
			vfxSetId = "TaggedVfxOrchestrator",
			sourcePath = "VFXasset/VFXset/Skills/Heal",
			includeTrail = true,
			trailSourcePath = "VFXasset/VFXset/Skills/Heal",
		},
	},
}
