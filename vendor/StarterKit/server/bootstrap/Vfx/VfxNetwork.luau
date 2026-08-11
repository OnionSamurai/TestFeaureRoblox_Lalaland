--!strict
--[[
	Server helper for firing **`PlayVfx`** to clients.

	Replication is the remote — each client runs `VfxManager.play` locally after receive.

	Modes:
	- **localClient** — one player only (`FireClient`) — private / HUD feedback
	- **broadcast** — every client (`FireAllClients`) — flex / world / skill witnesses
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VfxTargetRefModule = require(Shared:WaitForChild("vfx"):WaitForChild("VfxTargetRef"))

export type PlayVfxPayload = VfxTargetRefModule.PlayVfxPayload
export type ReplicateMode = "localClient" | "broadcast"

local PLAY_VFX_REMOTE_NAME = "PlayVfx"

local VfxNetwork = {}

VfxNetwork.Modes = table.freeze({
	LocalClient = "localClient" :: ReplicateMode,
	Broadcast = "broadcast" :: ReplicateMode,
})

local function getRemote(): RemoteEvent?
	local remote = ReplicatedStorage:FindFirstChild(PLAY_VFX_REMOTE_NAME)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

--- Primary API — pick who should witness the VFX.
--- `player` is required when `mode == "localClient"`.
function VfxNetwork.fire(mode: ReplicateMode, payload: PlayVfxPayload, player: Player?)
	if mode == VfxNetwork.Modes.Broadcast then
		VfxNetwork.fireToAll(payload)
		return
	end
	if mode == VfxNetwork.Modes.LocalClient then
		if player == nil then
			warn("[VfxNetwork] fire(localClient) requires a player")
			return
		end
		VfxNetwork.fireToPlayer(player, payload)
		return
	end
	warn("[VfxNetwork] unknown replicate mode:", mode)
end

function VfxNetwork.fireToPlayer(player: Player, payload: PlayVfxPayload)
	local remote = getRemote()
	if remote then
		remote:FireClient(player, payload)
	end
end

function VfxNetwork.fireToAll(payload: PlayVfxPayload)
	local remote = getRemote()
	if remote then
		remote:FireAllClients(payload)
	end
end

--- Alias: private / local-only VFX.
function VfxNetwork.fireLocalClient(player: Player, payload: PlayVfxPayload)
	VfxNetwork.fire(VfxNetwork.Modes.LocalClient, payload, player)
end

--- Alias: everyone sees the VFX (flex / world).
function VfxNetwork.fireBroadcast(payload: PlayVfxPayload)
	VfxNetwork.fire(VfxNetwork.Modes.Broadcast, payload)
end

return VfxNetwork
