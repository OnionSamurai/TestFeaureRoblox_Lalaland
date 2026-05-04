--!strict
--[[
	While a battle session is active, if the local player is within `PROXIMITY_STUDS` of any
	live encounter monster, rotate the character to face the last aimed enemy target
	(`BattleLastEnemyTarget`); if none is set or it is dead / has no world host, face the
	nearest live monster by distance.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))
local MonsterEncounterHost = require(script.Parent:WaitForChild("MonsterEncounterHost"))
local BattleLastEnemyTarget = require(script.Parent:WaitForChild("BattleLastEnemyTarget"))

type MonsterPreviewView = HandSessionStore.MonsterPreviewView

local PROXIMITY_STUDS = 40
local ROTATION_LERP_ALPHA = 0.28

local conn: RBXScriptConnection? = nil
local trackedBattleSessionId: string? = nil
local autoRotateSaved: boolean? = nil
local autoRotateLockCharacter: Model? = nil

local function worldPosForEnemyRow(row: MonsterPreviewView, battleSessionId: string?): Vector3?
	local host = MonsterEncounterHost.findHostByBattleTargetIdAny(row.battleTargetId, battleSessionId)
	if not host then
		return nil
	end
	return MonsterEncounterHost.getMonsterLayoutWorldPosition(host, battleSessionId)
end

local function syncSessionGuard(viewSessionId: string?)
	if viewSessionId ~= trackedBattleSessionId then
		BattleLastEnemyTarget.clear()
		trackedBattleSessionId = viewSessionId
	end
end

local function restoreHumanoidAutoRotate()
	local ch = autoRotateLockCharacter
	local saved = autoRotateSaved
	autoRotateSaved = nil
	autoRotateLockCharacter = nil
	if not ch or ch.Parent == nil or saved == nil then
		return
	end
	local hum = ch:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.AutoRotate = saved
	end
end

local function tickFacing()
	local player = Players.LocalPlayer
	local character = player.Character
	if not character then
		restoreHumanoidAutoRotate()
		return
	end

	local hrp = character:FindFirstChild("HumanoidRootPart") :: HumanoidRootPart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid then
		return
	end

	local view = HandSessionStore.getBattleView()
	local sid = view.battleSessionId
	if typeof(sid) ~= "string" or sid == "" then
		syncSessionGuard(nil)
		restoreHumanoidAutoRotate()
		return
	end

	syncSessionGuard(sid)

	local rows = view.enemies
	local bestDist = math.huge
	local bestPos: Vector3? = nil

	for _, e in rows do
		if e.hpCurrent <= 0 then
			continue
		end
		local p = worldPosForEnemyRow(e, sid)
		if not p then
			continue
		end
		local d = (p - hrp.Position).Magnitude
		if d < bestDist then
			bestDist = d
			bestPos = p
		end
	end

	if not bestPos or bestDist > PROXIMITY_STUDS then
		restoreHumanoidAutoRotate()
		return
	end

	local lookPos: Vector3? = nil
	local lastId = BattleLastEnemyTarget.peek()
	if typeof(lastId) == "string" and lastId ~= "" then
		local row = view.enemyByTargetId[lastId]
		if row and row.hpCurrent > 0 then
			lookPos = worldPosForEnemyRow(row, sid)
		end
	end
	if not lookPos then
		lookPos = bestPos
	end

	if autoRotateSaved == nil or autoRotateLockCharacter ~= character then
		if autoRotateLockCharacter and autoRotateLockCharacter ~= character then
			restoreHumanoidAutoRotate()
		end
		autoRotateSaved = humanoid.AutoRotate
		autoRotateLockCharacter = character
		humanoid.AutoRotate = false
	end

	local pos = hrp.Position
	local targetCF = CFrame.lookAt(pos, Vector3.new(lookPos.X, pos.Y, lookPos.Z))
	local lerped = hrp.CFrame:Lerp(targetCF, ROTATION_LERP_ALPHA)
	hrp.CFrame = CFrame.new(pos) * lerped.Rotation
end

local BattleCharacterFaceMonster = {}

function BattleCharacterFaceMonster.start()
	if conn then
		return
	end
	conn = RunService.Heartbeat:Connect(tickFacing)
end

function BattleCharacterFaceMonster.stop()
	if conn then
		conn:Disconnect()
		conn = nil
	end

	restoreHumanoidAutoRotate()
	syncSessionGuard(nil)
end

return BattleCharacterFaceMonster
