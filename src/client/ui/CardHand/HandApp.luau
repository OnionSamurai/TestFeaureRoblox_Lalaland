--[[

	Full-screen layer: bottom hand + HUD.

	Server drives hand / energy / wheels (BattleStateUpdated). Press O or F: replay draw wave (dev).

	Drag: release on `monster` tag fires BattlePlayCard (instanceId + target name); no local remove.

]]



local Players = game:GetService("Players")

local UserInputService = game:GetService("UserInputService")

local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HttpService = game:GetService("HttpService")



local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("janitor"))

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))



local Config = require(script.Parent:WaitForChild("CardHandConfig"))

local HandCard = require(script.Parent:WaitForChild("HandCard"))

local HandChrome = require(script.Parent:WaitForChild("HandChrome"))

local HandSessionStore = require(script.Parent:WaitForChild("HandSessionStore"))



export type DragPayload = {

	index: number,

	--- Server card instance id (replicated).

	cardId: string,

	label: string,

	inputType: Enum.UserInputType,

}



local function toScreenPos(inputOrPos: any): Vector2
	if typeof(inputOrPos) == "Vector2" then
		return inputOrPos
	end
	if typeof(inputOrPos) == "InputObject" then
		local p = inputOrPos.Position
		return Vector2.new(p.X, p.Y)
	end
	return UserInputService:GetMouseLocation()
end

local function monsterNameUnderMouse(screenPos: any): string?

	local cam = Workspace.CurrentCamera

	if not cam then

		return nil

	end

	local mouse = toScreenPos(screenPos)

	local ray = cam:ViewportPointToRay(mouse.X, mouse.Y)

	local params = RaycastParams.new()

	params.FilterType = Enum.RaycastFilterType.Exclude

	local ignore: { Instance } = {}

	local char = Players.LocalPlayer.Character

	if char then

		table.insert(ignore, char)

	end

	params.FilterDescendantsInstances = ignore

	return Config.raycastFirstMonsterAlongRay(ray.Origin, ray.Direction, Config.DRAG_RAY_LENGTH, params)

end



local function handBarWidthFor(handMax: number): number

	return handMax * Config.CELL_WIDTH + math.max(0, handMax - 1) * Config.CELL_PADDING_X + Config.HAND_BAR_EXTRA_PAD

end



local function HandApp()

	local battle0 = HandSessionStore.getBattleView()

	local battle, setBattle = React.useState(battle0)

	local dragging, setDragging = React.useState(nil :: DragPayload?)

	local draggingRef = React.useRef(nil :: DragPayload?)

	draggingRef.current = dragging

	local slotSlideById, setSlotSlideById = React.useState({} :: { [string]: number })
	local layoutShiftPulse, setLayoutShiftPulse = React.useState(0)
	local prevOrderRef = React.useRef({} :: { string })
	local prevIdSetRef = React.useRef({} :: { [string]: boolean })
	--- Card ids seen on the previous render; used so mid-game deals don’t replay the full-hand draw on new instances.
	local renderIdsRef = React.useRef({} :: { [string]: boolean })

	local handCards = battle.cards

	local handCount = #handCards

	local handMax = math.max(1, battle.handMax)

	local uiScale, setUiScale = React.useState(1)

	React.useEffect(function()
		local function refreshScale()
			local cam = Workspace.CurrentCamera
			if cam then
				setUiScale(Config.computeUiScale(cam.ViewportSize))
			end
		end

		local viewportJanitor = Janitor.new()
		local function hookCamera(cam: Camera?)
			viewportJanitor:Cleanup()
			if cam then
				viewportJanitor:Add(cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshScale), "Disconnect")
			end
		end

		local rootJanitor = Janitor.new()
		rootJanitor:Add(
			Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
				hookCamera(Workspace.CurrentCamera)
				refreshScale()
			end),
			"Disconnect"
		)

		hookCamera(Workspace.CurrentCamera)
		refreshScale()

		return function()
			rootJanitor:Destroy()
			viewportJanitor:Destroy()
		end
	end, {})

	React.useEffect(function()

		local unsubscribe = HandSessionStore.subscribe(function()

			setBattle(HandSessionStore.getBattleView())

		end)

		return unsubscribe

	end, {})

	React.useEffect(function()
		if #battle.cards == 0 then
			prevOrderRef.current = {}
			prevIdSetRef.current = {}
			setSlotSlideById({})
			return
		end

		local currList: { string } = {}
		local set: { [string]: boolean } = {}
		for _, c in battle.cards do
			table.insert(currList, c.id)
			set[c.id] = true
		end

		local prev = prevOrderRef.current
		local pitch = Config.CELL_WIDTH + Config.CELL_PADDING_X

		if #prev == 0 then
			prevOrderRef.current = currList
			prevIdSetRef.current = set
			return
		end

		local prevSetForNew = prevIdSetRef.current

		local slides: { [string]: number } = {}
		for newIdx, id in ipairs(currList) do
			local oldIdx: number? = nil
			for i, p in ipairs(prev) do
				if p == id then
					oldIdx = i
					break
				end
			end
			if oldIdx and oldIdx > newIdx then
				slides[id] = (oldIdx - newIdx) * pitch
			end
		end

		prevOrderRef.current = currList

		if next(slides) ~= nil then
			setSlotSlideById(slides)
			setLayoutShiftPulse(function(p)
				return p + 1
			end)
			task.delay(0.4, function()
				setSlotSlideById({})
			end)
		end

		local newIds: { string } = {}
		for _, id in ipairs(currList) do
			if not prevSetForNew[id] then
				table.insert(newIds, id)
			end
		end
		prevIdSetRef.current = set

		if #newIds > 0 then
			task.delay(Config.SHIFT_THEN_DRAW_GAP_SECONDS, function()
				for _, id in newIds do
					HandSessionStore.bumpSoloIntroFor(id)
				end
			end)
		end
	end, { battle.seq, battle.cards })

	React.useEffect(function()

		local janitor = Janitor.new()

		janitor:Add(

			UserInputService.InputBegan:Connect(function(input, gameProcessed: boolean)

				if gameProcessed then

					return

				end

				if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.O then

					HandSessionStore.bumpDrawWave()

					setBattle(HandSessionStore.getBattleView())

					print("[CardHand] draw wave replay (O/F)")

				end

			end),

			"Disconnect"

		)

		return function()

			janitor:Destroy()

		end

	end, {})



	React.useEffect(function()

		if not dragging then

			return

		end

		local janitor = Janitor.new()
		local function resolveRelease(screenPos: Vector2)
			local payload = draggingRef.current
			if not payload then
				return
			end

			local targetName = monsterNameUnderMouse(screenPos)
			if targetName then
				print("[CardHand] destroy anim placeholder (client) | card:", payload.label)
				print("[CardHand] play |", payload.label, "→ monster:", targetName)

				local play = ReplicatedStorage:FindFirstChild("BattlePlayCard")
				if play and play:IsA("RemoteEvent") then
					(play :: RemoteEvent):FireServer(HttpService:GenerateGUID(false), payload.cardId, targetName)
				else
					warn("[HandApp] BattlePlayCard remote missing")
				end
			else
				print("[CardHand] drag cancelled (no monster target)")
			end

			setDragging(nil)
		end

		janitor:Add(

			UserInputService.InputEnded:Connect(function(input)
				local payload = draggingRef.current
				if not payload then
					return
				end
				if payload.inputType ~= Enum.UserInputType.MouseButton1 then
					return
				end
				if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
					return
				end
				resolveRelease(Vector2.new(input.Position.X, input.Position.Y))

			end),

			"Disconnect"

		)
		janitor:Add(
			UserInputService.TouchEnded:Connect(function(touchInput: any)
				local payload = draggingRef.current
				if not payload then
					return
				end
				if payload.inputType ~= Enum.UserInputType.Touch then
					return
				end
				resolveRelease(toScreenPos(touchInput))
			end),
			"Disconnect"
		)

		return function()

			janitor:Destroy()

		end

	end, { dragging })



	local function onBeginDrag(index: number, cardId: string, label: string, inputType: Enum.UserInputType)

		setDragging({

			index = index,

			cardId = cardId,

			label = label,

			inputType = inputType,

		})

	end



	local draggingSlot = if dragging then dragging.index else 0

	local deckBatchEpoch = battle.drawWaveEpoch
	local soloIntroMap = battle.cardSoloIntroSerial

	local prevRenderIds = renderIdsRef.current
	local emptyToFull = handCount > 0 and not next(prevRenderIds)
	local nextRenderIds: { [string]: boolean } = {}

	local gridChildren: { [string]: any } = {

		Layout = React.createElement("UIGridLayout", {

			FillDirection = Enum.FillDirection.Horizontal,

			HorizontalAlignment = Enum.HorizontalAlignment.Center,

			VerticalAlignment = Enum.VerticalAlignment.Bottom,

			SortOrder = Enum.SortOrder.LayoutOrder,

			CellSize = UDim2.fromOffset(Config.CELL_WIDTH, Config.CELL_HEIGHT),

			CellPadding = UDim2.fromOffset(Config.CELL_PADDING_X, Config.CELL_PADDING_Y),

		}),

	}

	for i = 1, #handCards do

		local entry = handCards[i]

		local affordable = battle.energyCurrent >= entry.cost
		local isNewId = prevRenderIds[entry.id] ~= true
		local skipDeckBatchOnMount = isNewId and not emptyToFull
		nextRenderIds[entry.id] = true

		gridChildren["Card" .. i] = React.createElement(HandCard, {

			key = entry.id,

			index = i,

			cardId = entry.id,

			label = entry.label,

			energyCost = entry.cost,

			affordable = affordable,

			handSize = handMax,

			deckBatchEpoch = deckBatchEpoch,

			skipDeckBatchOnMount = skipDeckBatchOnMount,

			soloIntroSerial = soloIntroMap[entry.id] or 0,

			slotSlideFromPx = slotSlideById[entry.id] or 0,

			layoutShiftPulse = layoutShiftPulse,

			drawSpacingSeconds = Config.DRAW_SPACING_SECONDS,

			draggingSlotIndex = draggingSlot,

			onBeginDrag = onBeginDrag,

		})

	end

	if handCount == 0 then

		renderIdsRef.current = {}

	else

		renderIdsRef.current = nextRenderIds

	end



	local handGrid = React.createElement("Frame", {

		Size = UDim2.fromScale(1, 1),

		BackgroundTransparency = 1,

		ZIndex = 1,

	}, gridChildren)



	local bottomChildren: { [string]: any } = {

		Chrome = React.createElement(HandChrome, {

			energyCurrent = battle.energyCurrent,

			energyMax = battle.energyMax,

			nextEnergyServerTime = battle.nextEnergyServerTime,

			regenPeriod = battle.regenPeriod,

			playsCurrent = Config.MOCK_PLAYS_CURRENT,

			playsMax = Config.MOCK_PLAYS_MAX,

			handCount = handCount,

			handMax = handMax,

			wheels = battle.wheels,

			uiScale = uiScale,

		}),

		HandCenter = React.createElement("Frame", {

			Name = "HandBar",

			AnchorPoint = Vector2.new(0.5, 1),

			Position = UDim2.new(0.5, 0, 1, 0),

			Size = UDim2.fromOffset(handBarWidthFor(handMax), Config.HAND_BAR_HEIGHT),

			BackgroundTransparency = 1,

			ZIndex = 3,

			Active = true,

		}, {

			UiScale = React.createElement("UIScale", {
				Scale = uiScale,
			}),

			HandRow = handGrid,

		}),

	}



	return React.createElement("Frame", {

		Name = "CardHandLayer",

		Size = UDim2.new(1, 0, 1, 0),

		BackgroundTransparency = 1,

		Active = false,

	}, {

		BottomStripe = React.createElement("Frame", {

			Name = "CardHandBottom",

			AnchorPoint = Vector2.new(0.5, 1),

			Position = UDim2.new(0.5, 0, 1, -Config.HAND_BOTTOM_MARGIN),

			Size = UDim2.new(1, -Config.HUD_SCREEN_PAD_X * 2, 0, Config.HUD_ROW_HEIGHT),

			BackgroundTransparency = 1,

			Active = false,

		}, bottomChildren),

	})

end



return HandApp


