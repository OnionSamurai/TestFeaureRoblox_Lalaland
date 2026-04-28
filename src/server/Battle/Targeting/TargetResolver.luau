--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TargetPayloadSchema = require(
	ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Battle"):WaitForChild("Targeting"):WaitForChild("TargetPayloadSchema")
)

export type NormalizedTargetRequest = {
	selectionKind: "enemy" | "ally" | "self" | "free",
	enemyTargetId: string?,
	allyUserId: number?,
	freeOrigin: Vector3?,
	freeDirection: Vector3?,
	freeRange: number?,
	allyWorldCenter: Vector3?,
	allyIsHumanoid: boolean?,
	summonEntityId: string?,
}

export type ResolvedTargetContext = {
	kind: "enemy" | "ally" | "self" | "free",
	requestedTargetId: string?,
	enemyTargetId: string?,
	enemySnapshot: any?,
	allyUserId: number?,
	allyWorldCenter: Vector3?,
	allyIsHumanoid: boolean?,
	summonEntityId: string?,
	freeOrigin: Vector3?,
	freeDirection: Vector3?,
	freeRange: number?,
}

export type ResolveParams = {
	session: any,
	sourcePlayer: Player,
	targetRequest: NormalizedTargetRequest,
	participantSet: { [Player]: boolean }?,
	allowKinds: { [string]: boolean }?,
}

local TargetResolver = {}

function TargetResolver.normalizeRequest(raw: any): NormalizedTargetRequest?
	return TargetPayloadSchema.normalizeRequest(raw)
end

local function allowKind(allowKinds: { [string]: boolean }?, kind: string): boolean
	if not allowKinds then
		return true
	end
	return allowKinds[kind] == true
end

local function resolveEnemy(session: any, req: NormalizedTargetRequest): ResolvedTargetContext?
	local targetId = req.enemyTargetId
	if not targetId or targetId == "" then
		return nil
	end
	local enemy = session.enemyByTargetId[targetId]
	if not enemy or enemy.hpCurrent <= 0 then
		return nil
	end
	return {
		kind = "enemy",
		requestedTargetId = targetId,
		enemyTargetId = targetId,
		enemySnapshot = enemy,
	}
end

local function summonOwnerAllowed(session: any, sourcePlayer: Player, ownerUserId: number, participantSet: { [Player]: boolean }?): boolean
	if session.ownerKind == "party" then
		local ownerPlayer = Players:GetPlayerByUserId(ownerUserId)
		if not ownerPlayer then
			return false
		end
		return participantSet ~= nil and participantSet[ownerPlayer] == true
	end
	return ownerUserId == sourcePlayer.UserId
end

local function resolveAlly(sourcePlayer: Player, session: any, req: NormalizedTargetRequest, participantSet: { [Player]: boolean }?): ResolvedTargetContext?
	local sid = req.summonEntityId
	if typeof(sid) == "string" and sid ~= "" then
		local byId = session.summonById
		if typeof(byId) ~= "table" then
			return nil
		end
		local sum = (byId :: any)[sid]
		if not sum or typeof(sum.hpCurrent) ~= "number" or sum.hpCurrent <= 0 then
			return nil
		end
		local ownerUid = if typeof(sum.ownerUserId) == "number" then math.floor(sum.ownerUserId) else nil
		if not ownerUid then
			return nil
		end
		if not summonOwnerAllowed(session, sourcePlayer, ownerUid, participantSet) then
			return nil
		end
		return {
			kind = "ally",
			summonEntityId = sid,
			allyUserId = ownerUid,
			allyIsHumanoid = false,
			allyWorldCenter = if typeof(req.allyWorldCenter) == "Vector3" then req.allyWorldCenter else nil,
		}
	end

	if session.ownerKind ~= "party" then
		return nil
	end
	local allyUserId = req.allyUserId
	if not allyUserId then
		return nil
	end
	if allyUserId == sourcePlayer.UserId then
		return nil
	end
	local allyPlayer = Players:GetPlayerByUserId(allyUserId)
	if not allyPlayer then
		return nil
	end
	if not participantSet or participantSet[allyPlayer] ~= true then
		return nil
	end
	return {
		kind = "ally",
		allyUserId = allyUserId,
		allyIsHumanoid = true,
	}
end

local function resolveSelf(sourcePlayer: Player): ResolvedTargetContext
	return {
		kind = "self",
		allyUserId = sourcePlayer.UserId,
	}
end

local function resolveFree(req: NormalizedTargetRequest): ResolvedTargetContext?
	local dir = req.freeDirection
	if not dir or dir.Magnitude <= 1e-4 then
		return nil
	end
	return {
		kind = "free",
		freeOrigin = req.freeOrigin,
		freeDirection = dir.Unit,
		freeRange = req.freeRange,
	}
end

function TargetResolver.resolve(params: ResolveParams): ResolvedTargetContext?
	local req = params.targetRequest
	local kind = req.selectionKind
	if not allowKind(params.allowKinds, kind) then
		return nil
	end
	if kind == "enemy" then
		return resolveEnemy(params.session, req)
	end
	if kind == "ally" then
		return resolveAlly(params.sourcePlayer, params.session, req, params.participantSet)
	end
	if kind == "self" then
		return resolveSelf(params.sourcePlayer)
	end
	if kind == "free" then
		return resolveFree(req)
	end
	return nil
end

return TargetResolver
