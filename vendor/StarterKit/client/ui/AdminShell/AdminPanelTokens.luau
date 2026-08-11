--[[
	Shared layout tokens for operator / mocktest admin panels (Roblox UI ≈ CSS variables).
]]

local AdminPanelTokens = {
	PANEL_W = 480,
	PANEL_H = 620,

	PAD = 12,
	GAP = 8,
	GAP_SM = 6,

	HEADER_H = 48,
	TAB_H = 32,
	FOOTER_H = 196,
	SECTION_LABEL_H = 20,
	ROW_H = 34,
	CHIP_H = 28,
	BUTTON_H = 40,

	CORNER = 8,
	CORNER_SM = 6,

	FONT_TITLE = Enum.Font.GothamBold,
	FONT_BODY = Enum.Font.Gotham,
	FONT_SEMI = Enum.Font.GothamSemibold,

	COL_BG = Color3.fromRGB(12, 16, 20),
	COL_SURFACE = Color3.fromRGB(20, 26, 32),
	COL_SURFACE_ALT = Color3.fromRGB(28, 34, 42),
	COL_BORDER = Color3.fromRGB(55, 72, 88),
	COL_ACCENT = Color3.fromRGB(88, 158, 228),
	COL_ACCENT_DIM = Color3.fromRGB(48, 88, 128),
	COL_TEXT = Color3.fromRGB(236, 244, 252),
	COL_MUTED = Color3.fromRGB(148, 168, 188),
	COL_DANGER = Color3.fromRGB(228, 96, 96),
	COL_OK = Color3.fromRGB(108, 214, 140),
}

return AdminPanelTokens
