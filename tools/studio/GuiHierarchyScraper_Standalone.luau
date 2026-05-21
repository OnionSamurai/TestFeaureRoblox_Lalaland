--[[
	Optional Command Bar snippet (**not** a global — `GuiScrape()` alone will error).

	Prefer: history (↑) to rerun this same `require(...)` line.

	Explorer: click the Frame (or ScreenGui); default preset dumps **that instance’s subtree**.
]]
require(game:GetService("ReplicatedStorage"):WaitForChild("DevTools"):WaitForChild("GuiCmd") :: ModuleScript)()
