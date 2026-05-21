--[[
	Single hand card: grid slot, fan pose, hover spring lift,
	draw / sort motion via CardSlotMotion (travel + jiggle + scale land),
	drag-to-target (card stays in hand).
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local React = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("react"))
local Flipper = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("flipper"))

local Config = require(script.Parent:WaitForChild("CardHandConfig"))
local CardBorderSprite = require(script.Parent:WaitForChild("CardBorderSprite"))
local CardSlotMotion = require(script.Parent:WaitForChild("CardSlotMotion"))

local DRAW_CARD_SFX_PATH = { "Assets", "SFX", "Drawcard" }
local drawCardTemplateRef: Sound? = nil

local function getDrawCardSfxTemplate(): Sound?
	local cur = drawCardTemplateRef
	if cur and cur.Parent then
		return cur
	end
	local inst: Instance? = ReplicatedStorage
	for _, name in DRAW_CARD_SFX_PATH do
		if not inst then
			return nil
		end
		inst = inst:FindFirstChild(name)
	end
	if inst and inst:IsA("Sound") then
		drawCardTemplateRef = inst
		return inst
	end
	return nil
end

--- One clone per draw so staggered / overlapping deals do not cancel each other.
local function playDrawCardSfx()
	local template = getDrawCardSfxTemplate()
	if not template then
		return
	end
	local sound = template:Clone()
	sound.Parent = SoundService
	sound:Play()
	local tail = if template.TimeLength > 0 then template.TimeLength + 1 else 30
	Debris:AddItem(sound, tail)
end

export type CardProps = {
	index: number,
	cardId: string,
	label: string,
	energyCost: number,
	--- True when card came from character/player pool (`pool_character`); tinted red in hand.
	isPlayerPoolCard: boolean?,
	--- Summon-pool cards with no summons equipped: dimmed / non-draggable (server also rejects).
	summonPoolMuted: boolean?,
	affordable: boolean,
	handSize: number,
	deckBatchEpoch: number,
	--- True when this instance appeared mid-round; skip staggered deck wave (solo deal only).
	skipDeckBatchOnMount: boolean,
	soloIntroSerial: number,
	slotSlideFromPx: number,
	layoutShiftPulse: number,
	drawSpacingSeconds: number,
	draggingSlotIndex: number,
	onBeginDrag: (index: number, cardId: string, label: string, inputType: Enum.UserInputType) -> (),
}

local function slotTuning()
	return CardSlotMotion.mergeDefaults({
		travelMaxOffsetX = Config.DRAW_OFFSET_X,
		travelMaxOffsetY = Config.DRAW_OFFSET_Y,
		travelFrequency = Config.DRAW_SPRING_FREQUENCY,
		travelDamping = Config.DRAW_SPRING_DAMPING,
		impactTravelThreshold = Config.DRAW_IMPACT_AT_TRAVEL,
		sortSlideFrequency = Config.SHIFT_SPRING_FREQUENCY,
		sortSlideDamping = Config.SHIFT_SPRING_DAMPING,
	})
end

local function HandCard(props: CardProps)
	local isHovered, setHovered = React.useState(false)
	-- Hidden until draw/solo intro runs (or immediate show fallback when no epoch).
	local drawVisible, setDrawVisible = React.useState(false)

	local liftBinding, setLift = React.useBinding(0)
	local travelBinding, setTravel = React.useBinding(0)
	local slideBinding, setSlide = React.useBinding(0)
	local jiggleDegBinding, setJiggleDeg = React.useBinding(0)
	local scaleBinding, setScale = React.useBinding(1)

	local liftMotorRef = React.useRef(nil :: any)
	local liftConnRef = React.useRef(nil :: any)
	local travelMotorRef = React.useRef(nil :: any)
	local travelConnRef = React.useRef(nil :: any)
	local slideMotorRef = React.useRef(nil :: any)
	local slideConnRef = React.useRef(nil :: any)
	local jiggleMotorRef = React.useRef(nil :: any)
	local jiggleConnRef = React.useRef(nil :: any)
	local scaleMotorRef = React.useRef(nil :: any)
	local scaleConnRef = React.useRef(nil :: any)

	local lastBatchEpochRef = React.useRef(
		if props.skipDeckBatchOnMount then props.deckBatchEpoch else 0
	)
	local batchWaveRef = React.useRef(0)
	local lastSoloSerialRef = React.useRef(0)

	local mid0 = (props.handSize + 1) / 2
	local delta0 = props.index - mid0
	local fanRotation0 = delta0 * Config.FAN_ANGLE_PER_STEP
	local baseBottom0 = Config.BASE_BOTTOM_OFFSET_PX + -(delta0 * delta0) * Config.ARC_OFFSET_PER_STEP_SQ

	local fanRotBinding, setFanRot = React.useBinding(fanRotation0)
	local baseBottomBinding, setBaseBottom = React.useBinding(baseBottom0)

	local tuning = slotTuning()
	local jiggleSign = if props.index % 2 == 0 then 1 else -1

	local isDragSource = props.draggingSlotIndex == props.index

	React.useLayoutEffect(function()
		local motor = Flipper.SingleMotor.new(0)
		liftMotorRef.current = motor
		local conn = motor:onStep(function(value: number)
			setLift(value)
		end)
		liftConnRef.current = conn
		return function()
			local c = liftConnRef.current
			if c and typeof(c.disconnect) == "function" then
				c:disconnect()
			end
			liftConnRef.current = nil
			motor:destroy()
			liftMotorRef.current = nil
		end
	end, {})

	React.useLayoutEffect(function()
		local motor = Flipper.SingleMotor.new(0)
		travelMotorRef.current = motor
		local conn = motor:onStep(function(value: number)
			setTravel(value)
		end)
		travelConnRef.current = conn
		return function()
			local c = travelConnRef.current
			if c and typeof(c.disconnect) == "function" then
				c:disconnect()
			end
			travelConnRef.current = nil
			motor:destroy()
			travelMotorRef.current = nil
		end
	end, {})

	React.useLayoutEffect(function()
		local motor = Flipper.SingleMotor.new(0)
		slideMotorRef.current = motor
		local conn = motor:onStep(function(value: number)
			setSlide(value)
		end)
		slideConnRef.current = conn
		return function()
			local c = slideConnRef.current
			if c and typeof(c.disconnect) == "function" then
				c:disconnect()
			end
			slideConnRef.current = nil
			motor:destroy()
			slideMotorRef.current = nil
		end
	end, {})

	React.useLayoutEffect(function()
		local motor = Flipper.SingleMotor.new(0)
		jiggleMotorRef.current = motor
		local conn = motor:onStep(function(value: number)
			setJiggleDeg(value)
		end)
		jiggleConnRef.current = conn
		return function()
			local c = jiggleConnRef.current
			if c and typeof(c.disconnect) == "function" then
				c:disconnect()
			end
			jiggleConnRef.current = nil
			motor:destroy()
			jiggleMotorRef.current = nil
		end
	end, {})

	React.useLayoutEffect(function()
		local motor = Flipper.SingleMotor.new(1)
		scaleMotorRef.current = motor
		local conn = motor:onStep(function(value: number)
			setScale(value)
		end)
		scaleConnRef.current = conn
		return function()
			local c = scaleConnRef.current
			if c and typeof(c.disconnect) == "function" then
				c:disconnect()
			end
			scaleConnRef.current = nil
			motor:destroy()
			scaleMotorRef.current = nil
		end
	end, {})

	React.useEffect(function()
		local motor = liftMotorRef.current
		if not motor then
			return
		end
		local liftTarget = ((isHovered or isDragSource) and Config.HOVER_LIFT_PX) or 0
		motor:setGoal(
			Flipper.Spring.new(liftTarget, {
				frequency = Config.SPRING_FREQUENCY,
				dampingRatio = Config.SPRING_DAMPING,
			})
		)
	end, { isHovered, isDragSource })

	React.useEffect(function()
		local mid = (props.handSize + 1) / 2
		local delta = props.index - mid
		setFanRot(delta * Config.FAN_ANGLE_PER_STEP)
		setBaseBottom(Config.BASE_BOTTOM_OFFSET_PX + -(delta * delta) * Config.ARC_OFFSET_PER_STEP_SQ)
	end, { props.handSize, props.index })

	-- No draw pipeline (e.g. legacy path): show immediately.
	React.useEffect(function()
		if props.deckBatchEpoch <= 0 and props.soloIntroSerial <= 0 then
			setDrawVisible(true)
		end
	end, { props.deckBatchEpoch, props.soloIntroSerial })

	-- Batch opening / dev (F,O): staggered deck intro via shared motion module.
	React.useEffect(function()
		local ep = props.deckBatchEpoch
		if ep <= 0 or ep == lastBatchEpochRef.current then
			return
		end
		lastBatchEpochRef.current = ep
		batchWaveRef.current = ep
		local delaySec = (props.index - 1) * props.drawSpacingSeconds
		local scheduled = ep
		task.delay(delaySec, function()
			if batchWaveRef.current ~= scheduled then
				return
			end
			local tm = travelMotorRef.current
			local jm = jiggleMotorRef.current
			local sm = scaleMotorRef.current
			if not tm or not jm or not sm then
				return
			end
			setDrawVisible(false)
			playDrawCardSfx()
			CardSlotMotion.playDrawIntoSlot({
				travelMotor = tm,
				jiggleMotor = jm,
				scaleMotor = sm,
				tuning = tuning,
				jiggleSign = jiggleSign,
				impactStrength = 1,
				jellyDurationSeconds = Config.JELLY_DURATION_SECONDS,
				onCardShown = function()
					setDrawVisible(true)
				end,
			})
		end)
	end, { props.deckBatchEpoch, props.drawSpacingSeconds, props.index })

	-- New card dealt after shift delay.
	React.useEffect(function()
		local solo = props.soloIntroSerial
		if solo <= lastSoloSerialRef.current then
			return
		end
		lastSoloSerialRef.current = solo
		local tm = travelMotorRef.current
		local jm = jiggleMotorRef.current
		local sm = scaleMotorRef.current
		if not tm or not jm or not sm then
			return
		end
		setDrawVisible(false)
		playDrawCardSfx()
		CardSlotMotion.playDrawIntoSlot({
			travelMotor = tm,
			jiggleMotor = jm,
			scaleMotor = sm,
			tuning = tuning,
			jiggleSign = jiggleSign,
			impactStrength = 1,
			jellyDurationSeconds = Config.JELLY_DURATION_SECONDS,
			onCardShown = function()
				setDrawVisible(true)
			end,
		})
	end, { props.soloIntroSerial })

	-- Hand compacted: slide in pixels + lighter slot impact (same module as sort).
	React.useEffect(function()
		if props.slotSlideFromPx <= 0 then
			return
		end
		local sl = slideMotorRef.current
		local jm = jiggleMotorRef.current
		local sm = scaleMotorRef.current
		if not sl or not jm or not sm then
			return
		end
		CardSlotMotion.playSortSlideIntoSlot({
			slidePixelMotor = sl,
			startPixels = props.slotSlideFromPx,
			jiggleMotor = jm,
			scaleMotor = sm,
			tuning = tuning,
		})
	end, { props.layoutShiftPulse, props.slotSlideFromPx })

	local positionBinding = React.joinBindings({
		lift = liftBinding,
		travel = travelBinding,
		slide = slideBinding,
		baseBottom = baseBottomBinding,
	}):map(function(b: { lift: number, travel: number, slide: number, baseBottom: number })
		local tr = b.travel
		local ox = tuning.travelMaxOffsetX * tr + b.slide
		local oy = tuning.travelMaxOffsetY * tr
		return UDim2.new(0.5, ox, 1, b.baseBottom + b.lift + oy)
	end)

	local rotationBinding = React.joinBindings({
		fan = fanRotBinding,
		jig = jiggleDegBinding,
	}):map(function(b: { fan: number, jig: number })
		return b.fan + b.jig
	end)

	local zIndex = if isDragSource then 45 elseif isHovered then 30 else props.index
	local borderActive = (isHovered or isDragSource) and props.summonPoolMuted ~= true
	local isPlayerPull = props.isPlayerPoolCard == true
	local mutedSummon = props.summonPoolMuted == true
	local faceFillBase = if isPlayerPull
		then Config.CARD_FACE_FILL:Lerp(Color3.fromRGB(180, 90, 90), 0.22)
		else Config.CARD_FACE_FILL
	local faceFill = if mutedSummon then faceFillBase:Lerp(Color3.fromRGB(40, 40, 48), 0.55) else faceFillBase
	local faceStroke = if isPlayerPull then Color3.fromRGB(210, 70, 70) else Config.CARD_FACE_STROKE

	local cardFace = React.createElement(
		"TextButton",
		{
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = faceFill,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 2,
			Selectable = mutedSummon ~= true,
			[React.Event.MouseEnter] = function()
				if mutedSummon then
					return
				end
				setHovered(true)
			end,
			[React.Event.MouseLeave] = function()
				setHovered(false)
			end,
			[React.Event.InputBegan] = function(_rbx, input: InputObject)
				if mutedSummon then
					return
				end
				if
					input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch
				then
					props.onBeginDrag(props.index, props.cardId, props.label, input.UserInputType)
				end
			end,
		},
		{
			Corner = React.createElement("UICorner", {
				CornerRadius = UDim.new(0, 8),
			}),
			Stroke = React.createElement("UIStroke", {
				Color = faceStroke:Lerp(Color3.fromRGB(60, 60, 68), if mutedSummon then 0.4 else 0),
				Thickness = if isDragSource then 1 else (if isPlayerPull then 2 else 1.5),
				Transparency = if mutedSummon
					then 0.5
					else (if isDragSource then 0.55 else (if isPlayerPull then 0.12 else 0.25)),
			}),
			CostBadge = React.createElement("Frame", {
				Name = "CostBadge",
				AnchorPoint = Vector2.new(0, 0),
				Position = UDim2.fromOffset(6, 6),
				Size = UDim2.fromOffset(26, 26),
				BackgroundColor3 = if props.affordable then Color3.fromRGB(52, 120, 88) else Color3.fromRGB(90, 90, 98),
				BorderSizePixel = 0,
				ZIndex = 4,
			}, {
				Round = React.createElement("UICorner", {
					CornerRadius = UDim.new(1, 0),
				}),
				BStroke = React.createElement("UIStroke", {
					Color = Color3.fromRGB(20, 28, 24),
					Thickness = 1.5,
					Transparency = 0.2,
				}),
				Txt = React.createElement("TextLabel", {
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					Font = Enum.Font.GothamBlack,
					TextSize = 16,
					TextScaled = false,
					TextColor3 = Color3.fromRGB(255, 255, 255),
					Text = tostring(props.energyCost),
				}),
			}),
			Label = React.createElement("TextLabel", {
				Size = UDim2.new(1, -12, 1, -12),
				Position = UDim2.fromOffset(6, 6),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamMedium,
				TextSize = 16,
				TextScaled = true,
				TextColor3 = Config.CARD_LABEL_TEXT,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				Text = props.label,
			}),
		}
	)

	local pivotChildren: { [string]: any } = {
		Scale = React.createElement("UIScale", {
			Scale = scaleBinding,
		}),
	}
	if borderActive then
		pivotChildren.BorderAnim = React.createElement(CardBorderSprite, {
			hold = isDragSource,
		})
	end
	pivotChildren.Face = cardFace

	return React.createElement(
		"Frame",
		{
			LayoutOrder = props.index,
			BackgroundTransparency = 1,
			ZIndex = zIndex,
			ClipsDescendants = false,
		},
		{
			Pivot = React.createElement(
				"Frame",
				{
					AnchorPoint = Vector2.new(0.5, 1),
					Position = positionBinding,
					Size = UDim2.fromOffset(Config.CARD_WIDTH, Config.CARD_HEIGHT),
					BackgroundTransparency = 1,
					Rotation = rotationBinding,
					Visible = drawVisible,
				},
				pivotChildren
			),
		}
	)
end

return HandCard
