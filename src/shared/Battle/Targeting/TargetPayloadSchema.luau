--!strict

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

export type AllowedKinds = { [string]: boolean }

local TargetPayloadSchema = {}

local function normalizeKind(raw: any): "enemy" | "ally" | "self" | "free"
	if typeof(raw) ~= "string" then
		return "enemy"
	end
	local lower = string.lower(raw)
	if lower == "ally" or lower == "allies" then
		return "ally"
	end
	if lower == "self" then
		return "self"
	end
	if lower == "free" then
		return "free"
	end
	return "enemy"
end

function TargetPayloadSchema.parseAllowedSelectionKinds(targetMode: string?): AllowedKinds
	if typeof(targetMode) ~= "string" or targetMode == "" then
		return { enemy = true }
	end
	local lowered = string.lower(string.gsub(targetMode, "%s+", ""))
	local allowed: AllowedKinds = {}
	if string.find(lowered, "enemy", 1, true) then
		allowed.enemy = true
	end
	if string.find(lowered, "all", 1, true) then
		allowed.ally = true
	end
	if string.find(lowered, "self", 1, true) then
		allowed.self = true
	end
	if string.find(lowered, "free", 1, true) then
		allowed.free = true
	end
	if next(allowed) == nil then
		allowed.enemy = true
	end
	return allowed
end

function TargetPayloadSchema.normalizeRequest(raw: any): NormalizedTargetRequest?
	if typeof(raw) == "string" then
		if raw == "" then
			return nil
		end
		return {
			selectionKind = "enemy",
			enemyTargetId = raw,
		}
	end
	if typeof(raw) ~= "table" then
		return nil
	end
	local selectionKind = normalizeKind((raw :: any).selectionKind)
	local enemyTargetId = if typeof((raw :: any).enemyTargetId) == "string" and (raw :: any).enemyTargetId ~= ""
		then (raw :: any).enemyTargetId
		else nil
	local allyUserId = if typeof((raw :: any).allyUserId) == "number" then math.floor((raw :: any).allyUserId) else nil
	local freeOrigin = if typeof((raw :: any).freeOrigin) == "Vector3" then (raw :: any).freeOrigin else nil
	local freeDirection = if typeof((raw :: any).freeDirection) == "Vector3" then (raw :: any).freeDirection else nil
	local freeRange = if typeof((raw :: any).freeRange) == "number" then (raw :: any).freeRange else nil
	local allyWorldCenter = if typeof((raw :: any).allyWorldCenter) == "Vector3" then (raw :: any).allyWorldCenter else nil
	local allyIsHumanoid = if typeof((raw :: any).allyIsHumanoid) == "boolean" then (raw :: any).allyIsHumanoid else nil
	local summonEntityId = if typeof((raw :: any).summonEntityId) == "string" and (raw :: any).summonEntityId ~= ""
		then (raw :: any).summonEntityId
		else nil
	return {
		selectionKind = selectionKind,
		enemyTargetId = enemyTargetId,
		allyUserId = allyUserId,
		freeOrigin = freeOrigin,
		freeDirection = freeDirection,
		freeRange = freeRange,
		allyWorldCenter = allyWorldCenter,
		allyIsHumanoid = allyIsHumanoid,
		summonEntityId = summonEntityId,
	}
end

return TargetPayloadSchema
