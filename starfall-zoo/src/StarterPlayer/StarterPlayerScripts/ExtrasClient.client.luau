--!strict
-- Paneles nuevos: Social (visitar, me gusta, intercambiar), Pases y Códigos, Logros, Renacer,
-- Huevo de evento, ventana de intercambio y podio del meteorito gigante.
-- Mismo estilo que HudClient (colores, botones redondeados, letra FredokaOne).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")

local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local Eco = require(ReplicatedStorage.Shared.Economy)
local UiArt = require(ReplicatedStorage.Shared.UiArt)
local Kit = require(ReplicatedStorage.Shared.UiKit)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Action") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent
local rigs = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("PetRigs")

local BG2 = Color3.fromRGB(38, 32, 72)
local TEXT = Color3.fromRGB(240, 236, 255)
local MUTED = Color3.fromRGB(175, 168, 215)
local GOLD = Color3.fromRGB(255, 200, 80)
local GREEN = Color3.fromRGB(90, 220, 130)
local RED = Color3.fromRGB(255, 95, 95)
local PINK = Color3.fromRGB(255, 110, 170)
local BLUE = Color3.fromRGB(80, 170, 255)

local state: any = nil

local gui = Instance.new("ScreenGui")
gui.Name = "Extras"
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 6
gui.Parent = pg

local function act(msg: { [string]: any })
	actionRemote:FireServer(msg)
end
local function toast(text: string, color: Color3?, big: boolean?)
	local e = pg:FindFirstChild("HudToast") :: BindableEvent?
	if e then e:Fire(text, color or GOLD, big) end
end
local function bigModal(title: string, lines: { string }, btn: string, color: Color3?)
	local e = pg:FindFirstChild("HudModal") :: BindableEvent?
	if e then e:Fire(title, lines, btn, color or GOLD) end
end
local function corner(p: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = p
end
local function stroke(p: Instance, color: Color3, th: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end
local function label(parent: Instance, text: string, size: number, color: Color3?, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.TextColor3 = color or TEXT
	l.Font = font or Enum.Font.GothamBold
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Parent = parent
	return l
end
local function button(parent: Instance, text: string, color: Color3, textColor: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = textColor or Color3.fromRGB(25, 20, 40)
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 16
	b.AutoButtonColor = true
	corner(b, 10)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	g.Rotation = 90
	g.Parent = b
	local bs = stroke(b, color:Lerp(Color3.new(1, 1, 1), 0.3), 2)
	bs.Transparency = 0.2
	b.Parent = parent
	return b
end
local function card(parent: Instance, h: number, accent: Color3?): Frame
	local f = Instance.new("Frame")
	f.Size = UDim2.new(1, -8, 0, h)
	f.BackgroundColor3 = BG2
	corner(f, 14)
	stroke(f, accent or Color3.fromRGB(90, 76, 160), 2)
	f.Parent = parent
	return f
end
local function bar(parent: Instance, frac: number, color: Color3): Frame
	local back = Instance.new("Frame")
	back.BackgroundColor3 = Color3.fromRGB(20, 16, 40)
	corner(back, 8)
	back.Parent = parent
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = color
	fill.Size = UDim2.fromScale(math.clamp(frac, 0, 1), 1)
	corner(fill, 8)
	fill.Parent = back
	return back
end

-- ===== Mascota viva en miniatura =====
local spinners: { { m: Model, vp: ViewportFrame, base: { CFrame }, parts: { BasePart }, seed: number } } = {}
local function rarityOfKey(key: string): string
	for _, e in Rarities.eventSpecies do
		if e.key == key then return e.r end
	end
	return key:match("^(%a+)") or key
end
local function petView(parent: Instance, key: string, size: number): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(size, size)
	vp.Ambient = Color3.fromRGB(200, 200, 220)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.Parent = parent
	local template = (rigs:FindFirstChild(key) or rigs:FindFirstChild(rarityOfKey(key))) :: Model?
	if not template then return vp end
	local m = template:Clone()
	local parts, base = {}, {}
	local h = (template:GetAttribute("Height") :: number?) or 3
	local f = 3 / h
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest") :: CFrame?
			local rs = p:GetAttribute("RestSize") :: Vector3?
			if rest and rs then
				p.Anchored = true
				p.Size = rs * f
				if p:GetAttribute("Hidden") then p.Transparency = 1 end
				table.insert(parts, p)
				table.insert(base, CFrame.new(rest.Position * f) * rest.Rotation)
			end
		end
	end
	-- pose inicial (los chiquitos solo se mueven con el mouse encima)
	local pose0 = CFrame.Angles(0, 0.35, 0)
	for k, p in parts do
		p.CFrame = pose0 * base[k]
	end
	m.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 34
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 2.2, -7.2), Vector3.new(0, 1.45, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	table.insert(spinners, { m = m, vp = vp, base = base, parts = parts, seed = math.random() * 6 })
	return vp
end
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	local mouse = game:GetService("UserInputService"):GetMouseLocation()
	for i = #spinners, 1, -1 do
		local s = spinners[i]
		local p, sz = s.vp.AbsolutePosition, s.vp.AbsoluteSize
		-- los grandes siempre se mueven; los chiquitos solo con el mouse encima (ahorra FPS)
		local live = sz.X >= 140 or (mouse.X >= p.X and mouse.X <= p.X + sz.X and mouse.Y >= p.Y and mouse.Y <= p.Y + sz.Y)
		if not s.vp.Parent then
			table.remove(spinners, i)
		elseif live and s.vp.Visible and s.vp:FindFirstAncestorWhichIsA("ScreenGui") then
			local root = CFrame.new(0, math.abs(math.sin((t + s.seed) * 2)) * 0.15, 0) * CFrame.Angles(0, math.sin((t + s.seed) * 0.8) * 0.6, 0)
			for k, p in s.parts do
				p.CFrame = root * s.base[k]
			end
		end
	end
end)

-- ===== Paneles =====
type Panel = { frame: Frame, body: ScrollingFrame, sub: TextLabel, footer: Frame, render: (() -> ())?, detail: Frame? }
local panels: { [string]: Panel } = {}
local openName: string? = nil
local cursorButton = Instance.new("TextButton")
cursorButton.Size = UDim2.fromOffset(1, 1)
cursorButton.BackgroundTransparency = 1
cursorButton.Text = ""
cursorButton.Modal = true
cursorButton.Visible = false
cursorButton.Parent = gui

local function makePanel(name: string, titleText: string, accent: Color3, w: number?, h: number?): Panel
	local f = Instance.new("Frame")
	f.Name = name .. "Panel"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.52)
	f.Size = UDim2.fromOffset(w or 900, h or 600)
	f.BackgroundColor3 = Color3.fromRGB(24, 20, 48)
	f.Visible = false
	corner(f, 18)
	stroke(f, accent, 3)
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(w or 900, h or 600)
	size.MinSize = Vector2.new(320, 300)
	size.Parent = f
	local fg = Instance.new("UIGradient")
	fg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 190))
	fg.Rotation = 90
	fg.Parent = f
	local header = Instance.new("Frame")
	header.Position = UDim2.fromOffset(8, 8)
	header.Size = UDim2.new(1, -16, 0, 70)
	header.BackgroundColor3 = accent
	corner(header, 14)
	header.Parent = f
	local hg = Instance.new("UIGradient")
	hg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170))
	hg.Rotation = 90
	hg.Parent = header
	Kit.starfield(f, 0.6)
	Kit.stripes(header, 0.88, 36)
	local shine = Instance.new("Frame")
	shine.Position = UDim2.fromOffset(12, 5)
	shine.Size = UDim2.new(1, -24, 0, 3)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.55
	shine.BorderSizePixel = 0
	corner(shine, 2)
	shine.Parent = header
	for k = 1, 7 do
		local st = Instance.new("Frame")
		local sz = 2 + (k % 3)
		st.AnchorPoint = Vector2.new(0.5, 0.5)
		st.Position = UDim2.new(0.55 + k * 0.045, 0, 0.25 + ((k * 37) % 50) / 100, 0)
		st.Size = UDim2.fromOffset(sz, sz)
		st.BackgroundColor3 = Color3.new(1, 1, 1)
		st.BackgroundTransparency = 0.3 + (k % 3) * 0.15
		st.BorderSizePixel = 0
		corner(st, 3)
		st.Parent = header
	end
	local title = label(f, titleText, 30, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	title.Position = UDim2.fromOffset(28, 14)
	title.Size = UDim2.new(1, -90, 0, 32)
	title.ZIndex = 2
	local ts = Instance.new("UIStroke")
	ts.Color = Kit.INK
	ts.Thickness = 3
	ts.Parent = title
	local sub = label(f, "", 14, Color3.new(1, 1, 1))
	sub.Position = UDim2.fromOffset(30, 50)
	sub.Size = UDim2.new(1, -90, 0, 20)
	sub.ZIndex = 2
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	local close = button(f, "X", Color3.fromRGB(235, 70, 95), Color3.new(1, 1, 1))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -22, 0, 21)
	close.Size = UDim2.fromOffset(44, 44)
	close.ZIndex = 3
	corner(close, 21)
	close.Activated:Connect(function()
		f.Visible = false
		if openName == name then openName = nil end
	end)
	local footer = Instance.new("Frame")
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 22, 1, -14)
	footer.Size = UDim2.new(1, -44, 0, 48)
	footer.BackgroundTransparency = 1
	footer.Parent = f
	local fl = Instance.new("UIListLayout")
	fl.FillDirection = Enum.FillDirection.Horizontal
	fl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	fl.Padding = UDim.new(0, 8)
	fl.Parent = footer
	local body = Instance.new("ScrollingFrame")
	body.Position = UDim2.fromOffset(22, 92)
	body.Size = UDim2.new(1, -44, 1, -160)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 6
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.Parent = f
	f.Parent = gui
	local p: Panel = { frame = f, body = body, sub = sub, footer = footer }
	panels[name] = p
	return p
end

local function clearBody(p: Panel, layout: string?)
	for _, c in p.body:GetChildren() do
		c:Destroy()
	end
	if layout == "grid" then
		return
	end
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 10)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Parent = p.body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.Parent = p.body
end

-- ===== Piezas al estilo del Índice: lista a la izquierda y ficha a la derecha =====
local DEEP = Color3.fromRGB(18, 15, 40)
local function splitPanel(p: Panel, w: number?): Frame
	if p.detail then return p.detail :: Frame end
	local dw = w or 310
	p.body.Size = UDim2.new(1, -44 - dw - 10, 1, -112)
	p.footer.Visible = false
	local d = Instance.new("Frame")
	d.Name = "Detail"
	d.AnchorPoint = Vector2.new(1, 0)
	d.Position = UDim2.new(1, -20, 0, 92)
	d.Size = UDim2.new(0, dw, 1, -112)
	d.BackgroundColor3 = BG2
	corner(d, 18)
	d.Parent = p.frame
	p.detail = d
	return d
end
local function canvasOf(p: Panel): Frame
	p.body.Visible = false
	p.footer.Visible = false
	local c = p.frame:FindFirstChild("Canvas") :: Frame?
	if not c then
		local nc = Instance.new("Frame")
		nc.Name = "Canvas"
		nc.BackgroundTransparency = 1
		nc.Position = UDim2.fromOffset(22, 92)
		nc.Size = UDim2.new(1, -44, 1, -112)
		nc.Parent = p.frame
		c = nc
	end
	for _, k in (c :: Frame):GetChildren() do k:Destroy() end
	return c :: Frame
end
local function icon(parent: Instance, img: string, size: number, x: number, y: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = img
	i.Size = UDim2.fromOffset(size, size)
	i.Position = UDim2.fromOffset(x, y)
	i.Parent = parent
	return i
end
local function bob(o: GuiObject, dy: number, t: number)
	-- balanceo por rotación (fluido); mover pocos píxeles se veía a saltos
	Kit.sway(o, math.clamp(math.abs(dy) * 0.6, 3, 7), t)
end
local function clearDetail(d: Frame)
	for _, c in d:GetChildren() do
		if not c:IsA("UICorner") then c:Destroy() end
	end
end
-- escenario oscuro con brillo y rayos que giran, con un dibujo grande en medio
local function artStage(parent: Instance, h: number, col: Color3, img: string?, imgSize: number?): (Frame, ImageLabel?)
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Position = UDim2.fromOffset(10, 10)
	stage.Size = UDim2.new(1, -20, 0, h)
	stage.BackgroundColor3 = Color3.fromRGB(14, 12, 34)
	stage.ClipsDescendants = true
	corner(stage, 14)
	stage.Parent = parent
	local sg = Instance.new("UIGradient")
	sg.Color = ColorSequence.new(col:Lerp(Color3.new(0, 0, 0), 0.45), Color3.fromRGB(14, 12, 34))
	sg.Rotation = 90
	sg.Parent = stage
	local glow = Instance.new("ImageLabel")
	glow.BackgroundTransparency = 1
	glow.Image = UiArt.glow
	glow.ImageColor3 = col
	glow.ImageTransparency = 0.2
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromOffset(h * 1.3, h * 1.3)
	glow.Parent = stage
	local rays = Instance.new("ImageLabel")
	rays.BackgroundTransparency = 1
	rays.Image = UiArt.rays
	rays.ImageColor3 = col
	rays.ImageTransparency = 0.6
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromOffset(h * 1.55, h * 1.55)
	rays.Parent = stage
	TweenService:Create(rays, TweenInfo.new(18, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	local big: ImageLabel? = nil
	if img then
		local sz = imgSize or math.floor(h * 0.8)
		local b = Instance.new("ImageLabel")
		b.BackgroundTransparency = 1
		b.Image = img
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromScale(0.5, 0.5)
		b.Size = UDim2.fromOffset(sz, sz)
		b.Parent = stage
		TweenService:Create(b, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 6, Size = UDim2.fromOffset(sz + 10, sz + 10) }):Play()
		big = b
	end
	return stage, big
end
-- franja de sección como "Común 0/3" del Índice
local function sectionStrip(parent: Instance, text: string, col: Color3, right: string?, order: number?): Frame
	local f = Instance.new("Frame")
	f.LayoutOrder = order or 0
	f.Size = UDim2.new(1, -8, 0, 28)
	f.BackgroundColor3 = col
	corner(f, 8)
	f.Parent = parent
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 110, 150))
	g.Rotation = 0
	g.Parent = f
	local l = label(f, text, 16, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	l.Position = UDim2.fromOffset(10, 0)
	l.Size = UDim2.new(1, -20, 1, 0)
	local ls = Instance.new("UIStroke")
	ls.Color = col:Lerp(Color3.new(0, 0, 0), 0.6)
	ls.Thickness = 1.5
	ls.Parent = l
	if right then
		local r = label(f, right, 14, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		r.AnchorPoint = Vector2.new(1, 0)
		r.Position = UDim2.new(1, -10, 0, 0)
		r.Size = UDim2.new(0.5, 0, 1, 0)
		r.TextXAlignment = Enum.TextXAlignment.Right
	end
	return f
end
-- caja de datos en filas (nombre a la izquierda, valor a la derecha)
local function dataRows(parent: Instance, y: number, rows: { { string } }): Frame
	local box = Instance.new("Frame")
	box.Position = UDim2.fromOffset(16, y)
	box.Size = UDim2.new(1, -32, 0, 10 + #rows * 26)
	box.BackgroundColor3 = DEEP
	corner(box, 12)
	box.Parent = parent
	for k, row in rows do
		local ry = 6 + (k - 1) * 26
		local a = label(box, row[1], 13, MUTED, Enum.Font.GothamBold)
		a.Position = UDim2.fromOffset(12, ry)
		a.Size = UDim2.new(0.45, -12, 0, 22)
		a.TextWrapped = false
		local v = label(box, row[2], 14, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		v.Position = UDim2.new(0.45, 0, 0, ry)
		v.Size = UDim2.new(0.55, -12, 0, 22)
		v.TextXAlignment = Enum.TextXAlignment.Right
		v.TextWrapped = false
		v.TextTruncate = Enum.TextTruncate.AtEnd
	end
	return box
end
local function titlePill(parent: Instance, text: string, col: Color3): TextLabel
	local l = label(parent, text, 12, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	l.BackgroundTransparency = 0
	l.BackgroundColor3 = col
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, 20)
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextWrapped = false
	corner(l, 10)
	local pd = Instance.new("UIPadding")
	pd.PaddingLeft = UDim.new(0, 9)
	pd.PaddingRight = UDim.new(0, 9)
	pd.Parent = l
	return l
end
local function pillRow(parent: Instance, y: number): Frame
	local r = Instance.new("Frame")
	r.BackgroundTransparency = 1
	r.Position = UDim2.fromOffset(16, y)
	r.Size = UDim2.new(1, -32, 0, 20)
	r.Parent = parent
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.Padding = UDim.new(0, 6)
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	l.Parent = r
	return r
end
-- tarjeta seleccionable (borde blanco cuando está elegida)
local function pickCard(parent: Instance, col: Color3, sel: boolean, order: number): TextButton
	local c = Instance.new("TextButton")
	c.Text = ""
	c.AutoButtonColor = false
	c:SetAttribute("Polished", true)
	c.LayoutOrder = order
	c.BackgroundColor3 = if sel then col:Lerp(BG2, 0.65) else BG2
	corner(c, 14)
	local cs = Instance.new("UIStroke")
	cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cs.Color = if sel then Color3.new(1, 1, 1) else col
	cs.Thickness = if sel then 3 else 1.6
	cs.Transparency = if sel then 0 else 0.3
	cs.Parent = c
	c.MouseEnter:Connect(function()
		if not sel then cs.Transparency = 0 end
	end)
	c.MouseLeave:Connect(function()
		if not sel then cs.Transparency = 0.3 end
	end)
	c.Parent = parent
	return c
end
local function gridIn(parent: Instance, cell: Vector2, order: number, rows: number): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.LayoutOrder = order
	holder.Size = UDim2.new(1, -8, 0, rows * (cell.Y + 10))
	holder.Parent = parent
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(cell.X, cell.Y)
	g.CellPadding = UDim2.fromOffset(10, 10)
	g.SortOrder = Enum.SortOrder.LayoutOrder
	g.Parent = holder
	return holder
end
local function mainButton(parent: Instance, text: string, col: Color3, enabled: boolean, y: number?): TextButton
	local b = button(parent, text, if enabled then col else Color3.fromRGB(55, 48, 90), if enabled then Color3.new(1, 1, 1) else MUTED)
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, 0, 1, -(y or 14))
	b.Size = UDim2.new(1, -32, 0, 54)
	b.TextSize = 19
	b.TextWrapped = true
	local ts = Instance.new("UIStroke")
	ts.Color = Color3.new(0, 0, 0)
	ts.Transparency = if enabled then 0.6 else 1
	ts.Thickness = 1.5
	ts.Parent = b
	return b
end

local hudGui: Instance? = nil
local function anyPanelOpen(): boolean
	if openName ~= nil then return true end
	hudGui = hudGui or pg:FindFirstChild("Hud")
	if hudGui then
		for _, c in (hudGui :: Instance):GetChildren() do
			if c:IsA("Frame") and c.Visible and c.Name:match("Panel$") then return true end
		end
	end
	local g = pg:FindFirstChild("Gacha")
	if g then
		for _, c in g:GetChildren() do
			if c:IsA("GuiObject") and c.Visible then return true end
		end
	end
	return false
end
local function rerender()
	if openName then
		local p = panels[openName]
		if p and p.render then p.render() end
	end
end

local function openPanel(name: string)
	local wasOpen = openName == name
	local hudClose = pg:FindFirstChild("HudCloseAll") :: BindableEvent?
	if hudClose then hudClose:Fire() end
	for n, p in panels do
		p.frame.Visible = (n == name) and not wasOpen
	end
	openName = if wasOpen then nil else name
	rerender()
	-- la animación de abrir (rebote + desenfoque) la hace UiStyle para todos los paneles
end
local function closeAll()
	for _, p in panels do
		p.frame.Visible = false
	end
	openName = nil
end
do
	local e = Instance.new("BindableEvent")
	e.Name = "ExtrasClose"
	e.Event:Connect(closeAll)
	e.Parent = pg
	local o = Instance.new("BindableEvent")
	o.Name = "ExtrasOpen"
	o.Event:Connect(function(name: string)
		openPanel(name)
	end)
	o.Parent = pg
end

-- botones del menú (UiStyle los acomoda y les pone ícono)
local function railButton(text: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = "Rail_" .. text
	b.AnchorPoint = Vector2.new(0, 0.5)
	b.Position = UDim2.new(0, 20, 0.5, 0)
	b.Size = UDim2.fromOffset(150, 44)
	b.BackgroundColor3 = Color3.fromRGB(30, 26, 58)
	b.TextColor3 = TEXT
	b.Font = Enum.Font.GothamBold
	b.TextSize = 16
	b.Text = text
	corner(b, 10)
	b.Parent = gui
	return b
end
local function dot(b: GuiObject): TextLabel
	local d = Instance.new("TextLabel")
	d.Name = "Dot"
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.new(1, -4, 0, 4)
	d.Size = UDim2.fromOffset(22, 22)
	d.BackgroundColor3 = RED
	d.TextColor3 = Color3.new(1, 1, 1)
	d.Font = Enum.Font.FredokaOne
	d.TextSize = 14
	d.Text = "!"
	d.ZIndex = 5
	d.Visible = false
	corner(d, 11)
	stroke(d, Color3.new(1, 1, 1), 2)
	d.Parent = b
	return d
end

-- ===================================================================
-- SOCIAL: jugadores del servidor, visitar su corral, me gusta e intercambiar
-- ===================================================================
local social = makePanel("social", "Astronautas", BLUE)
local thumbs: { [string]: string } = {}
local function headshot(img: ImageLabel, uid: number, big: boolean)
	local k = uid .. (if big then "b" else "s")
	if thumbs[k] then
		img.Image = thumbs[k]
		return
	end
	task.spawn(function()
		local ok, url = pcall(Players.GetUserThumbnailAsync, Players, uid, Enum.ThumbnailType.HeadShot, if big then Enum.ThumbnailSize.Size180x180 else Enum.ThumbnailSize.Size100x100)
		if ok then
			thumbs[k] = url
			img.Image = url
		end
	end)
end
local function companionsOf(pl: Player): number
	local c = (pl:GetAttribute("Companions") :: string?) or ""
	local n = 0
	for _ in c:gmatch("[^;]+") do n += 1 end
	return n
end
social.render = function()
	local cv = canvasOf(social)
	local others = {}
	for _, pl in Players:GetPlayers() do
		if pl ~= player then table.insert(others, pl) end
	end
	table.sort(others, function(x, y) return x.DisplayName < y.DisplayName end)
	social.sub.Text = "Tu credencial y la tripulación de este servidor"
	-- ojo de buey con la cara del jugador
	local function porthole(parent: Instance, uid: number, size: number, x: number, y: number, big: boolean)
		local bg = Instance.new("Frame")
		bg.BackgroundColor3 = Color3.fromRGB(30, 40, 90)
		bg.Position = UDim2.fromOffset(x + size * 0.12, y + size * 0.12)
		bg.Size = UDim2.fromOffset(size * 0.76, size * 0.76)
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = bg
		bg.Parent = parent
		local face = Instance.new("ImageLabel")
		face.BackgroundTransparency = 1
		face.Size = UDim2.fromScale(1, 1)
		c:Clone().Parent = face
		face.Parent = bg
		headshot(face, uid, big)
		local ring = Instance.new("ImageLabel")
		ring.BackgroundTransparency = 1
		ring.Image = UiArt.porthole
		ring.ImageColor3 = Color3.fromRGB(200, 220, 255)
		ring.Position = UDim2.fromOffset(x, y)
		ring.Size = UDim2.fromOffset(size, size)
		ring.Parent = parent
	end
	local function statLine(parent: Instance, x: number, y: number, img: string, text: string, col: Color3)
		icon(parent, img, 34, x, y)
		local t = Kit.text(parent, text, 22, col, 2)
		t.Position = UDim2.fromOffset(x + 40, y + 2)
		t.Size = UDim2.fromOffset(80, 30)
		t.TextXAlignment = Enum.TextXAlignment.Left
	end
	-- mi credencial grande
	local card = Kit.bevel(cv, Color3.fromRGB(120, 190, 255))
	card.Position = UDim2.fromOffset(0, 6)
	card.Size = UDim2.fromOffset(300, 474)
	local top = Instance.new("Frame")
	top.BackgroundColor3 = Color3.fromRGB(40, 110, 220)
	top.Position = UDim2.fromOffset(10, 10)
	top.Size = UDim2.new(1, -20, 0, 46)
	local tc = Instance.new("UICorner")
	tc.CornerRadius = UDim.new(0, 12)
	tc.Parent = top
	top.Parent = card
	Kit.stripes(top, 0.85, 26)
	local tt = Kit.text(top, "CREDENCIAL ESPACIAL", 18, Color3.new(1, 1, 1), 2)
	tt.Size = UDim2.fromScale(1, 1)
	porthole(card, player.UserId, 170, 65, 66, true)
	local nm = Kit.text(card, player.DisplayName, 26, Color3.new(1, 1, 1), 3)
	nm.Position = UDim2.fromOffset(10, 244)
	nm.Size = UDim2.new(1, -20, 0, 30)
	nm.TextScaled = true
	local ntc = Instance.new("UITextSizeConstraint")
	ntc.MaxTextSize = 26
	ntc.Parent = nm
	local un = Kit.text(card, "@" .. player.Name, 14, Color3.fromRGB(225, 240, 255), 1.5)
	un.Position = UDim2.fromOffset(10, 274)
	un.Size = UDim2.new(1, -20, 0, 18)
	local sbox = Kit.bevel(card, Color3.fromRGB(50, 90, 170), true)
	sbox.Position = UDim2.fromOffset(16, 300)
	sbox.Size = UDim2.new(1, -32, 0, 82)
	statLine(sbox, 10, 8, UiArt.spark, "❤ " .. ((player:GetAttribute("Likes") :: number?) or 0), Color3.fromRGB(255, 170, 210))
	statLine(sbox, 138, 8, UiArt.rebirth, tostring((player:GetAttribute("Rebirths") :: number?) or 0), Color3.fromRGB(220, 190, 255))
	local cmp = Kit.text(sbox, "Compañeros: " .. companionsOf(player), 14, Color3.fromRGB(220, 235, 255), 1.5)
	cmp.Position = UDim2.fromOffset(0, 48)
	cmp.Size = UDim2.new(1, 0, 0, 20)
	local home = Kit.button(card, "Ir a mi corral", Color3.fromRGB(60, 200, 110), 20)
	home.Position = UDim2.fromOffset(20, 396)
	home.Size = UDim2.new(1, -40, 0, 58)
	home.Activated:Connect(function()
		act({ a = "tp", where = "home" })
		closeAll()
	end)
	-- tripulación
	local rb = Kit.ribbon(cv, "TRIPULACIÓN  ·  " .. #others, Color3.fromRGB(60, 140, 240), 330, 48)
	rb.Position = UDim2.fromOffset(418, 0)
	local list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(318, 56)
	list.Size = UDim2.fromOffset(540, 424)
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = cv
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(260, 132)
	gl.CellPadding = UDim2.fromOffset(12, 12)
	gl.Parent = list
	local pd = Instance.new("UIPadding")
	pd.PaddingTop = UDim.new(0, 4)
	pd.PaddingLeft = UDim.new(0, 2)
	pd.Parent = list
	if #others == 0 then
		local empty = Instance.new("Frame")
		empty.BackgroundTransparency = 1
		empty.Position = UDim2.fromOffset(318, 70)
		empty.Size = UDim2.fromOffset(540, 400)
		empty.Parent = cv
		local art = icon(empty, UiArt.social, 170, 185, 10)
		bob(art, -10, 1.5)
		local t1 = Kit.text(empty, "¡Estás solo en esta estación!", 24, Color3.new(1, 1, 1), 2.5)
		t1.Position = UDim2.fromOffset(0, 196)
		t1.Size = UDim2.new(1, 0, 0, 30)
		local t2 = Kit.text(empty, "Invita a tus amigos para visitar corrales,\ndarse me gusta e intercambiar mascotas.", 17, Color3.fromRGB(200, 215, 255), 1.5)
		t2.Position = UDim2.fromOffset(0, 234)
		t2.Size = UDim2.new(1, 0, 0, 50)
		return
	end
	for i, pl in others do
		local c = Kit.bevel(list, Color3.fromRGB(90, 160, 245), true)
		c.LayoutOrder = i
		porthole(c, pl.UserId, 92, 6, 6, false)
		local n2 = Kit.text(c, pl.DisplayName, 18, Color3.new(1, 1, 1), 2)
		n2.Position = UDim2.fromOffset(102, 10)
		n2.Size = UDim2.fromOffset(150, 22)
		n2.TextXAlignment = Enum.TextXAlignment.Left
		n2.TextTruncate = Enum.TextTruncate.AtEnd
		local lk = Kit.text(c, "❤ " .. ((pl:GetAttribute("Likes") :: number?) or 0) .. "   ★ " .. ((pl:GetAttribute("Rebirths") :: number?) or 0), 15, Color3.fromRGB(255, 200, 225), 1.5)
		lk.Position = UDim2.fromOffset(102, 34)
		lk.Size = UDim2.fromOffset(150, 18)
		lk.TextXAlignment = Enum.TextXAlignment.Left
		local function iconBtn(x: number, w: number, col: Color3, text: string, fn: () -> ())
			local bt = Kit.button(c, text, col, 15)
			bt.Position = UDim2.fromOffset(x, 70)
			bt.Size = UDim2.fromOffset(w, 48)
			bt.Activated:Connect(fn)
			return bt
		end
		iconBtn(100, 74, Color3.fromRGB(30, 190, 210), "Visitar", function()
			act({ a = "tp", where = "visit", uid = pl.UserId })
			closeAll()
		end)
		local lb
		lb = iconBtn(176, 34, Color3.fromRGB(255, 100, 160), "❤", function()
			act({ a = "like", uid = pl.UserId })
			lb.Rotation = -10
			TweenService:Create(lb, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		end)
		iconBtn(212, 42, Color3.fromRGB(255, 180, 40), "⇄", function()
			act({ a = "tradeReq", uid = pl.UserId })
		end)
	end
end
local socialBtn = railButton("Social")
socialBtn.Activated:Connect(function() openPanel("social") end)
Players.PlayerAdded:Connect(function() if openName == "social" then rerender() end end)
Players.PlayerRemoving:Connect(function() if openName == "social" then task.defer(rerender) end end)

-- ===================================================================
-- PASES y CÓDIGOS
-- ===================================================================
-- ===================================================================
-- TIENDA ESTELAR (Robux): destacado, pases, monedas, Huevo Supernova, extras y códigos
-- Reglas de Roblox: precios y probabilidades a la vista, sin ofertas falsas ni relojes inventados,
-- y el huevo al azar solo se muestra donde las compras al azar están permitidas (PolicyService).
-- ===================================================================
local PolicyService = game:GetService("PolicyService")
local IS_STUDIO = RunService:IsStudio()
local novaAllowed = false
task.spawn(function()
	local ok, info = pcall(function()
		return PolicyService:GetPolicyInfoForPlayerAsync(player)
	end)
	novaAllowed = ok and info ~= nil and not (info :: any).ArePaidRandomItemsRestricted
end)
local priceCache: { [string]: number } = {}
local function robuxOf(key: string): number
	local d = Eco.PRODUCTS[key]
	if not d then return 0 end
	if d.productId > 0 then
		if priceCache[key] == nil then
			priceCache[key] = d.robux
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfo(d.productId, Enum.InfoType.Product)
				end)
				if ok and info and (info :: any).PriceInRobux then
					priceCache[key] = (info :: any).PriceInRobux
				end
			end)
		end
		return priceCache[key]
	end
	return d.robux
end
local function buyProduct(key: string, id: string?)
	local d = Eco.PRODUCTS[key]
	if not d then return end
	if d.productId > 0 then
		if key == "hatch" and id then act({ a = "hatchTarget", id = id }) end
		MarketplaceService:PromptProductPurchase(player, d.productId)
	elseif IS_STUDIO then
		act({ a = "devBuy", k = key, id = id })
		toast("Compra de prueba en Studio (no se cobra nada)", BLUE)
	else
		toast("Esto llega muy pronto a la tienda", MUTED)
	end
end
local passPrice: { [string]: number } = {}
local function passRobux(ps: any): number
	if ps.passId > 0 then
		if passPrice[ps.id] == nil then
			passPrice[ps.id] = ps.robux or 0
			task.spawn(function()
				local ok, info = pcall(function()
					return MarketplaceService:GetProductInfo(ps.passId, Enum.InfoType.GamePass)
				end)
				if ok and info and (info :: any).PriceInRobux then
					passPrice[ps.id] = (info :: any).PriceInRobux
				end
			end)
		end
		return passPrice[ps.id]
	end
	return ps.robux or 0
end
local function buyPass(ps: any)
	if ps.passId > 0 then
		MarketplaceService:PromptGamePassPurchase(player, ps.passId)
	elseif IS_STUDIO then
		act({ a = "devPass", id = ps.id })
		toast("Pase de prueba en Studio (no se cobra nada)", BLUE)
	else
		toast("Este pase llega muy pronto", MUTED)
	end
end
do
	local e = Instance.new("BindableEvent")
	e.Name = "ShopBuy"
	e.Event:Connect(function(key: string, id: string?)
		buyProduct(key, id)
	end)
	e.Parent = pg
end

local shop = makePanel("passes", "Tienda Estelar", Color3.fromRGB(255, 170, 40), 900, 600)
local shopTab = "top"
local codeBox: TextBox? = nil
local PASS_ART: { [string]: { img: string, col: Color3, big: string } } = {
	luck = { img = UiArt.dice, col = Color3.fromRGB(70, 200, 110), big = "x2" },
	money = { img = UiArt.coins, col = Color3.fromRGB(245, 175, 40), big = "x2" },
	equip = { img = UiArt.paw, col = Color3.fromRGB(70, 150, 245), big = "+2" },
	fast = { img = UiArt.bolt, col = Color3.fromRGB(240, 120, 40), big = "x2" },
	bag = { img = UiArt.bag, col = Color3.fromRGB(200, 90, 220), big = "+30" },
	vip = { img = UiArt.crown, col = Color3.fromRGB(255, 190, 40), big = "VIP" },
}
local TABS = {
	{ "top", "Destacado" }, { "passes", "Pases" }, { "coins", "Monedas" },
	{ "nova", "Supernova" }, { "extra", "Extras" }, { "codes", "Códigos" },
}
local GOLDC = Color3.fromRGB(255, 185, 50)
local GREENC = Color3.fromRGB(60, 200, 110)

local function priceButton(parent: Instance, key: string, x: number, y: number, w: number, h: number, label: string?): ImageButton
	local b, _ = Kit.button(parent, (label or "") .. "R$ " .. robuxOf(key), GREENC, if h >= 56 then 22 else 18)
	b.Position = UDim2.fromOffset(x, y)
	b.Size = UDim2.fromOffset(w, h)
	Kit.shine(b, 1.2)
	b.Activated:Connect(function()
		buyProduct(key)
	end)
	return b
end
local function card(parent: Instance, col: Color3, x: number, y: number, w: number, h: number): ImageLabel
	local c = Kit.bevel(parent, col)
	c.Position = UDim2.fromOffset(x, y)
	c.Size = UDim2.fromOffset(w, h)
	return c
end
local function txt(parent: Instance, t: string, size: number, x: number, y: number, w: number, h: number, col: Color3?, align: Enum.TextXAlignment?): TextLabel
	local l = Kit.text(parent, t, size, col or Color3.new(1, 1, 1), if size >= 20 then 2.5 else 1.6)
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.TextWrapped = true
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	return l
end
local function raysImg(parent: Instance, col: Color3, size: number, x: number, y: number)
	local r = Instance.new("ImageLabel")
	r.BackgroundTransparency = 1
	r.Image = UiArt.rays
	r.ImageColor3 = col
	r.ImageTransparency = 0.78
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromOffset(x, y)
	r.Size = UDim2.fromOffset(size, size)
	r.Parent = parent
	TweenService:Create(r, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
end

local renderTab: { [string]: (Frame) -> () } = {}

renderTab.top = function(area)
	local bought = state and state.bought and (state.bought.starter or 0) > 0
	local prem = state and state.season and state.season.prem
	local passes = (state and state.passes) or {}
	local function goTab(t: string)
		shopTab = t
		shop.render()
	end
	-- tarjeta chica de abajo
	local function promo(x: number, col: Color3, img: string, title: string, sub: string, btnText: string, onClick: () -> (), burstText: string?)
		local c = card(area, col, x, 292, 224, 196)
		raysImg(c, Color3.fromRGB(255, 245, 210), 150, 112, 58)
		local im = icon(c, img, 92, 66, 8)
		Kit.sway(im, 7, 1.1 + x / 900)
		txt(c, title, 19, 6, 98, 212, 24)
		txt(c, sub, 12, 10, 122, 204, 30, Color3.fromRGB(255, 248, 230))
		local bt = Kit.button(c, btnText, Color3.fromRGB(60, 200, 110), 17)
		bt.Position = UDim2.fromOffset(22, 148)
		bt.Size = UDim2.fromOffset(180, 44)
		Kit.shine(bt, 1.4 + x / 500)
		bt.Activated:Connect(onClick)
		if burstText then
			local bu = Kit.burst(area, burstText, Color3.fromRGB(255, 70, 110), 58)
			bu.Position = UDim2.fromOffset(x + 172, 278)
			Kit.sway(bu, 10, 0.55)
		end
	end
	if not bought then
		-- héroe: Pack de Inicio
		local c = card(area, Color3.fromRGB(255, 150, 60), 0, 14, 694, 262)
		Kit.stripes(c, 0.88, 44)
		local rb = Kit.ribbon(area, "PACK DE INICIO", Color3.fromRGB(235, 70, 90), 300, 50)
		rb.Position = UDim2.fromOffset(20, -6)
		local st = Kit.stage(c, Color3.fromRGB(240, 170, 60))
		st.Position = UDim2.fromOffset(16, 40)
		st.Size = UDim2.fromOffset(210, 206)
		local pv = petView(st, "Epic_3", 190)
		pv.Position = UDim2.fromOffset(10, 8)
		local nb = Kit.burst(c, "DORADA", Color3.fromRGB(255, 200, 40), 78)
		nb.Position = UDim2.fromOffset(166, 26)
		Kit.sway(nb, 10, 0.6)
		local cps = (state and state.cps) or 0
		local items = {
			{ UiArt.paw, "Eclipantera Dorada", "Mascota Épica mutada" },
			{ UiArt.coins, "★ " .. Eco.format(25000 + cps * 600), "Monedas" },
			{ UiArt.potionMoney, "3 + 3 pociones", "Dinero y suerte" },
			{ UiArt.wheel, "3 giros", "Ruleta estelar" },
		}
		for i, it in items do
			local col = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			local bx = Kit.bevel(c, Color3.fromRGB(110, 60, 30), true)
			bx.ImageTransparency = 0.35
			bx.Position = UDim2.fromOffset(240 + col * 222, 40 + row * 74)
			bx.Size = UDim2.fromOffset(214, 66)
			icon(bx, it[1], 54, 6, 6)
			txt(bx, it[2], 17, 62, 8, 146, 24, Color3.fromRGB(255, 240, 180), Enum.TextXAlignment.Left)
			txt(bx, it[3], 12, 62, 34, 146, 18, Color3.fromRGB(255, 225, 200), Enum.TextXAlignment.Left)
		end
		txt(c, "Solo se puede comprar una vez", 14, 240, 196, 220, 40, Color3.fromRGB(255, 240, 220), Enum.TextXAlignment.Left)
		priceButton(c, "starter", 470, 190, 200, 58)
	elseif not prem then
		-- héroe: Pase Estelar Premium con su premio final
		local c = card(area, Color3.fromRGB(110, 80, 240), 0, 14, 694, 262)
		Kit.stripes(c, 0.88, 44)
		local rb = Kit.ribbon(area, "PASE ESTELAR PREMIUM", Color3.fromRGB(240, 160, 30), 340, 50)
		rb.Position = UDim2.fromOffset(20, -6)
		local st = Kit.stage(c, Color3.fromRGB(150, 90, 255))
		st.Position = UDim2.fromOffset(16, 40)
		st.Size = UDim2.fromOffset(210, 206)
		local ring = Instance.new("UIStroke")
		ring.Thickness = 4
		ring.Color = Color3.new(1, 1, 1)
		ring.Parent = st
		Kit.rainbow(ring, 3)
		local pv = petView(st, "Cosmic", 190)
		pv.Position = UDim2.fromOffset(10, 8)
		local nb = Kit.burst(c, "NV 30", Color3.fromRGB(255, 70, 110), 78)
		nb.Position = UDim2.fromOffset(166, 26)
		Kit.sway(nb, 10, 0.6)
		local items = {
			{ "Legendary_3", "Solicornio Dorado", "Nivel 10" },
			{ "Mythic_2", "Grifostral Neón", "Nivel 20" },
			{ "Cosmic", "Galaxifénix Cósmico", "Nivel 30" },
		}
		for i, it in items do
			local bx = Kit.bevel(c, Color3.fromRGB(60, 40, 140), true)
			bx.ImageTransparency = 0.25
			bx.Position = UDim2.fromOffset(240, 36 + (i - 1) * 54)
			bx.Size = UDim2.fromOffset(436, 50)
			local pv2 = petView(bx, it[1], 48)
			pv2.Position = UDim2.fromOffset(6, 1)
			txt(bx, it[2], 17, 60, 4, 260, 24, Color3.fromRGB(255, 240, 180), Enum.TextXAlignment.Left)
			txt(bx, it[3], 12, 60, 26, 200, 18, Color3.fromRGB(220, 210, 255), Enum.TextXAlignment.Left)
		end
		txt(c, "+ todos los premios dorados de los 30 niveles", 13, 240, 200, 220, 44, Color3.fromRGB(255, 240, 220), Enum.TextXAlignment.Left)
		priceButton(c, "season", 470, 196, 200, 54)
	else
		-- héroe: Huevo Supernova (o monedas donde no se permite lo aleatorio)
		local c = card(area, Color3.fromRGB(230, 80, 180), 0, 14, 694, 262)
		Kit.stripes(c, 0.88, 44)
		local rb = Kit.ribbon(area, if novaAllowed then "HUEVO SUPERNOVA" else "BÓVEDA DE MONEDAS", Color3.fromRGB(120, 80, 240), 320, 50)
		rb.Position = UDim2.fromOffset(20, -6)
		local st = Kit.stage(c, Color3.fromRGB(220, 90, 210))
		st.Position = UDim2.fromOffset(16, 40)
		st.Size = UDim2.fromOffset(210, 206)
		local eg = icon(st, if novaAllowed then UiArt.eggMythic else UiArt.coins, 160, 25, 23)
		Kit.sway(eg, 7, 1.1)
		if novaAllowed then
			for i, o in Eco.NOVA_ODDS do
				local r = Rarities.byId[o.r]
				local row = Kit.bevel(c, r.color:Lerp(Color3.new(0, 0, 0), 0.25), true)
				row.Position = UDim2.fromOffset(240, 30 + (i - 1) * 32)
				row.Size = UDim2.fromOffset(436, 30)
				txt(row, r.name, 15, 12, 2, 200, 22, Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
				local pct = math.floor(o.chance * 1000 + 0.5) / 10
				txt(row, (if pct % 1 == 0 then string.format("%d", pct) else string.format("%.1f", pct)) .. "%", 15, 300, 2, 120, 22, Color3.fromRGB(255, 240, 160), Enum.TextXAlignment.Right)
			end
			priceButton(c, "nova1", 240, 196, 210, 54, "x1  ")
			priceButton(c, "nova3", 466, 196, 210, 54, "x3  ")
		else
			local cps = (state and state.cps) or 0
			txt(c, "★ " .. Eco.format(Eco.coinPack("coins_l", cps)), 40, 240, 60, 436, 60, Color3.fromRGB(255, 235, 120))
			txt(c, "Lo que tu corral produce en 4 horas", 15, 240, 124, 436, 30)
			priceButton(c, "coins_l", 340, 190, 240, 58)
		end
	end
	-- fila de abajo: siempre 3 tarjetas grandes
	local cards = {}
	if bought and prem then
		-- ya tiene ambos: muestra el pase igual para ir a reclamar
		table.insert(cards, { Color3.fromRGB(110, 80, 240), UiArt.pass, "Pase Estelar", "Reclama tus premios", "VER PASE", function() openPanel("season") end, nil })
	elseif bought then
		table.insert(cards, { Color3.fromRGB(240, 150, 40), UiArt.coins, "Monedas", "Paquetes que crecen contigo", "VER", function() goTab("coins") end, nil })
	else
		table.insert(cards, { Color3.fromRGB(110, 80, 240), UiArt.pass, "Pase Estelar", "Galaxifénix en el nivel 30", "VER PASE", function() openPanel("season") end, "30" })
	end
	if novaAllowed and not (bought and prem) then
		table.insert(cards, { Color3.fromRGB(230, 80, 180), UiArt.eggMythic, "Huevo Supernova", "Siempre Épica o mejor", "VER HUEVO", function() goTab("nova") end, "ÉPICA+" })
	else
		table.insert(cards, { Color3.fromRGB(240, 130, 40), UiArt.bolt, "Nacer ya", "Tus huevos nacen al instante", "VER", function() goTab("extra") end, "" })
	end
	if not passes.vip then
		table.insert(cards, { Color3.fromRGB(240, 170, 30), UiArt.crown, "VIP Estelar", "+25% monedas y giro diario", "VER", function() goTab("passes") end, "VIP" })
	elseif not passes.luck then
		table.insert(cards, { Color3.fromRGB(60, 190, 110), UiArt.dice, "Suerte x2", "Meteoritos más raros", "VER", function() goTab("passes") end, "x2" })
	else
		table.insert(cards, { Color3.fromRGB(70, 190, 120), UiArt.potionMoney, "Pociones", "3 de dinero + 3 de suerte", "VER", function() goTab("extra") end, nil })
	end
	for i, cd in cards do
		promo((i - 1) * 235, cd[1], cd[2], cd[3], cd[4], cd[5], cd[6], nil)
	end
end

renderTab.passes = function(area)
	for i, ps in Eco.PASSES do
		local art = PASS_ART[ps.id] or PASS_ART.luck
		local owned = state and state.passes and state.passes[ps.id]
		local col = (i - 1) % 3
		local row = math.floor((i - 1) / 3)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(col * 234, 10 + row * 244)
		holder.Size = UDim2.fromOffset(224, 234)
		holder.Parent = area
		local c = Kit.bevel(holder, art.col)
		c.Position = UDim2.fromOffset(0, 18)
		c.Size = UDim2.fromOffset(224, 216)
		Kit.stripes(c, 0.9, 30)
		local glow = Instance.new("ImageLabel")
		glow.BackgroundTransparency = 1
		glow.Image = UiArt.glow
		glow.ImageTransparency = 0.3
		glow.Position = UDim2.fromOffset(-6, -14)
		glow.Size = UDim2.fromOffset(120, 120)
		glow.Parent = holder
		local im = icon(holder, art.img, 96, 6, -6)
		Kit.sway(im, 6, 1.1 + i * 0.13)
		local big = Kit.text(c, art.big, 40, Color3.new(1, 1, 1), 3.5)
		big.Position = UDim2.fromOffset(106, 8)
		big.Size = UDim2.fromOffset(110, 50)
		txt(c, ps.name, 18, 10, 82, 204, 24)
		txt(c, ps.desc, 13, 12, 106, 200, 44, Color3.fromRGB(255, 250, 235))
		local btn: ImageButton
		if owned then
			btn = Kit.button(c, "TUYO", Color3.fromRGB(70, 150, 95), 18)
		else
			btn = Kit.button(c, "R$ " .. passRobux(ps), GREENC, 20)
			Kit.shine(btn, 1.6)
		end
		btn.Position = UDim2.fromOffset(14, 152)
		btn.Size = UDim2.new(1, -28, 0, 52)
		btn.Activated:Connect(function()
			if not owned then buyPass(ps) end
		end)
		if owned then
			local bd = Kit.badge(holder, true, 40)
			bd.Position = UDim2.fromOffset(186, 4)
		end
	end
end

renderTab.coins = function(area)
	local cps = (state and state.cps) or 0
	local keys = { "coins_s", "coins_m", "coins_l" }
	local best, bestV = "", -1
	for _, k in keys do
		local v = Eco.coinPack(k, cps) / math.max(1, robuxOf(k))
		if v > bestV then best, bestV = k, v end
	end
	local cols = { Color3.fromRGB(240, 170, 40), Color3.fromRGB(245, 140, 40), Color3.fromRGB(240, 100, 60) }
	for i, k in keys do
		local d = Eco.PRODUCTS[k]
		local x = (i - 1) * 234
		local c = card(area, cols[i], x, 30, 224, 440)
		raysImg(c, Color3.fromRGB(255, 240, 150), 240, 112, 120)
		local sz = 110 + i * 24
		local im = icon(c, UiArt.coins, sz, 112 - sz / 2, 120 - sz / 2)
		Kit.sway(im, 5, 1.3 + i * 0.2)
		txt(c, d.name, 20, 8, 226, 208, 28)
		local amt = txt(c, "★ " .. Eco.format(Eco.coinPack(k, cps)), 30, 8, 262, 208, 40, Color3.fromRGB(255, 235, 120))
		amt.TextScaled = true
		txt(c, "≈ " .. d.minutes .. " min de tu corral", 13, 8, 304, 208, 20, Color3.fromRGB(255, 240, 220))
		priceButton(c, k, 14, 362, 196, 60)
		if k == best then
			local bb = Kit.burst(area, "MEJOR VALOR", Color3.fromRGB(230, 60, 110), 92)
			bb.Position = UDim2.fromOffset(x + 150, 0)
			Kit.sway(bb, 8, 0.7)
		end
	end
end

renderTab.nova = function(area)
	if not novaAllowed then
		txt(area, "Este huevo no está disponible en tu región.", 18, 0, 200, 694, 40)
		return
	end
	local st = Kit.stage(area, Color3.fromRGB(200, 70, 200))
	st.Position = UDim2.fromOffset(0, 10)
	st.Size = UDim2.fromOffset(300, 300)
	local eg = icon(st, UiArt.eggMythic, 220, 40, 40)
	Kit.sway(eg, 7, 1.1)
	local ring = Instance.new("UIStroke")
	ring.Thickness = 5
	ring.Color = Color3.new(1, 1, 1)
	ring.Parent = st
	Kit.rainbow(ring, 3)
	local nb = Kit.burst(area, "ÉPICA+", Color3.fromRGB(255, 80, 120), 84)
	nb.Position = UDim2.fromOffset(226, -4)
	Kit.sway(nb, 10, 0.6)
	txt(area, "Huevo Supernova", 22, 0, 318, 300, 30)
	txt(area, "Nace al instante: la mascota va directo a tu mochila.", 13, 0, 350, 300, 36, Color3.fromRGB(235, 225, 255))
	-- probabilidades (siempre visibles)
	local oc = card(area, Color3.fromRGB(70, 55, 130), 316, 10, 378, 300)
	txt(oc, "PROBABILIDADES", 20, 0, 10, 378, 28)
	for i, o in Eco.NOVA_ODDS do
		local r = Rarities.byId[o.r]
		local y = 46 + (i - 1) * 46
		local row = Kit.bevel(oc, r.color:Lerp(Color3.new(0, 0, 0), 0.25), true)
		row.Position = UDim2.fromOffset(14, y)
		row.Size = UDim2.fromOffset(350, 40)
		txt(row, r.name, 17, 14, 4, 200, 28, Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
		local pct = math.floor(o.chance * 1000 + 0.5) / 10
		txt(row, (if pct % 1 == 0 then string.format("%d", pct) else string.format("%.1f", pct)) .. "%", 18, 220, 4, 116, 28, Color3.fromRGB(255, 240, 160), Enum.TextXAlignment.Right)
	end
	txt(oc, string.format("Además, %d%% de salir mutada (Dorada o mejor)", math.floor(Eco.NOVA_MUT * 100)), 12, 10, 278, 358, 18, Color3.fromRGB(255, 230, 255))
	priceButton(area, "nova1", 316, 330, 182, 62, "x1  ")
	priceButton(area, "nova3", 512, 330, 182, 62, "x3  ")
	txt(area, "Sale una mascota al azar según estas probabilidades.", 12, 316, 400, 378, 20, MUTED)
end

renderTab.extra = function(area)
	local items = {
		{ key = "potions", img = UiArt.potionMoney, col = Color3.fromRGB(70, 190, 120), sub = "3 de dinero x2 + 3 de suerte x2" },
		{ key = "spins", img = UiArt.wheel, col = Color3.fromRGB(215, 60, 200), sub = "3 tiradas extra de la ruleta" },
		{ key = "hatch", img = UiArt.bolt, col = Color3.fromRGB(240, 130, 40), sub = "Un huevo de tu incubadora nace ya. También desde Mascotas." },
		{ key = "seasonLvl", img = UiArt.pass, col = Color3.fromRGB(120, 90, 255), sub = "Sube un nivel del Pase Estelar" },
	}
	for i, it in items do
		local d = Eco.PRODUCTS[it.key]
		local col = (i - 1) % 2
		local row = math.floor((i - 1) / 2)
		local c = card(area, it.col, col * 352, 10 + row * 240, 342, 228)
		raysImg(c, Color3.fromRGB(255, 255, 220), 170, 78, 88)
		local im = icon(c, it.img, 120, 18, 28)
		Kit.sway(im, 6, 1.2 + i * 0.15)
		txt(c, d.name, 20, 150, 22, 180, 28)
		txt(c, it.sub, 13, 150, 54, 180, 72, Color3.fromRGB(255, 250, 235))
		priceButton(c, it.key, 150, 150, 176, 56)
	end
end

renderTab.codes = function(area)
	local tk = Instance.new("ImageLabel")
	tk.BackgroundTransparency = 1
	tk.Image = UiArt.ticket
	tk.ImageColor3 = Color3.fromRGB(255, 205, 80)
	tk.Position = UDim2.fromOffset(66, 120)
	tk.Size = UDim2.fromOffset(560, 96)
	tk.Parent = area
	local gi = icon(tk, UiArt.gift, 64, 22, 10)
	Kit.sway(gi, 10, 0.9)
	local lab = Kit.text(tk, "CÓDIGO", 13, Color3.fromRGB(120, 70, 0), 0)
	lab.Position = UDim2.fromOffset(140, 10)
	lab.Size = UDim2.fromOffset(100, 16)
	lab.TextXAlignment = Enum.TextXAlignment.Left
	local box = Instance.new("TextBox")
	box.PlaceholderText = "Escribe un código…"
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Font = Enum.Font.FredokaOne
	box.TextSize = 22
	box.TextColor3 = Color3.fromRGB(60, 30, 0)
	box.PlaceholderColor3 = Color3.fromRGB(170, 120, 50)
	box.BackgroundColor3 = Color3.fromRGB(255, 245, 220)
	box.Position = UDim2.fromOffset(140, 28)
	box.Size = UDim2.fromOffset(250, 44)
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(0, 10)
	bc.Parent = box
	local bs = Instance.new("UIStroke")
	bs.Color = Color3.fromRGB(150, 90, 0)
	bs.Thickness = 2
	bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bs.Parent = box
	box.Parent = tk
	codeBox = box
	local go = Kit.button(tk, "Canjear", Color3.fromRGB(60, 200, 110), 20)
	go.Position = UDim2.fromOffset(404, 20)
	go.Size = UDim2.fromOffset(130, 58)
	local function send()
		if box.Text ~= "" then act({ a = "code", code = box.Text }) end
	end
	go.Activated:Connect(send)
	box.FocusLost:Connect(function(enter)
		if enter then send() end
	end)
	txt(area, "Los códigos aparecen en las novedades del juego. ¡Son gratis!", 15, 0, 236, 694, 30, MUTED)
end

shop.render = function()
	local cv = canvasOf(shop)
	shop.sub.Text = "Pases, monedas y huevos especiales"
	local want = player:GetAttribute("ShopTab")
	if type(want) == "string" then
		shopTab = want
		player:SetAttribute("ShopTab", nil)
	end
	if shopTab == "nova" and not novaAllowed then shopTab = "top" end
	local n = 0
	for _, t in TABS do
		if t[1] == "nova" and not novaAllowed then continue end
		n += 1
		local sel = shopTab == t[1]
		local b, bl = Kit.button(cv, t[2], if sel then GOLDC else Color3.fromRGB(90, 76, 150), 17)
		b.Position = UDim2.fromOffset(if sel then 6 else 0, (n - 1) * 70)
		b.Size = UDim2.fromOffset(150, 62)
		local TAB_ICON = { top = UiArt.gift, passes = UiArt.crown, coins = UiArt.coins, nova = UiArt.eggMythic, extra = UiArt.potionMoney, codes = UiArt.scroll }
		local ti = icon(b, TAB_ICON[t[1]] or UiArt.gem, 40, 8, 9)
		bl.Position = UDim2.fromOffset(46, 2)
		bl.Size = UDim2.new(1, -54, 1, -10)
		bl.TextXAlignment = Enum.TextXAlignment.Left
		b.Activated:Connect(function()
			shopTab = t[1]
			shop.render()
		end)
	end
	local area = Instance.new("Frame")
	area.Name = "ShopArea"
	area.BackgroundTransparency = 1
	area.Position = UDim2.fromOffset(166, 0)
	area.Size = UDim2.new(1, -166, 1, 0)
	area.Parent = cv
	;(renderTab[shopTab] or renderTab.top)(area)
end
local passBtn = railButton("Pases")
local passDot = dot(passBtn)
passDot.Visible = true
passDot.Text = "!"
passBtn.Activated:Connect(function()
	passDot.Visible = false
	openPanel("passes")
end)

-- ===================================================================
-- PASE ESTELAR: 30 niveles de premios (gratis arriba, premium abajo)
-- ===================================================================
local SEA_COL = Color3.fromRGB(120, 90, 255)
local sea = makePanel("season", "Pase Estelar", SEA_COL, 900, 600)
local function seasonInfo(): (any, number, number, number)
	local se = (state and state.season) or { xp = 0, f = {}, pr = {}, prem = false }
	local lvl, into, need = Eco.seasonLevel(se.xp or 0)
	return se, lvl, into, need
end
local function seasonClaimable(): number
	if not state or not state.season then return 0 end
	local se, lvl = seasonInfo()
	local n = 0
	for l = 1, lvl do
		if not se.f[tostring(l)] then n += 1 end
		if se.prem and not se.pr[tostring(l)] then n += 1 end
	end
	return n
end
local function prizeVisual(parent: Instance, prize: any, size: number): string
	local cps = (state and state.cps) or 0
	local label = ""
	if prize.pet then
		local pv = petView(parent, prize.pet.sp, size)
		pv.Position = UDim2.fromOffset(0, 0)
		local e = Rarities.species(prize.pet.sp) :: any
		label = if e then e.creature else "Mascota"
	elseif prize.egg then
		local img = (UiArt :: any)["egg" .. prize.egg] or UiArt.egg
		local im = icon(parent, img, size, 0, 0)
		if img == UiArt.egg then im.ImageColor3 = Rarities.byId[prize.egg].color end
		label = "Huevo " .. Rarities.byId[prize.egg].name
	elseif prize.potion then
		icon(parent, if prize.potion.money then UiArt.potionMoney else UiArt.potionLuck, size, 0, 0)
		local c = 0
		for _, v in prize.potion do c += v end
		label = c .. (if c > 1 then " pociones" else " poción")
	elseif prize.coins then
		icon(parent, UiArt.coins, size, 0, 0)
		label = "★ " .. Eco.format(prize.coins + cps * (prize.cpsSec or 0))
	end
	return label
end
local function timeLeftShort(sec: number): string
	if sec <= 0 then return "terminó" end
	local d = math.floor(sec / 86400)
	if d >= 1 then return d .. " días" end
	return math.floor(sec / 3600) .. " h"
end
sea.render = function()
	local cv = canvasOf(sea)
	local se, lvl, into, need = seasonInfo()
	sea.sub.Text = Eco.SEASON.name .. " · termina en " .. timeLeftShort(Eco.SEASON.ends - os.time())
	-- cabecera: nivel, barra y premium
	local top = Kit.bevel(cv, Color3.fromRGB(70, 50, 140))
	top.Size = UDim2.new(1, 0, 0, 92)
	local lb = Kit.burst(top, "NV " .. lvl, Color3.fromRGB(255, 185, 50), 96)
	lb.Position = UDim2.fromOffset(-4, -6)
	Kit.sway(lb, 6, 1.4)
	txt(top, if lvl >= Eco.SEASON.levels then "¡Pase completo!" else "Nivel " .. (lvl + 1) .. " en " .. (need - into) .. " XP", 18, 100, 8, 300, 26, Color3.new(1, 1, 1), Enum.TextXAlignment.Left)
	local track = Kit.bevel(top, Color3.fromRGB(30, 24, 60), true)
	track.Position = UDim2.fromOffset(100, 40)
	track.Size = UDim2.fromOffset(330, 34)
	local fill = Kit.bevel(track, Color3.fromRGB(120, 220, 255), true)
	fill.Size = UDim2.fromScale(if need > 0 then math.max(into / need, 0.06) else 1, 1)
	local ft = Kit.text(track, if need > 0 then into .. " / " .. need .. " XP" else "MÁX", 15, Color3.new(1, 1, 1), 2)
	ft.Size = UDim2.new(1, 0, 1, -5)
	ft.ZIndex = 3
	if se.prem then
		local pb = Kit.button(top, "★ PREMIUM ACTIVO", Color3.fromRGB(255, 185, 50), 18)
		pb.Position = UDim2.fromOffset(446, 16)
		pb.Size = UDim2.fromOffset(220, 60)
		Kit.rainbow(pb, 3)
	else
		local pb = Kit.button(top, "PREMIUM  R$ " .. robuxOf("season"), Color3.fromRGB(255, 170, 40), 18)
		pb.Position = UDim2.fromOffset(446, 16)
		pb.Size = UDim2.fromOffset(220, 60)
		Kit.shine(pb, 1)
		pb.Activated:Connect(function() buyProduct("season") end)
	end
	if lvl < Eco.SEASON.levels then
		local sb = Kit.button(top, "+1 NIVEL  R$ " .. robuxOf("seasonLvl"), Color3.fromRGB(90, 76, 150), 15)
		sb.Position = UDim2.fromOffset(676, 20)
		sb.Size = UDim2.fromOffset(170, 52)
		sb.Activated:Connect(function() buyProduct("seasonLvl") end)
	end
	-- carril de premios
	local tags = Instance.new("Frame")
	tags.BackgroundTransparency = 1
	tags.Position = UDim2.fromOffset(0, 104)
	tags.Size = UDim2.fromOffset(90, 320)
	tags.Parent = cv
	local fr = Kit.ribbon(tags, "GRATIS", Color3.fromRGB(60, 160, 240), 96, 40)
	fr.Position = UDim2.fromOffset(-6, 48)
	local prr = Kit.ribbon(tags, "PREMIUM", Color3.fromRGB(240, 160, 30), 96, 40)
	prr.Position = UDim2.fromOffset(-6, 224)
	local sf = Instance.new("ScrollingFrame")
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.Position = UDim2.fromOffset(96, 100)
	sf.Size = UDim2.new(1, -96, 0, 330)
	sf.ScrollingDirection = Enum.ScrollingDirection.X
	sf.ScrollBarThickness = 8
	sf.CanvasSize = UDim2.fromOffset(Eco.SEASON.levels * 124 + 10, 0)
	sf.Parent = cv
	for l = 1, Eco.SEASON.levels do
		local rw = Eco.SEASON_REWARDS[l]
		local x = (l - 1) * 124 + 4
		local reached = l <= lvl
		local pill = Kit.bevel(sf, if reached then Color3.fromRGB(120, 220, 255) else Color3.fromRGB(70, 62, 110), true)
		pill.Position = UDim2.fromOffset(x + 28, 148)
		pill.Size = UDim2.fromOffset(60, 34)
		local pt = Kit.text(pill, tostring(l), 18, Color3.new(1, 1, 1), 2)
		pt.Size = UDim2.new(1, 0, 1, -5)
		for _, tr in { "f", "pr" } do
			local prize = if tr == "f" then rw.free else rw.prem
			local claimed = se[tr] and se[tr][tostring(l)]
			local locked = tr == "pr" and not se.prem
			local can = reached and not claimed and not locked
			local col = if tr == "f" then Color3.fromRGB(60, 140, 230) else Color3.fromRGB(240, 165, 40)
			if not reached then col = col:Lerp(Color3.fromRGB(50, 44, 80), 0.55) end
			local holder = Instance.new("Frame")
			holder.BackgroundTransparency = 1
			holder.Position = UDim2.fromOffset(x, if tr == "f" then 6 else 190)
			holder.Size = UDim2.fromOffset(116, 136)
			holder.Parent = sf
			if can or (prize.big and not claimed) then
				local r = Instance.new("ImageLabel")
				r.BackgroundTransparency = 1
				r.Image = UiArt.rays
				r.ImageColor3 = if prize.big then Color3.fromRGB(255, 220, 120) else Color3.new(1, 1, 1)
				r.ImageTransparency = 0.4
				r.AnchorPoint = Vector2.new(0.5, 0.5)
				r.Position = UDim2.fromScale(0.5, 0.42)
				r.Size = UDim2.fromOffset(170, 170)
				r.Parent = holder
				TweenService:Create(r, TweenInfo.new(10, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
			end
			local btn = Instance.new("ImageButton")
			btn.BackgroundTransparency = 1
			btn.Image = UiArt.bevel
			btn.ImageColor3 = col
			btn.ScaleType = Enum.ScaleType.Slice
			btn.SliceCenter = Rect.new(32, 32, 96, 84)
			btn.SliceScale = 0.45
			btn.Size = UDim2.fromScale(1, 1)
			btn:SetAttribute("Polished", true)
			btn.Parent = holder
			if prize.big then
				local st = Instance.new("UIStroke")
				st.Thickness = 3
				st.Color = Color3.new(1, 1, 1)
				st.Parent = btn
				local cr = Instance.new("UICorner")
				cr.CornerRadius = UDim.new(0, 16)
				cr.Parent = btn
				Kit.rainbow(st, 3)
			end
			local pic = Instance.new("Frame")
			pic.BackgroundTransparency = 1
			pic.Position = UDim2.fromOffset(18, 10)
			pic.Size = UDim2.fromOffset(80, 80)
			pic.Parent = btn
			local label = prizeVisual(pic, prize, 80)
			local lt = Kit.text(btn, label, 13, Color3.new(1, 1, 1), 1.6)
			lt.Position = UDim2.fromOffset(6, 92)
			lt.Size = UDim2.fromOffset(104, 32)
			lt.TextWrapped = true
			if claimed then
				btn.ImageTransparency = 0.45
				local bd = Kit.badge(holder, true, 38)
				bd.Position = UDim2.fromOffset(78, -6)
			elseif locked then
				local lk = Kit.bevel(holder, Color3.fromRGB(40, 32, 70), true)
				lk.Position = UDim2.fromOffset(78, -6)
				lk.Size = UDim2.fromOffset(40, 40)
				local lc = Kit.text(lk, "", 20, Color3.new(1, 1, 1), 0)
				lc.Size = UDim2.new(1, 0, 1, -4)
			elseif can then
				Kit.shine(btn, 0.8)
				local yb = Kit.burst(holder, "¡YA!", Color3.fromRGB(255, 70, 110), 44)
				yb.Position = UDim2.fromOffset(78, -12)
				Kit.sway(yb, 12, 0.45)
			end
			btn.Activated:Connect(function()
				if can then
					act({ a = "seasonClaim", l = l, t = tr })
				elseif locked then
					buyProduct("season")
				end
			end)
		end
	end
	-- se abre donde está el primer premio sin reclamar (o el nivel actual)
	local focus = lvl + 1
	for l = 1, lvl do
		if not se.f[tostring(l)] or (se.prem and not se.pr[tostring(l)]) then
			focus = l
			break
		end
	end
	sf.CanvasPosition = Vector2.new(math.max(0, (focus - 2) * 124), 0)
	txt(cv, "Sube jugando: rompe meteoritos, haz nacer huevos, completa misiones y abre regalos.", 14, 0, 440, 600, 40, MUTED, Enum.TextXAlignment.Left)
	local cn = seasonClaimable()
	if cn > 0 then
		local ab = Kit.button(cv, "RECLAMAR TODO (" .. cn .. ")", Color3.fromRGB(60, 200, 110), 18)
		ab.Position = UDim2.new(1, -240, 0, 434)
		ab.Size = UDim2.fromOffset(240, 56)
		Kit.shine(ab, 0.8)
		ab.Activated:Connect(function() act({ a = "seasonAll" }) end)
	end
end
local seaBtn = railButton("Pase")
local seaDot = dot(seaBtn)
seaBtn.Activated:Connect(function() openPanel("season") end)

-- ===================================================================
-- LOGROS
-- ===================================================================
local achP = makePanel("ach", "Logros", Color3.fromRGB(230, 150, 30))
local function prizeText(a: any): string
	local parts = {}
	if a.coins then table.insert(parts, "★" .. Eco.format(a.coins)) end
	if a.egg then
		local r = Rarities.byId[a.egg]
		table.insert(parts, "Huevo " .. (if r then r.name else a.egg))
	end
	if a.potion then
		for k in a.potion do
			local def = Eco.POTIONS[k]
			if def then table.insert(parts, def.name) end
		end
	end
	return table.concat(parts, " + ")
end
local function claimableAch(): number
	if not state or not state.stats then return 0 end
	local n = 0
	for _, a in Eco.ACHIEVEMENTS do
		if not (state.ach or {})[a.id] and (state.stats[a.stat] or 0) >= a.goal then n += 1 end
	end
	return n
end
achP.render = function()
	local cv = canvasOf(achP)
	if not state then return end
	local done = 0
	for _, x in Eco.ACHIEVEMENTS do
		if (state.ach or {})[x.id] then done += 1 end
	end
	achP.sub.Text = "Cada logro da un premio  ·  ¡complétalos todos!"
	-- barra general
	local top = Kit.bevel(cv, Color3.fromRGB(70, 50, 130), true)
	top.Size = UDim2.new(1, 0, 0, 56)
	icon(top, UiArt.trophy, 64, 6, -10)
	local tt = Kit.text(top, "LOGROS", 22, Color3.new(1, 1, 1), 2.5)
	tt.Position = UDim2.fromOffset(76, 6)
	tt.Size = UDim2.fromOffset(110, 26)
	tt.TextXAlignment = Enum.TextXAlignment.Left
	local track = Kit.bevel(top, Color3.fromRGB(30, 24, 60), true)
	track.Position = UDim2.fromOffset(196, 12)
	track.Size = UDim2.new(1, -212, 0, 30)
	local fill = Kit.bevel(track, Color3.fromRGB(255, 200, 60), true)
	fill.Size = UDim2.fromScale(math.max(done / #Eco.ACHIEVEMENTS, 0.05), 1)
	local ft = Kit.text(track, done .. " / " .. #Eco.ACHIEVEMENTS, 16, Color3.new(1, 1, 1), 2)
	ft.Size = UDim2.new(1, 0, 1, -5)
	ft.ZIndex = 3
	-- vitrina de logros
	local list = table.clone(Eco.ACHIEVEMENTS)
	local function order(x: any): number
		local claimed = (state.ach or {})[x.id]
		local ready = (state.stats[x.stat] or 0) >= x.goal
		return if ready and not claimed then 0 elseif claimed then 2 else 1
	end
	table.sort(list, function(x, y)
		local ox, oy = order(x), order(y)
		if ox ~= oy then return ox < oy end
		return (state.stats[x.stat] or 0) / x.goal > (state.stats[y.stat] or 0) / y.goal
	end)
	local sf = Instance.new("ScrollingFrame")
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.Position = UDim2.fromOffset(0, 66)
	sf.Size = UDim2.new(1, 0, 1, -66)
	sf.ScrollBarThickness = 6
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new()
	sf.Parent = cv
	local gl = Instance.new("UIGridLayout")
	gl.CellSize = UDim2.fromOffset(272, 196)
	gl.CellPadding = UDim2.fromOffset(12, 14)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = sf
	local pd = Instance.new("UIPadding")
	pd.PaddingTop = UDim.new(0, 12)
	pd.PaddingLeft = UDim.new(0, 4)
	pd.Parent = sf
	for i, x in list do
		local have = state.stats[x.stat] or 0
		local claimed = (state.ach or {})[x.id]
		local ready = have >= x.goal and not claimed
		local col = if ready then Color3.fromRGB(255, 190, 50) elseif claimed then Color3.fromRGB(70, 170, 100) else Color3.fromRGB(110, 90, 200)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.LayoutOrder = i
		holder.Parent = sf
		local c = Kit.bevel(holder, col)
		c.Size = UDim2.fromScale(1, 1)
		if claimed then c.ImageTransparency = 0.25 end
		local st = Kit.stage(c, col)
		st.Position = UDim2.fromOffset(10, 10)
		st.Size = UDim2.fromOffset(72, 72)
		local ic = Kit.icon(st, x.icon, 56)
		if ready then Kit.sway(ic, 12, 0.4) end
		local n = Kit.text(c, x.name, 18, Color3.new(1, 1, 1), 2)
		n.Position = UDim2.fromOffset(90, 10)
		n.Size = UDim2.new(1, -100, 0, 22)
		n.TextXAlignment = Enum.TextXAlignment.Left
		n.TextScaled = true
		local nc = Instance.new("UITextSizeConstraint")
		nc.MaxTextSize = 18
		nc.Parent = n
		local d = Kit.text(c, x.desc, 12, Color3.fromRGB(235, 230, 255), 1.2)
		d.Position = UDim2.fromOffset(90, 34)
		d.Size = UDim2.new(1, -100, 0, 30)
		d.TextWrapped = true
		d.TextXAlignment = Enum.TextXAlignment.Left
		d.TextYAlignment = Enum.TextYAlignment.Top
		local pz = Kit.text(c, "" .. prizeText(x), 13, Color3.fromRGB(255, 235, 140), 1.5)
		pz.Position = UDim2.fromOffset(90, 64)
		pz.Size = UDim2.new(1, -100, 0, 16)
		pz.TextXAlignment = Enum.TextXAlignment.Left
		pz.TextScaled = true
		local pc = Instance.new("UITextSizeConstraint")
		pc.MaxTextSize = 13
		pc.Parent = pz
		local tr = Kit.bevel(c, Color3.fromRGB(30, 24, 60), true)
		tr.Position = UDim2.fromOffset(10, 92)
		tr.Size = UDim2.new(1, -20, 0, 28)
		local fl = Kit.bevel(tr, if claimed or ready then Color3.fromRGB(90, 230, 120) else Color3.fromRGB(255, 200, 60), true)
		fl.Size = UDim2.fromScale(math.clamp(have / x.goal, 0.07, 1), 1)
		local nt = Kit.text(tr, string.format("%s / %s", Eco.format(math.min(have, x.goal)), Eco.format(x.goal)), 14, Color3.new(1, 1, 1), 2)
		nt.Size = UDim2.new(1, 0, 1, -5)
		nt.ZIndex = 3
		local btn = Kit.button(c, if claimed then "LISTO" elseif ready then "¡RECLAMAR!" else "EN CAMINO", if claimed then Color3.fromRGB(70, 150, 95) elseif ready then Color3.fromRGB(60, 205, 105) else Color3.fromRGB(80, 72, 120), 18)
		btn.Position = UDim2.fromOffset(10, 128)
		btn.Size = UDim2.new(1, -20, 0, 54)
		if ready then
			Kit.shine(btn, 0.5)
			local bs = Kit.burst(holder, "¡YA!", Color3.fromRGB(255, 70, 110), 52)
			bs.Position = UDim2.new(1, -46, 0, -12)
			Kit.sway(bs, 10, 0.45)
		end
		btn.Activated:Connect(function()
			if ready then act({ a = "ach", id = x.id }) end
		end)
	end
end
local achBtn = railButton("Logros")
local achDot = dot(achBtn)
achBtn.Activated:Connect(function() openPanel("ach") end)

-- ===================================================================
-- RENACER
-- ===================================================================
local REB_COL = Color3.fromRGB(170, 100, 250)
local reb = makePanel("rebirth", "Renacer", REB_COL, 900, 600)
local armedReb = 0
local function coinsNow(): number
	local ls = player:FindFirstChild("leaderstats")
	local mo = ls and ls:FindFirstChild("Monedas") :: IntValue?
	return if mo then mo.Value else 0
end
reb.render = function()
	local cv = canvasOf(reb)
	if not state then return end
	local n = state.reb or 0
	local cost = state.rebCost or Eco.rebirthCost(n)
	local hasEq = state.passes and state.passes.equip
	local coins = coinsNow()
	reb.sub.Text = "Vuelve a empezar, pero mucho más fuerte"
	-- portal girando al centro
	local portal = Instance.new("ImageLabel")
	portal.BackgroundTransparency = 1
	portal.Image = UiArt.portal
	portal.ImageColor3 = Color3.fromRGB(200, 140, 255)
	portal.AnchorPoint = Vector2.new(0.5, 0.5)
	portal.Position = UDim2.fromOffset(428, 140)
	portal.Size = UDim2.fromOffset(290, 290)
	portal.Parent = cv
	TweenService:Create(portal, TweenInfo.new(9, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = -360 }):Play()
	local glow = Instance.new("ImageLabel")
	glow.BackgroundTransparency = 1
	glow.Image = UiArt.glow
	glow.ImageColor3 = Color3.fromRGB(230, 190, 255)
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromOffset(428, 140)
	glow.Size = UDim2.fromOffset(200, 200)
	glow.Parent = cv
	TweenService:Create(glow, TweenInfo.new(1.3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Size = UDim2.fromOffset(240, 240) }):Play()
	local star = icon(cv, UiArt.rebirth, 120, 368, 78)
	Kit.sway(star, 10, 1.6)
	local lvl = Kit.text(cv, "RENACER " .. (n + 1), 30, Color3.new(1, 1, 1), 3)
	lvl.AnchorPoint = Vector2.new(0.5, 0)
	lvl.Position = UDim2.fromOffset(428, 226)
	lvl.Size = UDim2.fromOffset(300, 34)
	-- tarjetas AHORA y DESPUÉS
	local function statCard(x: number, title: string, col: Color3, rebN: number, better: boolean)
		local c = Kit.bevel(cv, col)
		c.Position = UDim2.fromOffset(x, 20)
		c.Size = UDim2.fromOffset(240, 236)
		Kit.stripes(c, 0.92, 30)
		local rb = Kit.ribbon(c, title, if better then Color3.fromRGB(60, 200, 110) else Color3.fromRGB(110, 90, 170), 210, 44)
		rb.Position = UDim2.fromOffset(15, -18)
		local rows = {
			{ UiArt.coins, "Monedas", "x" .. Eco.rebirthMult(rebN) },
			{ UiArt.dice, "Suerte", "x" .. Eco.rebirthLuck(rebN) },
			{ UiArt.paw, "Compañeros", tostring(Eco.equipSlots(rebN, hasEq)) },
		}
		for k, r in rows do
			local y = 38 + (k - 1) * 62
			icon(c, r[1], 52, 16, y)
			local nm = Kit.text(c, r[2], 15, Color3.fromRGB(235, 225, 255), 1.5)
			nm.Position = UDim2.fromOffset(76, y + 4)
			nm.Size = UDim2.fromOffset(150, 18)
			nm.TextXAlignment = Enum.TextXAlignment.Left
			local v = Kit.text(c, r[3], 28, if better then Color3.fromRGB(140, 255, 170) else Color3.new(1, 1, 1), 2.5)
			v.Position = UDim2.fromOffset(76, y + 22)
			v.Size = UDim2.fromOffset(150, 30)
			v.TextXAlignment = Enum.TextXAlignment.Left
		end
	end
	statCard(10, "AHORA", Color3.fromRGB(95, 75, 150), n, false)
	statCard(606, "DESPUÉS", Color3.fromRGB(150, 90, 235), n + 1, true)
	local bst = Kit.burst(cv, "+50%", Color3.fromRGB(255, 190, 40), 70)
	bst.Position = UDim2.fromOffset(800, -6)
	TweenService:Create(bst, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = 8 }):Play()
	for k = 0, 2 do
		local ar = Kit.text(cv, "›", 64, Color3.fromRGB(230, 200, 255), 3)
		ar.Position = UDim2.fromOffset(560 + k * 14, 100)
		ar.Size = UDim2.fromOffset(30, 60)
		ar.TextTransparency = 0.2 + k * 0.25
		local ar2 = ar:Clone()
		ar2.Position = UDim2.fromOffset(262 + k * 14, 100)
		ar2.Parent = cv
	end
	-- qué conservas y qué se reinicia
	local keepR = Kit.ribbon(cv, "TE QUEDAS", Color3.fromRGB(60, 190, 100), 170, 42)
	keepR.Position = UDim2.fromOffset(4, 282)
	local keep = { UiArt.paw, UiArt.egg, UiArt.target, UiArt.dome, UiArt.bag, UiArt.book }
	for k, img in keep do
		local x = 184 + (k - 1) * 58
		local bg = Kit.bevel(cv, Color3.fromRGB(70, 60, 120), true)
		bg.Position = UDim2.fromOffset(x, 276)
		bg.Size = UDim2.fromOffset(52, 54)
		icon(bg, img, 40, 6, 4)
		local bd = Kit.badge(bg, true, 22)
		bd.Position = UDim2.fromOffset(34, -6)
	end
	local loseR = Kit.ribbon(cv, "SE REINICIA", Color3.fromRGB(225, 70, 95), 170, 42)
	loseR.Position = UDim2.fromOffset(548, 282)
	for k, img in { UiArt.coin, UiArt.bolt } do
		local x = 728 + (k - 1) * 58
		local bg = Kit.bevel(cv, Color3.fromRGB(70, 60, 120), true)
		bg.Position = UDim2.fromOffset(x, 276)
		bg.Size = UDim2.fromOffset(52, 54)
		icon(bg, img, 40, 6, 4)
		local bd = Kit.badge(bg, false, 22)
		bd.Position = UDim2.fromOffset(34, -6)
	end
	-- barra de monedas gorda
	local frac = math.clamp(coins / cost, 0, 1)
	local track = Kit.bevel(cv, Color3.fromRGB(45, 36, 80))
	track.Position = UDim2.fromOffset(60, 352)
	track.Size = UDim2.fromOffset(736, 46)
	local fill = Kit.bevel(track, Color3.fromRGB(255, 196, 60))
	fill.Position = UDim2.fromOffset(0, 0)
	fill.Size = UDim2.fromScale(0, 1)
	TweenService:Create(fill, TweenInfo.new(0.6, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.fromScale(math.max(frac, 0.07), 1) }):Play()
	local ci = icon(cv, UiArt.coin, 62, 24, 344)
	ci.ZIndex = 3
	local bt = Kit.text(track, string.format("★ %s / %s", Eco.format(coins), Eco.format(cost)), 22, Color3.new(1, 1, 1), 2.5)
	bt.Size = UDim2.new(1, 0, 1, -6)
	bt.ZIndex = 3
	-- botón
	local can = coins >= cost
	local go, gl = Kit.button(cv, if can then "¡RENACER!" else "Te faltan ★ " .. Eco.format(cost - coins), if can then Color3.fromRGB(175, 95, 255) else Color3.fromRGB(80, 70, 120), if can then 28 else 22)
	go.AnchorPoint = Vector2.new(0.5, 0)
	go.Position = UDim2.fromOffset(428, 414)
	go.Size = UDim2.fromOffset(380, 66)
	if can then Kit.shine(go) end
	go.Activated:Connect(function()
		if not can then return end
		if os.clock() - armedReb < 3 then
			act({ a = "rebirth" })
			armedReb = 0
		else
			armedReb = os.clock()
			gl.Text = "¿Seguro? Toca otra vez"
		end
	end)
end
local rebBtn = railButton("Renacer")
local rebDot = dot(rebBtn)
rebBtn.Activated:Connect(function() openPanel("rebirth") end)

-- ===================================================================
-- HUEVO DE EVENTO
-- ===================================================================
local evP = makePanel("event", Eco.EVENT.name, Eco.EVENT.color, 900, 600)
local function timeLeft(sec: number): string
	sec = math.max(0, math.floor(sec))
	local d = sec // 86400
	local h = (sec % 86400) // 3600
	local m = (sec % 3600) // 60
	if d > 0 then return string.format("%dd %dh", d, h) end
	return string.format("%dh %dm", h, m)
end
evP.render = function()
	local cv = canvasOf(evP)
	evP.sub.Text = "Mascotas que solo salen en Navidad"
	-- nieve cayendo
	local snow = Instance.new("Frame")
	snow.BackgroundTransparency = 1
	snow.Size = UDim2.fromScale(1, 1)
	snow.ClipsDescendants = true
	snow.Parent = cv
	for k = 1, 14 do
		local f = Instance.new("ImageLabel")
		f.BackgroundTransparency = 1
		f.Image = UiArt.snowflake
		f.ImageTransparency = 0.35 + (k % 3) * 0.15
		local sz = 12 + (k * 7) % 14
		f.Size = UDim2.fromOffset(sz, sz)
		local x = (k * 61) % 840
		f.Position = UDim2.fromOffset(x, -30 - (k * 37) % 300)
		f.Parent = snow
		TweenService:Create(f, TweenInfo.new(6 + (k % 5), Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Position = UDim2.fromOffset(x + 30, 520), Rotation = 180 }):Play()
	end
	-- regalo grande sobre un pedestal
	local ped = Kit.pedestal(cv, Color3.fromRGB(230, 70, 80))
	ped.Position = UDim2.fromOffset(40, 196)
	ped.Size = UDim2.fromOffset(250, 146)
	local glow = Instance.new("ImageLabel")
	glow.BackgroundTransparency = 1
	glow.Image = UiArt.glow
	glow.ImageColor3 = Color3.fromRGB(255, 220, 140)
	glow.Position = UDim2.fromOffset(40, 10)
	glow.Size = UDim2.fromOffset(250, 250)
	glow.Parent = cv
	local gift = icon(cv, UiArt.gift, 190, 70, 30)
	Kit.sway(gift, 6, 1.4)
	-- cuenta atrás en bloques
	local left = math.max(0, Eco.EVENT.ends - os.time())
	local parts = { { left // 86400, "DÍAS" }, { (left % 86400) // 3600, "HORAS" }, { (left % 3600) // 60, "MIN" } }
	local ttl = Kit.text(cv, "TERMINA EN", 16, Color3.new(1, 1, 1), 2)
	ttl.Position = UDim2.fromOffset(40, 352)
	ttl.Size = UDim2.fromOffset(250, 20)
	for k, p in parts do
		local t = Kit.bevel(cv, Color3.fromRGB(255, 250, 245), true)
		t.Position = UDim2.fromOffset(40 + (k - 1) * 86, 376)
		t.Size = UDim2.fromOffset(78, 84)
		local num = Kit.text(t, string.format("%02d", p[1]), 34, Color3.fromRGB(220, 50, 70), 0)
		num.Position = UDim2.fromOffset(0, 6)
		num.Size = UDim2.new(1, 0, 0, 40)
		local lab = Kit.text(t, p[2], 12, Color3.fromRGB(120, 60, 80), 0)
		lab.Position = UDim2.fromOffset(0, 48)
		lab.Size = UDim2.new(1, 0, 0, 16)
	end
	-- qué puede salir
	local rb = Kit.ribbon(cv, "¿QUÉ PUEDE SALIR?", Color3.fromRGB(225, 50, 70), 330, 48)
	rb.Position = UDim2.fromOffset(423, 0)
	local owned: { [string]: number } = {}
	if state then
		for _, pet in state.pets do
			if pet.sp then owned[pet.sp] = (owned[pet.sp] or 0) + 1 end
		end
	end
	for i, sp in Eco.EVENT.species do
		local e = Rarities.species(sp.key) :: any
		local r = Rarities.byId[sp.r]
		local x = 336 + (i - 1) * 172
		local c = Kit.bevel(cv, r.color:Lerp(Color3.new(1, 1, 1), 0.15))
		c.Position = UDim2.fromOffset(x, 58)
		c.Size = UDim2.fromOffset(160, 262)
		local st = Kit.stage(c, r.color)
		st.Position = UDim2.fromOffset(10, 10)
		st.Size = UDim2.fromOffset(140, 150)
		local vp = petView(st, sp.key, 150)
		vp.AnchorPoint = Vector2.new(0.5, 0)
		vp.Position = UDim2.fromScale(0.5, 0)
		local bs = Kit.burst(c, string.format("%d%%", math.floor(sp.chance * 100 + 0.5)), Color3.fromRGB(255, 200, 50), 58)
		bs.Position = UDim2.fromOffset(112, -14)
		local nm = Kit.text(c, if e then e.creature else sp.key, 19, Color3.new(1, 1, 1), 2.5)
		nm.Position = UDim2.fromOffset(6, 168)
		nm.Size = UDim2.new(1, -12, 0, 24)
		nm.TextScaled = true
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 19
		tsc.Parent = nm
		local rn = Kit.text(c, string.upper(r.name), 13, Color3.new(1, 1, 1), 1.5)
		rn.Position = UDim2.fromOffset(6, 194)
		rn.Size = UDim2.new(1, -12, 0, 16)
		local cps = Kit.text(c, "★ " .. Eco.format(Eco.petCps(r.tier, nil, sp.key)) .. "/s", 17, Color3.fromRGB(255, 225, 100), 2)
		cps.Position = UDim2.fromOffset(6, 214)
		cps.Size = UDim2.new(1, -12, 0, 20)
		if owned[sp.key] then
			local bd = Kit.badge(c, true, 30)
			bd.Position = UDim2.fromOffset(-8, -8)
		end
	end
	-- comprar
	local coins = coinsNow()
	local can = coins >= Eco.EVENT.price
	local buy, bl = Kit.button(cv, "COMPRAR  ★ " .. Eco.format(Eco.EVENT.price), if can then Color3.fromRGB(60, 200, 100) else Color3.fromRGB(90, 80, 120), 26)
	buy.Position = UDim2.fromOffset(380, 362)
	buy.Size = UDim2.fromOffset(420, 70)
	if can then
		Kit.shine(buy)
	else
		local need = Kit.text(cv, "Te faltan ★ " .. Eco.format(Eco.EVENT.price - coins), 16, Color3.fromRGB(255, 200, 200), 2)
		need.Position = UDim2.fromOffset(380, 438)
		need.Size = UDim2.fromOffset(420, 20)
	end
	buy.Activated:Connect(function()
		if can then act({ a = "buyEvent" }) end
	end)
end
local evBtn: TextButton? = nil
if Eco.eventActive(os.time()) then
	local b = railButton("Evento")
	b.Activated:Connect(function() openPanel("event") end)
	evBtn = b
end

-- ===================================================================
-- INTERCAMBIO
-- ===================================================================
local trade = makePanel("trade", "Intercambio", GOLD, 900, 600)
trade.body.Visible = false
local tradeState: any = nil
local myOffer: { string } = {}
local function petTile(parent: Instance, it: any, selected: boolean?, onClick: (() -> ())?): Frame
	local r = Rarities.byId[it.r]
	local f = Instance.new("Frame")
	f.BackgroundColor3 = if selected then Color3.fromRGB(70, 110, 60) else BG2
	corner(f, 12)
	stroke(f, if it.m and Eco.MUT_BY_ID[it.m] then Eco.MUT_BY_ID[it.m].color else (r and r.color or MUTED), 2)
	f.Parent = parent
	if it.egg then
		local e = label(f, "", 38, TEXT)
		e.Size = UDim2.new(1, 0, 0, 70)
		e.TextXAlignment = Enum.TextXAlignment.Center
	else
		local vp = petView(f, it.sp or it.r, 70)
		vp.AnchorPoint = Vector2.new(0.5, 0)
		vp.Position = UDim2.fromScale(0.5, 0)
	end
	local nm = if it.egg then (if it.ev then "Navideño" else "Huevo " .. (r and r.name or "")) else ((if (it.lv or 1) > 1 then Eco.stars(it.lv) .. " " else "") .. (it.name or (r and r.creature) or ""))
	local l = label(f, nm, 12, TEXT, Enum.Font.FredokaOne)
	l.Position = UDim2.fromOffset(4, 70)
	l.Size = UDim2.new(1, -8, 0, 30)
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextScaled = true
	if onClick then
		local hit = Instance.new("TextButton")
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Size = UDim2.fromScale(1, 1)
		hit.ZIndex = 4
		hit.Parent = f
		hit.Activated:Connect(onClick)
	end
	return f
end
local function gridBox(parent: Instance, pos: UDim2, size: UDim2, titleText: string, color: Color3): ScrollingFrame
	local box = Instance.new("Frame")
	box.Position = pos
	box.Size = size
	box.BackgroundColor3 = Color3.fromRGB(26, 21, 54)
	corner(box, 14)
	stroke(box, color, 2)
	box.Parent = parent
	local t = label(box, titleText, 16, color, Enum.Font.FredokaOne)
	t.Name = "Title"
	t.Position = UDim2.fromOffset(12, 6)
	t.Size = UDim2.new(1, -24, 0, 22)
	local sf = Instance.new("ScrollingFrame")
	sf.Position = UDim2.fromOffset(8, 32)
	sf.Size = UDim2.new(1, -16, 1, -40)
	sf.BackgroundTransparency = 1
	sf.BorderSizePixel = 0
	sf.ScrollBarThickness = 5
	sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
	sf.CanvasSize = UDim2.new()
	sf.Parent = box
	local g = Instance.new("UIGridLayout")
	g.CellSize = UDim2.fromOffset(92, 102)
	g.CellPadding = UDim2.fromOffset(6, 6)
	g.Parent = sf
	return sf
end
local tradeArea = Instance.new("Frame")
tradeArea.Position = UDim2.fromOffset(22, 80)
tradeArea.Size = UDim2.new(1, -44, 1, -150)
tradeArea.BackgroundTransparency = 1
tradeArea.Parent = trade.frame
local mineBox = gridBox(tradeArea, UDim2.fromOffset(0, 0), UDim2.new(0.5, -6, 0.5, -6), "Tú ofreces", GOLD)
local theirsBox = gridBox(tradeArea, UDim2.new(0.5, 6, 0, 0), UDim2.new(0.5, -6, 0.5, -6), "Te ofrece", BLUE)
local bagBox = gridBox(tradeArea, UDim2.new(0, 0, 0.5, 6), UDim2.new(1, 0, 0.5, -6), "Tu mochila (toca para ofrecer, máx. 6)", MUTED)
local readyBtn = button(trade.footer, "Listo", GREEN)
readyBtn.Size = UDim2.fromOffset(220, 48)
readyBtn.TextSize = 20
local cancelBtn = button(trade.footer, "Cancelar", RED, Color3.new(1, 1, 1))
cancelBtn.Size = UDim2.fromOffset(160, 48)
readyBtn.Activated:Connect(function()
	act({ a = "tradeReady" })
end)
cancelBtn.Activated:Connect(function()
	act({ a = "tradeCancel" })
end)
-- la X también cancela
do
	local x = trade.frame:FindFirstChildWhichIsA("TextButton")
	for _, c in trade.frame:GetChildren() do
		if c:IsA("TextButton") and c.Text == "X" then x = c end
	end
	if x then
		(x :: TextButton).Activated:Connect(function()
			act({ a = "tradeCancel" })
		end)
	end
end
local function tradeable(pet: any): boolean
	return not pet.placed and not pet.inc and not pet.hatching and not pet.eq and not pet.ready
end
trade.render = function()
	if not tradeState then return end
	for _, box in { mineBox, theirsBox, bagBox } do
		for _, c in box:GetChildren() do
			if c:IsA("Frame") then c:Destroy() end
		end
	end
	trade.sub.Text = "Con " .. tostring(tradeState.other) .. "  ·  Si alguien cambia algo, los dos tienen que volver a poner Listo"
	local mineIds = {}
	for _, it in tradeState.mine do
		mineIds[it.id] = true
		petTile(mineBox, it, true, function()
			local ids = {}
			for _, x in tradeState.mine do
				if x.id ~= it.id then table.insert(ids, x.id) end
			end
			act({ a = "tradeSet", ids = ids })
		end)
	end
	for _, it in tradeState.theirs do
		petTile(theirsBox, it)
	end
	;((mineBox.Parent :: Frame):FindFirstChild("Title") :: TextLabel).Text = "Tú ofreces" .. (if tradeState.readyMe then "  LISTO" else "")
	;((theirsBox.Parent :: Frame):FindFirstChild("Title") :: TextLabel).Text = tostring(tradeState.other) .. " ofrece" .. (if tradeState.readyThem then "  LISTO" else "")
	if state then
		for _, pet in state.pets do
			if tradeable(pet) and not mineIds[pet.id] then
				petTile(bagBox, pet, false, function()
					local ids = {}
					for _, x in tradeState.mine do table.insert(ids, x.id) end
					if #ids >= 6 then
						toast("Máximo 6 cosas por intercambio", RED)
						return
					end
					table.insert(ids, pet.id)
					act({ a = "tradeSet", ids = ids })
				end)
			end
		end
	end
	readyBtn.Text = if tradeState.readyMe then "Esperando…" else "Listo"
	readyBtn.BackgroundColor3 = if tradeState.readyMe then Color3.fromRGB(70, 62, 110) else GREEN
end

-- aviso de solicitud de intercambio
local req = Instance.new("Frame")
req.AnchorPoint = Vector2.new(0.5, 0)
req.Position = UDim2.new(0.5, 0, 0, 130)
req.Size = UDim2.fromOffset(420, 120)
req.BackgroundColor3 = Color3.fromRGB(30, 24, 62)
req.Visible = false
corner(req, 16)
stroke(req, GOLD, 3)
req.Parent = gui
local reqText = label(req, "", 19, TEXT, Enum.Font.FredokaOne)
reqText.Position = UDim2.fromOffset(16, 10)
reqText.Size = UDim2.new(1, -32, 0, 50)
reqText.TextXAlignment = Enum.TextXAlignment.Center
local reqYes = button(req, "Aceptar", GREEN)
reqYes.Position = UDim2.new(0, 20, 1, -56)
reqYes.Size = UDim2.new(0.5, -26, 0, 44)
local reqNo = button(req, "No, gracias", Color3.fromRGB(70, 62, 110), TEXT)
reqNo.Position = UDim2.new(0.5, 6, 1, -56)
reqNo.Size = UDim2.new(0.5, -26, 0, 44)
local reqFrom = 0
local reqToken = 0
reqYes.Activated:Connect(function()
	req.Visible = false
	act({ a = "tradeAccept", uid = reqFrom })
end)
reqNo.Activated:Connect(function()
	req.Visible = false
end)

-- ===================================================================
-- PODIO DEL METEORITO GIGANTE (arriba, mientras está activo)
-- ===================================================================
local podium = Instance.new("Frame")
podium.AnchorPoint = Vector2.new(1, 0)
podium.Position = UDim2.new(1, -16, 0, 130)
podium.Size = UDim2.fromOffset(240, 118)
podium.BackgroundColor3 = Color3.fromRGB(30, 24, 62)
podium.BackgroundTransparency = 0.1
podium.Visible = false
corner(podium, 14)
stroke(podium, Color3.fromRGB(255, 140, 60), 2)
podium.Parent = gui
local podTitle = label(podium, "Quién más ayuda", 15, Color3.fromRGB(255, 170, 90), Enum.Font.FredokaOne)
podTitle.Position = UDim2.fromOffset(12, 6)
podTitle.Size = UDim2.new(1, -24, 0, 20)
local podRows: { TextLabel } = {}
local MEDALS = { "", "", "" }
for i = 1, 3 do
	local l = label(podium, "", 15, TEXT, Enum.Font.FredokaOne)
	l.Position = UDim2.fromOffset(12, 6 + i * 26)
	l.Size = UDim2.new(1, -24, 0, 24)
	l.TextTruncate = Enum.TextTruncate.AtEnd
	podRows[i] = l
end
local function updatePodium()
	local s = workspace:GetAttribute("GiantTop") :: string?
	if not s or s == "" or not workspace:GetAttribute("GiantActive") then
		podium.Visible = false
		return
	end
	podium.Visible = true
	local i = 0
	for entry in s:gmatch("[^;]+") do
		i += 1
		if i > 3 then break end
		local n, pct = entry:match("^(.*):(%d+)$")
		podRows[i].Text = string.format("%s %s  —  %s%%", MEDALS[i], n or "?", pct or "0")
		podRows[i].TextColor3 = if n == player.DisplayName then GOLD else TEXT
	end
	for k = i + 1, 3 do
		podRows[k].Text = ""
	end
	podium.Size = UDim2.fromOffset(240, 34 + math.max(1, math.min(i, 3)) * 26)
end
workspace:GetAttributeChangedSignal("GiantTop"):Connect(updatePodium)
workspace:GetAttributeChangedSignal("GiantActive"):Connect(updatePodium)
updatePodium()

-- ===================================================================
-- Estado y avisos
-- ===================================================================
local function refreshDots()
	if not state then return end
	achDot.Visible = claimableAch() > 0
	achDot.Text = tostring(claimableAch())
	local ls = player:FindFirstChild("leaderstats")
	local mv = ls and ls:FindFirstChild("Monedas") :: IntValue?
	local coins = if mv then mv.Value else 0
	rebDot.Visible = coins >= (state.rebCost or math.huge)
	local sn = seasonClaimable()
	seaDot.Visible = sn > 0
	seaDot.Text = tostring(sn)
end

stateRemote.OnClientEvent:Connect(function(s: any)
	state = s
	refreshDots()
	if openName and openName ~= "trade" then
		rerender()
	elseif openName == "trade" then
		trade.render()
	end
end)

notifyRemote.OnClientEvent:Connect(function(n: any)
	local kind = n.kind
	if kind == "fused" then
		local r = Rarities.byId[n.r]
		bigModal("¡Fusión!", {
			string.format("%s ahora es %s", n.name, Eco.stars(n.lv)),
			string.format("Produce x%s más y es más grande", tostring(Eco.STAR_MULT[n.lv] or 1)),
		}, "¡Genial!", if r then r.color else PINK)
	elseif kind == "equipped" then
		toast("" .. n.name .. " ahora te acompaña", BLUE)
	elseif kind == "rebirth" then
		closeAll()
		bigModal("¡Renaciste!", {
			string.format("Renacer %d", n.n),
			string.format("Monedas x%s para siempre", tostring(n.mult)),
			string.format("Suerte x%s para siempre", tostring(n.luck)),
		}, "¡A jugar!", Color3.fromRGB(190, 120, 255))
	elseif kind == "code" then
		toast(n.text, if n.ok then GREEN else RED, n.ok)
		if n.ok and codeBox then codeBox.Text = "" end
	elseif kind == "ach" then
		toast(string.format("%s Logro «%s» reclamado", n.icon or "", n.name), GOLD, true)
	elseif kind == "liked" then
		toast(string.format("❤ ¡A %s le gusta tu corral! (%d)", n.name, n.likes), PINK, true)
	elseif kind == "likeSent" then
		toast("❤ Le diste me gusta al corral de " .. n.name, PINK)
	elseif kind == "eventEgg" then
		toast("¡" .. Eco.EVENT.name .. " a tu mochila! Ponlo en una incubadora", Eco.EVENT.color, true)
	elseif kind == "pass" then
		toast("¡Gracias! Ya tienes " .. n.name, GREEN, true)
	elseif kind == "shopGot" then
		if n.key ~= "starter" then
			local d = Eco.PRODUCTS[n.key]
			local extra = if n.coins and n.coins > 0 then "  +★" .. Eco.format(n.coins) else ""
			toast("¡Gracias! " .. (if d then d.name else "Compra") .. extra, GREEN, true)
		end
	elseif kind == "seasonUp" then
		toast("¡Pase Estelar nivel " .. tostring(n.lvl) .. "! Tienes premios para reclamar", Color3.fromRGB(150, 120, 255), true)
	elseif kind == "seasonPrem" then
		bigModal("★ ¡Pase Estelar Premium!", { "Ya puedes reclamar todos los premios dorados", "¡Gracias por apoyar el juego!" }, "¡Vamos!", GOLD)
		if openName ~= "season" then openPanel("season") end
	elseif kind == "seasonGot" then
		if not n.pet then
			local parts = {}
			if n.coins and n.coins > 0 then table.insert(parts, "+★" .. Eco.format(n.coins)) end
			if n.egg then table.insert(parts, "Huevo " .. Rarities.byId[n.egg].name) end
			if n.potion then table.insert(parts, "poción") end
			toast("Pase nivel " .. tostring(n.l) .. ": " .. table.concat(parts, " · "), GOLD)
		end
	elseif kind == "seasonAll" then
		toast(string.format("Reclamaste %d premios del Pase%s", n.n, if n.coins > 0 then "  +★" .. Eco.format(n.coins) else ""), GOLD, true)
	elseif kind == "tip" then
		toast("Un turista dejó una propina: ★" .. Eco.format(n.coins), GOLD)
	elseif kind == "info" then
		toast(n.text, BLUE)
	elseif kind == "tradeReq" then
		reqFrom = n.from
		reqText.Text = string.format("%s quiere intercambiar contigo", n.name)
		req.Visible = true
		reqToken += 1
		local my = reqToken
		task.delay(30, function()
			if reqToken == my then req.Visible = false end
		end)
	elseif kind == "trade" then
		if n.open then
			tradeState = n
			if openName ~= "trade" then
				openPanel("trade")
			else
				trade.render()
			end
		else
			tradeState = nil
			if openName == "trade" then
				trade.frame.Visible = false
				openName = nil
			end
			if n.text then toast(n.text, if n.text:find("hecho") then GREEN else MUTED, true) end
		end
	end
end)

-- tiempo del evento y mouse libre en primera persona
RunService.Heartbeat:Connect(function()
	cursorButton.Visible = openName ~= nil
end)
task.spawn(function()
	while true do
		task.wait(30)
		if openName == "event" then
			evP.sub.Text = "Solo por tiempo limitado · Termina en " .. timeLeft(Eco.EVENT.ends - os.time())
		end
		if evBtn and not Eco.eventActive(os.time()) then
			evBtn:Destroy()
			evBtn = nil
		end
	end
end)

-- Aviso suave del Pack de Inicio: una sola vez por partida, tras unos minutos jugando,
-- solo si no lo tiene y no hay ningún panel abierto. Se cierra solo.
task.spawn(function()
	if true then return end -- la vitrina de ofertas ya muestra el pack: este aviso sobraba
	task.wait(if RunService:IsStudio() then 20 else 300)
	for _ = 1, 60 do
		if state and openName == nil and (state.tut or 1) > #Eco.TUTORIAL then break end
		task.wait(10)
	end
	if not state or (state.bought and (state.bought.starter or 0) > 0) or openName ~= nil then return end
	local f = Instance.new("Frame")
	f.Name = "StarterOffer"
	f.BackgroundTransparency = 1
	f.AnchorPoint = Vector2.new(1, 0.5)
	f.Position = UDim2.new(1, -130, 0.62, 0)
	f.Size = UDim2.fromOffset(330, 150)
	f.Parent = gui
	local bv = Kit.bevel(f, Color3.fromRGB(255, 150, 60))
	bv.Size = UDim2.fromScale(1, 1)
	Kit.stripes(bv, 0.88, 36)
	local st = Kit.stage(bv, Color3.fromRGB(240, 170, 60))
	st.Position = UDim2.fromOffset(12, 14)
	st.Size = UDim2.fromOffset(110, 110)
	local pv = petView(st, "Epic_3", 104)
	pv.Position = UDim2.fromOffset(3, 3)
	local t1 = Kit.text(bv, "Pack de Inicio", 22, Color3.new(1, 1, 1), 2.5)
	t1.Position = UDim2.fromOffset(132, 12)
	t1.Size = UDim2.fromOffset(186, 28)
	local t2 = Kit.text(bv, "Eclipantera Dorada, monedas, pociones y giros", 13, Color3.fromRGB(255, 240, 220), 1.6)
	t2.Position = UDim2.fromOffset(132, 40)
	t2.Size = UDim2.fromOffset(186, 40)
	t2.TextWrapped = true
	local vb = Kit.button(bv, "VER", Color3.fromRGB(60, 200, 110), 18)
	vb.Position = UDim2.fromOffset(132, 86)
	vb.Size = UDim2.fromOffset(110, 48)
	Kit.shine(vb, 1.2)
	local xb = Kit.button(bv, "X", Color3.fromRGB(110, 90, 150), 18)
	xb.Position = UDim2.fromOffset(252, 86)
	xb.Size = UDim2.fromOffset(64, 48)
	local sc = Instance.new("UIScale")
	sc.Scale = 0
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 0.8 }):Play()
	local function close()
		if f.Parent then
			local tw = TweenService:Create(sc, TweenInfo.new(0.2), { Scale = 0 })
			tw:Play()
			tw.Completed:Wait()
			f:Destroy()
		end
	end
	vb.Activated:Connect(function()
		player:SetAttribute("ShopTab", "top")
		openPanel("passes")
		close()
	end)
	xb.Activated:Connect(close)
	task.delay(14, close)
	task.spawn(function()
		while f.Parent do
			task.wait(0.4)
			if openName ~= nil then close() end
		end
	end)
end)

-- ===================================================================
-- VITRINA DE OFERTAS (arriba a la izquierda): va mostrando lo que hay en la Tienda Estelar.
-- Siempre lleva a la tienda; nunca compra sola. Se puede ocultar con la X.
-- ===================================================================
local offerHidden = false
local offerIdx = 0
local forcedOffer: string? = nil
local lastBagNag = -1e9
local offerCard = Instance.new("Frame")
offerCard.Name = "OfferCard"
offerCard.BackgroundTransparency = 1
offerCard.AnchorPoint = Vector2.new(1, 0)
offerCard.Position = UDim2.new(1, -16, 0, 70)
offerCard.Size = UDim2.fromOffset(250, 100)
offerCard.Visible = false
offerCard.Parent = gui
local function offerList(): { any }
	local list = {}
	if not state then return list end
	local bought = state.bought or {}
	local passes = state.passes or {}
	if forcedOffer == "bag" and not passes.bag then
		table.insert(list, { key = "bag", tab = "passes", img = UiArt.bag, col = Color3.fromRGB(200, 90, 220), t = "¡Mochila llena!", s = "Mochila gigante: +30 espacios", burst = "+30" })
	end
	if (bought.starter or 0) == 0 then
		table.insert(list, { key = "starter", tab = "top", img = UiArt.gift, col = Color3.fromRGB(255, 140, 50), t = "Pack de Inicio", s = "Eclipantera Dorada y más", burst = "x1" })
	end
	if not (state.season and state.season.prem) then
		table.insert(list, { key = "season", panel = "season", img = UiArt.pass, col = Color3.fromRGB(120, 90, 255), t = "Pase Estelar", s = "Premio final: Galaxifénix", burst = "30" })
	end
	if novaAllowed then
		table.insert(list, { key = "nova", tab = "nova", img = UiArt.eggMythic, col = Color3.fromRGB(230, 80, 180), t = "Huevo Supernova", s = "Siempre Épica o mejor", burst = "ÉPICA+" })
	end
	if not passes.vip then
		table.insert(list, { key = "vip", tab = "passes", img = UiArt.crown, col = Color3.fromRGB(240, 170, 30), t = "VIP Estelar", s = "+25% monedas para siempre", burst = "VIP" })
	end
	if not passes.luck then
		table.insert(list, { key = "luck", tab = "passes", img = UiArt.dice, col = Color3.fromRGB(60, 190, 110), t = "Suerte x2", s = "Meteoritos más raros siempre", burst = "x2" })
	end
	table.insert(list, { key = "coins", tab = "coins", img = UiArt.coins, col = Color3.fromRGB(240, 160, 40), t = "Monedas", s = "Paquetes que crecen contigo", burst = "★" })
	return list
end
local function showOffer(o: any)
	for _, c in offerCard:GetChildren() do
		if not c:IsA("UIScale") then c:Destroy() end
	end
	local btn = Instance.new("ImageButton")
	btn.BackgroundTransparency = 1
	btn.Image = UiArt.bevel
	btn.ImageColor3 = o.col
	btn.ScaleType = Enum.ScaleType.Slice
	btn.SliceCenter = Rect.new(32, 32, 96, 84)
	btn.SliceScale = 0.5
	btn.Size = UDim2.fromScale(1, 1)
	btn:SetAttribute("Polished", true)
	btn.Parent = offerCard
	Kit.stripes(btn, 0.88, 32)
	local r = Instance.new("ImageLabel")
	r.BackgroundTransparency = 1
	r.Image = UiArt.rays
	r.ImageColor3 = Color3.fromRGB(255, 245, 200)
	r.ImageTransparency = 0.45
	r.AnchorPoint = Vector2.new(0.5, 0.5)
	r.Position = UDim2.fromOffset(50, 48)
	r.Size = UDim2.fromOffset(120, 120)
	r.Parent = btn
	TweenService:Create(r, TweenInfo.new(9, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	local im = icon(btn, o.img, 76, 12, 8)
	Kit.sway(im, 8, 0.9)
	local t1 = Kit.text(btn, o.t, 19, Color3.new(1, 1, 1), 2.2)
	t1.Position = UDim2.fromOffset(94, 10)
	t1.Size = UDim2.fromOffset(146, 24)
	t1.TextXAlignment = Enum.TextXAlignment.Left
	t1.TextScaled = true
	local c1 = Instance.new("UITextSizeConstraint")
	c1.MaxTextSize = 19
	c1.Parent = t1
	local t2 = Kit.text(btn, o.s, 12, Color3.fromRGB(255, 245, 225), 1.5)
	t2.Position = UDim2.fromOffset(94, 34)
	t2.Size = UDim2.fromOffset(146, 28)
	t2.TextWrapped = true
	t2.TextXAlignment = Enum.TextXAlignment.Left
	local vb = Kit.bevel(btn, Color3.fromRGB(60, 200, 110), true)
	vb.Position = UDim2.fromOffset(94, 62)
	vb.Size = UDim2.fromOffset(90, 30)
	local vt = Kit.text(vb, "VER", 15, Color3.new(1, 1, 1), 2)
	vt.Size = UDim2.new(1, 0, 1, -4)
	Kit.shine(btn, 2)
	local bu = Kit.burst(offerCard, o.burst, Color3.fromRGB(255, 70, 110), 46)
	bu.Position = UDim2.fromOffset(212, -14)
	Kit.sway(bu, 12, 0.5)
	local x = Kit.button(offerCard, "X", Color3.fromRGB(90, 76, 150), 13)
	x.Position = UDim2.fromOffset(196, 64)
	x.Size = UDim2.fromOffset(44, 30)
	x.Activated:Connect(function()
		offerHidden = true
		offerCard.Visible = false
	end)
	btn.Activated:Connect(function()
		if o.key == "bag" then forcedOffer = nil end
		if o.panel then
			openPanel(o.panel)
		else
			player:SetAttribute("ShopTab", o.tab)
			passDot.Visible = false
			openPanel("passes")
		end
	end)
	local u = offerCard:FindFirstChild("Pop") :: UIScale?
	if not u then
		local nu = Instance.new("UIScale")
		nu.Name = "Pop"
		nu.Parent = btn
		u = nu
	end
end
task.spawn(function()
	task.wait(8)
	while true do
		local list = offerList()
		local playing = state and (state.tut or 1) > #Eco.TUTORIAL
		if offerHidden or #list == 0 or not playing then
			offerCard.Visible = false
		else
			offerIdx = (offerIdx % #list) + 1
			if forcedOffer then offerIdx = 1 end
			showOffer(list[offerIdx])
			offerCard.Visible = not anyPanelOpen()
		end
		for _ = 1, 14 do
			task.wait(0.5)
			offerCard.Visible = offerCard.Visible and not anyPanelOpen() and not offerHidden
			if forcedOffer and offerIdx ~= 1 then break end
		end
	end
end)
-- mochila llena: la vitrina muestra la Mochila gigante (como mucho cada 10 min)
stateRemote.OnClientEvent:Connect(function(st: any)
	if st.bag and st.bagCap and st.bag >= st.bagCap and not (st.passes and st.passes.bag) and os.clock() - lastBagNag > 600 then
		lastBagNag = os.clock()
		forcedOffer = "bag"
		offerHidden = false
		offerIdx = 0
	end
end)

-- botón "+" junto a tus monedas: lleva a los paquetes de monedas
task.spawn(function()
	local hud = pg:WaitForChild("Hud", 30)
	local pill = hud and hud:WaitForChild("CoinPill", 30) :: GuiObject?
	if not pill then return end
	local b = Kit.button(pill, "+", Color3.fromRGB(60, 200, 110), 26)
	b.Name = "BuyCoins"
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -8, 0.5, 0)
	b.Size = UDim2.fromOffset(44, 44)
	b.ZIndex = 5
	Kit.shine(b, 2.5)
	b.Activated:Connect(function()
		player:SetAttribute("ShopTab", "coins")
		passDot.Visible = false
		openPanel("passes")
	end)
end)

-- ===================================================================
-- BARRA DE INCUBADORAS (arriba al centro): cada huevo incubando con su tiempo
-- y un botón para que nazca ya. Con 2 o más, también "Nacer todos".
-- ===================================================================
local incBar = Instance.new("Frame")
incBar.Name = "IncubatorBar"
incBar.BackgroundTransparency = 1
incBar.AnchorPoint = Vector2.new(0.5, 0)
incBar.Position = UDim2.new(0.5, 0, 0, 48)
incBar.Size = UDim2.fromOffset(10, 132)
incBar.AutomaticSize = Enum.AutomaticSize.X
incBar.Parent = gui
local incTimers: { { label: TextLabel, fill: GuiObject, at: number, total: number } } = {}
local function mmssShort(sec: number): string
	sec = math.max(0, math.floor(sec))
	if sec >= 3600 then
		return string.format("%d:%02d:%02d", sec // 3600, (sec % 3600) // 60, sec % 60)
	end
	return string.format("%d:%02d", sec // 60, sec % 60)
end
-- Bandeja de incubadoras: un hueco por huevo con su barra de tiempo y su botón.
local function rebuildIncBar()
	for _, c in incBar:GetChildren() do
		c:Destroy()
	end
	table.clear(incTimers)
	if not state or not state.pets then return end
	local eggs = {}
	for _, it in state.pets do
		if it.egg and it.placed and not it.hatching then
			table.insert(eggs, it)
		end
	end
	if #eggs == 0 then return end
	table.sort(eggs, function(x, y) return (x.hatchAt or 0) < (y.hatchAt or 0) end)
	local waiting = 0
	for _, it in eggs do
		if not it.ready then waiting += 1 end
	end
	local SLOT_W = 128
	local extra = if waiting >= 2 then 150 else 0
	local trayW = 16 + #eggs * (SLOT_W + 8) + extra
	local tray = Kit.bevel(incBar, Color3.fromRGB(34, 26, 66))
	tray.Size = UDim2.fromOffset(trayW, 142)
	-- pestaña con el título
	local tab = Kit.bevel(incBar, Color3.fromRGB(240, 150, 40), true)
	tab.Position = UDim2.fromOffset(14, -14)
	tab.Size = UDim2.fromOffset(150, 28)
	tab.ZIndex = 3
	local tt = Kit.text(tab, "INCUBADORAS", 14, Color3.new(1, 1, 1), 2)
	tt.Size = UDim2.new(1, 0, 1, -3)
	tt.ZIndex = 4
	for i, it in eggs do
		local r = Rarities.byId[it.r]
		local ready = it.ready == true
		local x = 12 + (i - 1) * (SLOT_W + 8)
		local slot = Kit.bevel(tray, if ready then Color3.fromRGB(46, 120, 70) else Color3.fromRGB(52, 42, 96), true)
		slot.Position = UDim2.fromOffset(x, 14)
		slot.Size = UDim2.fromOffset(SLOT_W, 108)
		local img = (UiArt :: any)["egg" .. tostring(it.r)] or UiArt.egg
		local ic = icon(slot, img, 46, 8, 8)
		if img == UiArt.egg and r then ic.ImageColor3 = r.color end
		local nm = Kit.text(slot, r and r.name or "", 12, (r and r.color or Color3.new(1, 1, 1)):Lerp(Color3.new(1, 1, 1), 0.45), 1.6)
		nm.Position = UDim2.fromOffset(56, 10)
		nm.Size = UDim2.fromOffset(66, 16)
		nm.TextXAlignment = Enum.TextXAlignment.Left
		nm.TextScaled = true
		if ready then
			Kit.sway(ic, 5, 0.9)
			local t = Kit.text(slot, "¡Listo!", 18, Color3.fromRGB(170, 255, 190), 2)
			t.Position = UDim2.fromOffset(56, 28)
			t.Size = UDim2.fromOffset(66, 22)
			t.TextXAlignment = Enum.TextXAlignment.Left
			local ob = Kit.button(slot, "ABRIR", Color3.fromRGB(60, 200, 110), 16)
			ob.Position = UDim2.fromOffset(6, 62)
			ob.Size = UDim2.fromOffset(SLOT_W - 12, 40)
			local id = it.id
			ob.Activated:Connect(function()
				act({ a = "open", id = id })
			end)
		else
			local t = Kit.text(slot, "", 18, Color3.new(1, 1, 1), 2)
			t.Position = UDim2.fromOffset(56, 28)
			t.Size = UDim2.fromOffset(66, 22)
			t.TextXAlignment = Enum.TextXAlignment.Left
			-- barra del tiempo
			local track = Instance.new("Frame")
			track.BackgroundColor3 = Color3.fromRGB(22, 16, 44)
			track.BorderSizePixel = 0
			track.Position = UDim2.fromOffset(8, 56)
			track.Size = UDim2.new(1, -16, 0, 6)
			track.Parent = slot
			local tc = Instance.new("UICorner")
			tc.CornerRadius = UDim.new(1, 0)
			tc.Parent = track
			local fill = Instance.new("Frame")
			fill.BackgroundColor3 = Color3.fromRGB(255, 190, 60)
			fill.BorderSizePixel = 0
			fill.Size = UDim2.fromScale(0, 1)
			fill.Parent = track
			tc:Clone().Parent = fill
			local total = (r and Eco.INCUBATE[r.tier]) or 60
			table.insert(incTimers, { label = t, fill = fill, at = it.hatchAt or 0, total = total })
			local tokens = state.hatchTokens or 0
			local b = Kit.button(slot, if tokens > 0 then "USAR (" .. tokens .. ")" else "NACER YA", Color3.fromRGB(240, 130, 40), 15)
			b.Position = UDim2.fromOffset(6, 66)
			b.Size = UDim2.fromOffset(SLOT_W - 12, 38)
			local id = it.id
			b.Activated:Connect(function()
				if (state.hatchTokens or 0) > 0 then
					act({ a = "hatchToken", id = id })
				else
					buyProduct("hatch", id)
				end
			end)
			if tokens == 0 then
				local pr = Kit.bevel(slot, Color3.fromRGB(60, 200, 110), true)
				pr.AnchorPoint = Vector2.new(0.5, 0)
				pr.Position = UDim2.new(0.5, 0, 1, -8)
				pr.Size = UDim2.fromOffset(58, 24)
				pr.ZIndex = 3
				local pt = Kit.text(pr, "R$" .. robuxOf("hatch"), 12, Color3.new(1, 1, 1), 1.6)
				pt.Size = UDim2.new(1, 0, 1, -2)
				pt.ZIndex = 4
			end
		end
	end
	if waiting >= 2 then
		local x = 12 + #eggs * (SLOT_W + 8)
		local b, bl = Kit.button(tray, "NACER\nTODOS", Color3.fromRGB(235, 80, 140), 17)
		b.Position = UDim2.fromOffset(x, 14)
		b.Size = UDim2.fromOffset(138, 108)
		local pr = Kit.bevel(tray, Color3.fromRGB(60, 200, 110), true)
		pr.Position = UDim2.fromOffset(x + 30, 100)
		pr.Size = UDim2.fromOffset(78, 26)
		pr.ZIndex = 3
		local pt = Kit.text(pr, "R$ " .. robuxOf("hatchAll"), 13, Color3.new(1, 1, 1), 1.6)
		pt.Size = UDim2.new(1, 0, 1, -2)
		pt.ZIndex = 4
		bl.Position = UDim2.fromOffset(8, -6)
		b.Activated:Connect(function()
			buyProduct("hatchAll")
		end)
	end
	incBar.Size = UDim2.fromOffset(trayW, 132)
end
stateRemote.OnClientEvent:Connect(function()
	task.defer(rebuildIncBar)
end)
task.spawn(function()
	while true do
		task.wait(0.5)
		local now = workspace:GetServerTimeNow()
		for _, tm in incTimers do
			local left = tm.at - now
			tm.label.Text = mmssShort(left)
			tm.fill.Size = UDim2.fromScale(math.clamp(1 - left / math.max(1, tm.total), 0.02, 1), 1)
		end
		incBar.Visible = not anyPanelOpen()
	end
end)

-- ===================================================================
-- BONO DE AMIGOS: jugar con amigos da +10% de monedas cada uno (máx. +30%).
-- El botón abre la invitación de Roblox.
-- ===================================================================
do
	local SocialService = game:GetService("SocialService")
	local holder = Instance.new("Frame")
	holder.Name = "FriendBoost"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(1, 0)
	holder.Position = UDim2.new(1, -16, 0, 178)
	holder.Size = UDim2.fromOffset(250, 52)
	holder.Parent = gui
	local b, lbl = Kit.button(holder, "Invita amigos: +10% c/u", Color3.fromRGB(60, 150, 240), 15)
	b.Size = UDim2.fromScale(1, 1)
	Kit.shine(b, 3)
	local bu = Kit.burst(holder, "+30%", Color3.fromRGB(255, 80, 120), 46)
	bu.Position = UDim2.fromOffset(216, -14)
	Kit.sway(bu, 10, 0.6)
	b.Activated:Connect(function()
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		if ok and can then
			pcall(function()
				SocialService:PromptGameInvite(player)
			end)
		else
			toast("Ahora no se pueden enviar invitaciones", MUTED)
		end
	end)
	local function refresh()
		local n = (state and state.friends) or 0
		if n > 0 then
			lbl.Text = string.format("Amigos: +%d%% monedas", math.min(n, 3) * 10)
			b.ImageColor3 = Color3.fromRGB(60, 190, 105)
		else
			lbl.Text = "Invita amigos: +10% c/u"
			b.ImageColor3 = Color3.fromRGB(60, 150, 240)
		end
	end
	stateRemote.OnClientEvent:Connect(function()
		task.defer(refresh)
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			holder.Visible = not anyPanelOpen() and state ~= nil and (state.tut or 1) > #Eco.TUTORIAL
		end
	end)
end

-- ===================================================================
-- RECORDATORIOS PARA VOLVER: premio de mañana y Fin de Semana Estelar
-- ===================================================================
do
	local function chipFrame(name: string): (Frame, ImageButton, ImageLabel, TextLabel, TextLabel)
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromOffset(260, 58)
		f.Parent = gui
		local b = Instance.new("ImageButton")
		b.BackgroundTransparency = 1
		b.Image = UiArt.card
		b.ScaleType = Enum.ScaleType.Slice
		b.SliceCenter = Rect.new(28, 28, 100, 100)
		b.SliceScale = 0.45
		b.Size = UDim2.fromScale(1, 1)
		b:SetAttribute("Polished", true)
		b.Parent = f
		local ic = icon(b, UiArt.calendar, 44, 8, 7)
		local t1 = Kit.text(b, "", 16, Color3.new(1, 1, 1), 2)
		t1.Position = UDim2.fromOffset(60, 6)
		t1.Size = UDim2.fromOffset(190, 22)
		t1.TextXAlignment = Enum.TextXAlignment.Left
		t1.TextScaled = true
		local c1 = Instance.new("UITextSizeConstraint")
		c1.MaxTextSize = 16
		c1.Parent = t1
		local t2 = Kit.text(b, "", 12, Color3.fromRGB(240, 236, 255), 1.4)
		t2.Position = UDim2.fromOffset(60, 30)
		t2.Size = UDim2.fromOffset(190, 20)
		t2.TextXAlignment = Enum.TextXAlignment.Left
		t2.TextScaled = true
		local c2 = Instance.new("UITextSizeConstraint")
		c2.MaxTextSize = 12
		c2.Parent = t2
		return f, b, ic, t1, t2
	end
	-- premio diario: si ya lo cobraste, qué te toca mañana; si no, aviso para cobrarlo
	local dayF, dayB, dayIc, dayT1, dayT2 = chipFrame("TomorrowChip")
	dayF.AnchorPoint = Vector2.new(0, 1)
	dayF.Position = UDim2.new(0, 92, 1, -22)
	dayB.Activated:Connect(function()
		local ho = pg:FindFirstChild("HudOpen") :: BindableEvent?
		if ho then ho:Fire("weekly") end
	end)
	-- fin de semana
	local wkF, wkB, wkIc, wkT1, wkT2 = chipFrame("WeekendChip")
	wkF.AnchorPoint = Vector2.new(0, 1)
	wkF.Position = UDim2.new(0, 362, 1, -22)
	wkIc.Image = UiArt.dice
	local function prizeName(p: any): string
		if not p then return "" end
		if p.pet then
			local e = Rarities.species(p.pet.sp) :: any
			return if e then e.creature else "Mascota"
		end
		if p.egg then return "Huevo " .. Rarities.byId[p.egg].name end
		if p.potion then return "Pociones" end
		return "★ Monedas"
	end
	local function short(sec: number): string
		sec = math.max(0, math.floor(sec))
		local d = sec // 86400
		local h = (sec % 86400) // 3600
		local m = (sec % 3600) // 60
		if d > 0 then return d .. " d " .. h .. " h" end
		if h > 0 then return h .. " h " .. m .. " min" end
		return m .. " min"
	end
	task.spawn(function()
		while true do
			task.wait(1)
			local playing = state ~= nil and (state.tut or 1) > #Eco.TUTORIAL and not anyPanelOpen()
			dayF.Visible = playing and state.week ~= nil
			wkF.Visible = playing
			if not playing then continue end
			local now = workspace:GetServerTimeNow()
			local w = state.week
			if w then
				if w.claimed then
					local nextDay = (w.day % 7) + 1
					dayB.ImageColor3 = Color3.fromRGB(70, 56, 130)
					dayT1.Text = "Mañana: día " .. nextDay
					dayT2.Text = prizeName(Eco.WEEKLY[nextDay]) .. " · en " .. short(86400 - (os.time() % 86400))
				else
					dayB.ImageColor3 = Color3.fromRGB(230, 90, 70)
					dayT1.Text = "¡Tu premio diario!"
					dayT2.Text = "Día " .. tostring(w.day) .. ": " .. prizeName(Eco.WEEKLY[w.day])
				end
			end
			if Eco.weekendActive(now) then
				wkB.ImageColor3 = Color3.fromRGB(60, 180, 100)
				wkT1.Text = "Fin de Semana Estelar"
				wkT2.Text = "Suerte x" .. Eco.WEEKEND_LUCK .. " para todos · " .. short(Eco.weekendEnds(now) - now)
			else
				wkB.ImageColor3 = Color3.fromRGB(56, 46, 100)
				wkT1.Text = "Fin de Semana Estelar"
				wkT2.Text = "Suerte x" .. Eco.WEEKEND_LUCK .. " en " .. short(Eco.weekendStarts(now) - now)
			end
		end
	end)
end
