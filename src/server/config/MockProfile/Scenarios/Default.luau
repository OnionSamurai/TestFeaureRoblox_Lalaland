--!strict

local function battle(profile: any): { [string]: any }?
	local data = profile and profile.Data
	if type(data) ~= "table" then
		return nil
	end
	local b = data.Battle
	if type(b) ~= "table" then
		return nil
	end
	return b
end

return {
	id = "default",

	apply = function(profile: any)
		local b = battle(profile)
		if b then
			--- Clear suppress flag so **`BattleProfile`** may backfill empty loadouts from templates again (see **`zero_summons`** scenario).
			b.mockSuppressSummonTemplateBackfill = false
		end
	end,
}
