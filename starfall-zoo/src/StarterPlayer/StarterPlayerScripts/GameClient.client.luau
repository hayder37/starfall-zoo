--!strict
-- Interfaz y efectos del jugador: avisos, revelación, probabilidades, temblor y destello al impactar,
-- criatura que sale del huevo y la Tierra en el cielo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarities = require(Shared:WaitForChild("Rarities"))
local Config = require(Shared:WaitForChild("Config"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local captureResult = remotes:WaitForChild("CaptureResult") :: RemoteEvent
local announce = remotes:WaitForChild("Announce") :: RemoteEvent
local hatchFx = remotes:WaitForChild("HatchFx") :: RemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local meteorFolder = workspace:WaitForChild("Meteors")

local DARK = Color3.fromRGB(20, 18, 40)
local PANEL = Color3.fromRGB(30, 27, 62)
local TEXT = Color3.fromRGB(230, 228, 250)
local ACCENT = Color3.fromRGB(255, 170, 60)

-- ===== La Tierra en el cielo (solo visual, local) =====
do
	local earth = Instance.new("Part")
	earth.Name = "Earth"
	earth.Shape = Enum.PartType.Ball
	earth.Size = Vector3.one * 700
	earth.Anchored = true
	earth.CanCollide = false
	earth.CanQuery = false
	earth.CastShadow = false
	earth.Material = Enum.Material.SmoothPlastic
	earth.Color = Color3.fromRGB(55, 105, 200)
	earth.Position = Vector3.new(-2600, 1300, -3600)
	earth.Parent = workspace
	local land = earth:Clone()
	land.Name = "EarthLand"
	land.Size = Vector3.one * 703
	land.Color = Color3.fromRGB(80, 150, 90)
	land.Transparency = 0.55
	land.Material = Enum.Material.Grass
	land.Parent = workspace
	local glow = earth:Clone()
	glow.Name = "EarthGlow"
	glow.Size = Vector3.one * 760
	glow.Material = Enum.Material.Neon
	glow.Color = Color3.fromRGB(110, 170, 255)
	glow.Transparency = 0.88
	glow.Parent = workspace
end

-- ===== Probabilidades (texto) =====
local function thousands(n: number): string
	local s = tostring(math.round(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	return (out:gsub("^%.", ""))
end

local totalWeight = 0
for _, r in Rarities.list do
	totalWeight += r.weight
end

local function oddsText(r: Rarities.Rarity, luck: number?): string
	local pct = Rarities.odds(luck)[r.id] * 100
	if pct >= 1 then
		local s = string.format("%.2f", pct):gsub("%.?0+$", "")
		return (s:gsub("%.", ",")) .. "%"
	end
	-- redondeado a 2 cifras: 1 de 5.000.000 en vez de 1 de 5.000.001
	local n = 100 / pct
	local mag = 10 ^ math.max(0, math.floor(math.log10(n)) - 1)
	return "1 de " .. thousands(math.floor(n / mag + 0.5) * mag)
end

-- ===== Interfaz =====
local gui = Instance.new("ScreenGui")
gui.Name = "GameGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local banner = Instance.new("TextLabel")
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 114)
banner.Size = UDim2.fromOffset(640, 46)
banner.BackgroundColor3 = DARK
banner.BackgroundTransparency = 1
banner.Font = Enum.Font.GothamBold
banner.TextSize = 22
banner.TextColor3 = TEXT
banner.TextTransparency = 1
banner.Text = ""
corner(banner, UDim.new(0, 12))
local bannerStroke = Instance.new("UIStroke")
bannerStroke.Thickness = 2
bannerStroke.Transparency = 1
bannerStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
bannerStroke.Parent = banner
banner.Parent = gui

local reveal = Instance.new("TextLabel")
reveal.AnchorPoint = Vector2.new(0.5, 0)
reveal.Position = UDim2.new(0.5, 0, 0, 200)
reveal.Size = UDim2.fromOffset(760, 80)
reveal.BackgroundTransparency = 1
reveal.Font = Enum.Font.GothamBlack
reveal.TextSize = 34
reveal.TextStrokeTransparency = 1
reveal.TextTransparency = 1
reveal.TextStrokeColor3 = Color3.fromRGB(10, 8, 25)
reveal.Parent = gui
local revealScale = Instance.new("UIScale")
revealScale.Parent = reveal

local hint = Instance.new("TextLabel")
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -112)
hint.Size = UDim2.fromOffset(760, 26)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.Gotham
hint.TextSize = 15
hint.TextColor3 = Color3.fromRGB(210, 210, 235)
hint.TextStrokeTransparency = 0.6
hint.Text = "Acércate a un meteorito caído y mantén clic (o toca) para romperlo con tu arma"
hint.Parent = gui

local oddsButton = Instance.new("TextButton")
oddsButton.AnchorPoint = Vector2.new(0, 0.5)
oddsButton.Position = UDim2.new(0, 20, 0.5, 0)
oddsButton.Size = UDim2.fromOffset(150, 44)
oddsButton.BackgroundColor3 = PANEL
oddsButton.TextColor3 = TEXT
oddsButton.Font = Enum.Font.GothamBold
oddsButton.TextSize = 16
oddsButton.Text = "Probabilidades"
corner(oddsButton, UDim.new(0, 10))
oddsButton.Parent = gui

-- ===== Panel de probabilidades: barras por rareza, suerte en vivo y "Prueba tu suerte" =====
local ODDS_ACCENT = Color3.fromRGB(140, 90, 255)
local oddsPanel = Instance.new("Frame")
oddsPanel.Name = "OddsPanel"
oddsPanel.AnchorPoint = Vector2.new(0, 0.5)
oddsPanel.Position = UDim2.new(0, 210, 0.5, 0)
oddsPanel.Size = UDim2.fromOffset(420, 0)
oddsPanel.AutomaticSize = Enum.AutomaticSize.Y
oddsPanel.BackgroundColor3 = Color3.new(1, 1, 1)
oddsPanel.Visible = false
corner(oddsPanel, UDim.new(0, 18))
do
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.fromRGB(48, 40, 100), Color3.fromRGB(18, 15, 40))
	g.Rotation = 90
	g.Parent = oddsPanel
	local st = Instance.new("UIStroke")
	st.Color = ODDS_ACCENT
	st.Thickness = 3
	st.Parent = oddsPanel
end
local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 10)
pad.PaddingBottom = UDim.new(0, 14)
pad.PaddingLeft = UDim.new(0, 12)
pad.PaddingRight = UDim.new(0, 12)
pad.Parent = oddsPanel
local list = Instance.new("UIListLayout")
list.Padding = UDim.new(0, 5)
list.SortOrder = Enum.SortOrder.LayoutOrder
list.Parent = oddsPanel
oddsPanel.Parent = gui

local function txt(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.FredokaOne
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	return l
end
local function stroked(l: TextLabel, c: Color3?)
	local s = Instance.new("UIStroke")
	s.Color = c or Color3.fromRGB(15, 10, 30)
	s.Thickness = 1.5
	s.Parent = l
end

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 58)
header.BackgroundColor3 = ODDS_ACCENT
header.LayoutOrder = 0
corner(header, UDim.new(0, 14))
do
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170))
	g.Rotation = 90
	g.Parent = header
end
header.Parent = oddsPanel
local title = txt(header, "🎲 Probabilidades", 24, Color3.new(1, 1, 1))
title.Position = UDim2.fromOffset(14, 4)
title.Size = UDim2.new(1, -150, 0, 30)
title.TextXAlignment = Enum.TextXAlignment.Left
stroked(title, Color3.fromRGB(50, 25, 100))
local subtitle = txt(header, "Qué rareza sale al romper un meteorito", 12, Color3.new(1, 1, 1), Enum.Font.GothamBold)
subtitle.Position = UDim2.fromOffset(16, 34)
subtitle.Size = UDim2.new(1, -150, 0, 16)
subtitle.TextXAlignment = Enum.TextXAlignment.Left
local luckChip = txt(header, "🍀 Suerte x1", 15, Color3.new(1, 1, 1))
luckChip.AnchorPoint = Vector2.new(1, 0.5)
luckChip.Position = UDim2.new(1, -10, 0.5, 0)
luckChip.Size = UDim2.fromOffset(130, 30)
luckChip.BackgroundTransparency = 0
luckChip.BackgroundColor3 = Color3.fromRGB(40, 140, 80)
corner(luckChip, UDim.new(1, 0))
stroked(luckChip)

type OddsRow = { frame: Frame, fill: Frame, value: TextLabel, up: TextLabel, rarity: Rarities.Rarity, stroke: UIStroke }
local oddsRows: { OddsRow } = {}
-- barra en escala logarítmica: 100% llena todo, 1 en 10 millones casi nada
local function barFor(p: number): number
	return math.clamp(1 + math.log10(math.max(p, 1e-8)) / 8, 0.035, 1)
end

for i, r in Rarities.list do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 30)
	row.BackgroundColor3 = r.color:Lerp(Color3.fromRGB(18, 14, 38), 0.82)
	row.LayoutOrder = i
	corner(row, UDim.new(0, 10))
	local rst = Instance.new("UIStroke")
	rst.Color = r.color
	rst.Thickness = 1
	rst.Transparency = 0.6
	rst.Parent = row
	local gem = Instance.new("Frame")
	gem.AnchorPoint = Vector2.new(0, 0.5)
	gem.Position = UDim2.new(0, 8, 0.5, 0)
	gem.Size = UDim2.fromOffset(16, 16)
	gem.Rotation = 45
	gem.BackgroundColor3 = r.color
	corner(gem, UDim.new(0, 4))
	local gst = Instance.new("UIStroke")
	gst.Color = Color3.new(1, 1, 1)
	gst.Thickness = 1.5
	gst.Transparency = 0.3
	gst.Parent = gem
	gem.Parent = row
	local name = txt(row, r.name, 15, r.color:Lerp(Color3.new(1, 1, 1), 0.25))
	name.Position = UDim2.fromOffset(32, 0)
	name.Size = UDim2.new(0, 104, 1, 0)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextTruncate = Enum.TextTruncate.AtEnd
	stroked(name)
	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Position = UDim2.new(0, 140, 0.5, 0)
	track.Size = UDim2.new(1, -250, 0, 12)
	track.BackgroundColor3 = Color3.fromRGB(12, 10, 28)
	corner(track, UDim.new(1, 0))
	track.Parent = row
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = r.color
	corner(fill, UDim.new(1, 0))
	local fg = Instance.new("UIGradient")
	fg.Color = ColorSequence.new(r.color:Lerp(Color3.new(1, 1, 1), 0.45), r.color)
	fg.Rotation = 90
	fg.Parent = fill
	fill.Parent = track
	local value = txt(row, "", 14, TEXT)
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -26, 0, 0)
	value.Size = UDim2.fromOffset(84, 30)
	value.TextXAlignment = Enum.TextXAlignment.Right
	stroked(value)
	local up = txt(row, "▲", 13, Color3.fromRGB(110, 255, 150))
	up.AnchorPoint = Vector2.new(1, 0)
	up.Position = UDim2.new(1, -6, 0, 0)
	up.Size = UDim2.fromOffset(18, 30)
	up.Visible = false
	row.Parent = oddsPanel
	table.insert(oddsRows, { frame = row, fill = fill, value = value, up = up, rarity = r, stroke = rst })
end

-- Prueba tu suerte: tira un meteorito de mentira con tu suerte actual
local tryRow = Instance.new("Frame")
tryRow.Size = UDim2.new(1, 0, 0, 52)
tryRow.BackgroundTransparency = 1
tryRow.LayoutOrder = 100
tryRow.Parent = oddsPanel
local tryBtn = Instance.new("TextButton")
tryBtn.Position = UDim2.fromOffset(0, 8)
tryBtn.Size = UDim2.new(0.5, -4, 0, 44)
tryBtn.BackgroundColor3 = Color3.fromRGB(255, 190, 60)
tryBtn.TextColor3 = Color3.fromRGB(50, 30, 10)
tryBtn.Font = Enum.Font.FredokaOne
tryBtn.TextSize = 18
tryBtn.Text = "🎲 ¡Prueba tu suerte!"
corner(tryBtn, UDim.new(0, 12))
tryBtn.Parent = tryRow
local tryResult = txt(tryRow, "Tira un meteorito de prueba", 14, Color3.fromRGB(175, 168, 215), Enum.Font.GothamBold)
tryResult.Position = UDim2.new(0.5, 6, 0, 8)
tryResult.Size = UDim2.new(0.5, -6, 0, 44)
tryResult.TextWrapped = true
local rolling = false
local tryRng = Random.new()

local function refreshOdds(animate: boolean?)
	local luck = (player:GetAttribute("Luck") :: number?) or 1
	local odds = Rarities.odds(luck)
	luckChip.Text = string.format("🍀 Suerte x%s", (string.format("%.1f", luck):gsub("%.0$", "")))
	luckChip.BackgroundColor3 = if luck > 1.001 then Color3.fromRGB(40, 170, 90) else Color3.fromRGB(70, 60, 120)
	for _, row in oddsRows do
		local p = odds[row.rarity.id]
		row.value.Text = oddsText(row.rarity, luck)
		row.up.Visible = luck > 1.001 and row.rarity.tier >= 3
		local target = UDim2.fromScale(barFor(p), 1)
		if animate then
			row.fill.Size = UDim2.fromScale(0, 1)
			TweenService:Create(row.fill, TweenInfo.new(0.5 + row.rarity.tier * 0.04, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Size = target }):Play()
		else
			row.fill.Size = target
		end
	end
end
player:GetAttributeChangedSignal("Luck"):Connect(function()
	refreshOdds(false)
end)
refreshOdds(false)

tryBtn.Activated:Connect(function()
	if rolling then return end
	rolling = true
	local luck = (player:GetAttribute("Luck") :: number?) or 1
	local result = Rarities.roll(tryRng, luck)
	-- la luz recorre las filas cada vez más lento hasta caer en el resultado
	local target = table.find(Rarities.list, result) or 1
	local base = 18 + tryRng:NextInteger(0, #oddsRows - 1)
	local steps = base + (target - ((base - 1) % #oddsRows + 1)) % #oddsRows
	for k = 1, steps do
		local idx = (k - 1) % #oddsRows + 1
		for j, row in oddsRows do
			row.stroke.Transparency = if j == idx then 0 else 0.6
			row.stroke.Thickness = if j == idx then 3 else 1
		end
		task.wait(0.03 + (k / steps) ^ 3 * 0.25)
	end
	for _, row in oddsRows do
		row.stroke.Transparency = if row.rarity == result then 0 else 0.6
		row.stroke.Thickness = if row.rarity == result then 3 else 1
	end
	tryResult.Text = "¡Te salió " .. result.name .. "!"
	tryResult.TextColor3 = result.color:Lerp(Color3.new(1, 1, 1), 0.3)
	local hit = oddsRows[target]
	if hit then
		local sc = Instance.new("UIScale")
		sc.Scale = 1.08
		sc.Parent = hit.frame
		TweenService:Create(sc, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		task.delay(0.6, function() sc:Destroy() end)
	end
	rolling = false
end)

oddsButton.Activated:Connect(function()
	oddsPanel.Visible = not oddsPanel.Visible
	if oddsPanel.Visible then
		refreshOdds(true)
	end
end)

gui.Parent = player:WaitForChild("PlayerGui")

-- ===== Efectos de pantalla =====
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "ImpactFx"
cc.Parent = camera

local function shakeCamera(strength: number, duration: number)
	if strength <= 0.05 then
		return
	end
	local elapsed = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed >= duration then
			conn:Disconnect()
			return
		end
		local s = strength * (1 - elapsed / duration)
		camera.CFrame *= CFrame.Angles(math.rad((math.random() - 0.5) * s), math.rad((math.random() - 0.5) * s), 0)
	end)
end

local function flash(brightness: number, tint: Color3?)
	cc.Brightness = brightness
	if tint then
		cc.TintColor = tint
	end
	TweenService:Create(cc, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
		TintColor = Color3.new(1, 1, 1),
	}):Play()
end

local function rootPart(): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function watchMeteor(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local rarity = Rarities.byId[m:GetAttribute("Rarity") :: string]
	local tier = if rarity then rarity.tier else 1
	local big = tier >= Config.ANNOUNCE_TIER

	-- Un meteorito legendario o más tiñe la pantalla mientras cae
	if big and rarity and m:GetAttribute("Landed") ~= true then
		local fallTime = (m:GetAttribute("FallTime") :: number?) or (Config.FALL_TIME + Config.BIG_FALL_EXTRA)
		TweenService:Create(cc, TweenInfo.new(fallTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TintColor = Color3.new(1, 1, 1):Lerp(rarity.color, 0.35),
			Contrast = 0.15,
		}):Play()
	end

	m:GetAttributeChangedSignal("Landed"):Connect(function()
		if m:GetAttribute("Landed") ~= true or not m.PrimaryPart then
			return
		end
		local root = rootPart()
		local d = if root then (m.PrimaryPart.Position - root.Position).Magnitude else 1000
		local reach = 70 + tier * 20
		if big then
			-- Todo el servidor lo siente
			shakeCamera((2.5 + tier * 0.5) * math.max(0.35, 1 - d / (reach * 2)), 0.9)
			flash(0.6, if rarity then Color3.new(1, 1, 1):Lerp(rarity.color, 0.4) else nil)
			TweenService:Create(cc, TweenInfo.new(1.2), { Contrast = 0 }):Play()
		elseif d < reach then
			local k = 1 - d / reach
			shakeCamera((1.2 + tier * 0.4) * k, 0.5)
			if d < reach * 0.5 then
				flash(0.25 * k)
			end
		end
	end)
end
for _, m in meteorFolder:GetChildren() do
	watchMeteor(m)
end
meteorFolder.ChildAdded:Connect(watchMeteor)

-- ===== Rayo del Rompeestrellas (lo ven todos) =====
local shotFx = remotes:WaitForChild("ShotFx") :: RemoteEvent
local LASER = Color3.fromRGB(90, 230, 255)
local FIRE = Color3.fromRGB(255, 150, 60)

type BeamFx = {
	a0: Attachment,
	hitPart: Part,
	outer: Beam,
	mid: Beam,
	inner: Beam,
	sparks: ParticleEmitter,
	light: PointLight,
	expires: number,
}
local beams: { [Player]: BeamFx } = {}

local function newBeam(a0: Attachment, a1: Attachment, width: number, color: ColorSequence, transparency: NumberSequence): Beam
	local b = Instance.new("Beam")
	b.Attachment0 = a0
	b.Attachment1 = a1
	b.Width0 = width
	b.Width1 = width
	b.Color = color
	b.Transparency = transparency
	b.LightEmission = 1
	b.LightInfluence = 0
	b.FaceCamera = true
	b.Segments = 24
	b.Enabled = false
	return b
end

local function getBeam(shooter: Player): BeamFx?
	local character = shooter.Character
	local tool = character and character:FindFirstChild("Rompeestrellas")
	local barrel = tool and tool:FindFirstChild("Barrel") :: BasePart?
	if shooter == player then
		local vm = workspace.CurrentCamera:FindFirstChild("ViewModel")
		local vb = vm and vm:FindFirstChild("Barrel") :: BasePart?
		if vb and vb.LocalTransparencyModifier < 1 then
			barrel = vb
		end
	end
	if not barrel then
		return nil
	end
	local fx = beams[shooter]
	if fx and fx.a0.Parent == barrel then
		return fx
	end
	if fx then
		fx.hitPart:Destroy()
		fx.a0:Destroy()
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "BeamStart"
	a0.Parent = barrel
	local hitPart = Instance.new("Part")
	hitPart.Name = "BeamHit"
	hitPart.Anchored = true
	hitPart.CanCollide = false
	hitPart.CanQuery = false
	hitPart.CanTouch = false
	hitPart.Transparency = 1
	hitPart.Size = Vector3.one * 0.2
	hitPart.Parent = workspace
	local a1 = Instance.new("Attachment")
	a1.Parent = hitPart
	local outer = newBeam(a0, a1, 1.4, ColorSequence.new(LASER), NumberSequence.new(0.35, 0.55))
	local mid = newBeam(a0, a1, 0.8, ColorSequence.new(LASER), NumberSequence.new(0.15, 0.3))
	local inner = newBeam(a0, a1, 0.3, ColorSequence.new(Color3.new(1, 1, 1)), NumberSequence.new(0, 0.1))
	outer.Parent = hitPart
	mid.Parent = hitPart
	inner.Parent = hitPart
	local sparks = Instance.new("ParticleEmitter")
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.7, 0)
	sparks.Speed = NumberRange.new(12, 30)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Lifetime = NumberRange.new(0.2, 0.5)
	sparks.Acceleration = Vector3.new(0, -30, 0)
	sparks.Drag = 2
	sparks.Rate = 80
	sparks.Enabled = false
	sparks.Parent = a1
	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 4
	light.Enabled = false
	light.Parent = hitPart
	fx = { a0 = a0, hitPart = hitPart, outer = outer, mid = mid, inner = inner, sparks = sparks, light = light, expires = 0 }
	beams[shooter] = fx
	return fx
end

-- Retroceso del arma propia
local function recoil()
	local character = player.Character
	local tool = character and character:FindFirstChild("Rompeestrellas") :: Tool?
	if not tool then
		return
	end
	local baseGrip = tool:GetAttribute("BaseGrip")
	if typeof(baseGrip) ~= "CFrame" then
		baseGrip = tool.Grip
		tool:SetAttribute("BaseGrip", baseGrip)
	end
	tool.Grip = (baseGrip :: CFrame) * CFrame.new(0, -0.05, -0.3) * CFrame.Angles(math.rad(-8), 0, 0)
	TweenService:Create(tool, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Grip = baseGrip }):Play()
	local handle = tool:FindFirstChild("Handle")
	local glow = handle and handle:FindFirstChild("Glow") :: PointLight?
	if glow then
		glow.Brightness = 5
		TweenService:Create(glow, TweenInfo.new(0.15), { Brightness = 1.2 }):Play()
	end
end

shotFx.OnClientEvent:Connect(function(shooter: Player, hitPoint: Vector3, rarityId: string)
	local fx = getBeam(shooter)
	if not fx then
		return
	end
	local rarity = Rarities.byId[rarityId]
	local color = if rarity then rarity.color else LASER
	fx.hitPart.Position = hitPoint
	fx.expires = os.clock() + Config.FIRE_COOLDOWN * 1.7
	fx.outer.Color = ColorSequence.new(LASER, color)
	fx.mid.Color = ColorSequence.new(LASER, color:Lerp(Color3.new(1, 1, 1), 0.3))
	fx.sparks.Color = ColorSequence.new(color, FIRE)
	fx.sparks:Emit(12)
	fx.light.Color = color
	if shooter == player then
		recoil()
	end
end)

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for shooter, fx in beams do
		if not fx.a0.Parent or not fx.a0:IsDescendantOf(workspace) then
			fx.hitPart:Destroy()
			fx.a0:Destroy()
			beams[shooter] = nil
			continue
		end
		local active = now < fx.expires
		fx.outer.Enabled = active
		fx.mid.Enabled = active
		fx.inner.Enabled = active
		fx.sparks.Enabled = active
		fx.light.Enabled = active
		if active then
			-- El rayo ondula como energía viva
			local t = now * 22
			fx.outer.CurveSize0 = math.sin(t) * 1.4
			fx.outer.CurveSize1 = math.cos(t * 1.3) * 1.4
			fx.mid.CurveSize0 = -math.sin(t * 1.7) * 0.9
			fx.mid.CurveSize1 = -math.cos(t * 1.1) * 0.9
			local w = 1.3 + math.sin(now * 45) * 0.35
			fx.outer.Width0 = w * 0.7
			fx.outer.Width1 = w * 1.8
			fx.inner.Width1 = 0.4 + math.sin(now * 60) * 0.15
		end
	end
end)

Players.PlayerRemoving:Connect(function(p)
	local fx = beams[p]
	if fx then
		fx.hitPart:Destroy()
		beams[p] = nil
	end
end)

-- ===== Cristales en órbita y anillo de runas para Épica o más =====
local assetsFolder = ReplicatedStorage:WaitForChild("Assets")

local function decorate(m: Model, rarity: Rarities.Rarity)
	local core = m.PrimaryPart
	if not core then
		return
	end
	local size = (m:GetAttribute("Size") :: number?) or 10
	local ground = (m:GetAttribute("Target") :: Vector3?) or core.Position
	local folder = Instance.new("Folder")
	folder.Name = "OrbitFx"
	folder.Parent = workspace
	local template = assetsFolder:FindFirstChild("Crystal") :: MeshPart?
	local orbiters: { BasePart } = {}
	local count = if rarity.tier >= 5 then 8 else 5
	for _ = 1, count do
		local p: BasePart
		if template then
			local mp = template:Clone()
			mp.TextureID = ""
			mp.Size = template.Size * (size * 0.14 / template.Size.Y)
			p = mp
		else
			local part = Instance.new("Part")
			part.Size = Vector3.new(0.8, 1.8, 0.8)
			p = part
		end
		p.Material = Enum.Material.Neon
		p.Color = rarity.color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = folder
		table.insert(orbiters, p)
	end
	local ring: { BasePart } = {}
	if rarity.tier >= 5 then
		for i = 1, 30 do
			local p = Instance.new("Part")
			p.Size = if i % 3 == 0 then Vector3.new(0.5, 0.25, 1.6) else Vector3.new(0.25, 0.2, 0.9)
			p.Material = Enum.Material.Neon
			p.Color = rarity.color
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Parent = folder
			table.insert(ring, p)
		end
	end
	local t0 = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not m.Parent or not core.Parent or m:GetAttribute("Broken") == true then
			conn:Disconnect()
			folder:Destroy()
			return
		end
		local t = os.clock() - t0
		local appear = math.min(t / 0.8, 1)
		local center = core.Position
		for i, p in orbiters do
			local a = t * 0.9 + i / #orbiters * math.pi * 2
			local r = size * 0.95 * appear
			local pos = center + Vector3.new(math.cos(a) * r, math.sin(t * 2 + i) * size * 0.15 + size * 0.15, math.sin(a) * r)
			p.CFrame = CFrame.new(pos) * CFrame.Angles(t * 2 + i, t * 1.5, 0)
		end
		for i, p in ring do
			local a = -t * 0.5 + i / #ring * math.pi * 2
			local r = size * 1.35 * appear
			local pos = Vector3.new(center.X + math.cos(a) * r, ground.Y + 0.8 + math.sin(t * 3 + i * 0.5) * 0.2, center.Z + math.sin(a) * r)
			p.CFrame = CFrame.lookAt(pos, Vector3.new(center.X, pos.Y, center.Z))
		end
	end)
end

local function watchExtras(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local rarity = Rarities.byId[m:GetAttribute("Rarity") :: string]
	if not rarity then
		return
	end
	local decorated = false
	local function onLanded()
		if m:GetAttribute("Landed") == true and not decorated and rarity.tier >= 4 then
			decorated = true
			decorate(m, rarity)
		end
	end
	m:GetAttributeChangedSignal("Landed"):Connect(onLanded)
	onLanded()
	-- Temblor creciente durante la sobrecarga, si estás cerca
	m:GetAttributeChangedSignal("Overload"):Connect(function()
		local core = m.PrimaryPart
		local root = rootPart()
		if core and root and (core.Position - root.Position).Magnitude < 80 then
			shakeCamera(1.2 + rarity.tier * 0.25, 0.8)
			task.delay(0.75, function()
				flash(0.35, Color3.new(1, 1, 1):Lerp(rarity.color, 0.4))
				shakeCamera(2 + rarity.tier * 0.3, 0.5)
			end)
		end
	end)
end
for _, m in meteorFolder:GetChildren() do
	watchExtras(m)
end
meteorFolder.ChildAdded:Connect(watchExtras)

-- (La eclosión de mascotas y el Índice viven en PetFx)

-- ===== Revelación (solo para quien lo consiguió) =====
local revealToken = 0
captureResult.OnClientEvent:Connect(function(success: boolean, rarityId: string?)
	if not success or not rarityId then
		return
	end
	local rarity = Rarities.byId[rarityId]
	if not rarity then
		return
	end
	revealToken += 1
	local token = revealToken
	local extra = if rarity.tier >= 4 then " (" .. oddsText(rarity) .. ")" else ""
	reveal.Text = string.format("¡Huevo %s! · %s", rarity.name, extra)
	reveal.TextColor3 = rarity.color
	revealScale.Scale = 0.4
	reveal.TextTransparency = 0
	reveal.TextStrokeTransparency = 0.3
	TweenService:Create(revealScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Scale = 1 + rarity.tier * 0.08,
	}):Play()
	if rarity.tier >= 5 then
		shakeCamera(rarity.tier * 0.6, 0.5)
		flash(0.4, Color3.new(1, 1, 1):Lerp(rarity.color, 0.4))
	end
	task.delay(2.2, function()
		if token ~= revealToken then
			return
		end
		TweenService:Create(reveal, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
end)

-- ===== Avisos para todo el servidor =====
local bannerToken = 0
announce.OnClientEvent:Connect(function(text: string, tag: string?)
	bannerToken += 1
	local token = bannerToken
	local color = ACCENT
	if tag and Rarities.byId[tag] then
		color = Rarities.byId[tag].color
	end
	banner.Text = text
	banner.TextColor3 = color
	bannerStroke.Color = color
	banner.TextTransparency = 0
	banner.BackgroundTransparency = 0.15
	bannerStroke.Transparency = 0
	task.delay(4, function()
		if token ~= bannerToken then
			return
		end
		local info = TweenInfo.new(0.5)
		TweenService:Create(banner, info, { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		TweenService:Create(bannerStroke, info, { Transparency = 1 }):Play()
	end)
end)
