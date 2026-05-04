--!strict

local function battleBucket(profile: any): { [string]: any }
	local data = profile and profile.Data
	if type(data) ~= "table" then
		return {}
	end
	local b = data.Battle
	if type(b) ~= "table" then
		b = {}
		data.Battle = b
	end
	return b
end

return {
	id = "zero_summons",

	apply = function(profile: any)
		local b = battleBucket(profile)
		b.ownedSummonIds = {}
		b.summonLoadoutIds = {}
		b.activeSummonId = ""
		--- **`BattleProfile.normalizeSummonLoadout`** otherwise refills from **`PlayerProfileSheet.DEFAULT`** / catalog.
		b.mockSuppressSummonTemplateBackfill = true
	end,
}
