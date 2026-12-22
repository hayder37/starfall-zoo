--!strict
-- Estilo general de la interfaz (estilo juego de mascotas de Roblox):
-- * Menú: baldosas 3D con borde oscuro grueso, ícono dibujado que sobresale, brillo que pasa,
--   el ícono flota, se hunden al tocarlas y sueltan chispas; las que tienen aviso se mueven y brillan.
-- * Botones: borde oscuro, brillo arriba, texto blanco con contorno, crecen al pasar el mouse,
--   se aplastan al tocar y hacen "clic". Los botones importantes tienen un destello que pasa.
-- * Paneles: aparecen con rebote y el fondo se desenfoca.
-- * Monedas: cuando ganas, vuelan monedas hasta tu contador.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local SKIP = { Freecam = true, TouchGui = true, BubbleChat = true, Chat = true, CoinFx = true }

-- ===== Arte (íconos dibujados para el juego) =====
local function aid(n: number): string
	return "rbxassetid://" .. tostring(n)
end
local ART = {
	dice = aid(118835167059304), book = aid(131553253209602), paw = aid(124151936386217), bolt = aid(119126236918024),
	dome = aid(108388473731139), egg = aid(75384880894092), social = aid(112905944853116), scroll = aid(130707607889687),
	calendar = aid(122717582129074), wheel = aid(111392984531702), trophy = aid(73473927216611), rebirth = aid(83595062597756),
	tree = aid(119216269220514), gift = aid(126056792475097), gem = aid(114890641095828), coin = aid(94649357639221),
	spark = aid(88061471386428), rays = aid(118194342959491), ticket = aid(94899476794356),
}
local ICON_IMG = {
	["Probabilidades"] = ART.dice, ["Índice"] = ART.book, ["Mascotas"] = ART.paw, ["Mejoras"] = ART.bolt,
	["Ir al centro"] = ART.dome, ["Mercado"] = ART.egg, ["Misiones"] = ART.scroll, ["Regalos"] = ART.gift,
	["Semanal"] = ART.calendar, ["Ruleta"] = ART.wheel, ["Social"] = ART.social, ["Pases"] = ART.gem,
	["Logros"] = ART.trophy, ["Renacer"] = ART.rebirth, ["Evento"] = ART.tree, ["Pase"] = ART.ticket,
}

-- ===== Sonidos =====
local function makeSound(id: string, vol: number, speed: number?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.PlaybackSpeed = speed or 1
	s.Parent = SoundService
	return s
end
local sClick = makeSound("rbxassetid://94168405086729", 0.35, 1.25)
local sOpen = makeSound("rbxassetid://81200237742121", 0.22, 1.1)
local sCoin = makeSound("rbxassetid://95053890471316", 0.25, 1.6)
local lastClick = 0
local function playClick()
	local now = os.clock()
	if now - lastClick < 0.06 then return end
	lastClick = now
	SoundService:PlayLocalSound(sClick)
end

local RAIL_COLORS = {
	["Probabilidades"] = Color3.fromRGB(140, 90, 255),
	["Índice"] = Color3.fromRGB(60, 140, 255),
	["Mascotas"] = Color3.fromRGB(45, 190, 105),
	["Mejoras"] = Color3.fromRGB(255, 140, 40),
	["Regalos"] = Color3.fromRGB(255, 80, 150),
	["Ir al centro"] = Color3.fromRGB(30, 185, 210),
	["Mi corral"] = Color3.fromRGB(30, 185, 210),
	["Mercado"] = Color3.fromRGB(245, 175, 30),
	["Misiones"] = Color3.fromRGB(40, 180, 150),
	["Semanal"] = Color3.fromRGB(255, 95, 70),
	["Ruleta"] = Color3.fromRGB(215, 60, 200),
	["Social"] = Color3.fromRGB(60, 140, 235),
	["Pases"] = Color3.fromRGB(40, 200, 130),
	["Logros"] = Color3.fromRGB(240, 160, 30),
	["Renacer"] = Color3.fromRGB(160, 80, 240),
	["Evento"] = Color3.fromRGB(225, 50, 70),
	["Pase"] = Color3.fromRGB(120, 90, 255),
}
local ORDER = { "Mercado", "Mascotas", "Índice", "Mejoras", "Probabilidades", "Ir al centro", "Regalos", "Misiones", "Semanal", "Ruleta", "Logros", "Social", "Pase", "Pases", "Renacer", "Evento" }
local RIGHT = { ["Misiones"] = true, ["Regalos"] = true, ["Semanal"] = true, ["Ruleta"] = true, ["Logros"] = true }
local BOTTOM = { ["Social"] = true, ["Pase"] = true, ["Pases"] = true, ["Renacer"] = true, ["Evento"] = true }
local ICONS = {
	["Probabilidades"] = "🎲", ["Índice"] = "📖", ["Mascotas"] = "🐾", ["Mejoras"] = "⚡",
	["Regalos"] = "🎁", ["Ir al centro"] = "🏠", ["Mercado"] = "🥚", ["Misiones"] = "📜",
	["Semanal"] = "📅", ["Ruleta"] = "🎰",
	["Social"] = "👥", ["Pases"] = "💎", ["Logros"] = "🏅", ["Renacer"] = "🌟", ["Evento"] = "🎄",
}
local CAPTIONS = { ["Pases"] = "Tienda R$", ["Mercado"] = "Tienda", ["Ir al centro"] = "Mi corral", ["Probabilidades"] = "Suerte" }

local function uiScale(): number
	local h = camera.ViewportSize.Y
	-- más grande que antes: los paneles y botones llaman más la atención
	if h < 520 then
		return 0.66
	elseif h < 760 then
		return 0.78
	end
	return 0.9
end

-- las ventanas que se abren con los botones van aún más grandes que el resto
local function isPanelFrame(c: Instance): boolean
	return c:IsA("Frame") and (c.Name:match("Panel$") ~= nil) and c.AnchorPoint == Vector2.new(0.5, 0.5)
end
local function scaleFor(c: Instance): number
	local base = uiScale()
	if isPanelFrame(c) then
		local h = camera.ViewportSize.Y
		return math.min(base * 1.16, (h - 40) / 640)
	end
	return base
end
local function darker(c: Color3, k: number): Color3
	return Color3.new(c.R * k, c.G * k, c.B * k)
end
local function lum(c: Color3): number
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end
local function corner(p: Instance, r: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = r
	c.Parent = p
end

local function isRail(b: Instance): boolean
	if b:GetAttribute("Styled") == true then
		return true
	end
	return b:IsA("TextButton") and b.AnchorPoint.X == 0 and b.Position.X.Offset == 20 and b.Position.X.Scale == 0
end

local function railKey(b: TextButton): string
	if b.Text == "Mi corral" or b.Text == "Mi cúpula" then
		return "Ir al centro"
	end
	return b.Text
end

-- ===== Chispas (cuando tocas algo) =====
local function sparkBurst(parent: GuiObject, at: UDim2, n: number, color: Color3?)
	for k = 1, n do
		local s = Instance.new("ImageLabel")
		s.BackgroundTransparency = 1
		s.Image = ART.spark
		s.ImageColor3 = color or Color3.fromRGB(255, 240, 160)
		s.AnchorPoint = Vector2.new(0.5, 0.5)
		s.Position = at
		local size = math.random(10, 18)
		s.Size = UDim2.fromOffset(size, size)
		s.ZIndex = 20
		s.Parent = parent
		local a = (k / n) * math.pi * 2 + math.random() * 0.5
		local dist = math.random(26, 46)
		local goal = UDim2.new(at.X.Scale, at.X.Offset + math.cos(a) * dist, at.Y.Scale, at.Y.Offset + math.sin(a) * dist)
		TweenService:Create(s, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = goal, Rotation = math.random(-180, 180), ImageTransparency = 1, Size = UDim2.fromOffset(4, 4),
		}):Play()
		task.delay(0.5, function() s:Destroy() end)
	end
end

-- ===== Menú: baldosas 3D =====
type Rail = { b: TextButton, face: Frame, lip: Frame, icon: GuiObject, glint: UIGradient, rays: ImageLabel, scale: UIScale, seed: number, hover: boolean, press: boolean, wiggleAt: number }
local rails: { TextButton } = {}
local railInfo: { [TextButton]: Rail } = {}

local LIP = 5 -- alto del "canto" de la baldosa (se ve 3D)

local function styleRail(b: TextButton)
	if b:GetAttribute("Styled") then return end
	b:SetAttribute("Styled", true)
	table.insert(rails, b)
	b.TextTransparency = 1 -- el texto real lo usan los scripts; se muestra con ícono + nombre
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.ClipsDescendants = false
	for _, c in b:GetChildren() do
		if c:IsA("UIStroke") or c:IsA("UIGradient") or c.Name == "Shine" or c.Name == "Icon" or c.Name == "Caption" then
			c:Destroy()
		end
	end
	local col = Color3.fromRGB(120, 100, 200)
	local outline = darker(col, 0.3)
	-- sin baldosa: un halo redondo translúcido detrás del ícono (separa del fondo sin parecer un botón)
	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.AnchorPoint = Vector2.new(0.5, 0.5)
	lip.Position = UDim2.fromScale(0.5, 0.4)
	lip.Size = UDim2.fromScale(0.86, 0.86)
	lip.BackgroundColor3 = Color3.fromRGB(14, 10, 34)
	lip.BackgroundTransparency = 0.45
	lip.BorderSizePixel = 0
	lip.ZIndex = 1
	corner(lip, UDim.new(1, 0))
	local ls = Instance.new("UIStroke")
	ls.Thickness = 2.5
	ls.Transparency = 0.25
	ls.Color = outline
	ls.Parent = lip
	lip.Parent = b
	-- etiqueta: píldora de color con el nombre
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.AnchorPoint = Vector2.new(0.5, 1)
	face.Position = UDim2.new(0.5, 0, 1, 2)
	face.Size = UDim2.new(1.08, 0, 0.3, 0)
	face.BorderSizePixel = 0
	face.ZIndex = 4
	face.ClipsDescendants = true
	corner(face, UDim.new(1, 0))
	local fg = Instance.new("UIGradient")
	fg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 185, 205))
	fg.Rotation = 90
	fg.Parent = face
	local fs = Instance.new("UIStroke")
	fs.Thickness = 2.5
	fs.Color = outline
	fs.Parent = face
	face.Parent = b
	-- destello que cruza la etiqueta
	local glintF = Instance.new("Frame")
	glintF.Name = "Glint"
	glintF.BackgroundColor3 = Color3.new(1, 1, 1)
	glintF.BorderSizePixel = 0
	glintF.Size = UDim2.fromScale(1, 1)
	glintF.ZIndex = 4
	local glint = Instance.new("UIGradient")
	glint.Rotation = 25
	glint.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.35),
		NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
	})
	glint.Offset = Vector2.new(-1, 0)
	glint.Parent = glintF
	glintF.Parent = face
	-- rayos (solo cuando hay algo para reclamar)
	local rays = Instance.new("ImageLabel")
	rays.Name = "Rays"
	rays.BackgroundTransparency = 1
	rays.Image = ART.rays
	rays.ImageTransparency = 0.35
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.42)
	rays.Size = UDim2.fromScale(1.5, 1.5)
	rays.ZIndex = 0
	rays.Visible = false
	rays.Parent = b
	-- ícono (sobresale un poco por arriba)
	local key = railKey(b)
	local icon: GuiObject
	if ICON_IMG[key] then
		local im = Instance.new("ImageLabel")
		im.Image = ICON_IMG[key]
		im.ScaleType = Enum.ScaleType.Fit
		icon = im
	else
		local t = Instance.new("TextLabel")
		t.TextScaled = true
		t.Font = Enum.Font.FredokaOne
		t.Text = ICONS[key] or "⭐"
		icon = t
	end
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.36)
	icon.Size = UDim2.fromScale(0.95, 0.95)
	icon.ZIndex = 3
	icon.Parent = b
	local cap = Instance.new("TextLabel")
	cap.Name = "Caption"
	cap.BackgroundTransparency = 1
	cap.AnchorPoint = Vector2.new(0.5, 1)
	cap.Position = UDim2.new(0.5, 0, 1, 0)
	cap.Size = UDim2.new(1.02, 0, 0.26, 0)
	cap.TextScaled = true
	cap.Font = Enum.Font.FredokaOne
	cap.TextColor3 = Color3.new(1, 1, 1)
	cap.ZIndex = 5
	cap.Parent = b
	local cs = Instance.new("UIStroke")
	cs.Color = Color3.fromRGB(25, 12, 45)
	cs.Thickness = 2
	cs.Parent = cap
	local juice = Instance.new("UIScale")
	juice.Name = "Juice"
	juice.Parent = b
	local info: Rail = { b = b, face = face, lip = lip, icon = icon, glint = glint, rays = rays, scale = juice, seed = math.random() * 10, hover = false, press = false, wiggleAt = 0 }
	railInfo[b] = info
	local function sync()
		local k = railKey(b)
		cap.Text = CAPTIONS[k] or b.Text
		if icon:IsA("ImageLabel") and ICON_IMG[k] then
			icon.Image = ICON_IMG[k]
		end
	end
	sync()
	b:GetPropertyChangedSignal("Text"):Connect(sync)
	-- los avisos (! o números) van encima de todo
	local function lift(c: Instance)
		if c:IsA("TextLabel") and c.Name ~= "Caption" and c.Name ~= "Icon" then
			c.ZIndex = 8
		end
	end
	for _, c in b:GetChildren() do lift(c) end
	b.ChildAdded:Connect(lift)
	b.MouseEnter:Connect(function()
		info.hover = true
		TweenService:Create(juice, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.08 }):Play()
	end)
	b.MouseLeave:Connect(function()
		info.hover = false
		info.press = false
		TweenService:Create(juice, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		info.press = true
		TweenService:Create(juice, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		info.press = false
		TweenService:Create(juice, TweenInfo.new(0.35, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = if info.hover then 1.08 else 1 }):Play()
	end)
	b.Activated:Connect(function()
		playClick()
		info.wiggleAt = os.clock()
		sparkBurst(b, UDim2.fromScale(0.5, 0.38), 7)
	end)
end

local function hasAlert(b: TextButton): (boolean, GuiObject?)
	for _, c in b:GetChildren() do
		if c:IsA("TextLabel") and c.Visible and c.Name ~= "Caption" and c.Name ~= "Icon" and c.AbsoluteSize.X < 40 and c.Text ~= "" then
			return true, c
		end
	end
	return false, nil
end

-- avisos: se revisan 4 veces por segundo (no en cada cuadro)
local alerts: { [TextButton]: GuiObject | boolean } = {}
task.spawn(function()
	while true do
		task.wait(0.25)
		for b in railInfo do
			local a, badge = hasAlert(b)
			alerts[b] = if a then (badge or true) else nil
		end
	end
end)

-- animación de todas las baldosas (un solo bucle). Solo giros y escalas suaves:
-- mover de a 1-2 píxeles se veía a saltos.
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for b, r in railInfo do
		if not b.Parent then
			railInfo[b] = nil
			continue
		end
		if not b.Visible then continue end
		local al = alerts[b]
		local alert = al ~= nil
		local badge = if typeof(al) == "Instance" then al :: GuiObject else nil
		-- el ícono se mece suave; al pasar el mouse se inclina; al tocar baila
		local bob = 0
		local rot = math.sin(t * 1.4 + r.seed) * 5
		if r.hover then rot = -10 + math.sin(t * 8) * 3 end
		local since = t - r.wiggleAt
		if since < 0.5 then
			rot += math.sin(since * 40) * 16 * (1 - since / 0.5)
		end
		-- el halo late suave (cada uno a su ritmo)
		local ls = r.lip:FindFirstChildOfClass("UIStroke")
		if ls then ls.Transparency = 0.15 + 0.35 * (0.5 + 0.5 * math.sin(t * 2 + r.seed)) end
		if alert then
			-- cada 2,4 s da un saltito para llamar la atención
			local ph = (t + r.seed) % 2.4
			if ph < 0.45 then
				rot += math.sin(ph * 42) * 12 * (1 - ph / 0.45)
				bob -= math.floor(math.sin(ph / 0.45 * math.pi) * 9 + 0.5)
			end
			if badge then
				local found = badge:FindFirstChild("Bob")
				local u: UIScale = if found and found:IsA("UIScale") then found else Instance.new("UIScale")
				u.Name = "Bob"
				u.Parent = badge
				u.Scale = 1 + math.abs(math.sin(t * 4)) * 0.2
			end
		end
		r.rays.Visible = alert
		if alert then
			r.rays.Rotation = (t * 40) % 360
		end
		local pressY = if r.press then 4 else 0
		r.icon.Position = UDim2.new(0.5, 0, 0.36, bob + pressY)
		r.icon.Rotation = rot
		-- destello: cruza cada ~5 s (cada baldosa a su ritmo)
		local gp = (t * 0.2 + r.seed * 0.37) % 1
		r.glint.Offset = Vector2.new(if gp < 0.16 then -1 + gp / 0.16 * 2 else 1.2, 0)
	end
end)

local function layout()
	local s = uiScale()
	table.sort(rails, function(a, b)
		local ia = table.find(ORDER, railKey(a)) or 99
		local ib = table.find(ORDER, railKey(b)) or 99
		return ia < ib
	end)
	local tile = math.floor(98 * s)
	local gap = math.floor(22 * s)
	-- repartidos: una columna a cada lado y los especiales en fila abajo a la derecha
	local left, right, bottom = {}, {}, {}
	for _, b in rails do
		if b.Parent then
			local k = railKey(b)
			table.insert(if BOTTOM[k] then bottom elseif RIGHT[k] then right else left, b)
		end
	end
	local pos: { [TextButton]: UDim2 } = {}
	local function column(list: { TextButton }, onRight: boolean)
		local total = #list * (tile + gap) - gap
		for i, b in list do
			local y = -total / 2 + (i - 1) * (tile + gap) + 20 * s
			pos[b] = if onRight then UDim2.new(1, -22 - tile, 0.5, y) else UDim2.new(0, 22, 0.5, y)
		end
	end
	column(left, false)
	column(right, true)
	for i, b in bottom do
		local x = -22 - tile - (#bottom - i) * (tile + math.floor(14 * s))
		-- en celular el botón de saltar está abajo a la derecha: la fila va más arriba
		local lift = if game:GetService("UserInputService").TouchEnabled then 190 else 40
		pos[b] = UDim2.new(1, x, 1, -tile - math.floor(lift * s))
	end
	for _, b in rails do
		if b.Parent then
			b.Position = pos[b] or b.Position
			b.Size = UDim2.fromOffset(tile, tile)
			local own = b:FindFirstChild("AutoScale")
			if own then own:Destroy() end
			local col = RAIL_COLORS[railKey(b)] or RAIL_COLORS[b.Text] or Color3.fromRGB(120, 100, 200)
			local r = railInfo[b]
			if r then
				r.face.BackgroundColor3 = col
				local fst = r.face:FindFirstChildOfClass("UIStroke")
				if fst then fst.Color = darker(col, 0.28) end
				local lst = r.lip:FindFirstChildOfClass("UIStroke")
				if lst then lst.Color = col:Lerp(Color3.new(1, 1, 1), 0.25) end
				r.rays.ImageColor3 = col:Lerp(Color3.new(1, 1, 0.7), 0.5)
			end
			b.BackgroundColor3 = col
		end
	end
end

local function scaleChild(c: Instance)
	if not c:IsA("GuiObject") then return end
	if c.Size.X.Scale >= 0.99 and c.Size.Y.Scale >= 0.99 then return end -- capas de pantalla completa
	if isRail(c) then
		styleRail(c :: TextButton)
		return
	end
	local u = c:FindFirstChild("AutoScale") :: UIScale?
	if not u then
		local own = c:FindFirstChildOfClass("UIScale")
		if own then
			own.Scale = scaleFor(c)
			return
		end
		local nu = Instance.new("UIScale")
		nu.Name = "AutoScale"
		nu.Parent = c
		u = nu
	end
	local us = u :: UIScale
	us.Scale = scaleFor(c)
end

-- ===== Paneles: aparecen con rebote y desenfocan el fondo =====
local blur = Instance.new("BlurEffect")
blur.Name = "UiBlur"
blur.Size = 0
blur.Parent = Lighting
local openPanels: { [GuiObject]: boolean } = {}
local function refreshBlur()
	local any = false
	for p in openPanels do
		if p.Parent and p.Visible then any = true else openPanels[p] = nil end
	end
	TweenService:Create(blur, TweenInfo.new(0.25), { Size = if any then 14 else 0 }):Play()
end
local function isPanel(c: Instance): boolean
	return c:IsA("Frame") and (c.Name:match("Panel$") ~= nil) and c.AnchorPoint == Vector2.new(0.5, 0.5)
end
local function headerGlint(f: Frame)
	for _, h in f:GetChildren() do
		if h:IsA("Frame") and h.Position.Y.Offset <= 10 and h.Size.Y.Offset >= 50 and h.Size.Y.Offset <= 80 and h.Size.X.Scale >= 0.9 then
			local g = h:FindFirstChild("HeadGlint") :: Frame?
			if not g then
				local ng = Instance.new("Frame")
				ng.Name = "HeadGlint"
				ng.BackgroundColor3 = Color3.new(1, 1, 1)
				ng.BorderSizePixel = 0
				ng.Size = UDim2.fromScale(1, 1)
				ng.ZIndex = h.ZIndex
				corner(ng, UDim.new(0, 14))
				local gr = Instance.new("UIGradient")
				gr.Rotation = 20
				gr.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 1), NumberSequenceKeypoint.new(0.5, 0.5),
					NumberSequenceKeypoint.new(0.55, 1), NumberSequenceKeypoint.new(1, 1),
				})
				gr.Offset = Vector2.new(-1, 0)
				gr.Parent = ng
				ng.Parent = h
				g = ng
			end
			local gr = (g :: Frame):FindFirstChildOfClass("UIGradient")
			if gr then
				gr.Offset = Vector2.new(-1, 0)
				TweenService:Create(gr, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Offset = Vector2.new(1, 0) }):Play()
			end
		end
	end
end
local function hookPanel(f: Frame)
	if f:GetAttribute("PopHooked") then return end
	f:SetAttribute("PopHooked", true)
	f:GetPropertyChangedSignal("Visible"):Connect(function()
		if f.Visible then
			openPanels[f] = true
			local u = f:FindFirstChild("AutoScale") :: UIScale?
			if u then
				local target = scaleFor(f)
				u.Scale = target * 0.82
				TweenService:Create(u, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = target }):Play()
			end
			SoundService:PlayLocalSound(sOpen)
			headerGlint(f)
		end
		refreshBlur()
	end)
	if f.Visible then openPanels[f] = true end
end

local function hookGui(g: Instance)
	if not g:IsA("ScreenGui") or SKIP[g.Name] then return end
	for _, c in g:GetChildren() do
		scaleChild(c)
		if isPanel(c) then hookPanel(c :: Frame) end
	end
	g.ChildAdded:Connect(function(c)
		task.defer(function()
			scaleChild(c)
			if isPanel(c) then hookPanel(c :: Frame) end
			layout()
		end)
	end)
	layout()
end

for _, g in pg:GetChildren() do
	hookGui(g)
end
pg.ChildAdded:Connect(function(g)
	task.wait(0.2)
	hookGui(g)
end)
camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and not SKIP[g.Name] then
			for _, c in g:GetChildren() do
				local u = c:FindFirstChild("AutoScale") :: UIScale?
				if u then u.Scale = scaleFor(c) end
			end
		end
	end
	layout()
end)
task.spawn(function()
	while true do
		task.wait(2)
		layout()
		refreshBlur()
	end
end)

-- ===== Botones: borde oscuro, brillo, texto con contorno, rebote, sonido =====
local POLISH_SKIP = { Crosshair = true, CoinFx = true }
local CTA = { "RECLAMAR", "Reclamar", "Comprar", "Canjear", "Abrir", "RENACER", "Fusionar", "GIRAR", "Girar", "¡", "Aceptar" }
local function isCTA(b: GuiButton): boolean
	if not b:IsA("TextButton") then return false end
	local _, s, v = b.BackgroundColor3:ToHSV()
	if s < 0.4 or v < 0.6 then return false end
	for _, w in CTA do
		if b.Text:find(w, 1, true) then return true end
	end
	return false
end

type Pulse = { b: TextButton, glint: UIGradient, seed: number }
local pulses: { [TextButton]: Pulse } = {}

local function juiceButton(b: GuiButton)
	b.Activated:Connect(playClick)
	-- los sueltos en pantalla ya usan su UIScale para el tamaño: solo sonido
	if (b.Parent and b.Parent:IsA("ScreenGui")) or b:FindFirstChildOfClass("UIScale") then
		return
	end
	local sc = Instance.new("UIScale")
	sc.Name = "Press"
	sc.Parent = b
	local hover = false
	b.MouseEnter:Connect(function()
		hover = true
		TweenService:Create(sc, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.05 }):Play()
	end)
	b.MouseLeave:Connect(function()
		hover = false
		TweenService:Create(sc, TweenInfo.new(0.18), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.06), { Scale = 0.9 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = if hover then 1.05 else 1 }):Play()
	end)
end

local function polish(d: Instance)
	if not d:IsA("GuiObject") or d:GetAttribute("Polished") then
		return
	end
	if d:FindFirstAncestorWhichIsA("ViewportFrame") or d:GetAttribute("Styled") then
		return
	end
	local size = d.AbsoluteSize
	if d:IsA("TextButton") or d:IsA("ImageButton") then
		if d.BackgroundTransparency > 0.5 or size.Y < 22 or size.X < 22 then
			return
		end
		d:SetAttribute("Polished", true)
		local bg = d.BackgroundColor3
		if d:IsA("TextButton") then
			if d.Font == Enum.Font.GothamBlack or d.Font == Enum.Font.GothamBold or d.Font == Enum.Font.Gotham then
				d.Font = Enum.Font.FredokaOne
			end
			-- texto blanco con contorno sobre colores vivos (como en los simuladores)
			if lum(bg) > 0.33 and lum(d.TextColor3) < 0.35 then
				d.TextColor3 = Color3.new(1, 1, 1)
				local ts = Instance.new("UIStroke")
				ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
				ts.Color = darker(bg, 0.32)
				ts.Thickness = 1.8
				ts.Parent = d
				d:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
					ts.Color = darker(d.BackgroundColor3, 0.32)
				end)
			end
		end
		-- volumen: arriba claro, abajo oscuro
		local g: UIGradient = d:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
		g.Parent = d
		g.Rotation = 90
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(240, 240, 245)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(165, 160, 185)),
		})
		-- borde oscuro grueso (el que tenía se oscurece)
		local border: UIStroke? = nil
		for _, c in d:GetChildren() do
			if c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
				border = c
			end
		end
		if not border then
			local st = Instance.new("UIStroke")
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Parent = d
			border = st
		end
		local bs = border :: UIStroke
		local function recolor()
			bs.Color = darker(d.BackgroundColor3, 0.35)
		end
		bs.Thickness = 2.5
		bs.Transparency = 0
		recolor()
		d:GetPropertyChangedSignal("BackgroundColor3"):Connect(recolor)
		-- brillo arriba
		if size.Y >= 30 and size.X >= 60 then
			local gl = Instance.new("Frame")
			gl.Name = "Gloss"
			gl.BackgroundColor3 = Color3.new(1, 1, 1)
			gl.BackgroundTransparency = 0.8
			gl.BorderSizePixel = 0
			gl.Position = UDim2.new(0.05, 0, 0, 3)
			gl.Size = UDim2.new(0.9, 0, 0.22, 0)
			gl.ZIndex = d.ZIndex
			corner(gl, UDim.new(1, 0))
			gl.Parent = d
		end
		juiceButton(d :: GuiButton)
		-- los botones importantes tienen un destello que pasa
		if d:IsA("TextButton") and isCTA(d) and size.X >= 90 then
			d.ClipsDescendants = true
			local gf = Instance.new("Frame")
			gf.Name = "CtaGlint"
			gf.BackgroundColor3 = Color3.new(1, 1, 1)
			gf.BorderSizePixel = 0
			gf.Size = UDim2.fromScale(1, 1)
			gf.ZIndex = d.ZIndex
			local gr = Instance.new("UIGradient")
			gr.Rotation = 20
			gr.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.42, 1), NumberSequenceKeypoint.new(0.5, 0.4),
				NumberSequenceKeypoint.new(0.58, 1), NumberSequenceKeypoint.new(1, 1),
			})
			gr.Offset = Vector2.new(-1, 0)
			gr.Parent = gf
			gf.Parent = d
			pulses[d] = { b = d, glint = gr, seed = math.random() * 3 }
		end
	elseif d:IsA("Frame") then
		if d.BackgroundTransparency > 0.35 or size.X < 70 or size.Y < 40 then
			return
		end
		if lum(d.BackgroundColor3) > 0.32 then
			return
		end
		if d.Name == "Face" or d.Name == "Lip" then
			return
		end
		d:SetAttribute("Polished", true)
		if not d:FindFirstChildOfClass("UIGradient") then
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 170, 190))
			g.Rotation = 90
			g.Parent = d
		end
		if not d:FindFirstChildOfClass("UIStroke") then
			local st = Instance.new("UIStroke")
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Thickness = 1.5
			st.Color = Color3.fromRGB(190, 175, 255)
			st.Transparency = 0.7
			st.Parent = d
		end
	end
end

-- destello de los botones importantes
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for b, p in pulses do
		if not b.Parent then
			pulses[b] = nil
			continue
		end
		if not b.Visible then continue end
		local gp = (t * 0.45 + p.seed) % 1
		p.glint.Offset = Vector2.new(if gp < 0.3 then -1 + gp / 0.3 * 2 else 1.2, 0)
	end
end)

local function hookPolish(g: Instance)
	if not g:IsA("ScreenGui") or SKIP[g.Name] or POLISH_SKIP[g.Name] then return end
	for _, d in g:GetDescendants() do
		polish(d)
	end
	g.DescendantAdded:Connect(function(d)
		task.defer(polish, d)
	end)
end
for _, g in pg:GetChildren() do
	hookPolish(g)
end
pg.ChildAdded:Connect(function(g)
	task.wait(0.25)
	hookPolish(g)
end)
-- algunos se crean ocultos (tamaño 0): revisar de nuevo al abrirse
task.spawn(function()
	while true do
		task.wait(1.5)
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and not SKIP[g.Name] and not POLISH_SKIP[g.Name] then
				for _, d in g:GetDescendants() do
					if not d:GetAttribute("Polished") and d:IsA("GuiObject") and d.Visible then
						polish(d)
					end
				end
			end
		end
	end
end)

-- ===== Monedas que vuelan a tu contador =====
local fmt = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Economy")).format
local fx = Instance.new("ScreenGui")
fx.Name = "CoinFx"
fx.IgnoreGuiInset = true
fx.ResetOnSpawn = false
fx.DisplayOrder = 20
fx.Parent = pg

local function bumpPill()
	local hud = pg:FindFirstChild("Hud")
	local pill = hud and hud:FindFirstChild("CoinPill")
	local u = pill and pill:FindFirstChild("AutoScale") :: UIScale?
	if u then
		local base = uiScale()
		u.Scale = base * 1.1
		TweenService:Create(u, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = base }):Play()
	end
end

local function coinTarget(): Vector2?
	local hud = pg:FindFirstChild("Hud")
	local pill = hud and hud:FindFirstChild("CoinPill") :: GuiObject?
	if not pill then return nil end
	return pill.AbsolutePosition + Vector2.new(30 * uiScale() + 6, pill.AbsoluteSize.Y / 2)
end

local function flyCoins(amount: number)
	local target = coinTarget()
	if not target then return end
	local tgt = target :: Vector2
	local vp = camera.ViewportSize
	local n = math.clamp(math.floor(math.log10(amount + 1) * 2.2), 3, 12)
	local from = Vector2.new(vp.X * 0.5, vp.Y * 0.55)
	for k = 1, n do
		task.delay(k * 0.035, function()
			local c = Instance.new("ImageLabel")
			c.BackgroundTransparency = 1
			c.Image = ART.coin
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			local start = from + Vector2.new(math.random(-90, 90), math.random(-60, 60))
			c.Position = UDim2.fromOffset(start.X, start.Y)
			c.Size = UDim2.fromOffset(8, 8)
			c.Rotation = math.random(-40, 40)
			c.Parent = fx
			TweenService:Create(c, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(34, 34) }):Play()
			task.wait(0.2 + math.random() * 0.12)
			local tw = TweenService:Create(c, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = UDim2.fromOffset(tgt.X, tgt.Y), Size = UDim2.fromOffset(20, 20), Rotation = 0,
			})
			tw:Play()
			tw.Completed:Wait()
			c:Destroy()
			if k % 3 == 1 then SoundService:PlayLocalSound(sCoin) end
			bumpPill()
		end)
	end
	-- "+★X" que sube junto al contador
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint = Vector2.new(0, 0.5)
	l.Position = UDim2.fromOffset(tgt.X + 190 * uiScale(), tgt.Y)
	l.Size = UDim2.fromOffset(160, 34)
	l.Font = Enum.Font.FredokaOne
	l.TextSize = 26
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextColor3 = Color3.fromRGB(255, 220, 90)
	l.Text = "+★" .. fmt(amount)
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(70, 35, 0)
	st.Thickness = 2.5
	st.Parent = l
	l.Parent = fx
	TweenService:Create(l, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(tgt.X + 190 * uiScale(), tgt.Y - 30), TextTransparency = 1,
	}):Play()
	TweenService:Create(st, TweenInfo.new(1.1), { Transparency = 1 }):Play()
	task.delay(1.2, function() l:Destroy() end)
end

-- el ★ del contador se cambia por la moneda dibujada, que gira y brilla
task.spawn(function()
	local hud = pg:WaitForChild("Hud", 30)
	local pill = hud and hud:WaitForChild("CoinPill", 30)
	if not pill then return end
	for _, c in pill:GetChildren() do
		if c:IsA("TextLabel") and c.Text == "★" then
			c.TextTransparency = 1
			c.BackgroundTransparency = 1
			local img = Instance.new("ImageLabel")
			img.Name = "CoinImg"
			img.BackgroundTransparency = 1
			img.Image = ART.coin
			-- mismo lugar que la estrella (su centro), un poco más grande
			local ap = c.AnchorPoint
			local sz = c.Size
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.new(
				c.Position.X.Scale + sz.X.Scale * (0.5 - ap.X), c.Position.X.Offset + sz.X.Offset * (0.5 - ap.X),
				c.Position.Y.Scale + sz.Y.Scale * (0.5 - ap.Y), c.Position.Y.Offset + sz.Y.Offset * (0.5 - ap.Y))
			img.Size = UDim2.new(sz.X.Scale * 1.3, sz.X.Offset * 1.3, sz.Y.Scale * 1.3, sz.Y.Offset * 1.3)
			img.ZIndex = c.ZIndex + 1
			img.Parent = pill
			RunService.RenderStepped:Connect(function()
				local t = os.clock()
				img.Rotation = math.sin(t * 1.8) * 8
			end)
		end
	end
end)

task.spawn(function()
	local stats = player:WaitForChild("leaderstats", 60)
	local coins = stats and stats:WaitForChild("Monedas", 60) :: IntValue?
	if not coins then return end
	local cv = coins :: IntValue
	local last = cv.Value
	local pending = 0
	cv.Changed:Connect(function()
		local d = cv.Value - last
		last = cv.Value
		-- solo ganancias grandes (no lo que tu corral produce cada segundo)
		local cps = (player:GetAttribute("CPS") :: number?) or 0
		if d > cps * 3 + 5 then
			pending += d
		end
	end)
	while true do
		task.wait(0.3)
		if pending > 0 then
			local a = pending
			pending = 0
			flyCoins(a)
		end
	end
end)
