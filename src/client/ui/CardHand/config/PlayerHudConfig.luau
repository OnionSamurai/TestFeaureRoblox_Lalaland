return {
	Assets = {
		OrbRing = "rbxassetid://77387668679735",
		OrbBase = "rbxassetid://88472660256076",
		OrbHighlight = "rbxassetid://138785011280193",
		ProfilePlaceholder = "rbxasset://textures/ui/GuiImagePlaceholder.png",
	},

	Colors = {
		--- Orb fill changes dynamically (low energy), but base “normal” is here.
		OrbLow = Color3.fromRGB(255, 80, 80),
		OrbNormalFill = Color3.fromRGB(200, 245, 255),

		HpTrack = Color3.fromRGB(255, 0, 4),
		HpBg = Color3.fromRGB(42, 8, 10),

		EnergyRegenFill = Color3.fromRGB(0, 255, 255),
		EnergyBg = Color3.fromRGB(10, 28, 48),
	},

	Text = {
		EnergyNumber = {
			FontFamily = "rbxasset://fonts/families/LuckiestGuy.json",
			FontWeight = Enum.FontWeight.Bold,
			FontStyle = Enum.FontStyle.Normal,
			Size = 35,
			StrokeTransparency = 1,
			Color3 = Color3.fromRGB(0, 0, 0),
		},
		HpLabel = {
			FontFamily = "rbxasset://fonts/families/SourceSansPro.json",
			FontWeight = Enum.FontWeight.Regular,
			FontStyle = Enum.FontStyle.Normal,
			Size = 36,
			StrokeTransparency = 1,
			Color3 = Color3.fromRGB(0, 0, 0),
		},
	},

	Numbers = {
		EnergyPillOverlayTransparency = 0.42,
	},
}

