--!strict
-- EditableMesh UV offset VFX is moved under Beta due practical memory limits.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

export type Direction = "U" | "V"
export type Config = {
	tag: string?,
	speed: number?,
	direction: Direction?,
	fps: number?,
	stretchU: number?,
	stretchV: number?,
}

export type Attachment = {
	Disconnect: () -> (),
}

local DEFAULT_TAG = "UvOffset"
local DEFAULT_SPEED = 1
local DEFAULT_DIRECTION: Direction = "U"
local DEFAULT_FPS = 24
local DEFAULT_STRETCH_U = 1
local DEFAULT_STRETCH_V = 1

local UvOffset = {}
local attached: { [MeshPart]: Attachment } = {}

local function createEditableMeshForPart(object: MeshPart): (any?, boolean)
	local assetAny = AssetService :: any

	local okFromPart, fromPartResult = pcall(function()
		return assetAny:CreateEditableMeshFromPartAsync(object)
	end)
	if okFromPart and fromPartResult ~= nil then
		return fromPartResult, false
	end

	local okFromContent, fromContentResult = pcall(function()
		return assetAny:CreateEditableMeshAsync(object.MeshContent)
	end)
	if okFromContent and fromContentResult ~= nil then
		return fromContentResult, true
	end

	return nil, false
end

function UvOffset.attach(object: MeshPart, config: Config?): Attachment?
	local editableMesh, needsApply = createEditableMeshForPart(object)
	if editableMesh == nil then
		warn("[UvOffset] EditableMesh creation failed for", object:GetFullName())
		return nil
	end

	if needsApply then
		local okApply, applyErr = pcall(function()
			local env = getfenv()
			local contentApi = (env :: any).Content
			local meshContent = contentApi.fromObject(editableMesh)
			local tempMeshPart = (AssetService :: any):CreateMeshPartAsync(meshContent)
			object:ApplyMesh(tempMeshPart)
			tempMeshPart:Destroy()
		end)
		if not okApply then
			warn("[UvOffset] ApplyMesh step failed for", object:GetFullName(), applyErr)
		end
	end

	local uvIds = editableMesh:GetUVs()
	local baseUVs: { [number]: Vector2 } = {}
	for _, uvId in ipairs(uvIds) do
		local uv = editableMesh:GetUV(uvId)
		if uv ~= nil then
			baseUVs[uvId] = uv
		end
	end
	if next(baseUVs) == nil then
		return nil
	end

	local speed = if config and config.speed ~= nil then config.speed else DEFAULT_SPEED
	local direction = if config and config.direction ~= nil then config.direction else DEFAULT_DIRECTION
	local fps = if config and config.fps ~= nil and config.fps > 0 then config.fps else DEFAULT_FPS
	local stretchU = if config and config.stretchU ~= nil then config.stretchU else DEFAULT_STRETCH_U
	local stretchV = if config and config.stretchV ~= nil then config.stretchV else DEFAULT_STRETCH_V

	local elapsed = 0
	local accumulator = 0
	local step = 1 / fps
	local isDisconnected = false

	local connection = RunService.RenderStepped:Connect(function(deltaTime)
		accumulator += deltaTime
		if accumulator < step then
			return
		end
		accumulator -= step
		elapsed += step

		local offset = speed * elapsed
		for _, uvId in ipairs(uvIds) do
			local base = baseUVs[uvId]
			if base ~= nil then
				local u = base.X * stretchU
				local v = base.Y * stretchV
				if direction == "V" then
					v += offset
				else
					u += offset
				end
				editableMesh:SetUV(uvId, Vector2.new(u, v))
			end
		end
	end)

	return {
		Disconnect = function()
			if isDisconnected then
				return
			end
			isDisconnected = true
			if connection.Connected then
				connection:Disconnect()
			end
			pcall(function()
				(editableMesh :: any):Destroy()
			end)
		end,
	}
end

function UvOffset.start(config: Config?): { Attachment }
	local tag = if config and config.tag ~= nil then config.tag else DEFAULT_TAG
	local attachments: { Attachment } = {}

	local function tryAttach(inst: Instance)
		if inst:IsA("MeshPart") then
			local meshPart = inst :: MeshPart
			if attached[meshPart] ~= nil then
				return
			end
			local attachment = UvOffset.attach(meshPart, config)
			if attachment ~= nil then
				attached[meshPart] = attachment
				table.insert(attachments, attachment)
			end
		end
	end

	for _, inst in CollectionService:GetTagged(tag) do
		tryAttach(inst)
	end
	task.defer(function()
		for _, inst in CollectionService:GetTagged(tag) do
			tryAttach(inst)
		end
	end)
	task.delay(2, function()
		for _, inst in CollectionService:GetTagged(tag) do
			tryAttach(inst)
		end
	end)

	CollectionService:GetInstanceAddedSignal(tag):Connect(tryAttach)

	return attachments
end

return UvOffset
