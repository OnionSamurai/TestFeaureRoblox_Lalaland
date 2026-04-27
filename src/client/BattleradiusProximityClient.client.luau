--[[
	Listens for battleradius proximity race resolution (all clients) and winner-only battle mount.
	Winner receives `BattleradiusProximityWinnerBattle` with snapshot → mounts card hand without
	re-firing `BattleEnterTest` (session already exists on server).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local bootstrap = script.Parent:WaitForChild("bootstrap")
local CardHandBootstrap = require(bootstrap:WaitForChild("CardHand"))

local raceRemote = ReplicatedStorage:WaitForChild("BattleradiusProximityRaceResult") :: RemoteEvent
local winnerRemote = ReplicatedStorage:WaitForChild("BattleradiusProximityWinnerBattle") :: RemoteEvent

raceRemote.OnClientEvent:Connect(function(_payload: any)
	-- Reserved for UI (toast, SFX): all clients receive compact race summary.
end)

winnerRemote.OnClientEvent:Connect(function(payload: any)
	if typeof(payload) ~= "table" then
		return
	end
	local snap = payload.initialBattleSnapshot
	if typeof(snap) ~= "table" then
		return
	end
	local encounterMonsterId: string? = nil
	if typeof(payload.encounterMonsterId) == "string" and payload.encounterMonsterId ~= "" then
		encounterMonsterId = payload.encounterMonsterId
	end
	CardHandBootstrap.start(encounterMonsterId, {
		suppressBattleEnterTest = true,
		initialBattleSnapshot = snap,
	})
end)
