--[[
	Shows a red Highlight on monsters the server reports as inside engage range (candidateTargetIds),
	before the player presses Engage. Uses Highlight so server MonsterRuntime tint is unchanged.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local HIGHLIGHT_NAME = "EngageRangeHighlight"
local FILL = Color3.fromRGB(220, 40, 40)
local OUTLINE = Color3.fromRGB(255, 90, 90)

local function resolveHostFromTagged(inst: Instance): Instance?
	if inst:IsA("Model") then
		return inst
	end
	local model = inst:FindFirstAncestorOfClass("Model")
	if model then
		return model
	end
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("SpritePart") then
		local m2 = inst:FindFirstAncestorOfClass("Model")
		if m2 then
			return m2
		end
	end
	return nil
end

local function readAttrChain(first: Instance?, name: string): string?
	local cur: Instance? = first
	while cur do
		local v = cur:GetAttribute(name)
		if typeof(v) == "string" and v ~= "" then
			return v
		end
		cur = cur.Parent
	end
	return nil
end

--- Ephemeral highlights only; remote connection lives in `rootJanitor`.
local highlightJanitor: any = nil
local rootJanitor = Janitor.new()

local function clearHighlights()
	if highlightJanitor then
		highlightJanitor:Cleanup()
		highlightJanitor = nil
	end
end

local function attachHighlight(host: Instance)
	local h = Instance.new("Highlight")
	h.Name = HIGHLIGHT_NAME
	h.Adornee = host
	h.FillColor = FILL
	h.OutlineColor = OUTLINE
	h.FillTransparency = 0.65
	h.OutlineTransparency = 0.15
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = host
	highlightJanitor:Add(h, "Destroy")
end

local function syncFromPayload(payload: any)
	clearHighlights()
	if typeof(payload) ~= "table" or payload.engageReady ~= true then
		return
	end
	local ids = payload.candidateTargetIds
	if typeof(ids) ~= "table" or #ids == 0 then
		return
	end
	highlightJanitor = Janitor.new()
	local want: { [string]: boolean } = {}
	for _, id in ids do
		if typeof(id) == "string" and id ~= "" then
			want[id] = true
		end
	end
	local appliedTarget: { [string]: boolean } = {}
	for _, inst in CollectionService:GetTagged("monster") do
		local host = resolveHostFromTagged(inst)
		if host then
			local bt = readAttrChain(host, "BattleTargetId")
			if bt and want[bt] and not appliedTarget[bt] then
				appliedTarget[bt] = true
				attachHighlight(host)
			end
		end
	end
end

local engageRemote = ReplicatedStorage:WaitForChild("BattleEngageStateUpdated")
if engageRemote:IsA("RemoteEvent") then
	rootJanitor:Add((engageRemote :: RemoteEvent).OnClientEvent:Connect(syncFromPayload), "Disconnect")
end
