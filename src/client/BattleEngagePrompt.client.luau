--!strict
--[[
	Manual engage: when server reports patrol / world monsters in engage range (`BattleEngageStateUpdated`),
	show a compact top-right prompt. Player clicks Engage → `CardHand.start` fires `BattleEnterTest` with
	`requestedTargetIds` so the session uses that pack (server validates targets). Monsters are nudged into
	the front arc via `MonsterSlotLayout` each tick + once at session start on the server.

	Does not show while `CardHand` battle UI is already mounted or when engage state is inactive.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local HAND_GUI_NAME = "CardHand"
local ENGAGE_DEBOUNCE_SEC = 0.75

local RunService = game:GetService("RunService")
local localPlayer = Players.LocalPlayer

local bootstrapFolder = script.Parent:WaitForChild("bootstrap")

local payloadRef: any = nil
local engageRemote = ReplicatedStorage:WaitForChild("BattleEngageStateUpdated") :: RemoteEvent

local function getBootstrapCardHand(): any
	local node = bootstrapFolder:WaitForChild("CardHand")
	return require(node)
end

local function isInBattleGui(): boolean
	local pg = localPlayer:FindFirstChildWhichIsA("PlayerGui")
	if not pg then
		return false
	end
	return pg:FindFirstChild(HAND_GUI_NAME, true) ~= nil
end

local function characterAliveEnough(): boolean
	local ch = localPlayer.Character
	if not ch then
		return false
	end
	local hum = ch:FindFirstChildOfClass("Humanoid")
	if not hum then
		return false
	end
	return hum.Health > 0
end

local function shouldShow(): boolean
	if not characterAliveEnough() then
		return false
	end
	if isInBattleGui() then
		return false
	end
	local p = payloadRef
	if typeof(p) ~= "table" then
		return false
	end
	if p.engageReady ~= true then
		return false
	end
	local ids = p.candidateTargetIds
	if typeof(ids) ~= "table" or #ids == 0 then
		return false
	end
	for _, tid in ids do
		if typeof(tid) == "string" and tid ~= "" then
			return true
		end
	end
	return false
end

local function hintFromPayload(payload: any): { [string]: any }
	local idsRaw = payload.candidateTargetIds
	local cleaned: { string } = {}
	if typeof(idsRaw) == "table" then
		for _, v in idsRaw do
			if typeof(v) == "string" and v ~= "" then
				table.insert(cleaned, v)
			end
		end
	end
	local zoneId = if typeof(payload.zoneId) == "string" then payload.zoneId else nil
	local nm = if typeof(payload.nearestMonsterId) == "string" then payload.nearestMonsterId else nil
	local nb = if typeof(payload.nearestBattleTargetId) == "string" then payload.nearestBattleTargetId else nil
	return {
		requestedTargetIds = if #cleaned > 0 then cleaned else nil,
		requestedMonsterId = nm,
		requestedZoneId = zoneId,
		requestedBattleTargetId = nb,
	}
end

local lastEngageAttempt = -math.huge

local function buildPromptGui(): ScreenGui
	local sg = Instance.new("ScreenGui")
	sg.Name = "BattleEngagePrompt"
	sg.IgnoreGuiInset = false
	sg.ResetOnSpawn = false
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.DisplayOrder = 120

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -16, 0, 12)
	panel.Size = UDim2.fromOffset(200, 86)
	panel.BackgroundColor3 = Color3.fromRGB(26, 30, 36)
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Parent = sg

	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 8)
	round.Parent = panel

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(80, 90, 106)
	stroke.Thickness = 1
	stroke.Transparency = 0.35
	stroke.Parent = panel

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 13
	title.TextColor3 = Color3.fromRGB(230, 234, 240)
	title.Text = "Encounter"
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 18)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = panel

	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "CountHint"
	countLabel.BackgroundTransparency = 1
	countLabel.Font = Enum.Font.Gotham
	countLabel.TextSize = 12
	countLabel.TextColor3 = Color3.fromRGB(160, 170, 186)
	countLabel.Text = ""
	countLabel.Position = UDim2.fromOffset(12, 28)
	countLabel.Size = UDim2.new(1, -24, 0, 16)
	countLabel.TextXAlignment = Enum.TextXAlignment.Left
	countLabel.Parent = panel

	local btn = Instance.new("TextButton")
	btn.Name = "EngageBtn"
	btn.Text = "Engage"
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 14
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.AutoButtonColor = true
	btn.BackgroundColor3 = Color3.fromRGB(52, 110, 78)
	btn.Size = UDim2.new(1, -24, 0, 34)
	btn.Position = UDim2.fromOffset(12, 48)
	btn.BorderSizePixel = 0
	btn.Parent = panel

	local btnRound = Instance.new("UICorner")
	btnRound.CornerRadius = UDim.new(0, 6)
	btnRound.Parent = btn

	sg.Parent = localPlayer:WaitForChild("PlayerGui")

	btn.MouseButton1Click:Connect(function()
		if not shouldShow() then
			return
		end
		local clock = os.clock()
		if clock - lastEngageAttempt < ENGAGE_DEBOUNCE_SEC then
			return
		end
		lastEngageAttempt = clock

		local p = payloadRef
		if typeof(p) ~= "table" then
			return
		end
		local hint = hintFromPayload(p)
		if not hint.requestedTargetIds or #hint.requestedTargetIds == 0 then
			return
		end
		local monsterId = hint.requestedMonsterId
		local CardHand = getBootstrapCardHand()
		task.defer(function()
			local okStart, errMsg = pcall(function()
				CardHand.start(
					if monsterId and monsterId ~= "" then monsterId else nil,
					hint :: any
				)
			end)
			if not okStart then
				warn(("[BattleEngagePrompt] CardHand.start failed: %s"):format(tostring(errMsg)))
			end
		end)
	end)

	return sg
end

local rootJanitor = Janitor.new()
local gui: ScreenGui? = nil

local function updateVisibilityNow()
	local want = shouldShow()
	local g = gui
	if not want then
		if g then
			g.Enabled = false
		end
		return
	end
	if not gui then
		gui = buildPromptGui()
	end
	(gui :: ScreenGui).Enabled = true
	local ids = typeof(payloadRef) == "table" and payloadRef.candidateTargetIds
	local n = 0
	if typeof(ids) == "table" then
		for _, t in ids do
			if typeof(t) == "string" and t ~= "" then
				n += 1
			end
		end
	end
	local panel = gui:FindFirstChild("Panel")
	local countLabel = panel and panel:FindFirstChild("CountHint")
	if countLabel and countLabel:IsA("TextLabel") then
		countLabel.Text = if n == 1 then "1 foe in range" else (`{n} foes in range`)
	end
end

rootJanitor:Add(
	engageRemote.OnClientEvent:Connect(function(payload: any)
		payloadRef = if typeof(payload) == "table" then payload else nil
		task.defer(updateVisibilityNow)
	end),
	"Disconnect"
)

rootJanitor:Add(
	RunService.Heartbeat:Connect(function()
		-- Covers CardHand teardown / respawn without a fresh engage push.
		updateVisibilityNow()
	end),
	"Disconnect"
)
