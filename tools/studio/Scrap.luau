--[[
	Readable presets for `GuiHierarchyScraperCore.dumpFromStudioSelection`
	(sync → `ReplicatedStorage.DevTools.Scrap`).

	Command Bar examples (Explorer: select Frame / ScreenGui):

	  local Scrap = require(game:GetService("ReplicatedStorage").DevTools.Scrap)
	  Scrap.Layout()
	  Scrap.Positions()

	One-liner callable (string or `{ profile = ... }` table):

	  require(game:GetService("ReplicatedStorage").DevTools.Scrap)("layout")

	There is **no** global `Scrap` until you assign e.g.
	  Scrap = require(...)
	then **`Scrap.Layout()`** reads like natural language (not `Scrap(Layout)` unless `Layout`
	is a variable you defined yourself).
]]

local Core = require(script.Parent.GuiHierarchyScraperCore)

local NAME_RESOLVE: { [string]: string } = {
	layout = "layout",
	positions = "positions",
	full = "full",
	minimal = "minimal",
	tune = "tune",
	fullhud = "fullHud",
	layoutbranch = "layoutBranch",
	positionsbranch = "positionsBranch",
	minimalbranch = "minimalBranch",
	tunebranch = "tuneBranch",
	fullHud = "fullHud",
	layoutBranch = "layoutBranch",
	positionsBranch = "positionsBranch",
	minimalBranch = "minimalBranch",
	tuneBranch = "tuneBranch",
}

local function normalizePreset(name: string): string
	local low = string.lower(name)
	local resolved = NAME_RESOLVE[name] or NAME_RESOLVE[low]
	return resolved or low
end

local function go(spec: any)
	Core.dumpFromStudioSelection(spec)
end

local export = {}

function export.Layout()
	go("layout")
end

function export.Positions()
	go("positions")
end

--- Whole-screen preset (`fullHud`).
function export.Full()
	go("full")
end

function export.Minimal()
	go("minimal")
end

function export.Tune()
	go("tune")
end

function export.FullHud()
	go("fullHud")
end

function export.LayoutBranch()
	go("layoutBranch")
end

function export.PositionsBranch()
	go("positionsBranch")
end

function export.MinimalBranch()
	go("minimalBranch")
end

setmetatable(export :: any, {
	--- `Scrap("layout")`, `Scrap("Layout")`, or `Scrap({ profile = ... })`
	__call = function(_, spec: any)
		if typeof(spec) == "string" then
			go(normalizePreset(spec :: string))
		else
			go(spec)
		end
	end,
})

return export
