--[[
	Layout and motion constants for the card hand UI.
]]

return {
	HAND_SIZE = 5,

	CELL_WIDTH = 100,
	CELL_HEIGHT = 172,
	CELL_PADDING_X = 6,
	CELL_PADDING_Y = 0,

	CARD_WIDTH = 104,
	CARD_HEIGHT = 132,

	-- Fan / arc (deck-like silhouette)
	FAN_ANGLE_PER_STEP = 3.8,
	ARC_OFFSET_PER_STEP_SQ = 2.2,

	HOVER_LIFT_PX = -32,
	BASE_BOTTOM_OFFSET_PX = -6,

	SPRING_FREQUENCY = 5,
	SPRING_DAMPING = 0.82,

	HAND_BAR_WIDTH = 5 * 100 + 4 * 6 + 32,
	HAND_BAR_HEIGHT = 200,
	HAND_BOTTOM_MARGIN = 20,
}
