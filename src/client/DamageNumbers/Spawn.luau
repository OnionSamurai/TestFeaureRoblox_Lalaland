-- Backward-compatible shim. Supports either:
-- 1) Parent ModuleScript `DamageNumbers` (Rojo init style), or
-- 2) Parent folder with child module `init`.

local parentAsModule = if script.Parent:IsA("ModuleScript") then script.Parent else nil
local initModule = script.Parent:FindFirstChild("init")
if not initModule then
	initModule = script.Parent:FindFirstChild("Init")
end
if not initModule then
	initModule = script.Parent:WaitForChild("init", 3)
end
if not initModule and not parentAsModule then
	error("[DamageNumbers.Spawn] Missing required module: init")
end

local DamageNumbers = if parentAsModule then require(parentAsModule) else require(initModule)

local Spawn = {}

function Spawn.spawnBatch(rootPart: BasePart, count: number, janitor: any)
	local values = table.create(count)
	local rng = Random.new()
	for i = 1, count do
		values[i] = tostring(rng:NextInteger(1, 99))
	end
	return DamageNumbers.spawnRow(rootPart, values, "NormalDamage", nil, janitor)
end

return Spawn
