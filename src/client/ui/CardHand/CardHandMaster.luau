--[[
	Master reference: all layout numbers are **design pixels at REFERENCE_* resolution**.

	Battle HUD: **`HandApp`** mounts layout under **`HudBattleDesignCanvas`** (REFERENCE_* px) × **`computeUniformDesignScale`** only.

	Edit layout / card size / HUD numbers here. Cross-device scaling rules live in `.cursor/skills/features/roblox-hud-1080p/SKILL.md`.
]]

local Master = {
	-- Virtual canvas this layout was authored against (desktop 16:9).
	REFERENCE_WIDTH = 1920,
	REFERENCE_HEIGHT = 1080,

	-- Hand grid
	HAND_SIZE = 4,
	CELL_WIDTH = 124,
	CELL_HEIGHT = 172,
	CELL_PADDING_X = 12,
	CELL_PADDING_Y = 0,

	CARD_WIDTH = 124,
	CARD_HEIGHT = 152,

	HAND_BOTTOM_MARGIN = 10,
	BASE_BOTTOM_OFFSET_PX = -3,

	FAN_ANGLE_PER_STEP = 3.8,
	ARC_OFFSET_PER_STEP_SQ = 2.2,

	HOVER_LIFT_PX = -32,

	SPRING_FREQUENCY = 5,
	SPRING_DAMPING = 0.82,

	--- After a card is removed, existing slots shift; new draws wait this long (solo intro).
	SHIFT_THEN_DRAW_GAP_SECONDS = 0.22,

	SHIFT_SPRING_FREQUENCY = 8,
	SHIFT_SPRING_DAMPING = 0.9,

	HAND_BAR_EXTRA_PAD = 32,
	HAND_BAR_HEIGHT = 200,

	HUD_ROW_HEIGHT = 228,
	HUD_SCREEN_PAD_X = 20,
	HUD_SIDE_INSET = 12,

	--[[
		Party HUD — `Main GUi` panel stacks Player HP then Summon 1–3 (`Sketch/BattleUI/Summoon.canvas` → Temp scrape).

		Inner layout uses **design-pixel offsets** converted from `tools/studio/Temp/Temp.md`.
		See `tools/studio/BattleHud-Layout-1080p.md`.
	]]
	HUD_MAIN_PARTY_W = 515,
	HUD_MAIN_PARTY_H = 628,

	HUD_PLAYER_CLUSTER_W = 410,
	--- Outer **`Player`** frame (`BattleEnergyCluster` root); scrape `tools/studio/Temp/Temp.md` Player row (**119** @1080p).
	HUD_PLAYER_CLUSTER_H = 119,
	HUD_MAIN_PARTY_PLAYER_POS_X = 32,
	HUD_MAIN_PARTY_PLAYER_POS_Y = 28,

	--- Summon slot size in design px. Stacking position is handled by `UIListLayout` inside `PlayerMountColumn` (no per-slot Y constants needed).
	HUD_SUMMON_SLOT_W = 353,
	HUD_SUMMON_SLOT_H = 102,

	HUD_TOP_CLUSTER_HEIGHT = 146,
	--- Top strip design width (`REFERENCE_*` space); widened in `HandChrome` if `#wheels` needs room.
	HUD_TOP_CLUSTER_W = 560,

	--- `Main GUi` **outer** placement on the design canvas (`AbsolutePosition` − canvas origin; see scraper).
	HUD_MAIN_PARTY_POS_X = 0,
	HUD_MAIN_PARTY_POS_Y = 0,
	--- If **true**, `HandApp` adds `GetGuiInset()/uiScale` to `HudZone_MainParty`. If you paste **`Position_design_1080p_netGuiInset` − canvas_net** from `GuiHierarchyScraper_Standalone`, set **false** to avoid double-offset.
	APPLY_RUNTIME_GUI_INSET_TO_MAIN_PARTY = true,
	ORB_SIZE = 72,
	ENERGY_ORB_FILL = Color3.fromRGB(158, 210, 232),
	ENERGY_ORB_STROKE = Color3.fromRGB(88, 138, 168),
	PLAYS_ORB_FILL = Color3.fromRGB(228, 102, 102),
	PLAYS_ORB_STROKE = Color3.fromRGB(148, 58, 58),
	PLAYS_ORB_GAP = 10,
	DECK_BOOK_WIDTH = 62,
	DECK_BOOK_HEIGHT = 76,
	DECK_BOOK_ROTATION = 10,

	MOCK_ENERGY_CURRENT = 3,
	MOCK_ENERGY_MAX = 10,
	MOCK_PLAYS_CURRENT = 25,
	MOCK_PLAYS_MAX = 25,

	BATTLE_TEST_OPENING_HAND = {
		{ id = "card_1", label = "Card 1" },
		{ id = "card_2", label = "Card 2" },
		{ id = "card_3", label = "Card 3" },
		{ id = "card_4", label = "Card 4" },
	},

	CARD_FACE_FILL = Color3.fromRGB(188, 218, 188),
	CARD_FACE_STROKE = Color3.fromRGB(72, 98, 72),
	CARD_LABEL_TEXT = Color3.fromRGB(28, 36, 30),

	CARD_BORDER_SHEET_ASSET = "rbxassetid://85291571662039",
	CARD_BORDER_SHEET_W = 992,
	CARD_BORDER_SHEET_H = 608,
	CARD_BORDER_COLS = 4,
	CARD_BORDER_ROWS = 2,
	CARD_BORDER_FRAME_W = 248,
	CARD_BORDER_FRAME_H = 304,
	CARD_BORDER_FRAME_COUNT = 8,
	CARD_BORDER_OUTSET_PX = 14,
	CARD_BORDER_IMAGE_COLOR3 = Color3.fromRGB(255, 252, 245),
	CARD_BORDER_HOVER_FPS = 12,
	CARD_BORDER_HOLD_FPS = 18,

	DRAW_OFFSET_X = 300,
	DRAW_OFFSET_Y = 18,
	DRAW_SPACING_SECONDS = 0.22,
	DRAW_SPRING_FREQUENCY = 4.2,
	DRAW_SPRING_DAMPING = 0.88,
	DRAW_IMPACT_AT_TRAVEL = 0.17,

	JELLY_DURATION_SECONDS = 0.5,

	MONSTER_TAG = "monster",

	--- 3D monster billboard (world): fixed design scale (not tied to card-hand UIScale). HP block shows on **mouse hover** (always on touch / no mouse).
	--- Width uses `MONSTER_HUD_BASE_WIDTH * MONSTER_HUD_HP_GROUP_SCALE`. Height auto-fits unless `MONSTER_HUD_HEIGHT_OVERRIDE > 0`.
	MONSTER_HUD_HP_GROUP_SCALE = 1,
	MONSTER_HUD_WHEEL_GROUP_SCALE = 1,
	MONSTER_HUD_BASE_WIDTH = 192,
	MONSTER_HUD_HEIGHT_OVERRIDE = 0,
	MONSTER_HUD_STUDS_OFFSET_Y = 2.8,
	MONSTER_HUD_MAX_DISTANCE = 280,

	DRAG_RAY_LENGTH = 768,
	DRAG_RAY_MAX_PASSES = 48,
	DRAG_RAY_SKIN = 0.03,

	--- While dragging a card: outline only the session monster `BasePart` under cursor (host + tag).
	MONSTER_DRAG_TARGET_HIGHLIGHT = true,

	DRAG_GLOW_ROTATION_SPEED = 140,
	DRAG_GLOW_BACKGROUND_TRANSPARENCY = 0.42,
	DRAG_EDGE_THICKNESS = 5,
	DRAG_EDGE_WIGGLE_SPEED = 11,
	DRAG_EDGE_WIGGLE_PX = 3,
	DRAG_EDGE_PULSE_SPEED = 5,

	--- Hand "tilt view": mouse near **bottom** of screen = full hand; toward **center** = row slides **down**
	--- so only the top edge peeks (mimic glancing forward vs looking at cards). Design px × `UIScale`.
	--- **Disabled on touch / touch-preferred clients** — hand stays full (see `HandApp` tilt effect).
	HAND_TILT_VIEW_ENABLED = true,
	HAND_TILT_MAX_HIDE_PX = 132,
	--- `distFromBottom = viewportY - mouseY`: below this (as fraction of viewport height) = full hand.
	HAND_TILT_FULL_SHOW_BELOW_VP_FRAC = 0.14,
	--- Above this fraction (still measured from bottom) = max peek / hide.
	HAND_TILT_FULL_PEEK_ABOVE_VP_FRAC = 0.40,
	--- Lerp speed toward target offset (higher = snappier).
	HAND_TILT_SMOOTH_SPEED = 11,

	-- Engage camera focus
	ENGAGE_CAMERA_TWEEN_SEC = 0.32,
	ENGAGE_CAMERA_HEIGHT_OFFSET = 0,
	ENGAGE_CAMERA_ENABLED = true,
	-- 0 = keep current orbit, 1 = fully rotate orbit toward monster.
	ENGAGE_CAMERA_ORBIT_SHIFT_ALPHA = 0.28,
}

return Master
