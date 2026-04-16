--!strict

local CureDebuff = {}

function CureDebuff.apply(effect: any, session: any, stateManager: any, _ctx: any): { [string]: any }
	local tags = if type(effect.dispelTags) == "table" then effect.dispelTags else nil
	stateManager.clearPlayerDebuffs(session, tags)
	return {}
end

return CureDebuff
