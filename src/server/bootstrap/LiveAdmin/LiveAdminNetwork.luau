--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerRoot = script.Parent.Parent.Parent
local CatalogIndex = require(ServerRoot:WaitForChild("Data"):WaitForChild("Battle"):WaitForChild("CatalogIndex"))
local ModifierDefs = CatalogIndex.ModifierDefs
local LiveAdminConfig = require(ServerRoot:WaitForChild("config"):WaitForChild("LiveAdminConfig"))
local LiveAdminPolicy = require(script.Parent:WaitForChild("LiveAdminPolicy"))
local LiveAdminAudit = require(script.Parent:WaitForChild("LiveAdminAudit"))
local ModifierApplyService = require(script.Parent:WaitForChild("ModifierApplyService"))

local REQUEST_PANEL_NAME = "Admin_RequestPanel"
local APPLY_MODIFIER_NAME = "Admin_ApplyModifier"

local LiveAdminNetwork = {}

local function getRemoteFunction(name: string): RemoteFunction
	local existing = ReplicatedStorage:FindFirstChild(name)
	if existing and existing:IsA("RemoteFunction") then
		return existing
	end
	error(("[LiveAdminNetwork] missing RemoteFunction %s — register in Remotes/init.luau"):format(name), 0)
end

local function buildModifierCatalog(): { { id: string, scope: string, stat: string, op: string, value: number } }
	local out = {}
	for _, def in ModifierDefs.DEFS do
		table.insert(out, {
			id = def.id,
			scope = def.scope,
			stat = def.stat,
			op = def.op,
			value = def.value,
		})
	end
	table.sort(out, function(a, b)
		if a.scope ~= b.scope then
			return a.scope < b.scope
		end
		return a.id < b.id
	end)
	return out
end

local function buildPlayerList(): { { userId: number, name: string } }
	local out = {}
	for _, plr in Players:GetPlayers() do
		table.insert(out, {
			userId = plr.UserId,
			name = plr.DisplayName,
		})
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

local function onRequestPanel(player: Player): { [string]: any }
	if not LiveAdminPolicy.may(player, "OpenPanel") then
		return {
			open = false,
			code = "NOT_AUTHORIZED",
		}
	end
	return {
		open = true,
		mode = "live",
		players = buildPlayerList(),
		modifiers = buildModifierCatalog(),
		durationPresets = LiveAdminConfig.durationPresetKeys(),
		actions = {
			ApplyModifier = LiveAdminPolicy.may(player, "ApplyModifier"),
			SpawnMonster = LiveAdminPolicy.may(player, "SpawnMonster"),
			SpawnSummon = LiveAdminPolicy.may(player, "SpawnSummon"),
			SetWorldEvent = LiveAdminPolicy.may(player, "SetWorldEvent"),
		},
	}
end

local function onApplyModifier(player: Player, payload: any): { [string]: any }
	if not LiveAdminPolicy.may(player, "ApplyModifier") then
		return { ok = false, code = "FORBIDDEN" }
	end
	if type(payload) ~= "table" then
		return { ok = false, code = "BAD_PAYLOAD" }
	end
	local result = ModifierApplyService.apply(player, {
		targetUserId = tonumber(payload.targetUserId) or 0,
		modifierId = if type(payload.modifierId) == "string" then payload.modifierId else "",
		durationPreset = if type(payload.durationPreset) == "string" then payload.durationPreset else "",
	})
	LiveAdminAudit.log(player, "ApplyModifier", {
		targetUserId = payload.targetUserId,
		modifierId = payload.modifierId,
		durationPreset = payload.durationPreset,
		result = result,
	})
	return result
end

function LiveAdminNetwork.start()
	local requestPanel = getRemoteFunction(REQUEST_PANEL_NAME)
	local applyModifier = getRemoteFunction(APPLY_MODIFIER_NAME)

	requestPanel.OnServerInvoke = function(player: Player)
		return onRequestPanel(player)
	end

	applyModifier.OnServerInvoke = function(player: Player, payload: any)
		return onApplyModifier(player, payload)
	end
end

return LiveAdminNetwork
