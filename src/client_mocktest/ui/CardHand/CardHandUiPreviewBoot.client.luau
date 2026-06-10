--[[
	Self-boot for CardHand UI preview mocktest (dev Rojo only).
	Must be named *Boot* — not `CardHandUiPreviewMocktest` (that name is the ModuleScript).

	Debug: Client Output filter `[DEBUG][CardHandUiPreviewBoot]`.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local MocktestPolicy =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))
local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))

local Log = DebugLog.scope("CardHandUiPreviewBoot")

local function policySnapshot(): { [string]: any }
	return {
		mocktestEnabled = MocktestPolicy.enabled(),
		featureEnabled = MocktestPolicy.featureEnabled(MocktestPolicy.Features.CardHandUiPreview),
		workspaceAttr = Workspace:GetAttribute("Mocktest_CardHandUiPreview"),
		isStudio = MocktestPolicy.isStudio(),
	}
end

Log:debug("bootScriptRun", "CardHandUiPreviewBoot.client started", {
	policy = policySnapshot(),
	bootPath = script:GetFullName(),
})

if not MocktestPolicy.enabled() or not MocktestPolicy.featureEnabled(MocktestPolicy.Features.CardHandUiPreview) then
	Log:warn("bootSkipped", "CardHandUiPreview disabled by MocktestPolicy", policySnapshot())
	return
end

local function requirePreviewModule(): any?
	local folder = script.Parent
	local children: { string } = {}
	for _, child in folder:GetChildren() do
		table.insert(children, child.Name .. ":" .. child.ClassName)
	end
	Log:debug("folderChildren", "ui/CardHand folder contents", {
		folderPath = folder:GetFullName(),
		children = children,
	})

	local mod = folder:FindFirstChild("CardHandUiPreviewMocktest")
	if mod and mod:IsA("ModuleScript") then
		local ok, loaded = pcall(require, mod)
		if ok then
			Log:debug("requireModuleOk", "Required CardHandUiPreviewMocktest module", {
				modulePath = mod:GetFullName(),
			})
			return loaded
		end
		Log:warn("requireModuleFailed", "require(CardHandUiPreviewMocktest) threw", {
			error = tostring(loaded),
			modulePath = mod:GetFullName(),
		})
		return nil
	end

	Log:warn("moduleMissing", "ModuleScript CardHandUiPreviewMocktest not found", {
		folderPath = folder:GetFullName(),
		children = children,
	})
	return nil
end

task.defer(function()
	Log:debug("bootDeferStart", "Waiting for PlayerScripts.Client", nil)

	local player = Players.LocalPlayer
	local ok, err = pcall(function()
		local playerScripts = player:WaitForChild("PlayerScripts")
		playerScripts:WaitForChild("Client")
	end)
	if not ok then
		Log:warn("bootDeferFailed", "PlayerScripts.Client wait failed", { error = tostring(err) })
		return
	end

	Log:debug("bootDeferClientReady", "PlayerScripts.Client ready", nil)

	local preview = requirePreviewModule()
	if preview then
		local initOk, initErr = pcall(function()
			preview.init()
		end)
		if initOk then
			Log:info("bootInitOk", "CardHandUiPreviewMocktest.init() completed", policySnapshot())
		else
			Log:warn("bootInitFailed", "preview.init() threw", { error = tostring(initErr) })
		end
	else
		Log:warn("bootNoModule", "Boot finished without preview module", policySnapshot())
	end
end)
