--[[
	Weapon set test (SERVER) → ServerScriptService
	Requires Rojo-synced Shared.equipment modules.

	Bundle layout (optional):
	  Special/
	    Set1/  Char, Weapon   — idle, run, slash, emote, …
	    Set2/
	    … Set24 max

	No Special (or empty) → attach to grip slot only, no animation.

	Weapon kinds:
	  rigged — Pivotbone + optional Special/
	  mesh   — MeshPart + Grip Attachment (no bones)
]]

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GripContract = require(Shared.equipment.GripContract)
local WeaponGripAttach = require(Shared.equipment.WeaponGripAttach)
local WeaponSpecialContract = require(Shared.equipment.WeaponSpecialContract)
local WeaponSetPlayer = require(Shared.equipment.WeaponSetPlayer)

local BUNDLE_ID = 90978004260182
local REMOTE_NAME = "LHandSwordTest"
local HAND_SLOT: GripContract.HandSlotId = "handRight"
local GRIP_TUNING = CFrame.new(0, 0, 0)
local LOG_PREFIX = "[WeaponTest]"

local gripProfile = GripContract.withTuning(GripContract.getProfile(HAND_SLOT), GRIP_TUNING)

local remote = ReplicatedStorage:FindFirstChild(REMOTE_NAME) :: RemoteEvent?
if not remote then
	remote = Instance.new("RemoteEvent")
	remote.Name = REMOTE_NAME
	remote.Parent = ReplicatedStorage
end

local template: Model?
local equipped: { [Player]: Model? } = {}
local equipping: { [Player]: boolean } = {}
local catalogLogged: { [Player]: boolean } = {}

local function findWeaponModel(container: Instance): Model?
	for _, child in container:GetChildren() do
		if WeaponGripAttach.isWeaponModel(child) then
			return child :: Model
		end
	end
	return nil
end

local function getTemplate(): Model?
	if template then
		return template
	end
	local ok, box = pcall(function()
		return InsertService:LoadAsset(BUNDLE_ID)
	end)
	if not ok or not box then
		warn(LOG_PREFIX, "LoadAsset failed:", box)
		return nil
	end
	local src = findWeaponModel(box)
	if not src then
		box:Destroy()
		warn(LOG_PREFIX, "No weapon model — need Pivotbone (rigged) or Grip Attachment (mesh)")
		return nil
	end
	template = src:Clone()
	box:Destroy()
	template.Name = "WeaponTemplate"
	template.Parent = ServerStorage
	return template
end

local function ensureEquipped(player: Player): Model?
	local char = player.Character
	if not char then
		return nil
	end

	if equipping[player] then
		return nil
	end

	local weapon = equipped[player]
	if weapon and weapon.Parent == char then
		return weapon
	end

	equipping[player] = true

	local src = getTemplate()
	if not src then
		equipping[player] = nil
		return nil
	end

	weapon = src:Clone()
	weapon.Name = "EquippedWeapon"
	equipped[player] = weapon

	local attachResult = WeaponGripAttach.attach(char, weapon, gripProfile)
	if not attachResult.ok then
		warn(LOG_PREFIX, attachResult.reason)
		weapon:Destroy()
		equipped[player] = nil
		equipping[player] = nil
		return nil
	end

	if attachResult.snapMode then
		print(LOG_PREFIX, "Snap:", attachResult.snapMode)
	end

	equipping[player] = nil

	if not catalogLogged[player] then
		WeaponSetPlayer.logSetCatalog(weapon, LOG_PREFIX)
		catalogLogged[player] = true
	end

	return weapon
end

local function requestSet(player: Player, setIndex: number?)
	local index = if type(setIndex) == "number" then setIndex else 1

	if index < 1 or index > WeaponSpecialContract.MAX_SET_INDEX then
		warn(LOG_PREFIX, "Invalid set index:", index)
		return
	end

	local char = player.Character
	if not char then
		return
	end

	local weapon = ensureEquipped(player)
	if not weapon then
		return
	end

	if not WeaponSpecialContract.hasSets(weapon) then
		print(LOG_PREFIX, "Attach only — weapon has no Special sets")
		return
	end

	local result = WeaponSetPlayer.playSet(char, weapon, index, {
		logPrefix = LOG_PREFIX,
	})
	if not result.ok then
		warn(LOG_PREFIX, result.reason)
	end
end

remote.OnServerEvent:Connect(requestSet)

Players.PlayerRemoving:Connect(function(player)
	equipped[player] = nil
	equipping[player] = nil
	catalogLogged[player] = nil
end)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		local w = equipped[player]
		if w then
			w:Destroy()
		end
		equipped[player] = nil
		equipping[player] = nil
		catalogLogged[player] = nil
	end)
end)

print(
	LOG_PREFIX,
	"Ready — bundle",
	BUNDLE_ID,
	"| slot",
	HAND_SLOT,
	"| Special/Set1..Set",
	WeaponSpecialContract.MAX_SET_INDEX,
	"(optional)"
)
