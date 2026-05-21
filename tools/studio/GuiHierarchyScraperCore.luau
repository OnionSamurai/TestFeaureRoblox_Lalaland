--[[
	SSOT scraper (Rojo **default** place only → `ReplicatedStorage.DevTools.*`; **not** in `production.project.json`).
	**Command Bar** (reliable):

	  require(game.ReplicatedStorage.DevTools.GuiCmd)()

	Optional preset: `(...)("positions")` or `(...)({ profile = "full", root = "screenGui" })`.

	**Explorer:** select the **Frame or branch** to dump (subtree = selection + descendants). Enclosing
	ScreenGui is recorded in meta when present; not required to be the selection itself.

	Workflow (aligned with Devlog Tooling/Userassembly-Vibecode.md):
	  - User = eyes in Studio: build/name the Gui hierarchy and rough layout in Explorer.
	  - This script dumps the selected ScreenGui subtree as a Lua literal (Output) so the repo/AI
	    can mirror structure, UDim2, colors, and text props without seeing Studio.
	  - Battle HUD sketch context: Devlog/Sketch/BattleUI/UI.md. Party column: player uses
	    **PlayerBodyUI**, summons use **SummonBodyUI** (different frame size + portrait/Orb branch).
	    Paste both hierarchies when mirroring `BattleEnergyCluster` vs `summonHpStripStacked`.

	1080p design (CardHandMaster = 1920×1080):
	  - Each GuiProps adds AbsolutePosition_px, AbsoluteSize_px, Position_design_1080p, Size_design_1080p
	    (`design_1080p` uses uniform min(1920/vpX, 1080/vpY) — same idea as `computeUniformDesignScale`; see BattleHud-Layout-1080p.md).
	  - Also **`*_netGuiInset`**: same values after subtracting **`GuiService:GetGuiInset()`** in viewport px, then scaled.
	    Matches **shipped `CardHand` ScreenGui**: `IgnoreGuiInset = true`, fullscreen canvas `(0,0)` + runtime `GetGuiInset()/uiScale` on `HudZone_MainParty`.
	    Prefer **differences** (child − parent) for inner layout—they cancel inset; use netGuiInset only when converting **absolute** scrapes vs canvas origin.

	After run: copy the printed table from Output into tools/studio/Temp/Temp.md (or a note) for implementation.

	`dumpFromStudioSelection` presets: `"layoutBranch"` | `"positionsBranch"` | `"fullHud"` | `"minimalBranch"`
	or aliases `"layout"` | `"positions"` | `"full"` | `"minimal"`, or pass a partial `GuiScrapeConfig` table.

	Profiles: **full** | **layout** | **minimal** | **positions** (placement-focused subtree dump).
]]

local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")

type ScrapeProfile = "full" | "layout" | "minimal" | "positions" | "tune"
type ScrapeRootMode = "screenGui" | "selection"

type GuiScrapeConfig = {
	profile: ScrapeProfile,
	--- "screenGui" = dump entire ScreenGui. "selection" = dump only selected instance subtree (branch).
	root: ScrapeRootMode,
	--- Capture UILayout / UIPadding / UIConstraint children with LayoutProps (affects child positions).
	layouts: boolean,
	--- When root is selection, record immediate parent GuiObject props (thin slice) for stable relative layout.
	parentSnapshot: boolean,
	--- Reduce output: omit ScraperRunMeta when false.
	includeMeta: boolean?,
	--- Reduce output: limit recursion depth (0 = root only).
	maxDepth: number?,
}

--- Presets and merge rules feed `dumpFromStudioSelection`; entry point **`DevTools.GuiCmd`** (`require(...)()`).
local presets: { [string]: GuiScrapeConfig } = {
	fullHud = {
		profile = "full",
		root = "screenGui",
		layouts = true,
		parentSnapshot = false,
		includeMeta = true,
	},
	layoutBranch = {
		profile = "layout",
		root = "selection",
		layouts = true,
		parentSnapshot = true,
		includeMeta = true,
	},
	positionsBranch = {
		profile = "positions",
		root = "selection",
		layouts = true,
		parentSnapshot = true,
		includeMeta = true,
	},
	minimalBranch = {
		profile = "minimal",
		root = "selection",
		layouts = true,
		parentSnapshot = true,
		includeMeta = true,
	},
	tuneBranch = {
		profile = "tune",
		root = "selection",
		layouts = true,
		parentSnapshot = true,
		includeMeta = false,
	},
}

local PRESET_ALIAS: { [string]: string } = {
	layout = "layoutBranch",
	positions = "positionsBranch",
	full = "fullHud",
	minimal = "minimalBranch",
	tune = "tuneBranch",
}

--- Match `CardHandMaster.REFERENCE_WIDTH` / `REFERENCE_HEIGHT` (HUD design space).
local DESIGN_REF_W = 1920
local DESIGN_REF_H = 1080

local M = {}

local function color3ToLiteral(c: Color3): string
	local r = math.clamp(math.floor(c.R * 255 + 0.5), 0, 255)
	local g = math.clamp(math.floor(c.G * 255 + 0.5), 0, 255)
	local b = math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
	return ("Color3.fromRGB(%d, %d, %d)"):format(r, g, b)
end

local function vector2ToLiteral(v: Vector2): string
	return ("Vector2.new(%.6g, %.6g)"):format(v.X, v.Y)
end

local function udimToFields(u: UDim): { scale: number, offset: number }
	return { scale = u.Scale, offset = math.floor(u.Offset + 0.5) }
end

local function udim2Literal(u: UDim2): string
	local xs = udimToFields(u.X)
	local ys = udimToFields(u.Y)
	return ("UDim2.new(%g, %d, %g, %d)"):format(xs.scale, xs.offset, ys.scale, ys.offset)
end

local function udimLiteral(u: UDim): string
	local f = udimToFields(u)
	return ("UDim.new(%g, %d)"):format(f.scale, f.offset)
end

local function enumToString(e: EnumItem): string
	return tostring(e)
end

local function safeString(s: string): string
	local escaped = HttpService:JSONEncode(s :: any)
	assert(type(escaped) == "string", "escaped string")
	return escaped
end

local function rectToLiteral(r: Rect): string
	return ("Rect.new(Vector2.new(%d, %d), Vector2.new(%d, %d))"):format(
		math.floor(r.Min.X + 0.5),
		math.floor(r.Min.Y + 0.5),
		math.floor(r.Max.X + 0.5),
		math.floor(r.Max.Y + 0.5)
	)
end

local function safeProperty(inst: Instance, propertyName: string): (boolean, any)
	return pcall(function()
		return (inst :: any)[propertyName]
	end)
end

local function scrapeGuiProps(o: GuiObject, guiInset: Vector2): { [string]: any }
	local xs = udimToFields(o.Position.X)
	local ys = udimToFields(o.Position.Y)
	local ws = udimToFields(o.Size.X)
	local hs = udimToFields(o.Size.Y)

	local t: { [string]: any } = {
		Position_UDim2 = udim2Literal(o.Position),
		Position_px = { X_offset = xs.offset, Y_offset = ys.offset },
		Position_scale = { X = xs.scale, Y = ys.scale },
		Size_UDim2 = udim2Literal(o.Size),
		Size_px = { width_offset = ws.offset, height_offset = hs.offset },
		Size_scale = { width = ws.scale, height = hs.scale },
		AnchorPoint = vector2ToLiteral(o.AnchorPoint),
		ZIndex = o.ZIndex,
		Visible = o.Visible,
		BackgroundColor3 = color3ToLiteral(o.BackgroundColor3),
		BackgroundTransparency = o.BackgroundTransparency,
		BorderSizePixel = o.BorderSizePixel,
		LayoutOrder = o.LayoutOrder,
		AutomaticSize = enumToString(o.AutomaticSize),
		ClipsDescendants = o.ClipsDescendants,
	}

	if o.Rotation ~= 0 then
		t.Rotation = o.Rotation
	end

	do
		local ap = o.AbsolutePosition
		local as = o.AbsoluteSize
		t.AbsolutePosition_px = {
			X = math.floor(ap.X + 0.5),
			Y = math.floor(ap.Y + 0.5),
		}
		local apNetX = ap.X - guiInset.X
		local apNetY = ap.Y - guiInset.Y
		t.AbsolutePosition_px_netGuiInset = {
			X = math.floor(apNetX + 0.5),
			Y = math.floor(apNetY + 0.5),
		}
		t.AbsoluteSize_px = {
			width = math.floor(as.X + 0.5),
			height = math.floor(as.Y + 0.5),
		}
		local cam = Workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(0, 0)
		if vp.X > 1 and vp.Y > 1 then
			--- Same **uniform** mapping as `CardHandConfig.computeUniformDesignScale`: `min(refW/vpX, refH/vpY)`.
			--- Independent sx/sy stretched non-16:9 viewports and lied to `CardHandMaster` paste values.
			local uniform = math.min(DESIGN_REF_W / vp.X, DESIGN_REF_H / vp.Y)
			t.Position_design_1080p = {
				X = math.floor(ap.X * uniform + 0.5),
				Y = math.floor(ap.Y * uniform + 0.5),
			}
			t.Position_design_1080p_netGuiInset = {
				X = math.floor(apNetX * uniform + 0.5),
				Y = math.floor(apNetY * uniform + 0.5),
			}
			t.Size_design_1080p = {
				width = math.floor(as.X * uniform + 0.5),
				height = math.floor(as.Y * uniform + 0.5),
			}
		end
	end

	if o:IsA("ImageLabel") or o:IsA("ImageButton") then
		t.Image = o.Image
		t.ImageColor3 = color3ToLiteral(o.ImageColor3)
		t.ImageTransparency = o.ImageTransparency
		t.ScaleType = enumToString(o.ScaleType)
		t.SliceCenter = rectToLiteral(o.SliceCenter)
		t.TileSize = udim2Literal(o.TileSize)
	elseif o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
		t.Text = o.Text
		t.Font = enumToString(o.Font)
		local ff = o.FontFace
		t.FontFace = {
			Family = ff.Family,
			Weight = ff.Weight.Name,
			Style = ff.Style.Name,
		}
		t.TextSize = o.TextSize
		t.TextScaled = o.TextScaled
		t.TextWrapped = o.TextWrapped
		t.TextColor3 = color3ToLiteral(o.TextColor3)
		t.TextStrokeTransparency = o.TextStrokeTransparency
		t.TextXAlignment = enumToString(o.TextXAlignment)
		t.TextYAlignment = enumToString(o.TextYAlignment)
		t.RichText = o.RichText
		local hasLineHeightScale, lineHeightScale = safeProperty(o, "LineHeightScale")
		if hasLineHeightScale then
			t.LineHeightScale = lineHeightScale
		end
	end

	return t
end

local function vector2IntLiteral(v: Vector2): string
	return ("Vector2.new(%d, %d)"):format(math.floor(v.X + 0.5), math.floor(v.Y + 0.5))
end

--- UILayout / UIPadding / UIConstraint — excluded from GuiObject scrape but drive child geometry.
local function isTrackedLayoutInstance(i: Instance): boolean
	return i:IsA("UIListLayout")
		or i:IsA("UIGridLayout")
		or i:IsA("UITableLayout")
		or i:IsA("UIPadding")
		or i:IsA("UIAspectRatioConstraint")
		or i:IsA("UISizeConstraint")
		or i:IsA("UITextSizeConstraint")
end

local function scrapeLayoutProps(i: Instance): { [string]: any }
	local t: { [string]: any } = {}
	if i:IsA("UIListLayout") then
		t.FillDirection = enumToString(i.FillDirection)
		t.HorizontalAlignment = enumToString(i.HorizontalAlignment)
		t.VerticalAlignment = enumToString(i.VerticalAlignment)
		t.SortOrder = enumToString(i.SortOrder)
		t.Padding_UDim = udimLiteral(i.Padding)
		local okWrap, wraps = safeProperty(i, "Wraps")
		if okWrap then
			t.Wraps = wraps
		end
		local okItemLine, itemLine = safeProperty(i, "ItemLineAlignment")
		if okItemLine then
			t.ItemLineAlignment = enumToString(itemLine)
		end
	elseif i:IsA("UIGridLayout") then
		t.FillDirection = enumToString(i.FillDirection)
		t.HorizontalAlignment = enumToString(i.HorizontalAlignment)
		t.VerticalAlignment = enumToString(i.VerticalAlignment)
		t.SortOrder = enumToString(i.SortOrder)
		t.StartCorner = enumToString(i.StartCorner)
		t.CellSize_UDim2 = udim2Literal(i.CellSize)
		t.CellPadding_UDim2 = udim2Literal(i.CellPadding)
		local okMax, maxCells = safeProperty(i, "FillDirectionMaxCells")
		if okMax then
			t.FillDirectionMaxCells = maxCells
		end
	elseif i:IsA("UITableLayout") then
		t.FillDirection = enumToString(i.FillDirection)
		t.HorizontalAlignment = enumToString(i.HorizontalAlignment)
		t.VerticalAlignment = enumToString(i.VerticalAlignment)
		t.MajorAxis = enumToString(i.MajorAxis)
		local okSort, sortOrder = safeProperty(i, "SortOrder")
		if okSort and sortOrder ~= nil then
			t.SortOrder = enumToString(sortOrder)
		end
	elseif i:IsA("UIPadding") then
		t.PaddingLeft_UDim = udimLiteral(i.PaddingLeft)
		t.PaddingRight_UDim = udimLiteral(i.PaddingRight)
		t.PaddingTop_UDim = udimLiteral(i.PaddingTop)
		t.PaddingBottom_UDim = udimLiteral(i.PaddingBottom)
	elseif i:IsA("UIAspectRatioConstraint") then
		t.AspectRatio = i.AspectRatio
		t.AspectType = enumToString(i.AspectType)
		t.DominantAxis = enumToString(i.DominantAxis)
	elseif i:IsA("UISizeConstraint") then
		t.MinSize_Vector2 = vector2IntLiteral(i.MinSize)
		t.MaxSize_Vector2 = vector2IntLiteral(i.MaxSize)
	elseif i:IsA("UITextSizeConstraint") then
		t.MinTextSize = i.MinTextSize
		t.MaxTextSize = i.MaxTextSize
	end
	return t
end

local function filterLayoutPropsForProfile(props: { [string]: any }, profile: ScrapeProfile): { [string]: any }
	if profile == "full" or profile == "layout" or profile == "minimal" then
		return props
	end
	local keep: { [string]: boolean } = {
		FillDirection = true,
		HorizontalAlignment = true,
		VerticalAlignment = true,
		SortOrder = true,
		MajorAxis = true,
		Padding_UDim = true,
		PaddingLeft_UDim = true,
		PaddingRight_UDim = true,
		PaddingTop_UDim = true,
		PaddingBottom_UDim = true,
		CellSize_UDim2 = true,
		CellPadding_UDim2 = true,
		StartCorner = true,
		FillDirectionMaxCells = true,
		ItemLineAlignment = true,
		Wraps = true,
	}
	local out: { [string]: any } = {}
	for k, v in pairs(props) do
		if keep[k] then
			out[k] = v
		end
	end
	return out
end

--- Thin props for "parent is untouched; I'm only moving this branch" relative anchoring.
local function parentAnchorSnapshot(parent: GuiObject, guiInset: Vector2): { [string]: any }
	local raw = scrapeGuiProps(parent, guiInset)
	local keep = {
		Position_UDim2 = true,
		Size_UDim2 = true,
		AnchorPoint = true,
		LayoutOrder = true,
		AbsolutePosition_px = true,
		AbsoluteSize_px = true,
		Position_design_1080p = true,
		Size_design_1080p = true,
	}
	local out: { [string]: any } = {}
	for k, v in pairs(raw) do
		if keep[k] then
			out[k] = v
		end
	end
	return out
end

--- Drop keys not needed for the chosen profile (smaller Output for iteration).
local function filterGuiPropsForProfile(props: { [string]: any }, o: GuiObject, profile: ScrapeProfile): { [string]: any }
	if profile == "full" then
		return props
	end

	local keep: { [string]: boolean } = {}
	if profile == "layout" then
		for _, k in ipairs({
			"Position_UDim2",
			"Size_UDim2",
			"AnchorPoint",
			"ZIndex",
			"Visible",
			"LayoutOrder",
			"BackgroundTransparency",
			"Rotation",
			"AbsolutePosition_px",
			"AbsolutePosition_px_netGuiInset",
			"AbsoluteSize_px",
			"Position_design_1080p",
			"Position_design_1080p_netGuiInset",
			"Size_design_1080p",
		}) do
			keep[k] = true
		end
		if o:IsA("ImageLabel") or o:IsA("ImageButton") then
			keep.ImageTransparency = true
		end
		if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
			keep.TextTransparency = true
			keep.TextStrokeTransparency = true
		end
	elseif profile == "positions" then
		for _, k in ipairs({
			"Position_UDim2",
			"AnchorPoint",
			"LayoutOrder",
			"Rotation",
			"AbsolutePosition_px",
			"AbsolutePosition_px_netGuiInset",
			"Position_design_1080p",
			"Position_design_1080p_netGuiInset",
		}) do
			keep[k] = true
		end
	elseif profile == "minimal" then
		for _, k in ipairs({
			"Position_UDim2",
			"Size_UDim2",
			"AnchorPoint",
			"ZIndex",
			"Visible",
			"BackgroundTransparency",
		}) do
			keep[k] = true
		end
		if o:IsA("ImageLabel") or o:IsA("ImageButton") then
			keep.ImageTransparency = true
		end
		if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
			keep.TextTransparency = true
		end
	elseif profile == "tune" then
		--- “diff-friendly”: only authoring fields needed for subtle layout tuning.
		for _, k in ipairs({
			"Position_UDim2",
			"Size_UDim2",
			"AnchorPoint",
			"ZIndex",
			"Visible",
			"LayoutOrder",
			"BackgroundTransparency",
			"Rotation",
		}) do
			keep[k] = true
		end
		if o:IsA("ImageLabel") or o:IsA("ImageButton") then
			keep.ImageTransparency = true
		end
		if o:IsA("TextLabel") or o:IsA("TextButton") or o:IsA("TextBox") then
			keep.TextTransparency = true
			keep.TextStrokeTransparency = true
		end
	end

	local out: { [string]: any } = {}
	for k, v in pairs(props) do
		if keep[k] then
			out[k] = v
		end
	end
	if next(out) == nil and profile ~= "full" then
		-- Unknown profile string: fail loud in Output instead of silent empty GuiProps.
		error(
			("[GuiHierarchyScraper] Unknown profile %q — use full | layout | minimal | positions | tune"):format(
				tostring(profile)
			)
		)
	end
	return out
end

function M.scrapeIntoTable(scrapeSubtreeRoot: Instance, config: GuiScrapeConfig, enclosingScreenGui: ScreenGui?): any
	local guiInset = GuiService:GetGuiInset()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(0, 0)
	local uniform = 0
	if vp.X > 1 and vp.Y > 1 then
		uniform = math.min(DESIGN_REF_W / vp.X, DESIGN_REF_H / vp.Y)
	end

	local profile = config.profile
	local includeMeta = config.includeMeta ~= false
	local maxDepth = config.maxDepth

	local function node(i: Instance, depth: number): any
		local branch: any = {
			Name = i.Name,
			ClassName = i.ClassName,
			Children = {},
		}

		if i:IsA("GuiObject") then
			branch.GuiProps = filterGuiPropsForProfile(scrapeGuiProps(i, guiInset), i, profile)
		elseif i:IsA("ScreenGui") then
			branch.ScreenGuiProps = {
				DisplayOrder = i.DisplayOrder,
				IgnoreGuiInset = i.IgnoreGuiInset,
				ResetOnSpawn = i.ResetOnSpawn,
				ZIndexBehavior = enumToString(i.ZIndexBehavior),
				ClipToDeviceSafeArea = i.ClipToDeviceSafeArea,
				ScreenInsets = enumToString(i.ScreenInsets),
			}
		elseif config.layouts and isTrackedLayoutInstance(i) then
			local rawLayout = scrapeLayoutProps(i)
			local lp = filterLayoutPropsForProfile(rawLayout, profile)
			if next(lp) ~= nil then
				branch.LayoutProps = lp
			end
		end

		if maxDepth == nil or depth < maxDepth then
			for _, child in ipairs(i:GetChildren()) do
				table.insert(branch.Children, node(child, depth + 1))
			end
		end

		return branch
	end

	local tree = node(scrapeSubtreeRoot, 0)
	if includeMeta and tree and type(tree) == "table" then
		local meta: any = {
			GameViewport_px = {
				X = math.floor(vp.X + 0.5),
				Y = math.floor(vp.Y + 0.5),
			},
			GuiInset_viewport_px = {
				X = math.floor(guiInset.X + 0.5),
				Y = math.floor(guiInset.Y + 0.5),
			},
			GuiInset_design_1080p = if uniform > 0
				then {
					X = math.floor(guiInset.X * uniform + 0.5),
					Y = math.floor(guiInset.Y * uniform + 0.5),
				}
				else nil,
			uniformScale_minRefOverVp = if uniform > 0 then uniform else nil,
			scrape_profile = profile,
			scrape_root_mode = config.root,
			layout_objects_included = config.layouts,
			enclosing_ScreenGui = if enclosingScreenGui then enclosingScreenGui.Name else nil,
			subtree_root_FullName = scrapeSubtreeRoot:GetFullName(),
			note_relative =
				"Children use parent-local UDim2. ScraperRunMeta.Parent_of_subtree_anchor (when present) freezes the untouched parent slice for sibling/layout matching.",
			note_cardHand = "Shipped HudBattleDesignCanvas uses fullscreen origin; HandApp adds mainPartyInsetDesignPx = GetGuiInset()/uiScale. Use Position_design_1080p_netGuiInset vs canvas netGuiInset for absolute pastes—see BattleHud-Layout-1080p.md.",
		}
		if config.parentSnapshot and (enclosingScreenGui == nil or scrapeSubtreeRoot ~= enclosingScreenGui) then
			local p = scrapeSubtreeRoot.Parent
			if p and p:IsA("GuiObject") then
				meta.Parent_of_subtree_anchor = {
					FullName = p:GetFullName(),
					Name = p.Name,
					ClassName = p.ClassName,
					GuiProps = parentAnchorSnapshot(p, guiInset),
				}
			end
		end
		(tree :: any).ScraperRunMeta = meta
	end
	return tree
end

function M.toLuaLiteral(value: any, indentLevel: number?): string
	local indent = indentLevel or 0
	local pad = ("  "):rep(indent)

	local t = typeof(value)

	if t == "string" then
		return safeString(value :: any)
	elseif t == "boolean" then
		return tostring(value :: any)
	elseif t == "number" then
		if value ~= value then
			return "0/0"
		end
		return tostring(value)
	elseif t == "table" then
		local tt = value :: { [string]: any }
		local maxn = 0
		for k, _ in pairs(tt) do
			if type(k) == "number" and k > maxn then
				maxn = k
			end
		end
		local isArray = maxn > 0
		if isArray then
			for k, _ in pairs(tt) do
				if type(k) ~= "number" then
					isArray = false
					break
				end
			end
		end

		local lines = { "{" }
		if isArray then
			for i = 1, maxn do
				local v = tt[i]
				local inner = M.toLuaLiteral(v, indent + 1)
				table.insert(lines, ("  "):rep(indent + 1) .. inner .. ",")
			end
		else
			local keys = {}
			for k, _ in pairs(tt) do
				table.insert(keys, k :: any)
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			for _, k in ipairs(keys) do
				local v = tt[k]
				local keyStr: string
				if type(k) == "string" and string.match(k, "^[%a_][%w_]*$") then
					keyStr = k
				else
					keyStr = ("[%s]"):format(safeString(tostring(k)))
				end
				local inner = M.toLuaLiteral(v, indent + 1)
				table.insert(lines, ("  "):rep(indent + 1) .. keyStr .. " = " .. inner .. ",")
			end
		end
		table.insert(lines, pad .. "}")
		return table.concat(lines, "\n")
	end

	return "? -- unsupported type " .. tostring(t)
end

local Selection = game:GetService("Selection")

local function enclosingScreenGui(inst: Instance?): ScreenGui?
	local cur = inst
	while cur do
		if cur:IsA("ScreenGui") then
			return cur
		end
		cur = cur.Parent
	end
	return nil
end

local BASE_DEFAULTS: GuiScrapeConfig = presets.layoutBranch

local function mergeGuiScrapeConfig(input: GuiScrapeConfig | string | nil): GuiScrapeConfig
	if input == nil then
		return {
			profile = BASE_DEFAULTS.profile,
			root = BASE_DEFAULTS.root,
			layouts = BASE_DEFAULTS.layouts,
			parentSnapshot = BASE_DEFAULTS.parentSnapshot,
			includeMeta = BASE_DEFAULTS.includeMeta,
			maxDepth = BASE_DEFAULTS.maxDepth,
		}
	end
	if type(input) == "string" then
		local nm = PRESET_ALIAS[input :: any] or (input :: any)
		local p = presets[nm :: any]
		assert(p, ("[GuiHierarchyScraper] Unknown preset %q"):format(nm))
		return {
			profile = p.profile,
			root = p.root,
			layouts = p.layouts,
			parentSnapshot = p.parentSnapshot,
			includeMeta = p.includeMeta,
			maxDepth = p.maxDepth,
		}
	end
	local g = input :: GuiScrapeConfig
	return {
		profile = ((g :: any).profile :: ScrapeProfile?) or BASE_DEFAULTS.profile,
		root = ((g :: any).root :: ScrapeRootMode?) or BASE_DEFAULTS.root,
		layouts = if (g :: any).layouts ~= nil then (g :: any).layouts else BASE_DEFAULTS.layouts,
		parentSnapshot = if (g :: any).parentSnapshot ~= nil then (g :: any).parentSnapshot else BASE_DEFAULTS.parentSnapshot,
		includeMeta = if (g :: any).includeMeta ~= nil then (g :: any).includeMeta else BASE_DEFAULTS.includeMeta,
		maxDepth = if (g :: any).maxDepth ~= nil then (g :: any).maxDepth else BASE_DEFAULTS.maxDepth,
	}
end

function M.dumpFromStudioSelection(override: GuiScrapeConfig | string | nil)
	local sel = Selection:Get()[1]
	assert(
		sel,
		"[GuiHierarchyScraper] Explorer selection is empty. Click the Frame / UI branch you want, then run GuiCmd again."
	)

	local enclosing = enclosingScreenGui(sel)
	local scrapeCfg = mergeGuiScrapeConfig(override)

	local scrapeRoot: Instance
	if scrapeCfg.root == "screenGui" then
		assert(
			enclosing,
			"[GuiHierarchyScraper] root=screenGui needs a selection under a ScreenGui (or select the ScreenGui itself)."
		)
		scrapeRoot = enclosing
		warn("[GuiHierarchyScraper] root=screenGui → ", scrapeRoot:GetFullName())
	else
		scrapeRoot = sel
		warn(
			"[GuiHierarchyScraper] root=selection subtree →",
			scrapeRoot:GetFullName(),
			"| profile:",
			scrapeCfg.profile,
			"| layouts:",
			scrapeCfg.layouts
		)
	end

	local cam = Workspace.CurrentCamera
	if cam then
		local vpy = math.floor(cam.ViewportSize.Y + 0.5)
		warn(
			"[GuiHierarchyScraper] Viewport:",
			math.floor(cam.ViewportSize.X + 0.5),
			"x",
			vpy,
			"— design fields map to",
			DESIGN_REF_W,
			"x",
			DESIGN_REF_H,
			"(use 1920×1080 Game view for ~1:1 Absolute px)",
			if math.abs(vpy - DESIGN_REF_H) > 2 then "| height ≠ ref: design_1080p Y will drift vs true 1080 HUD" else ""
		)
		local inset = GuiService:GetGuiInset()
		warn(
			"[GuiHierarchyScraper] GuiInset(px):",
			math.floor(inset.X + 0.5),
			",",
			math.floor(inset.Y + 0.5),
			"| netGuiInset + ScraperRunMeta in dump → BattleHud-Layout-1080p.md"
		)
	else
		warn("[GuiHierarchyScraper] CurrentCamera nil — design_1080p fields omitted")
	end

	if enclosing and enclosing.Name ~= "CardHand" and enclosing.Name ~= "CardHandPreview" then
		warn(
			"[GuiHierarchyScraper] Enclosing ScreenGui `",
			enclosing.Name,
			"` — shipped HUD is CardHand (React). StarterGui clones may overlap during tests."
		)
	end

	--- StarterGui scrape = edit-time template layout; runtime HUD reads from **Players.*.PlayerGui** clone (+ scripts).
	local StarterGuiSvc = game:GetService("StarterGui")
	if scrapeRoot:IsDescendantOf(StarterGuiSvc) then
		warn(
			"[GuiHierarchyScraper] Selection is under StarterGui. Running game draws the PlayerGui clone; scripts/UIScale/parent size change pixels vs this template. For a match to play: Play → Pause → scrape Players.<you>.PlayerGui… (mirror path), same viewport (e.g. 1920×1080)."
		)
	end

	warn("[GuiHierarchyScraper] Dump — root:", scrapeRoot:GetFullName())
	print(M.toLuaLiteral(M.scrapeIntoTable(scrapeRoot, scrapeCfg, enclosing)))
	warn("[GuiHierarchyScraper] — end dump")
end

function M.mergeGuiScrapeConfig(override: GuiScrapeConfig | string | nil): GuiScrapeConfig
	return mergeGuiScrapeConfig(override)
end

M.presets = presets
M.presetAliases = PRESET_ALIAS

return M
