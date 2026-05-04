--!strict
--[[
	CC / **skill+spell lock** + **player debuff rows** (`session.playerDebuffs`).

	Locks are **session fields** server-side; visuals (if any) stay client‑driven off snapshots / UI policy.
]]

local BattleFolder = script.Parent.Parent.Parent
local ParticipantState = require(BattleFolder:WaitForChild("PlayerBattleParticipantState"))

local StunProfile = {}

function StunProfile.skillOrSpellBlockedReason(session: any): string?
	return ParticipantState.skillOrSpellBlockedReason(session)
end

function StunProfile.armSkillSpellLockUntil(session: any, untilServerTime: number)
	ParticipantState.armSkillSpellLockUntil(session, untilServerTime)
end

function StunProfile.armSkillSpellLockForSeconds(session: any, durationSec: number)
	ParticipantState.armSkillSpellLockForSeconds(session, durationSec)
end

function StunProfile.clearSkillSpellLock(session: any)
	ParticipantState.clearSkillSpellLock(session)
end

function StunProfile.clearPlayerDebuffs(session: any, dispelTags: { string }?): number
	local statusRows = session.playerDebuffs
	if type(statusRows) ~= "table" or #statusRows == 0 then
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

	local out = table.create(#statusRows)
	local removed = 0
	for _, row in statusRows do
		local tag = if type(row) == "table" and type(row.tag) == "string" then string.lower(row.tag) else nil
		local shouldRemove = (next(allow) == nil) or (tag ~= nil and allow[tag] == true)
		if shouldRemove then
			removed += 1
		else
			table.insert(out, row)
		end
	end
	session.playerDebuffs = out
	return removed
end

return StunProfile
