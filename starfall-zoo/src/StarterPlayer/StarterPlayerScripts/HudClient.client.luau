--!strict
-- Interfaz del juego: monedas, metas, oleadas, zoológico, mejoras, regalos, avisos y mira.
-- Pensada primero para móvil: botones grandes, acción principal abajo a la derecha.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local hintEvent = Instance.new("BindableEvent")
hintEvent.Name = "HudHint"
local Eco = require(ReplicatedStorage.Shared.Economy)
local Kit = require(ReplicatedStorage.Shared.UiKit)
local KArt = require(ReplicatedStorage.Shared.UiArt)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Action") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent

-- Paleta (4 colores + rareza): fondo oscuro, texto claro, dorado para recompensas, verde para confirmar
local BG = Color3.fromRGB(24, 20, 48)
local BG2 = Color3.fromRGB(38, 32, 72)
local TEXT = Color3.fromRGB(240, 236, 255)
local MUTED = Color3.fromRGB(175, 168, 215)
local GOLD = Color3.fromRGB(255, 200, 80)
local GREEN = Color3.fromRGB(90, 220, 130)
local RED = Color3.fromRGB(255, 95, 95)

local state: any = nil

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- cada panel tapa por completo a los de atrás
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")

local openEvent = Instance.new("BindableEvent")
openEvent.Name = "HudOpen"
openEvent.Parent = player.PlayerGui

local function corner(p: Instance, r: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = p
end
local function stroke(p: Instance, color: Color3, th: number?)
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
	l.Parent = parent
	return l
end
local function button(parent: Instance, text: string, color: Color3, textColor: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = color
	b.Text = text
	b.TextColor3 = textColor or Color3.fromRGB(25, 20, 40)
	b.Font = Enum.Font.GothamBlack
	b.TextSize = 15
	b.AutoButtonColor = true
	corner(b, 10)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	g.Rotation = 90
	g.Parent = b
	local bs = Instance.new("UIStroke")
	bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	bs.Thickness = 2
	bs.Color = color:Lerp(Color3.new(1, 1, 1), 0.3)
	bs.Transparency = 0.2
	bs.Parent = b
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		bs.Color = b.BackgroundColor3:Lerp(Color3.new(1, 1, 1), 0.3)
	end)
	b.Font = Enum.Font.FredokaOne
	b.Parent = parent
	return b
end
local function act(msg: { [string]: any })
	actionRemote:FireServer(msg)
end
local function mmss(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d", sec // 60, sec % 60)
end

-- ===== Monedas (arriba a la izquierda) =====
local coinPill = Instance.new("Frame")
coinPill.Name = "CoinPill"
coinPill.Position = UDim2.fromOffset(16, 58)
coinPill.Size = UDim2.fromOffset(230, 58)
coinPill.BackgroundColor3 = BG
coinPill.BackgroundTransparency = 0.1
corner(coinPill, 16)
stroke(coinPill, GOLD, 2)
coinPill.Parent = gui
local coinIcon = Instance.new("TextLabel")
coinIcon.Position = UDim2.fromOffset(8, 8)
coinIcon.Size = UDim2.fromOffset(42, 42)
coinIcon.BackgroundColor3 = GOLD
coinIcon.Text = "★"
coinIcon.TextColor3 = Color3.fromRGB(120, 70, 10)
coinIcon.Font = Enum.Font.GothamBlack
coinIcon.TextSize = 26
corner(coinIcon, 21)
coinIcon.Parent = coinPill
local coinText = label(coinPill, "0", 24, TEXT, Enum.Font.GothamBlack)
coinText.Position = UDim2.fromOffset(58, 6)
coinText.Size = UDim2.fromOffset(165, 28)
local cpsText = label(coinPill, "+0/s", 14, GOLD, Enum.Font.GothamBold)
cpsText.Position = UDim2.fromOffset(58, 32)
cpsText.Size = UDim2.fromOffset(165, 18)
local coinScale = Instance.new("UIScale")
coinScale.Parent = coinPill

local shownCoins = 0
local targetCoins = 0
local function coinsValue(): IntValue?
	local ls = player:FindFirstChild("leaderstats")
	return ls and ls:FindFirstChild("Monedas") :: IntValue?
end

-- chips debajo de las monedas: oleada y suerte
local chips = Instance.new("Frame")
chips.Position = UDim2.fromOffset(16, 122)
chips.Size = UDim2.fromOffset(230, 30)
chips.BackgroundTransparency = 1
chips.Parent = gui
local chipLayout = Instance.new("UIListLayout")
chipLayout.FillDirection = Enum.FillDirection.Horizontal
chipLayout.Padding = UDim.new(0, 6)
chipLayout.Parent = chips
local function chip(text: string, color: Color3): TextLabel
	local c = Instance.new("TextLabel")
	c.AutomaticSize = Enum.AutomaticSize.X
	c.Size = UDim2.fromOffset(0, 28)
	c.BackgroundColor3 = BG
	c.BackgroundTransparency = 0.15
	c.TextColor3 = color
	c.Font = Enum.Font.GothamBold
	c.TextSize = 13
	c.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = c
	corner(c, 14)
	c.Parent = chips
	return c
end
local waveChip = chip("Oleada 5:00", MUTED)
waveChip.Visible = false -- las oleadas se quitaron
local luckChip = chip("Suerte x2", GREEN)
luckChip.Visible = false

-- ===== Barra de meta (arriba al centro) =====
local goal = Instance.new("Frame")
goal.AnchorPoint = Vector2.new(0.5, 0)
goal.Position = UDim2.new(0.5, 0, 0, 8)
goal.Size = UDim2.fromOffset(300, 32)
goal.BackgroundColor3 = BG
goal.BackgroundTransparency = 0.1
corner(goal, 14)
stroke(goal, Color3.fromRGB(110, 90, 200), 2)
goal.Parent = gui
local goalText = label(goal, "", 11, TEXT, Enum.Font.GothamBold)
goalText.Position = UDim2.fromOffset(10, 3)
goalText.Size = UDim2.new(1, -20, 0, 14)
goalText.TextXAlignment = Enum.TextXAlignment.Center
local goalBack = Instance.new("Frame")
goalBack.Position = UDim2.new(0, 12, 0, 20)
goalBack.Size = UDim2.new(1, -24, 0, 6)
goalBack.BackgroundColor3 = BG2
corner(goalBack, 5)
goalBack.Parent = goal
local goalFill = Instance.new("Frame")
goalFill.Size = UDim2.fromScale(0, 1)
goalFill.BackgroundColor3 = GOLD
corner(goalFill, 5)
goalFill.Parent = goalBack

-- ===== Aviso del meteorito gigante =====
local giant = Instance.new("TextLabel")
giant.AnchorPoint = Vector2.new(0.5, 0)
giant.Position = UDim2.new(0.5, 0, 0, 66)
giant.Size = UDim2.fromOffset(420, 40)
giant.BackgroundColor3 = Color3.fromRGB(120, 30, 40)
giant.TextColor3 = Color3.fromRGB(255, 230, 180)
giant.Font = Enum.Font.GothamBlack
giant.TextSize = 18
giant.Visible = false
corner(giant, 12)
stroke(giant, Color3.fromRGB(255, 140, 80), 2)
giant.Parent = gui

-- ===== Riel izquierdo (debajo de Probabilidades, Índice y Mascotas) =====
local function railButton(text: string, offset: number): TextButton
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0, 0.5)
	b.Position = UDim2.new(0, 20, 0.5, offset)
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
local upgradesBtn = railButton("Mejoras", 162)
local giftsBtn = railButton("Regalos", 216)
local zooBtn = railButton("Mi corral", 270)
local marketBtn = railButton("Mercado", 324)
marketBtn.BackgroundColor3 = Color3.fromRGB(120, 85, 20)
marketBtn.Activated:Connect(function()
	act({ a = "tp", where = "shop" })
	task.delay(0.3, function()
		local p = gui:FindFirstChild("marketPanel")
		if not (p and p.Visible) then
			openEvent:Fire("market")
		end
	end)
end)
local giantGo = Instance.new("TextButton")
giantGo.AnchorPoint = Vector2.new(0, 0)
giantGo.Position = UDim2.new(0.5, 216, 0, 66)
giantGo.Size = UDim2.fromOffset(110, 40)
giantGo.BackgroundColor3 = Color3.fromRGB(255, 140, 80)
giantGo.TextColor3 = Color3.fromRGB(50, 15, 10)
giantGo.Font = Enum.Font.GothamBlack
giantGo.TextSize = 16
giantGo.Text = "¡IR!"
giantGo.Visible = false
corner(giantGo, 12)
giantGo.Parent = gui
giantGo.Activated:Connect(function()
	act({ a = "tp", where = "giant" })
end)
zooBtn.BackgroundColor3 = Color3.fromRGB(70, 50, 140)
local giftBadge = Instance.new("TextLabel")
giftBadge.AnchorPoint = Vector2.new(0.5, 0.5)
giftBadge.Position = UDim2.new(1, -4, 0, 4)
giftBadge.Size = UDim2.fromOffset(24, 24)
giftBadge.BackgroundColor3 = GREEN
giftBadge.Text = "!"
giftBadge.TextColor3 = Color3.fromRGB(20, 40, 25)
giftBadge.Font = Enum.Font.GothamBlack
giftBadge.TextSize = 15
giftBadge.Visible = false
corner(giftBadge, 12)
giftBadge.Parent = giftsBtn

local keysHint = label(gui, "Alt: cursor   M: mascotas   U: mejoras   G: regalos   Z: tu corral   Rueda: acercar o alejar", 12, MUTED)
keysHint.AnchorPoint = Vector2.new(0, 1)
keysHint.Position = UDim2.new(0, 20, 1, -44)
keysHint.Size = UDim2.fromOffset(600, 16)
keysHint.Visible = not UserInputService.TouchEnabled
local noSaveText = label(gui, "", 12, RED)
noSaveText.AnchorPoint = Vector2.new(0, 1)
noSaveText.Position = UDim2.new(0, 20, 1, -26)
noSaveText.Size = UDim2.fromOffset(600, 16)

-- ===== Panel genérico =====
local cursorButton = Instance.new("TextButton") -- Modal: libera el mouse en primera persona
cursorButton.Size = UDim2.fromOffset(1, 1)
cursorButton.BackgroundTransparency = 1
cursorButton.Text = ""
cursorButton.Modal = true
cursorButton.Visible = false
cursorButton.Parent = gui
local cursorHeld = false

type Panel = { frame: Frame, body: ScrollingFrame, title: TextLabel, sub: TextLabel, footer: Frame }
local panels: { [string]: Panel } = {}
local openName: string? = nil
local renderers: { [string]: () -> () } = {}

local PANEL_ACCENT: { [string]: Color3 } = {
	armory = Color3.fromRGB(255, 110, 70),
	market = Color3.fromRGB(240, 170, 40),
	pets = Color3.fromRGB(60, 190, 110),
	upgrades = Color3.fromRGB(255, 140, 50),
	gifts = Color3.fromRGB(255, 85, 160),
}
local function makePanel(name: string, titleText: string): Panel
	local f = Instance.new("Frame")
	f.Name = name .. "Panel"
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.52)
	-- mismo tamaño y estilo que el Índice: 900 x 600, con estrellitas en el fondo
	f.Size = UDim2.fromOffset(900, 600)
	f.BackgroundColor3 = BG
	f.Visible = false
	corner(f, 22)
	stroke(f, Color3.fromRGB(110, 90, 200), 2)
	local size = Instance.new("UISizeConstraint")
	size.MaxSize = Vector2.new(1060, 640)
	size.MinSize = Vector2.new(320, 300)
	size.Parent = f
	for k = 1, 26 do
		local st = Instance.new("Frame")
		local sz = 2 + (k % 3)
		st.AnchorPoint = Vector2.new(0.5, 0.5)
		st.Position = UDim2.fromScale(((k * 53) % 100) / 100, 0.15 + ((k * 37) % 85) / 100)
		st.Size = UDim2.fromOffset(sz, sz)
		st.BackgroundColor3 = Color3.new(1, 1, 1)
		st.BackgroundTransparency = 0.55 + (k % 3) * 0.12
		st.BorderSizePixel = 0
		corner(st, 3)
		st.Parent = f
	end
	f.Parent = gui
	local accent = PANEL_ACCENT[name] or Color3.fromRGB(140, 110, 255)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	local fg = Instance.new("UIGradient")
	fg.Color = ColorSequence.new(Color3.fromRGB(48, 40, 100), Color3.fromRGB(18, 15, 40))
	fg.Rotation = 90
	fg.Parent = f
	Kit.starfield(f, 0.65)
	local fs = f:FindFirstChildOfClass("UIStroke")
	if fs then
		fs.Color = accent
		fs.Thickness = 3
	end
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Position = UDim2.fromOffset(8, 8)
	header.Size = UDim2.new(1, -16, 0, 70)
	header.BackgroundColor3 = accent
	corner(header, 16)
	header.Parent = f
	local hg = Instance.new("UIGradient")
	hg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170))
	hg.Rotation = 90
	hg.Parent = header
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
	title.ZIndex = 2
	local tstroke = Instance.new("UIStroke")
	tstroke.Color = Kit.INK
	tstroke.Thickness = 3
	tstroke.Parent = title
	title.Size = UDim2.new(1, -90, 0, 32)
	local sub = label(f, "", 14, Color3.fromRGB(255, 255, 255))
	sub.TextTransparency = 0.12
	sub.Position = UDim2.fromOffset(30, 50)
	sub.ZIndex = 2
	sub.Size = UDim2.new(1, -90, 0, 20)
	local close = button(f, "X", Color3.fromRGB(235, 70, 95), Color3.new(1, 1, 1))
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -22, 0, 21)
	close.ZIndex = 3
	corner(close, 22)
	close.Size = UDim2.fromOffset(44, 44)
	close.TextSize = 18
	close.Activated:Connect(function()
		f.Visible = false
		openName = nil
	end)
	local footer = Instance.new("Frame")
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 22, 1, -14)
	footer.Size = UDim2.new(1, -44, 0, 44)
	footer.BackgroundTransparency = 1
	footer.Parent = f
	local fl = Instance.new("UIListLayout")
	fl.FillDirection = Enum.FillDirection.Horizontal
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
	local p = { frame = f, body = body, title = title, sub = sub, footer = footer }
	panels[name] = p
	return p
end

local function openPanel(name: string)
	local ex = player.PlayerGui:FindFirstChild("ExtrasClose")
	if ex then
		(ex :: BindableEvent):Fire()
	end
	for n, p in panels do
		p.frame.Visible = (n == name) and openName ~= name
	end
	openName = if openName == name then nil else name
	if openName and renderers[openName] then
		renderers[openName]()
	end
end
openEvent.Event:Connect(function(name: string)
	openPanel(name)
end)

-- ===== Modelos 3D en la interfaz: mascotas vivas (mueven cola, orejas, alas y patas) y huevos que tiemblan =====
local assetsFolder = ReplicatedStorage:WaitForChild("Assets")
type Alive = { m: Model, vp: ViewportFrame, seed: number, kind: string, bones: { { p: BasePart, rest: CFrame, joint: Vector3, bone: string } }, inv: CFrame, flyer: boolean, h: number }
local spinners: { Alive } = {}

local function boneRot(bone: string, t: number, flyer: boolean): CFrame
	if bone == "Tail" then
		return CFrame.Angles(math.sin(t * 2.2) * 0.12, math.sin(t * 3.1) * 0.4, 0)
	elseif bone == "Head" then
		local look = math.sin(t * 0.7) * 0.3 + math.sin(t * 0.23) * 0.15
		return CFrame.Angles(math.sin(t * 1.7) * 0.08, look, math.sin(t * 1.3) * 0.05)
	elseif bone == "EarL" or bone == "EarR" then
		local s = if bone == "EarL" then 1 else -1
		return CFrame.Angles(0, 0, s * (0.05 + math.max(0, math.sin(t * 2.6)) ^ 4 * 0.35))
	elseif bone == "WingL" or bone == "WingR" then
		local s = if bone == "WingL" then 1 else -1
		return CFrame.Angles(0, 0, s * math.sin(t * 5) * 0.5)
	elseif bone == "FinL" or bone == "FinR" then
		local s = if bone == "FinL" then 1 else -1
		return CFrame.Angles(0, 0, s * math.sin(t * 2.4) * 0.4)
	elseif bone == "LegFL" or bone == "LegBR" or bone == "LegL" or bone == "LegF" or bone == "LegsF" then
		return CFrame.Angles(if flyer then 0.35 else math.sin(t * 3) * 0.12, 0, 0)
	elseif bone == "LegFR" or bone == "LegBL" or bone == "LegR" or bone == "LegB" or bone == "LegsB" or bone == "Legs" then
		return CFrame.Angles(if flyer then 0.35 else -math.sin(t * 3) * 0.12, 0, 0)
	end
	return CFrame.identity
end

-- Cada ViewportFrame que se mueve se vuelve a dibujar entero: animar decenas a la vez bajaba los FPS
-- y se veían a saltos. Ahora solo se anima la tarjeta que tiene el mouse encima (o las marcadas "Live").
local function mouseOver(g: GuiObject, m: Vector2): boolean
	local p, s = g.AbsolutePosition, g.AbsoluteSize
	return m.X >= p.X and m.X <= p.X + s.X and m.Y >= p.Y and m.Y <= p.Y + s.Y
end
RunService.RenderStepped:Connect(function()
	if openName == nil then
		return
	end
	local t = os.clock()
	local mouse = UserInputService:GetMouseLocation()
	for i = #spinners, 1, -1 do
		local s = spinners[i]
		if not s.vp.Parent then
			table.remove(spinners, i)
			continue
		end
		if not s.vp.Visible then
			continue
		end
		local host = (s.vp.Parent :: Instance):IsA("GuiObject") and s.vp.Parent :: GuiObject or s.vp
		if not (s.vp:GetAttribute("Live") or mouseOver(host, mouse)) then
			continue
		end
		local tt = t + s.seed
		if s.kind == "egg" then
			-- el huevo se balancea y cada tanto tiembla como si fuera a romperse
			local crack = math.max(0, math.sin(tt * 0.9)) ^ 12
			local shake = math.sin(tt * 38) * 0.09 * crack
			local hop = math.abs(math.sin(tt * 2.2)) * 0.06 * s.h + crack * 0.08 * s.h
			s.m:PivotTo(CFrame.new(0, hop, 0) * CFrame.Angles(0, -0.5 + math.sin(tt * 0.6) * 0.35, math.sin(tt * 1.7) * 0.1 + shake))
		elseif #s.bones > 0 then
			-- mascota: respira, salta de alegría a ratos y mira a los lados
			local happy = math.max(0, math.sin(tt * 0.8)) ^ 10
			local lift = if s.flyer then s.h * (0.12 + math.sin(tt * 1.6) * 0.05) else math.abs(math.sin(tt * 9)) * s.h * 0.12 * happy
			local base = CFrame.new(0, lift, 0) * CFrame.Angles(0, math.pi + 0.5 + math.sin(tt * 0.5) * 0.25, 0)
			if s.flyer then
				base *= CFrame.Angles(math.sin(tt * 1.6) * 0.05, 0, math.sin(tt * 0.9) * 0.07)
			end
			local breathe = CFrame.Angles(math.sin(tt * 2) * 0.03, 0, 0)
			for _, e in s.bones do
				local rot = if e.bone == "Body" then breathe else breathe * boneRot(e.bone, tt, s.flyer)
				e.p.CFrame = base * s.inv * CFrame.new(e.joint) * rot * CFrame.new(-e.joint) * e.rest
			end
		else
			s.m:PivotTo(CFrame.Angles(0, -0.6 + math.sin(tt * 0.6) * 0.5, 0))
		end
	end
end)

local function modelViewport(parent: Instance, model: Model, zoom: number?, static: boolean?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(185, 180, 215)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 28
	cam.Parent = vp
	vp.CurrentCamera = cam
	local cf, size = model:GetBoundingBox()
	local kind = (model:GetAttribute("Kind") :: string?) or "other"
	local entry: Alive = { m = model, vp = vp, seed = math.random() * 20, kind = kind, bones = {}, inv = CFrame.identity, flyer = false, h = size.Y }
	if kind == "pet" then
		-- las piezas quedan en su pose de descanso; el centro de la caja va al origen
		entry.inv = CFrame.new(-cf.Position)
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				local rest = p:GetAttribute("Rest")
				local joint = p:GetAttribute("Joint")
				if typeof(rest) == "CFrame" then
					table.insert(entry.bones, { p = p, rest = rest, joint = if typeof(joint) == "Vector3" then joint else rest.Position, bone = p.Name })
					if p.Name == "WingL" or p.Name == "FinL" then
						entry.flyer = true
					end
				end
			end
		end
		for _, e in entry.bones do
			e.p.CFrame = CFrame.Angles(0, math.pi + 0.5, 0) * entry.inv * e.rest
		end
	else
		model.WorldPivot = cf
		model:PivotTo(CFrame.Angles(0, -0.5, 0))
	end
	model.Parent = vp
	local r = size.Magnitude
	cam.CFrame = CFrame.lookAt(Vector3.new(0, r * 0.22, r * 1.75 * (zoom or 1)), Vector3.zero)
	vp.Parent = parent
	if not static then
		table.insert(spinners, entry)
	end
	return vp
end
local function eggModel(rarityId: string): Model?
	local eggs = assetsFolder:FindFirstChild("Eggs")
	local src = eggs and eggs:FindFirstChild(rarityId)
	if not (src and src:IsA("BasePart")) then
		return nil
	end
	local m = Instance.new("Model")
	m:SetAttribute("Kind", "egg")
	local c = src:Clone()
	c.Anchored = true
	c.Parent = m
	return m
end
local function petModel(key: string): Model?
	local rigs = assetsFolder:FindFirstChild("PetRigs")
	local rig = rigs and rigs:FindFirstChild(key)
	if not rig then
		return nil
	end
	local m = Instance.new("Model")
	m:SetAttribute("Kind", "pet")
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest")
			local rs = p:GetAttribute("RestSize")
			local c = p:Clone()
			for _, x in c:GetChildren() do
				if not x:IsA("SurfaceAppearance") and not x:IsA("Decal") then
					x:Destroy()
				end
			end
			c.Anchored = true
			if typeof(rest) == "CFrame" then c.CFrame = rest end
			if typeof(rs) == "Vector3" then c.Size = rs end
			if p:GetAttribute("Hidden") then c.Transparency = 1 end
			c.Parent = m
		end
	end
	return m
end
local raysList: { Frame } = {}
-- vitrina: fondo del color de la rareza, halo detrás, piso con sombra y el modelo vivo
local function showcase(card: Instance, color: Color3, model: Model?, height: number, zoom: number?, static: boolean?): Frame
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.Position = UDim2.fromOffset(8, 8)
	stage.Size = UDim2.new(1, -16, 0, height)
	stage.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.5)
	stage.ClipsDescendants = true
	corner(stage, 12)
	stage.Parent = card
	local sg = Instance.new("UIGradient")
	sg.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.25), Color3.fromRGB(30, 24, 60))
	sg.Rotation = 90
	sg.Parent = stage
	-- rayos de luz detrás
	local rays = Instance.new("Frame")
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromScale(1.6, 1.6)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeYY
	rays.BackgroundTransparency = 1
	rays.Parent = stage
	for k = 0, 5 do
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.new(0.09, 0, 1, 0)
		ray.Rotation = k * 30
		ray.BackgroundColor3 = Color3.new(1, 1, 1)
		ray.BackgroundTransparency = 0.88
		ray.BorderSizePixel = 0
		ray.Parent = rays
	end
	table.insert(raysList, rays)
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.52)
	glow.Size = UDim2.fromScale(0.72, 0.72)
	glow.SizeConstraint = Enum.SizeConstraint.RelativeYY
	glow.BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), 0.3)
	glow.BackgroundTransparency = 0.55
	corner(glow, 999)
	glow.Parent = stage
	local floor = Instance.new("Frame")
	floor.AnchorPoint = Vector2.new(0.5, 1)
	floor.Position = UDim2.new(0.5, 0, 1, -6)
	floor.Size = UDim2.new(0.5, 0, 0, 10)
	floor.BackgroundColor3 = Color3.new(0, 0, 0)
	floor.BackgroundTransparency = 0.6
	corner(floor, 999)
	floor.Parent = stage
	if model then
		modelViewport(stage, model, zoom, static)
	end
	return stage
end
-- los rayos de las vitrinas giran despacio
RunService.RenderStepped:Connect(function(dt)
	if openName == nil then return end
	for i = #raysList, 1, -1 do
		local r = raysList[i]
		if not r.Parent then
			table.remove(raysList, i)
		else
			r.Rotation += dt * 12
		end
	end
end)

-- ===== Paneles más anchos para las tarjetas grandes =====
local function widen(p: Panel, w: number)
	w = math.max(w, 900)
	p.frame.Size = UDim2.fromOffset(w, if w > 900 then 640 else 600)
	local c = p.frame:FindFirstChildOfClass("UISizeConstraint")
	if c then
		c.MaxSize = Vector2.new(w, 700)
	end
end

local function pill(parent: Instance, text: string, color: Color3, textColor: Color3?): TextLabel
	local l = label(parent, text, 12, textColor or Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	l.BackgroundTransparency = 0
	l.BackgroundColor3 = color
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, 20)
	l.ZIndex = 3
	corner(l, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = l
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(20, 12, 40)
	st.Thickness = 1.2
	st.Parent = l
	return l
end

local function outlined(l: TextLabel, color: Color3?)
	local st = Instance.new("UIStroke")
	st.Color = color or Color3.fromRGB(15, 10, 30)
	st.Thickness = 1.6
	st.Parent = l
	return l
end

-- ¿ya descubrió esta especie? (para mostrar la silueta en la tienda)
local function discovered(key: string): boolean
	local f = player:FindFirstChild("SpeciesIndex")
	local v = f and f:FindFirstChild(key) :: IntValue?
	return v ~= nil and v.Value > 0
end

-- rango de la especie dentro de su huevo: ◆◇◇ común … ◆◆◆ la más valiosa
local function speciesRank(rarityId: string, key: string?): (number, number)
	local list = Rarities.speciesList(rarityId)
	for i, e in list do
		if e.key == key then
			return i, #list
		end
	end
	return 1, #list
end
local function rankText(i: number, n: number): string
	return string.rep("◆", i) .. string.rep("◇", n - i)
end

-- ===== Mascotas =====
local petsPanel = makePanel("pets", "Tus mascotas")
widen(petsPanel, 800)
do
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(178, 304)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = petsPanel.body
end
local bestBtn = button(petsPanel.footer, "Colocar las mejores", GREEN)
bestBtn.Size = UDim2.fromOffset(170, 44)
local sellStoredBtn = button(petsPanel.footer, "Vender guardadas", GOLD)
sellStoredBtn.Size = UDim2.fromOffset(200, 44)
local slotBtn = button(petsPanel.footer, "Agrandar corral", Color3.fromRGB(150, 120, 255))
slotBtn.Size = UDim2.fromOffset(200, 44)
local compBtn = button(petsPanel.footer, "Mejores compañeros", Color3.fromRGB(80, 190, 255))
compBtn.Size = UDim2.fromOffset(150, 44)
compBtn.TextSize = 13
compBtn.TextWrapped = true
compBtn.Activated:Connect(function() act({ a = "equipBest" }) end)
bestBtn.Activated:Connect(function() act({ a = "autoPlace" }) end)
local sellArmed = 0
sellStoredBtn.Activated:Connect(function()
	if os.clock() - sellArmed < 2.5 then
		act({ a = "sellStored" })
		sellArmed = 0
	else
		sellArmed = os.clock()
		sellStoredBtn.Text = "¿Seguro? Toca otra vez"
		task.delay(2.5, function()
			if renderers.pets then renderers.pets() end
		end)
	end
end)
slotBtn.Activated:Connect(function() act({ a = "dome" }) end)

local function petSort(a: any, b: any): boolean
	if a.placed ~= b.placed then
		return a.placed
	end
	local ra, rb = Rarities.byId[a.r], Rarities.byId[b.r]
	return Eco.petCps(ra.tier, a.m, a.sp, a.lv) > Eco.petCps(rb.tier, b.m, b.sp, b.lv)
end

local armedSell: { [string]: number } = {}

-- tarjeta común para mascotas y huevos (panel de mascotas y pestaña Vender)
local function itemCard(parent: Instance, order: number, pet: any, static: boolean): Frame
	local r = Rarities.byId[pet.r]
	local mut = pet.m and Eco.MUT_BY_ID[pet.m]
	local col = if mut then mut.color else r.color
	local card = Instance.new("Frame")
	card.LayoutOrder = order
	card.BackgroundColor3 = col:Lerp(BG, 0.78)
	corner(card, 16)
	stroke(card, col, if pet.placed then 3 else 1.6)
	local cg = Instance.new("UIGradient")
	cg.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 180))
	cg.Rotation = 90
	cg.Parent = card
	card.Parent = parent
	local stage = showcase(card, col, if pet.egg then eggModel(r.id) else petModel(pet.sp or r.id), 132, if pet.egg then 0.95 else 0.88, static)
	local rib = pill(stage, string.upper(r.name), r.color:Lerp(Color3.new(0, 0, 0), 0.2))
	rib.Position = UDim2.fromOffset(6, 6)
	if mut then
		local mt = pill(stage, "✦ " .. mut.name, mut.color:Lerp(Color3.new(0, 0, 0), 0.25))
		mt.AnchorPoint = Vector2.new(0, 1)
		mt.Position = UDim2.new(0, 6, 1, -6)
	end
	local title = if pet.egg then (if pet.ev then Eco.EVENT.name else "Huevo " .. r.name) else (pet.name or r.creature)
	if not pet.egg and (pet.lv or 1) > 1 then
		local st = pill(stage, Eco.stars(pet.lv), Color3.fromRGB(255, 190, 40), Color3.fromRGB(70, 40, 0))
		st.AnchorPoint = Vector2.new(1, 1)
		st.Position = UDim2.new(1, -6, 1, -6)
	end
	local name = outlined(label(card, title, 18, col:Lerp(Color3.new(1, 1, 1), 0.35), Enum.Font.FredokaOne))
	name.Position = UDim2.fromOffset(10, 146)
	name.Size = UDim2.new(1, -20, 0, 22)
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local info
	if pet.egg then
		info = label(card, "Nace en " .. mmss(Eco.INCUBATE[r.tier]), 13, MUTED, Enum.Font.GothamBold)
	else
		local i, n = speciesRank(r.id, pet.sp)
		info = label(card, "★ " .. Eco.format(Eco.petCps(r.tier, pet.m, pet.sp, pet.lv)) .. "/s   " .. rankText(i, n), 14, GOLD, Enum.Font.FredokaOne)
	end
	info.Position = UDim2.fromOffset(10, 170)
	info.Size = UDim2.new(1, -20, 0, 18)
	return card
end

-- Mascotas al estilo del Índice: cuadrícula de tarjetas a la izquierda y ficha de la elegida a la derecha
local petSel: string? = nil
local petDetail: Frame? = nil
renderers.pets = function()
	if not state then return end
	local body = petsPanel.body
	if not petDetail then
		body.Size = UDim2.new(1, -44 - 320, 1, -160)
		-- los botones de abajo solo bajo la cuadrícula (no debajo de la ficha)
		petsPanel.footer.Size = UDim2.new(1, -44 - 320, 0, 44)
		local FOOT = { [bestBtn] = Color3.fromRGB(60, 190, 105), [sellStoredBtn] = Color3.fromRGB(245, 165, 40), [slotBtn] = Color3.fromRGB(140, 90, 240), [compBtn] = Color3.fromRGB(60, 150, 240) }
		for btn, w in { [bestBtn] = 128, [sellStoredBtn] = 140, [slotBtn] = 132, [compBtn] = 104 } do
			btn.Size = UDim2.fromOffset(w, 48)
			btn.TextSize = 13
			btn.TextWrapped = true
			-- mismo bisel de juego que el resto de botones
			btn:SetAttribute("Polished", true)
			for _, c in btn:GetChildren() do
				if c:IsA("UIGradient") or c:IsA("UIStroke") or c.Name == "Gloss" or c.Name == "CtaGlint" or c:IsA("UICorner") then c:Destroy() end
			end
			btn.BackgroundTransparency = 1
			btn.TextTransparency = 1
			local bv = Kit.bevel(btn, FOOT[btn], true)
			bv.Size = UDim2.fromScale(1, 1)
			bv.ZIndex = 1
			local lab = Kit.text(btn, btn.Text, 13, Color3.new(1, 1, 1), 1.8)
			lab.Size = UDim2.new(1, -10, 1, -6)
			lab.Position = UDim2.fromOffset(5, 1)
			lab.TextWrapped = true
			lab.ZIndex = 2
			btn:GetPropertyChangedSignal("Text"):Connect(function()
				lab.Text = btn.Text
			end)
		end
		Kit.shine(bestBtn, 2.5)
		local grid = body:FindFirstChildOfClass("UIGridLayout")
		if grid then
			grid.CellSize = UDim2.fromOffset(122, 158)
			grid.CellPadding = UDim2.fromOffset(9, 9)
		end
		local d = Instance.new("Frame")
		d.Name = "Detail"
		d.AnchorPoint = Vector2.new(1, 0)
		d.Position = UDim2.new(1, -20, 0, 92)
		d.Size = UDim2.new(0, 310, 1, -112)
		d.BackgroundColor3 = BG2
		corner(d, 18)
		d.Parent = petsPanel.frame
		petDetail = d
	end
	local detail = petDetail :: Frame
	for _, c in body:GetChildren() do
		if c:IsA("Frame") or c:IsA("TextButton") then c:Destroy() end
	end
	for _, c in detail:GetChildren() do
		if not c:IsA("UICorner") then c:Destroy() end
	end
	local storedValue = 0
	local inCorral, eqCount = 0, 0
	local sameCount: { [string]: number } = {}
	local function fkey(pet: any): string
		return string.format("%s|%s|%s|%d", pet.r, tostring(pet.sp), tostring(pet.m), pet.lv or 1)
	end
	for _, pet in state.pets do
		local r = Rarities.byId[pet.r]
		if not pet.placed and not pet.egg and not pet.eq then
			storedValue += Eco.petCps(r.tier, pet.m, pet.sp, pet.lv) * Eco.SELL_FACTOR
		end
		if pet.slot then inCorral += 1 end
		if pet.eq then eqCount += 1 end
		if not pet.egg and not pet.hatching then
			sameCount[fkey(pet)] = (sameCount[fkey(pet)] or 0) + 1
		end
	end
	petsPanel.sub.Text = string.format("Corral %d/%d   Mochila %d/%d   Compañeros %d/%d   ★ %s/s", inCorral, state.slots, state.bag or 0, state.bagCap or 8, eqCount, state.equipMax or 3, Eco.format(state.cps))
	sellStoredBtn.Text = if storedValue > 0 then "Vender guardadas +" .. Eco.format(storedValue) else "Vender guardadas"
	local nextDome = Eco.DOME[state.dome + 1]
	slotBtn.Text = if nextDome then "Corral nv." .. (state.dome + 1) .. "  ★" .. Eco.format(nextDome.cost) else "Corral al máximo"
	local list = table.clone(state.pets)
	table.sort(list, function(a, b)
		if (a.eq == true) ~= (b.eq == true) then return a.eq == true end
		if a.placed ~= b.placed then return a.placed end
		if a.egg ~= b.egg then return a.egg end
		return petSort(a, b)
	end)
	if #list == 0 then
		local l = label(detail, "Aún no tienes mascotas.\n¡Rompe un meteorito para conseguir tu primer huevo!", 16, MUTED, Enum.Font.FredokaOne)
		l.Size = UDim2.new(1, -30, 1, 0)
		l.Position = UDim2.fromOffset(15, 0)
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Center
		return
	end
	local selected = list[1]
	for _, pet in list do
		if pet.id == petSel then selected = pet end
	end
	petSel = selected.id
	local serverNow = workspace:GetServerTimeNow()
	local function status(pet: any): (string, Color3)
		if pet.hatching then return "spark", GOLD end
		if pet.ready then return "spark", GREEN end
		if pet.egg and pet.placed then return "clock", Color3.fromRGB(230, 160, 50) end
		if pet.placed then return "home", Color3.fromRGB(60, 190, 110) end
		if pet.eq then return "paw", Color3.fromRGB(80, 170, 255) end
		return "bag", Color3.fromRGB(110, 100, 170)
	end
	for i, pet in list do
		local r = Rarities.byId[pet.r]
		local mut = pet.m and Eco.MUT_BY_ID[pet.m]
		local col = if mut then mut.color else r.color
		local sel = pet.id == petSel
		local card = Instance.new("TextButton")
		card.Text = ""
		card.AutoButtonColor = false
		card:SetAttribute("Polished", true)
		card.LayoutOrder = i
		card.BackgroundTransparency = 1
		card.Parent = body
		if r.tier >= 5 or mut then
			local rays = Instance.new("ImageLabel")
			rays.BackgroundTransparency = 1
			rays.Image = KArt.rays
			rays.ImageColor3 = col
			rays.ImageTransparency = 0.4
			rays.AnchorPoint = Vector2.new(0.5, 0.5)
			rays.Position = UDim2.fromScale(0.5, 0.38)
			rays.Size = UDim2.fromOffset(190, 190)
			rays.ZIndex = 0
			rays.Parent = card
			TweenService:Create(rays, TweenInfo.new(9, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
		end
		local bev = Kit.bevel(card, if sel then Color3.fromRGB(255, 215, 100) else col:Lerp(Color3.fromRGB(60, 50, 110), 0.3), true)
		bev.Size = UDim2.fromScale(1, 1)
		bev.ZIndex = 0
		local cs = Instance.new("UIStroke")
		cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cs.Thickness = if mut then 3 else 0
		cs.Color = if mut then mut.color else col
		corner(card, 12)
		cs.Parent = card
		if mut and (mut :: any).rainbow then Kit.rainbow(cs, 2) end
		local stage = showcase(card, col, if pet.egg then eggModel(r.id) else petModel(pet.sp or r.id), 104, if pet.egg then 1.0 else 0.92, false)
		stage.Position = UDim2.fromOffset(6, 6)
		stage.Size = UDim2.new(1, -12, 0, 104)
		local ic, icCol = status(pet)
		local st = label(stage, "", 14, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		Kit.icon(st, ic, 22).ZIndex = 5
		st.BackgroundTransparency = 0
		st.BackgroundColor3 = icCol
		st.AnchorPoint = Vector2.new(1, 0)
		st.Position = UDim2.new(1, -4, 0, 4)
		st.Size = UDim2.fromOffset(24, 24)
		st.TextXAlignment = Enum.TextXAlignment.Center
		st.ZIndex = 4
		corner(st, 12)
		if not pet.egg and (pet.lv or 1) > 1 then
			local sp = pill(stage, Eco.stars(pet.lv), Color3.fromRGB(255, 190, 40), Color3.fromRGB(70, 40, 0))
			sp.Position = UDim2.fromOffset(4, 4)
		end
		local nm = label(card, if pet.egg then "Huevo " .. r.name else (pet.name or r.creature), 14, col:Lerp(Color3.new(1, 1, 1), 0.4), Enum.Font.FredokaOne)
		nm.Position = UDim2.fromOffset(6, 114)
		nm.Size = UDim2.new(1, -12, 0, 18)
		nm.TextXAlignment = Enum.TextXAlignment.Center
		nm.TextTruncate = Enum.TextTruncate.AtEnd
		nm.TextColor3 = Color3.new(1, 1, 1)
		local nms = Instance.new("UIStroke")
		nms.Color = Kit.INK
		nms.Thickness = 2
		nms.Parent = nm
		local info = label(card, if pet.egg then (if pet.placed then mmss((pet.hatchAt or serverNow) - serverNow) else "Sin incubar") else "★ " .. Eco.format(Eco.petCps(r.tier, pet.m, pet.sp, pet.lv)) .. "/s", 12, if pet.egg then MUTED else GOLD, Enum.Font.FredokaOne)
		info.Position = UDim2.fromOffset(6, 133)
		info.Size = UDim2.new(1, -12, 0, 16)
		info.TextXAlignment = Enum.TextXAlignment.Center
		card.Activated:Connect(function()
			petSel = pet.id
			renderers.pets()
		end)
	end
	-- ===== ficha de la elegida =====
	local pet = selected
	local r = Rarities.byId[pet.r]
	local mut = pet.m and Eco.MUT_BY_ID[pet.m]
	local col = if mut then mut.color else r.color
	detail.BackgroundTransparency = 1
	local dbev = Kit.bevel(detail, col:Lerp(Color3.fromRGB(50, 40, 95), 0.55))
	dbev.Size = UDim2.fromScale(1, 1)
	dbev.ZIndex = 0
	local stage = showcase(detail, col, if pet.egg then eggModel(r.id) else petModel(pet.sp or r.id), 190, if pet.egg then 1.0 else 0.85, false)
	stage.Position = UDim2.fromOffset(10, 10)
	stage.Size = UDim2.new(1, -20, 0, 190)
	local vp = stage:FindFirstChildWhichIsA("ViewportFrame", true)
	if vp then vp:SetAttribute("Live", true) end
	if mut then
		local mb = Kit.burst(detail, if (mut :: any).mult then "x" .. tostring((mut :: any).mult) else "✦", mut.color, 64)
		mb.Position = UDim2.new(1, -66, 0, 2)
		mb.ZIndex = 6
		Kit.sway(mb, 10, 0.6)
		if (mut :: any).rainbow then
			local sst = Instance.new("UIStroke")
			sst.Thickness = 4
			sst.Color = Color3.new(1, 1, 1)
			sst.Parent = stage
			Kit.rainbow(sst, 2)
		end
	end
	local nm = label(detail, if pet.egg then (if pet.ev then Eco.EVENT.name else "Huevo " .. r.name) else (pet.name or r.creature), 24, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	nm.Position = UDim2.fromOffset(16, 206)
	nm.Size = UDim2.new(1, -32, 0, 28)
	nm.TextTruncate = Enum.TextTruncate.AtEnd
	local tags = Instance.new("Frame")
	tags.BackgroundTransparency = 1
	tags.Position = UDim2.fromOffset(16, 236)
	tags.Size = UDim2.new(1, -32, 0, 22)
	tags.Parent = detail
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.Padding = UDim.new(0, 6)
	tl.Parent = tags
	pill(tags, string.upper(r.name), r.color:Lerp(Color3.new(0, 0, 0), 0.15))
	if mut then pill(tags, "✦ " .. mut.name, mut.color:Lerp(Color3.new(0, 0, 0), 0.25)) end
	if not pet.egg and (pet.lv or 1) > 1 then pill(tags, Eco.stars(pet.lv), Color3.fromRGB(255, 190, 40), Color3.fromRGB(70, 40, 0)) end
	-- datos en filas (como la ficha del Índice)
	local rows = Instance.new("Frame")
	rows.Position = UDim2.fromOffset(16, 266)
	rows.Size = UDim2.new(1, -32, 0, 84)
	rows.BackgroundColor3 = Color3.fromRGB(18, 15, 40)
	corner(rows, 12)
	rows.Parent = detail
	local sellValue = if pet.egg then math.floor(Eco.CPS[r.tier] * Eco.SELL_FACTOR * Eco.EGG_SELL) else Eco.petCps(r.tier, pet.m, pet.sp, pet.lv) * Eco.SELL_FACTOR
	local ic, _ = status(pet)
	local stText = if pet.hatching then "¡Naciendo!" elseif pet.ready then "¡Listo para abrir!" elseif pet.egg and pet.placed then "Incubando" elseif pet.placed then "En tu corral" elseif pet.eq then "Te acompaña" else "En la mochila"
	local data = {
		{ if pet.egg then "Nace en" else "Produce", if pet.egg then mmss(if pet.placed then (pet.hatchAt or serverNow) - serverNow else Eco.INCUBATE[r.tier]) else "★ " .. Eco.format(Eco.petCps(r.tier, pet.m, pet.sp, pet.lv)) .. "/s" },
		{ "Se vende por", "★ " .. Eco.format(sellValue) },
		{ "Estado", stText },
	}
	for k, row in data do
		local y = 6 + (k - 1) * 26
		local a1 = label(rows, row[1], 13, MUTED, Enum.Font.GothamBold)
		a1.Position = UDim2.fromOffset(12, y)
		a1.Size = UDim2.new(0.5, -12, 0, 22)
		local a2 = label(rows, row[2], 14, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		a2.Position = UDim2.new(0.5, 0, 0, y)
		a2.Size = UDim2.new(0.5, -12, 0, 22)
		a2.TextXAlignment = Enum.TextXAlignment.Right
	end
	if pet.hatching then return end
	-- acciones
	local acts = Instance.new("Frame")
	acts.BackgroundTransparency = 1
	acts.AnchorPoint = Vector2.new(0, 1)
	acts.Position = UDim2.new(0, 16, 1, -12)
	acts.Size = UDim2.new(1, -32, 0, 104)
	acts.Parent = detail
	local function act2(text: string, color: Color3, x: number, y: number, w: number, fn: () -> (), textColor: Color3?): TextLabel
		local bt, bl = Kit.button(acts, text, color, 15)
		bt.Position = UDim2.new(x, if x > 0 then 4 else 0, 0, y)
		bt.Size = UDim2.new(w, if w < 1 then -4 else 0, 0, 50)
		bt.Activated:Connect(fn)
		return bl
	end
	act2(if pet.placed then "Guardar" else (if pet.egg then "Incubar" else "Colocar"), if pet.placed then Color3.fromRGB(70, 62, 110) else GREEN, 0, 0, if pet.egg then 0.5 else 0.5, function()
		act({ a = if pet.placed then "store" else "place", id = pet.id })
	end, if pet.placed then TEXT else nil)
	local sellBtn: TextLabel
	sellBtn = act2("Vender ★" .. Eco.format(sellValue), GOLD, 0.5, 0, 0.5, function()
		if armedSell[pet.id] and os.clock() - armedSell[pet.id] < 2.5 then
			act({ a = "sell", id = pet.id })
		else
			armedSell[pet.id] = os.clock()
			sellBtn.Text = "¿Seguro?"
		end
	end)
	-- huevo incubando: que nazca ya (Robux, o un "Nacer ya" que ya tengas guardado)
	if pet.egg and pet.placed and not pet.ready then
		local tokens = state.hatchTokens or 0
		local hl = act2(if tokens > 0 then "NACER YA (tienes " .. tokens .. ")" else "NACER YA  R$ " .. Eco.PRODUCTS.hatch.robux, Color3.fromRGB(240, 130, 40), 0, 56, 1, function()
			if (state.hatchTokens or 0) > 0 then
				act({ a = "hatchToken", id = pet.id })
			else
				local sb = player.PlayerGui:FindFirstChild("ShopBuy") :: BindableEvent?
				if sb then sb:Fire("hatch", pet.id) end
			end
		end)
		Kit.shine(hl.Parent :: GuiObject, 1.4)
	end
	if not pet.egg then
		act2(if pet.eq then "Quitar" else "Seguir", if pet.eq then Color3.fromRGB(70, 62, 110) else Color3.fromRGB(80, 170, 255), 0, 56, 0.5, function()
			act({ a = "equip", id = pet.id })
		end, if pet.eq then TEXT else nil)
		local have = sameCount[fkey(pet)] or 0
		local maxed = (pet.lv or 1) >= Eco.STAR_MAX
		local canFuse = have >= Eco.FUSE_NEED and not maxed
		local fl = act2(if maxed then "★★★ Máx" else string.format("Fusionar %d/%d", math.min(have, Eco.FUSE_NEED), Eco.FUSE_NEED),
			if canFuse then Color3.fromRGB(255, 110, 210) else Color3.fromRGB(80, 72, 120), 0.5, 56, 0.5, function()
				if canFuse then act({ a = "fuse", id = pet.id }) end
			end, if canFuse then nil else MUTED)
		if canFuse then
			Kit.shine(fl.Parent :: GuiObject, 0.5)
			local fb = Kit.burst(acts, "¡YA!", Color3.fromRGB(255, 70, 110), 40)
			fb.Position = UDim2.new(1, -30, 0, 40)
			fb.ZIndex = 6
			Kit.sway(fb, 12, 0.4)
		end
	end
end

local function kIcon(parent: Instance, img: string, size: number, x: number, y: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.BackgroundTransparency = 1
	i.Image = img
	i.Size = UDim2.fromOffset(size, size)
	i.Position = UDim2.fromOffset(x, y)
	i.Parent = parent
	return i
end
-- Los ViewportFrame que se mueven se redibujan enteros en cada cuadro (eso bajaba los FPS en las tiendas).
-- Aquí el 3D se dibuja UNA vez y lo que flota/se balancea es el cuadro 2D: va fluido y no cuesta nada.
local function floatGui(g: GuiObject, dy: number, tilt: number, period: number)
	-- solo se balancea (rotación): mover unos píxeles arriba/abajo se veía a saltos, como a pocos FPS
	if tilt ~= 0 then
		g.Rotation = -tilt
		TweenService:Create(g, TweenInfo.new(period * 1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = tilt }):Play()
	end
end
-- ===== Tienda de huevos: mostrador con pedestales y etiquetas de precio =====
local marketPanel = makePanel("market", "Tienda de Huevos")
local marketCanvas: Frame
do
	marketPanel.body.Visible = false
	marketPanel.footer.Visible = false
	local c = Instance.new("Frame")
	c.Name = "Canvas"
	c.BackgroundTransparency = 1
	c.Position = UDim2.fromOffset(22, 92)
	c.Size = UDim2.new(1, -44, 1, -112)
	c.Parent = marketPanel.frame
	marketCanvas = c
end
local marketTab = "buy"
local marketSel: string? = nil

-- fila "Puede salir": cada especie del huevo con su probabilidad (silueta si no la descubriste)
local function eggContents(parent: Instance, rarityId: string, y: number)
	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(10, y)
	row.Size = UDim2.new(1, -20, 0, 84)
	row.BackgroundColor3 = Color3.fromRGB(18, 14, 40)
	row.BackgroundTransparency = 0.2
	corner(row, 12)
	row.Parent = parent
	local head = label(row, "Puede salir:", 11, MUTED, Enum.Font.GothamBold)
	head.Position = UDim2.fromOffset(8, 2)
	head.Size = UDim2.new(1, -16, 0, 14)
	head.TextXAlignment = Enum.TextXAlignment.Left
	local holder = Instance.new("Frame")
	holder.Position = UDim2.fromOffset(4, 16)
	holder.Size = UDim2.new(1, -8, 1, -18)
	holder.BackgroundTransparency = 1
	holder.Parent = row
	local hl = Instance.new("UIListLayout")
	hl.FillDirection = Enum.FillDirection.Horizontal
	hl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	hl.Padding = UDim.new(0, 4)
	hl.Parent = holder
	local list = Rarities.speciesList(rarityId)
	for i, e in list do
		local cell = Instance.new("Frame")
		cell.LayoutOrder = i
		cell.Size = UDim2.new(1 / #list, -4, 1, 0)
		cell.BackgroundTransparency = 1
		cell.Parent = holder
		local known = discovered(e.key)
		local pm = petModel(e.key)
		if pm then
			local vp = modelViewport(cell, pm, 0.75, true)
			vp.Size = UDim2.new(1, 0, 1, -16)
			vp.ImageColor3 = if known then Color3.new(1, 1, 1) else Color3.fromRGB(10, 8, 25)
		end
		local pct = label(cell, string.format("%d%%", math.floor((e.chance or 0) * 100 + 0.5)), 13, if i == #list and #list > 1 then GOLD else TEXT, Enum.Font.FredokaOne)
		pct.AnchorPoint = Vector2.new(0, 1)
		pct.Position = UDim2.fromScale(0, 1)
		pct.Size = UDim2.new(1, 0, 0, 16)
		outlined(pct)
		if not known then
			local q = label(cell, "?", 18, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
			q.Position = UDim2.fromScale(0, 0)
			q.Size = UDim2.new(1, 0, 1, -16)
			outlined(q)
		end
	end
end

renderers.market = function()
	if not state then return end
	local cv = marketCanvas
	for _, c in cv:GetChildren() do c:Destroy() end
	local coinsV = coinsValue()
	local have = if coinsV then coinsV.Value else 0
	-- pestañas
	local function tab(x: number, text: string, id: string, col: Color3)
		local on = marketTab == id
		local b, l = Kit.button(cv, text, if on then col else Color3.fromRGB(70, 62, 110), 18)
		b.Position = UDim2.fromOffset(x, if on then 0 else 4)
		b.Size = UDim2.fromOffset(150, if on then 50 else 46)
		b.Activated:Connect(function()
			if marketTab ~= id then
				marketTab = id
				marketSel = nil
				renderers.market()
			end
		end)
	end
	tab(0, "Comprar", "buy", Color3.fromRGB(255, 120, 190))
	tab(158, "Vender", "sell", Color3.fromRGB(255, 180, 40))
	-- repisa
	local shelf = Kit.bevel(cv, Color3.fromRGB(70, 50, 120))
	shelf.Position = UDim2.fromOffset(0, 56)
	shelf.Size = UDim2.fromOffset(856, 224)
	Kit.starfield(shelf, 0.6)
	local row = Instance.new("ScrollingFrame")
	row.BackgroundTransparency = 1
	row.BorderSizePixel = 0
	row.Position = UDim2.fromOffset(8, 4)
	row.Size = UDim2.new(1, -16, 1, -14)
	row.ScrollBarThickness = 5
	row.ScrollingDirection = Enum.ScrollingDirection.X
	row.AutomaticCanvasSize = Enum.AutomaticSize.X
	row.CanvasSize = UDim2.new()
	row.Parent = shelf
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 4)
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Parent = row
	-- un hueco de la repisa: brillo, pedestal, huevo y etiqueta
	local function slot(order: number, col: Color3, model: Model?, isEgg: boolean, sel: boolean, price: string, priceCol: Color3, top: string?, soldOut: boolean, onClick: () -> ())
		local b = Instance.new("TextButton")
		b.Text = ""
		b.BackgroundTransparency = 1
		b.AutoButtonColor = false
		b:SetAttribute("Polished", true)
		b.LayoutOrder = order
		b.Size = UDim2.fromOffset(136, 206)
		b.Parent = row
		if sel then
			local gl = Instance.new("ImageLabel")
			gl.BackgroundTransparency = 1
			gl.Image = KArt.rays
			gl.ImageColor3 = col
			gl.ImageTransparency = 0.35
			gl.AnchorPoint = Vector2.new(0.5, 0.5)
			gl.Position = UDim2.fromOffset(68, 78)
			gl.Size = UDim2.fromOffset(190, 190)
			gl.Parent = b
			TweenService:Create(gl, TweenInfo.new(10, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
		end
		local ped = Kit.pedestal(b, col:Lerp(Color3.new(1, 1, 1), 0.15))
		ped.Position = UDim2.fromOffset(14, 98)
		ped.Size = UDim2.fromOffset(108, 64)
		local hold = Instance.new("Frame")
		hold.BackgroundTransparency = 1
		hold.Position = UDim2.fromOffset(8, 4)
		hold.Size = UDim2.fromOffset(120, 120)
		hold.Parent = b
		if model then
			local vp = modelViewport(hold, model, if isEgg then 0.9 else 0.85, true)
			if soldOut then vp.ImageColor3 = Color3.fromRGB(90, 85, 110) end
		end
		if sel then floatGui(hold, 6, 4, 0.9) end
		local tg = Kit.tag(b, price, priceCol, 124, 46)
		tg.Position = UDim2.fromOffset(6, 158)
		tg.Rotation = if order % 2 == 0 then 3 else -3
		if top then
			local bs = Kit.burst(b, top, Color3.fromRGB(255, 90, 140), 46)
			bs.Position = UDim2.fromOffset(92, 0)
		end
		if soldOut then
			local so = Kit.text(b, "AGOTADO", 20, Color3.new(1, 1, 1), 2.5)
			so.BackgroundTransparency = 0
			so.BackgroundColor3 = Color3.fromRGB(230, 60, 80)
			so.AnchorPoint = Vector2.new(0.5, 0.5)
			so.Position = UDim2.fromOffset(68, 70)
			so.Size = UDim2.fromOffset(130, 30)
			so.Rotation = -14
			so.ZIndex = 5
		end
		if sel then
			local arrow = Kit.text(b, "▼", 22, Color3.new(1, 1, 1), 2)
			arrow.Position = UDim2.fromOffset(56, -6)
			arrow.Size = UDim2.fromOffset(24, 20)
		end
		if not sel then
			b.MouseEnter:Connect(function()
				TweenService:Create(hold, TweenInfo.new(0.15), { Position = UDim2.fromOffset(8, -4) }):Play()
			end)
			b.MouseLeave:Connect(function()
				TweenService:Create(hold, TweenInfo.new(0.15), { Position = UDim2.fromOffset(8, 4) }):Play()
			end)
		end
		b.Activated:Connect(onClick)
	end
	-- zona de abajo: vitrina grande + datos + botón
	local function detailArea(col: Color3, model: Model?, isEgg: boolean, title: string, tags: { { string } }): (Frame, Frame)
		local st = Kit.stage(cv, col)
		st.Position = UDim2.fromOffset(0, 292)
		st.Size = UDim2.fromOffset(210, 196)
		if model then
			local h = Instance.new("Frame")
			h.BackgroundTransparency = 1
			h.Size = UDim2.fromScale(1, 1)
			h.Parent = st
			modelViewport(h, model, if isEgg then 1.25 else 1.1, true)
			floatGui(h, 8, 5, 1.1)
		end
		local info = Instance.new("Frame")
		info.BackgroundTransparency = 1
		info.Position = UDim2.fromOffset(224, 288)
		info.Size = UDim2.fromOffset(380, 200)
		info.Parent = cv
		local nm = Kit.text(info, title, 28, col:Lerp(Color3.new(1, 1, 1), 0.35), 3)
		nm.Size = UDim2.new(1, 0, 0, 34)
		nm.TextXAlignment = Enum.TextXAlignment.Left
		nm.TextScaled = true
		local ntc = Instance.new("UITextSizeConstraint")
		ntc.MaxTextSize = 28
		ntc.Parent = nm
		local tr = Instance.new("Frame")
		tr.BackgroundTransparency = 1
		tr.Position = UDim2.fromOffset(0, 38)
		tr.Size = UDim2.new(1, 0, 0, 24)
		tr.Parent = info
		local tl = Instance.new("UIListLayout")
		tl.FillDirection = Enum.FillDirection.Horizontal
		tl.Padding = UDim.new(0, 6)
		tl.Parent = tr
		for _, t in tags do
			pill(tr, t[1], Color3.fromHex(t[2]))
		end
		local act = Instance.new("Frame")
		act.BackgroundTransparency = 1
		act.Position = UDim2.fromOffset(616, 292)
		act.Size = UDim2.fromOffset(240, 182)
		act.Parent = cv
		return info, act
	end
	local function infoRow(info: Frame, y: number, img: string, name: string, value: string)
		kIcon(info, img, 34, 0, y)
		local n = Kit.text(info, name, 15, Color3.fromRGB(210, 205, 245), 1.5)
		n.Position = UDim2.fromOffset(40, y + 8)
		n.Size = UDim2.fromOffset(120, 18)
		n.TextXAlignment = Enum.TextXAlignment.Left
		local v = Kit.text(info, value, 19, Color3.new(1, 1, 1), 2)
		v.Position = UDim2.fromOffset(150, y + 6)
		v.Size = UDim2.fromOffset(220, 22)
		v.TextXAlignment = Enum.TextXAlignment.Left
	end
	if marketTab == "buy" then
		local offers = state.market or {}
		local selO = offers[1]
		for _, o in offers do
			if o.key == marketSel then selO = o end
		end
		if selO then marketSel = selO.key end
		for k, o in offers do
			local r = Rarities.byId[o.r]
			local mut = o.m and Eco.MUT_BY_ID[o.m]
			local col = if mut then mut.color else r.color
			local isEgg = o.kind == "egg"
			local can = o.stock > 0 and have >= o.price
			slot(k, col, if isEgg then eggModel(r.id) else petModel(r.id), isEgg, o == selO,
				"★ " .. Eco.format(o.price), if can then Color3.fromRGB(255, 196, 50) else Color3.fromRGB(120, 110, 150),
				if o.stock > 0 then "x" .. o.stock else nil, o.stock <= 0, function()
					marketSel = o.key
					renderers.market()
				end)
		end
		if not selO then return end
		local o = selO
		local r = Rarities.byId[o.r]
		local mut = o.m and Eco.MUT_BY_ID[o.m]
		local col = if mut then mut.color else r.color
		local isEgg = o.kind == "egg"
		local tags = { { string.upper(r.name), r.color:Lerp(Color3.new(0, 0, 0), 0.15):ToHex() } }
		if mut then table.insert(tags, { "✦ " .. mut.name, mut.color:Lerp(Color3.new(0, 0, 0), 0.25):ToHex() }) end
		local info, actF = detailArea(col, if isEgg then eggModel(r.id) else petModel(r.id), isEgg,
			if isEgg then "Huevo " .. r.name else (if mut then mut.name .. " " else "") .. r.creature, tags)
		if isEgg then
			local list = Rarities.speciesList(r.id)
			local best = list[#list]
			infoRow(info, 64, KArt.egg, "Nace en", mmss(Eco.INCUBATE[r.tier]))
			infoRow(info, 98, KArt.coins, "Produce", string.format("★ %s – %s/s", Eco.format(Eco.petCps(r.tier, nil, list[1] and list[1].key)), Eco.format(Eco.petCps(r.tier, nil, best and best.key))))
			eggContents(info, r.id, 132)
		else
			infoRow(info, 64, KArt.coins, "Produce", "★ " .. Eco.format(Eco.petCps(r.tier, o.m)) .. "/s")
			infoRow(info, 98, KArt.spark, "Mutación", if mut then mut.name else "—")
		end
		local can = o.stock > 0 and have >= o.price
		local b, bl = Kit.button(actF, if o.stock <= 0 then "AGOTADO" elseif can then "COMPRAR" else "TE FALTAN", if can then Color3.fromRGB(60, 200, 110) else Color3.fromRGB(80, 72, 120), 26)
		b.Position = UDim2.fromOffset(0, 70)
		b.Size = UDim2.fromOffset(240, 84)
		local pr = Kit.text(actF, if can or o.stock <= 0 then "★ " .. Eco.format(o.price) else "★ " .. Eco.format(o.price - have), 30, Color3.fromRGB(255, 215, 80), 3)
		pr.Position = UDim2.fromOffset(0, 18)
		pr.Size = UDim2.fromOffset(240, 40)
		if can then Kit.shine(b) end
		b.Activated:Connect(function()
			if can then act({ a = "buy", key = o.key }) end
		end)
		-- si faltan monedas: atajo a los paquetes de monedas de la Tienda R$
		if o.stock > 0 and not can then
			local mb = Kit.button(actF, "VER MONEDAS", Color3.fromRGB(245, 160, 40), 17)
			mb.Position = UDim2.fromOffset(20, 160)
			mb.Size = UDim2.fromOffset(200, 46)
			mb.Activated:Connect(function()
				player:SetAttribute("ShopTab", "coins")
				local eo = player.PlayerGui:FindFirstChild("ExtrasOpen") :: BindableEvent?
				if eo then eo:Fire("passes") end
			end)
		end
	else
		local list = {}
		for _, pet in state.pets do
			if not (pet.placed or pet.hatching or pet.eq) then table.insert(list, pet) end
		end
		table.sort(list, petSort)
		local selP = list[1]
		for _, pet in list do
			if pet.id == marketSel then selP = pet end
		end
		local function valueOf(pet: any): number
			local r = Rarities.byId[pet.r]
			return if pet.egg then math.floor(Eco.CPS[r.tier] * Eco.SELL_FACTOR * Eco.EGG_SELL) else Eco.petCps(r.tier, pet.m, pet.sp, pet.lv) * Eco.SELL_FACTOR
		end
		for k, pet in list do
			local r = Rarities.byId[pet.r]
			local mut = pet.m and Eco.MUT_BY_ID[pet.m]
			local col = if mut then mut.color else r.color
			slot(k, col, if pet.egg then eggModel(r.id) else petModel(pet.sp or r.id), pet.egg == true, pet == selP,
				"★ " .. Eco.format(valueOf(pet)), Color3.fromRGB(255, 196, 50), nil, false, function()
					marketSel = pet.id
					renderers.market()
				end)
		end
		if not selP then
			local l = Kit.text(cv, "Tu mochila está vacía: no hay nada para vender.", 20, Color3.fromRGB(210, 205, 245), 2)
			l.Position = UDim2.fromOffset(0, 380)
			l.Size = UDim2.new(1, 0, 0, 30)
			return
		end
		marketSel = selP.id
		local r = Rarities.byId[selP.r]
		local mut = selP.m and Eco.MUT_BY_ID[selP.m]
		local col = if mut then mut.color else r.color
		local tags = { { string.upper(r.name), r.color:Lerp(Color3.new(0, 0, 0), 0.15):ToHex() } }
		if mut then table.insert(tags, { "✦ " .. mut.name, mut.color:Lerp(Color3.new(0, 0, 0), 0.25):ToHex() }) end
		local info, actF = detailArea(col, if selP.egg then eggModel(r.id) else petModel(selP.sp or r.id), selP.egg == true,
			if selP.egg then "Huevo " .. r.name else (selP.name or r.creature), tags)
		local value = valueOf(selP)
		infoRow(info, 64, if selP.egg then KArt.egg else KArt.coins, if selP.egg then "Nace en" else "Produce",
			if selP.egg then mmss(Eco.INCUBATE[r.tier]) else "★ " .. Eco.format(Eco.petCps(r.tier, selP.m, selP.sp, selP.lv)) .. "/s")
		infoRow(info, 98, KArt.coin, "Te dan", "★ " .. Eco.format(value))
		local pr = Kit.text(actF, "+★ " .. Eco.format(value), 30, Color3.fromRGB(255, 215, 80), 3)
		pr.Position = UDim2.fromOffset(0, 18)
		pr.Size = UDim2.fromOffset(240, 40)
		local b, bl = Kit.button(actF, "VENDER", Color3.fromRGB(255, 170, 40), 26)
		b.Position = UDim2.fromOffset(0, 70)
		b.Size = UDim2.fromOffset(240, 84)
		b.Activated:Connect(function()
			if armedSell[selP.id] and os.clock() - armedSell[selP.id] < 2.5 then
				act({ a = "sell", id = selP.id })
			else
				armedSell[selP.id] = os.clock()
				bl.Text = "¿SEGURO?"
			end
		end)
	end
end

-- ===== Mejoras =====
local upPanel = makePanel("upgrades", "Mejoras")

-- ===== Armería Estelar: carrusel con el arma en grande girando =====
local armoryPanel = makePanel("armory", "Armería Estelar")
do
	armoryPanel.frame.Size = UDim2.fromOffset(900, 600)
	local sc = armoryPanel.frame:FindFirstChildOfClass("UISizeConstraint")
	if sc then
		sc.MaxSize = Vector2.new(900, 600)
		sc.MinSize = Vector2.new(330, 420)
	end
	armoryPanel.body.Size = UDim2.new(1, -44, 1, -112)
end
local weaponModels = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("WeaponModels")
local armoryIdx: number? = nil
local armorySpin: RBXScriptConnection? = nil
local armoryBuyRefresh: (() -> ())? = nil

local function shade(c: Color3, k: number): Color3
	return c:Lerp(Color3.new(0, 0, 0), k)
end

local function statBar(parent: Instance, y: number, name: string, valueText: string, fill: number, color: Color3, delta: string?)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Position = UDim2.new(0, 0, 0, y)
	row.Size = UDim2.new(1, 0, 0, 40)
	row.Parent = parent
	local n = label(row, name, 14, MUTED, Enum.Font.GothamBold)
	n.Size = UDim2.new(0.5, 0, 0, 18)
	local v = label(row, valueText, 15, TEXT, Enum.Font.GothamBlack)
	v.AnchorPoint = Vector2.new(1, 0)
	v.Position = UDim2.new(1, 0, 0, 0)
	v.Size = UDim2.new(0.5, 0, 0, 18)
	v.TextXAlignment = Enum.TextXAlignment.Right
	if delta then
		v.RichText = true
		v.Text = valueText .. "  <font color=\"#5CE08C\">" .. delta .. "</font>"
	end
	local track = Instance.new("Frame")
	track.Position = UDim2.fromOffset(0, 22)
	track.Size = UDim2.new(1, 0, 0, 12)
	track.BackgroundColor3 = Color3.fromRGB(14, 12, 30)
	corner(track, 6)
	track.Parent = row
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = color
	corner(bar, 6)
	bar.Parent = track
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
	g.Rotation = 90
	g.Parent = bar
	TweenService:Create(bar, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(math.clamp(fill, 0.05, 1), 1),
	}):Play()
end

local function roundButton(parent: Instance, text: string, color: Color3): TextButton
	local b = button(parent, text, color, Color3.new(1, 1, 1))
	b.Size = UDim2.fromOffset(46, 46)
	b.TextSize = 30
	b.ZIndex = 5
	corner(b, 23)
	return b
end

renderers.armory = function()
	if not state then return end
	local body = armoryPanel.body
	body.ScrollingEnabled = false
	body.AutomaticCanvasSize = Enum.AutomaticSize.None
	body.CanvasSize = UDim2.new()
	if armorySpin then
		armorySpin:Disconnect()
		armorySpin = nil
	end
	for _, c in body:GetChildren() do c:Destroy() end
	local owned = state.weapons or { scrap = true }
	local current = state.weapon or "scrap"
	local cw = Eco.WEAPON_BY_ID[current]
	if not armoryIdx then
		armoryIdx = (cw :: any).index or 1
		for k, ww in Eco.WEAPONS do
			if not owned[ww.id] then
				armoryIdx = k
				break
			end
		end
	end
	local i = math.clamp(armoryIdx :: number, 1, #Eco.WEAPONS)
	local w = Eco.WEAPONS[i]
	local prev = Eco.WEAPONS[i - 1]
	local locked = prev ~= nil and not owned[prev.id] and not owned[w.id]
	armoryPanel.sub.Text = string.format("Arma equipada: %s", cw.name)

	local function weaponVp(parent: Instance, id: string, dark: boolean): (ViewportFrame, Model?, Vector3)
		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.Ambient = Color3.fromRGB(170, 165, 200)
		vp.LightColor = Color3.new(1, 1, 1)
		vp.LightDirection = Vector3.new(-0.6, -1, -0.5)
		vp.ImageColor3 = if dark then Color3.fromRGB(25, 20, 45) else Color3.new(1, 1, 1)
		vp.Parent = parent
		local cam = Instance.new("Camera")
		cam.FieldOfView = 30
		cam.Parent = vp
		vp.CurrentCamera = cam
		local src = weaponModels:FindFirstChild(id)
		if not src then return vp, nil, Vector3.one end
		local m = src:Clone()
		local bcf, bsize = m:GetBoundingBox()
		m.WorldPivot = bcf
		m:PivotTo(CFrame.Angles(0, math.pi / 2 + 0.3, 0))
		m.Parent = vp
		local dist = bsize.Magnitude * 1.9
		cam.CFrame = CFrame.lookAt(Vector3.new(0, bsize.Magnitude * 0.2, dist), Vector3.zero)
		return vp, m, bsize
	end

	-- estante con las 9 armas arriba
	local rack = Kit.bevel(body, Color3.fromRGB(40, 46, 90))
	rack.Position = UDim2.fromOffset(0, 0)
	rack.Size = UDim2.fromOffset(856, 108)
	for k, ww in Eco.WEAPONS do
		local mine = owned[ww.id]
		local prevW = Eco.WEAPONS[k - 1]
		local isLocked = prevW ~= nil and not owned[prevW.id] and not mine
		local sel = k == i
		local slot = Instance.new("ImageButton")
		slot.BackgroundTransparency = 1
		slot.Image = KArt.bevelSmall
		slot.ScaleType = Enum.ScaleType.Slice
		slot.SliceCenter = Rect.new(24, 24, 104, 96)
		slot.SliceScale = 0.5
		slot.ImageColor3 = if sel then Color3.fromRGB(255, 215, 110) elseif mine then ww.color:Lerp(Color3.fromRGB(60, 60, 100), 0.45) else Color3.fromRGB(70, 70, 110)
		slot.AutoButtonColor = false
		slot:SetAttribute("Polished", true)
		slot.Position = UDim2.fromOffset(14 + (k - 1) * 92, if sel then 6 else 12)
		slot.Size = UDim2.fromOffset(84, 84)
		slot.Parent = rack
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(6, 4)
		holder.Size = UDim2.new(1, -12, 1, -18)
		holder.Parent = slot
		weaponVp(holder, ww.id, isLocked)
		if isLocked then
			Kit.icon(slot, "lock", 40)
		end
		if current == ww.id then
			local bd = Kit.badge(slot, true, 26)
			bd.Position = UDim2.fromOffset(62, -8)
		end
		local num = Kit.text(slot, tostring(k), 14, Color3.new(1, 1, 1), 2)
		num.Position = UDim2.fromOffset(6, 4)
		num.Size = UDim2.fromOffset(16, 16)
		slot.Activated:Connect(function()
			armoryIdx = k
			renderers.armory()
		end)
	end

	-- vitrina grande del arma elegida
	local stage = Kit.stage(body, w.color)
	stage.Position = UDim2.fromOffset(0, 122)
	stage.Size = UDim2.fromOffset(430, 366)
	local ped = Kit.pedestal(stage, w.color:Lerp(Color3.new(1, 1, 1), 0.2))
	ped.AnchorPoint = Vector2.new(0.5, 1)
	ped.Position = UDim2.new(0.5, 0, 1, -8)
	ped.Size = UDim2.fromOffset(250, 146)
	local vpHolder = Instance.new("Frame")
	vpHolder.BackgroundTransparency = 1
	vpHolder.Position = UDim2.fromOffset(20, 20)
	vpHolder.Size = UDim2.new(1, -40, 1, -110)
	vpHolder.Parent = stage
	local vp, model, bsize = weaponVp(vpHolder, w.id, locked)
	vp.Size = UDim2.fromScale(1, 1.15)
	if model then
		(model :: Model):PivotTo(CFrame.Angles(0, math.pi / 2 + 0.35, 0) * CFrame.Angles(0.15, 0, 0))
	end
	floatGui(vpHolder, 10, 4, 1.2)
	if locked then
		local lk = Kit.icon(stage, "lock", 90)
		lk.Position = UDim2.fromScale(0.5, 0.4)
	end
	local lvl = Kit.burst(stage, "NV " .. i, Color3.fromRGB(255, 190, 40), 74)
	lvl.Position = UDim2.fromOffset(10, 10)
	local nav = function(x: number, txt: string, d: number)
		local b = Kit.button(stage, txt, w.color:Lerp(Color3.new(0, 0, 0), 0.25), 34)
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.new(x, 0, 0.5, 0)
		b.Size = UDim2.fromOffset(54, 60)
		b.Activated:Connect(function()
			armoryIdx = ((i - 1 + d) % #Eco.WEAPONS) + 1
			renderers.armory()
		end)
	end
	nav(0.08, "‹", -1)
	nav(0.92, "›", 1)

	-- ficha
	local info = Instance.new("Frame")
	info.BackgroundTransparency = 1
	info.Position = UDim2.fromOffset(446, 122)
	info.Size = UDim2.fromOffset(410, 366)
	info.Parent = body
	local nm = Kit.text(info, w.name, 34, w.color:Lerp(Color3.new(1, 1, 1), 0.25), 3.5)
	nm.Size = UDim2.new(1, 0, 0, 40)
	nm.TextXAlignment = Enum.TextXAlignment.Left
	nm.TextScaled = true
	local ntc = Instance.new("UITextSizeConstraint")
	ntc.MaxTextSize = 34
	ntc.Parent = nm
	local ds = Kit.text(info, w.desc, 15, Color3.fromRGB(210, 205, 240), 0)
	ds.Position = UDim2.fromOffset(0, 42)
	ds.Size = UDim2.new(1, 0, 0, 20)
	ds.TextXAlignment = Enum.TextXAlignment.Left
	local maxD = Eco.WEAPONS[#Eco.WEAPONS].damage
	local maxR = Eco.WEAPONS[#Eco.WEAPONS].range
	local minC = Eco.WEAPONS[#Eco.WEAPONS].cooldown
	local function chunkyStat(y: number, img: string, name: string, value: string, frac: number, col: Color3, delta: string?)
		kIcon(info, img, 50, 0, y)
		local n = Kit.text(info, name, 15, Color3.fromRGB(220, 215, 250), 1.5)
		n.Position = UDim2.fromOffset(58, y)
		n.Size = UDim2.fromOffset(200, 18)
		n.TextXAlignment = Enum.TextXAlignment.Left
		local v = Kit.text(info, value .. (if delta then "  " .. delta else ""), 17, Color3.new(1, 1, 1), 2)
		v.RichText = true
		if delta then v.Text = value .. '  <font color="#7CFF9C">' .. delta .. "</font>" end
		v.AnchorPoint = Vector2.new(1, 0)
		v.Position = UDim2.new(1, 0, 0, y - 1)
		v.Size = UDim2.fromOffset(160, 20)
		v.TextXAlignment = Enum.TextXAlignment.Right
		local tr = Kit.bevel(info, Color3.fromRGB(40, 36, 75), true)
		tr.Position = UDim2.fromOffset(58, y + 22)
		tr.Size = UDim2.new(1, -58, 0, 26)
		local fl = Kit.bevel(tr, col, true)
		fl.Size = UDim2.fromScale(0, 1)
		TweenService:Create(fl, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.fromScale(math.clamp(frac, 0.08, 1), 1) }):Play()
	end
	local function deltaText(a: number, b: number, fmt: string): string?
		if current == w.id or a <= b then return nil end
		return "+" .. string.format(fmt, a - b)
	end
	chunkyStat(78, KArt.boom, "Daño por disparo", tostring(w.damage), math.log(w.damage + 1) / math.log(maxD + 1), Color3.fromRGB(255, 100, 80), deltaText(w.damage, cw.damage, "%d"))
	chunkyStat(142, KArt.target, "Alcance", w.range .. " m", w.range / maxR, Color3.fromRGB(80, 190, 255), deltaText(w.range, cw.range, "%d"))
	local rate, crate = 1 / w.cooldown, 1 / cw.cooldown
	chunkyStat(206, KArt.bolt, "Disparos por segundo", string.format("%.1f", rate), rate / (1 / minC), Color3.fromRGB(255, 205, 60), deltaText(rate, crate, "%.1f"))
	local hits = math.max(1, math.ceil(Eco.meteorHP(1) / w.damage))
	local hint = Kit.text(info, string.format("Rompe un meteorito común en %d %s", hits, if hits == 1 then "disparo" else "disparos"), 14, Color3.fromRGB(190, 185, 230), 0)
	hint.Position = UDim2.fromOffset(0, 266)
	hint.Size = UDim2.new(1, 0, 0, 18)
	hint.TextXAlignment = Enum.TextXAlignment.Left
	local buy, bl = Kit.button(info, "", Color3.fromRGB(60, 200, 110), 24)
	buy.Position = UDim2.fromOffset(0, 294)
	buy.Size = UDim2.new(1, 0, 0, 70)
	local pulse: Tween? = nil
	local function refresh()
		if pulse then pulse:Cancel() pulse = nil end
		local coins = coinsValue()
		local have = if coins then coins.Value else 0
		bl.TextSize = 24
		buy.Size = UDim2.new(1, 0, 0, 70)
		local oldShine = buy:FindFirstChild("Shine")
		if oldShine then oldShine:Destroy() end
		if current == w.id then
			bl.Text = "EQUIPADA"
			buy.ImageColor3 = Color3.fromRGB(50, 140, 90)
		elseif owned[w.id] then
			bl.Text = "EQUIPAR"
			buy.ImageColor3 = Color3.fromRGB(70, 140, 255)
		elseif locked then
			bl.Text = "Primero: " .. (prev :: any).name
			bl.TextSize = 19
			buy.ImageColor3 = Color3.fromRGB(80, 72, 120)
		elseif have >= w.price then
			bl.Text = "COMPRAR  ★ " .. Eco.format(w.price)
			buy.ImageColor3 = Color3.fromRGB(60, 200, 110)
			if not buy:FindFirstChild("Shine") then Kit.shine(buy) end
		else
			bl.Text = "★ " .. Eco.format(w.price) .. "  (faltan " .. Eco.format(w.price - have) .. ")"
			bl.TextSize = 19
			buy.ImageColor3 = Color3.fromRGB(80, 72, 120)
		end
	end
	refresh()
	armoryBuyRefresh = refresh
	buy.Activated:Connect(function()
		if current ~= w.id and not locked then
			act({ a = "buyWeapon", id = w.id })
		end
	end)
end
task.spawn(function()
	local cv = nil
	while not cv do
		cv = coinsValue()
		task.wait(1)
	end
	(cv :: IntValue).Changed:Connect(function()
		if openName == "armory" and armoryBuyRefresh then
			armoryBuyRefresh()
		end
	end)
end)
do
	local l = Instance.new("UIListLayout")
	l.Padding = UDim.new(0, 10)
	l.Parent = upPanel.body
end
-- Mejoras al estilo del Índice: lista a la izquierda y ficha grande de la elegida a la derecha
local UiArt = require(ReplicatedStorage.Shared.UiArt)
local UP_ART: { [string]: { img: string, col: Color3 } } = {
	power = { img = UiArt.target, col = Color3.fromRGB(90, 200, 255) },
	damage = { img = UiArt.boom, col = Color3.fromRGB(255, 110, 90) },
	reload = { img = UiArt.bolt, col = Color3.fromRGB(255, 210, 80) },
	luck = { img = UiArt.dice, col = Color3.fromRGB(90, 220, 130) },
	speed = { img = UiArt.shoe, col = Color3.fromRGB(80, 220, 220) },
	bag = { img = UiArt.bag, col = Color3.fromRGB(240, 150, 70) },
	land = { img = UiArt.target, col = Color3.fromRGB(255, 130, 200) },
	dome = { img = UiArt.dome, col = Color3.fromRGB(170, 120, 255) },
}
local upSelected = "power"
local upDetail: Frame? = nil
local function upInfo(id: string): any
	if id == "dome" then
		local nextDome = Eco.DOME[state.dome + 1]
		local cur = Eco.DOME[state.dome]
		return {
			id = "dome", name = "Corral", desc = "Más grande: caben más mascotas y tienes más incubadoras.",
			lvl = state.dome, max = #Eco.DOME,
			now = string.format("%d espacios", state.slots),
			nxt = if nextDome then string.format("%d espacios", state.slots - cur.slots + nextDome.slots) else nil,
			cost = if nextDome then nextDome.cost else nil,
		}
	end
	for _, u in Eco.UPGRADES do
		if u.id == id then
			local lvl = state.up[u.id] or 0
			local now, nxt
			if u.id == "power" then
				now, nxt = Eco.range(lvl) .. " m", Eco.range(lvl + 1) .. " m"
			elseif u.id == "damage" then
				now, nxt = string.format("x%.2f", Eco.damage(lvl)), string.format("x%.2f", Eco.damage(lvl + 1))
			elseif u.id == "luck" then
				now, nxt = string.format("x%.1f", Eco.luck(lvl)), string.format("x%.1f", Eco.luck(lvl + 1))
			elseif u.id == "bag" then
				now, nxt = Eco.bagSize(lvl) .. " objetos", Eco.bagSize(lvl + 1) .. " objetos"
			elseif u.id == "speed" then
				now, nxt = string.format("%.0f", Eco.walkSpeed(lvl)), string.format("%.0f", Eco.walkSpeed(lvl + 1))
			elseif u.id == "land" then
				now = string.format("%d m · %d meteoritos", Eco.fieldRadius(state.dome, lvl), Eco.maxMeteors(state.dome, lvl))
				nxt = string.format("%d m · %d meteoritos", Eco.fieldRadius(state.dome, lvl + 1), Eco.maxMeteors(state.dome, lvl + 1))
			else
				now, nxt = string.format("%.2f s", Eco.cooldown(lvl)), string.format("%.2f s", Eco.cooldown(lvl + 1))
			end
			local maxed = lvl >= u.max
			return { id = u.id, name = u.name, desc = u.desc, lvl = lvl, max = u.max, now = now, nxt = if maxed then nil else nxt,
				cost = if maxed then nil else Eco.upgradeCost(u.id, lvl) }
		end
	end
	return nil
end
local function pips(parent: Instance, lvl: number, maxLvl: number, col: Color3, h: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, h)
	f.Parent = parent
	for k = 1, maxLvl do
		local pp = Instance.new("Frame")
		pp.Position = UDim2.new((k - 1) / maxLvl, 1, 0, 0)
		pp.Size = UDim2.new(1 / maxLvl, -3, 1, 0)
		pp.BackgroundColor3 = if k <= lvl then col else Color3.fromRGB(20, 18, 40)
		pp.BorderSizePixel = 0
		corner(pp, 3)
		pp.Parent = f
	end
	return f
end
renderers.upgrades = function()
	if not state then return end
	local body = upPanel.body
	upPanel.sub.Text = "Elige una mejora para ver qué te da"
	-- ficha de la derecha (una vez)
	if not upDetail then
		body.Size = UDim2.new(1, -44 - 320, 1, -160)
		local d = Instance.new("Frame")
		d.Name = "Detail"
		d.AnchorPoint = Vector2.new(1, 0)
		d.Position = UDim2.new(1, -20, 0, 92)
		d.Size = UDim2.new(0, 310, 1, -112)
		d.BackgroundColor3 = BG2
		corner(d, 18)
		d.Parent = upPanel.frame
		upDetail = d
	end
	local detail = upDetail :: Frame
	for _, c in body:GetChildren() do
		if c:IsA("Frame") then c:Destroy() end
	end
	for _, c in detail:GetChildren() do
		if not c:IsA("UICorner") then c:Destroy() end
	end
	local ids = {}
	for _, u in Eco.UPGRADES do table.insert(ids, u.id) end
	table.insert(ids, "dome")
	local coins = coinsValue()
	local have = if coins then coins.Value else 0
	for i, id in ids do
		local info = upInfo(id)
		if not info then continue end
		local art = UP_ART[id] or UP_ART.power
		local sel = id == upSelected
		local f = Instance.new("TextButton")
		f.Text = ""
		f.AutoButtonColor = false
		f:SetAttribute("Polished", true) -- estilo propio (borde del color de la mejora)
		f.LayoutOrder = i
		f.Size = UDim2.new(1, -8, 0, 70)
		f.BackgroundTransparency = 1
		f.Parent = body
		local fb = Kit.bevel(f, if sel then Color3.fromRGB(255, 215, 100) else art.col:Lerp(Color3.fromRGB(55, 45, 100), 0.45), true)
		fb.Size = UDim2.fromScale(1, 1)
		fb.ZIndex = 0
		local ic = Instance.new("ImageLabel")
		ic.BackgroundTransparency = 1
		ic.Image = art.img
		ic.Position = UDim2.fromOffset(8, 5)
		ic.Size = UDim2.fromOffset(60, 60)
		ic.Parent = f
		local t = label(f, info.name, 19, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		t.Position = UDim2.fromOffset(76, 8)
		t.Size = UDim2.new(1, -200, 0, 24)
		local lv = label(f, string.format("Nivel %d / %d", info.lvl, info.max), 13, art.col:Lerp(Color3.new(1, 1, 1), 0.4), Enum.Font.FredokaOne)
		lv.Position = UDim2.fromOffset(76, 32)
		lv.Size = UDim2.new(1, -200, 0, 16)
		local p = pips(f, info.lvl, info.max, art.col, 7)
		p.Position = UDim2.fromOffset(76, 52)
		p.Size = UDim2.new(1, -200, 0, 7)
		local price = label(f, if info.cost then "★ " .. Eco.format(info.cost) else "MÁX", 17, if info.cost and have >= info.cost then GOLD elseif info.cost then MUTED else GREEN, Enum.Font.FredokaOne)
		price.AnchorPoint = Vector2.new(1, 0.5)
		price.Position = UDim2.new(1, -14, 0.5, 0)
		price.Size = UDim2.fromOffset(110, 30)
		price.TextXAlignment = Enum.TextXAlignment.Right
		if info.cost and have >= info.cost then
			local up = Kit.burst(f, "▲", Color3.fromRGB(80, 220, 110), 34)
			up.Position = UDim2.fromOffset(2, 2)
			up.ZIndex = 5
			Kit.sway(up, 12, 0.45)
			price.TextColor3 = Color3.fromRGB(140, 255, 160)
		end
		for _, l in { t, lv, price } do
			local st = Instance.new("UIStroke")
			st.Color = Kit.INK
			st.Thickness = 2
			st.Parent = l
		end
		f.Activated:Connect(function()
			upSelected = id
			renderers.upgrades()
		end)
	end
	-- ficha grande
	local info = upInfo(upSelected)
	if not info then return end
	local art = UP_ART[upSelected] or UP_ART.power
	local stage = Instance.new("Frame")
	stage.Position = UDim2.fromOffset(10, 10)
	stage.Size = UDim2.new(1, -20, 0, 170)
	stage.BackgroundColor3 = Color3.fromRGB(14, 12, 34)
	corner(stage, 14)
	stage.ClipsDescendants = true
	stage.Parent = detail
	local sg = Instance.new("UIGradient")
	sg.Color = ColorSequence.new(art.col:Lerp(Color3.new(0, 0, 0), 0.45), Color3.fromRGB(14, 12, 34))
	sg.Rotation = 90
	sg.Parent = stage
	local glow = Instance.new("ImageLabel")
	glow.BackgroundTransparency = 1
	glow.Image = UiArt.glow
	glow.ImageColor3 = art.col
	glow.ImageTransparency = 0.2
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromOffset(220, 220)
	glow.Parent = stage
	local rays = Instance.new("ImageLabel")
	rays.BackgroundTransparency = 1
	rays.Image = UiArt.rays
	rays.ImageColor3 = art.col
	rays.ImageTransparency = 0.6
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.5)
	rays.Size = UDim2.fromOffset(260, 260)
	rays.Parent = stage
	TweenService:Create(rays, TweenInfo.new(18, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	local big = Instance.new("ImageLabel")
	big.BackgroundTransparency = 1
	big.Image = art.img
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.5)
	big.Size = UDim2.fromOffset(140, 140)
	big.Parent = stage
	Kit.sway(big, 6, 1.4)
	local nm = label(detail, info.name, 26, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	nm.Position = UDim2.fromOffset(16, 188)
	nm.Size = UDim2.new(1, -32, 0, 30)
	local lvBadge = label(detail, string.format("Nv %d/%d", info.lvl, info.max), 14, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	lvBadge.BackgroundTransparency = 0
	lvBadge.BackgroundColor3 = art.col:Lerp(Color3.new(0, 0, 0), 0.3)
	lvBadge.AnchorPoint = Vector2.new(1, 0)
	lvBadge.Position = UDim2.new(1, -16, 0, 192)
	lvBadge.Size = UDim2.fromOffset(76, 24)
	lvBadge.TextXAlignment = Enum.TextXAlignment.Center
	corner(lvBadge, 12)
	local ds = label(detail, info.desc, 13, MUTED)
	ds.Position = UDim2.fromOffset(16, 220)
	ds.Size = UDim2.new(1, -32, 0, 34)
	ds.TextWrapped = true
	ds.TextYAlignment = Enum.TextYAlignment.Top
	local pp = pips(detail, info.lvl, info.max, art.col, 10)
	pp.Position = UDim2.fromOffset(16, 258)
	pp.Size = UDim2.new(1, -32, 0, 10)
	-- ahora → siguiente
	local cmp = Instance.new("Frame")
	cmp.Position = UDim2.fromOffset(16, 280)
	cmp.Size = UDim2.new(1, -32, 0, 70)
	cmp.BackgroundColor3 = Color3.fromRGB(18, 15, 40)
	corner(cmp, 12)
	cmp.Parent = detail
	local function stat(x: number, head: string, val: string, col: Color3)
		local h = label(cmp, head, 11, MUTED, Enum.Font.GothamBold)
		h.Position = UDim2.new(x, 8, 0, 8)
		h.Size = UDim2.new(0.5, -16, 0, 14)
		h.TextXAlignment = Enum.TextXAlignment.Center
		local v = label(cmp, val, 17, col, Enum.Font.FredokaOne)
		v.Position = UDim2.new(x, 8, 0, 26)
		v.Size = UDim2.new(0.5, -16, 0, 36)
		v.TextXAlignment = Enum.TextXAlignment.Center
		v.TextWrapped = true
	end
	stat(0, "AHORA", info.now, Color3.new(1, 1, 1))
	stat(0.5, "SIGUIENTE", info.nxt or "—", if info.nxt then GREEN else MUTED)
	local arrow = label(cmp, "→", 20, art.col, Enum.Font.FredokaOne)
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Position = UDim2.new(0.5, 0, 0.6, 0)
	arrow.Size = UDim2.fromOffset(24, 24)
	arrow.TextXAlignment = Enum.TextXAlignment.Center
	local can = info.cost ~= nil and have >= info.cost
	local b, bl = Kit.button(detail, if info.cost == nil then "¡NIVEL MÁXIMO!" elseif can then "MEJORAR  ★ " .. Eco.format(info.cost) else "★ " .. Eco.format(info.cost) .. "  (faltan " .. Eco.format(info.cost - have) .. ")",
		if info.cost == nil then Color3.fromRGB(70, 160, 100) elseif can then Color3.fromRGB(60, 205, 105) else Color3.fromRGB(80, 72, 120), if can then 20 else 16)
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, 0, 1, -14)
	b.Size = UDim2.new(1, -32, 0, 60)
	if can then Kit.shine(b, 0.6) end
	b.Activated:Connect(function()
		if not can then return end
		if upSelected == "dome" then
			act({ a = "dome" })
		else
			act({ a = "upgrade", id = upSelected })
		end
		-- golpecito al ícono
		big.Size = UDim2.fromOffset(180, 180)
	end)
end

-- ===== Regalos =====
local giftPanel = makePanel("gifts", "Regalos de hoy")
local giftCanvas: Frame
do
	giftPanel.body.Visible = false
	giftPanel.footer.Visible = false
	local c = Instance.new("Frame")
	c.Name = "Canvas"
	c.BackgroundTransparency = 1
	c.Position = UDim2.fromOffset(22, 92)
	c.Size = UDim2.new(1, -44, 1, -112)
	c.Parent = giftPanel.frame
	giftCanvas = c
end
local playBase, playAt = 0, os.clock()
local function playNow(): number
	return playBase + (os.clock() - playAt)
end
-- Regalos por tiempo jugado: 5 cajas que se "cargan" de abajo hacia arriba mientras juegas.
type GiftRow = { button: ImageButton, label: TextLabel, fill: Frame, timeText: TextLabel, box: ImageLabel, row: Frame, rays: ImageLabel, ready: boolean, badge: ImageLabel }
local giftRows: { GiftRow } = {}
local GIFT_COLORS = { Color3.fromRGB(255, 110, 170), Color3.fromRGB(255, 150, 60), Color3.fromRGB(80, 210, 130), Color3.fromRGB(80, 160, 255), Color3.fromRGB(190, 110, 255) }

local function updateGifts()
	if not state then return end
	giftPanel.sub.Text = string.format("Jugado hoy: %s   ·   Juega para cargar los regalos", mmss(playNow()))
	for i, g in Eco.GIFTS do
		local row = giftRows[i]
		if row and row.button.Parent then
			local claimed = state.gifts[tostring(i)] == true
			local need = g.minutes * 60
			local k = math.clamp(playNow() / need, 0, 1)
			local ready = not claimed and k >= 1
			if ready and not row.ready then
				row.rays.Visible = true
				row.badge.Visible = true
			end
			row.ready = ready
			row.fill.Size = UDim2.fromScale(1, if claimed then 0 else k)
			row.timeText.Text = if claimed then "¡ABIERTO!" elseif ready then "¡LISTO!" else mmss(need - playNow())
			row.timeText.TextColor3 = if ready then Color3.fromRGB(140, 255, 160) elseif claimed then Color3.fromRGB(190, 185, 220) else Color3.new(1, 1, 1)
			row.label.Text = if claimed then "ABIERTO" elseif ready then "¡ABRIR!" else "CARGANDO"
			row.button.ImageColor3 = if ready then Color3.fromRGB(60, 205, 105) elseif claimed then Color3.fromRGB(70, 140, 95) else Color3.fromRGB(80, 72, 120)
			row.box.ImageTransparency = if claimed then 0.55 else 0
			if not ready then
				row.rays.Visible = false
				row.badge.Visible = false
			end
		end
	end
end

renderers.gifts = function()
	if not state then return end
	local cv = giftCanvas
	table.clear(giftRows)
	for _, c in cv:GetChildren() do c:Destroy() end
	for i, g in Eco.GIFTS do
		local col = GIFT_COLORS[(i - 1) % #GIFT_COLORS + 1]
		local x = (i - 1) * 172
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(x, 20)
		holder.Size = UDim2.fromOffset(160, 450)
		holder.Parent = cv
		local rays = Instance.new("ImageLabel")
		rays.BackgroundTransparency = 1
		rays.Image = KArt.rays
		rays.ImageColor3 = Color3.fromRGB(255, 240, 150)
		rays.AnchorPoint = Vector2.new(0.5, 0.5)
		rays.Position = UDim2.fromOffset(80, 130)
		rays.Size = UDim2.fromOffset(300, 300)
		rays.Visible = false
		rays.Parent = holder
		TweenService:Create(rays, TweenInfo.new(6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
		local card = Kit.bevel(holder, col)
		card.Size = UDim2.fromOffset(160, 340)
		-- tubo que se llena
		local tube = Instance.new("Frame")
		tube.BackgroundColor3 = Color3.fromRGB(25, 18, 50)
		tube.Position = UDim2.fromOffset(12, 12)
		tube.Size = UDim2.fromOffset(136, 226)
		tube.ClipsDescendants = true
		corner(tube, 14)
		tube.Parent = card
		Kit.starfield(tube, 0.4)
		local fill = Instance.new("Frame")
		fill.AnchorPoint = Vector2.new(0, 1)
		fill.Position = UDim2.fromScale(0, 1)
		fill.Size = UDim2.fromScale(1, 0)
		fill.BackgroundColor3 = col:Lerp(Color3.new(1, 1, 1), 0.2)
		fill.BorderSizePixel = 0
		fill.Parent = tube
		local fg = Instance.new("UIGradient")
		fg.Color = ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.55), col)
		fg.Rotation = 90
		fg.Parent = fill
		Kit.stripes(fill, 0.8, 26)
		local box = Instance.new("ImageLabel")
		box.BackgroundTransparency = 1
		box.Image = KArt.gift
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromOffset(80, 118)
		box.Size = UDim2.fromOffset(124, 124)
		box.ZIndex = 3
		box.Parent = holder
		local num = Kit.ribbon(holder, "REGALO " .. i, col:Lerp(Color3.new(0, 0, 0), 0.25), 140, 36)
		num.Position = UDim2.fromOffset(10, -18)
		num.ZIndex = 4
		local timeText = Kit.text(holder, "", 26, Color3.new(1, 1, 1), 3)
		timeText.Position = UDim2.fromOffset(0, 196)
		timeText.Size = UDim2.new(1, 0, 0, 30)
		timeText.ZIndex = 4
		-- premio
		local py = 250
		if g.coins then
			kIcon(card, KArt.coin, 30, 14, py)
			local ct = Kit.text(card, "★" .. Eco.format(g.coins), 18, Color3.fromRGB(255, 225, 90), 2)
			ct.Position = UDim2.fromOffset(46, py + 4)
			ct.Size = UDim2.fromOffset(100, 22)
			ct.TextXAlignment = Enum.TextXAlignment.Left
			py += 30
		end
		if g.luckMinutes then
			kIcon(card, KArt.dice, 30, 14, py)
			local lt = Kit.text(card, string.format("x%d · %dmin", Eco.LUCK_MULT, g.luckMinutes), 16, Color3.fromRGB(150, 255, 160), 2)
			lt.Position = UDim2.fromOffset(46, py + 5)
			lt.Size = UDim2.fromOffset(100, 22)
			lt.TextXAlignment = Enum.TextXAlignment.Left
		end
		local b, bl = Kit.button(holder, "CARGANDO", Color3.fromRGB(80, 72, 120), 18)
		b.Position = UDim2.fromOffset(4, 352)
		b.Size = UDim2.fromOffset(152, 66)
		local badge = Kit.burst(holder, "¡YA!", Color3.fromRGB(255, 70, 110), 58)
		badge.Position = UDim2.fromOffset(112, 30)
		badge.ZIndex = 5
		badge.Visible = false
		Kit.sway(badge, 10, 0.5)
		local when = Kit.text(holder, string.format("a los %d min de juego", g.minutes), 13, Color3.fromRGB(205, 200, 240), 1.5)
		when.Position = UDim2.fromOffset(0, 424)
		when.Size = UDim2.new(1, 0, 0, 18)
		giftRows[i] = { button = b, label = bl, fill = fill, timeText = timeText, box = box, row = holder, rays = rays, ready = false, badge = badge }
		b.Activated:Connect(function()
			if state and not state.gifts[tostring(i)] and playNow() >= g.minutes * 60 then
				act({ a = "gift", n = i })
				box.Size = UDim2.fromOffset(160, 160)
				TweenService:Create(box, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(124, 124) }):Play()
			end
		end)
		local row = giftRows[i]
		row.ready = false
	end
	updateGifts()
	for _, row in giftRows do
		if row.ready then Kit.shine(row.button, 0.5) end
	end
end
-- los regalos listos tiemblan para llamar la atención
RunService.RenderStepped:Connect(function()
	if openName ~= "gifts" then return end
	local t = os.clock()
	for i, row in giftRows do
		if row.box.Parent then
			if row.ready then
				local k = math.max(0, math.sin(t * 3 + i)) ^ 3
				row.box.Rotation = math.sin(t * 18) * 10 * k
			else
				row.box.Rotation = 0
			end
		end
	end
end)

-- ===== Misiones diarias =====
local missionsBtn = railButton("Misiones", 0)
local misBadge = Instance.new("TextLabel")
misBadge.AnchorPoint = Vector2.new(0.5, 0.5)
misBadge.Position = UDim2.new(1, -4, 0, 4)
misBadge.Size = UDim2.fromOffset(24, 24)
misBadge.BackgroundColor3 = RED
misBadge.TextColor3 = Color3.new(1, 1, 1)
misBadge.Font = Enum.Font.FredokaOne
misBadge.TextSize = 15
misBadge.ZIndex = 5
misBadge.Visible = false
corner(misBadge, 12)
misBadge.Parent = missionsBtn

local misPanel = makePanel("missions", "Misiones")
local misTab = "day"
local misCanvas: Frame
do
	misPanel.body.Visible = false
	misPanel.footer.Visible = false
	local c = Instance.new("Frame")
	c.Name = "Canvas"
	c.BackgroundTransparency = 1
	c.Position = UDim2.fromOffset(22, 92)
	c.Size = UDim2.new(1, -44, 1, -112)
	c.Parent = misPanel.frame
	misCanvas = c
end
local MIS_COLORS = { Color3.fromRGB(90, 160, 255), Color3.fromRGB(255, 150, 70), Color3.fromRGB(90, 210, 130), Color3.fromRGB(200, 120, 255) }

local function untilReset(): number
	return 86400 - (os.time() % 86400)
end
local function hms(sec: number): string
	sec = math.max(0, math.floor(sec))
	return string.format("%d:%02d:%02d", sec // 3600, (sec // 60) % 60, sec % 60)
end
local function misCounts(mis: any): (number, number, boolean)
	local ready, claimed = 0, 0
	for _, m in mis.list do
		if m.claimed then
			claimed += 1
		elseif m.have >= m.need then
			ready += 1
		end
	end
	return ready, claimed, claimed == #mis.list and not mis.chest
end
local function updateMisBadge()
	local mis = state and state.mis
	if not mis then
		misBadge.Visible = false
		return
	end
	local ready, _, chestReady = misCounts(mis)
	local wk = 0
	if state.wmis then
		for _, m in state.wmis.list do
			if m.have >= m.need and not m.claimed then wk += 1 end
		end
	end
	local n = ready + wk + (if chestReady then 1 else 0)
	misBadge.Visible = n > 0
	misBadge.Text = tostring(n)
end
local function fmtProgress(m: any): string
	if m.id == "coins" then
		return Eco.format(m.have) .. " / " .. Eco.format(m.need)
	end
	return string.format("%d / %d", m.have, m.need)
end

local chestIcon: TextLabel? = nil
local chestReadyNow = false
-- Tablero de misiones: el cofre grande a la izquierda con 4 candados que se van abriendo,
-- y las 4 misiones como carteles a la derecha
-- pestañas HOY / SEMANA en la cabecera
local misTabs: { [string]: ImageButton } = {}
do
	for i, t in { { "day", "HOY" }, { "week", "SEMANA" } } do
		local b = Kit.button(misPanel.frame, t[2], Color3.fromRGB(90, 76, 150), 18)
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -96 - (2 - i) * 138, 0, 18)
		b.Size = UDim2.fromOffset(130, 48)
		b.ZIndex = 6
		b.Activated:Connect(function()
			misTab = t[1]
			renderers.missions()
		end)
		misTabs[t[1]] = b
	end
end
local function renderWeekly()
	local cv = misCanvas
	local wm = state and state.wmis
	if not wm then return end
	local left = (wm.ends or 0) - workspace:GetServerTimeNow()
	local d = math.floor(left / 86400)
	misPanel.sub.Text = "Se renuevan en " .. (if d >= 1 then d .. " d " .. math.floor((left % 86400) / 3600) .. " h" else hms(left))
	for i, m in wm.list do
		local done = m.have >= m.need
		local ready = done and not m.claimed
		local col = MIS_COLORS[(i - 1) % #MIS_COLORS + 1]
		local x = (i - 1) * 286
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(x, 0)
		holder.Size = UDim2.fromOffset(276, 488)
		holder.Parent = cv
		local mc = Kit.bevel(holder, if m.claimed then col:Lerp(Color3.fromRGB(50, 45, 80), 0.65) elseif ready then Color3.fromRGB(80, 200, 120) else col)
		mc.Size = UDim2.fromScale(1, 1)
		local tile = Kit.stage(mc, if ready then Color3.fromRGB(40, 160, 80) else col)
		tile.Position = UDim2.fromOffset(14, 14)
		tile.Size = UDim2.new(1, -28, 0, 150)
		local ti = Kit.icon(tile, if m.claimed then "check" else m.icon, 110)
		if ready then Kit.sway(ti, 4, 1) end
		local name = Kit.text(mc, m.text, 20, Color3.new(1, 1, 1), 2)
		name.Position = UDim2.fromOffset(16, 176)
		name.Size = UDim2.new(1, -32, 0, 52)
		name.TextWrapped = true
		local track = Kit.bevel(mc, Color3.fromRGB(30, 24, 60), true)
		track.Position = UDim2.fromOffset(14, 236)
		track.Size = UDim2.new(1, -28, 0, 34)
		local fill = Kit.bevel(track, if done then Color3.fromRGB(90, 230, 120) else Color3.fromRGB(255, 200, 60), true)
		fill.Size = UDim2.fromScale(math.clamp(m.have / math.max(1, m.need), 0.08, 1), 1)
		local bt = Kit.text(track, string.format("%d / %d", m.have, m.need), 16, Color3.new(1, 1, 1), 2)
		bt.Size = UDim2.new(1, 0, 1, -6)
		bt.ZIndex = 3
		-- premios
		local pr = Kit.bevel(mc, Color3.fromRGB(30, 24, 60), true)
		pr.ImageTransparency = 0.4
		pr.Position = UDim2.fromOffset(14, 284)
		pr.Size = UDim2.new(1, -28, 0, 106)
		kIcon(pr, KArt.coins, 44, 10, 6)
		local c1 = Kit.text(pr, "★ " .. Eco.format(m.coins), 19, Color3.fromRGB(255, 230, 110), 2)
		c1.Position = UDim2.fromOffset(62, 14)
		c1.Size = UDim2.fromOffset(170, 26)
		c1.TextXAlignment = Enum.TextXAlignment.Left
		local er = Rarities.byId[m.egg]
		if er then
			kIcon(pr, (KArt :: any)["egg" .. er.id] or KArt.egg, 44, 10, 56)
			local c2 = Kit.text(pr, "Huevo " .. er.name, 17, er.color:Lerp(Color3.new(1, 1, 1), 0.4), 2)
			c2.Position = UDim2.fromOffset(62, 66)
			c2.Size = UDim2.fromOffset(170, 24)
			c2.TextXAlignment = Enum.TextXAlignment.Left
		end
		local b = Kit.button(mc, if m.claimed then "HECHA" elseif done then "RECLAMAR" else "EN CURSO", if ready then Color3.fromRGB(255, 190, 40) elseif m.claimed then Color3.fromRGB(70, 140, 95) else Color3.fromRGB(80, 72, 120), 21)
		b.Position = UDim2.fromOffset(14, 404)
		b.Size = UDim2.new(1, -28, 0, 68)
		if ready then Kit.shine(b, 1) end
		b.Activated:Connect(function()
			if ready then act({ a = "weeklyMission", i = i }) end
		end)
	end
end
renderers.missions = function()
	local cv = misCanvas
	for _, c in cv:GetChildren() do c:Destroy() end
	for k, b in misTabs do
		b.ImageColor3 = if k == misTab then Color3.fromRGB(255, 185, 50) else Color3.fromRGB(90, 76, 150)
	end
	if misTab == "week" then
		renderWeekly()
		return
	end
	local mis = state and state.mis
	if not mis then return end
	misPanel.sub.Text = "Nuevas misiones en " .. hms(untilReset())
	local _, claimed, chestReady = misCounts(mis)
	chestReadyNow = chestReady
	-- ===== cofre =====
	local chestCol = Color3.fromRGB(255, 185, 50)
	local ch = Instance.new("Frame")
	ch.BackgroundTransparency = 1
	ch.Size = UDim2.fromOffset(280, 488)
	ch.Parent = cv
	if chestReady then
		local rays = Instance.new("ImageLabel")
		rays.BackgroundTransparency = 1
		rays.Image = KArt.rays
		rays.ImageColor3 = Color3.fromRGB(255, 235, 140)
		rays.AnchorPoint = Vector2.new(0.5, 0.5)
		rays.Position = UDim2.fromOffset(140, 150)
		rays.Size = UDim2.fromOffset(420, 420)
		rays.Parent = ch
		TweenService:Create(rays, TweenInfo.new(6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	end
	local card = Kit.bevel(ch, chestCol)
	card.Size = UDim2.fromScale(1, 1)
	local stage = Kit.stage(card, Color3.fromRGB(200, 120, 30))
	stage.Position = UDim2.fromOffset(12, 12)
	stage.Size = UDim2.new(1, -24, 0, 210)
	local icon = Kit.icon(stage, if mis.chest then "check" else "chest", 150)
	chestIcon = icon :: any
	local title = Kit.text(card, "COFRE DEL DÍA", 24, Color3.new(1, 1, 1), 3)
	title.Position = UDim2.fromOffset(0, 228)
	title.Size = UDim2.new(1, 0, 0, 28)
	-- 4 candados que se abren
	for k = 1, #mis.list do
		local open = k <= claimed
		local slot = Kit.bevel(card, if open then Color3.fromRGB(70, 210, 110) else Color3.fromRGB(110, 80, 40), true)
		slot.Position = UDim2.fromOffset(20 + (k - 1) * 62, 262)
		slot.Size = UDim2.fromOffset(54, 54)
		Kit.icon(slot, if open then "check" else "lock", 38)
	end
	-- premios del cofre
	local py = 326
	kIcon(card, KArt.coin, 32, 22, py)
	local c1 = Kit.text(card, "★ " .. Eco.format(mis.chestCoins), 20, Color3.fromRGB(255, 240, 160), 2)
	c1.Position = UDim2.fromOffset(60, py + 4)
	c1.Size = UDim2.fromOffset(200, 24)
	c1.TextXAlignment = Enum.TextXAlignment.Left
	kIcon(card, KArt.dice, 32, 22, py + 34)
	local c2 = Kit.text(card, string.format("Suerte x%d · %d min", Eco.LUCK_MULT, mis.chestLuck), 17, Color3.fromRGB(190, 255, 190), 2)
	c2.Position = UDim2.fromOffset(60, py + 38)
	c2.Size = UDim2.fromOffset(200, 24)
	c2.TextXAlignment = Enum.TextXAlignment.Left
	local er = Rarities.byId[mis.chestEgg]
	if er then
		kIcon(card, (KArt :: any)["egg" .. er.id] or KArt.egg, 32, 22, py + 68)
		local c3 = Kit.text(card, "Huevo " .. er.name, 17, er.color:Lerp(Color3.new(1, 1, 1), 0.4), 2)
		c3.Position = UDim2.fromOffset(60, py + 72)
		c3.Size = UDim2.fromOffset(200, 24)
		c3.TextXAlignment = Enum.TextXAlignment.Left
	end
	local cb, cbl = Kit.button(card, if mis.chest then "ABIERTO" elseif chestReady then "¡ABRIR COFRE!" else claimed .. "/" .. #mis.list, if chestReady then Color3.fromRGB(60, 205, 105) elseif mis.chest then Color3.fromRGB(70, 140, 95) else Color3.fromRGB(150, 100, 40), 20)
	cb.Position = UDim2.fromOffset(14, 426)
	cb.Size = UDim2.new(1, -28, 0, 52)
	if chestReady then Kit.shine(cb, 0.5) end
	cb.Activated:Connect(function()
		if chestReady then
			act({ a = "missionChest" })
		end
	end)
	-- ===== misiones =====
	for i, m in mis.list do
		local col = MIS_COLORS[(i - 1) % #MIS_COLORS + 1]
		local done = m.have >= m.need
		local ready = done and not m.claimed
		local x = 296 + ((i - 1) % 2) * 284
		local y = ((i - 1) // 2) * 248
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(x, y)
		holder.Size = UDim2.fromOffset(274, 238)
		holder.Parent = cv
		local mc = Kit.bevel(holder, if m.claimed then col:Lerp(Color3.fromRGB(50, 45, 80), 0.65) elseif ready then Color3.fromRGB(80, 210, 120) else col)
		mc.Size = UDim2.fromScale(1, 1)
		local tile = Kit.stage(mc, if ready then Color3.fromRGB(40, 160, 80) else col)
		tile.Position = UDim2.fromOffset(12, 12)
		tile.Size = UDim2.fromOffset(84, 84)
		local ti = Kit.icon(tile, if m.claimed then "check" else m.icon, 64)
		if ready then Kit.sway(ti, 10, 0.35) end
		local name = Kit.text(mc, m.text, 17, if m.claimed then Color3.fromRGB(200, 195, 225) else Color3.new(1, 1, 1), 2)
		name.Position = UDim2.fromOffset(106, 14)
		name.Size = UDim2.new(1, -118, 0, 44)
		name.TextWrapped = true
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextYAlignment = Enum.TextYAlignment.Top
		kIcon(mc, KArt.coin, 28, 106, 62)
		local rw = Kit.text(mc, "★ " .. Eco.format(m.coins), 18, Color3.fromRGB(255, 230, 110), 2)
		rw.Position = UDim2.fromOffset(138, 65)
		rw.Size = UDim2.fromOffset(120, 22)
		rw.TextXAlignment = Enum.TextXAlignment.Left
		local track = Kit.bevel(mc, Color3.fromRGB(30, 24, 60), true)
		track.Position = UDim2.fromOffset(12, 112)
		track.Size = UDim2.new(1, -24, 0, 34)
		local fill = Kit.bevel(track, if done then Color3.fromRGB(90, 230, 120) else Color3.fromRGB(255, 200, 60), true)
		fill.Size = UDim2.fromScale(math.clamp(m.have / math.max(1, m.need), 0.08, 1), 1)
		local bt = Kit.text(track, if m.claimed then "¡COMPLETADA!" else fmtProgress(m), 16, Color3.new(1, 1, 1), 2)
		bt.Size = UDim2.new(1, 0, 1, -6)
		bt.ZIndex = 3
		local b, bl = Kit.button(mc, if m.claimed then "HECHA" elseif done then "¡RECLAMAR!" else "EN CURSO", if ready then Color3.fromRGB(255, 190, 40) elseif m.claimed then Color3.fromRGB(70, 140, 95) else Color3.fromRGB(80, 72, 120), 20)
		b.Position = UDim2.fromOffset(12, 160)
		b.Size = UDim2.new(1, -24, 0, 62)
		if ready then
			Kit.shine(b, 0.5)
			local bs = Kit.burst(holder, "¡LISTA!", Color3.fromRGB(255, 70, 110), 60)
			bs.Position = UDim2.fromOffset(208, -8)
			Kit.sway(bs, 10, 0.45)
		end
		b.Activated:Connect(function()
			if ready then act({ a = "mission", i = i }) end
		end)
	end
end
missionsBtn.Activated:Connect(function() openPanel("missions") end)

-- ===== Premio semanal (racha de 7 días) y Ruleta estelar =====
local PrizeArt = require(ReplicatedStorage.Shared.PrizeArt)
local function railBadge(btn: TextButton): TextLabel
	local b = misBadge:Clone()
	b.Text = "!"
	b.Visible = false
	b.Parent = btn
	return b
end
local weeklyBtn = railButton("Semanal", 0)
local spinBtn = railButton("Ruleta", 0)
local weekBadge = railBadge(weeklyBtn)
local spinBadge = railBadge(spinBtn)
local function updateGachaBadges()
	local w = state and state.week
	weekBadge.Visible = w ~= nil and not w.claimed
	local sp = state and state.spins or 0
	spinBadge.Visible = sp > 0
	spinBadge.Text = tostring(sp)
end

local GIFT_IMG = {
	"rbxassetid://89816125161986", "rbxassetid://94997225382837", "rbxassetid://115220854879418", "rbxassetid://92955683318455",
	"rbxassetid://133589936666656", "rbxassetid://132016766821733", "rbxassetid://112295555622094",
}
local WHEEL_IMG = "rbxassetid://103484445322208"
local POINTER_IMG = "rbxassetid://93489852566232"
local WEEK_COLORS = {
	Color3.fromRGB(143, 163, 200), Color3.fromRGB(74, 163, 255), Color3.fromRGB(63, 201, 138), Color3.fromRGB(154, 107, 255),
	Color3.fromRGB(255, 111, 177), Color3.fromRGB(255, 154, 60), Color3.fromRGB(255, 201, 60),
}
local INK = Color3.fromRGB(28, 14, 48)
PANEL_ACCENT.weekly = Color3.fromRGB(255, 100, 70)
PANEL_ACCENT.spin = Color3.fromRGB(215, 60, 200)
PANEL_ACCENT.potions = Color3.fromRGB(60, 200, 120)

local function sfx(id: string, vol: number): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = vol
	s.Parent = gui
	return s
end
local wheelTicks = { sfx("rbxassetid://94168405086729", 0.45), sfx("rbxassetid://95053890471316", 0.45), sfx("rbxassetid://94467662542102", 0.45) }
local wheelTickN = 0
local function wheelTick()
	wheelTickN += 1
	local s = wheelTicks[(wheelTickN - 1) % #wheelTicks + 1]
	s.TimePosition = 0
	s:Play()
end
local giftOpenSfx = sfx("rbxassetid://92611261051170", 0.6)
local potionSfx = sfx("rbxassetid://85343009717356", 0.5)

local function inked(l: TextLabel, th: number?): TextLabel
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = th or 2.5
	s.Parent = l
	return l
end
local function inkBorder(g: GuiObject, th: number?)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = th or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = g
	return s
end
local function shade(g: GuiObject, a: Color3?, b: Color3?)
	local gr = Instance.new("UIGradient")
	gr.Color = ColorSequence.new(a or Color3.new(1, 1, 1), b or Color3.fromRGB(170, 160, 200))
	gr.Rotation = 90
	gr.Parent = g
	return gr
end
-- botón gordo con borde de tinta (estilo de los dibujos)
local function bigButton(parent: Instance, text: string, col: Color3, textCol: Color3, size: number): TextButton
	local b = Instance.new("TextButton")
	b.BackgroundColor3 = col
	b.Text = text
	b.TextColor3 = textCol
	b.Font = Enum.Font.FredokaOne
	b.TextSize = size
	b.AutoButtonColor = true
	corner(b, 12)
	inkBorder(b, 3)
	shade(b, Color3.new(1, 1, 1), Color3.fromRGB(200, 185, 170))
	b.Parent = parent
	return b
end
-- rayos que giran detrás de algo
local function raysBehind(parent: Instance, color: Color3, size: number, z: number): Frame
	local rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.45)
	rays.Size = UDim2.fromOffset(size, size)
	rays.BackgroundTransparency = 1
	rays.ZIndex = z
	rays.Parent = parent
	for k = 0, 5 do
		local r = Instance.new("Frame")
		r.AnchorPoint = Vector2.new(0.5, 0.5)
		r.Position = UDim2.fromScale(0.5, 0.5)
		r.Size = UDim2.new(0, size * 0.16, 1, 0)
		r.Rotation = k * 30
		r.BackgroundColor3 = color
		r.BackgroundTransparency = 0.72
		r.BorderSizePixel = 0
		r.ZIndex = z
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) })
		g.Rotation = 90
		g.Parent = r
		r.Parent = rays
	end
	task.spawn(function()
		while rays.Parent do
			rays.Rotation += 0.6
			task.wait()
		end
	end)
	return rays
end
-- chispitas que suben
local function sparkles(parent: GuiObject, color: Color3, z: number)
	task.spawn(function()
		while parent.Parent do
			if parent.Visible then
				local s = Instance.new("Frame")
				local sz = math.random(5, 10)
				s.AnchorPoint = Vector2.new(0.5, 0.5)
				s.Position = UDim2.new(math.random(10, 90) / 100, 0, 0.85, 0)
				s.Size = UDim2.fromOffset(sz, sz)
				s.Rotation = 45
				s.BackgroundColor3 = color
				s.BorderSizePixel = 0
				s.ZIndex = z
				s.Parent = parent
				TweenService:Create(s, TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Position = s.Position - UDim2.fromScale(0, 0.55), BackgroundTransparency = 1, Rotation = 225,
				}):Play()
				task.delay(1.45, function() s:Destroy() end)
			end
			task.wait(0.18)
		end
	end)
end

local weekPanel = makePanel("weekly", "Premio semanal")
local weekCanvas: Frame
do
	weekPanel.body.Visible = false
	weekPanel.footer.Visible = false
	local c = Instance.new("Frame")
	c.Name = "Canvas"
	c.BackgroundTransparency = 1
	c.Position = UDim2.fromOffset(22, 92)
	c.Size = UDim2.new(1, -44, 1, -112)
	c.Parent = weekPanel.frame
	weekCanvas = c
end
local claimingWeek = false
local function claimWeek(card: Frame?)
	local w = state and state.week
	if not w or w.claimed or claimingWeek then return end
	claimingWeek = true
	-- se pide el premio al instante; el regalo tiembla un momento mientras llega
	act({ a = "weekly" })
	local img = card and card:FindFirstChild("Gift", true) :: ImageLabel?
	if img then
		local t0 = os.clock()
		while os.clock() - t0 < 0.35 do
			local k = (os.clock() - t0) / 0.35
			img.Rotation = math.sin(os.clock() * 50) * (6 + k * 14)
			task.wait()
		end
		giftOpenSfx:Play()
	end
	weekPanel.frame.Visible = false
	openName = nil
	claimingWeek = false
end
-- texto del premio de un día
local function weekPrizeText(d: number): string
	local prize = Eco.WEEKLY[d] :: any
	local parts = {}
	if prize.coins then table.insert(parts, "★ " .. Eco.format(math.floor(prize.coins + (state.cps or 0) * (prize.cpsSec or 0)))) end
	if prize.egg then
		local er = Rarities.byId[prize.egg]
		table.insert(parts, "Huevo " .. (if er then er.name else prize.egg))
	end
	if type(prize.potion) == "table" then
		for k in prize.potion do
			local pd = Eco.POTIONS[k]
			if pd then table.insert(parts, pd.name) end
		end
	end
	return table.concat(parts, "\n")
end
-- Premio semanal: 6 cajas con el premio real a la vista y el día 7 en grande con la mascota OP arcoíris
local WEEK_TINT = {
	Color3.fromRGB(60, 190, 200), Color3.fromRGB(70, 140, 255), Color3.fromRGB(150, 90, 240),
	Color3.fromRGB(240, 90, 170), Color3.fromRGB(255, 140, 50), Color3.fromRGB(255, 196, 40),
}
local function prizeArt(prize: any): (string, string, string)
	-- dibujo grande, número gordo y nombre corto
	local coins = if prize.coins then "★ " .. Eco.format(math.floor(prize.coins + (state.cps or 0) * (prize.cpsSec or 0))) else nil
	if prize.egg then
		local er = Rarities.byId[prize.egg]
		return (KArt :: any)["egg" .. prize.egg] or KArt.egg, "¡HUEVO!", "Huevo " .. (if er then er.name else prize.egg)
	end
	if type(prize.potion) == "table" then
		local k = next(prize.potion)
		local pd = Eco.POTIONS[k]
		return if k == "luck" then KArt.potionLuck else KArt.potionMoney, coins or "x1", "+ " .. (if pd then pd.name else "Poción")
	end
	return if (prize.coins or 0) >= 1000 then KArt.coins else KArt.coin, coins or "", "Monedas"
end
renderers.weekly = function()
	local w = state and state.week
	if not w then return end
	local cv = weekCanvas
	for _, c in cv:GetChildren() do c:Destroy() end
	local streak = if w.claimed then w.day else w.day - 1
	weekPanel.sub.Text = "Racha: " .. streak .. (if streak == 1 then " día" else " días") .. "   ·   " .. (if w.claimed then "Vuelve mañana por el siguiente" else "¡Tu regalo de hoy te espera!")
	-- ===== días 1 a 6 =====
	for d = 1, 6 do
		local prize = Eco.WEEKLY[d] :: any
		local col = WEEK_TINT[d]
		local claimedIt = d < w.day or (d == w.day and w.claimed)
		local today = d == w.day and not w.claimed
		local x = ((d - 1) % 3) * 200
		local y = ((d - 1) // 3) * 244
		local holder = Instance.new("Frame")
		holder.Name = "Day" .. d
		holder.BackgroundTransparency = 1
		holder.Position = UDim2.fromOffset(x, y + 10)
		holder.Size = UDim2.fromOffset(190, 226)
		holder.Parent = cv
		if today then
			local rays = Instance.new("ImageLabel")
			rays.BackgroundTransparency = 1
			rays.Image = KArt.rays
			rays.ImageColor3 = Color3.fromRGB(255, 240, 160)
			rays.AnchorPoint = Vector2.new(0.5, 0.5)
			rays.Position = UDim2.fromScale(0.5, 0.4)
			rays.Size = UDim2.fromOffset(330, 330)
			rays.Parent = holder
			TweenService:Create(rays, TweenInfo.new(7, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
		end
		local card = Kit.bevel(holder, if claimedIt then col:Lerp(Color3.fromRGB(50, 45, 80), 0.65) else col)
		card.Size = UDim2.fromScale(1, 1)
		if not claimedIt then
			local band = Instance.new("Frame")
			band.BackgroundColor3 = col:Lerp(Color3.new(1, 1, 1), 0.35)
			band.Position = UDim2.fromOffset(9, 9)
			band.Size = UDim2.new(1, -18, 0, 120)
			local bc = Instance.new("UICorner")
			bc.CornerRadius = UDim.new(0, 12)
			bc.Parent = band
			band.Parent = card
			Kit.stripes(band, 0.82, 30)
			Kit.starfield(band, 0.35)
		end
		local tag = Kit.ribbon(holder, "DÍA " .. d, col:Lerp(Color3.new(0, 0, 0), 0.25), 120, 38)
		tag.AnchorPoint = Vector2.new(0.5, 0)
		tag.Position = UDim2.new(0.5, 0, 0, -16)
		local art, big, name = prizeArt(prize)
		local img = Instance.new("ImageLabel")
		img.Name = "Gift"
		img.BackgroundTransparency = 1
		img.Image = art
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.Position = UDim2.new(0.5, 0, 0, 74)
		img.Size = UDim2.fromOffset(108, 108)
		img.ImageTransparency = if claimedIt then 0.55 else 0
		img.Parent = holder
		if today then Kit.sway(img, 8, 0.5) end
		local amt = Kit.text(holder, big, 30, if claimedIt then Color3.fromRGB(190, 185, 210) else Color3.fromRGB(255, 230, 90), 3)
		amt.Position = UDim2.fromOffset(4, 128)
		amt.Size = UDim2.new(1, -8, 0, 34)
		amt.TextScaled = true
		local c1 = Instance.new("UITextSizeConstraint")
		c1.MaxTextSize = 30
		c1.Parent = amt
		local nm = Kit.text(holder, name, 15, Color3.new(1, 1, 1), 2)
		nm.Position = UDim2.fromOffset(6, 160)
		nm.Size = UDim2.new(1, -12, 0, 18)
		nm.TextScaled = true
		local c2 = Instance.new("UITextSizeConstraint")
		c2.MaxTextSize = 15
		c2.Parent = nm
		if claimedIt then
			local bd = Kit.badge(holder, true, 64)
			bd.AnchorPoint = Vector2.new(0.5, 0.5)
			bd.Position = UDim2.new(0.5, 0, 0, 74)
			bd.Rotation = -10
			local done = Kit.text(holder, "¡LISTO!", 18, Color3.fromRGB(140, 255, 170), 2)
			done.Position = UDim2.fromOffset(0, 186)
			done.Size = UDim2.new(1, 0, 0, 24)
		elseif today then
			local b = Kit.button(holder, "¡RECLAMAR!", Color3.fromRGB(60, 205, 105), 20)
			b.Position = UDim2.fromOffset(12, 180)
			b.Size = UDim2.new(1, -24, 0, 42)
			Kit.shine(b, 0.6)
			b.Activated:Connect(function() claimWeek(holder :: any) end)
			local hoy = Kit.burst(holder, "¡HOY!", Color3.fromRGB(255, 70, 110), 56)
			hoy.Position = UDim2.fromOffset(140, -10)
			Kit.sway(hoy, 8, 0.7)
		else
			local lk = Kit.text(holder, "Día " .. d, 15, Color3.fromRGB(235, 230, 255), 2)
			lk.Position = UDim2.fromOffset(0, 188)
			lk.Size = UDim2.new(1, 0, 0, 22)
		end
	end
	-- ===== día 7: la mascota OP arcoíris =====
	local p7 = Eco.WEEKLY[7] :: any
	local claimed7 = 7 < w.day or (7 == w.day and w.claimed)
	local today7 = 7 == w.day and not w.claimed
	local hero = Instance.new("Frame")
	hero.Name = "Day7"
	hero.BackgroundColor3 = Color3.fromRGB(30, 20, 60)
	hero.Position = UDim2.fromOffset(606, 6)
	hero.Size = UDim2.fromOffset(250, 476)
	hero.ClipsDescendants = true
	local hc = Instance.new("UICorner")
	hc.CornerRadius = UDim.new(0, 18)
	hc.Parent = hero
	hero.Parent = cv
	-- fondo arcoíris suave
	local bg = Instance.new("Frame")
	bg.BackgroundColor3 = Color3.new(1, 1, 1)
	bg.BackgroundTransparency = 0.55
	bg.Size = UDim2.fromScale(1, 1)
	hc:Clone().Parent = bg
	bg.Parent = hero
	Kit.rainbow(bg, 6)
	local rays = Instance.new("ImageLabel")
	rays.BackgroundTransparency = 1
	rays.Image = KArt.rays
	rays.ImageColor3 = Color3.new(1, 1, 1)
	rays.ImageTransparency = 0.45
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromOffset(125, 190)
	rays.Size = UDim2.fromOffset(460, 460)
	rays.Parent = hero
	TweenService:Create(rays, TweenInfo.new(10, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	Kit.starfield(hero, 0.2)
	-- borde arcoíris que gira
	local border = Instance.new("UIStroke")
	border.Thickness = 6
	border.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	border.Color = Color3.new(1, 1, 1)
	border.Parent = hero
	Kit.rainbow(border, 2.5)
	local t1 = Kit.text(hero, "DÍA 7", 26, Color3.new(1, 1, 1), 3)
	t1.Position = UDim2.fromOffset(0, 10)
	t1.Size = UDim2.new(1, 0, 0, 30)
	local op = Kit.text(hero, "¡MASCOTA OP!", 34, Color3.new(1, 1, 1), 3.5)
	op.Position = UDim2.fromOffset(0, 40)
	op.Size = UDim2.new(1, 0, 0, 40)
	Kit.rainbow(op, 2)
	-- pedestal y mascota
	local ped = Kit.pedestal(hero, Color3.fromRGB(255, 240, 255))
	ped.Position = UDim2.fromOffset(35, 244)
	ped.Size = UDim2.fromOffset(180, 104)
	local pm = p7.pet and petModel(p7.pet.sp or p7.pet.r)
	if pm then
		local h = Instance.new("Frame")
		h.BackgroundTransparency = 1
		h.Position = UDim2.fromOffset(15, 86)
		h.Size = UDim2.fromOffset(220, 200)
		h.Parent = hero
		modelViewport(h, pm, 0.9, true)
		Kit.sway(h, 4, 1.3)
	end
	local bst = Kit.burst(hero, "x10", Color3.fromRGB(255, 60, 140), 76)
	bst.Position = UDim2.fromOffset(170, 84)
	Kit.sway(bst, 10, 0.6)
	local e7 = p7.pet and Rarities.species(p7.pet.sp or p7.pet.r) :: any
	local nm7 = Kit.text(hero, (if e7 then e7.creature else "Mascota") .. " Arcoíris", 22, Color3.new(1, 1, 1), 3)
	nm7.Position = UDim2.fromOffset(6, 344)
	nm7.Size = UDim2.new(1, -12, 0, 26)
	nm7.TextScaled = true
	local c7 = Instance.new("UITextSizeConstraint")
	c7.MaxTextSize = 22
	c7.Parent = nm7
	local mut = p7.pet and Eco.MUT_BY_ID[p7.pet.m]
	local r7 = p7.pet and Rarities.byId[p7.pet.r]
	local cps7 = if r7 then Eco.petCps(r7.tier, p7.pet.m, p7.pet.sp) else 0
	local info = Kit.text(hero, "★ " .. Eco.format(cps7) .. "/s  ·  +★" .. Eco.format(math.floor(p7.coins + (state.cps or 0) * (p7.cpsSec or 0))) .. "  ·  2 pociones", 13, Color3.fromRGB(255, 240, 170), 2)
	info.Position = UDim2.fromOffset(6, 372)
	info.Size = UDim2.new(1, -12, 0, 18)
	info.TextScaled = true
	local ci = Instance.new("UITextSizeConstraint")
	ci.MaxTextSize = 14
	ci.Parent = info
	if today7 then
		local b = Kit.button(hero, "¡RECLAMAR!", Color3.fromRGB(60, 205, 105), 26)
		b.Position = UDim2.fromOffset(16, 398)
		b.Size = UDim2.new(1, -32, 0, 64)
		Kit.shine(b, 0.4)
		b.Activated:Connect(function() claimWeek(hero :: any) end)
	elseif claimed7 then
		local bd = Kit.badge(hero, true, 64)
		bd.Position = UDim2.fromOffset(93, 400)
	else
		local left = 7 - w.day
		local box = Kit.bevel(hero, Color3.fromRGB(40, 30, 80), true)
		box.Position = UDim2.fromOffset(16, 400)
		box.Size = UDim2.new(1, -32, 0, 60)
		local tl = Kit.text(box, if left == 1 then "¡Mañana es tuya!" else "Faltan " .. left .. " días", 20, Color3.new(1, 1, 1), 2.5)
		tl.Size = UDim2.new(1, 0, 1, -6)
		Kit.rainbow(tl, 3)
	end
	-- cuenta atrás cuando ya reclamaste hoy
	if w.claimed then
		task.spawn(function()
			while cv.Parent and weekPanel.frame.Visible do
				weekPanel.sub.Text = "Racha: " .. streak .. (if streak == 1 then " día" else " días") .. "   ·   Siguiente regalo en " .. hms(untilReset())
				task.wait(1)
			end
		end)
	end
end
weeklyBtn.Activated:Connect(function() openPanel("weekly") end)

-- ===== Ruleta estelar: rueda con los premios en 3D =====
local spinPanel = makePanel("spin", "Ruleta estelar")
widen(spinPanel, 820)
;(spinPanel.frame:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint).MaxSize = Vector2.new(820, 600)
local wheelRot = 0
local spinning = false
local wheelImg: ImageLabel? = nil
local pointerImg: ImageLabel? = nil
local wheelIcons: { Frame } = {}
local WHEEL_C = Vector2.new(215, 220)
local WHEEL_SIZE = 400
local function placeWheelIcons()
	local seg = 360 / #Eco.SPIN_PRIZES
	local r = WHEEL_SIZE / 2 * 0.88 * 0.66
	for i, h in wheelIcons do
		local a = math.rad(wheelRot + (i - 1) * seg)
		h.Position = UDim2.fromOffset(WHEEL_C.X + math.sin(a) * r, WHEEL_C.Y - math.cos(a) * r)
	end
end
renderers.spin = function()
	if spinning then return end
	local body = spinPanel.body
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") or c:IsA("UIGridLayout") then c:Destroy() end
	end
	for _, c in spinPanel.footer:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	table.clear(wheelIcons)
	local sp = state and state.spins or 0
	spinPanel.sub.Text = "1 tirada gratis cada día  ·  +1 al abrir el cofre de misiones  ·  Nueva gratis en " .. hms(untilReset())
	body.ScrollingEnabled = false
	local stage = Instance.new("Frame")
	stage.BackgroundTransparency = 1
	stage.Size = UDim2.new(1, 0, 0, 440)
	stage.Parent = body
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromOffset(WHEEL_C.X, WHEEL_C.Y)
	glow.Size = UDim2.fromOffset(WHEEL_SIZE + 30, WHEEL_SIZE + 30)
	glow.BackgroundColor3 = Color3.fromRGB(255, 210, 90)
	glow.BackgroundTransparency = 0.82
	corner(glow, 999)
	glow.Parent = stage
	raysBehind(stage, Color3.fromRGB(255, 220, 140), WHEEL_SIZE + 140, 0).Position = UDim2.fromOffset(WHEEL_C.X, WHEEL_C.Y)
	local wheel = Instance.new("ImageLabel")
	wheel.Name = "Wheel"
	wheel.BackgroundTransparency = 1
	wheel.Image = WHEEL_IMG
	wheel.AnchorPoint = Vector2.new(0.5, 0.5)
	wheel.Position = UDim2.fromOffset(WHEEL_C.X, WHEEL_C.Y)
	wheel.Size = UDim2.fromOffset(WHEEL_SIZE, WHEEL_SIZE)
	wheel.Rotation = wheelRot
	wheel.ZIndex = 2
	wheel.Parent = stage
	wheelImg = wheel
	for i, p in Eco.SPIN_PRIZES do
		local h = Instance.new("Frame")
		h.AnchorPoint = Vector2.new(0.5, 0.5)
		h.Size = UDim2.fromOffset(74, 74)
		h.BackgroundTransparency = 1
		h.ZIndex = 3
		h.Parent = stage
		local vp = PrizeArt.view(h, p.art, { zoom = 0.82, spin = false })
		vp.ZIndex = 3
		wheelIcons[i] = h
	end
	placeWheelIcons()
	local ptr = Instance.new("ImageLabel")
	ptr.BackgroundTransparency = 1
	ptr.Image = POINTER_IMG
	ptr.AnchorPoint = Vector2.new(0.5, 0)
	ptr.Position = UDim2.fromOffset(WHEEL_C.X, 2)
	ptr.Size = UDim2.fromOffset(58, 70)
	ptr.ZIndex = 5
	ptr.Parent = stage
	pointerImg = ptr
	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.new(0, 440, 0, 6)
	list.Size = UDim2.new(1, -450, 0, 330)
	list.Parent = stage
	local ll = Instance.new("UIListLayout")
	ll.Padding = UDim.new(0, 5)
	ll.Parent = list
	local total = 0
	for _, p in Eco.SPIN_PRIZES do total += p.w end
	local TC = { Color3.fromRGB(154, 168, 200), Color3.fromRGB(90, 168, 255), Color3.fromRGB(166, 107, 255), Color3.fromRGB(255, 111, 192), Color3.fromRGB(255, 197, 61), Color3.fromRGB(255, 90, 70) }
	for _, p in Eco.SPIN_PRIZES do
		local col = TC[p.tier] or GOLD
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 36)
		row.BackgroundColor3 = col:Lerp(Color3.fromRGB(30, 22, 60), 0.5)
		corner(row, 10)
		inkBorder(row, 2.5)
		shade(row)
		row.Parent = list
		local ic = Instance.new("Frame")
		ic.BackgroundTransparency = 1
		ic.Position = UDim2.fromOffset(2, -4)
		ic.Size = UDim2.fromOffset(42, 42)
		ic.Parent = row
		PrizeArt.view(ic, p.art, { zoom = 0.85 })
		local nm = inked(label(row, p.label, 16, Color3.new(1, 1, 1), Enum.Font.FredokaOne), 2)
		nm.Position = UDim2.fromOffset(48, 0)
		nm.Size = UDim2.new(1, -110, 1, 0)
		nm.TextXAlignment = Enum.TextXAlignment.Left
		local pct = p.w / total * 100
		local pc = inked(label(row, string.format(if pct < 10 then "%.1f%%" else "%d%%", pct), 16, Color3.fromRGB(255, 235, 150), Enum.Font.FredokaOne), 2)
		pc.AnchorPoint = Vector2.new(1, 0)
		pc.Position = UDim2.new(1, -10, 0, 0)
		pc.Size = UDim2.new(0, 60, 1, 0)
		pc.TextXAlignment = Enum.TextXAlignment.Right
	end
	local go = bigButton(stage, if sp > 0 then "¡GIRAR!  x" .. sp else "Sin tiradas", if sp > 0 then Color3.fromRGB(255, 205, 60) else Color3.fromRGB(60, 52, 90), if sp > 0 then Color3.fromRGB(70, 35, 5) else MUTED, 32)
	go.Name = "Go"
	go.Position = UDim2.new(0, 440, 0, 352)
	go.Size = UDim2.new(1, -450, 0, 72)
	go.AutoButtonColor = sp > 0
	if sp > 0 then
		Kit.shine(go, 0.6)
		local bs = Kit.burst(stage, "x" .. sp, Color3.fromRGB(255, 70, 110), 62)
		bs.Position = UDim2.new(1, -60, 0, 330)
		bs.ZIndex = 8
		Kit.sway(bs, 10, 0.5)
	end
	go.Activated:Connect(function()
		if spinning or (state and state.spins or 0) <= 0 then return end
		spinning = true
		go.Text = "Girando..."
		player:SetAttribute("WheelOpen", true)
		act({ a = "spin" })
		local t0 = os.clock()
		while spinning and player:GetAttribute("WheelTarget") == nil and os.clock() - t0 < 4 do
			wheelRot += 720 * task.wait()
			if wheelImg then wheelImg.Rotation = wheelRot end
			placeWheelIcons()
		end
	end)
end
spinBtn.Activated:Connect(function() openPanel("spin") end)

local function spinTo(n: any)
	local seg = 360 / #Eco.SPIN_PRIZES
	local target = math.ceil(wheelRot / 360) * 360 + 360 * 4 - (n.i - 1) * seg + (math.random() - 0.5) * seg * 0.7
	player:SetAttribute("WheelTarget", target)
	local start = wheelRot
	local dur = 4.8
	local t0 = os.clock()
	local lastSeg = math.floor((start + seg / 2) / seg)
	while os.clock() - t0 < dur do
		task.wait()
		local k = math.clamp((os.clock() - t0) / dur, 0, 1)
		local e = 1 - (1 - k) ^ 4
		wheelRot = start + (target - start) * e
		if wheelImg then wheelImg.Rotation = wheelRot end
		placeWheelIcons()
		local sIdx = math.floor((wheelRot + seg / 2) / seg)
		if sIdx ~= lastSeg then
			lastSeg = sIdx
			wheelTick()
			if pointerImg then
				pointerImg.Rotation = -18
				TweenService:Create(pointerImg, TweenInfo.new(0.12), { Rotation = 0 }):Play()
			end
		end
	end
	wheelRot = target % 360
	if wheelImg then wheelImg.Rotation = wheelRot end
	placeWheelIcons()
	player:SetAttribute("WheelTarget", nil)
	task.wait(0.4)
	spinning = false
	player:SetAttribute("WheelOpen", nil)
	local g = player.PlayerGui:FindFirstChild("Gacha")
	local reveal = g and g:FindFirstChild("Reveal") :: BindableEvent?
	if reveal then
		reveal:Fire(n)
	end
	if openName == "spin" and renderers.spin then
		renderers.spin()
	end
end

-- ===== Pociones (panel) =====
local potPanel = makePanel("potions", "Pociones")
widen(potPanel, 700)
;(potPanel.frame:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint).MaxSize = Vector2.new(700, 490)
local function nowServer(): number
	return workspace:GetServerTimeNow()
end
renderers.potions = function()
	local body = potPanel.body
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") or c:IsA("UIListLayout") then c:Destroy() end
	end
	body.ScrollingEnabled = false
	potPanel.sub.Text = "Guárdalas y úsalas cuando quieras  ·  si ya hay una activa, el tiempo se suma"
	local pots = (state and state.potions) or {}
	local boost = (state and state.boost) or {}
	for i, k in Eco.POTION_ORDER do
		local d = Eco.POTIONS[k]
		local owned = pots[k] or 0
		local left = (boost[k] or 0) - nowServer()
		local f = Instance.new("Frame")
		f.Position = UDim2.new((i - 1) * 0.5, 4, 0, 6)
		f.Size = UDim2.new(0.5, -12, 1, -14)
		f.BackgroundTransparency = 1
		f.Parent = body
		local fbv = Kit.bevel(f, d.color:Lerp(Color3.fromRGB(40, 30, 80), 0.45))
		fbv.Size = UDim2.fromScale(1, 1)
		fbv.ZIndex = 0
		local fst = Kit.stripes(f, 0.9, 40)
		fst.ZIndex = 0
		raysBehind(f, d.color:Lerp(Color3.new(1, 1, 1), 0.5), 220, 1).Position = UDim2.fromScale(0.5, 0.3)
		local h = Instance.new("Frame")
		h.BackgroundTransparency = 1
		h.AnchorPoint = Vector2.new(0.5, 0)
		h.Position = UDim2.new(0.5, 0, 0, 0)
		h.Size = UDim2.fromOffset(130, 130)
		h.ZIndex = 2
		h.Parent = f
		PrizeArt.view(h, d.art, { zoom = 1.05, spin = false }).ZIndex = 2
		Kit.sway(h, 7, 1.3)
		local xb = Kit.burst(f, "x2", Color3.fromRGB(255, 70, 110), 58)
		xb.Position = UDim2.new(1, -66, 0, 6)
		xb.ZIndex = 5
		Kit.sway(xb, 12, 0.5)
		if left > 0 then
			local on = Kit.ribbon(f, "¡ACTIVA!", Color3.fromRGB(70, 200, 100), 130, 34)
			on.Position = UDim2.fromOffset(8, 8)
			on.ZIndex = 5
		end
		local nm = inked(label(f, d.name, 22, Color3.new(1, 1, 1), Enum.Font.FredokaOne), 2.5)
		nm.Position = UDim2.fromOffset(0, 130)
		nm.Size = UDim2.new(1, 0, 0, 28)
		nm.TextXAlignment = Enum.TextXAlignment.Center
		local ef = inked(label(f, (if k == "money" then "Todo el dinero x2" else "Suerte x2 en los meteoritos") .. " por " .. d.minutes .. " min", 15, Color3.fromRGB(255, 240, 200), Enum.Font.FredokaOne), 2)
		ef.Position = UDim2.fromOffset(6, 158)
		ef.Size = UDim2.new(1, -12, 0, 20)
		ef.TextXAlignment = Enum.TextXAlignment.Center
		local have = inked(label(f, if left > 0 then "Activa: " .. mmss(left) .. "  ·  Tienes " .. owned else "Tienes " .. owned, 15, if left > 0 then Color3.fromRGB(140, 255, 160) else Color3.fromRGB(220, 215, 245), Enum.Font.FredokaOne), 2)
		have.Name = "Have"
		have.Position = UDim2.fromOffset(6, 178)
		have.Size = UDim2.new(1, -12, 0, 20)
		have.TextXAlignment = Enum.TextXAlignment.Center
		local use = Kit.button(f, if owned > 0 then "¡USAR! (" .. owned .. ")" else "No tienes", if owned > 0 then Color3.fromRGB(60, 205, 105) else Color3.fromRGB(80, 72, 120), 22)
		use.Position = UDim2.new(0, 10, 1, -104)
		use.Size = UDim2.new(1, -20, 0, 52)
		if owned > 0 then Kit.shine(use, 0.6) end
		use.Activated:Connect(function()
			if owned > 0 then
				act({ a = "usePotion", k = k })
			end
		end)
		local price = Eco.potionPrice(k, state.cps or 0)
		local buy = Kit.button(f, "COMPRAR  ★ " .. Eco.format(price), Color3.fromRGB(255, 185, 50), 17)
		buy.Position = UDim2.new(0, 10, 1, -50)
		buy.Size = UDim2.new(1, -20, 0, 42)
		buy.Activated:Connect(function()
			act({ a = "buyPotion", k = k })
		end)
	end
end

-- ===== Barra de efectos activos (abajo a la izquierda) =====
local boostBar = Instance.new("Frame")
boostBar.Name = "Boosts"
boostBar.AnchorPoint = Vector2.new(0, 1)
boostBar.Position = UDim2.new(0, 14, 1, -72)
boostBar.Size = UDim2.fromOffset(640, 62)
boostBar.BackgroundTransparency = 1
boostBar.Parent = gui
local bl = Instance.new("UIListLayout")
bl.FillDirection = Enum.FillDirection.Horizontal
bl.VerticalAlignment = Enum.VerticalAlignment.Bottom
bl.Padding = UDim.new(0, 8)
bl.SortOrder = Enum.SortOrder.LayoutOrder
bl.Parent = boostBar
local potBtn = Instance.new("TextButton")
potBtn.LayoutOrder = 0
potBtn.Size = UDim2.fromOffset(62, 62)
potBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 120)
potBtn.Text = ""
corner(potBtn, 14)
inkBorder(potBtn, 3)
shade(potBtn)
potBtn.Parent = boostBar
do
	local h = Instance.new("Frame")
	h.BackgroundTransparency = 1
	h.Size = UDim2.new(1, 0, 1, -10)
	h.Parent = potBtn
	PrizeArt.view(h, "potion_luck", { zoom = 0.85 })
	local cap = inked(label(potBtn, "Pociones", 12, Color3.new(1, 1, 1), Enum.Font.FredokaOne), 2)
	cap.AnchorPoint = Vector2.new(0, 1)
	cap.Position = UDim2.new(0, 0, 1, -2)
	cap.Size = UDim2.new(1, 0, 0, 14)
	cap.TextXAlignment = Enum.TextXAlignment.Center
end
local potCount = misBadge:Clone()
potCount.Visible = false
potCount.BackgroundColor3 = Color3.fromRGB(60, 160, 255)
potCount.Parent = potBtn
potBtn.Activated:Connect(function() openPanel("potions") end)

type Chip = { f: Frame, timer: TextLabel, bar: Frame, total: number }
local chips: { [string]: Chip } = {}
local function makeChip(key: string, art: string, title: string, color: Color3, order: number): Chip
	local f = Instance.new("Frame")
	f.LayoutOrder = order
	f.Size = UDim2.fromOffset(200, 60)
	f.BackgroundColor3 = color:Lerp(Color3.fromRGB(25, 18, 50), 0.45)
	f.Visible = false
	corner(f, 14)
	inkBorder(f, 3)
	shade(f)
	f.Parent = boostBar
	local h = Instance.new("Frame")
	h.BackgroundTransparency = 1
	h.Position = UDim2.fromOffset(2, -6)
	h.Size = UDim2.fromOffset(54, 60)
	h.Parent = f
	PrizeArt.view(h, art, { zoom = 0.85, spin = true })
	local t = inked(label(f, title, 16, Color3.new(1, 1, 1), Enum.Font.FredokaOne), 2)
	t.Position = UDim2.fromOffset(58, 4)
	t.Size = UDim2.new(1, -62, 0, 20)
	t.TextXAlignment = Enum.TextXAlignment.Left
	local tm = inked(label(f, "", 15, Color3.fromRGB(255, 240, 170), Enum.Font.FredokaOne), 2)
	tm.Position = UDim2.fromOffset(58, 22)
	tm.Size = UDim2.new(1, -62, 0, 16)
	tm.TextXAlignment = Enum.TextXAlignment.Left
	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 58, 1, -12)
	track.Size = UDim2.new(1, -68, 0, 6)
	track.BackgroundColor3 = Color3.fromRGB(20, 14, 40)
	corner(track, 3)
	track.Parent = f
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = color
	corner(fill, 3)
	fill.Parent = track
	local c = { f = f, timer = tm, bar = fill, total = 600 }
	chips[key] = c
	return c
end
makeChip("money", "potion_money", "Dinero x2", Eco.POTIONS.money.color, 1)
makeChip("luck", "potion_luck", "Suerte x2", Eco.POTIONS.luck.color, 2)
makeChip("gift", "gem", "Suerte x2 (regalo)", Color3.fromRGB(120, 200, 255), 3)
local function setChip(c: Chip, left: number)
	local on = left > 0
	if on and not c.f.Visible then
		c.total = math.max(left, 60)
		local sc = (c.f:FindFirstChild("Pop") :: UIScale?) or Instance.new("UIScale")
		sc.Name = "Pop"
		sc.Scale = 0.3
		sc.Parent = c.f
		TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	if left > c.total then c.total = left end
	c.f.Visible = on
	if on then
		c.timer.Text = "Quedan " .. mmss(left)
		c.bar.Size = UDim2.fromScale(math.clamp(left / c.total, 0, 1), 1)
		c.timer.TextColor3 = if left < 30 and math.floor(os.clock() * 3) % 2 == 0 then Color3.fromRGB(255, 120, 120) else Color3.fromRGB(255, 240, 170)
	end
end
task.spawn(function()
	while true do
		if state then
			local now = nowServer()
			local boost = state.boost or {}
			setChip(chips.money, (boost.money or 0) - now)
			setChip(chips.luck, (boost.luck or 0) - now)
			setChip(chips.gift, (state.luckUntil or 0) - (state.serverNow + (os.clock() - playAt)))
			local pots = state.potions or {}
			local n = (pots.money or 0) + (pots.luck or 0)
			potCount.Visible = n > 0
			potCount.Text = tostring(n)
			if openName == "potions" then
				for i, k in Eco.POTION_ORDER do
					local left = (boost[k] or 0) - now
					for _, f in potPanel.body:GetChildren() do
						local hv = f:FindFirstChild("Have") :: TextLabel?
						if hv and (f :: Frame).Position.X.Scale == (i - 1) * 0.5 then
							hv.Text = if left > 0 then "Activa: " .. mmss(left) .. "  ·  Tienes " .. (pots[k] or 0) else "Tienes " .. (pots[k] or 0)
						end
					end
				end
			end
		end
		task.wait(0.25)
	end
end)

-- ===== Huevos listos: aviso pequeño sobre la barra (sin tapar nada) =====
local eggPill = Instance.new("TextButton")
eggPill.Name = "EggReady"
eggPill.AnchorPoint = Vector2.new(0.5, 1)
eggPill.Position = UDim2.new(0.5, 0, 1, -128)
eggPill.Size = UDim2.fromOffset(250, 46)
eggPill.BackgroundColor3 = Color3.fromRGB(255, 205, 60)
eggPill.Text = ""
eggPill.Visible = false
corner(eggPill, 23)
do
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = eggPill
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(220, 170, 90))
	g.Rotation = 90
	g.Parent = eggPill
end
eggPill.Parent = gui
local eggIcon = Instance.new("ImageLabel")
eggIcon.BackgroundTransparency = 1
eggIcon.Image = KArt.egg
eggIcon.ScaleType = Enum.ScaleType.Fit
eggIcon.Position = UDim2.fromOffset(6, 3)
eggIcon.Size = UDim2.fromOffset(40, 40)
eggIcon.Parent = eggPill
local eggText = label(eggPill, "", 17, Color3.fromRGB(70, 35, 5), Enum.Font.FredokaOne)
eggText.Position = UDim2.fromOffset(44, 0)
eggText.Size = UDim2.new(1, -54, 1, 0)
eggText.TextXAlignment = Enum.TextXAlignment.Left
local readySfx = sfx("rbxassetid://124959903033615", 0.35)
local lastReady = 0
local function updateEggPill()
	local n = 0
	if state and state.pets then
		for _, pet in state.pets do
			if pet.ready then n += 1 end
		end
	end
	if n > 0 and lastReady == 0 then
		local sc = (eggPill:FindFirstChild("Pop") :: UIScale?) or Instance.new("UIScale")
		sc.Name = "Pop"
		sc.Scale = 0.3
		sc.Parent = eggPill
		TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		readySfx:Play()
	end
	lastReady = n
	eggPill.Visible = n > 0
	eggText.Text = if n == 1 then "¡Huevo listo! · Abrir" else "¡" .. n .. " huevos listos! · Abrir"
end
task.spawn(function()
	while true do
		if eggPill.Visible then
			eggIcon.Rotation = math.sin(os.clock() * 12) * 12 * math.max(0, math.sin(os.clock() * 2))
		end
		task.wait()
	end
end)
eggPill.Activated:Connect(function()
	act({ a = "open" })
end)

-- avisos del servidor
notifyRemote.OnClientEvent:Connect(function(n: any)
	if not state then return end
	if n.kind == "hatchRoll" then
		-- ese huevo ya se está abriendo: que no cuente como listo
		for _, pet in state.pets do
			if pet.id == n.id then pet.ready = false end
		end
		updateEggPill()
		return
	elseif n.kind == "potionUsed" then
		local d = Eco.POTIONS[n.k]
		state.boost = state.boost or {}
		state.boost[n.k] = n.untilT
		potionSfx:Play()
		if d then toast("¡" .. d.short .. " activado por " .. d.minutes .. " min!", d.color, true) end
		if openName == "potions" then task.delay(0.3, renderers.potions) end
		return
	elseif n.kind == "potionBought" then
		local d = Eco.POTIONS[n.k]
		if d then toast("Compraste una " .. d.name, d.color, false) end
		if openName == "potions" then task.delay(0.3, renderers.potions) end
		return
	elseif n.kind == "weekly" then
		state.week = { day = n.day, claimed = true }
	elseif n.kind == "spinResult" then
		state.spins = n.spins
		if player:GetAttribute("WheelOpen") then
			task.spawn(spinTo, n)
		end
	elseif n.kind == "wmisClaim" then
		local er = n.egg and Rarities.byId[n.egg]
		toast("¡Meta semanal cumplida! +★" .. Eco.format(n.coins or 0) .. (if er then " y un Huevo " .. er.name else ""), GOLD, true)
		if openName == "missions" then renderers.missions() end
	elseif n.kind == "misChest" and n.spin then
		state.spins = (state.spins or 0) + 1
		task.delay(1.5, function()
			toast("¡Ganaste una tirada extra de la Ruleta estelar!", Color3.fromRGB(215, 60, 200), false)
		end)
	else
		return
	end
	updateGachaBadges()
end)
local askedWeekly = false
stateRemote.OnClientEvent:Connect(function()
	task.defer(function()
		updateGachaBadges()
		updateEggPill()
		-- al entrar: abrir el calendario si hay premio esperando (después del tutorial inicial)
		if not askedWeekly and state and state.week and not state.week.claimed and (state.tut or 99) > 1 then
			askedWeekly = true
			task.delay(2.5, function()
				if openName == nil then
					openPanel("weekly")
				end
			end)
		end
	end)
end)
-- el cofre listo salta y el reloj de reinicio corre
RunService.RenderStepped:Connect(function()
	if openName ~= "missions" then return end
	if chestIcon and chestIcon.Parent and chestReadyNow then
		local t = os.clock()
		chestIcon.Rotation = math.sin(t * 16) * 10 * math.max(0, math.sin(t * 2.5)) ^ 3
	end
end)
task.spawn(function()
	while true do
		task.wait(1)
		if openName == "missions" then
			if misTab == "day" then misPanel.sub.Text = "Nuevas misiones en " .. hms(untilReset()) end
		end
	end
end)

upgradesBtn.Activated:Connect(function() openPanel("upgrades") end)
giftsBtn.Activated:Connect(function() openPanel("gifts") end)

-- ===== Ir al zoológico / volver a la Luna =====
local function myLandCenter(): Vector3?
	local zi = player:GetAttribute("ZooIndex")
	local zoos = workspace:FindFirstChild("Zoos")
	local z = zi and zoos and zoos:FindFirstChild("Zoo" .. zi)
	local c = z and z:GetAttribute("Center")
	return if typeof(c) == "Vector3" then c else nil
end
local function inZoo(): boolean
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local c = myLandCenter()
	return root ~= nil and c ~= nil and Vector3.new(root.Position.X - c.X, 0, root.Position.Z - c.Z).Magnitude <= Eco.LAND_RADIUS + 25
end
local function teleport()
	local going = "home" -- solo lleva a tu corral (a la base central se va con la Tienda)
	act({ a = "tp", where = going })
	task.delay(0.35, function()
		local cam = workspace.CurrentCamera
		local target = Vector3.zero
		if going == "home" then
			target = myLandCenter() or Vector3.zero
		else
			target = Vector3.zero
		end
		local pos = cam.CFrame.Position
		cam.CFrame = CFrame.lookAt(pos, Vector3.new(target.X, pos.Y - 1.5, target.Z))
	end)
end
zooBtn.Activated:Connect(teleport)

-- ===== Atajos de teclado (PC) =====
UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == Enum.KeyCode.LeftAlt or input.KeyCode == Enum.KeyCode.RightAlt then
		cursorHeld = not cursorHeld
		return
	end
	if processed then return end
	if input.KeyCode == Enum.KeyCode.M then
		openPanel("pets")
	elseif input.KeyCode == Enum.KeyCode.U then
		openPanel("upgrades")
	elseif input.KeyCode == Enum.KeyCode.G then
		openPanel("gifts")
	elseif input.KeyCode == Enum.KeyCode.Z then
		teleport()
	elseif input.KeyCode == Enum.KeyCode.Escape and openName then
		openPanel(openName)
	end
end)

-- ===== Avisos (toasts) y ventanas =====
local toastHolder = Instance.new("Frame")
toastHolder.AnchorPoint = Vector2.new(0.5, 0)
toastHolder.Position = UDim2.new(0.5, 0, 0, 250)
toastHolder.Size = UDim2.fromOffset(460, 300)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = gui
local tl = Instance.new("UIListLayout")
tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
tl.Padding = UDim.new(0, 6)
tl.Parent = toastHolder

local function toast(text: string, color: Color3, big: boolean?)
	local t = Instance.new("TextLabel")
	t.AutomaticSize = Enum.AutomaticSize.X
	t.Size = UDim2.fromOffset(0, if big then 46 else 36)
	t.BackgroundColor3 = BG
	t.BackgroundTransparency = 0.05
	t.TextColor3 = color
	t.Font = Enum.Font.GothamBlack
	t.TextSize = if big then 22 else 16
	t.Text = text
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = t
	corner(t, 14)
	stroke(t, color, 2)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = t
	t.Parent = toastHolder
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(if big then 4 else 2.6, function()
		local tw = TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		t:Destroy()
	end)
end

local function modal(titleText: string, lines: { string }, buttonText: string, color: Color3)
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromOffset(500, 120 + #lines * 28)
	f.ZIndex = 20
	f.BackgroundColor3 = BG
	corner(f, 18)
	stroke(f, color, 3)
	f.Parent = gui
	local t = label(f, titleText, 24, color, Enum.Font.GothamBlack)
	t.Position = UDim2.fromOffset(16, 16)
	t.Size = UDim2.new(1, -32, 0, 30)
	t.TextScaled = true
	t.TextXAlignment = Enum.TextXAlignment.Center
	for i, l in lines do
		local x = label(f, l, 17, TEXT)
		x.Position = UDim2.fromOffset(0, 50 + (i - 1) * 28)
		x.Size = UDim2.new(1, 0, 0, 24)
		x.TextXAlignment = Enum.TextXAlignment.Center
	end
	local b = button(f, buttonText, color)
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, 0, 1, -14)
	b.Size = UDim2.fromOffset(220, 46)
	b.TextSize = 18
	b.Modal = true
	local sc = Instance.new("UIScale")
	sc.Scale = 0.7
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	b.Activated:Connect(function()
		f:Destroy()
	end)
end

hintEvent.Event:Connect(function(text: string)
	toast(text, TEXT)
end)
hintEvent.Parent = player:WaitForChild("PlayerGui")

-- otros scripts (ExtrasClient) usan los mismos avisos y pueden cerrar los paneles de aquí
do
	local toastEvent = Instance.new("BindableEvent")
	toastEvent.Name = "HudToast"
	toastEvent.Event:Connect(function(text: string, color: Color3?, big: boolean?)
		toast(text, color or GOLD, big)
	end)
	toastEvent.Parent = player.PlayerGui
	local modalEvent = Instance.new("BindableEvent")
	modalEvent.Name = "HudModal"
	modalEvent.Event:Connect(function(titleText: string, lines: { string }, buttonText: string, color: Color3?)
		modal(titleText, lines, buttonText, color or GOLD)
	end)
	modalEvent.Parent = player.PlayerGui
	local closeEvent = Instance.new("BindableEvent")
	closeEvent.Name = "HudCloseAll"
	closeEvent.Event:Connect(function()
		for _, p in panels do
			p.frame.Visible = false
		end
		openName = nil
	end)
	closeEvent.Parent = player.PlayerGui
end

notifyRemote.OnClientEvent:Connect(function(n: any)
	local kind = n.kind
	if kind == "egg" then
		local r = Rarities.byId[n.r]
		if n.sold and n.sold > 0 then
			toast("Mochila llena: el huevo se vendió por ★" .. Eco.format(n.sold) .. ". ¡Mejora tu mochila!", GOLD)
		else
			toast("¡Huevo " .. r.name .. " a tu mochila!", r.color, r.tier >= 5)
			if n.first then
				task.delay(1.2, function()
					toast("Lleva el huevo a tu corral: equípalo (tecla ` o |) y ponlo en una incubadora", TEXT, true)
				end)
			end
		end
	elseif kind == "incubating" then
		local r = Rarities.byId[n.r]
		toast(string.format("Huevo %s incubando: nace en %s", r.name, mmss(n.seconds)), r.color)
	elseif kind == "hatched" then
		local r = Rarities.byId[n.r]
		local mut = n.m and Eco.MUT_BY_ID[n.m]
		if mut then
			toast(string.format("¡MUTACIÓN %s! %s produce x%d", string.upper(mut.name), n.name or r.creature, mut.mult), mut.color, true)
		else
			toast(if n.toBag then (n.name or r.creature) .. " nació: tu corral está lleno, va a tu mochila" else "¡Nació " .. (n.name or r.creature) .. "! Ya camina por tu corral", r.color)
		end
	elseif kind == "bought" then
		toast("Compraste " .. n.name .. " (está en tu mochila)", GOLD)
	elseif kind == "market" then
		toast("¡El Mercado Estelar tiene productos nuevos!", GOLD)
	elseif kind == "capture" then
		local r = Rarities.byId[n.r]
		local mut = n.m and Eco.MUT_BY_ID[n.m]
		if mut then
			task.delay(3, function()
				toast(string.format("¡MUTACIÓN %s! %s produce x%d", string.upper(mut.name), n.name or r.creature, mut.mult), mut.color, true)
			end)
		end
		if n.sold and n.sold > 0 then
			toast("Inventario lleno: se vendió por ★" .. Eco.format(n.sold), GOLD)
		elseif not n.placed then
			task.delay(4, function()
				toast(r.creature .. " guardada: tu zoológico está lleno", MUTED)
			end)
		end
	elseif kind == "milestone" then
		task.delay(1.5, function()
			modal("¡Meta cumplida: " .. n.title .. "!", {
				string.format("Descubriste %d especies", n.species),
				string.format("+%d %s en tu zoológico", n.slots, if n.slots == 1 then "espacio" else "espacios"),
				"★ " .. Eco.format(n.coins),
			}, "¡Genial!", GOLD)
		end)
	elseif kind == "gift" then
		toast(if n.luckMinutes then string.format("Regalo: ★%s y suerte x%d por %d min", Eco.format(n.coins or 0), Eco.LUCK_MULT, n.luckMinutes) else "Regalo: ★" .. Eco.format(n.coins), GREEN, true)
	elseif kind == "giftReady" then
		toast("¡Tienes un regalo listo para reclamar!", GREEN)
	elseif kind == "dome" then
		modal("¡Corral nivel " .. n.level .. "!", {
			string.format("Ahora caben %d mascotas", n.slots),
			string.format("Tienes %d incubadoras para huevos", Eco.incubators(n.level)),
		}, "¡Genial!", Color3.fromRGB(150, 120, 255))
	elseif kind == "weapon" then
		toast(if n.bought then "¡Compraste " .. n.name .. "!" else "Equipaste " .. n.name, GOLD, n.bought)
	elseif kind == "upgraded" then
		toast(string.format("%s → nivel %d", n.name, n.level), GREEN)
	elseif kind == "sold" then
		toast(string.format("Vendiste %d %s por ★%s", n.count, if n.count == 1 then "mascota" else "mascotas", Eco.format(n.coins)), GOLD)
	elseif kind == "error" then
		toast(n.text, RED)
	elseif kind == "offline" then
		modal("Tu zoológico trabajó por ti", {
			string.format("Mientras no estabas (%s)", if n.seconds >= 3600 then string.format("%.1f h", n.seconds / 3600) else mmss(n.seconds)),
			"ganó ★ " .. Eco.format(n.coins),
		}, "Reclamar", GOLD)
	elseif kind == "wave" then
		local best = n.best and Rarities.byId[n.best]
		local lines = {
			string.format("Capturas: %d", n.captures),
			"Monedas ganadas: ★ " .. Eco.format(n.coins),
		}
		if best then
			table.insert(lines, "Mejor captura: " .. best.creature .. " (" .. best.name .. ")")
		end
		if n.goal then
			table.insert(lines, n.goal)
		end
		modal("Resumen de la oleada", lines, "Seguir jugando", Color3.fromRGB(150, 120, 255))
	elseif kind == "giantReward" then
		toast(string.format("%s ★%s por el meteorito gigante", if n.breaker then "¡Lo rompiste! Ganaste" else "Ayudaste y ganaste", Eco.format(n.coins)), GOLD, true)
		if n.egg then
			local r = Rarities.byId[n.egg]
			task.delay(1.5, function()
				toast(string.format("%s+ Huevo %s por ayudar (%d%% del daño)", if n.rank == 1 then "¡El que más ayudó! " else "", r and r.name or n.egg, math.floor((n.share or 0) * 100 + 0.5)), r and r.color or GOLD, true)
			end)
		end
	end
end)

-- ===== Estado =====
local function updateGoal()
	if not state then return end
	local species = state.species
	local nextMs = nil
	for _, ms in Eco.MILESTONES do
		if species < ms.species then
			nextMs = ms
			break
		end
	end
	if nextMs then
		goalText.Text = string.format("Especies %d/%d  →  «%s»: +%d espacios y ★%s", species, nextMs.species, nextMs.title, nextMs.slots, Eco.format(nextMs.coins))
		TweenService:Create(goalFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(species / nextMs.species, 1) }):Play()
	else
		goalText.Text = "¡Índice completo! Busca mutaciones raras"
		goalFill.Size = UDim2.fromScale(1, 1)
	end
end

stateRemote.OnClientEvent:Connect(function(s: any)
	state = s
	playBase, playAt = s.play, os.clock()
	cpsText.Text = "+" .. Eco.format(s.cps) .. "/s"
	noSaveText.Text = if s.noSave then "Modo prueba: el progreso no se guarda (activa el acceso a APIs en Studio)" else ""
	updateGoal()
	if openName and renderers[openName] then
		renderers[openName]()
	end
end)

-- ===== Bucle de la interfaz =====
local lastSecond = 0
RunService.RenderStepped:Connect(function(dt)
	-- monedas que suben con animación
	local cv = coinsValue()
	if cv then
		if cv.Value > targetCoins then
			coinScale.Scale = 1.08
		end
		targetCoins = cv.Value
	end
	shownCoins += (targetCoins - shownCoins) * math.min(1, dt * 8)
	if math.abs(targetCoins - shownCoins) < 1 then
		shownCoins = targetCoins
	end
	coinText.Text = Eco.format(shownCoins)
	coinScale.Scale += (1 - coinScale.Scale) * math.min(1, dt * 10)

	-- mouse libre cuando hay un panel abierto o se pulsó Alt
	cursorButton.Visible = openName ~= nil or cursorHeld

	local now = os.clock()
	if now - lastSecond >= 0.25 then
		lastSecond = now
		if state then
			local serverNow = workspace:GetServerTimeNow()
			local waveLeft = state.waveEnds - (state.serverNow + (os.clock() - playAt))
			waveChip.Visible = false
			local luckLeft = state.luckUntil - (state.serverNow + (os.clock() - playAt))
			local luck = (player:GetAttribute("Luck") :: number?) or 1
			luckChip.Visible = false -- ahora se ve en la barra de efectos (abajo a la izquierda)
			luckChip.Text = string.format("Suerte x%.1f%s", luck, if luckLeft > 0 then "  (regalo " .. mmss(luckLeft) .. ")" else "")
			-- regalos listos
			local any = false
			for i, g in Eco.GIFTS do
				if not state.gifts[tostring(i)] and playNow() >= g.minutes * 60 then
					any = true
				end
			end
			giftBadge.Visible = any
			if openName == "gifts" then
				updateGifts()
			end
			-- meteorito gigante
			if openName == "market" and state.marketAt then
				marketPanel.sub.Text = "Productos nuevos en " .. mmss(state.marketAt - (state.serverNow + (os.clock() - playAt)))
			end
			local giantAt = workspace:GetAttribute("GiantAt")
			if typeof(giantAt) == "number" and giantAt > serverNow then
				giant.Visible = true
				giant.Text = "METEORITO GIGANTE en " .. mmss(giantAt - serverNow)
				giantGo.Visible = true
			elseif workspace:GetAttribute("GiantActive") == true then
				giant.Visible = true
				giant.Text = "¡El meteorito gigante cayó! Ayuda a romperlo"
				giantGo.Visible = true
			else
				giant.Visible = false
				giantGo.Visible = false
			end
		end
		zooBtn.Text = "Mi corral"
	end
end)

-- pedir el estado si el servidor ya lo envió antes de que existiera este script
act({ a = "noop" })

-- ===== Misiones: avisos y progreso en vivo =====
notifyRemote.OnClientEvent:Connect(function(n: any)
	local k = n.kind
	if k ~= "mis" and k ~= "misDone" and k ~= "misClaim" and k ~= "misChest" then
		return
	end
	if state and n.mis then
		state.mis = n.mis
	end
	updateMisBadge()
	if openName == "missions" and renderers.missions then
		renderers.missions()
	end
	if k == "misDone" then
		toast("¡Misión lista! " .. tostring(n.text) .. " — reclámala en Misiones", GREEN, false)
	elseif k == "misClaim" then
		toast("+★" .. Eco.format(n.coins or 0) .. " por tu misión", GOLD, false)
	elseif k == "misChest" then
		local er = n.egg and Rarities.byId[n.egg]
		toast("¡Cofre del día! +★" .. Eco.format(n.coins or 0) .. ", suerte x" .. Eco.LUCK_MULT .. (if er then " y un Huevo " .. er.name else ""), GOLD, true)
	end
end)
stateRemote.OnClientEvent:Connect(function()
	task.defer(updateMisBadge)
end)
