--[[
	Copy ALL of this file into Roblox Studio Command Bar and press Enter.
	(No ModuleScript in ServerStorage required.)

	Before running: select the ScreenGui *or any descendant* (Frame, ImageLabel, etc.) — the script
	walks up to the enclosing ScreenGui.
]]

local HttpService = game:GetService("HttpService")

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

local function scrapeGuiProps(o: GuiObject): { [string]: any }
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
	local function node(i: Instance): any
		local branch: any = {
			Name = i.Name,
			ClassName = i.ClassName,
			Children = {},
		}

		if i:IsA("GuiObject") then
			branch.GuiProps = scrapeGuiProps(i)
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

	return node(root)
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
warn("[GuiHierarchyScraper] Dump follows (copy from Output) — ScreenGui:", rootScreen:GetFullName())
print(M.toLuaLiteral(M.scrapeIntoTable(rootScreen)))
warn("[GuiHierarchyScraper] — end dump")
