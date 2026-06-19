--[[
	Client mocktest bootstrap (dev Rojo tree only — omitted from production.project.json).
	Starts gated mocktest systems that need a single entry point.

	Per-feature off: Workspace `Mocktest_<FeatureKey>` = false (see `MocktestPolicy`).
	Other `*.client.luau` scripts under category folders self-boot when gated.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local function requireModuleUnder(parent: Instance, moduleName: string): any?
	local child = parent:FindFirstChild(moduleName)
	if child and child:IsA("ModuleScript") then
		return require(child)
	end
	warn(("[MocktestEntry.client] ModuleScript %s not found under %s"):format(moduleName, parent:GetFullName()))
	return nil
end

--- Set `true` to mount CardHand UI preview on client load (Studio UI iteration).
local AUTOSTART_CARD_HAND_UI_PREVIEW = false

if not MocktestPolicy.enabled() then
	return
end

-- Dev admin menu (G): `admin/DevAdminMenuBoot.client.luau`

-- CardHand UI preview: `ui/CardHand/CardHandUiPreviewBoot.client.luau` wires **L** via init().
if AUTOSTART_CARD_HAND_UI_PREVIEW and MocktestPolicy.featureEnabled(MocktestPolicy.Features.CardHandUiPreview) then
	local cardHandFolder = script.Parent:WaitForChild("ui"):WaitForChild("CardHand")
	local preview = requireModuleUnder(cardHandFolder, "CardHandUiPreviewMocktest")
	if preview then
		preview.init()
		task.defer(preview.start)
	end
end
