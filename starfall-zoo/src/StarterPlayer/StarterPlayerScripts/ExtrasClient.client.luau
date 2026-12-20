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
type Panel = { frame: Frame, body: ScrollingFrame, sub: TextLabel, footer: Frame, render: (() -> ())? }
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
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.Visible = false
	corner(f, 18)
	stroke(f, accent, 3)
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(w or 900, h or 600)
	size.MinSize = Vector2.new(320, 300)
	size.Parent = f
	local fg = Instance.new("UIGradient")
	fg.Color = ColorSequence.new(Color3.fromRGB(48, 40, 100), Color3.fromRGB(18, 15, 40))
	fg.Rotation = 90
	fg.Parent = f
	local header = Instance.new("Frame")
	header.Position = UDim2.fromOffset(8, 8)
	header.Size = UDim2.new(1, -16, 0, 62)
	header.BackgroundColor3 = accent
	corner(header, 14)
	header.Parent = f
	local hg = Instance.new("UIGradient")
	hg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170))
	hg.Rotation = 90
	hg.Parent = header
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
	local title = label(f, titleText, 28, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	title.Position = UDim2.fromOffset(24, 12)
	title.Size = UDim2.new(1, -90, 0, 32)
	title.ZIndex = 2
	local ts = Instance.new("UIStroke")
	ts.Color = accent:Lerp(Color3.new(0, 0, 0), 0.65)
	ts.Thickness = 2.5
	ts.Parent = title
	local sub = label(f, "", 14, Color3.new(1, 1, 1))
	sub.Position = UDim2.fromOffset(24, 44)
	sub.Size = UDim2.new(1, -90, 0, 20)
	sub.ZIndex = 2
	sub.TextTruncate = Enum.TextTruncate.AtEnd
	local close = button(f, "X", Color3.fromRGB(235, 70, 95), Color3.new(1, 1, 1))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -18, 0, 18)
	close.Size = UDim2.fromOffset(42, 42)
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
	body.Position = UDim2.fromOffset(22, 80)
	body.Size = UDim2.new(1, -44, 1, -150)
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
local social = makePanel("social", "👥 Astronautas", BLUE)
local thumbs: { [number]: string } = {}
social.render = function()
	clearBody(social)
	social.sub.Text = string.format("Tu corral tiene ❤ %d me gusta  •  Dale me gusta a los demás (1 por día)", if state then state.likes or 0 else 0)
	local others = {}
	for _, pl in Players:GetPlayers() do
		if pl ~= player then table.insert(others, pl) end
	end
	table.sort(others, function(a, b) return a.DisplayName < b.DisplayName end)
	if #others == 0 then
		local c = card(social.body, 120)
		local l = label(c, "Estás solo en este servidor por ahora.\n¡Invita a tus amigos para visitar corrales e intercambiar mascotas!", 17, MUTED, Enum.Font.FredokaOne)
		l.Size = UDim2.new(1, -30, 1, 0)
		l.Position = UDim2.fromOffset(15, 0)
		l.TextXAlignment = Enum.TextXAlignment.Center
		return
	end
	for i, pl in others do
		local c = card(social.body, 92)
		c.LayoutOrder = i
		local img = Instance.new("ImageLabel")
		img.BackgroundColor3 = Color3.fromRGB(60, 50, 110)
		img.Position = UDim2.fromOffset(12, 12)
		img.Size = UDim2.fromOffset(68, 68)
		corner(img, 34)
		img.Parent = c
		if thumbs[pl.UserId] then
			img.Image = thumbs[pl.UserId]
		else
			task.spawn(function()
				local ok, url = pcall(Players.GetUserThumbnailAsync, Players, pl.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
				if ok then
					thumbs[pl.UserId] = url
					img.Image = url
				end
			end)
		end
		local name = label(c, pl.DisplayName, 20, TEXT, Enum.Font.FredokaOne)
		name.Position = UDim2.fromOffset(92, 14)
		name.Size = UDim2.new(1, -420, 0, 26)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local info = label(c, string.format("❤ %d   🌟 Renacer %d", (pl:GetAttribute("Likes") :: number?) or 0, (pl:GetAttribute("Rebirths") :: number?) or 0), 15, MUTED)
		info.Position = UDim2.fromOffset(92, 46)
		info.Size = UDim2.new(1, -420, 0, 22)
		local visit = button(c, "🏠 Visitar", Color3.fromRGB(30, 180, 200))
		visit.AnchorPoint = Vector2.new(1, 0.5)
		visit.Position = UDim2.new(1, -230, 0.5, 0)
		visit.Size = UDim2.fromOffset(104, 48)
		visit.Activated:Connect(function()
			act({ a = "tp", where = "visit", uid = pl.UserId })
			closeAll()
		end)
		local like = button(c, "❤", PINK, Color3.new(1, 1, 1))
		like.AnchorPoint = Vector2.new(1, 0.5)
		like.Position = UDim2.new(1, -168, 0.5, 0)
		like.Size = UDim2.fromOffset(54, 48)
		like.TextSize = 22
		like.Activated:Connect(function()
			act({ a = "like", uid = pl.UserId })
			like.Rotation = -12
			TweenService:Create(like, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
		end)
		local trade = button(c, "🤝 Intercambiar", GOLD)
		trade.AnchorPoint = Vector2.new(1, 0.5)
		trade.Position = UDim2.new(1, -12, 0.5, 0)
		trade.Size = UDim2.fromOffset(148, 48)
		trade.Activated:Connect(function()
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
local shop = makePanel("passes", "💎 Pases y códigos", Color3.fromRGB(40, 200, 120))
local codeBox: TextBox? = nil
shop.render = function()
	clearBody(shop)
	shop.sub.Text = "Los pases son para siempre. Los códigos se usan una vez."
	-- códigos arriba (es lo que más usan)
	local cc = card(shop.body, 86, GOLD)
	cc.LayoutOrder = 0
	local cl = label(cc, "🎟 Código", 20, GOLD, Enum.Font.FredokaOne)
	cl.Position = UDim2.fromOffset(16, 8)
	cl.Size = UDim2.fromOffset(200, 26)
	local box = Instance.new("TextBox")
	box.PlaceholderText = "Escribe un código…"
	box.Text = ""
	box.ClearTextOnFocus = false
	box.Font = Enum.Font.FredokaOne
	box.TextSize = 18
	box.TextColor3 = TEXT
	box.PlaceholderColor3 = MUTED
	box.BackgroundColor3 = Color3.fromRGB(20, 16, 40)
	box.Position = UDim2.fromOffset(16, 38)
	box.Size = UDim2.new(1, -170, 0, 40)
	corner(box, 10)
	stroke(box, Color3.fromRGB(110, 90, 200), 2)
	box.Parent = cc
	codeBox = box
	local go = button(cc, "Canjear", GOLD)
	go.AnchorPoint = Vector2.new(1, 0)
	go.Position = UDim2.new(1, -14, 0, 36)
	go.Size = UDim2.fromOffset(130, 44)
	local function send()
		if box.Text ~= "" then
			act({ a = "code", code = box.Text })
		end
	end
	go.Activated:Connect(send)
	box.FocusLost:Connect(function(enter)
		if enter then send() end
	end)
	for i, ps in Eco.PASSES do
		local owned = state and state.passes and state.passes[ps.id]
		local c = card(shop.body, 84, if owned then GREEN else nil)
		c.LayoutOrder = i
		local ic = label(c, ps.icon, 40, TEXT)
		ic.Position = UDim2.fromOffset(14, 0)
		ic.Size = UDim2.fromOffset(56, 84)
		ic.TextXAlignment = Enum.TextXAlignment.Center
		local n = label(c, ps.name, 20, TEXT, Enum.Font.FredokaOne)
		n.Position = UDim2.fromOffset(80, 12)
		n.Size = UDim2.new(1, -250, 0, 26)
		local d = label(c, ps.desc, 14, MUTED)
		d.Position = UDim2.fromOffset(80, 40)
		d.Size = UDim2.new(1, -250, 0, 36)
		local b = button(c, if owned then "✔ Tuyo" elseif ps.passId > 0 then "Comprar" else "Pronto", if owned then GREEN elseif ps.passId > 0 then GOLD else Color3.fromRGB(70, 62, 110), if owned or ps.passId > 0 then nil else MUTED)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -14, 0.5, 0)
		b.Size = UDim2.fromOffset(140, 48)
		b.Activated:Connect(function()
			if not owned and ps.passId > 0 then
				MarketplaceService:PromptGamePassPurchase(player, ps.passId)
			end
		end)
	end
end
local passBtn = railButton("Pases")
passBtn.Activated:Connect(function() openPanel("passes") end)

-- ===================================================================
-- LOGROS
-- ===================================================================
local achP = makePanel("ach", "🏅 Logros", Color3.fromRGB(230, 150, 30))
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
	clearBody(achP)
	if not state then return end
	local done = 0
	for _, a in Eco.ACHIEVEMENTS do
		if (state.ach or {})[a.id] then done += 1 end
	end
	achP.sub.Text = string.format("Completados %d/%d  •  Cada logro da un premio", done, #Eco.ACHIEVEMENTS)
	local list = table.clone(Eco.ACHIEVEMENTS)
	local function order(a: any): number
		local claimed = (state.ach or {})[a.id]
		local ready = (state.stats[a.stat] or 0) >= a.goal
		return if ready and not claimed then 0 elseif claimed then 2 else 1
	end
	table.sort(list, function(a, b)
		local oa, ob = order(a), order(b)
		if oa ~= ob then return oa < ob end
		return (state.stats[a.stat] or 0) / a.goal > (state.stats[b.stat] or 0) / b.goal
	end)
	for i, a in list do
		local have = state.stats[a.stat] or 0
		local claimed = (state.ach or {})[a.id]
		local ready = have >= a.goal and not claimed
		local c = card(achP.body, 92, if ready then GOLD elseif claimed then GREEN else nil)
		c.LayoutOrder = i
		if claimed then c.BackgroundTransparency = 0.35 end
		local ic = label(c, a.icon, 36, TEXT)
		ic.Position = UDim2.fromOffset(10, 0)
		ic.Size = UDim2.fromOffset(56, 92)
		ic.TextXAlignment = Enum.TextXAlignment.Center
		local n = label(c, a.name, 19, if ready then GOLD else TEXT, Enum.Font.FredokaOne)
		n.Position = UDim2.fromOffset(72, 8)
		n.Size = UDim2.new(1, -240, 0, 24)
		local d = label(c, a.desc .. "   → " .. prizeText(a), 13, MUTED)
		d.Position = UDim2.fromOffset(72, 32)
		d.Size = UDim2.new(1, -240, 0, 30)
		local b = bar(c, have / a.goal, if claimed then GREEN else GOLD)
		b.Position = UDim2.fromOffset(72, 68)
		b.Size = UDim2.new(1, -240, 0, 12)
		local num = label(c, string.format("%s/%s", Eco.format(math.min(have, a.goal)), Eco.format(a.goal)), 12, MUTED)
		num.AnchorPoint = Vector2.new(1, 0)
		num.Position = UDim2.new(1, -164, 0, 62)
		num.Size = UDim2.fromOffset(90, 22)
		num.TextXAlignment = Enum.TextXAlignment.Right
		local btn = button(c, if claimed then "✔ Listo" elseif ready then "¡RECLAMAR!" else "En camino", if claimed then GREEN elseif ready then GOLD else Color3.fromRGB(70, 62, 110), if claimed or ready then nil else MUTED)
		btn.AnchorPoint = Vector2.new(1, 0.5)
		btn.Position = UDim2.new(1, -12, 0.5, 0)
		btn.Size = UDim2.fromOffset(140, 50)
		btn.Activated:Connect(function()
			if ready then act({ a = "ach", id = a.id }) end
		end)
	end
end
local achBtn = railButton("Logros")
local achDot = dot(achBtn)
achBtn.Activated:Connect(function() openPanel("ach") end)

-- ===================================================================
-- RENACER
-- ===================================================================
local reb = makePanel("rebirth", "🌟 Renacer", Color3.fromRGB(160, 80, 240), 760, 600)
local armedReb = 0
reb.render = function()
	clearBody(reb)
	if not state then return end
	local n = state.reb or 0
	local cost = state.rebCost or Eco.rebirthCost(n)
	reb.sub.Text = string.format("Has renacido %d %s", n, if n == 1 then "vez" else "veces")
	local top = card(reb.body, 150, Color3.fromRGB(190, 120, 255))
	top.LayoutOrder = 1
	local big = label(top, string.format("Renacer %d  →  %d", n, n + 1), 30, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	big.Position = UDim2.fromOffset(0, 10)
	big.Size = UDim2.new(1, 0, 0, 36)
	big.TextXAlignment = Enum.TextXAlignment.Center
	local gain = label(top, string.format("Monedas x%s  →  x%s\nSuerte x%s  →  x%s", tostring(Eco.rebirthMult(n)), tostring(Eco.rebirthMult(n + 1)), tostring(Eco.rebirthLuck(n)), tostring(Eco.rebirthLuck(n + 1))), 20, GOLD, Enum.Font.FredokaOne)
	gain.Position = UDim2.fromOffset(0, 52)
	gain.Size = UDim2.new(1, 0, 0, 54)
	gain.TextXAlignment = Enum.TextXAlignment.Center
	local coins = (player:FindFirstChild("leaderstats") and (player :: any).leaderstats:FindFirstChild("Monedas") and (player :: any).leaderstats.Monedas.Value) or 0
	local b = bar(top, coins / cost, GOLD)
	b.Position = UDim2.new(0, 30, 0, 114)
	b.Size = UDim2.new(1, -60, 0, 22)
	local bl = label(b, string.format("★ %s / %s", Eco.format(math.min(coins, cost)), Eco.format(cost)), 15, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	bl.Size = UDim2.fromScale(1, 1)
	bl.TextXAlignment = Enum.TextXAlignment.Center
	bl.ZIndex = 3
	local keep = card(reb.body, 96, GREEN)
	keep.LayoutOrder = 2
	local k1 = label(keep, "✔ Te quedas con: tus mascotas, huevos, armas, corral, mochila e Índice", 16, GREEN, Enum.Font.FredokaOne)
	k1.Position = UDim2.fromOffset(16, 8)
	k1.Size = UDim2.new(1, -32, 0, 40)
	local k2 = label(keep, "✖ Vuelven a cero: tus monedas y las mejoras (menos la mochila)", 16, RED, Enum.Font.FredokaOne)
	k2.Position = UDim2.fromOffset(16, 50)
	k2.Size = UDim2.new(1, -32, 0, 40)
	local extra = card(reb.body, 54)
	extra.LayoutOrder = 3
	local e1 = label(extra, string.format("🐾 Cada 2 renacimientos: +1 compañero (ahora %d)", state.equipMax or 3), 15, MUTED, Enum.Font.FredokaOne)
	e1.Position = UDim2.fromOffset(16, 0)
	e1.Size = UDim2.new(1, -32, 1, 0)
	for _, c in reb.footer:GetChildren() do
		if c:IsA("GuiButton") then c:Destroy() end
	end
	local can = coins >= cost
	local go = button(reb.footer, if can then "🌟 ¡RENACER!" else "Te faltan ★" .. Eco.format(cost - coins), if can then Color3.fromRGB(190, 120, 255) else Color3.fromRGB(70, 62, 110), if can then Color3.new(1, 1, 1) else MUTED)
	go.Size = UDim2.fromOffset(300, 48)
	go.TextSize = 20
	go.Activated:Connect(function()
		if not can then return end
		if os.clock() - armedReb < 3 then
			act({ a = "rebirth" })
			armedReb = 0
		else
			armedReb = os.clock()
			go.Text = "¿Seguro? Toca otra vez"
		end
	end)
end
local rebBtn = railButton("Renacer")
local rebDot = dot(rebBtn)
rebBtn.Activated:Connect(function() openPanel("rebirth") end)

-- ===================================================================
-- HUEVO DE EVENTO
-- ===================================================================
local evP = makePanel("event", "🎄 " .. Eco.EVENT.name, Eco.EVENT.color, 900, 600)
local function timeLeft(sec: number): string
	sec = math.max(0, math.floor(sec))
	local d = sec // 86400
	local h = (sec % 86400) // 3600
	local m = (sec % 3600) // 60
	if d > 0 then return string.format("%dd %dh", d, h) end
	return string.format("%dh %dm", h, m)
end
evP.render = function()
	clearBody(evP, "grid")
	evP.sub.Text = "Solo por tiempo limitado • Termina en " .. timeLeft(Eco.EVENT.ends - os.time())
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(196, 290)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.Parent = evP.body
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.Parent = evP.body
	for i, s in Eco.EVENT.species do
		local e = Rarities.species(s.key) :: any
		local r = Rarities.byId[s.r]
		local c = Instance.new("Frame")
		c.LayoutOrder = i
		c.BackgroundColor3 = BG2
		corner(c, 16)
		stroke(c, r.color, 3)
		c.Parent = evP.body
		local stage = Instance.new("Frame")
		stage.Position = UDim2.fromOffset(8, 8)
		stage.Size = UDim2.new(1, -16, 0, 160)
		stage.BackgroundColor3 = r.color:Lerp(Color3.new(0, 0, 0), 0.55)
		corner(stage, 12)
		stage.Parent = c
		local vp = petView(stage, s.key, 160)
		vp.AnchorPoint = Vector2.new(0.5, 0)
		vp.Position = UDim2.fromScale(0.5, 0)
		local n = label(c, if e then e.creature else s.key, 19, TEXT, Enum.Font.FredokaOne)
		n.Position = UDim2.fromOffset(10, 174)
		n.Size = UDim2.new(1, -20, 0, 24)
		n.TextXAlignment = Enum.TextXAlignment.Center
		local rn = label(c, r.name, 15, r.color, Enum.Font.FredokaOne)
		rn.Position = UDim2.fromOffset(10, 198)
		rn.Size = UDim2.new(1, -20, 0, 20)
		rn.TextXAlignment = Enum.TextXAlignment.Center
		local pct = label(c, string.format("%d%%", math.floor(s.chance * 100 + 0.5)), 30, GOLD, Enum.Font.FredokaOne)
		pct.Position = UDim2.fromOffset(10, 222)
		pct.Size = UDim2.new(1, -20, 0, 34)
		pct.TextXAlignment = Enum.TextXAlignment.Center
		local got = label(c, "Solo en este huevo", 13, MUTED)
		got.Position = UDim2.fromOffset(10, 258)
		got.Size = UDim2.new(1, -20, 0, 20)
		got.TextXAlignment = Enum.TextXAlignment.Center
	end
	for _, c in evP.footer:GetChildren() do
		if c:IsA("GuiButton") then c:Destroy() end
	end
	local buy = button(evP.footer, string.format("🎁 Comprar huevo  ★%s", Eco.format(Eco.EVENT.price)), Eco.EVENT.color, Color3.new(1, 1, 1))
	buy.Size = UDim2.fromOffset(320, 48)
	buy.TextSize = 20
	buy.Activated:Connect(function()
		act({ a = "buyEvent" })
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
local trade = makePanel("trade", "🤝 Intercambio", GOLD, 900, 600)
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
		local e = label(f, "🥚", 38, TEXT)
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
local readyBtn = button(trade.footer, "✔ Listo", GREEN)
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
	trade.sub.Text = "Con " .. tostring(tradeState.other) .. "  •  Si alguien cambia algo, los dos tienen que volver a poner Listo"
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
	;((mineBox.Parent :: Frame):FindFirstChild("Title") :: TextLabel).Text = "Tú ofreces" .. (if tradeState.readyMe then "  ✔ LISTO" else "")
	;((theirsBox.Parent :: Frame):FindFirstChild("Title") :: TextLabel).Text = tostring(tradeState.other) .. " ofrece" .. (if tradeState.readyThem then "  ✔ LISTO" else "")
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
	readyBtn.Text = if tradeState.readyMe then "Esperando…" else "✔ Listo"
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
local reqYes = button(req, "✔ Aceptar", GREEN)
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
local podTitle = label(podium, "💥 Quién más ayuda", 15, Color3.fromRGB(255, 170, 90), Enum.Font.FredokaOne)
podTitle.Position = UDim2.fromOffset(12, 6)
podTitle.Size = UDim2.new(1, -24, 0, 20)
local podRows: { TextLabel } = {}
local MEDALS = { "🥇", "🥈", "🥉" }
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
		bigModal("✨ ¡Fusión!", {
			string.format("%s ahora es %s", n.name, Eco.stars(n.lv)),
			string.format("Produce x%s más y es más grande", tostring(Eco.STAR_MULT[n.lv] or 1)),
		}, "¡Genial!", if r then r.color else PINK)
	elseif kind == "equipped" then
		toast("🐾 " .. n.name .. " ahora te acompaña", BLUE)
	elseif kind == "rebirth" then
		closeAll()
		bigModal("🌟 ¡Renaciste!", {
			string.format("Renacer %d", n.n),
			string.format("Monedas x%s para siempre", tostring(n.mult)),
			string.format("Suerte x%s para siempre", tostring(n.luck)),
		}, "¡A jugar!", Color3.fromRGB(190, 120, 255))
	elseif kind == "code" then
		toast(n.text, if n.ok then GREEN else RED, n.ok)
		if n.ok and codeBox then codeBox.Text = "" end
	elseif kind == "ach" then
		toast(string.format("%s Logro «%s» reclamado", n.icon or "🏅", n.name), GOLD, true)
	elseif kind == "liked" then
		toast(string.format("❤ ¡A %s le gusta tu corral! (%d)", n.name, n.likes), PINK, true)
	elseif kind == "likeSent" then
		toast("❤ Le diste me gusta al corral de " .. n.name, PINK)
	elseif kind == "eventEgg" then
		toast("🎁 ¡" .. Eco.EVENT.name .. " a tu mochila! Ponlo en una incubadora", Eco.EVENT.color, true)
	elseif kind == "pass" then
		toast("💎 ¡Gracias! Ya tienes " .. n.name, GREEN, true)
	elseif kind == "tip" then
		toast("📸 Un turista dejó una propina: ★" .. Eco.format(n.coins), GOLD)
	elseif kind == "info" then
		toast(n.text, BLUE)
	elseif kind == "tradeReq" then
		reqFrom = n.from
		reqText.Text = string.format("🤝 %s quiere intercambiar contigo", n.name)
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
			evP.sub.Text = "Solo por tiempo limitado • Termina en " .. timeLeft(Eco.EVENT.ends - os.time())
		end
		if evBtn and not Eco.eventActive(os.time()) then
			evBtn:Destroy()
			evBtn = nil
		end
	end
end)
