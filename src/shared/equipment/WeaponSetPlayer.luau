--!strict

local WeaponGripAttach = require(script.Parent.WeaponGripAttach)
local WeaponSpecialContract = require(script.Parent.WeaponSpecialContract)

export type PlayOptions = {
	fadeTime: number?,
	priority: Enum.AnimationPriority?,
	logPrefix: string?,
}

export type PlayResult = {
	ok: boolean,
	setIndex: number?,
	charLength: number?,
	weaponLength: number?,
	reason: string?,
}

local WeaponSetPlayer = {}

local DEFAULT_OPTIONS: PlayOptions = {
	fadeTime = 0.1,
	priority = Enum.AnimationPriority.Action,
	logPrefix = "[WeaponSet]",
}

local function mergeOptions(options: PlayOptions?): PlayOptions
	options = options or {}
	return {
		fadeTime = options.fadeTime or DEFAULT_OPTIONS.fadeTime,
		priority = options.priority or DEFAULT_OPTIONS.priority,
		logPrefix = options.logPrefix or DEFAULT_OPTIONS.logPrefix,
	}
end

local function waitTrackLength(track: AnimationTrack, label: string, logPrefix: string): number
	local deadline = os.clock() + 3
	while track.Length <= 0 and os.clock() < deadline do
		task.wait(0.05)
	end
	if track.Length <= 0 then
		warn(
			logPrefix,
			label,
			"length 0 — wrong rig (Char=R15 Humanoid, Weapon=weapon AnimationController) id:",
			track.Animation and track.Animation.AnimationId or "?"
		)
	end
	return track.Length
end

local function playTrack(
	animator: Animator,
	anim: Animation,
	label: string,
	options: PlayOptions
): (AnimationTrack?, number)
	if anim.AnimationId == "" then
		warn(options.logPrefix, label, "empty AnimationId")
		return nil, 0
	end

	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if not ok or not track then
		warn(options.logPrefix, label, "LoadAnimation failed:", anim.AnimationId, track)
		return nil, 0
	end

	track.Priority = options.priority :: Enum.AnimationPriority
	track.Looped = false
	track:Play(options.fadeTime :: number)
	local len = waitTrackLength(track, label, options.logPrefix :: string)
	print(options.logPrefix, label, "playing", anim.AnimationId, "len", len)
	return track, len
end

function WeaponSetPlayer.ensureCharAnimator(char: Model): Animator?
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	return animator
end

function WeaponSetPlayer.playSet(
	char: Model,
	weapon: Model,
	setIndex: number,
	options: PlayOptions?
): PlayResult
	local opts = mergeOptions(options)

	if setIndex < 1 or setIndex > WeaponSpecialContract.MAX_SET_INDEX then
		return {
			ok = false,
			reason = `Set index must be 1..{WeaponSpecialContract.MAX_SET_INDEX}`,
		}
	end

	local pair, err = WeaponSpecialContract.getSetPair(weapon, setIndex)
	if not pair then
		return {
			ok = false,
			setIndex = setIndex,
			reason = err,
		}
	end

	if pair.charAnim.AnimationId == pair.weaponAnim.AnimationId then
		warn(
			opts.logPrefix,
			pair.folderName,
			"Char and Weapon share same id — publish two rigs"
		)
	end

	local charLen = 0
	local weaponLen = 0

	local charAnimator = WeaponSetPlayer.ensureCharAnimator(char)
	if charAnimator then
		local _, len = playTrack(charAnimator, pair.charAnim, `{pair.folderName}/Char`, opts)
		charLen = len
	else
		warn(opts.logPrefix, "No Humanoid on character")
	end

	local weaponAnimator = WeaponGripAttach.ensureWeaponAnimator(weapon)
	local _, wLen = playTrack(weaponAnimator, pair.weaponAnim, `{pair.folderName}/Weapon`, opts)
	weaponLen = wLen

	return {
		ok = true,
		setIndex = setIndex,
		charLength = charLen,
		weaponLength = weaponLen,
	}
end

function WeaponSetPlayer.logSetCatalog(weapon: Model, logPrefix: string?)
	local prefix = logPrefix or DEFAULT_OPTIONS.logPrefix :: string
	local scan = WeaponSpecialContract.scanSets(weapon)

	if #scan.entries == 0 then
		local note = if scan.specialFolder then "Special/ (empty)" else "no Special folder"
		print(prefix, note, "— attach only (max", WeaponSpecialContract.MAX_SET_INDEX, "sets when authored)")
		return
	end

	print(
		prefix,
		"Special/",
		"→",
		WeaponSpecialContract.formatSetList(scan.entries),
		`(cap Set{WeaponSpecialContract.MAX_SET_INDEX})`
	)
end

return WeaponSetPlayer
