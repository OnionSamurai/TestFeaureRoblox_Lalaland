--!strict
--[[
	Debug why VFX clones appear at a given world position (Studio / mocktest).
	Filter Client Output: [DEBUG][VfxSpawn] or [INFO][VfxSpawn]

	Disable: Workspace attribute Debug_VfxSpawn = false
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DebugLog = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Debug"):WaitForChild("DebugLog"))

local Log = DebugLog.scope("VfxSpawn")
local ATTR_NAME = "Debug_VfxSpawn"

local VfxSpawnDebug = {}

function VfxSpawnDebug.isEnabled(): boolean
	if not RunService:IsStudio() then
		return false
	end
	local value = Workspace:GetAttribute(ATTR_NAME)
	if value == false or value == 0 then
		return false
	end
	if typeof(value) == "string" then
		local lowered = string.lower(value)
		if lowered == "off" or lowered == "false" or lowered == "0" then
			return false
		end
	end
	return true
end

function VfxSpawnDebug.positionOf(instance: Instance): Vector3?
	if instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	if instance:IsA("BasePart") then
		return instance.Position
	end
	if instance:IsA("Attachment") then
		return instance.WorldPosition
	end
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			return descendant.Position
		end
	end
	return nil
end

function VfxSpawnDebug.summarizeCFrame(cf: CFrame?): string
	if not cf then
		return "nil"
	end
	local p = cf.Position
	return string.format("(%.2f, %.2f, %.2f)", p.X, p.Y, p.Z)
end

function VfxSpawnDebug.summarizeInstance(instance: Instance): { [string]: any }
	local pos = VfxSpawnDebug.positionOf(instance)
	return {
		className = instance.ClassName,
		name = instance.Name,
		fullName = instance:GetFullName(),
		targetAttr = instance:GetAttribute("Target"),
		targetFollowAttr = instance:GetAttribute("TargetFollow"),
		vfxCloudManaged = instance:GetAttribute("VfxCloudManaged"),
		worldPos = if pos then string.format("(%.2f, %.2f, %.2f)", pos.X, pos.Y, pos.Z) else nil,
	}
end

function VfxSpawnDebug.countEmitters(root: Instance): number
	local count = 0
	if root:IsA("ParticleEmitter") then
		count += 1
	end
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("ParticleEmitter") then
			count += 1
		end
	end
	return count
end

export type SpawnPartEntry = {
	role: string,
	className: string,
	name: string,
	fullName: string,
	parent: string?,
	worldPos: string?,
	transparency: number?,
	anchored: boolean?,
	enabled: boolean?,
}

function VfxSpawnDebug.collectSpawnParts(root: Instance): { SpawnPartEntry }
	local entries: { SpawnPartEntry } = {}
	local function push(role: string, inst: Instance, extra: { [string]: any }?)
		local pos = VfxSpawnDebug.positionOf(inst)
		local entry: SpawnPartEntry = {
			role = role,
			className = inst.ClassName,
			name = inst.Name,
			fullName = inst:GetFullName(),
			parent = if inst.Parent then inst.Parent:GetFullName() else nil,
			worldPos = if pos then string.format("(%.2f, %.2f, %.2f)", pos.X, pos.Y, pos.Z) else nil,
		}
		if extra then
			for key, value in extra do
				(entry :: any)[key] = value
			end
		end
		table.insert(entries, entry)
	end

	push("root", root, nil)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			push("part", descendant, {
				transparency = descendant.Transparency,
				anchored = descendant.Anchored,
			})
		elseif descendant:IsA("Attachment") then
			push("attachment", descendant, nil)
		elseif descendant:IsA("Trail") then
			push("trail", descendant, {
				enabled = descendant.Enabled,
			})
		elseif descendant:IsA("ParticleEmitter") then
			push("emitter", descendant, {
				enabled = descendant.Enabled,
			})
		elseif descendant:IsA("Sound") then
			push("sound", descendant, {
				enabled = descendant.Playing,
			})
		end
	end
	return entries
end

function VfxSpawnDebug.logSpawnTree(root: Instance, event: string, context: { [string]: any }?)
	if not VfxSpawnDebug.isEnabled() then
		return
	end
	local parts = VfxSpawnDebug.collectSpawnParts(root)
	local partCount = 0
	local trailCount = 0
	local emitterCount = 0
	local issues: { string } = {}
	local rootPos = VfxSpawnDebug.positionOf(root)
	for _, entry in parts do
		if entry.role == "part" then
			partCount += 1
			if entry.anchored == true and entry.worldPos and rootPos then
				local px, py, pz = string.match(entry.worldPos, "%(([^,]+), ([^,]+), ([^%)]+)%)")
				if px and py and pz then
					local partPos = Vector3.new(tonumber(px), tonumber(py), tonumber(pz))
					if (partPos - rootPos).Magnitude > 5 then
						table.insert(
							issues,
							`anchored part far from root: {entry.fullName} at {entry.worldPos} (root {string.format("(%.2f, %.2f, %.2f)", rootPos.X, rootPos.Y, rootPos.Z)})`
						)
					end
				end
			end
		elseif entry.role == "trail" then
			trailCount += 1
			if entry.enabled == true and event == "particleSpawnTree" then
				table.insert(issues, `trail enabled inside particle clone: {entry.fullName}`)
			end
		elseif entry.role == "emitter" then
			emitterCount += 1
		end
	end
	local payload = {
		root = root:GetFullName(),
		rootClass = root.ClassName,
		partCount = partCount,
		trailCount = trailCount,
		emitterCount = emitterCount,
		totalNodes = #parts,
		issueCount = #issues,
		issues = if #issues > 0 then issues else nil,
		nodes = parts,
	}
	if context then
		for key, value in context do
			payload[key] = value
		end
	end
	Log:info(event, "Heal FX spawn tree", payload)
	if #issues > 0 then
		Log:warn(event .. "Issues", "Unexpected nodes in heal spawn", {
			root = root:GetFullName(),
			issues = issues,
		})
	end
end

function VfxSpawnDebug.info(event: string, message: string, context: { [string]: any }?)
	if not VfxSpawnDebug.isEnabled() then
		return
	end
	Log:info(event, message, context)
end

function VfxSpawnDebug.debug(event: string, message: string, context: { [string]: any }?)
	if not VfxSpawnDebug.isEnabled() then
		return
	end
	Log:debug(event, message, context)
end

function VfxSpawnDebug.warn(event: string, message: string, context: { [string]: any }?)
	if not VfxSpawnDebug.isEnabled() then
		return
	end
	Log:warn(event, message, context)
end

function VfxSpawnDebug.collectRootBaseParts(root: Instance): { BasePart }
	local out: { BasePart } = {}
	for _, descendant in root:GetDescendants() do
		if not descendant:IsA("BasePart") then
			continue
		end
		local parent = descendant.Parent
		local nestedUnderPart = false
		while parent and parent ~= root do
			if parent:IsA("BasePart") then
				nestedUnderPart = true
				break
			end
			parent = parent.Parent
		end
		if not nestedUnderPart then
			table.insert(out, descendant)
		end
	end
	return out
end

function VfxSpawnDebug.prepareCloneForHrpFollow(clone: Instance): number
	local unanchored = 0
	for _, part in VfxSpawnDebug.collectRootBaseParts(clone) do
		if part.Anchored then
			part.Anchored = false
			unanchored += 1
		end
		part.CanCollide = false
		part.Massless = true
	end
	return unanchored
end

function VfxSpawnDebug.offsetHierarchyByDelta(root: Instance, worldDelta: Vector3)
	if worldDelta.Magnitude < 1e-5 then
		return
	end
	if root:IsA("BasePart") then
		root.CFrame = root.CFrame + worldDelta
		return
	end
	if root:IsA("Model") then
		root:PivotTo(root:GetPivot() + worldDelta)
		return
	end
	for _, descendant in root:GetDescendants() do
		if not descendant:IsA("BasePart") then
			continue
		end
		local parent = descendant.Parent
		local nestedUnderPart = false
		while parent and parent ~= root do
			if parent:IsA("BasePart") then
				nestedUnderPart = true
				break
			end
			parent = parent.Parent
		end
		if not nestedUnderPart then
			descendant.CFrame = descendant.CFrame + worldDelta
		end
	end
end

return VfxSpawnDebug
