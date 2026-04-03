--[[
	Coins UI: displays the player's coin count above the character's head.
	Uses BillboardGui attached to Head. Listens to CoinsUpdated from server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local COINS_UPDATED_NAME = "CoinsUpdated"
local GET_COINS_NAME = "GetCoins"
local STUDDS_ABOVE_HEAD = 2

local function createBillboardGui(parent: BasePart): BillboardGui
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "CoinsUI"
	billboard.Adornee = parent
	billboard.StudsOffset = Vector3.new(0, STUDDS_ABOVE_HEAD, 0)
	billboard.Size = UDim2.new(0, 80, 0, 30)
	billboard.AlwaysOnTop = true

	local label = Instance.new("TextLabel")
	label.Name = "CoinsLabel"
	label.Size = UDim2.new(1, 0, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 20
	label.TextColor3 = Color3.fromRGB(255, 215, 0)
	label.Text = "..."
	label.Parent = billboard

	return billboard
end

local function start()
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui")

	local coinsUpdated = ReplicatedStorage:WaitForChild(COINS_UPDATED_NAME, 5)
	local getCoins = ReplicatedStorage:WaitForChild(GET_COINS_NAME, 5)
	if not coinsUpdated or not coinsUpdated:IsA("RemoteEvent") or not getCoins or not getCoins:IsA("RemoteFunction") then
		warn("[CoinsUI] Coins remotes not found (waited 5s). Ensure server has started.")
		return
	end

	local currentLabel: TextLabel? = nil
	local latestCoins: number? = nil

	local function setCoins(coins: number?)
		if coins == nil then
			return
		end
		latestCoins = coins
		if currentLabel then
			currentLabel.Text = tostring(coins)
		end
	end

	local function requestCoins(): number?
		local ok, result = pcall(function()
			return getCoins:InvokeServer()
		end)
		if ok and type(result) == "number" then
			return result
		end
		return nil
	end

	local janitor = Janitor.new()
	janitor:Add(coinsUpdated.OnClientEvent:Connect(setCoins), "Disconnect")

	task.spawn(function()
		local initialCoins = requestCoins()
		setCoins(initialCoins)
	end)

	local currentBillboard: BillboardGui? = nil

	local function onCharacterAdded(character: Model)
		local head = character:WaitForChild("Head", 5) :: BasePart?
		if not head then
			return
		end

		if currentBillboard then
			currentBillboard:Destroy()
			currentBillboard = nil
		end
		currentLabel = nil

		local billboard = createBillboardGui(head)
		billboard.Parent = playerGui
		currentBillboard = billboard
		currentLabel = billboard:FindFirstChild("CoinsLabel") :: TextLabel

		-- Apply only known value; avoid showing fake 0 before profile load completes.
		if latestCoins ~= nil then
			setCoins(latestCoins)
		end
		local coins = requestCoins()
		setCoins(coins)

		janitor:Add(character.Destroying:Connect(function()
			currentLabel = nil
			currentBillboard = nil
		end), "Disconnect")
	end

	if localPlayer.Character then
		task.defer(onCharacterAdded, localPlayer.Character)
	end
	localPlayer.CharacterAdded:Connect(onCharacterAdded)
end

return {
	start = start,
}
