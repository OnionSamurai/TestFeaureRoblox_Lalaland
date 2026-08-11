--!strict
--[[
	Client Run dispatch for Dev Admin Menu (G).
]]

local DevAdminMenuActions = {}

function DevAdminMenuActions.run(key: string): { ok: boolean, code: string? }
	if key == "TestVfxClick" then
		return { ok = false, code = "info_only" }
	end
	return { ok = false, code = "unknown_key" }
end

function DevAdminMenuActions.runServer(key: string): { ok: boolean, code: string? }
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local remote = ReplicatedStorage:FindFirstChild("DevAdmin_RunServerMocktest")
	if not remote or not remote:IsA("RemoteFunction") then
		return { ok = false, code = "no_remote" }
	end
	local ok, result = pcall(function()
		return (remote :: RemoteFunction):InvokeServer(key)
	end)
	if not ok or type(result) ~= "table" then
		return { ok = false, code = "invoke_failed" }
	end
	return result
end

return DevAdminMenuActions
