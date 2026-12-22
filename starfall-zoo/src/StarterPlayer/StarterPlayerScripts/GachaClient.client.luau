--!strict
-- Aperturas estilo caja (gacha): una tira de premios que pasa corriendo, frena poco a poco con
-- un "clic" en cada casilla y se detiene en lo que te tocó. Se usa al nacer cada huevo
-- (las especies de ese huevo con su probabilidad) y en la Ruleta estelar. También muestra el
-- premio semanal con confeti.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local Eco = require(ReplicatedStorage.Shared.Economy)
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local PrizeArt = require(ReplicatedStorage.Shared.PrizeArt)
local Kit = require(ReplicatedStorage.Shared.UiKit)
local notifyRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify") :: RemoteEvent
local assets = ReplicatedStorage:WaitForChild("Assets")

local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 80)
local DARK = Color3.fromRGB(16, 12, 36)
local RANK_COLORS = { Color3.fromRGB(110, 165, 255), Color3.fromRGB(190, 110, 255), Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 90, 120) }
local TIER_COLORS = { Color3.fromRGB(150, 160, 190), Color3.fromRGB(110, 165, 255), Color3.fromRGB(190, 110, 255), Color3.fromRGB(255, 110, 190), Color3.fromRGB(255, 200, 60), Color3.fromRGB(255, 90, 70) }

local gui = Instance.new("ScreenGui")
gui.Name = "Gacha"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 20
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end
local function grad(p: Instance, a: Color3, b: Color3, rot: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rot or 90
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
local function outline(l: TextLabel, c: Color3?, th: number?)
	local s = Instance.new("UIStroke")
	s.Color = c or Color3.fromRGB(15, 8, 30)
	s.Thickness = th or 2
	s.Parent = l
end

-- ===== Sonidos (clic seco en cada casilla y campana según lo raro que salga) =====
local TICKS = { "rbxassetid://94168405086729", "rbxassetid://95053890471316", "rbxassetid://94467662542102" }
local CHIMES = { "rbxassetid://81200237742121", "rbxassetid://124959903033615", "rbxassetid://92611261051170", "rbxassetid://85343009717356", "rbxassetid://81975878080511" }
local tickPool: { Sound } = {}
for i = 1, 6 do
	local s = Instance.new("Sound")
	s.SoundId = TICKS[(i - 1) % #TICKS + 1]
	s.Volume = 0.45
	s.Parent = gui
	tickPool[i] = s
end
local chimeSounds: { Sound } = {}
for i, id in CHIMES do
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = 0.6
	s.Parent = gui
	chimeSounds[i] = s
end
local tickN = 0
local function tick()
	tickN += 1
	local s = tickPool[(tickN - 1) % #tickPool + 1]
	s.PlaybackSpeed = 0.95 + math.random() * 0.1
	s.TimePosition = 0
	s:Play()
end
local function chime(level: number)
	local s = chimeSounds[math.clamp(level, 1, #chimeSounds)]
	s.TimePosition = 0
	s:Play()
end

-- ===== Modelos =====
local function petModel(key: string): Model?
	local rigs = assets:FindFirstChild("PetRigs")
	local rig = rigs and rigs:FindFirstChild(key)
	if not rig then return nil end
	local m = Instance.new("Model")
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest")
			local rs = p:GetAttribute("RestSize")
			local c = p:Clone()
			for _, x in c:GetChildren() do
				if not x:IsA("SurfaceAppearance") and not x:IsA("Decal") then x:Destroy() end
			end
			c.Anchored = true
			if typeof(rest) == "CFrame" then c.CFrame = rest end
			if typeof(rs) == "Vector3" then c.Size = rs end
			c.Parent = m
		end
	end
	return m
end
local function eggModel(rarityId: string): Model?
	local eggs = assets:FindFirstChild("Eggs")
	local src = eggs and eggs:FindFirstChild(rarityId)
	if not (src and src:IsA("BasePart")) then return nil end
	local m = Instance.new("Model")
	local c = src:Clone()
	c.Anchored = true
	c.Parent = m
	return m
end
-- vista 3D (mirando a la cámara, un poco de lado); spin = gira despacio y rebota
local spinning: { { m: Model, t: number } } = {}
local function view(parent: Instance, model: Model?, zoom: number, spin: boolean?): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(190, 185, 220)
	vp.LightColor = WHITE
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	if model then
		local cf, size = model:GetBoundingBox()
		model.WorldPivot = cf
		model:PivotTo(CFrame.Angles(0, math.pi + 0.55, 0))
		model.Parent = vp
		local r = size.Magnitude
		cam.CFrame = CFrame.lookAt(Vector3.new(0, r * 0.2, r * 1.7 * zoom), Vector3.zero)
		if spin then
			table.insert(spinning, { m = model, t = 0 })
		end
	end
	return vp
end
RunService.RenderStepped:Connect(function(dt)
	for i = #spinning, 1, -1 do
		local s = spinning[i]
		if not s.m.Parent then
			table.remove(spinning, i)
		else
			s.t += dt
			s.m:PivotTo(CFrame.new(0, math.abs(math.sin(s.t * 3)) * 0.25, 0) * CFrame.Angles(0, math.pi + s.t * 1.2, 0))
		end
	end
end)

-- ===== Confeti y destello =====
local CONFETTI = { Color3.fromRGB(255, 205, 80), Color3.fromRGB(255, 110, 170), Color3.fromRGB(110, 200, 255), Color3.fromRGB(130, 240, 150), Color3.fromRGB(200, 140, 255) }
local function confetti(count: number, z: number)
	for _ = 1, count do
		local c = Instance.new("Frame")
		c.AnchorPoint = Vector2.new(0.5, 0.5)
		c.Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.4, 0.45)
		c.Size = UDim2.fromOffset(math.random(8, 15), math.random(5, 9))
		c.BackgroundColor3 = CONFETTI[math.random(1, #CONFETTI)]
		c.BorderSizePixel = 0
		c.Rotation = math.random(0, 360)
		c.ZIndex = z
		c.Parent = gui
		local dur = 1.5 + math.random() * 1.0
		TweenService:Create(c, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 1.0, 1.05),
			Rotation = c.Rotation + math.random(-600, 600),
			BackgroundTransparency = 1,
		}):Play()
		task.delay(dur, function() c:Destroy() end)
	end
end
local function flash(color: Color3, z: number)
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(1, 1)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0.25
	f.ZIndex = z
	f.Parent = gui
	TweenService:Create(f, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
	task.delay(0.65, function() f:Destroy() end)
end

-- ===== La tira (reel) =====
export type Tile = { key: string?, egg: string?, art: string?, icon: string?, label: string, color: Color3, mut: string? }
type Spec = {
	title: string,
	titleColor: Color3,
	tiles: { Tile },
	win: number,
	result: { title: string, sub: string, color: Color3, badge: string?, big: boolean, model: Model?, icon: string?, art: string? },
	level: number?, -- 1..5: qué campana suena al final
	onDone: (() -> ())?,
}

local TILE, GAP = 150, 10
local queue: { Spec } = {}
local busy = false

local function makeTile(parent: Instance, t: Tile, i: number): Frame
	local f = Instance.new("Frame")
	f.Name = "Tile" .. i
	f.Size = UDim2.fromOffset(TILE, 172)
	f.Position = UDim2.fromOffset((i - 1) * (TILE + GAP), 9)
	f.BackgroundColor3 = t.color:Lerp(DARK, 0.6)
	corner(f, 14)
	grad(f, WHITE, Color3.fromRGB(120, 110, 160))
	local st = Instance.new("UIStroke")
	st.Color = t.color
	st.Thickness = 2
	st.Parent = f
	f.Parent = parent
	local glow = Instance.new("Frame")
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.42)
	glow.Size = UDim2.fromOffset(110, 110)
	glow.BackgroundColor3 = t.color
	glow.BackgroundTransparency = 0.6
	corner(glow, 55)
	glow.Parent = f
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.fromOffset(6, 6)
	holder.Size = UDim2.new(1, -12, 1, -48)
	holder.Parent = f
	if t.key then
		view(holder, petModel(t.key), 0.8)
	elseif t.art then
		PrizeArt.view(holder, t.art)
	elseif t.egg then
		view(holder, eggModel(t.egg), 1.0)
	else
		if Kit.iconFor(t.icon) then
			Kit.icon(holder, t.icon, 90)
		else
			local ic = text(holder, t.icon or "?", 60, WHITE)
			ic.Size = UDim2.fromScale(1, 1)
			outline(ic, t.color:Lerp(Color3.new(0, 0, 0), 0.5), 3)
		end
	end
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.Size = UDim2.new(1, 0, 0, 40)
	bar.BackgroundColor3 = t.color
	corner(bar, 14)
	bar.Parent = f
	local name = text(bar, t.label, 15, WHITE)
	name.Size = UDim2.fromScale(1, 1)
	outline(name)
	if t.mut then
		local mt = text(f, "✦ " .. t.mut, 13, WHITE)
		mt.Position = UDim2.fromOffset(6, 6)
		mt.Size = UDim2.new(1, -12, 0, 18)
		mt.BackgroundTransparency = 0
		mt.BackgroundColor3 = Color3.fromRGB(255, 80, 160)
		corner(mt, 9)
	end
	return f
end

local function play(spec: Spec)
	busy = true
	local Z = 50
	local vs = camera.ViewportSize
	local winW = math.min(980, vs.X - 40)
	local dim = Instance.new("TextButton") -- bloquea los clics de atrás
	dim.Text = ""
	dim:SetAttribute("Polished", true) -- sin el brillo de botón (se veía una franja enorme arriba)
	dim.AutoButtonColor = false
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.fromRGB(6, 3, 18)
	dim.BackgroundTransparency = 1
	dim.ZIndex = Z
	dim.Parent = gui
	TweenService:Create(dim, TweenInfo.new(0.3), { BackgroundTransparency = 0.25 }):Play()

	local title = text(dim, spec.title, 40, spec.titleColor)
	title.AnchorPoint = Vector2.new(0.5, 1)
	title.Position = UDim2.new(0.5, 0, 0.5, -120)
	title.Size = UDim2.fromOffset(900, 50)
	title.ZIndex = Z + 1
	outline(title, Color3.new(0, 0, 0), 3)

	local window = Instance.new("Frame")
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(winW, 190)
	window.BackgroundColor3 = DARK
	window.ClipsDescendants = true
	window.ZIndex = Z + 1
	corner(window, 18)
	local ws = Instance.new("UIStroke")
	ws.Color = spec.titleColor
	ws.Thickness = 4
	ws.Parent = window
	window.Parent = dim
	local strip = Instance.new("Frame")
	strip.BackgroundTransparency = 1
	strip.Size = UDim2.fromOffset(#spec.tiles * (TILE + GAP), 190)
	strip.ZIndex = Z + 2
	strip.Parent = window
	local tiles: { Frame } = {}
	if #spec.tiles > 1 then
		for i, t in spec.tiles do
			tiles[i] = makeTile(strip, t, i)
		end
	end
	-- sombras en los bordes
	for _, side in { 0, 1 } do
		local sh = Instance.new("Frame")
		sh.AnchorPoint = Vector2.new(side, 0)
		sh.Position = UDim2.fromScale(side, 0)
		sh.Size = UDim2.new(0.22, 0, 1, 0)
		sh.BackgroundColor3 = DARK
		sh.BorderSizePixel = 0
		sh.ZIndex = Z + 8
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new(if side == 0 then 0 else 1, if side == 0 then 1 else 0)
		g.Parent = sh
		sh.Parent = window
	end
	-- marcador del centro
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.fromScale(0.5, 0)
	line.Size = UDim2.new(0, 4, 1, 0)
	line.BackgroundColor3 = GOLD
	line.BorderSizePixel = 0
	line.ZIndex = Z + 9
	line.Parent = window
	local markers = {}
	for _, top in { true, false } do
		local tri = text(dim, if top then "▼" else "▲", 34, GOLD)
		tri.AnchorPoint = Vector2.new(0.5, if top then 1 else 0)
		tri.Position = UDim2.new(0.5, 0, 0.5, if top then -92 else 92)
		tri.Size = UDim2.fromOffset(40, 36)
		tri.ZIndex = Z + 9
		outline(tri, Color3.fromRGB(80, 50, 0), 2)
		table.insert(markers, tri)
	end

	local skip = Instance.new("TextButton")
	skip.AnchorPoint = Vector2.new(0.5, 0)
	skip.Position = UDim2.new(0.5, 0, 0.5, 140)
	skip.Size = UDim2.fromOffset(160, 44)
	skip.BackgroundColor3 = Color3.fromRGB(60, 50, 110)
	skip.Text = "Saltar"
	skip.TextColor3 = WHITE
	skip.Font = Enum.Font.FredokaOne
	skip.TextSize = 18
	skip.ZIndex = Z + 3
	corner(skip, 12)
	skip.Parent = dim

	-- posición final: el centro del ganador bajo la línea (con un poquito de azar)
	local stepW = TILE + GAP
	local jitter = (math.random() - 0.5) * TILE * 0.7
	local startX = winW / 2 - TILE / 2
	local endX = winW / 2 - ((spec.win - 1) * stepW + TILE / 2) + jitter
	local pos = Instance.new("NumberValue")
	pos.Value = startX
	strip.Position = UDim2.fromOffset(startX, 0)
	local lastIdx = 0
	pos.Changed:Connect(function(x)
		strip.Position = UDim2.fromOffset(x, 0)
		local idx = math.floor((winW / 2 - x) / stepW) + 1
		if idx ~= lastIdx then
			lastIdx = idx
			tick()
			local tf = tiles[idx]
			if tf then
				local sc = tf:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
				sc.Scale = 1.06
				sc.Parent = tf
				TweenService:Create(sc, TweenInfo.new(0.15), { Scale = 1 }):Play()
			end
		end
	end)
	local tween = TweenService:Create(pos, TweenInfo.new(6.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Value = endX })
	local finished = false
	local function finish()
		if finished then return end
		finished = true
		tween:Cancel()
		if #spec.tiles > 1 then
			pos.Value = endX
		end
		skip.Visible = false
		-- ganador: crece, brilla y se revela
		local wt = tiles[spec.win]
		if wt then
			local sc = wt:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			sc.Parent = wt
			sc.Scale = 1
			TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.12 }):Play()
			local st = wt:FindFirstChildOfClass("UIStroke")
			if st then
				st.Thickness = 5
				st.Color = WHITE
			end
			task.wait(0.7)
		end
		local R = spec.result
		flash(R.color, Z + 20)
		chime(spec.level or (if R.big then 4 else 2))
		-- tarjeta del resultado
		local card = Instance.new("Frame")
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromScale(0.5, 0.5)
		card.Size = UDim2.fromOffset(520, 420)
		card.BackgroundColor3 = WHITE
		card.ZIndex = Z + 12
		corner(card, 26)
		grad(card, R.color:Lerp(WHITE, 0.15), DARK)
		local cs = Instance.new("UIStroke")
		cs.Color = R.color
		cs.Thickness = 5
		cs.Parent = card
		card.Parent = dim
		local csc = Instance.new("UIScale")
		csc.Scale = 0.2
		csc.Parent = card
		TweenService:Create(csc, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		window.Visible = false
		title.Visible = false
		for _, m in markers do
			m.Visible = false
		end
		-- rayos que giran detrás
		local rays = Instance.new("Frame")
		rays.AnchorPoint = Vector2.new(0.5, 0.5)
		rays.Position = UDim2.fromScale(0.5, 0.36)
		rays.Size = UDim2.fromOffset(460, 460)
		rays.BackgroundTransparency = 1
		rays.ZIndex = Z + 12
		rays.Parent = card
		for k = 0, 7 do
			local ray = Instance.new("Frame")
			ray.AnchorPoint = Vector2.new(0.5, 0.5)
			ray.Position = UDim2.fromScale(0.5, 0.5)
			ray.Size = UDim2.new(0, 40, 1, 0)
			ray.Rotation = k * 22.5
			ray.BackgroundColor3 = WHITE
			ray.BackgroundTransparency = 0.82
			ray.BorderSizePixel = 0
			ray.ZIndex = Z + 12
			ray.Parent = rays
		end
		local spinConn = RunService.RenderStepped:Connect(function(dt)
			rays.Rotation += dt * 30
		end)
		local stage = Instance.new("Frame")
		stage.AnchorPoint = Vector2.new(0.5, 0.5)
		stage.Position = UDim2.fromScale(0.5, 0.36)
		stage.Size = UDim2.fromOffset(240, 240)
		stage.BackgroundTransparency = 1
		stage.ZIndex = Z + 13
		stage.Parent = card
		if R.model then
			local vp = view(stage, R.model, 0.75, true)
			vp.ZIndex = Z + 13
		elseif R.art and PrizeArt.image(R.art) then
			local im = PrizeArt.view(stage, R.art)
			im.ZIndex = Z + 13
			task.spawn(function()
				while im.Parent do
					local t = os.clock()
					im.Position = UDim2.fromScale(0.5, 0.5 - math.abs(math.sin(t * 3)) * 0.05)
					im.Rotation = math.sin(t * 2) * 6
					task.wait()
				end
			end)
		else
			if Kit.iconFor(R.icon) then
				local ic = Kit.icon(stage, R.icon, 200)
				ic.ZIndex = Z + 13
			else
				local ic = text(stage, R.icon or "★", 120, WHITE)
				ic.Size = UDim2.fromScale(1, 1)
				ic.ZIndex = Z + 13
				outline(ic, R.color:Lerp(Color3.new(0, 0, 0), 0.5), 4)
			end
		end
		if R.badge then
			local b = text(card, R.badge, 20, Color3.fromRGB(40, 20, 0))
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Position = UDim2.new(0.5, 0, 0, 22)
			b.Size = UDim2.fromOffset(240, 34)
			b.BackgroundTransparency = 0
			b.BackgroundColor3 = GOLD
			b.Rotation = -4
			b.ZIndex = Z + 15
			corner(b, 17)
			local bsc = Instance.new("UIScale")
			bsc.Parent = b
			task.spawn(function()
				while b.Parent do
					bsc.Scale = 1 + math.abs(math.sin(os.clock() * 5)) * 0.08
					task.wait()
				end
			end)
		end
		local rt = text(card, R.title, 34, WHITE)
		rt.Position = UDim2.new(0, 10, 0, 268)
		rt.Size = UDim2.new(1, -20, 0, 42)
		rt.ZIndex = Z + 14
		outline(rt, Color3.new(0, 0, 0), 3)
		local rs = text(card, R.sub, 17, R.color:Lerp(WHITE, 0.4))
		rs.Position = UDim2.new(0, 10, 0, 312)
		rs.Size = UDim2.new(1, -20, 0, 26)
		rs.ZIndex = Z + 14
		outline(rs)
		local ok = Instance.new("TextButton")
		ok.AnchorPoint = Vector2.new(0.5, 1)
		ok.Position = UDim2.new(0.5, 0, 1, -18)
		ok.Size = UDim2.fromOffset(220, 54)
		ok.BackgroundColor3 = GOLD
		ok.Text = "¡Genial!"
		ok.TextColor3 = Color3.fromRGB(60, 35, 5)
		ok.Font = Enum.Font.FredokaOne
		ok.TextSize = 24
		ok.ZIndex = Z + 14
		corner(ok, 16)
		ok.Parent = card
		if R.big then
			confetti(110, Z + 18)
			task.delay(0.4, function() confetti(60, Z + 18) end)
		else
			confetti(45, Z + 18)
		end
		local closed = false
		local function close()
			if closed then return end
			closed = true
			spinConn:Disconnect()
			if spec.onDone then
				task.spawn(spec.onDone)
			end
			TweenService:Create(csc, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.2 }):Play()
			TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			task.delay(0.26, function()
				dim:Destroy()
				pos:Destroy()
				busy = false
			end)
		end
		ok.Activated:Connect(close)
		task.delay(if R.big then 9 else 6, close)
	end
	skip.Activated:Connect(function()
		task.spawn(finish)
	end)
	if #spec.tiles <= 1 then
		window.Visible = false
		task.spawn(finish)
		return
	end
	tween:Play()
	tween.Completed:Connect(function()
		task.spawn(finish)
	end)
end

task.spawn(function()
	while true do
		task.wait(0.2)
		if not busy and #queue > 0 then
			local spec = table.remove(queue, 1)
			if spec then
				play(spec)
			end
		end
	end
end)

-- ===== Huevo: la tira con las especies de ese huevo =====
local MUT_LIST = {}
for id, m in Eco.MUT_BY_ID do
	table.insert(MUT_LIST, { id = id, m = m })
end

local function hatchSpec(n: any): Spec?
	local r = Rarities.byId[n.r]
	if not r then return nil end
	local list = Rarities.speciesList(r.id)
	-- huevo de evento: la tira muestra los animales del evento
	local evWin = type(n.sp) == "string" and string.sub(n.sp, 1, 5) == "Xmas_"
	if evWin then
		list = {}
		for _, s in Eco.EVENT.species do
			local e = Rarities.species(s.key) :: any
			if e then
				table.insert(list, { key = e.key, creature = e.creature, species = e.species, desc = e.desc, chance = s.chance, mult = e.mult })
			end
		end
	end
	local rankOf: { [string]: number } = {}
	for i, e in list do
		rankOf[e.key] = i
	end
	local function rankColor(i: number): Color3
		if #list == 1 then return r.color end
		return RANK_COLORS[math.min(i + (if #list == 2 then 1 else 0), 3)]
	end
	local function pick(): any
		local x = math.random()
		for _, e in list do
			x -= (e :: any).chance or 0
			if x <= 0 then return e end
		end
		return list[1]
	end
	local tiles: { Tile } = {}
	local N, WIN = 54, 47
	for i = 1, N do
		local e = pick()
		local mutName = nil
		if math.random() < 0.06 and #MUT_LIST > 0 then
			mutName = MUT_LIST[math.random(1, #MUT_LIST)].m.name
		end
		tiles[i] = { key = e.key, label = e.creature, color = rankColor(rankOf[e.key] or 1), mut = mutName }
	end
	-- la ganadora
	local win = Rarities.pet(r.id, n.sp) :: any
	if evWin then
		for _, e in list do
			if e.key == win.key then win = e end
		end
	end
	local mut = n.m and Eco.MUT_BY_ID[n.m]
	local rank = rankOf[win.key] or 1
	tiles[WIN] = { key = win.key, label = win.creature, color = if mut then mut.color else rankColor(rank), mut = if mut then mut.name else nil }
	-- casi casi: la más rara justo al lado (como en las cajas)
	local best = list[#list] :: any
	if best and #list > 1 and rank < #list then
		tiles[WIN + 1] = { key = best.key, label = best.creature, color = rankColor(#list) }
		if math.random() < 0.5 then
			tiles[WIN - 1] = { key = best.key, label = best.creature, color = rankColor(#list) }
		end
	end
	local pct = math.floor((win.chance or 1) * 100 + 0.5)
	local big = (rank == #list and #list > 1) or mut ~= nil or r.tier >= 6
	local level = if mut then 5 elseif rank == #list and #list > 1 then 4 elseif n.new then 3 elseif rank > 1 then 2 else 1
	local eggId = n.id
	return {
		level = level,
		onDone = function()
			-- recién ahora el huevo se rompe en el corral
			if type(eggId) == "string" then
				ReplicatedStorage.Remotes.Action:FireServer({ a = "reelDone", id = eggId })
			end
		end,
		title = "¡Abriendo tu huevo! • " .. r.name,
		titleColor = r.color:Lerp(WHITE, 0.2),
		tiles = tiles,
		win = WIN,
		result = {
			title = "¡" .. (if mut then mut.name .. " " else "") .. win.creature .. "!",
			sub = string.format("%s  •  %d%% en su huevo  •  ★ %s/s", r.name, pct, Eco.format(Eco.petCps(r.tier, n.m, win.key))),
			color = if mut then mut.color else rankColor(rank),
			badge = if n.new then "¡NUEVA ESPECIE!" elseif mut then "¡MUTACIÓN!" elseif rank == #list and #list > 1 then "¡LA MÁS RARA!" else nil,
			big = big,
			model = petModel(win.key),
		},
	}
end

-- ===== Ruleta: la tira con los premios =====
local function prizeTile(pr: any): Tile
	return { art = pr.art, egg = pr.egg, icon = pr.icon, label = pr.label, color = TIER_COLORS[pr.tier] or WHITE }
end
local function spinSpec(n: any): Spec?
	local prizes = Eco.SPIN_PRIZES
	local won = prizes[n.i]
	if not won then return nil end
	local total = 0
	for _, p in prizes do total += p.w end
	local function pick(): any
		local x = math.random() * total
		for _, p in prizes do
			x -= p.w
			if x <= 0 then return p end
		end
		return prizes[1]
	end
	local tiles: { Tile } = {}
	local N, WIN = 54, 47
	for i = 1, N do
		tiles[i] = prizeTile(pick())
	end
	tiles[WIN] = prizeTile(won)
	-- el premio mayor pasa "rozando"
	if won.id ~= "jack" then
		tiles[WIN + 1] = prizeTile(prizes[#prizes])
	end
	local parts = {}
	if n.coins and n.coins > 0 then table.insert(parts, "+★" .. Eco.format(n.coins)) end
	if n.egg then table.insert(parts, "Huevo " .. Rarities.byId[n.egg].name .. " a tu mochila") end
	if type(n.potion) == "table" then
		for k, c in n.potion do
			local d = Eco.POTIONS[k]
			if d then table.insert(parts, (if c > 1 then c .. "x " else "") .. d.name) end
		end
	end
	return {
		level = math.clamp(won.tier - 1, 1, 5),
		title = "¡Ruleta estelar!",
		titleColor = GOLD,
		tiles = tiles,
		win = WIN,
		result = {
			title = won.label,
			sub = table.concat(parts, "  •  "),
			color = TIER_COLORS[won.tier] or GOLD,
			badge = if won.tier >= 5 then "¡INCREÍBLE!" elseif won.tier >= 4 then "¡QUÉ SUERTE!" else nil,
			big = won.tier >= 4,
			art = won.art,
			icon = won.icon,
		},
	}
end

-- ===== Premio semanal (sin tira: aparece de golpe con confeti) =====
local function weeklyPop(n: any)
	local prize = Eco.WEEKLY[n.day] :: any
	if not prize then return end
	local parts = {}
	if n.coins and n.coins > 0 then table.insert(parts, "+★" .. Eco.format(n.coins)) end
	if n.egg then table.insert(parts, "Huevo " .. Rarities.byId[n.egg].name) end
	local petM: Model? = nil
	if type(n.pet) == "table" then
		local e = Rarities.species(n.pet.sp or n.pet.r) :: any
		local mut = n.pet.m and Eco.MUT_BY_ID[n.pet.m]
		table.insert(parts, (if mut then mut.name .. " " else "") .. (if e then e.creature else "Mascota"))
		petM = petModel(n.pet.sp or n.pet.r)
	end
	if type(n.potion) == "table" then
		for k, c in n.potion do
			local d = Eco.POTIONS[k]
			if d then table.insert(parts, (if c > 1 then c .. "x " else "") .. d.name) end
		end
	end
	local col = if n.big then GOLD else Color3.fromRGB(255, 130, 90)
	table.insert(queue, {
		title = "", titleColor = col, tiles = { { icon = prize.icon, label = "", color = col } }, win = 1,
		result = {
			title = "¡Premio del día " .. n.day .. "!",
			sub = table.concat(parts, "  •  "),
			color = col,
			badge = if n.big then "¡GRAN PREMIO!" else "RACHA " .. n.day .. "/7",
			big = n.big == true,
			art = if petM then nil else prize.art,
			icon = prize.icon,
			model = petM,
		},
	} :: any)
end

-- premio directo (tienda, Pase Estelar, Supernova): muestra la mascota o el ícono con su fanfarria
local function rewardPop(title: string, sub: string, col: Color3, badge: string, big: boolean, icon: string, petKey: string?, mut: string?)
	local model = if petKey then petModel(petKey) else nil
	local m = mut and Eco.MUT_BY_ID[mut]
	table.insert(queue, {
		title = "", titleColor = col, tiles = { { icon = icon, label = "", color = col } }, win = 1,
		result = {
			title = title,
			sub = (if m then m.name .. " • " else "") .. sub,
			color = if m then m.color else col,
			badge = badge,
			big = big,
			icon = icon,
			model = model,
		},
	} :: any)
end
local function prizeParts(n: any): { string }
	local parts = {}
	if n.coins and n.coins > 0 then table.insert(parts, "+★" .. Eco.format(n.coins)) end
	if n.egg then table.insert(parts, "Huevo " .. Rarities.byId[n.egg].name) end
	if type(n.potion) == "table" then
		for k, c in n.potion do
			local d = Eco.POTIONS[k]
			if d then table.insert(parts, (if c > 1 then c .. "x " else "") .. d.name) end
		end
	end
	if n.spins then table.insert(parts, "+" .. n.spins .. " giros") end
	return parts
end

-- la rueda del panel terminó de girar: mostrar solo el premio
local revealEvent = Instance.new("BindableEvent")
revealEvent.Name = "Reveal"
revealEvent.Parent = gui
revealEvent.Event:Connect(function(n: any)
	local s = spinSpec(n)
	if s then
		s.tiles = { s.tiles[s.win] }
		s.win = 1
		s.title = ""
		table.insert(queue, s)
	end
end)

notifyRemote.OnClientEvent:Connect(function(n: any)
	if n.kind == "hatchRoll" then
		local s = hatchSpec(n)
		if s then table.insert(queue, s) end
	elseif n.kind == "spinResult" then
		-- la ruleta gira en su propio panel; si no está abierto, se usa la tira
		if not player:GetAttribute("WheelOpen") then
			local s = spinSpec(n)
			if s then table.insert(queue, s) end
		end
	elseif n.kind == "weekly" then
		weeklyPop(n)
	elseif n.kind == "nova" and type(n.got) == "table" then
		for _, g in n.got do
			local r = Rarities.byId[g.r]
			local e = Rarities.species(g.sp) :: any
			rewardPop(if e then e.creature else "¡Mascota!", (r and r.name or "") .. " • Huevo Supernova", r and r.color or GOLD,
				"¡SUPERNOVA!", (r and r.tier or 0) >= 6, "🥚", g.sp, g.m)
		end
	elseif n.kind == "shopGot" and n.key == "starter" then
		local parts = prizeParts(n)
		rewardPop("¡Pack de Inicio!", table.concat(parts, "  •  "), GOLD, "¡GRACIAS!", true, "🎁", n.pet and n.pet.sp, n.pet and n.pet.m)
	elseif n.kind == "seasonGot" and (n.pet or n.big) then
		local e = n.pet and Rarities.species(n.pet.sp) :: any
		rewardPop(if e then e.creature else "¡Premio!", "Pase Estelar • nivel " .. tostring(n.l), Color3.fromRGB(255, 200, 70),
			if n.t == "pr" then "PREMIUM" else "GRATIS", true, n.icon or "⭐", n.pet and n.pet.sp, n.pet and n.pet.m)
	elseif n.kind == "seasonAll" and type(n.pets) == "table" then
		for _, pt in n.pets do
			local e = Rarities.species(pt.sp) :: any
			rewardPop(if e then e.creature else "¡Mascota!", "Pase Estelar", Color3.fromRGB(255, 200, 70), "¡NUEVA!", true, "⭐", pt.sp, pt.m)
		end
	end
end)
