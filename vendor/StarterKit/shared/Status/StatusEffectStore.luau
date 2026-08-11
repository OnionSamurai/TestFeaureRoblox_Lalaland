--!strict
--[[
	Generic server-side status rows + action lock timestamps.
	Attach to any session/context table your game owns (`context.debuffs`, `context._actionLockUntil`).
]]

local Workspace = game:GetService("Workspace")

export type DebuffRow = {
	tag: string,
	untilServerTime: number?,
	stacks: number?,
	meta: { [string]: any }?,
}

export type StatusContext = {
	debuffs: { DebuffRow }?,
	_actionLockUntil: number?,
}

local StatusEffectStore = {}

local function lockUntilTs(context: StatusContext): number?
	local ts = context._actionLockUntil
	if typeof(ts) ~= "number" then
		return nil
	end
	return ts
end

function StatusEffectStore.actionBlockedReason(context: StatusContext, lockReason: string?): string?
	local ts = lockUntilTs(context)
	if not ts then
		return nil
	end
	local now = Workspace:GetServerTimeNow()
	if now < ts then
		return lockReason or "action_locked"
	end
	return nil
end

function StatusEffectStore.armActionLockUntil(context: StatusContext, untilServerTime: number)
	local prev = lockUntilTs(context)
	context._actionLockUntil = if prev and prev > untilServerTime then prev else untilServerTime
end

function StatusEffectStore.armActionLockForSeconds(context: StatusContext, durationSec: number)
	local dur = math.max(0, durationSec)
	StatusEffectStore.armActionLockUntil(context, Workspace:GetServerTimeNow() + dur)
end

function StatusEffectStore.clearActionLock(context: StatusContext)
	context._actionLockUntil = nil
end

function StatusEffectStore.clearDebuffs(context: StatusContext, dispelTags: { string }?): number
	local rows = context.debuffs
	if type(rows) ~= "table" or #rows == 0 then
		return 0
	end

	local allow: { [string]: boolean } = {}
	if dispelTags and #dispelTags > 0 then
		for _, tag in dispelTags do
			if type(tag) == "string" and tag ~= "" then
				allow[string.lower(tag)] = true
			end
		end
	end

	local out = table.create(#rows)
	local removed = 0
	for _, row in rows do
		local tag = if type(row) == "table" and type(row.tag) == "string" then string.lower(row.tag) else nil
		local shouldRemove = (next(allow) == nil) or (tag ~= nil and allow[tag] == true)
		if shouldRemove then
			removed += 1
		else
			table.insert(out, row)
		end
	end
	context.debuffs = out
	return removed
end

function StatusEffectStore.hasDebuffTag(context: StatusContext, tag: string): boolean
	local rows = context.debuffs
	if type(rows) ~= "table" then
		return false
	end
	local want = string.lower(tag)
	local now = Workspace:GetServerTimeNow()
	for _, row in rows do
		if type(row) == "table" and type(row.tag) == "string" and string.lower(row.tag) == want then
			local untilTs = row.untilServerTime
			if typeof(untilTs) ~= "number" or now < untilTs then
				return true
			end
		end
	end
	return false
end

return StatusEffectStore
