--!strict
--[[
	Squishy surface deformation core (production).
	Per-vertex spring-mass fluid squash via EditableMesh — no shape keys, no bones.

	Design:
	  - contact injects VELOCITY (springy overshoot + ripple), not raw position adds
	  - dent depth clamped to a fraction of contact radius (no vertex blow-ups)
	  - directions computed purely in mesh space (rotation-safe)
	  - neighbor coupling propagates waves outward from the step
	  - sparse sim: only awake vertices cost anything

	Client-only visuals (EditableMesh does not replicate).
	destroy() restores the original asset mesh and frees the editable memory budget.
	Tip: enable DoubleSided on squishy MeshParts in Studio if deep dents reveal backfaces.

	Driven by src/client/world/SquishySurface.luau (tag "Squishy").
]]

local AssetService = game:GetService("AssetService")

export type FluidConfig = {
	stiffness: number?, -- spring back to rest (1/s^2)
	damping: number?, -- velocity damping (1/s)
	coupling: number?, -- pull toward neighbor average (1/s^2)
	maxDentFraction: number?, -- max vertex offset as fraction of contact radius
	outRatio: number?, -- sideways impulse as fraction of down impulse (volume feel)
	debug: boolean?, -- print ready line on start
}

export type FluidSession = {
	mesh: MeshPart,
	editable: EditableMesh,
	vertexCount: number,
	-- Returns number of verts hit so callers can debug "nothing happens".
	applyContact: (self: FluidSession, worldPos: Vector3, radiusWorld: number, impulseWorld: number) -> number,
	step: (self: FluidSession, dt: number) -> (),
	getActiveCount: (self: FluidSession) -> number,
	getMaxOffset: (self: FluidSession) -> number,
	-- Current dent depth (world studs, positive = down) under a world point. For character sink.
	getDepthAt: (self: FluidSession, worldPos: Vector3, radiusWorld: number) -> number,
	destroy: (self: FluidSession) -> (),
}

-- Steady dent depth ≈ press / stiffness (press comes from the client driver).
local DEFAULTS = {
	stiffness = 60,
	damping = 8,
	coupling = 30,
	maxDentFraction = 0.55,
	outRatio = 0.35,
}

-- Safety valve: stop spreading wave activation past this many simulated verts.
local MAX_ACTIVE = 6000
local SLEEP_EPS = 1e-3
local SPREAD_EPS = 5e-3
local MAX_STEP_DT = 1 / 30

local SquishySurfaceDeform = {}

local function contentFromObject(obj: any): any
	return (Content :: any).fromObject(obj)
end

local function contentFromUri(uri: string): any
	return (Content :: any).fromUri(uri)
end

local function findMeshPartUnder(inst: Instance): MeshPart?
	if inst:IsA("MeshPart") then
		return inst
	end
	return inst:FindFirstChildWhichIsA("MeshPart", true)
end

export type MeshFit = {
	center: Vector3,
	extents: Vector3,
}

local function computeMeshFit(editable: EditableMesh): MeshFit
	local ids = editable:GetVertices()
	assert(#ids > 0, "[Squishy] mesh has no vertices")
	local p0 = editable:GetPosition(ids[1])
	local minV, maxV = p0, p0
	for _, id in ids do
		local p = editable:GetPosition(id)
		minV = Vector3.new(math.min(minV.X, p.X), math.min(minV.Y, p.Y), math.min(minV.Z, p.Z))
		maxV = Vector3.new(math.max(maxV.X, p.X), math.max(maxV.Y, p.Y), math.max(maxV.Z, p.Z))
	end
	local extents = maxV - minV
	return {
		center = (minV + maxV) * 0.5,
		extents = Vector3.new(
			math.max(extents.X, 1e-5),
			math.max(extents.Y, 1e-5),
			math.max(extents.Z, 1e-5)
		),
	}
end

local function worldToMeshLocal(meshPart: MeshPart, worldPos: Vector3, fit: MeshFit): Vector3
	local objectPos = meshPart.CFrame:PointToObjectSpace(worldPos)
	local size = meshPart.Size
	return fit.center
		+ Vector3.new(
			objectPos.X * (fit.extents.X / math.max(size.X, 1e-5)),
			objectPos.Y * (fit.extents.Y / math.max(size.Y, 1e-5)),
			objectPos.Z * (fit.extents.Z / math.max(size.Z, 1e-5))
		)
end

local function meshVecFromWorld(meshPart: MeshPart, worldVec: Vector3, fit: MeshFit): Vector3
	local objectVec = meshPart.CFrame:VectorToObjectSpace(worldVec)
	local size = meshPart.Size
	return Vector3.new(
		objectVec.X * (fit.extents.X / math.max(size.X, 1e-5)),
		objectVec.Y * (fit.extents.Y / math.max(size.Y, 1e-5)),
		objectVec.Z * (fit.extents.Z / math.max(size.Z, 1e-5))
	)
end

local function worldRadiusToMesh(meshPart: MeshPart, worldRadius: number, fit: MeshFit): number
	local size = meshPart.Size
	local sx = fit.extents.X / math.max(size.X, 1e-5)
	local sy = fit.extents.Y / math.max(size.Y, 1e-5)
	local sz = fit.extents.Z / math.max(size.Z, 1e-5)
	return worldRadius * ((sx + sy + sz) / 3)
end

local function createEditableFromMeshPart(meshPart: MeshPart): EditableMesh
	local editable: EditableMesh? = nil

	local okContent, em1 = pcall(function()
		return AssetService:CreateEditableMeshAsync(meshPart.MeshContent, { FixedSize = true })
	end)
	if okContent and em1 ~= nil then
		editable = em1
	elseif not okContent then
		warn("[Squishy] MeshContent failed:", em1)
	end

	if editable == nil and meshPart.MeshId ~= "" then
		local okUri, em2 = pcall(function()
			return AssetService:CreateEditableMeshAsync(contentFromUri(meshPart.MeshId), { FixedSize = true })
		end)
		if okUri and em2 ~= nil then
			editable = em2
		elseif not okUri then
			warn("[Squishy] MeshId uri failed:", em2)
		end
	end

	if editable == nil then
		error(
			string.format(
				"[Squishy] CreateEditableMeshAsync failed on %s (MeshId=%s)",
				meshPart:GetFullName(),
				meshPart.MeshId
			)
		)
	end
	return editable
end

function SquishySurfaceDeform.resolveMeshPart(inst: Instance): MeshPart?
	return findMeshPartUnder(inst)
end

function SquishySurfaceDeform.start(targetInst: Instance, config: FluidConfig?): FluidSession
	local cfg = config or {}
	local stiffness = cfg.stiffness or DEFAULTS.stiffness
	local damping = cfg.damping or DEFAULTS.damping
	local coupling = cfg.coupling or DEFAULTS.coupling
	local maxDentFraction = cfg.maxDentFraction or DEFAULTS.maxDentFraction
	local outRatio = cfg.outRatio or DEFAULTS.outRatio

	local mesh = findMeshPartUnder(targetInst)
	if not mesh then
		error(string.format("[Squishy] no MeshPart under %s", targetInst:GetFullName()))
	end
	-- Captured before ApplyMesh so destroy() can restore the original asset and free the budget.
	local originalMeshId = mesh.MeshId

	local editable = createEditableFromMeshPart(mesh)
	local fit = computeMeshFit(editable)

	local allIds = editable:GetVertices()
	local rest: { [number]: Vector3 } = {}
	local adjacency: { [number]: { number } } = {}
	for _, id in allIds do
		rest[id] = editable:GetPosition(id)
		adjacency[id] = editable:GetAdjacentVertices(id)
	end
	if cfg.debug then
		print(string.format("[Squishy] ready: %d verts on %s", #allIds, mesh:GetFullName()))
	end
	if #allIds < 64 then
		warn(
			string.format(
				"[Squishy] mesh only has %d verts — dents need density. Subdivide the mesh in Blender (aim 500+ verts on the walk surface).",
				#allIds
			)
		)
	end

	local temp = AssetService:CreateMeshPartAsync(contentFromObject(editable))
	mesh:ApplyMesh(temp)
	temp:Destroy()

	-- Sparse sim state: only touched/awake vertices carry entries.
	local offset: { [number]: Vector3 } = {}
	local velocity: { [number]: Vector3 } = {}
	local activeCount = 0
	local maxDentMesh = worldRadiusToMesh(mesh, 2, fit) * maxDentFraction

	local function wake(id: number)
		if offset[id] == nil then
			if activeCount >= MAX_ACTIVE then
				return
			end
			offset[id] = Vector3.zero
			velocity[id] = Vector3.zero
			activeCount += 1
		end
	end

	local function sleep(id: number)
		if offset[id] ~= nil then
			offset[id] = nil
			velocity[id] = nil
			activeCount -= 1
			editable:SetPosition(id, rest[id])
		end
	end

	local session: FluidSession
	session = {
		mesh = mesh,
		editable = editable,
		vertexCount = #allIds,

		applyContact = function(_self, worldPos: Vector3, radiusWorld: number, impulseWorld: number): number
			local contactMesh = worldToMeshLocal(mesh, worldPos, fit)
			local radiusMesh = worldRadiusToMesh(mesh, radiusWorld, fit)
			local rSafe = math.max(radiusMesh, 1e-4)
			maxDentMesh = math.max(maxDentMesh, radiusMesh * maxDentFraction)

			local downMesh = meshVecFromWorld(mesh, Vector3.new(0, -impulseWorld, 0), fit)
			local downDir = if downMesh.Magnitude > 1e-6 then downMesh.Unit else -Vector3.yAxis
			local outMag = downMesh.Magnitude * outRatio

			local hit = 0
			for _, id in editable:FindVerticesWithinSphere(contactMesh, radiusMesh) do
				local restPos = rest[id]
				if not restPos then
					continue
				end
				local delta = restPos - contactMesh
				local t = 1 - math.clamp(delta.Magnitude / rSafe, 0, 1)
				local falloff = t * t
				if falloff <= 1e-4 then
					continue
				end

				wake(id)
				local vel = velocity[id]
				if vel == nil then
					continue -- MAX_ACTIVE hit
				end

				-- Sideways component perpendicular to the push (mesh space only — rotation-safe).
				local radial = delta - downDir * delta:Dot(downDir)
				local outMesh = if radial.Magnitude > 1e-4 then radial.Unit * outMag else Vector3.zero

				velocity[id] = vel + (downMesh + outMesh) * falloff
				hit += 1
			end
			return hit
		end,

		getActiveCount = function(_self): number
			return activeCount
		end,

		getMaxOffset = function(_self): number
			local maxMag = 0
			for _, off in offset do
				local m = off.Magnitude
				if m > maxMag then
					maxMag = m
				end
			end
			return maxMag
		end,

		getDepthAt = function(_self, worldPos: Vector3, radiusWorld: number): number
			if next(offset) == nil then
				return 0
			end
			local contactMesh = worldToMeshLocal(mesh, worldPos, fit)
			local radiusMesh = worldRadiusToMesh(mesh, radiusWorld, fit)
			local downMesh = meshVecFromWorld(mesh, -Vector3.yAxis, fit)
			local meshPerWorld = downMesh.Magnitude
			if meshPerWorld < 1e-6 then
				return 0
			end
			local downDir = downMesh / meshPerWorld

			local maxDown = 0
			-- Search wider than the dent: displaced verts sit below their rest sphere.
			for _, id in editable:FindVerticesWithinSphere(contactMesh, radiusMesh * 1.5) do
				local off = offset[id]
				if off then
					local d = off:Dot(downDir)
					if d > maxDown then
						maxDown = d
					end
				end
			end
			return maxDown / meshPerWorld
		end,

		step = function(_self, dt: number)
			if next(offset) == nil then
				return
			end
			local h = math.min(dt, MAX_STEP_DT)

			local ids: { number } = {}
			for id in offset do
				table.insert(ids, id)
			end

			for _, id in ids do
				local off = offset[id] :: Vector3
				local vel = velocity[id] :: Vector3

				-- Neighbor average (missing/sleeping neighbors count as zero = rest).
				local avg = Vector3.zero
				local neighbors = adjacency[id]
				local n = if neighbors then #neighbors else 0
				if n > 0 then
					for _, nid in neighbors do
						local no = offset[nid]
						if no then
							avg += no
						end
					end
					avg = avg / n
				end

				local force = off * -stiffness + (avg - off) * coupling + vel * -damping
				vel += force * h
				off += vel * h

				local mag = off.Magnitude
				if mag > maxDentMesh then
					off = off * (maxDentMesh / mag)
				end

				if mag < SLEEP_EPS and vel.Magnitude < SLEEP_EPS then
					sleep(id)
				else
					offset[id] = off
					velocity[id] = vel
					editable:SetPosition(id, rest[id] + off)
				end
			end

			-- Wave spread: wake neighbors of displaced verts so coupling can pull them next frame.
			if activeCount < MAX_ACTIVE then
				for _, id in ids do
					local off = offset[id]
					if off and off.Magnitude > SPREAD_EPS then
						for _, nid in adjacency[id] do
							wake(nid)
						end
					end
				end
			end
		end,

		-- Yields briefly (mesh restore). Frees this mesh's editable memory budget immediately.
		destroy = function(_self)
			for id, p in rest do
				editable:SetPosition(id, p)
			end
			if originalMeshId ~= "" then
				local okRestore, restored = pcall(function()
					return AssetService:CreateMeshPartAsync(contentFromUri(originalMeshId))
				end)
				if okRestore and restored then
					mesh:ApplyMesh(restored)
					restored:Destroy()
				else
					warn("[Squishy] could not restore original mesh for", mesh:GetFullName(), restored)
				end
			end
			editable:Destroy()
		end,
	}

	return session
end

return SquishySurfaceDeform
