--!strict
--[[
	Cloud VFX mocktest panel — bundle status, play heal, reload cache.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))

local Kit = require(
	script.Parent.Parent.Parent:WaitForChild("Client"):WaitForChild("ui"):WaitForChild("AdminShell"):WaitForChild("AdminPanelKit")
)
local VfxCloudBundleRegistry =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("VfxCloudBundleRegistry"))

local ClientRoot = script.Parent.Parent.Parent:WaitForChild("Client")
local VfxBundleLoadService = require(ClientRoot:WaitForChild("vfx"):WaitForChild("VfxBundleLoadService"))

local Actions = require(script.Parent:WaitForChild("VfxCloudHarnessActions"))
local Store = require(script.Parent:WaitForChild("VfxCloudHarnessStore"))

local T = Kit.Tokens

local function useStore()
	local snapshot, setSnapshot = React.useState(Store.get())
	React.useEffect(function()
		return Store.subscribe(function()
			setSnapshot(Store.get())
		end)
	end, {})
	return snapshot
end

local function VfxCloudHarnessApp()
	local snap = useStore()
	local healPath = Actions.healSourcePath()

	local function closePanel()
		Store.set({ open = false, statusMessage = nil, statusOk = nil })
	end

	if not snap.open then
		return nil
	end

	local statusLine = VfxBundleLoadService.getStatusLine(healPath)
	local registry = VfxCloudBundleRegistry
	local cloudOn = registry.useCloudBundles
	local rsFallback = registry.fallbackToReplicatedStorage

	local body = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP),
		}),
		Pad = React.createElement("UIPadding", {
			PaddingTop = UDim.new(0, T.GAP_SM),
			PaddingBottom = UDim.new(0, T.GAP_SM),
			PaddingLeft = UDim.new(0, T.GAP_SM),
			PaddingRight = UDim.new(0, T.GAP_SM),
		}),
		Intro = Kit.sectionLabel({
			layoutOrder = 1,
			text = "Server InsertService → ReplicatedStorage. Output filter: [VfxSpawn]. Disable: Workspace Debug_VfxSpawn=false",
		}),
		Status = React.createElement("TextLabel", {
			LayoutOrder = 2,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Font = T.FONT_BODY,
			TextSize = 12,
			TextColor3 = T.COL_MUTED,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = true,
			Text = ("Load: %s\nCloud=%s · RS fallback=%s\n%s"):format(
				snap.healLoadState,
				tostring(cloudOn),
				tostring(rsFallback),
				statusLine
			),
		}),
		Play = Kit.primaryButton({
			layoutOrder = 3,
			text = "Play Heal at character",
			onClick = function()
				local result = Actions.playHealAtCharacter()
				if result.ok then
					Store.set({
						statusMessage = if result.code == "QUEUED"
							then "Heal queued (server loading bundle…)"
							else "Played Heal orchestrator",
						statusOk = true,
					})
				else
					Store.set({
						statusMessage = ("Play failed: %s"):format(tostring(result.code)),
						statusOk = false,
					})
				end
			end,
		}),
		Preload = Kit.ghostButton({
			layoutOrder = 4,
			text = "Preload Heal cloud",
			onClick = function()
				Actions.preloadHeal()
				Store.set({ statusMessage = "Preload requested (server)", statusOk = true })
			end,
		}),
		Reload = Kit.ghostButton({
			layoutOrder = 5,
			text = "Reload cloud cache",
			onClick = function()
				Actions.reloadCloudHeal(function()
					Store.set({ statusMessage = "Cloud cache reloaded", statusOk = true })
				end)
				Store.set({ statusMessage = "Reloading…", statusOk = nil })
			end,
		}),
	}

	local footer = {
		Layout = React.createElement("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, T.GAP_SM),
		}),
		Status = Kit.statusBar({
			layoutOrder = 1,
			text = snap.statusMessage or "Use Play to fire TaggedVfxOrchestrator + trail fan-out.",
			ok = snap.statusOk,
		}),
		Close = Kit.ghostButton({
			layoutOrder = 2,
			text = "Close panel",
			onClick = closePanel,
		}),
	}

	return Kit.shell({
		name = "VfxCloudHarnessRoot",
		title = "Cloud VFX Harness",
		hint = "Mocktest · Heal bundle compose test",
		anchor = Vector2.new(1, 0),
		position = UDim2.new(1, -20, 0, 20),
		onClose = closePanel,
		body = body,
		footer = footer,
	})
end

return VfxCloudHarnessApp
