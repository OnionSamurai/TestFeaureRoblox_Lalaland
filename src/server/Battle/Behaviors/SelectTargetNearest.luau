local function sortByNearest(candidates: { any }, fromPos: Vector3): { any }
	table.sort(candidates, function(a, b)
		local da = (a.position - fromPos).Magnitude
		local db = (b.position - fromPos).Magnitude
		if da == db then
			return a.battleTargetId < b.battleTargetId
		end
		return da < db
	end)
	return candidates
end

return {
	sortByNearest = sortByNearest,
}
