--!strict

local RunService = game:GetService("RunService")

local LiveAdminConfig = require(script.Parent.Parent.Parent:WaitForChild("config"):WaitForChild("LiveAdminConfig"))

export type Action = "OpenPanel" | "ApplyModifier" | "SpawnMonster" | "SpawnSummon" | "SetWorldEvent"

local FULL_CAPS: LiveAdminConfig.ActionCaps = {
	OpenPanel = true,
	ApplyModifier = true,
	SpawnMonster = true,
	SpawnSummon = true,
	SetWorldEvent = true,
}

local LiveAdminPolicy = {}

local function isUserExperienceOwner(player: Player): boolean
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

local function isGroupOperator(player: Player): boolean
	if game.CreatorType ~= Enum.CreatorType.Group then
		return false
	end
	local minRank = LiveAdminConfig.GROUP_MIN_RANK
	if type(minRank) ~= "number" then
		minRank = 255
	end
	local ok, rank = pcall(function()
		return player:GetRankInGroup(game.CreatorId)
	end)
	return ok and type(rank) == "number" and rank >= minRank
end

local function capsFor(player: Player): LiveAdminConfig.ActionCaps?
	local explicit = LiveAdminConfig.ALLOWED_USER_IDS[player.UserId]
	if explicit then
		return explicit
	end
	if LiveAdminConfig.ALLOW_EXPERIENCE_OWNER then
		if isUserExperienceOwner(player) or isGroupOperator(player) then
			return FULL_CAPS
		end
	end
	if LiveAdminConfig.ALLOW_IN_STUDIO and RunService:IsStudio() then
		return FULL_CAPS
	end
	return nil
end

function LiveAdminPolicy.may(player: Player, action: Action): boolean
	local caps = capsFor(player)
	if not caps then
		return false
	end
	local allowed = caps[action]
	if allowed == nil then
		return action == "OpenPanel"
	end
	return allowed == true
end

function LiveAdminPolicy.isOperator(player: Player): boolean
	return capsFor(player) ~= nil
end

return LiveAdminPolicy
