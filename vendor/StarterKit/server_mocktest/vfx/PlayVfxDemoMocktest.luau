--!strict
--[[
	Server: sample **`PlayVfx`** at the local player (self target).

	Supports both replicate modes:
	- **localClient** — only the runner sees it
	- **broadcast** — all clients see it (flex / witness)
]]

local VfxNetwork = require(
	game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("bootstrap"):WaitForChild("Vfx"):WaitForChild("VfxNetwork")
)

export type ReplicateMode = VfxNetwork.ReplicateMode

local PlayVfxDemoMocktest = {}

local function buildSelfHealPayload(player: Player): VfxNetwork.PlayVfxPayload
	return {
		resolvedTargetKind = "self",
		resolvedAllyUserId = player.UserId,
		vfxSetId = "TaggedVfxOrchestrator",
		targetType = "self",
		sourcePath = "Assets/VFXs/VFXset/Skills/Heal",
	}
end

function PlayVfxDemoMocktest.runForPlayer(
	player: Player,
	mode: ReplicateMode?
): { ok: boolean, code: string? }
	local replicateMode: ReplicateMode = mode or VfxNetwork.Modes.LocalClient
	VfxNetwork.fire(replicateMode, buildSelfHealPayload(player), player)
	return { ok = true }
end

function PlayVfxDemoMocktest.runLocalClient(player: Player): { ok: boolean, code: string? }
	return PlayVfxDemoMocktest.runForPlayer(player, VfxNetwork.Modes.LocalClient)
end

function PlayVfxDemoMocktest.runBroadcast(player: Player): { ok: boolean, code: string? }
	return PlayVfxDemoMocktest.runForPlayer(player, VfxNetwork.Modes.Broadcast)
end

return PlayVfxDemoMocktest
