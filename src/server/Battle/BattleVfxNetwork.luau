--!strict
--[[
	Battle VFX remotes — two gateways mirroring vendor `VfxNetwork`:
	- client: FireClient (HUD / private feedback)
	- broadcast: FireAllClients (world/battle witnesses — heal, summon switch, …)

	Remote: BattlePlayVfx. Clients run VfxManager.play locally after receive.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type VfxGateway = "client" | "broadcast"

local VFX_REMOTE_NAME = "BattlePlayVfx"

local BattleVfxNetwork = {}

local function getRemote(): RemoteEvent?
	local remote = ReplicatedStorage:FindFirstChild(VFX_REMOTE_NAME)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

--- Private / HUD-only presentation — only this player receives the payload.
function BattleVfxNetwork.fireToPlayer(player: Player, payload: { [string]: any })
	local remote = getRemote()
	if remote then
		remote:FireClient(player, payload)
	end
end

--- World-anchored battle VFX — all clients witness the same effect.
function BattleVfxNetwork.fireToAll(payload: { [string]: any })
	local remote = getRemote()
	if remote then
		remote:FireAllClients(payload)
	end
end

function BattleVfxNetwork.fire(gateway: VfxGateway, player: Player?, payload: { [string]: any })
	if gateway == "client" then
		if player then
			BattleVfxNetwork.fireToPlayer(player, payload)
		end
		return
	end
	BattleVfxNetwork.fireToAll(payload)
end

return BattleVfxNetwork
