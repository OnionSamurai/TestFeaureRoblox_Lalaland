--[[
	Client-side mocktest actions from DevAdmin menu (G).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DevAdminMenuActions = {}

function DevAdminMenuActions.run(key: string): { ok: boolean, code: string? }
	if key == "CardHandUiPreview" then
		local folder = script.Parent.Parent:WaitForChild("ui"):WaitForChild("CardHand")
		local preview = require(folder:WaitForChild("CardHandUiPreviewMocktest"))
		if type(preview.toggleFromMenu) == "function" then
			preview.toggleFromMenu()
			return { ok = true }
		end
		return { ok = false, code = "PREVIEW_UNAVAILABLE" }
	end

	return { ok = false, code = "UNKNOWN_CLIENT_KEY" }
end

function DevAdminMenuActions.runServer(key: string): { ok: boolean, code: string? }
	local remote = ReplicatedStorage:FindFirstChild("DevAdmin_RunMocktest")
	if not remote or not remote:IsA("RemoteFunction") then
		return { ok = false, code = "REMOTE_MISSING" }
	end
	local ok, result = pcall(function()
		return remote:InvokeServer(key)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, code = "INVOKE_FAILED" }
	end
	return result
end

return DevAdminMenuActions
