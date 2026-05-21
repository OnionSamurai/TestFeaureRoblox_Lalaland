# Temp.md — Gui hierarchy scraper

**Canonical:** [GuiHierarchyScraper_Standalone.luau](../GuiHierarchyScraper_Standalone.luau).

Paste the **Script** into Studio Command Bar; paste Output under **Last scrape**.

---

## Script (Command Bar)

```luau
--[[
	Copy ALL of this file into Roblox Studio Command Bar and press Enter.
	(No ModuleScript in ServerStorage required.)

	Before running: select the ScreenGui *or any descendant* (Frame, ImageLabel, etc.) — the script
	walks up to the enclosing ScreenGui.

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
]]

local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")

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

function M.scrapeIntoTable(root: Instance): any
	local guiInset = GuiService:GetGuiInset()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(0, 0)
	local uniform = 0
	if vp.X > 1 and vp.Y > 1 then
		uniform = math.min(DESIGN_REF_W / vp.X, DESIGN_REF_H / vp.Y)
	end

	local function node(i: Instance): any
		local branch: any = {
			Name = i.Name,
			ClassName = i.ClassName,
			Children = {},
		}

		if i:IsA("GuiObject") then
			branch.GuiProps = scrapeGuiProps(i, guiInset)
		elseif i:IsA("ScreenGui") then
			branch.ScreenGuiProps = {
				DisplayOrder = i.DisplayOrder,
				IgnoreGuiInset = i.IgnoreGuiInset,
				ResetOnSpawn = i.ResetOnSpawn,
				ZIndexBehavior = enumToString(i.ZIndexBehavior),
				ClipToDeviceSafeArea = i.ClipToDeviceSafeArea,
				ScreenInsets = enumToString(i.ScreenInsets),
			}
		end

		for _, child in ipairs(i:GetChildren()) do
			table.insert(branch.Children, node(child))
		end

		return branch
	end

	local tree = node(root)
	if tree and type(tree) == "table" then
		(tree :: any).ScraperRunMeta = {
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
			note_cardHand = "Shipped HudBattleDesignCanvas uses fullscreen origin; HandApp adds mainPartyInsetDesignPx = GetGuiInset()/uiScale. Use Position_design_1080p_netGuiInset vs canvas netGuiInset for absolute pastes—see BattleHud-Layout-1080p.md.",
		}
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
		return table.concat(lines, "
")
	end

	return "? -- unsupported type " .. tostring(t)
end

-- Run immediately (Command Bar): resolve ScreenGui from selection (root or any UI child).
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

local rootScreen: ScreenGui? = nil
for _, sel in Selection:Get() do
	rootScreen = enclosingScreenGui(sel)
	if rootScreen then
		break
	end
end
assert(
	rootScreen,
	"Explorer: click your energy ScreenGui (or any Frame/Label inside it), then paste this script again."
)
local cam = Workspace.CurrentCamera
if cam then
	warn(
		"[GuiHierarchyScraper] Viewport:",
		math.floor(cam.ViewportSize.X + 0.5),
		"x",
		math.floor(cam.ViewportSize.Y + 0.5),
		"— design fields map to",
		DESIGN_REF_W,
		"x",
		DESIGN_REF_H,
		"(use 1920×1080 Game view for ~1:1 Absolute px)"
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
if rootScreen.Name ~= "CardHand" and rootScreen.Name ~= "CardHandPreview" then
	warn(
		"[GuiHierarchyScraper] Selected ScreenGui is `",
		rootScreen.Name,
		"`. Shipped HUD is `CardHand` (React). If this also lives under **StarterGui**, it clones to **PlayerGui** and **overlaps** the real HUD — disable it (`Enabled=false`) or move out of StarterGui during playtests."
	)
end
warn("[GuiHierarchyScraper] Dump follows (copy from Output) — ScreenGui:", rootScreen:GetFullName())
print(M.toLuaLiteral(M.scrapeIntoTable(rootScreen)))
warn("[GuiHierarchyScraper] — end dump")
```

---

## Last scrape dump (StarterGui · HP bar)

```
{
  Children = {
    {
      Children = {
        {
          Children = {
            {
              Children = {
                {
                  Children = {
                  },
                  ClassName = "TextLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 380,
                      Y = 48,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 380,
                      Y = 48,
                    },
                    AbsoluteSize_px = {
                      height = 91,
                      width = 139,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Font = "Enum.Font.Unknown",
                    FontFace = {
                      Family = "rbxasset://fonts/families/LuckiestGuy.json",
                      Style = "Normal",
                      Weight = "Bold",
                    },
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.0732748, 0, 0.267461, 0)",
                    Position_design_1080p = {
                      X = 380,
                      Y = 48,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 380,
                      Y = 48,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.07327479124069214,
                      Y = 0.2674606442451477,
                    },
                    RichText = false,
                    Size_UDim2 = "UDim2.new(0, 139, 0, 91)",
                    Size_design_1080p = {
                      height = 91,
                      width = 139,
                    },
                    Size_px = {
                      height_offset = 91,
                      width_offset = 139,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Text = "10",
                    TextColor3 = "Color3.fromRGB(0, 0, 0)",
                    TextScaled = false,
                    TextSize = 35,
                    TextStrokeTransparency = 1,
                    TextWrapped = false,
                    TextXAlignment = "Enum.TextXAlignment.Center",
                    TextYAlignment = "Enum.TextYAlignment.Center",
                    Visible = true,
                    ZIndex = 3,
                  },
                  Name = "ENergy Number",
                },
                {
                  Children = {
                  },
                  ClassName = "ImageLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 368,
                      Y = 5,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 368,
                      Y = 5,
                    },
                    AbsoluteSize_px = {
                      height = 160,
                      width = 160,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Image = "rbxassetid://77387668679735",
                    ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                    ImageTransparency = 0,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(-2.2746e-05, 0, 0.000182679, 0)",
                    Position_design_1080p = {
                      X = 368,
                      Y = 5,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 368,
                      Y = 5,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = -0.000022746020476915874,
                      Y = 0.00018267898121848702,
                    },
                    ScaleType = "Enum.ScaleType.Stretch",
                    Size_UDim2 = "UDim2.new(0, 160, 0, 160)",
                    Size_design_1080p = {
                      height = 160,
                      width = 160,
                    },
                    Size_px = {
                      height_offset = 160,
                      width_offset = 160,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                    TileSize = "UDim2.new(1, 0, 1, 0)",
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "Ring",
                },
                {
                  Children = {
                  },
                  ClassName = "ImageLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 368,
                      Y = 5,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 368,
                      Y = 5,
                    },
                    AbsoluteSize_px = {
                      height = 160,
                      width = 160,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Image = "rbxassetid://88472660256076",
                    ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                    ImageTransparency = 0,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(-2.2746e-05, 0, 0.000182679, 0)",
                    Position_design_1080p = {
                      X = 368,
                      Y = 5,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 368,
                      Y = 5,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = -0.000022746020476915874,
                      Y = 0.00018267898121848702,
                    },
                    ScaleType = "Enum.ScaleType.Stretch",
                    Size_UDim2 = "UDim2.new(0, 160, 0, 160)",
                    Size_design_1080p = {
                      height = 160,
                      width = 160,
                    },
                    Size_px = {
                      height_offset = 160,
                      width_offset = 160,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                    TileSize = "UDim2.new(1, 0, 1, 0)",
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "Base",
                },
                {
                  Children = {
                  },
                  ClassName = "ImageLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 368,
                      Y = 5,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 368,
                      Y = 5,
                    },
                    AbsoluteSize_px = {
                      height = 160,
                      width = 160,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Image = "rbxassetid://138785011280193",
                    ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                    ImageTransparency = 0,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(-2.2746e-05, 0, 0.000182679, 0)",
                    Position_design_1080p = {
                      X = 368,
                      Y = 5,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 368,
                      Y = 5,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = -0.000022746020476915874,
                      Y = 0.00018267898121848702,
                    },
                    ScaleType = "Enum.ScaleType.Stretch",
                    Size_UDim2 = "UDim2.new(0, 160, 0, 160)",
                    Size_design_1080p = {
                      height = 160,
                      width = 160,
                    },
                    Size_px = {
                      height_offset = 160,
                      width_offset = 160,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                    TileSize = "UDim2.new(1, 0, 1, 0)",
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "Hightlight",
                },
              },
              ClassName = "Frame",
              GuiProps = {
                AbsolutePosition_px = {
                  X = 368,
                  Y = 5,
                },
                AbsolutePosition_px_netGuiInset = {
                  X = 368,
                  Y = 5,
                },
                AbsoluteSize_px = {
                  height = 161,
                  width = 161,
                },
                AnchorPoint = "Vector2.new(0, 0)",
                AutomaticSize = "Enum.AutomaticSize.None",
                BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                BackgroundTransparency = 1,
                BorderSizePixel = 0,
                ClipsDescendants = false,
                LayoutOrder = 0,
                Position_UDim2 = "UDim2.new(0.819179, 0, -0.19975, 0)",
                Position_design_1080p = {
                  X = 368,
                  Y = 5,
                },
                Position_design_1080p_netGuiInset = {
                  X = 368,
                  Y = 5,
                },
                Position_px = {
                  X_offset = 0,
                  Y_offset = 0,
                },
                Position_scale = {
                  X = 0.8191791772842407,
                  Y = -0.19975018501281738,
                },
                Size_UDim2 = "UDim2.new(0, 161, 0, 161)",
                Size_design_1080p = {
                  height = 161,
                  width = 161,
                },
                Size_px = {
                  height_offset = 161,
                  width_offset = 161,
                },
                Size_scale = {
                  height = 0,
                  width = 0,
                },
                Visible = true,
                ZIndex = 2,
              },
              Name = "orb",
            },
            {
              Children = {
                {
                  Children = {
                    {
                      Children = {
                      },
                      ClassName = "ImageLabel",
                      GuiProps = {
                        AbsolutePosition_px = {
                          X = 31,
                          Y = 27,
                        },
                        AbsolutePosition_px_netGuiInset = {
                          X = 31,
                          Y = 27,
                        },
                        AbsoluteSize_px = {
                          height = 120,
                          width = 120,
                        },
                        AnchorPoint = "Vector2.new(0, 0)",
                        AutomaticSize = "Enum.AutomaticSize.None",
                        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                        BackgroundTransparency = 0,
                        BorderSizePixel = 0,
                        ClipsDescendants = false,
                        Image = "rbxasset://textures/ui/GuiImagePlaceholder.png",
                        ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                        ImageTransparency = 0,
                        LayoutOrder = 0,
                        Position_UDim2 = "UDim2.new(-0.00840343, 0, 0.00316772, 0)",
                        Position_design_1080p = {
                          X = 31,
                          Y = 27,
                        },
                        Position_design_1080p_netGuiInset = {
                          X = 31,
                          Y = 27,
                        },
                        Position_px = {
                          X_offset = 0,
                          Y_offset = 0,
                        },
                        Position_scale = {
                          X = -0.008403425104916096,
                          Y = 0.0031677247025072575,
                        },
                        ScaleType = "Enum.ScaleType.Stretch",
                        Size_UDim2 = "UDim2.new(0, 120, 0, 120)",
                        Size_design_1080p = {
                          height = 120,
                          width = 120,
                        },
                        Size_px = {
                          height_offset = 120,
                          width_offset = 120,
                        },
                        Size_scale = {
                          height = 0,
                          width = 0,
                        },
                        SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                        TileSize = "UDim2.new(1, 0, 1, 0)",
                        Visible = true,
                        ZIndex = 1,
                      },
                      Name = "ImageLabel",
                    },
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 32,
                      Y = 27,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 32,
                      Y = 27,
                    },
                    AbsoluteSize_px = {
                      height = 120,
                      width = 119,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(-0.0844211, 0, -0.215696, 0)",
                    Position_design_1080p = {
                      X = 32,
                      Y = 27,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 32,
                      Y = 27,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = -0.08442112058401108,
                      Y = -0.21569600701332092,
                    },
                    Size_UDim2 = "UDim2.new(0, 119, 0, 120)",
                    Size_design_1080p = {
                      height = 120,
                      width = 119,
                    },
                    Size_px = {
                      height_offset = 120,
                      width_offset = 119,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "Profile",
                },
                {
                  Children = {
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 151,
                      Y = 85,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 151,
                      Y = 85,
                    },
                    AbsoluteSize_px = {
                      height = 22,
                      width = 246,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.226284, 0, 0.372526, 0)",
                    Position_design_1080p = {
                      X = 151,
                      Y = 85,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 151,
                      Y = 85,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.22628386318683624,
                      Y = 0.3725256025791168,
                    },
                    Size_UDim2 = "UDim2.new(0, 246, 0, 22)",
                    Size_design_1080p = {
                      height = 22,
                      width = 246,
                    },
                    Size_px = {
                      height_offset = 22,
                      width_offset = 246,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 1,
                  },
                  Name = "HP",
                },
                {
                  Children = {
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 151,
                      Y = 107,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 151,
                      Y = 107,
                    },
                    AbsoluteSize_px = {
                      height = 22,
                      width = 274,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(0, 157, 255)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.226284, 0, 0.594748, 0)",
                    Position_design_1080p = {
                      X = 151,
                      Y = 107,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 151,
                      Y = 107,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.22628386318683624,
                      Y = 0.5947479009628296,
                    },
                    Size_UDim2 = "UDim2.new(0, 274, 0, 22)",
                    Size_design_1080p = {
                      height = 22,
                      width = 274,
                    },
                    Size_px = {
                      height_offset = 22,
                      width_offset = 274,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 1,
                  },
                  Name = "Energy",
                },
                {
                  Children = {
                  },
                  ClassName = "TextLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 179,
                      Y = 48,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 179,
                      Y = 48,
                    },
                    AbsoluteSize_px = {
                      height = 50,
                      width = 200,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Font = "Enum.Font.SourceSans",
                    FontFace = {
                      Family = "rbxasset://fonts/families/SourceSansPro.json",
                      Style = "Normal",
                      Weight = "Regular",
                    },
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.300261, 0, 0, 0)",
                    Position_design_1080p = {
                      X = 179,
                      Y = 48,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 179,
                      Y = 48,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.30026111006736755,
                      Y = 0,
                    },
                    RichText = false,
                    Size_UDim2 = "UDim2.new(0, 200, 0, 50)",
                    Size_design_1080p = {
                      height = 50,
                      width = 200,
                    },
                    Size_px = {
                      height_offset = 50,
                      width_offset = 200,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Text = "124/124",
                    TextColor3 = "Color3.fromRGB(0, 0, 0)",
                    TextScaled = false,
                    TextSize = 36,
                    TextStrokeTransparency = 1,
                    TextWrapped = false,
                    TextXAlignment = "Enum.TextXAlignment.Center",
                    TextYAlignment = "Enum.TextYAlignment.Center",
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "HP label",
                },
              },
              ClassName = "Frame",
              GuiProps = {
                AbsolutePosition_px = {
                  X = 64,
                  Y = 48,
                },
                AbsolutePosition_px_netGuiInset = {
                  X = 64,
                  Y = 48,
                },
                AbsoluteSize_px = {
                  height = 99,
                  width = 383,
                },
                AnchorPoint = "Vector2.new(0, 0)",
                AutomaticSize = "Enum.AutomaticSize.None",
                BackgroundColor3 = "Color3.fromRGB(255, 169, 140)",
                BackgroundTransparency = 0,
                BorderSizePixel = 0,
                ClipsDescendants = false,
                LayoutOrder = 0,
                Position_UDim2 = "UDim2.new(0.077762, 0, 0.168743, 0)",
                Position_design_1080p = {
                  X = 64,
                  Y = 48,
                },
                Position_design_1080p_netGuiInset = {
                  X = 64,
                  Y = 48,
                },
                Position_px = {
                  X_offset = 0,
                  Y_offset = 0,
                },
                Position_scale = {
                  X = 0.07776199281215668,
                  Y = 0.1687432825565338,
                },
                Size_UDim2 = "UDim2.new(0, 383, 0, 99)",
                Size_design_1080p = {
                  height = 99,
                  width = 383,
                },
                Size_px = {
                  height_offset = 99,
                  width_offset = 383,
                },
                Size_scale = {
                  height = 0,
                  width = 0,
                },
                Visible = true,
                ZIndex = 1,
              },
              Name = "PlayerBodyUI",
            },
          },
          ClassName = "Frame",
          GuiProps = {
            AbsolutePosition_px = {
              X = 32,
              Y = 28,
            },
            AbsolutePosition_px_netGuiInset = {
              X = 32,
              Y = 28,
            },
            AbsoluteSize_px = {
              height = 119,
              width = 410,
            },
            AnchorPoint = "Vector2.new(0, 0)",
            AutomaticSize = "Enum.AutomaticSize.None",
            BackgroundColor3 = "Color3.fromRGB(170, 0, 0)",
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            ClipsDescendants = false,
            LayoutOrder = 0,
            Position_UDim2 = "UDim2.new(0.0630485, 0, 0.0451363, 0)",
            Position_design_1080p = {
              X = 32,
              Y = 28,
            },
            Position_design_1080p_netGuiInset = {
              X = 32,
              Y = 28,
            },
            Position_px = {
              X_offset = 0,
              Y_offset = 0,
            },
            Position_scale = {
              X = 0.06304848939180374,
              Y = 0.04513625055551529,
            },
            Size_UDim2 = "UDim2.new(0, 410, 0, 119)",
            Size_design_1080p = {
              height = 119,
              width = 410,
            },
            Size_px = {
              height_offset = 119,
              width_offset = 410,
            },
            Size_scale = {
              height = 0,
              width = 0,
            },
            Visible = true,
            ZIndex = 1,
          },
          Name = "Player",
        },
        {
          Children = {
            {
              Children = {
                {
                  Children = {
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 135,
                      Y = 251,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 135,
                      Y = 251,
                    },
                    AbsoluteSize_px = {
                      height = 18,
                      width = 212,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.228029, 0, 0.378096, 0)",
                    Position_design_1080p = {
                      X = 135,
                      Y = 251,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 135,
                      Y = 251,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.2280290126800537,
                      Y = 0.37809646129608154,
                    },
                    Size_UDim2 = "UDim2.new(0, 212, 0, 18)",
                    Size_design_1080p = {
                      height = 18,
                      width = 212,
                    },
                    Size_px = {
                      height_offset = 18,
                      width_offset = 212,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 1,
                  },
                  Name = "HP",
                },
                {
                  Children = {
                  },
                  ClassName = "TextLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 159,
                      Y = 219,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 159,
                      Y = 219,
                    },
                    AbsoluteSize_px = {
                      height = 43,
                      width = 172,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Font = "Enum.Font.SourceSans",
                    FontFace = {
                      Family = "rbxasset://fonts/families/SourceSansPro.json",
                      Style = "Normal",
                      Weight = "Regular",
                    },
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.302023, 0, 0.0041696, 0)",
                    Position_design_1080p = {
                      X = 159,
                      Y = 219,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 159,
                      Y = 219,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.3020230233669281,
                      Y = 0.004169598687440157,
                    },
                    RichText = false,
                    Size_UDim2 = "UDim2.new(0, 172, 0, 43)",
                    Size_design_1080p = {
                      height = 43,
                      width = 172,
                    },
                    Size_px = {
                      height_offset = 43,
                      width_offset = 172,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Text = "124/124",
                    TextColor3 = "Color3.fromRGB(0, 0, 0)",
                    TextScaled = false,
                    TextSize = 36,
                    TextStrokeTransparency = 1,
                    TextWrapped = false,
                    TextXAlignment = "Enum.TextXAlignment.Center",
                    TextYAlignment = "Enum.TextYAlignment.Center",
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "HP label",
                },
                {
                  Children = {
                    {
                      Children = {
                      },
                      ClassName = "ImageLabel",
                      GuiProps = {
                        AbsolutePosition_px = {
                          X = 32,
                          Y = 201,
                        },
                        AbsolutePosition_px_netGuiInset = {
                          X = 32,
                          Y = 201,
                        },
                        AbsoluteSize_px = {
                          height = 103,
                          width = 103,
                        },
                        AnchorPoint = "Vector2.new(0, 0)",
                        AutomaticSize = "Enum.AutomaticSize.None",
                        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                        BackgroundTransparency = 0,
                        BorderSizePixel = 0,
                        ClipsDescendants = false,
                        Image = "rbxasset://textures/ui/GuiImagePlaceholder.png",
                        ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                        ImageTransparency = 0,
                        LayoutOrder = 0,
                        Position_UDim2 = "UDim2.new(-0.0023, 0, 0.00601581, 0)",
                        Position_design_1080p = {
                          X = 32,
                          Y = 201,
                        },
                        Position_design_1080p_netGuiInset = {
                          X = 32,
                          Y = 201,
                        },
                        Position_px = {
                          X_offset = 0,
                          Y_offset = 0,
                        },
                        Position_scale = {
                          X = -0.002300000749528408,
                          Y = 0.00601581484079361,
                        },
                        ScaleType = "Enum.ScaleType.Stretch",
                        Size_UDim2 = "UDim2.new(0, 103, 0, 103)",
                        Size_design_1080p = {
                          height = 103,
                          width = 103,
                        },
                        Size_px = {
                          height_offset = 103,
                          width_offset = 103,
                        },
                        Size_scale = {
                          height = 0,
                          width = 0,
                        },
                        SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                        TileSize = "UDim2.new(1, 0, 1, 0)",
                        Visible = true,
                        ZIndex = 1,
                      },
                      Name = "Profille",
                    },
                    {
                      Children = {
                      },
                      ClassName = "ImageLabel",
                      GuiProps = {
                        AbsolutePosition_px = {
                          X = 323,
                          Y = 226,
                        },
                        AbsolutePosition_px_netGuiInset = {
                          X = 323,
                          Y = 226,
                        },
                        AbsoluteSize_px = {
                          height = 67,
                          width = 67,
                        },
                        AnchorPoint = "Vector2.new(0, 0)",
                        AutomaticSize = "Enum.AutomaticSize.None",
                        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                        BackgroundTransparency = 0,
                        BorderSizePixel = 0,
                        ClipsDescendants = false,
                        Image = "rbxasset://textures/ui/GuiImagePlaceholder.png",
                        ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                        ImageTransparency = 0,
                        LayoutOrder = 0,
                        Position_UDim2 = "UDim2.new(2.84508, 0, 0.248734, 0)",
                        Position_design_1080p = {
                          X = 323,
                          Y = 226,
                        },
                        Position_design_1080p_netGuiInset = {
                          X = 323,
                          Y = 226,
                        },
                        Position_px = {
                          X_offset = 0,
                          Y_offset = 0,
                        },
                        Position_scale = {
                          X = 2.8450796604156494,
                          Y = 0.24873441457748413,
                        },
                        ScaleType = "Enum.ScaleType.Stretch",
                        Size_UDim2 = "UDim2.new(0, 67, 0, 67)",
                        Size_design_1080p = {
                          height = 67,
                          width = 67,
                        },
                        Size_px = {
                          height_offset = 67,
                          width_offset = 67,
                        },
                        Size_scale = {
                          height = 0,
                          width = 0,
                        },
                        SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                        TileSize = "UDim2.new(1, 0, 1, 0)",
                        Visible = true,
                        ZIndex = 1,
                      },
                      Name = "Orb",
                    },
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 32,
                      Y = 200,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 32,
                      Y = 200,
                    },
                    AbsoluteSize_px = {
                      height = 103,
                      width = 102,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(-0.0827469, 0, -0.212338, 0)",
                    Position_design_1080p = {
                      X = 32,
                      Y = 200,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 32,
                      Y = 200,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = -0.08274688571691513,
                      Y = -0.2123378962278366,
                    },
                    Size_UDim2 = "UDim2.new(0, 102, 0, 103)",
                    Size_design_1080p = {
                      height = 103,
                      width = 102,
                    },
                    Size_px = {
                      height_offset = 103,
                      width_offset = 102,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "Profile",
                },
              },
              ClassName = "Frame",
              GuiProps = {
                AbsolutePosition_px = {
                  X = 60,
                  Y = 218,
                },
                AbsolutePosition_px_netGuiInset = {
                  X = 60,
                  Y = 218,
                },
                AbsoluteSize_px = {
                  height = 85,
                  width = 330,
                },
                AnchorPoint = "Vector2.new(0, 0)",
                AutomaticSize = "Enum.AutomaticSize.None",
                BackgroundColor3 = "Color3.fromRGB(255, 169, 140)",
                BackgroundTransparency = 0,
                BorderSizePixel = 0,
                ClipsDescendants = false,
                LayoutOrder = 0,
                Position_UDim2 = "UDim2.new(0.0778379, 0, 0.169663, 0)",
                Position_design_1080p = {
                  X = 60,
                  Y = 218,
                },
                Position_design_1080p_netGuiInset = {
                  X = 60,
                  Y = 218,
                },
                Position_px = {
                  X_offset = 0,
                  Y_offset = 0,
                },
                Position_scale = {
                  X = 0.07783789187669754,
                  Y = 0.16966307163238525,
                },
                Size_UDim2 = "UDim2.new(0, 330, 0, 85)",
                Size_design_1080p = {
                  height = 85,
                  width = 330,
                },
                Size_px = {
                  height_offset = 85,
                  width_offset = 330,
                },
                Size_scale = {
                  height = 0,
                  width = 0,
                },
                Visible = true,
                ZIndex = 1,
              },
              Name = "SummonBodyUI",
            },
          },
          ClassName = "Frame",
          GuiProps = {
            AbsolutePosition_px = {
              X = 32,
              Y = 201,
            },
            AbsolutePosition_px_netGuiInset = {
              X = 32,
              Y = 201,
            },
            AbsoluteSize_px = {
              height = 102,
              width = 353,
            },
            AnchorPoint = "Vector2.new(0, 0)",
            AutomaticSize = "Enum.AutomaticSize.None",
            BackgroundColor3 = "Color3.fromRGB(170, 0, 0)",
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            ClipsDescendants = false,
            LayoutOrder = 0,
            Position_UDim2 = "UDim2.new(0.0626592, 0, 0.320334, 0)",
            Position_design_1080p = {
              X = 32,
              Y = 201,
            },
            Position_design_1080p_netGuiInset = {
              X = 32,
              Y = 201,
            },
            Position_px = {
              X_offset = 0,
              Y_offset = 0,
            },
            Position_scale = {
              X = 0.06265922635793686,
              Y = 0.3203337490558624,
            },
            Size_UDim2 = "UDim2.new(0, 353, 0, 102)",
            Size_design_1080p = {
              height = 102,
              width = 353,
            },
            Size_px = {
              height_offset = 102,
              width_offset = 353,
            },
            Size_scale = {
              height = 0,
              width = 0,
            },
            Visible = true,
            ZIndex = 1,
          },
          Name = "Summon1",
        },
        {
          Children = {
            {
              Children = {
                {
                  Children = {
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 135,
                      Y = 380,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 135,
                      Y = 380,
                    },
                    AbsoluteSize_px = {
                      height = 18,
                      width = 212,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.228029, 0, 0.378096, 0)",
                    Position_design_1080p = {
                      X = 135,
                      Y = 380,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 135,
                      Y = 380,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.2280290126800537,
                      Y = 0.37809646129608154,
                    },
                    Size_UDim2 = "UDim2.new(0, 212, 0, 18)",
                    Size_design_1080p = {
                      height = 18,
                      width = 212,
                    },
                    Size_px = {
                      height_offset = 18,
                      width_offset = 212,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 1,
                  },
                  Name = "HP",
                },
                {
                  Children = {
                  },
                  ClassName = "TextLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 159,
                      Y = 348,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 159,
                      Y = 348,
                    },
                    AbsoluteSize_px = {
                      height = 43,
                      width = 172,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Font = "Enum.Font.SourceSans",
                    FontFace = {
                      Family = "rbxasset://fonts/families/SourceSansPro.json",
                      Style = "Normal",
                      Weight = "Regular",
                    },
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.302023, 0, 0.0041696, 0)",
                    Position_design_1080p = {
                      X = 159,
                      Y = 348,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 159,
                      Y = 348,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.3020230233669281,
                      Y = 0.004169598687440157,
                    },
                    RichText = false,
                    Size_UDim2 = "UDim2.new(0, 172, 0, 43)",
                    Size_design_1080p = {
                      height = 43,
                      width = 172,
                    },
                    Size_px = {
                      height_offset = 43,
                      width_offset = 172,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Text = "124/124",
                    TextColor3 = "Color3.fromRGB(0, 0, 0)",
                    TextScaled = false,
                    TextSize = 36,
                    TextStrokeTransparency = 1,
                    TextWrapped = false,
                    TextXAlignment = "Enum.TextXAlignment.Center",
                    TextYAlignment = "Enum.TextYAlignment.Center",
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "HP label",
                },
                {
                  Children = {
                    {
                      Children = {
                      },
                      ClassName = "ImageLabel",
                      GuiProps = {
                        AbsolutePosition_px = {
                          X = 32,
                          Y = 330,
                        },
                        AbsolutePosition_px_netGuiInset = {
                          X = 32,
                          Y = 330,
                        },
                        AbsoluteSize_px = {
                          height = 103,
                          width = 103,
                        },
                        AnchorPoint = "Vector2.new(0, 0)",
                        AutomaticSize = "Enum.AutomaticSize.None",
                        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                        BackgroundTransparency = 0,
                        BorderSizePixel = 0,
                        ClipsDescendants = false,
                        Image = "rbxasset://textures/ui/GuiImagePlaceholder.png",
                        ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                        ImageTransparency = 0,
                        LayoutOrder = 0,
                        Position_UDim2 = "UDim2.new(-0.0023, 0, 0.00601581, 0)",
                        Position_design_1080p = {
                          X = 32,
                          Y = 330,
                        },
                        Position_design_1080p_netGuiInset = {
                          X = 32,
                          Y = 330,
                        },
                        Position_px = {
                          X_offset = 0,
                          Y_offset = 0,
                        },
                        Position_scale = {
                          X = -0.002300000749528408,
                          Y = 0.00601581484079361,
                        },
                        ScaleType = "Enum.ScaleType.Stretch",
                        Size_UDim2 = "UDim2.new(0, 103, 0, 103)",
                        Size_design_1080p = {
                          height = 103,
                          width = 103,
                        },
                        Size_px = {
                          height_offset = 103,
                          width_offset = 103,
                        },
                        Size_scale = {
                          height = 0,
                          width = 0,
                        },
                        SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                        TileSize = "UDim2.new(1, 0, 1, 0)",
                        Visible = true,
                        ZIndex = 1,
                      },
                      Name = "Profille",
                    },
                    {
                      Children = {
                      },
                      ClassName = "ImageLabel",
                      GuiProps = {
                        AbsolutePosition_px = {
                          X = 323,
                          Y = 355,
                        },
                        AbsolutePosition_px_netGuiInset = {
                          X = 323,
                          Y = 355,
                        },
                        AbsoluteSize_px = {
                          height = 67,
                          width = 67,
                        },
                        AnchorPoint = "Vector2.new(0, 0)",
                        AutomaticSize = "Enum.AutomaticSize.None",
                        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                        BackgroundTransparency = 0,
                        BorderSizePixel = 0,
                        ClipsDescendants = false,
                        Image = "rbxasset://textures/ui/GuiImagePlaceholder.png",
                        ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                        ImageTransparency = 0,
                        LayoutOrder = 0,
                        Position_UDim2 = "UDim2.new(2.84508, 0, 0.248734, 0)",
                        Position_design_1080p = {
                          X = 323,
                          Y = 355,
                        },
                        Position_design_1080p_netGuiInset = {
                          X = 323,
                          Y = 355,
                        },
                        Position_px = {
                          X_offset = 0,
                          Y_offset = 0,
                        },
                        Position_scale = {
                          X = 2.8450796604156494,
                          Y = 0.24873441457748413,
                        },
                        ScaleType = "Enum.ScaleType.Stretch",
                        Size_UDim2 = "UDim2.new(0, 67, 0, 67)",
                        Size_design_1080p = {
                          height = 67,
                          width = 67,
                        },
                        Size_px = {
                          height_offset = 67,
                          width_offset = 67,
                        },
                        Size_scale = {
                          height = 0,
                          width = 0,
                        },
                        SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                        TileSize = "UDim2.new(1, 0, 1, 0)",
                        Visible = true,
                        ZIndex = 1,
                      },
                      Name = "Orb",
                    },
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 32,
                      Y = 329,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 32,
                      Y = 329,
                    },
                    AbsoluteSize_px = {
                      height = 103,
                      width = 102,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(-0.0827469, 0, -0.212338, 0)",
                    Position_design_1080p = {
                      X = 32,
                      Y = 329,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 32,
                      Y = 329,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = -0.08274688571691513,
                      Y = -0.2123378962278366,
                    },
                    Size_UDim2 = "UDim2.new(0, 102, 0, 103)",
                    Size_design_1080p = {
                      height = 103,
                      width = 102,
                    },
                    Size_px = {
                      height_offset = 103,
                      width_offset = 102,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "Profile",
                },
              },
              ClassName = "Frame",
              GuiProps = {
                AbsolutePosition_px = {
                  X = 60,
                  Y = 347,
                },
                AbsolutePosition_px_netGuiInset = {
                  X = 60,
                  Y = 347,
                },
                AbsoluteSize_px = {
                  height = 85,
                  width = 330,
                },
                AnchorPoint = "Vector2.new(0, 0)",
                AutomaticSize = "Enum.AutomaticSize.None",
                BackgroundColor3 = "Color3.fromRGB(255, 169, 140)",
                BackgroundTransparency = 0,
                BorderSizePixel = 0,
                ClipsDescendants = false,
                LayoutOrder = 0,
                Position_UDim2 = "UDim2.new(0.0778379, 0, 0.169663, 0)",
                Position_design_1080p = {
                  X = 60,
                  Y = 347,
                },
                Position_design_1080p_netGuiInset = {
                  X = 60,
                  Y = 347,
                },
                Position_px = {
                  X_offset = 0,
                  Y_offset = 0,
                },
                Position_scale = {
                  X = 0.07783789187669754,
                  Y = 0.16966307163238525,
                },
                Size_UDim2 = "UDim2.new(0, 330, 0, 85)",
                Size_design_1080p = {
                  height = 85,
                  width = 330,
                },
                Size_px = {
                  height_offset = 85,
                  width_offset = 330,
                },
                Size_scale = {
                  height = 0,
                  width = 0,
                },
                Visible = true,
                ZIndex = 1,
              },
              Name = "SummonBodyUI",
            },
          },
          ClassName = "Frame",
          GuiProps = {
            AbsolutePosition_px = {
              X = 32,
              Y = 330,
            },
            AbsolutePosition_px_netGuiInset = {
              X = 32,
              Y = 330,
            },
            AbsoluteSize_px = {
              height = 102,
              width = 353,
            },
            AnchorPoint = "Vector2.new(0, 0)",
            AutomaticSize = "Enum.AutomaticSize.None",
            BackgroundColor3 = "Color3.fromRGB(170, 0, 0)",
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            ClipsDescendants = false,
            LayoutOrder = 0,
            Position_UDim2 = "UDim2.new(0.0626592, 0, 0.525748, 0)",
            Position_design_1080p = {
              X = 32,
              Y = 330,
            },
            Position_design_1080p_netGuiInset = {
              X = 32,
              Y = 330,
            },
            Position_px = {
              X_offset = 0,
              Y_offset = 0,
            },
            Position_scale = {
              X = 0.06265922635793686,
              Y = 0.5257477760314941,
            },
            Size_UDim2 = "UDim2.new(0, 353, 0, 102)",
            Size_design_1080p = {
              height = 102,
              width = 353,
            },
            Size_px = {
              height_offset = 102,
              width_offset = 353,
            },
            Size_scale = {
              height = 0,
              width = 0,
            },
            Visible = true,
            ZIndex = 1,
          },
          Name = "Summon2",
        },
        {
          Children = {
            {
              Children = {
                {
                  Children = {
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 135,
                      Y = 507,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 135,
                      Y = 507,
                    },
                    AbsoluteSize_px = {
                      height = 18,
                      width = 212,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.228029, 0, 0.378096, 0)",
                    Position_design_1080p = {
                      X = 135,
                      Y = 507,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 135,
                      Y = 507,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.2280290126800537,
                      Y = 0.37809646129608154,
                    },
                    Size_UDim2 = "UDim2.new(0, 212, 0, 18)",
                    Size_design_1080p = {
                      height = 18,
                      width = 212,
                    },
                    Size_px = {
                      height_offset = 18,
                      width_offset = 212,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 1,
                  },
                  Name = "HP",
                },
                {
                  Children = {
                  },
                  ClassName = "TextLabel",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 159,
                      Y = 475,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 159,
                      Y = 475,
                    },
                    AbsoluteSize_px = {
                      height = 43,
                      width = 172,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                    BackgroundTransparency = 1,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    Font = "Enum.Font.SourceSans",
                    FontFace = {
                      Family = "rbxasset://fonts/families/SourceSansPro.json",
                      Style = "Normal",
                      Weight = "Regular",
                    },
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(0.302023, 0, 0.0041696, 0)",
                    Position_design_1080p = {
                      X = 159,
                      Y = 475,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 159,
                      Y = 475,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = 0.3020230233669281,
                      Y = 0.004169598687440157,
                    },
                    RichText = false,
                    Size_UDim2 = "UDim2.new(0, 172, 0, 43)",
                    Size_design_1080p = {
                      height = 43,
                      width = 172,
                    },
                    Size_px = {
                      height_offset = 43,
                      width_offset = 172,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Text = "124/124",
                    TextColor3 = "Color3.fromRGB(0, 0, 0)",
                    TextScaled = false,
                    TextSize = 36,
                    TextStrokeTransparency = 1,
                    TextWrapped = false,
                    TextXAlignment = "Enum.TextXAlignment.Center",
                    TextYAlignment = "Enum.TextYAlignment.Center",
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "HP label",
                },
                {
                  Children = {
                    {
                      Children = {
                      },
                      ClassName = "ImageLabel",
                      GuiProps = {
                        AbsolutePosition_px = {
                          X = 32,
                          Y = 457,
                        },
                        AbsolutePosition_px_netGuiInset = {
                          X = 32,
                          Y = 457,
                        },
                        AbsoluteSize_px = {
                          height = 103,
                          width = 103,
                        },
                        AnchorPoint = "Vector2.new(0, 0)",
                        AutomaticSize = "Enum.AutomaticSize.None",
                        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                        BackgroundTransparency = 0,
                        BorderSizePixel = 0,
                        ClipsDescendants = false,
                        Image = "rbxasset://textures/ui/GuiImagePlaceholder.png",
                        ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                        ImageTransparency = 0,
                        LayoutOrder = 0,
                        Position_UDim2 = "UDim2.new(-0.0023, 0, 0.00601581, 0)",
                        Position_design_1080p = {
                          X = 32,
                          Y = 457,
                        },
                        Position_design_1080p_netGuiInset = {
                          X = 32,
                          Y = 457,
                        },
                        Position_px = {
                          X_offset = 0,
                          Y_offset = 0,
                        },
                        Position_scale = {
                          X = -0.002300000749528408,
                          Y = 0.00601581484079361,
                        },
                        ScaleType = "Enum.ScaleType.Stretch",
                        Size_UDim2 = "UDim2.new(0, 103, 0, 103)",
                        Size_design_1080p = {
                          height = 103,
                          width = 103,
                        },
                        Size_px = {
                          height_offset = 103,
                          width_offset = 103,
                        },
                        Size_scale = {
                          height = 0,
                          width = 0,
                        },
                        SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                        TileSize = "UDim2.new(1, 0, 1, 0)",
                        Visible = true,
                        ZIndex = 1,
                      },
                      Name = "Profille",
                    },
                    {
                      Children = {
                      },
                      ClassName = "ImageLabel",
                      GuiProps = {
                        AbsolutePosition_px = {
                          X = 323,
                          Y = 482,
                        },
                        AbsolutePosition_px_netGuiInset = {
                          X = 323,
                          Y = 482,
                        },
                        AbsoluteSize_px = {
                          height = 67,
                          width = 67,
                        },
                        AnchorPoint = "Vector2.new(0, 0)",
                        AutomaticSize = "Enum.AutomaticSize.None",
                        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
                        BackgroundTransparency = 0,
                        BorderSizePixel = 0,
                        ClipsDescendants = false,
                        Image = "rbxasset://textures/ui/GuiImagePlaceholder.png",
                        ImageColor3 = "Color3.fromRGB(255, 255, 255)",
                        ImageTransparency = 0,
                        LayoutOrder = 0,
                        Position_UDim2 = "UDim2.new(2.84508, 0, 0.248734, 0)",
                        Position_design_1080p = {
                          X = 323,
                          Y = 482,
                        },
                        Position_design_1080p_netGuiInset = {
                          X = 323,
                          Y = 482,
                        },
                        Position_px = {
                          X_offset = 0,
                          Y_offset = 0,
                        },
                        Position_scale = {
                          X = 2.8450796604156494,
                          Y = 0.24873441457748413,
                        },
                        ScaleType = "Enum.ScaleType.Stretch",
                        Size_UDim2 = "UDim2.new(0, 67, 0, 67)",
                        Size_design_1080p = {
                          height = 67,
                          width = 67,
                        },
                        Size_px = {
                          height_offset = 67,
                          width_offset = 67,
                        },
                        Size_scale = {
                          height = 0,
                          width = 0,
                        },
                        SliceCenter = "Rect.new(Vector2.new(0, 0), Vector2.new(0, 0))",
                        TileSize = "UDim2.new(1, 0, 1, 0)",
                        Visible = true,
                        ZIndex = 1,
                      },
                      Name = "Orb",
                    },
                  },
                  ClassName = "Frame",
                  GuiProps = {
                    AbsolutePosition_px = {
                      X = 32,
                      Y = 456,
                    },
                    AbsolutePosition_px_netGuiInset = {
                      X = 32,
                      Y = 456,
                    },
                    AbsoluteSize_px = {
                      height = 103,
                      width = 102,
                    },
                    AnchorPoint = "Vector2.new(0, 0)",
                    AutomaticSize = "Enum.AutomaticSize.None",
                    BackgroundColor3 = "Color3.fromRGB(255, 0, 4)",
                    BackgroundTransparency = 0,
                    BorderSizePixel = 0,
                    ClipsDescendants = false,
                    LayoutOrder = 0,
                    Position_UDim2 = "UDim2.new(-0.0827469, 0, -0.212338, 0)",
                    Position_design_1080p = {
                      X = 32,
                      Y = 456,
                    },
                    Position_design_1080p_netGuiInset = {
                      X = 32,
                      Y = 456,
                    },
                    Position_px = {
                      X_offset = 0,
                      Y_offset = 0,
                    },
                    Position_scale = {
                      X = -0.08274688571691513,
                      Y = -0.2123378962278366,
                    },
                    Size_UDim2 = "UDim2.new(0, 102, 0, 103)",
                    Size_design_1080p = {
                      height = 103,
                      width = 102,
                    },
                    Size_px = {
                      height_offset = 103,
                      width_offset = 102,
                    },
                    Size_scale = {
                      height = 0,
                      width = 0,
                    },
                    Visible = true,
                    ZIndex = 2,
                  },
                  Name = "Profile",
                },
              },
              ClassName = "Frame",
              GuiProps = {
                AbsolutePosition_px = {
                  X = 60,
                  Y = 474,
                },
                AbsolutePosition_px_netGuiInset = {
                  X = 60,
                  Y = 474,
                },
                AbsoluteSize_px = {
                  height = 85,
                  width = 330,
                },
                AnchorPoint = "Vector2.new(0, 0)",
                AutomaticSize = "Enum.AutomaticSize.None",
                BackgroundColor3 = "Color3.fromRGB(255, 169, 140)",
                BackgroundTransparency = 0,
                BorderSizePixel = 0,
                ClipsDescendants = false,
                LayoutOrder = 0,
                Position_UDim2 = "UDim2.new(0.0778379, 0, 0.169663, 0)",
                Position_design_1080p = {
                  X = 60,
                  Y = 474,
                },
                Position_design_1080p_netGuiInset = {
                  X = 60,
                  Y = 474,
                },
                Position_px = {
                  X_offset = 0,
                  Y_offset = 0,
                },
                Position_scale = {
                  X = 0.07783789187669754,
                  Y = 0.16966307163238525,
                },
                Size_UDim2 = "UDim2.new(0, 330, 0, 85)",
                Size_design_1080p = {
                  height = 85,
                  width = 330,
                },
                Size_px = {
                  height_offset = 85,
                  width_offset = 330,
                },
                Size_scale = {
                  height = 0,
                  width = 0,
                },
                Visible = true,
                ZIndex = 1,
              },
              Name = "SummonBodyUI",
            },
          },
          ClassName = "Frame",
          GuiProps = {
            AbsolutePosition_px = {
              X = 32,
              Y = 457,
            },
            AbsolutePosition_px_netGuiInset = {
              X = 32,
              Y = 457,
            },
            AbsoluteSize_px = {
              height = 102,
              width = 353,
            },
            AnchorPoint = "Vector2.new(0, 0)",
            AutomaticSize = "Enum.AutomaticSize.None",
            BackgroundColor3 = "Color3.fromRGB(170, 0, 0)",
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            ClipsDescendants = false,
            LayoutOrder = 0,
            Position_UDim2 = "UDim2.new(0.0626592, 0, 0.727977, 0)",
            Position_design_1080p = {
              X = 32,
              Y = 457,
            },
            Position_design_1080p_netGuiInset = {
              X = 32,
              Y = 457,
            },
            Position_px = {
              X_offset = 0,
              Y_offset = 0,
            },
            Position_scale = {
              X = 0.06265922635793686,
              Y = 0.7279770970344543,
            },
            Size_UDim2 = "UDim2.new(0, 353, 0, 102)",
            Size_design_1080p = {
              height = 102,
              width = 353,
            },
            Size_px = {
              height_offset = 102,
              width_offset = 353,
            },
            Size_scale = {
              height = 0,
              width = 0,
            },
            Visible = true,
            ZIndex = 1,
          },
          Name = "Summon3",
        },
      },
      ClassName = "Frame",
      GuiProps = {
        AbsolutePosition_px = {
          X = 0,
          Y = 0,
        },
        AbsolutePosition_px_netGuiInset = {
          X = 0,
          Y = 0,
        },
        AbsoluteSize_px = {
          height = 628,
          width = 515,
        },
        AnchorPoint = "Vector2.new(0, 0)",
        AutomaticSize = "Enum.AutomaticSize.None",
        BackgroundColor3 = "Color3.fromRGB(255, 255, 255)",
        BackgroundTransparency = 0.5,
        BorderSizePixel = 0,
        ClipsDescendants = false,
        LayoutOrder = 0,
        Position_UDim2 = "UDim2.new(0, 0, 0, 0)",
        Position_design_1080p = {
          X = 0,
          Y = 0,
        },
        Position_design_1080p_netGuiInset = {
          X = 0,
          Y = 0,
        },
        Position_px = {
          X_offset = 0,
          Y_offset = 0,
        },
        Position_scale = {
          X = 0,
          Y = 0,
        },
        Size_UDim2 = "UDim2.new(0, 515, 0, 628)",
        Size_design_1080p = {
          height = 628,
          width = 515,
        },
        Size_px = {
          height_offset = 628,
          width_offset = 515,
        },
        Size_scale = {
          height = 0,
          width = 0,
        },
        Visible = false,
        ZIndex = 1,
      },
      Name = "Main GUi",
    },
  },
  ClassName = "ScreenGui",
  Name = "HP bar",
  ScraperRunMeta = {
    GameViewport_px = {
      X = 1919,
      Y = 1080,
    },
    GuiInset_design_1080p = {
      X = 0,
      Y = 0,
    },
    GuiInset_viewport_px = {
      X = 0,
      Y = 0,
    },
    note_cardHand = "Shipped HudBattleDesignCanvas uses fullscreen origin; HandApp adds mainPartyInsetDesignPx = GetGuiInset()/uiScale. Use Position_design_1080p_netGuiInset vs canvas netGuiInset for absolute pastes—see BattleHud-Layout-1080p.md.",
    uniformScale_minRefOverVp = 1,
  },
  ScreenGuiProps = {
    ClipToDeviceSafeArea = true,
    DisplayOrder = 0,
    IgnoreGuiInset = false,
    ResetOnSpawn = true,
    ScreenInsets = "Enum.ScreenInsets.CoreUISafeInsets",
    ZIndexBehavior = "Enum.ZIndexBehavior.Sibling",
  },
}
```
