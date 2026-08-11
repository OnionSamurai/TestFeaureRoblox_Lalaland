--!strict
--[[
	Squishy surfaces (production client system).
	Tag any Model/MeshPart "Squishy" (CollectionService) → fluid vertex squash + ripple
	under the character's feet, and the character sinks with the dent.
	No tags in the place → the system idles silently at near-zero cost.

	POOLED PLUG-IN/OUT (editable memory budget safe):
	  Any number of tagged instances (100+ ok). Only the nearest few hold a live
	  EditableMesh (CONFIG.maxSessions). Far/settled surfaces are released back to their
	  original asset mesh, freeing the client editable budget.

	Per-instance overrides (optional attributes on the tagged instance):
	  Squish_Press      — dent force (sensitivity to touch)
	  Squish_Stiffness  — spring back to shape
	  Squish_Damping    — wobble decay (lower = jigglier)
	  Squish_Coupling   — ripple spread
	  Squish_OutRatio   — sideways bulge

	Requires "Allow Mesh & Image APIs" enabled in Game Settings → Security for
	published experiences (EditableMesh permission).

	Tip: enable DoubleSided on squishy MeshParts in Studio (not scriptable).
	Started from Main.client.luau. Core math: Shared/world/SquishySurfaceDeform.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))
local SquishySurfaceDeform =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("world"):WaitForChild("SquishySurfaceDeform"))

--------------------------------------------------------------------------------
-- CONFIG — all feel/behavior dials in one place
--------------------------------------------------------------------------------
local CONFIG = {
	tag = "Squishy",

	-- Squishiness (defaults; per-instance Squish_* attributes override)
	pressPerSecond = 90, -- touch sensitivity: dent force. Steady depth ≈ press / stiffness
	stiffness = 60, -- spring back to shape (higher = firmer, shallower)
	damping = 8, -- wobble decay (lower = jigglier, longer ripple)
	coupling = 30, -- how far ripples spread to neighbor verts
	outRatio = 0.35, -- sideways bulge vs downward push
	contactRadius = 2.5, -- world studs around each foot

	-- Character sink (ride the surface down/up at its squish speed)
	sinkEnabled = true,
	sinkFactor = 0.9, -- fraction of dent depth the character follows
	sinkResponse = 14, -- how tightly hip follows the dent (higher = tighter)
	sinkMax = 3, -- world studs, safety clamp

	-- Plug-in/out pool (editable memory budget)
	maxSessions = 4, -- live EditableMeshes at once
	activateRange = 40, -- plug in when character closer than this (studs)
	releaseRange = 60, -- plug out when farther AND settled
	forceReleaseRange = 120, -- plug out immediately
	manageEvery = 0.4, -- seconds between pool decisions
	failCooldown = 5, -- retry delay after a budget failure

	debug = false, -- Output logging (plug in/out, touch stats)
}
--------------------------------------------------------------------------------

local PROBE_NAMES = { "LeftFoot", "RightFoot", "Left Leg", "Right Leg" }
local CONTACT_PAD = 1.5

local SquishySurface = {}

type Entry = {
	inst: Instance,
	mesh: MeshPart,
	session: SquishySurfaceDeform.FluidSession?,
	starting: boolean,
	failedUntil: number,
	press: number,
}

local _active = false
local _janitor: any = nil
local _entries: { [Instance]: Entry } = {}

-- Character sink state
local _baseHip: number? = nil
local _currentSink = 0

local function dprint(...)
	if CONFIG.debug then
		print("[Squishy]", ...)
	end
end

local function attrNumber(inst: Instance, name: string, fallback: number): number
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else fallback
end

local function collectProbes(character: Model): { Vector3 }
	local points: { Vector3 } = {}
	for _, name in PROBE_NAMES do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			table.insert(points, part.Position - Vector3.new(0, part.Size.Y * 0.5, 0))
		end
	end
	if #points == 0 then
		local hrp = character:FindFirstChild("HumanoidRootPart")
		if hrp and hrp:IsA("BasePart") then
			table.insert(points, hrp.Position - Vector3.new(0, 3, 0))
		end
	end
	return points
end

local function isNearMesh(mesh: MeshPart, worldPos: Vector3): boolean
	local localPos = mesh.CFrame:PointToObjectSpace(worldPos)
	local half = mesh.Size * 0.5 + Vector3.one * CONTACT_PAD
	return math.abs(localPos.X) <= half.X
		and math.abs(localPos.Y) <= half.Y
		and math.abs(localPos.Z) <= half.Z
end

local function distanceTo(mesh: MeshPart, from: Vector3): number
	return math.max(0, (mesh.Position - from).Magnitude - mesh.Size.Magnitude * 0.5)
end

--------------------------------------------------------------------------------
-- Pool
--------------------------------------------------------------------------------

local function releaseEntry(entry: Entry, reason: string)
	local session = entry.session
	if session then
		entry.session = nil
		session:destroy()
		dprint(string.format("released %s (%s)", entry.mesh:GetFullName(), reason))
	end
end

local function addTarget(inst: Instance)
	if _entries[inst] then
		return
	end
	if not inst:IsDescendantOf(Workspace) then
		return
	end
	local mesh = SquishySurfaceDeform.resolveMeshPart(inst)
	if not mesh then
		return
	end
	_entries[inst] = {
		inst = inst,
		mesh = mesh,
		session = nil,
		starting = false,
		failedUntil = 0,
		press = attrNumber(inst, "Squish_Press", CONFIG.pressPerSecond),
	}
	dprint("target added:", inst:GetFullName())
end

local function removeTarget(inst: Instance)
	local entry = _entries[inst]
	if entry then
		releaseEntry(entry, "untagged/removed")
		_entries[inst] = nil
	end
end

local function sessionCount(): number
	local n = 0
	for _, entry in _entries do
		if entry.session or entry.starting then
			n += 1
		end
	end
	return n
end

local function startEntry(entry: Entry)
	entry.starting = true
	task.spawn(function()
		local inst = entry.inst
		local ok, sessionOrErr = pcall(function()
			return SquishySurfaceDeform.start(inst, {
				stiffness = attrNumber(inst, "Squish_Stiffness", CONFIG.stiffness),
				damping = attrNumber(inst, "Squish_Damping", CONFIG.damping),
				coupling = attrNumber(inst, "Squish_Coupling", CONFIG.coupling),
				outRatio = attrNumber(inst, "Squish_OutRatio", CONFIG.outRatio),
				debug = CONFIG.debug,
			})
		end)
		entry.starting = false
		if not _active then
			if ok then
				(sessionOrErr :: SquishySurfaceDeform.FluidSession):destroy()
			end
			return
		end
		if ok then
			entry.session = sessionOrErr :: SquishySurfaceDeform.FluidSession
			entry.press = attrNumber(inst, "Squish_Press", CONFIG.pressPerSecond)
			dprint(string.format("plugged in %s (%d/%d)", entry.mesh:GetFullName(), sessionCount(), CONFIG.maxSessions))
		else
			entry.failedUntil = os.clock() + CONFIG.failCooldown
			warn("[Squishy] plug-in failed (editable budget?):", entry.mesh:GetFullName(), sessionOrErr)
		end
	end)
end

local function manage(charPos: Vector3)
	for _, entry in _entries do
		local session = entry.session
		if session then
			local dist = distanceTo(entry.mesh, charPos)
			if dist > CONFIG.forceReleaseRange then
				releaseEntry(entry, "far")
			elseif dist > CONFIG.releaseRange and session:getActiveCount() == 0 then
				releaseEntry(entry, "settled + out of range")
			end
		end
	end

	local candidates: { { entry: Entry, dist: number } } = {}
	local now = os.clock()
	for _, entry in _entries do
		if not entry.session and not entry.starting and now >= entry.failedUntil then
			local dist = distanceTo(entry.mesh, charPos)
			if dist <= CONFIG.activateRange then
				table.insert(candidates, { entry = entry, dist = dist })
			end
		end
	end
	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)

	for _, c in candidates do
		if sessionCount() >= CONFIG.maxSessions then
			break
		end
		startEntry(c.entry)
	end
end

--------------------------------------------------------------------------------
-- Character sink
--------------------------------------------------------------------------------

local function updateSink(character: Model, targetDepth: number, dt: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if _baseHip == nil then
		_baseHip = humanoid.HipHeight
	end
	local baseHip = _baseHip :: number

	local target = math.clamp(targetDepth * CONFIG.sinkFactor, 0, CONFIG.sinkMax)
	local alpha = math.clamp(CONFIG.sinkResponse * dt, 0, 1)
	_currentSink += (target - _currentSink) * alpha
	if _currentSink < 1e-3 and target == 0 then
		_currentSink = 0
	end

	humanoid.HipHeight = baseHip - _currentSink
end

local function resetSink()
	_currentSink = 0
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and _baseHip then
		humanoid.HipHeight = _baseHip
	end
	_baseHip = nil
end

--------------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------------

local function stopAll()
	if _janitor then
		_janitor:Destroy()
		_janitor = nil
	end
	for inst, entry in _entries do
		releaseEntry(entry, "stopped")
		_entries[inst] = nil
	end
	resetSink()
	_active = false
end

function SquishySurface.start()
	if _active then
		return
	end
	_janitor = Janitor.new()
	_active = true

	for _, inst in CollectionService:GetTagged(CONFIG.tag) do
		addTarget(inst)
	end
	_janitor:Add(CollectionService:GetInstanceAddedSignal(CONFIG.tag):Connect(addTarget), "Disconnect")
	_janitor:Add(CollectionService:GetInstanceRemovedSignal(CONFIG.tag):Connect(removeTarget), "Disconnect")

	_janitor:Add(
		Players.LocalPlayer.CharacterAdded:Connect(function()
			_baseHip = nil
			_currentSink = 0
		end),
		"Disconnect"
	)

	local manageAcc = 0
	local debugAcc = 0

	_janitor:Add(
		RunService.Heartbeat:Connect(function(dt)
			if next(_entries) == nil then
				return -- no Squishy tags in the place: fully silent, near-zero cost
			end

			local character = Players.LocalPlayer.Character
			local hrp = character and character:FindFirstChild("HumanoidRootPart")

			if hrp and hrp:IsA("BasePart") then
				manageAcc += dt
				if manageAcc >= CONFIG.manageEvery then
					manageAcc = 0
					manage(hrp.Position)
				end
			end

			local touchingProbes = 0
			local hitVerts = 0
			local maxDepth = 0
			local probes = if character then collectProbes(character) else nil

			for _, entry in _entries do
				local session = entry.session
				if not session then
					continue
				end
				local touchedThis = false
				if probes then
					for _, worldPos in probes do
						if isNearMesh(session.mesh, worldPos) then
							touchingProbes += 1
							touchedThis = true
							hitVerts += session:applyContact(worldPos, CONFIG.contactRadius, entry.press * dt)
						end
					end
				end
				session:step(dt)

				if touchedThis and CONFIG.sinkEnabled and probes and #probes > 0 then
					local center = Vector3.zero
					for _, p in probes do
						center += p
					end
					center /= #probes
					local depth = session:getDepthAt(center, CONFIG.contactRadius)
					if depth > maxDepth then
						maxDepth = depth
					end
				end
			end

			if character and CONFIG.sinkEnabled then
				updateSink(character, maxDepth, dt)
			end

			if CONFIG.debug then
				debugAcc += dt
				if debugAcc >= 1 and touchingProbes > 0 then
					debugAcc = 0
					dprint(
						string.format(
							"probes=%d hitVerts=%d sessions=%d/%d sink=%.2f",
							touchingProbes,
							hitVerts,
							sessionCount(),
							CONFIG.maxSessions,
							_currentSink
						)
					)
				end
			end
		end),
		"Disconnect"
	)

	dprint(string.format("active — tag '%s', up to %d live sessions", CONFIG.tag, CONFIG.maxSessions))
end

function SquishySurface.stop()
	stopAll()
end

return SquishySurface
