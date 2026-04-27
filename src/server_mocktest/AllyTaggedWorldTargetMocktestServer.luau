--!strict
--[[
	Dev-only: resolves "ally" plays aimed at self with a world anchor (tagged ally proxy).
	Not present in production.project.json — production builds never load this module.

	Contract (no extra wire flags): selectionKind "ally", allyUserId == caster,
	allyIsHumanoid == false, allyWorldCenter set. Gated by MocktestPolicy.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MocktestPolicy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("config"):WaitForChild("MocktestPolicy"))

local function allowAlly(allowKinds: { [string]: boolean }?): boolean
	if not allowKinds then
		return true
	end
	return allowKinds.ally == true
end

local M = {}

function M.tryResolveTaggedAllyWorldFromRequest(params: any): any?
	if not MocktestPolicy.enabled() then
		return nil
	end
	local req = params.targetRequest
	if typeof(req) ~= "table" then
		return nil
	end
	if req.selectionKind ~= "ally" then
		return nil
	end
	if not allowAlly(params.allowKinds) then
		return nil
	end
	if req.allyUserId ~= params.sourcePlayer.UserId then
		return nil
	end
	if req.allyIsHumanoid ~= false then
		return nil
	end
	if typeof(req.allyWorldCenter) ~= "Vector3" then
		return nil
	end
	return {
		kind = "ally",
		allyUserId = params.sourcePlayer.UserId,
		allyWorldCenter = req.allyWorldCenter,
		allyIsHumanoid = false,
	}
end

return M
