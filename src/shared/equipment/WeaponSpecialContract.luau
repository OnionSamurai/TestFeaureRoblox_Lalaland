--!strict
--[[
	Optional weapon animation sets — folder contract (not combat "skills").

	WeaponModel/
	  Special/                 optional — omit entirely for attach-only weapons
	    Set1/   Char, Weapon     idle, run, slash, emote, …
	    Set3/
	    …
	    Set24/  (hard cap)

	Sparse sets OK (e.g. Set1 + Set5 only). Zero sets OK → grip attach only.
]]

export type SetPair = {
	index: number,
	folderName: string,
	folder: Folder,
	charAnim: Animation,
	weaponAnim: Animation,
}

export type SetListEntry = {
	index: number,
	folderName: string,
	folder: Folder,
}

export type SetScanResult = {
	specialFolder: Folder?,
	entries: { SetListEntry },
}

local WeaponSpecialContract = {}

WeaponSpecialContract.SPECIAL_FOLDER_NAME = "Special"
WeaponSpecialContract.SET_FOLDER_PATTERN = "^Set(%d+)$"
WeaponSpecialContract.MAX_SET_INDEX = 24
WeaponSpecialContract.CHAR_ANIM_NAME = "Char"
WeaponSpecialContract.WEAPON_ANIM_NAME = "Weapon"

local function parseSetIndex(name: string): number?
	local captured = string.match(name, WeaponSpecialContract.SET_FOLDER_PATTERN)
	if not captured then
		return nil
	end
	local index = tonumber(captured)
	if not index or index < 1 or index > WeaponSpecialContract.MAX_SET_INDEX then
		return nil
	end
	return index
end

local function collectFromContainer(container: Instance, out: { SetListEntry }, seen: { [number]: boolean })
	for _, child in container:GetChildren() do
		if not child:IsA("Folder") then
			continue
		end
		local index = parseSetIndex(child.Name)
		if not index or seen[index] then
			continue
		end
		seen[index] = true
		table.insert(out, {
			index = index,
			folderName = child.Name,
			folder = child,
		})
	end
end

function WeaponSpecialContract.findSpecialFolder(weapon: Model): Folder?
	local direct = weapon:FindFirstChild(WeaponSpecialContract.SPECIAL_FOLDER_NAME)
	if direct and direct:IsA("Folder") then
		return direct
	end
	local nested = weapon:FindFirstChild(WeaponSpecialContract.SPECIAL_FOLDER_NAME, true)
	if nested and nested:IsA("Folder") then
		return nested
	end
	return nil
end

function WeaponSpecialContract.scanSets(weapon: Model): SetScanResult
	local entries: { SetListEntry } = {}
	local seen: { [number]: boolean } = {}

	local specialFolder = WeaponSpecialContract.findSpecialFolder(weapon)
	if specialFolder then
		collectFromContainer(specialFolder, entries, seen)
	end

	table.sort(entries, function(a, b)
		return a.index < b.index
	end)

	return {
		specialFolder = specialFolder,
		entries = entries,
	}
end

function WeaponSpecialContract.hasSets(weapon: Model): boolean
	return #WeaponSpecialContract.scanSets(weapon).entries > 0
end

function WeaponSpecialContract.getSetFolder(weapon: Model, setIndex: number): Folder?
	if setIndex < 1 or setIndex > WeaponSpecialContract.MAX_SET_INDEX then
		return nil
	end

	local specialFolder = WeaponSpecialContract.findSpecialFolder(weapon)
	if not specialFolder then
		return nil
	end

	local folder = specialFolder:FindFirstChild(`Set{setIndex}`)
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

function WeaponSpecialContract.readSetPair(folder: Folder): (SetPair?, string?)
	local charAnim = folder:FindFirstChild(WeaponSpecialContract.CHAR_ANIM_NAME)
	local weaponAnim = folder:FindFirstChild(WeaponSpecialContract.WEAPON_ANIM_NAME)

	if not charAnim or not charAnim:IsA("Animation") then
		return nil, `{folder.Name} missing {WeaponSpecialContract.CHAR_ANIM_NAME} Animation`
	end
	if not weaponAnim or not weaponAnim:IsA("Animation") then
		return nil, `{folder.Name} missing {WeaponSpecialContract.WEAPON_ANIM_NAME} Animation`
	end

	local index = parseSetIndex(folder.Name)
	if not index then
		return nil, `{folder.Name} is not Set1..Set{WeaponSpecialContract.MAX_SET_INDEX}`
	end

	return {
		index = index,
		folderName = folder.Name,
		folder = folder,
		charAnim = charAnim,
		weaponAnim = weaponAnim,
	}, nil
end

function WeaponSpecialContract.getSetPair(weapon: Model, setIndex: number): (SetPair?, string?)
	local folder = WeaponSpecialContract.getSetFolder(weapon, setIndex)
	if not folder then
		return nil, `Set{setIndex} not found under {WeaponSpecialContract.SPECIAL_FOLDER_NAME}`
	end
	return WeaponSpecialContract.readSetPair(folder)
end

function WeaponSpecialContract.formatSetList(entries: { SetListEntry }): string
	if #entries == 0 then
		return "(none)"
	end
	local names: { string } = {}
	for _, entry in entries do
		table.insert(names, entry.folderName)
	end
	return table.concat(names, ", ")
end

return WeaponSpecialContract
