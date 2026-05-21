local Core = require(script.Parent.GuiHierarchyScraperCore)

--- For named helpers (`Scrap.Layout()`, `Scrap("layout")`): see **`DevTools.Scrap`** sibling module.
---
--- Studio Command Bar (edit-time): there is **no** global `GuiScrape()` — Studio does not expose one.
--- Use:
---   require(game:GetService("ReplicatedStorage").DevTools.GuiCmd)()
--- Preset:
---   require(game:GetService("ReplicatedStorage").DevTools.GuiCmd)("positions")
return function(override)
	return Core.dumpFromStudioSelection(override)
end
