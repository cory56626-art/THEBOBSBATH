-- Everything on the player's screen, as plain tables. The same thing the game's own tests/screen.luau writes down.
local Screen = {}

local function ud(u) local x, y = u.X, u.Y return { x.Scale, x.Offset, y.Scale, y.Offset } end
local function col(c) return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) } end
local TEXT = { TextLabel = true, TextButton = true, TextBox = true }

local function node(d)
	if not d:IsA("GuiObject") or not d.Visible then return nil end
	local a, class = d.AnchorPoint, d.ClassName
	local n: any = { c = class, name = d.Name, pos = ud(d.Position), size = ud(d.Size), anchor = { a.X, a.Y }, rot = d.Rotation, bg = col(d.BackgroundColor3), bt = d.BackgroundTransparency, z = d.ZIndex, clip = d.ClipsDescendants, order = d.LayoutOrder, kids = {} }
	if TEXT[class] then
		local f = d.FontFace
		n.text, n.font, n.weight, n.ts, n.scaled, n.wrap = d.Text, f.Family, f.Weight.Name, d.TextSize, d.TextScaled, d.TextWrapped
		n.tc, n.tt, n.sc, n.st = col(d.TextColor3), d.TextTransparency, col(d.TextStrokeColor3), d.TextStrokeTransparency
		n.ax, n.ay = d.TextXAlignment.Name, d.TextYAlignment.Name
	end
	if class == "ImageLabel" or class == "ImageButton" then
		n.image, n.it, n.ic = string.match(d.Image, "%d+"), d.ImageTransparency, col(d.ImageColor3)
	end
	for _, k in d:GetChildren() do
		local kc = k.ClassName
		if kc == "UICorner" then n.corner = { k.CornerRadius.Scale, k.CornerRadius.Offset }
		elseif kc == "UIStroke" then n.stroke = { col = col(k.Color), w = k.Thickness, t = k.Transparency, border = k.ApplyStrokeMode.Name == "Border" }
		elseif kc == "UIScale" then n.scale = k.Scale
		elseif kc == "UITextSizeConstraint" then n.max, n.min = k.MaxTextSize, k.MinTextSize
		elseif kc == "UIListLayout" then n.list = { dir = k.FillDirection.Name, h = k.HorizontalAlignment.Name, v = k.VerticalAlignment.Name, pad = k.Padding.Offset }
		elseif kc == "UIGradient" then
			local s, c = {}, {}
			for _, p in k.Transparency.Keypoints do table.insert(s, { p.Time, p.Value }) end
			for _, p in k.Color.Keypoints do table.insert(c, { p.Time, p.Value.R, p.Value.G, p.Value.B }) end
			n.grad = { rot = k.Rotation, s = s, c = c }
		else
			local x = node(k)
			if x then table.insert(n.kids, x) end
		end
	end
	return n
end
Screen.node = node

function Screen.take(e)
	local out = { w = e.view.X, h = e.view.Y, guis = {} }
	for _, g in e.unwrap(e.player.PlayerGui):GetChildren() do
		if g.ClassName == "ScreenGui" and g.Enabled then
			local s = { name = g.Name, order = g.DisplayOrder, inset = g.ScreenInsets.Name, kids = {} }
			for _, d in g:GetChildren() do
				local x = node(d)
				if x then table.insert(s.kids, x) end
			end
			table.insert(out.guis, s)
		end
	end
	return out
end

return Screen
