--!strict
-- Entrenamiento estelar: Lunito (la primera mascota) guía al jugador nuevo paso a paso.
-- Bienvenida al entrar, tarjeta con Lunito animado que habla, objetivo, premio y progreso,
-- celebración con confeti al completar cada paso, guía en el mundo (rayo, anillo y distancia),
-- flecha en el borde de la pantalla y una mano que señala el botón del menú que hay que usar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Eco = require(ReplicatedStorage.Shared.Economy)
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Action") :: RemoteEvent
local rigsFolder = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("PetRigs")

local TOTAL = #Eco.TUTORIAL
local step = TOTAL + 1
local GOLD = Color3.fromRGB(255, 205, 80)
local WHITE = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui")
gui.Name = "Tutorial"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end
local function grad(p: Instance, a: Color3, b: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = 90
	g.Parent = p
	return g
end
local function text(parent: Instance, t: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.FredokaOne
	l.TextSize = size
	l.TextColor3 = color
	l.Text = t
	l.TextWrapped = true
	l.Parent = parent
	return l
end
local function outline(l: TextLabel, c: Color3?)
	local s = Instance.new("UIStroke")
	s.Color = c or Color3.fromRGB(20, 12, 40)
	s.Thickness = 1.6
	s.Parent = l
end
local function chip(parent: Instance, t: string, color: Color3): TextLabel
	local l = text(parent, t, 13, WHITE)
	l.TextWrapped = false
	l.BackgroundTransparency = 0
	l.BackgroundColor3 = color
	l.AutomaticSize = Enum.AutomaticSize.X
	l.Size = UDim2.fromOffset(0, 22)
	corner(l, 11)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 9)
	pad.PaddingRight = UDim.new(0, 9)
	pad.Parent = l
	outline(l)
	return l
end

-- ===== Lunito en 3D (retrato animado) =====
type Pose = { p: BasePart, rest: CFrame, joint: Vector3, bone: string }
local portraits: { { vp: ViewportFrame, bones: { Pose }, inv: CFrame, seed: number, talk: () -> boolean } } = {}
local function lunito(parent: Instance, talking: () -> boolean): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(190, 185, 220)
	vp.LightColor = WHITE
	vp.LightDirection = Vector3.new(-0.4, -1, -0.7)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	local rig = rigsFolder and rigsFolder:FindFirstChild("Common") :: Model?
	if not rig then return vp end
	local m = Instance.new("Model")
	local bones: { Pose } = {}
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest")
			local rs = p:GetAttribute("RestSize")
			local joint = p:GetAttribute("Joint")
			if typeof(rest) == "CFrame" then
				local c = p:Clone()
				for _, x in c:GetChildren() do
					if not x:IsA("SurfaceAppearance") and not x:IsA("Decal") then x:Destroy() end
				end
				c.Anchored = true
				c.CFrame = rest
				if typeof(rs) == "Vector3" then c.Size = rs end
				c.Parent = m
				table.insert(bones, { p = c, rest = rest, joint = if typeof(joint) == "Vector3" then joint else rest.Position, bone = c.Name })
			end
		end
	end
	m.Parent = vp
	local cf, size = m:GetBoundingBox()
	local inv = CFrame.new(-cf.Position)
	cam.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.15, size.Magnitude * 1.35), Vector3.new(0, size.Y * 0.1, 0))
	table.insert(portraits, { vp = vp, bones = bones, inv = inv, seed = math.random() * 10, talk = talking })
	return vp
end
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i = #portraits, 1, -1 do
		local P = portraits[i]
		if not P.vp.Parent then
			table.remove(portraits, i)
			continue
		end
		local holder = P.vp:FindFirstAncestorWhichIsA("GuiObject")
		if not holder or not (holder :: GuiObject).Visible then
			continue
		end
		local tt = t + P.seed
		local talking = P.talk()
		local base = CFrame.new(0, math.abs(math.sin(tt * 3)) * 0.12, 0) * CFrame.Angles(0, math.pi + math.sin(tt * 0.8) * 0.35, 0)
		for _, e in P.bones do
			local rot = CFrame.identity
			if e.bone == "Head" then
				rot = CFrame.Angles((if talking then math.sin(tt * 14) * 0.08 else 0) + math.sin(tt * 1.5) * 0.05, math.sin(tt * 0.9) * 0.2, math.sin(tt * 1.2) * 0.08)
			elseif e.bone == "EarL" or e.bone == "EarR" then
				local s = if e.bone == "EarL" then 1 else -1
				rot = CFrame.Angles(0, 0, s * (0.05 + math.max(0, math.sin(tt * 2.4)) ^ 4 * 0.4))
			elseif e.bone == "Tail" then
				rot = CFrame.Angles(0, math.sin(tt * 6) * 0.4, 0)
			end
			e.p.CFrame = base * P.inv * CFrame.new(e.joint) * rot * CFrame.new(-e.joint) * e.rest
		end
	end
end)

-- ===== Tarjeta de la guía =====
-- soporte transparente: el estilo general lo escala; la tarjeta adentro hace su propia animación
local holder = Instance.new("Frame")
holder.Name = "GuideHolder"
holder.AnchorPoint = Vector2.new(1, 0)
holder.Position = UDim2.new(1, -16, 0, 112)
holder.Size = UDim2.fromOffset(430, 200)
holder.BackgroundTransparency = 1
holder.Parent = gui
local card = Instance.new("Frame")
card.Name = "GuideCard"
card.AnchorPoint = Vector2.new(1, 0)
card.Position = UDim2.fromScale(1, 0)
card.Size = UDim2.fromScale(1, 1)
card.BackgroundColor3 = WHITE
card.Visible = false
corner(card, 18)
grad(card, Color3.fromRGB(64, 50, 130), Color3.fromRGB(24, 18, 52))
local cardStroke = Instance.new("UIStroke")
cardStroke.Color = GOLD
cardStroke.Thickness = 3
cardStroke.Parent = card
card.Parent = holder
local cardScale = Instance.new("UIScale")
cardScale.Parent = card

local portrait = Instance.new("Frame")
portrait.Position = UDim2.fromOffset(12, 14)
portrait.Size = UDim2.fromOffset(96, 96)
portrait.BackgroundColor3 = WHITE
corner(portrait, 48)
grad(portrait, Color3.fromRGB(150, 210, 255), Color3.fromRGB(90, 70, 190))
local ps = Instance.new("UIStroke")
ps.Color = GOLD
ps.Thickness = 3
ps.Parent = portrait
portrait.Parent = card
local nameTag = text(portrait, "Lunito", 13, Color3.fromRGB(40, 25, 10))
nameTag.AnchorPoint = Vector2.new(0.5, 0.5)
nameTag.Position = UDim2.new(0.5, 0, 1, 0)
nameTag.Size = UDim2.fromOffset(64, 20)
nameTag.BackgroundTransparency = 0
nameTag.BackgroundColor3 = GOLD
nameTag.ZIndex = 3
corner(nameTag, 10)

local typing = false
lunito(portrait, function() return typing end)

local celebrating = false
local header = text(card, "ENTRENAMIENTO ESTELAR", 13, GOLD)
header.Position = UDim2.fromOffset(122, 10)
header.Size = UDim2.new(1, -170, 0, 16)
header.TextXAlignment = Enum.TextXAlignment.Left
local objective = text(card, "", 21, WHITE)
objective.Position = UDim2.fromOffset(122, 28)
objective.Size = UDim2.new(1, -136, 0, 24)
objective.TextXAlignment = Enum.TextXAlignment.Left
objective.TextWrapped = false
objective.TextTruncate = Enum.TextTruncate.AtEnd
outline(objective)
local speech = text(card, "", 14, Color3.fromRGB(225, 220, 255), Enum.Font.GothamMedium)
speech.Position = UDim2.fromOffset(122, 56)
speech.Size = UDim2.new(1, -136, 0, 78)
speech.TextXAlignment = Enum.TextXAlignment.Left
speech.TextYAlignment = Enum.TextYAlignment.Top
local rewardRow = Instance.new("Frame")
rewardRow.Position = UDim2.fromOffset(12, 138)
rewardRow.Size = UDim2.new(1, -24, 0, 22)
rewardRow.BackgroundTransparency = 1
rewardRow.Parent = card
local rl = Instance.new("UIListLayout")
rl.FillDirection = Enum.FillDirection.Horizontal
rl.Padding = UDim.new(0, 6)
rl.VerticalAlignment = Enum.VerticalAlignment.Center
rl.Parent = rewardRow
local dotsRow = Instance.new("Frame")
dotsRow.Position = UDim2.fromOffset(12, 172)
dotsRow.Size = UDim2.new(1, -24, 0, 18)
dotsRow.BackgroundTransparency = 1
dotsRow.Parent = card
local dl = Instance.new("UIListLayout")
dl.FillDirection = Enum.FillDirection.Horizontal
dl.Padding = UDim.new(0, 6)
dl.VerticalAlignment = Enum.VerticalAlignment.Center
dl.Parent = dotsRow
local dots: { Frame } = {}
for i = 1, TOTAL do
	local d = Instance.new("Frame")
	d.LayoutOrder = i
	d.Size = UDim2.new(1 / TOTAL, -6, 0, 10)
	d.BackgroundColor3 = Color3.fromRGB(70, 60, 120)
	corner(d, 5)
	d.Parent = dotsRow
	table.insert(dots, d)
end

-- minimizar / abrir
local mini = Instance.new("TextButton")
mini.AnchorPoint = Vector2.new(1, 0)
mini.Position = UDim2.new(1, -10, 0, 8)
mini.Size = UDim2.fromOffset(30, 26)
mini.BackgroundColor3 = Color3.fromRGB(80, 66, 150)
mini.Text = "–"
mini.TextColor3 = WHITE
mini.Font = Enum.Font.FredokaOne
mini.TextSize = 20
corner(mini, 9)
mini.Parent = card
local pillBtn = Instance.new("TextButton")
pillBtn.AnchorPoint = Vector2.new(1, 0)
pillBtn.Position = UDim2.new(1, -16, 0, 112)
pillBtn.AutomaticSize = Enum.AutomaticSize.X
pillBtn.Size = UDim2.fromOffset(0, 36)
pillBtn.BackgroundColor3 = Color3.fromRGB(64, 50, 130)
pillBtn.TextColor3 = WHITE
pillBtn.Font = Enum.Font.FredokaOne
pillBtn.TextSize = 15
pillBtn.Visible = false
corner(pillBtn, 18)
local pst = Instance.new("UIStroke")
pst.Color = GOLD
pst.Thickness = 2.5
pst.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
pst.Parent = pillBtn
local ppad = Instance.new("UIPadding")
ppad.PaddingLeft = UDim.new(0, 14)
ppad.PaddingRight = UDim.new(0, 14)
ppad.Parent = pillBtn
pillBtn.Parent = gui
local minimized = false
mini.Activated:Connect(function()
	minimized = true
	card.Visible = false
	pillBtn.Visible = step <= TOTAL
end)
pillBtn.Activated:Connect(function()
	minimized = false
	pillBtn.Visible = false
	card.Visible = step <= TOTAL
end)

-- texto que se va escribiendo
local typeToken = 0
local function say(msg: string)
	typeToken += 1
	local my = typeToken
	typing = true
	speech.Text = msg
	speech.MaxVisibleGraphemes = 0
	task.spawn(function()
		local n = utf8.len(msg) or #msg
		for k = 1, n do
			if typeToken ~= my then return end
			speech.MaxVisibleGraphemes = k
			task.wait(0.018)
		end
		speech.MaxVisibleGraphemes = -1
		if typeToken == my then typing = false end
	end)
end

-- ===== Guía en el mundo =====
local anchor = Instance.new("Part")
anchor.Name = "TutorialTarget"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.one
anchor.Parent = workspace
local a1 = Instance.new("Attachment")
a1.Parent = anchor
local beam = Instance.new("Beam")
beam.Attachment1 = a1
beam.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 150, 220))
beam.Transparency = NumberSequence.new(0.1, 0.45)
beam.Width0 = 0.6
beam.Width1 = 0.6
beam.FaceCamera = true
beam.LightEmission = 1
beam.Segments = 24
beam.CurveSize0 = 6
beam.Enabled = false
beam.Parent = anchor
local ring = Instance.new("Part")
ring.Name = "TutorialRing"
ring.Shape = Enum.PartType.Cylinder
ring.Material = Enum.Material.Neon
ring.Color = GOLD
ring.Transparency = 0.35
ring.Anchored = true
ring.CanCollide = false
ring.CanQuery = false
ring.CanTouch = false
ring.CastShadow = false
ring.Size = Vector3.new(0.2, 10, 10)
local marker = Instance.new("BillboardGui")
marker.Size = UDim2.fromOffset(150, 80)
marker.StudsOffsetWorldSpace = Vector3.new(0, 8, 0)
marker.AlwaysOnTop = true
marker.LightInfluence = 0
marker.Enabled = false
marker.Parent = anchor
local mkIcon = text(marker, "☄", 30, WHITE)
mkIcon.Size = UDim2.new(1, 0, 0, 34)
outline(mkIcon)
local mkDist = text(marker, "", 18, GOLD)
mkDist.Position = UDim2.fromOffset(0, 34)
mkDist.Size = UDim2.new(1, 0, 0, 22)
outline(mkDist)
local mkArrow = text(marker, "▼", 20, GOLD)
mkArrow.Position = UDim2.fromOffset(0, 54)
mkArrow.Size = UDim2.new(1, 0, 0, 22)
outline(mkArrow)

-- flecha en el borde de la pantalla cuando el objetivo no se ve
local edge = text(gui, "➤", 40, GOLD)
edge.AnchorPoint = Vector2.new(0.5, 0.5)
edge.Size = UDim2.fromOffset(52, 52)
edge.Visible = false
outline(edge, Color3.fromRGB(60, 30, 0))

-- mano que señala el botón del menú
local hand = text(gui, "👆", 30, WHITE)
hand.Name = "TutorialHand"
hand.AnchorPoint = Vector2.new(0.5, 0)
hand.Size = UDim2.fromScale(0.55, 0.55)
hand.TextScaled = true
hand.Visible = false
hand.ZIndex = 10

local function myCorral(): Vector3?
	local zi = player:GetAttribute("ZooIndex")
	local zoos = workspace:FindFirstChild("Zoos")
	local z = zi and zoos and zoos:FindFirstChild("Zoo" .. tostring(zi))
	local c = z and z:GetAttribute("Center")
	return if typeof(c) == "Vector3" then c else nil
end

local function target(): Vector3?
	local t = Eco.TUTORIAL[step]
	if not t then return nil end
	local where = (t :: any).where
	if where == "zone" then
		local best, bd = nil, math.huge
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local folder = workspace:FindFirstChild("Meteors")
		if folder and root then
			for _, m in folder:GetChildren() do
				if m:GetAttribute("OwnerId") == player.UserId and m:GetAttribute("Landed") and not m:GetAttribute("Broken") then
					local d = (m:GetPivot().Position - root.Position).Magnitude
					if d < bd then best, bd = m:GetPivot().Position, d end
				end
			end
		end
		if best then return best end
		local c = myCorral()
		return if c then Vector3.new(c.X, 2, c.Z) + Vector3.new(c.X, 0, c.Z).Unit * 162 else nil
	elseif where == "corral" then
		return myCorral()
	elseif where == "armory" then
		local hub = workspace:FindFirstChild("Hub")
		local armory = hub and hub:FindFirstChild("Armory")
		return if armory then (armory :: Model):GetPivot().Position else nil
	end
	return nil
end

local function findButton(label: string): GuiButton?
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled then
			for _, b in g:GetChildren() do
				if b:IsA("TextButton") and b.Text == label and b.Visible then
					return b
				end
			end
		end
	end
	return nil
end

-- ===== Mostrar el paso actual =====
local pulseTarget: GuiButton? = nil
local function refresh()
	for i, d in dots do
		d.BackgroundColor3 = if i < step then GOLD elseif i == step then WHITE else Color3.fromRGB(70, 60, 120)
	end
	if step > TOTAL then
		card.Visible = false
		pillBtn.Visible = false
		beam.Enabled = false
		marker.Enabled = false
		ring.Parent = nil
		edge.Visible = false
		hand.Visible = false
		pulseTarget = nil
		return
	end
	local t = Eco.TUTORIAL[step] :: any
	header.Text = string.format("ENTRENAMIENTO ESTELAR  •  PASO %d DE %d", step, TOTAL)
	objective.Text = (t.icon or "⭐") .. "  " .. t.text
	say(t.guide or t.text)
	for _, c in rewardRow:GetChildren() do
		if c:IsA("TextLabel") then c:Destroy() end
	end
	text(rewardRow, "Premio:", 12, Color3.fromRGB(190, 180, 230), Enum.Font.GothamBold).Size = UDim2.fromOffset(52, 22)
	chip(rewardRow, "★ " .. Eco.format(t.coins), Color3.fromRGB(190, 140, 30))
	if t.egg then
		local r = Rarities.byId[t.egg]
		chip(rewardRow, "🥚 Huevo " .. r.name, r.color:Lerp(Color3.new(0, 0, 0), 0.3))
	end
	mkIcon.Text = t.icon or "⭐"
	pillBtn.Text = string.format("📍 %d/%d  %s  ▸", step, TOTAL, t.text)
	card.Visible = not minimized and not celebrating
	pillBtn.Visible = minimized and not celebrating
	pulseTarget = if t.button then findButton(t.button) else nil
end

-- ===== Bienvenida =====
local welcomeShown = false
local function welcome()
	if welcomeShown then return end
	welcomeShown = true
	local dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.fromRGB(8, 4, 20)
	dim.BackgroundTransparency = 1
	dim.ZIndex = 20
	dim.Parent = gui
	TweenService:Create(dim, TweenInfo.new(0.4), { BackgroundTransparency = 0.35 }):Play()
	local w = Instance.new("Frame")
	w.AnchorPoint = Vector2.new(0.5, 0.5)
	w.Position = UDim2.fromScale(0.5, 0.5)
	w.Size = UDim2.fromOffset(600, 360)
	w.BackgroundColor3 = WHITE
	w.ZIndex = 21
	corner(w, 24)
	grad(w, Color3.fromRGB(70, 54, 150), Color3.fromRGB(22, 16, 48))
	local ws = Instance.new("UIStroke")
	ws.Color = GOLD
	ws.Thickness = 4
	ws.Parent = w
	w.Parent = dim
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = w
	TweenService:Create(sc, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	for k = 1, 24 do
		local st = Instance.new("Frame")
		local sz = 2 + (k % 3)
		st.AnchorPoint = Vector2.new(0.5, 0.5)
		st.Position = UDim2.fromScale(((k * 53) % 100) / 100, ((k * 37) % 100) / 100)
		st.Size = UDim2.fromOffset(sz, sz)
		st.BackgroundColor3 = WHITE
		st.BackgroundTransparency = 0.4 + (k % 3) * 0.15
		st.BorderSizePixel = 0
		st.ZIndex = 21
		corner(st, 3)
		st.Parent = w
	end
	local pf = Instance.new("Frame")
	pf.Position = UDim2.fromOffset(28, 28)
	pf.Size = UDim2.fromOffset(170, 170)
	pf.BackgroundColor3 = WHITE
	pf.ZIndex = 22
	corner(pf, 85)
	grad(pf, Color3.fromRGB(150, 210, 255), Color3.fromRGB(90, 70, 190))
	local pfs = Instance.new("UIStroke")
	pfs.Color = GOLD
	pfs.Thickness = 4
	pfs.Parent = pf
	pf.Parent = w
	local talking = true
	local vp = lunito(pf, function() return talking end)
	vp.ZIndex = 23
	local t1 = text(w, "¡Bienvenido a Starfall Zoo!", 32, WHITE)
	t1.Position = UDim2.fromOffset(214, 30)
	t1.Size = UDim2.new(1, -236, 0, 40)
	t1.TextXAlignment = Enum.TextXAlignment.Left
	t1.ZIndex = 22
	outline(t1, Color3.fromRGB(50, 25, 100))
	local t2 = text(w, "Soy Lunito, tu primera mascota. Te voy a enseñar a ser el mejor cuidador de criaturas del espacio. ¡Es muy fácil!", 15, Color3.fromRGB(225, 220, 255), Enum.Font.GothamMedium)
	t2.Position = UDim2.fromOffset(214, 76)
	t2.Size = UDim2.new(1, -236, 0, 64)
	t2.TextXAlignment = Enum.TextXAlignment.Left
	t2.TextYAlignment = Enum.TextYAlignment.Top
	t2.ZIndex = 22
	local stepsRow = Instance.new("Frame")
	stepsRow.Position = UDim2.fromOffset(214, 146)
	stepsRow.Size = UDim2.new(1, -236, 0, 64)
	stepsRow.BackgroundTransparency = 1
	stepsRow.ZIndex = 22
	stepsRow.Parent = w
	local sl = Instance.new("UIListLayout")
	sl.FillDirection = Enum.FillDirection.Horizontal
	sl.Padding = UDim.new(0, 8)
	sl.Parent = stepsRow
	for i, s in { { "☄", "Rompe\nmeteoritos" }, { "🥚", "Incuba\nlos huevos" }, { "🐾", "Tus mascotas\nte dan ★" } } do
		local b = Instance.new("Frame")
		b.LayoutOrder = i
		b.Size = UDim2.new(1 / 3, -6, 1, 0)
		b.BackgroundColor3 = Color3.fromRGB(40, 32, 84)
		b.ZIndex = 22
		corner(b, 12)
		b.Parent = stepsRow
		local ic = text(b, s[1], 22, WHITE)
		ic.Size = UDim2.new(1, 0, 0, 28)
		ic.ZIndex = 23
		local tx = text(b, s[2], 11, Color3.fromRGB(220, 215, 255))
		tx.Position = UDim2.fromOffset(0, 28)
		tx.Size = UDim2.new(1, 0, 0, 32)
		tx.ZIndex = 23
	end
	local rewardNote = text(w, "Completa el entrenamiento y gana más de ★20.000 y dos huevos raros", 14, GOLD)
	rewardNote.Position = UDim2.fromOffset(28, 222)
	rewardNote.Size = UDim2.new(1, -56, 0, 22)
	rewardNote.ZIndex = 22
	outline(rewardNote)
	local go = Instance.new("TextButton")
	go.AnchorPoint = Vector2.new(0.5, 1)
	go.Position = UDim2.new(0.5, 0, 1, -24)
	go.Size = UDim2.fromOffset(260, 64)
	go.BackgroundColor3 = GOLD
	go.Text = "¡Empezar!"
	go.TextColor3 = Color3.fromRGB(60, 35, 5)
	go.Font = Enum.Font.FredokaOne
	go.TextSize = 28
	go.ZIndex = 22
	corner(go, 18)
	grad(go, WHITE, Color3.fromRGB(230, 170, 60))
	local gs = Instance.new("UIStroke")
	gs.Color = WHITE
	gs.Thickness = 3
	gs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	gs.Parent = go
	go.Parent = w
	task.delay(2.5, function() talking = false end)
	go.Activated:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.5 }):Play()
		TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		task.delay(0.3, function()
			dim:Destroy()
			refresh()
			cardScale.Scale = 0.6
			TweenService:Create(cardScale, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end)
	end)
end

-- ===== Celebración con confeti =====
local CONFETTI = { Color3.fromRGB(255, 205, 80), Color3.fromRGB(255, 110, 170), Color3.fromRGB(110, 200, 255), Color3.fromRGB(130, 240, 150), Color3.fromRGB(200, 140, 255) }
local function confetti(count: number)
	for _ = 1, count do
		local c = Instance.new("Frame")
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.3, 0.42)
		c.Size = UDim2.fromOffset(math.random(8, 14), math.random(5, 9))
		c.BackgroundColor3 = CONFETTI[math.random(1, #CONFETTI)]
		c.BorderSizePixel = 0
		c.Rotation = math.random(0, 360)
		c.ZIndex = 30
		c.Parent = gui
		local dur = 1.4 + math.random() * 0.9
		TweenService:Create(c, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.9, 0.95 + math.random() * 0.1),
			Rotation = c.Rotation + math.random(-540, 540),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(dur, function() c:Destroy() end)
	end
end

local function celebrate(n: any)
	local done = Eco.TUTORIAL[n.done] :: any
	local final = n.finished == true
	local pop = Instance.new("Frame")
	pop.AnchorPoint = Vector2.new(0.5, 0.5)
	pop.Position = UDim2.fromScale(0.5, 0.32)
	pop.Size = UDim2.fromOffset(if final then 520 else 440, if final then 200 else 170)
	pop.BackgroundColor3 = WHITE
	pop.ZIndex = 25
	corner(pop, 22)
	grad(pop, if final then Color3.fromRGB(255, 200, 90) else Color3.fromRGB(80, 200, 130), Color3.fromRGB(24, 18, 52))
	local st = Instance.new("UIStroke")
	st.Color = if final then GOLD else Color3.fromRGB(130, 240, 150)
	st.Thickness = 4
	st.Parent = pop
	pop.Parent = gui
	local sc = Instance.new("UIScale")
	sc.Scale = 0.3
	sc.Parent = pop
	TweenService:Create(sc, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local h = text(pop, if final then "🏆 ¡Entrenamiento completo!" else "✔ ¡Paso completado!", if final then 32 else 28, WHITE)
	h.Position = UDim2.fromOffset(0, 16)
	h.Size = UDim2.new(1, 0, 0, 38)
	h.ZIndex = 26
	outline(h, Color3.fromRGB(20, 40, 20))
	local sub = text(pop, if final then "¡Ya eres un cuidador estelar! Sigue con las Misiones de cada día." else (done and done.text or ""), 15, Color3.fromRGB(230, 255, 235), Enum.Font.GothamBold)
	sub.Position = UDim2.fromOffset(20, 58)
	sub.Size = UDim2.new(1, -40, 0, 40)
	sub.ZIndex = 26
	local coins = text(pop, "+★0", 30, GOLD)
	coins.Position = UDim2.fromOffset(0, if final then 108 else 100)
	coins.Size = UDim2.new(1, 0, 0, 36)
	coins.ZIndex = 26
	outline(coins, Color3.fromRGB(70, 40, 0))
	if n.egg then
		local r = Rarities.byId[n.egg]
		local e = text(pop, "🥚 + Huevo " .. r.name .. " en tu mochila", 15, r.color:Lerp(WHITE, 0.4))
		e.Position = UDim2.fromOffset(0, if final then 146 else 136)
		e.Size = UDim2.new(1, 0, 0, 22)
		e.ZIndex = 26
		outline(e)
	end
	task.spawn(function()
		local total = n.coins or 0
		for k = 1, 20 do
			coins.Text = "+★" .. Eco.format(math.floor(total * k / 20))
			task.wait(0.03)
		end
	end)
	confetti(if final then 90 else 45)
	task.delay(if final then 3.6 else 2.4, function()
		TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.2 }):Play()
		task.delay(0.26, function() pop:Destroy() end)
	end)
end

-- ===== Eventos del servidor =====
local firstState = true
stateRemote.OnClientEvent:Connect(function(s: any)
	if typeof(s.tut) ~= "number" then return end
	if firstState then
		firstState = false
		step = s.tut
		if step == 1 then
			task.delay(1.5, welcome)
		else
			refresh()
		end
		return
	end
	if s.tut ~= step then
		step = s.tut
		refresh()
	end
end)

notifyRemote.OnClientEvent:Connect(function(n: any)
	if n.kind ~= "tut" then return end
	celebrate(n)
	celebrating = true
	card.Visible = false
	pillBtn.Visible = false
	task.delay(if n.finished then 3.8 else 2.6, function()
		celebrating = false
		refresh()
		if step <= TOTAL then
			cardScale.Scale = 0.7
			TweenService:Create(cardScale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
end)

-- paso "abre el Índice": avisar al servidor cuando se abre
task.spawn(function()
	local panel = player.PlayerGui:WaitForChild("PetGui", 30)
	local idx = panel and panel:FindFirstChild("IndexPanel", true) :: GuiObject?
	if idx then
		idx:GetPropertyChangedSignal("Visible"):Connect(function()
			if idx.Visible and step == 4 then
				actionRemote:FireServer({ a = "tutIndex" })
			end
		end)
	end
end)

-- ===== Bucle: rayo, anillo, distancia, flecha del borde y mano =====
local t0 = 0
RunService.RenderStepped:Connect(function(dt)
	t0 += dt
	if step > TOTAL then return end
	cardStroke.Transparency = 0.15 + 0.45 * (0.5 + 0.5 * math.sin(t0 * 4))
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = target()
	if root and pos then
		anchor.Position = pos
		local dist = (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
		local far = dist > 14
		local a0 = root:FindFirstChild("TutorialAtt") :: Attachment?
		if not a0 then
			a0 = Instance.new("Attachment")
			a0.Name = "TutorialAtt"
			a0.Position = Vector3.new(0, -1.5, 0)
			a0.Parent = root
		end
		beam.Attachment0 = a0
		beam.Enabled = far
		beam.TextureSpeed = 1
		marker.Enabled = true
		mkDist.Text = if far then string.format("%d m", math.floor(dist)) else "¡Aquí!"
		mkArrow.Position = UDim2.fromOffset(0, 54 + math.abs(math.sin(t0 * 4)) * 6)
		ring.Parent = workspace
		local k = 0.5 + 0.5 * math.sin(t0 * 3)
		local d = 8 + k * 3
		ring.Size = Vector3.new(0.2, d, d)
		ring.Transparency = 0.25 + k * 0.4
		ring.CFrame = CFrame.new(pos.X, pos.Y - 0.3, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
		local sp, onScreen = camera:WorldToViewportPoint(pos)
		local vs = camera.ViewportSize
		if onScreen and sp.X > 0 and sp.X < vs.X and sp.Y > 0 and sp.Y < vs.Y then
			edge.Visible = false
		else
			local c = vs / 2
			local dir = Vector2.new(sp.X, sp.Y) - c
			if sp.Z < 0 then dir = -dir end
			if dir.Magnitude < 1 then dir = Vector2.new(0, 1) end
			dir = dir.Unit
			local m = math.min((c.X - 50) / math.max(math.abs(dir.X), 1e-3), (c.Y - 50) / math.max(math.abs(dir.Y), 1e-3))
			local p = c + dir * m
			edge.Position = UDim2.fromOffset(p.X, p.Y)
			edge.Rotation = math.deg(math.atan2(dir.Y, dir.X))
			edge.Visible = true
		end
	else
		beam.Enabled = false
		marker.Enabled = false
		ring.Parent = nil
		edge.Visible = false
	end
	if pulseTarget == nil or not pulseTarget.Parent then
		local t = Eco.TUTORIAL[step] :: any
		pulseTarget = if t and t.button then findButton(t.button) else nil
	end
	if pulseTarget and pulseTarget.Parent then
		local st = pulseTarget:FindFirstChild("TutorialGlow") :: UIStroke?
		if not st then
			st = Instance.new("UIStroke")
			st.Name = "TutorialGlow"
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Color = GOLD
			st.Thickness = 5
			st.Parent = pulseTarget
		end
		st.Transparency = 0.5 - 0.5 * math.sin(t0 * 6)
		-- la mano va pegada al botón (así lo sigue aunque la interfaz cambie de tamaño)
		if hand.Parent ~= pulseTarget then
			hand.Parent = pulseTarget
		end
		hand.Position = UDim2.new(0.78, 0, 0.55 + math.abs(math.sin(t0 * 5)) * 0.12, 0)
		hand.Visible = true
	else
		if hand.Parent ~= gui then
			hand.Parent = gui
		end
		hand.Visible = false
	end
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") then
			for _, b in g:GetChildren() do
				local st = b:FindFirstChild("TutorialGlow")
				if st and b ~= pulseTarget then st:Destroy() end
			end
		end
	end
end)
