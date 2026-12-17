--[==[
--!strict
-- Mascotas: eclosión (más espectacular cuanto más rara), vuelo al arma de su dueño,
-- Índice con animación propia para cada mascota y panel/comando para probar meteoritos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TextChatService = game:GetService("TextChatService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarities = require(Shared:WaitForChild("Rarities"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local hatchFx = remotes:WaitForChild("HatchFx") :: RemoteEvent
local devSpawn = remotes:WaitForChild("DevSpawn") :: RemoteEvent
local petsFolder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Pets")
local rigsFolder = ReplicatedStorage:WaitForChild("Assets"):FindFirstChild("PetRigs")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local LASER = Color3.fromRGB(90, 230, 255)
local DARK = Color3.fromRGB(20, 18, 40)
local PANEL = Color3.fromRGB(30, 27, 62)
local TEXT = Color3.fromRGB(230, 228, 250)
local WHITE = Color3.new(1, 1, 1)

local TITLES = {
	Legendary = "¡LEGENDARIO!",
	Mythic = "¡MÍTICO!",
	Celestial = "¡CELESTIAL!",
	Cosmic = "¡CÓSMICO!",
	Singular = "¡SINGULAR!",
}

-- ===== Utilidades =====
local cc = Instance.new("ColorCorrectionEffect")
cc.Name = "HatchFx"
cc.Parent = camera

local function shake(strength: number, duration: number)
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

local function screenFlash(brightness: number, tint: Color3?)
	cc.Brightness = brightness
	cc.TintColor = tint or WHITE
	TweenService:Create(cc, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Brightness = 0,
		Contrast = 0,
		Saturation = 0,
		TintColor = WHITE,
	}):Play()
end

local function fxPart(shape: Enum.PartType, color: Color3, size: Vector3, cf: CFrame, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Material = material or Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace
	return p
end

local function rarityColors(r: Rarities.Rarity): ColorSequence
	if r.id == "Cosmic" or r.id == "Mythic" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 160)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 220, 90)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 240, 200)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 110, 255)),
		})
	end
	return ColorSequence.new(r.color, r.color:Lerp(WHITE, 0.6))
end

local function ring(pos: Vector3, color: Color3, from: number, to: number, duration: number)
	local p = fxPart(Enum.PartType.Cylinder, color, Vector3.new(0.35, from, from), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)))
	p.Transparency = 0.1
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, to, to),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, duration + 0.1)
end

local function ball(pos: Vector3, color: Color3, from: number, to: number, duration: number)
	local p = fxPart(Enum.PartType.Ball, color, Vector3.one * from, CFrame.new(pos))
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * to,
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, duration + 0.1)
end

local function burst(pos: Vector3, colors: ColorSequence, amount: number, speed: number, size: number?)
	local anchor = fxPart(Enum.PartType.Block, WHITE, Vector3.one * 0.2, CFrame.new(pos))
	anchor.Transparency = 1
	local att = Instance.new("Attachment")
	att.Parent = anchor
	local e = Instance.new("ParticleEmitter")
	e.Color = colors
	e.LightEmission = 1
	e.Size = NumberSequence.new(size or 1, 0)
	e.Speed = NumberRange.new(speed * 0.4, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.6, 1.4)
	e.Drag = 2.5
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Enabled = false
	e.Parent = att
	e:Emit(amount)
	Debris:AddItem(anchor, 2)
end

local function column(pos: Vector3, color: Color3, height: number, width: number, duration: number)
	local p = fxPart(Enum.PartType.Cylinder, color, Vector3.new(height, width, width), CFrame.new(pos + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)))
	p.Transparency = 0.2
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(height, width * 3, width * 3),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, duration + 0.1)
end

-- Corre una animación por cuadro durante `duration` segundos y limpia al final
local function animate(duration: number, step: (t: number, k: number) -> (), cleanup: (() -> ())?)
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local k = math.min(t / duration, 1)
		step(t, k)
		if t >= duration then
			conn:Disconnect()
			if cleanup then
				cleanup()
			end
		end
	end)
end

local function fadeAlpha(k: number): number
	-- aparece rápido, se mantiene y se desvanece al final
	return math.min(1, k * 6, (1 - k) * 4)
end

-- ===== Efectos por rareza =====

-- Legendaria+: rayos de luz girando detrás de la mascota
local function rays(getCenter: () -> Vector3, color: Color3, count: number, length: number, duration: number)
	local parts = {}
	for i = 1, count do
		parts[i] = fxPart(Enum.PartType.Block, color, Vector3.new(0.2, 0.2, length), CFrame.new(getCenter()))
	end
	animate(duration, function(t, k)
		local c = getCenter()
		local right, up, look = camera.CFrame.RightVector, camera.CFrame.UpVector, camera.CFrame.LookVector
		local alpha = fadeAlpha(k)
		for i, p in parts do
			local a = i / count * math.pi * 2 + t * 0.7
			local dir = right * math.cos(a) + up * math.sin(a)
			local len = length * (0.6 + 0.4 * math.abs(math.sin(t * 2 + i)))
			local from = c + look * 1.5
			p.Size = Vector3.new(0.2, 0.2, len)
			p.CFrame = CFrame.lookAt(from + dir * (len / 2 + 1.5), from + dir * (len + 1.5))
			p.Transparency = 1 - alpha * 0.5
		end
	end, function()
		for _, p in parts do
			p:Destroy()
		end
	end)
end

-- Mítica+: cintas de aurora que giran alrededor
local function auroraRibbons(getCenter: () -> Vector3, duration: number)
	local ribbons = {}
	local palette = {
		ColorSequence.new(Color3.fromRGB(255, 110, 190), Color3.fromRGB(90, 240, 210)),
		ColorSequence.new(Color3.fromRGB(90, 240, 210), Color3.fromRGB(160, 120, 255)),
		ColorSequence.new(Color3.fromRGB(160, 120, 255), Color3.fromRGB(255, 110, 190)),
	}
	for i = 1, 3 do
		local pa = fxPart(Enum.PartType.Block, WHITE, Vector3.one * 0.1, CFrame.new(getCenter()))
		local pb = fxPart(Enum.PartType.Block, WHITE, Vector3.one * 0.1, CFrame.new(getCenter()))
		pa.Transparency = 1
		pb.Transparency = 1
		local a0 = Instance.new("Attachment")
		a0.Parent = pa
		local a1 = Instance.new("Attachment")
		a1.Parent = pb
		local beam = Instance.new("Beam")
		beam.Attachment0 = a0
		beam.Attachment1 = a1
		beam.Color = palette[i]
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Width0 = 2.2
		beam.Width1 = 0.4
		beam.Segments = 30
		beam.FaceCamera = true
		beam.Transparency = NumberSequence.new(0.2, 0.7)
		beam.Parent = pa
		ribbons[i] = { pa = pa, pb = pb, beam = beam }
	end
	animate(duration, function(t, k)
		local c = getCenter()
		local alpha = fadeAlpha(k)
		for i, r in ribbons do
			local a = t * 1.6 + i * 2.1
			local rad = 4.5
			r.pa.Position = c + Vector3.new(math.cos(a) * rad, -1.5 + math.sin(t * 2 + i), math.sin(a) * rad)
			r.pb.Position = c + Vector3.new(math.cos(a + 2.4) * rad, 3 + math.cos(t * 2 + i), math.sin(a + 2.4) * rad)
			r.beam.CurveSize0 = math.sin(t * 3 + i) * 6
			r.beam.CurveSize1 = math.cos(t * 2.5 + i) * 6
			r.beam.Transparency = NumberSequence.new(1 - alpha * 0.8, 1 - alpha * 0.3)
		end
	end, function()
		for _, r in ribbons do
			r.pa:Destroy()
			r.pb:Destroy()
		end
	end)
end

-- Celestial+: estrellas que aparecen una a una y se unen formando una constelación
local function constellation(center: Vector3, color: Color3, duration: number)
	local stars = {}
	local count = 12
	for i = 1, count do
		local y = 1 - 2 * (i - 0.5) / count
		local r = math.sqrt(1 - y * y)
		local phi = i * 2.39996
		local pos = center + Vector3.new(math.cos(phi) * r, y * 0.7, math.sin(phi) * r) * 7
		local s = fxPart(Enum.PartType.Ball, WHITE, Vector3.one * 0.01, CFrame.new(pos))
		local att = Instance.new("Attachment")
		att.Parent = s
		stars[i] = { part = s, att = att, at = (i - 1) * 0.09 }
	end
	for i = 2, count do
		local beam = Instance.new("Beam")
		beam.Attachment0 = stars[i - 1].att
		beam.Attachment1 = stars[i].att
		beam.Color = ColorSequence.new(color:Lerp(WHITE, 0.5))
		beam.LightEmission = 1
		beam.Width0 = 0.15
		beam.Width1 = 0.15
		beam.FaceCamera = true
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = stars[i].part
		stars[i].beam = beam
	end
	animate(duration, function(t, k)
		local fade = math.min(1, (1 - k) * 4)
		for _, st in stars do
			local on = math.clamp((t - st.at) / 0.2, 0, 1)
			local twinkle = 0.75 + 0.25 * math.sin(t * 8 + st.at * 30)
			st.part.Size = Vector3.one * 0.7 * on * twinkle * fade + Vector3.one * 0.01
			if st.beam then
				st.beam.Transparency = NumberSequence.new(1 - 0.7 * on * fade)
			end
		end
	end, function()
		for _, st in stars do
			st.part:Destroy()
		end
	end)
end

-- Cósmica+: disco de galaxia con dos brazos en espiral girando bajo la mascota
local function galaxyDisc(getCenter: () -> Vector3, duration: number)
	local dots = {}
	local n = 70
	for i = 1, n do
		local d = (i / n) * 9 + 0.8
		dots[i] = {
			part = fxPart(Enum.PartType.Ball, WHITE, Vector3.one * (0.55 - i / n * 0.3), CFrame.new(getCenter())),
			d = d,
			a0 = d * 0.7 + (i % 2) * math.pi,
			h = i / n,
		}
	end
	animate(duration, function(t, k)
		local c = getCenter() - Vector3.new(0, 2.2, 0)
		local alpha = fadeAlpha(k)
		for _, dot in dots do
			local a = dot.a0 + t * (3 - dot.d * 0.2)
			local r = dot.d * (0.3 + 0.7 * math.min(1, k * 4))
			dot.part.Position = c + Vector3.new(math.cos(a) * r, math.sin(a * 2) * 0.15, math.sin(a) * r)
			dot.part.Color = Color3.fromHSV((dot.h * 0.6 + t * 0.25) % 1, 0.55, 1)
			dot.part.Transparency = 1 - alpha
		end
	end, function()
		for _, dot in dots do
			dot.part:Destroy()
		end
	end)
end

-- Singular: un agujero negro traga la luz alrededor antes de la supernova
local function blackHole(center: Vector3, duration: number)
	local core = fxPart(Enum.PartType.Ball, Color3.new(0, 0, 0), Vector3.one * 0.5, CFrame.new(center), Enum.Material.SmoothPlastic)
	local disc = fxPart(Enum.PartType.Cylinder, Color3.fromRGB(230, 220, 255), Vector3.new(0.1, 1, 1), CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)))
	disc.Transparency = 0.3
	local motes = {}
	for i = 1, 60 do
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.5) * 0.4, math.random() - 0.5).Unit
		motes[i] = {
			part = fxPart(Enum.PartType.Ball, Color3.fromHSV(0.7 + math.random() * 0.2, 0.3, 1), Vector3.one * 0.35, CFrame.new(center + dir * 22)),
			dir = dir,
			delay = math.random() * 0.5,
		}
	end
	TweenService:Create(cc, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Brightness = -0.45,
		Saturation = -0.6,
		Contrast = 0.4,
	}):Play()
	animate(duration, function(t, k)
		local grow = 0.5 + 5 * math.sin(k * math.pi * 0.5)
		core.Size = Vector3.one * grow
		disc.Size = Vector3.new(0.1, grow * 2.4, grow * 2.4)
		disc.CFrame = CFrame.new(center) * CFrame.Angles(0.3, t * 4, math.rad(90))
		for _, m in motes do
			local kk = math.clamp((t - m.delay) / (duration - m.delay), 0, 1)
			local r = 22 * (1 - kk * kk)
			local swirl = kk * 6
			local d = m.dir
			local rotated = Vector3.new(d.X * math.cos(swirl) - d.Z * math.sin(swirl), d.Y, d.X * math.sin(swirl) + d.Z * math.cos(swirl))
			m.part.Position = center + rotated * r
		end
	end, function()
		core:Destroy()
		disc:Destroy()
		for _, m in motes do
			m.part:Destroy()
		end
	end)
end

-- Tarjeta de título en pantalla para el dueño (Legendaria+)
local titleGui = Instance.new("ScreenGui")
titleGui.Name = "HatchTitle"
titleGui.ResetOnSpawn = false
titleGui.IgnoreGuiInset = true
titleGui.DisplayOrder = 20
titleGui.Parent = player:WaitForChild("PlayerGui")

local function titleCard(rarity: Rarities.Rarity, hold: number)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.3)
	frame.Size = UDim2.fromOffset(900, 170)
	frame.BackgroundTransparency = 1
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = frame
	local big = Instance.new("TextLabel")
	big.Size = UDim2.new(1, 0, 0.62, 0)
	big.BackgroundTransparency = 1
	big.Font = Enum.Font.GothamBlack
	big.TextScaled = true
	big.TextColor3 = WHITE
	big.Text = TITLES[rarity.id] or rarity.name
	local gradient = Instance.new("UIGradient")
	gradient.Color = rarityColors(rarity)
	if rarity.id ~= "Cosmic" and rarity.id ~= "Mythic" then
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, rarity.color),
			ColorSequenceKeypoint.new(0.5, rarity.color:Lerp(WHITE, 0.7)),
			ColorSequenceKeypoint.new(1, rarity.color),
		})
	end
	gradient.Parent = big
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(10, 8, 25)
	stroke.Parent = big
	big.Parent = frame
	local small = Instance.new("TextLabel")
	small.Position = UDim2.fromScale(0, 0.64)
	small.Size = UDim2.new(1, 0, 0.32, 0)
	small.BackgroundTransparency = 1
	small.Font = Enum.Font.GothamBold
	small.TextScaled = true
	small.TextColor3 = rarity.color:Lerp(WHITE, 0.4)
	small.Text = string.format("%s · %s", rarity.creature, rarity.species)
	local smallStroke = Instance.new("UIStroke")
	smallStroke.Thickness = 3
	smallStroke.Color = Color3.fromRGB(10, 8, 25)
	smallStroke.Parent = small
	small.Parent = frame
	frame.Parent = titleGui

	TweenService:Create(scale, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	animate(hold, function(t)
		gradient.Offset = Vector2.new(math.sin(t * 2) * 0.4, 0)
		gradient.Rotation = t * 30
	end, function()
		local info = TweenInfo.new(0.4)
		TweenService:Create(scale, info, { Scale = 1.3 }):Play()
		for _, l in { big, small } do
			TweenService:Create(l, info, { TextTransparency = 1 }):Play()
		end
		TweenService:Create(stroke, info, { Transparency = 1 }):Play()
		TweenService:Create(smallStroke, info, { Transparency = 1 }):Play()
		task.delay(0.45, function()
			frame:Destroy()
		end)
	end)
end

-- Cámara cinematográfica (solo el dueño, Legendaria+).
-- Con `forward`, se mueve en un arco frente a la mascota en vez de rodearla.
local function cinematic(getCenter: () -> Vector3, duration: number, tier: number, forward: Vector3?)
	local name = "HatchCam" .. tostring(os.clock())
	local t = 0
	local startAngle = math.random() * math.pi * 2
	RunService:BindToRenderStep(name, Enum.RenderPriority.Camera.Value + 2, function(dt)
		t += dt
		local c = getCenter()
		local pos: Vector3
		if forward then
			local a = math.sin(t * 0.35) * 0.75
			local dir = Vector3.new(forward.X * math.cos(a) - forward.Z * math.sin(a), 0, forward.X * math.sin(a) + forward.Z * math.cos(a))
			local dist = math.max(10, 15 - t * 0.6)
			pos = c + dir * dist + Vector3.new(0, 2.5 + math.sin(t * 0.8) * 0.5, 0)
		else
			local a = startAngle + t * (0.5 + tier * 0.04)
			local dist = math.max(9, 18 - t * 2.5)
			pos = c + Vector3.new(math.cos(a) * dist, 2.5 + math.sin(t) * 0.8, math.sin(a) * dist)
		end
		camera.CFrame = CFrame.lookAt(pos, c + Vector3.new(0, 0.6, 0))
	end)
	task.delay(duration, function()
		RunService:UnbindFromRenderStep(name)
	end)
end

-- ===== Utilidades de animación =====
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
-- suelo = todo lo sólido: piso de la Luna, césped y plataforma del corral, piso de la base
groundParams.FilterDescendantsInstances = { workspace.Terrain, workspace:WaitForChild("Moon"):WaitForChild("Floor"), workspace:WaitForChild("Zoos"), workspace:WaitForChild("Hub") }
groundParams.RespectCanCollide = true

local function groundBelow(pos: Vector3): number
	local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -80, 0), groundParams)
	return if hit then hit.Position.Y else pos.Y - 3
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Rebote amortiguado (para aplastar y estirar)
local function spring(t: number, amp: number, freq: number, decay: number): number
	return amp * math.exp(-decay * t) * math.cos(freq * t)
end

-- Se disuelve en una espiral de luz que sube
local function dissolveFx(rarity: Rarities.Rarity, getPos: () -> Vector3, duration: number)
	local c = getPos()
	column(c - Vector3.new(0, 2, 0), rarity.color:Lerp(WHITE, 0.4), 45, 1.2, duration + 0.5)
	local motes = {}
	local n = 22
	for i = 1, n do
		motes[i] = fxPart(Enum.PartType.Ball, rarity.color:Lerp(WHITE, (i % 3) * 0.3), Vector3.one * 0.4, CFrame.new(c))
	end
	animate(duration, function(t, k)
		local center = getPos()
		for i, m in motes do
			local a = i / n * math.pi * 2 + t * 7
			local r = 3.8 * (1 - k * 0.8)
			m.Position = center + Vector3.new(math.cos(a) * r, (i / n - 0.5) * 3 * (1 - k) + k * 5, math.sin(a) * r)
			m.Transparency = k * 0.7
		end
	end, function()
		for _, m in motes do
			m:Destroy()
		end
	end)
end

-- Se completan más abajo, cuando se crea el Inventario
local inventoryButton: TextButton? = nil
local onInventoryArrive: (Rarities.Rarity) -> () = function(_) end

-- Ícono que vuela desde la mascota hasta el botón de Inventario (solo el dueño)
local function flyToInventory(rarity: Rarities.Rarity, worldPos: Vector3)
	local button = inventoryButton
	local template = petsFolder:FindFirstChild(rarity.id) :: MeshPart?
	if not button or not template then
		onInventoryArrive(rarity)
		return
	end
	local screen = camera:WorldToViewportPoint(worldPos)
	local vf = Instance.new("ViewportFrame")
	vf.AnchorPoint = Vector2.new(0.5, 0.5)
	vf.Position = UDim2.fromOffset(screen.X, screen.Y)
	vf.Size = UDim2.fromOffset(130, 130)
	vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(200, 200, 210)
	vf.LightColor = Color3.new(1, 1, 1)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.Parent = vf
	vf.CurrentCamera = cam
	local rigTemplate = rigsFolder and rigsFolder:FindFirstChild(rarity.id) :: Model?
	local setIcon: (CFrame) -> ()
	local span: number
	if rigTemplate then
		local m = rigTemplate:Clone()
		m:ScaleTo(3 / ((rigTemplate:GetAttribute("Height") :: number?) or 3))
		m.Parent = vf
		local _, ext = m:GetBoundingBox()
		span = math.max(ext.X, ext.Y, ext.Z) * 0.9
		setIcon = function(cf)
			m:PivotTo(cf)
		end
	else
		local icon = template:Clone()
		local size = template.Size * (3 / template.Size.Y)
		icon.Size = size
		icon.Parent = vf
		span = math.max(size.X, size.Y, size.Z)
		setIcon = function(cf)
			icon.CFrame = cf
		end
	end
	setIcon(CFrame.Angles(0, math.pi + 0.6, 0))
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.3, span * 1.8), Vector3.zero)
	local glow = Instance.new("UIStroke")
	glow.Color = rarity.color
	glow.Thickness = 0
	glow.Parent = vf
	vf.Parent = titleGui

	local target = button.AbsolutePosition + button.AbsoluteSize / 2
	local info = TweenInfo.new(0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(vf, info, { Position = UDim2.fromOffset(target.X, target.Y), Size = UDim2.fromOffset(34, 34) }):Play()
	animate(0.75, function(t)
		setIcon(CFrame.Angles(0, math.pi + t * 8, 0))
	end, function()
		vf:Destroy()
		onInventoryArrive(rarity)
	end)
end

-- ===== Coreografías por piezas (PetChoreo) =====
local Choreo = require(script:WaitForChild("PetChoreo"))
local H = {
	camera = camera,
	ring = ring,
	ball = ball,
	burst = burst,
	column = column,
	shake = shake,
	screenFlash = screenFlash,
	fxPart = fxPart,
	cinematic = cinematic,
	dissolveFx = dissolveFx,
	flyToInventory = flyToInventory,
	rarityColors = rarityColors,
	groundBelow = groundBelow,
	galaxyDisc = galaxyDisc,
	constellation = constellation,
	auroraRibbons = auroraRibbons,
}

-- ===== Mascota que sale del huevo =====
local function spawnPet(rarity: Rarities.Rarity, position: Vector3, ownerName: string, ownerUserId: number)
	local template = (petsFolder:FindFirstChild(rarity.id) or petsFolder:FindFirstChild((rarity :: any).choreo or "") or petsFolder:FindFirstChildWhichIsA("BasePart")) :: MeshPart?
	if not template then
		return
	end
	local tier = rarity.tier
	local isOwner = ownerUserId == player.UserId
	local colors = rarityColors(rarity)
	local custom = Choreo.has((rarity :: any).choreo or rarity.id, (rarity :: any).rig) -- cada mascota con esqueleto tiene su propia coreografía

	local pet = template:Clone()
	local baseSize = template.Size * ((3 + tier * 0.4) / template.Size.Y)
	pet.Size = baseSize * 0.01
	pet.Anchored = true
	pet.CanCollide = false
	pet.CanQuery = false
	pet.CanTouch = false
	pet.CFrame = CFrame.new(position)

	local light = Instance.new("PointLight")
	light.Color = rarity.color
	light.Range = 10 + tier * 2
	light.Brightness = 0.8 + tier * 0.25
	light.Parent = pet

	local glitterAtt = Instance.new("Attachment")
	glitterAtt.Parent = pet
	local glitter = Instance.new("ParticleEmitter")
	glitter.Color = colors
	glitter.LightEmission = 1
	glitter.Size = NumberSequence.new(0.4, 0)
	glitter.Speed = NumberRange.new(1, 3)
	glitter.SpreadAngle = Vector2.new(180, 180)
	glitter.Lifetime = NumberRange.new(0.5, 1)
	glitter.Rate = tier * 5
	glitter.Parent = glitterAtt

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(260, 60)
	billboard.StudsOffset = Vector3.new(0, baseSize.Y * 0.5 + 1.8, 0)
	billboard.AlwaysOnTop = true
	billboard.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = rarity.color
	label.TextStrokeTransparency = 0.2
	label.Text = if ownerName ~= "" then string.format("%s\n%s", rarity.creature, ownerName) else rarity.creature
	label.Parent = billboard
	billboard.Parent = pet

	pet.Parent = workspace

	local pre = if custom then (if tier >= 7 then 0.4 else 0) elseif tier >= 9 then 1.6 elseif tier >= 7 then 1.0 else 0
	local hoverEnd = pre + 1.4 + tier * 0.4
	local EXIT = 1.0
	local start = position
	local hover = position + Vector3.new(0, 2 + tier * 0.25, 0)
	local function center(): Vector3
		return pet.Position
	end

	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local near = if root then math.clamp(1 - (root.Position - position).Magnitude / 120, 0.2, 1) else 0.2

	-- Antes de aparecer (solo las más raras)
	if tier >= 9 and not custom then
		blackHole(hover, pre)
	elseif tier >= 7 and not custom then
		TweenService:Create(cc, TweenInfo.new(pre), { Brightness = -0.3, Saturation = -0.3 }):Play()
		burst(start, colors, 20, 6, 0.6)
	end
	if isOwner and tier >= 5 and not custom then
		cinematic(center, hoverEnd - 0.05, tier)
	end

	-- La revelación: cada nivel suma algo nuevo
	task.delay(pre, function()
		billboard.Enabled = true
		burst(start, colors, 25 + tier * 15, 18 + tier * 4, 0.8 + tier * 0.1)
		ball(start, WHITE, 1, 5 + tier * 1.5, 0.35)
		if tier >= 2 then
			ring(start, rarity.color, 2, 14 + tier * 3, 0.7)
		end
		if tier >= 3 then
			column(start, rarity.color, 30 + tier * 12, 1.5 + tier * 0.3, 1.1)
		end
		if tier >= 4 then
			task.delay(0.2, function()
				ring(start + Vector3.new(0, 1, 0), rarity.color:Lerp(WHITE, 0.5), 4, 26 + tier * 4, 0.9)
			end)
			ball(start, rarity.color, 2, 10 + tier * 2, 0.8)
		end
		local showTime = hoverEnd - pre
		if tier >= 5 then
			rays(center, rarity.color:Lerp(WHITE, 0.3), 6 + tier, 5 + tier, if custom then 2.2 else showTime)
		end
		-- las mascotas con coreografía propia traen sus propios efectos: no se encima nada
		if tier >= 6 and not custom then
			auroraRibbons(center, showTime)
		end
		if tier >= 7 and not custom then
			constellation(hover, rarity.color, showTime)
		end
		if tier >= 8 and not custom then
			galaxyDisc(center, showTime)
		end
		if tier >= 9 and not custom then
			ball(hover, WHITE, 2, 70, 1.2)
			ring(start, WHITE, 4, 160, 1.6)
			ring(start + Vector3.new(0, 3, 0), Color3.fromRGB(200, 170, 255), 4, 110, 1.3)
		end
		if tier >= 9 and not custom then
			screenFlash(1.4, WHITE)
			shake(5, 1.4)
		elseif tier >= 5 then
			screenFlash(0.35 + tier * 0.08, WHITE:Lerp(rarity.color, 0.35))
			shake((1 + tier * 0.4) * (if isOwner then 1 else near), 0.8)
		elseif isOwner then
			shake(0.4 + tier * 0.2, 0.35)
		end
		if isOwner and tier >= 5 then
			titleCard(rarity, if custom then 3.2 else showTime)
		end
	end)

	if custom then
		Choreo.run(H, rarity, pet, start, isOwner, billboard, pre)
		return
	end

	-- Resto de mascotas: aparece, flota y al final se disuelve en luz
	local exiting = false
	local lastPos = start
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local camPos = camera.CFrame.Position
		local pos: Vector3
		local scale: number
		local spin = 0
		if t < pre then
			pos = start
			scale = 0.01
		elseif t < hoverEnd then
			local tt = t - pre
			local rise = math.min(tt / 0.6, 1)
			local eased = 1 - (1 - rise) ^ 3
			scale = if tt < 0.6 then math.max(0.01, eased * (1 + 0.3 * math.sin(eased * math.pi))) else 1
			pos = start:Lerp(hover, eased) + Vector3.new(0, math.sin(tt * 3) * 0.3, 0)
			spin = (1 - eased) * math.pi * 2 * (1 + math.floor(tier / 3))
		else
			local k = math.min((t - hoverEnd) / EXIT, 1)
			if not exiting then
				exiting = true
				billboard.Enabled = false
				dissolveFx(rarity, center, EXIT)
			end
			pos = hover + Vector3.new(0, k * k * 4, 0)
			scale = math.max(0.01, 1 - k * k)
			spin = k * k * 12
			if k >= 1 then
				conn:Disconnect()
				pet:Destroy()
				ball(lastPos, WHITE, 0.5, 5, 0.35)
				burst(lastPos, colors, 20 + tier * 3, 12, 0.6)
				if isOwner then
					flyToInventory(rarity, lastPos)
				end
				return
			end
		end
		lastPos = pos
		pet.Size = baseSize * scale
		pet.CFrame = CFrame.lookAt(pos, Vector3.new(camPos.X, pos.Y, camPos.Z)) * CFrame.Angles(0, spin, 0)
	end)
end

hatchFx.OnClientEvent:Connect(function(rarityId: string, position: Vector3, ownerName: string, ownerUserId: number?, _mut: string?, sp: string?)
	local rarity = Rarities.byId[rarityId]
	if rarity then
		-- la especie que tocó (nombre y modelo propios, coreografía de su rareza)
		local info = Rarities.pet(rarityId, sp)
		local view = setmetatable({ creature = info.creature, species = info.species, rig = info.key }, { __index = rarity })
		spawnPet(view :: any, position, ownerName, ownerUserId or 0)
	end
end)

-- ===== Índice estelar =====
local gui = Instance.new("ScreenGui")
gui.Name = "PetGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: number, color: Color3, font: Enum.Font?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.GothamBold
	l.TextSize = size
	l.TextColor3 = color
	l.Text = text
	l.Parent = parent
	return l
end

local indexButton = Instance.new("TextButton")
indexButton.AnchorPoint = Vector2.new(0, 0.5)
indexButton.Position = UDim2.new(0, 20, 0.5, 54)
indexButton.Size = UDim2.fromOffset(150, 44)
indexButton.BackgroundColor3 = PANEL
indexButton.TextColor3 = TEXT
indexButton.Font = Enum.Font.GothamBold
indexButton.TextSize = 16
indexButton.Text = "Índice"
corner(indexButton, 10)
indexButton.Parent = gui

local panel = Instance.new("Frame")
panel.Name = "IndexPanel"
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.Size = UDim2.fromOffset(720, 600)
panel.BackgroundColor3 = PANEL
panel.Visible = false
corner(panel, 18)
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = Color3.fromRGB(80, 70, 140)
panelStroke.Thickness = 2
panelStroke.Parent = panel
panel.Parent = gui

local titleLabel = label(panel, "Índice estelar", 26, TEXT, Enum.Font.GothamBlack)
titleLabel.Position = UDim2.fromOffset(24, 14)
titleLabel.Size = UDim2.fromOffset(300, 36)
titleLabel.TextXAlignment = Enum.TextXAlignment.Left

local progressLabel = label(panel, "0/9 descubiertas", 16, Color3.fromRGB(180, 175, 220))
progressLabel.Position = UDim2.fromOffset(24, 46)
progressLabel.Size = UDim2.fromOffset(300, 22)
progressLabel.TextXAlignment = Enum.TextXAlignment.Left

local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0)
closeButton.Position = UDim2.new(1, -16, 0, 16)
closeButton.Size = UDim2.fromOffset(40, 40)
closeButton.BackgroundColor3 = DARK
closeButton.Text = "X"
closeButton.TextColor3 = TEXT
closeButton.Font = Enum.Font.GothamBlack
closeButton.TextSize = 18
corner(closeButton, 10)
closeButton.Parent = panel

local grid = Instance.new("Frame")
grid.Position = UDim2.fromOffset(24, 80)
grid.Size = UDim2.new(1, -48, 0, 420)
grid.BackgroundTransparency = 1
local layout = Instance.new("UIGridLayout")
layout.CellSize = UDim2.fromOffset(212, 132)
layout.CellPadding = UDim2.fromOffset(12, 12)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = grid
grid.Parent = panel

local infoBar = Instance.new("Frame")
infoBar.Position = UDim2.new(0, 24, 1, -92)
infoBar.Size = UDim2.new(1, -48, 0, 72)
infoBar.BackgroundColor3 = DARK
corner(infoBar, 12)
infoBar.Parent = panel
local infoTitle = label(infoBar, "Toca una mascota para ver su ficha", 18, TEXT, Enum.Font.GothamBlack)
infoTitle.Position = UDim2.fromOffset(16, 8)
infoTitle.Size = UDim2.new(1, -32, 0, 24)
infoTitle.TextXAlignment = Enum.TextXAlignment.Left
local infoDesc = label(infoBar, "", 15, Color3.fromRGB(190, 185, 225), Enum.Font.Gotham)
infoDesc.Position = UDim2.fromOffset(16, 34)
infoDesc.Size = UDim2.new(1, -32, 0, 32)
infoDesc.TextXAlignment = Enum.TextXAlignment.Left
infoDesc.TextWrapped = true

-- Animación propia de cada mascota en el Índice: devuelve desplazamiento y giro
type Anim = (t: number, h: number) -> (Vector3, CFrame)
local anims: { [string]: Anim } = {
	-- Lunito: salta de cráter en cráter
	Common = function(t, h)
		return Vector3.new(0, math.abs(math.sin(t * 4)) * h * 0.18, 0), CFrame.Angles(0, math.sin(t * 1.2) * 0.4, 0)
	end,
	-- Crateruga: camina lenta, balanceándose
	Uncommon = function(t, h)
		return Vector3.new(math.sin(t * 0.7) * h * 0.08, 0, 0), CFrame.Angles(0, math.sin(t * 0.7) * 0.7, math.sin(t * 1.4) * 0.06)
	end,
	-- Zorrocometa: gira veloz persiguiendo su cola
	Rare = function(t, h)
		return Vector3.new(0, math.abs(math.sin(t * 3)) * h * 0.08, 0), CFrame.Angles(0, t * 2.4, 0)
	end,
	-- Nebulobo: levanta la cabeza para aullar
	Epic = function(t, h)
		local k = math.max(0, math.sin(t * 1.3))
		return Vector3.new(0, k * h * 0.05, 0), CFrame.Angles(k * 0.45, math.sin(t * 0.5) * 0.3, 0)
	end,
	-- Solarex: pose real, gira despacio con orgullo
	Legendary = function(t, h)
		return Vector3.new(0, math.sin(t * 1.5) * h * 0.05, 0), CFrame.Angles(0, math.sin(t * 0.5) * 0.9, 0)
	end,
	-- Auroragón: firme en el suelo, respira hondo y pisa fuerte de vez en cuando
	Mythic = function(t, h)
		local stomp = math.max(0, math.sin(t * 1.6)) ^ 6
		return Vector3.new(0, stomp * h * 0.06, 0),
			CFrame.Angles(math.sin(t * 2) * 0.04 - stomp * 0.06, math.sin(t * 0.45) * 0.7, stomp * 0.08)
	end,
	-- Ballenastral: nada ondulando
	Celestial = function(t, h)
		return Vector3.new(0, math.sin(t * 1.1) * h * 0.12, 0), CFrame.Angles(math.cos(t * 1.1) * 0.22, t * 0.4, 0)
	end,
	-- Galaxifénix: planea girando con alas inclinadas
	Cosmic = function(t, h)
		return Vector3.new(0, math.sin(t * 1.6) * h * 0.08, 0), CFrame.Angles(math.sin(t * 1.6) * 0.06, math.sin(t * 0.5) * 0.6, math.sin(t * 0.8) * 0.08)
end,
	-- Singularis: flota como en gravedad cero, dando vueltecitas juguetonas
	Singular = function(t, h)
		return Vector3.new(0, math.sin(t * 2.1) * h * 0.06, 0),
			CFrame.Angles(math.sin(t * 2.1 - 0.8) * 0.06, math.sin(t * 0.6) * 0.7, math.sin(t * 1.1) * 0.08)
	end,
}

type Card = {
	rarity: Rarities.Rarity,
	vf: ViewportFrame,
	pet: MeshPart?,
	model: Model?,
	baseSize: Vector3,
	height: number,
	name: TextLabel,
	count: TextLabel,
	stroke: UIStroke,
	discovered: boolean,
}
local cards: { Card } = {}

for i, r in Rarities.list do
	local card = Instance.new("TextButton")
	card.Text = ""
	card.AutoButtonColor = false
	card.BackgroundColor3 = DARK
	card.LayoutOrder = i
	corner(card, 12)
	local stroke = Instance.new("UIStroke")
	stroke.Color = r.color
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = card

	local vf = Instance.new("ViewportFrame")
	vf.Size = UDim2.new(1, 0, 1, -28)
	vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(170, 170, 190)
	vf.LightColor = Color3.fromRGB(255, 250, 240)
	vf.LightDirection = Vector3.new(-0.5, -1, -0.8)
	vf.Parent = card
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.Parent = vf
	vf.CurrentCamera = cam

	local template = petsFolder:FindFirstChild(r.id) :: MeshPart?
	local pet: MeshPart? = nil
	local model: Model? = nil
	local baseSize = Vector3.one
	local h = 3
	local rigTemplate = rigsFolder and rigsFolder:FindFirstChild(r.id) :: Model?
	if rigTemplate then
		local m = rigTemplate:Clone()
		m:ScaleTo(3 / ((rigTemplate:GetAttribute("Height") :: number?) or 3))
		m.Parent = vf
		model = m
		local _, ext = m:GetBoundingBox()
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.4, math.max(ext.X, ext.Y, ext.Z) * 1.9), Vector3.new(0, 0, 0))
	elseif template then
		local p = template:Clone()
		baseSize = template.Size * (3 / template.Size.Y)
		p.Size = baseSize
		p.CFrame = CFrame.Angles(0, math.pi, 0)
		p.Parent = vf
		pet = p
		h = 3
		local span = math.max(baseSize.X, baseSize.Y, baseSize.Z)
		cam.CFrame = CFrame.lookAt(Vector3.new(0, h * 0.12, span * 1.95), Vector3.new(0, 0, 0))
	end

	local rarityTag = label(card, r.name, 12, r.color, Enum.Font.GothamBold)
	rarityTag.Position = UDim2.fromOffset(10, 6)
	rarityTag.Size = UDim2.fromOffset(120, 16)
	rarityTag.TextXAlignment = Enum.TextXAlignment.Left

	local count = label(card, "", 13, TEXT, Enum.Font.GothamBold)
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.new(1, -10, 0, 6)
	count.Size = UDim2.fromOffset(60, 16)
	count.TextXAlignment = Enum.TextXAlignment.Right

	local name = label(card, "???", 16, TEXT, Enum.Font.GothamBlack)
	name.AnchorPoint = Vector2.new(0, 1)
	name.Position = UDim2.new(0, 0, 1, -6)
	name.Size = UDim2.new(1, 0, 0, 22)

	card.Parent = grid
	local entry: Card = {
		rarity = r,
		vf = vf,
		pet = pet,
		model = model,
		baseSize = baseSize,
		height = h,
		name = name,
		count = count,
		stroke = stroke,
		discovered = false,
	}
	table.insert(cards, entry)

	card.Activated:Connect(function()
		if entry.discovered then
			infoTitle.Text = string.format("%s · %s · %s", r.creature, r.species, r.name)
			infoTitle.TextColor3 = r.color
			infoDesc.Text = r.desc
		else
			infoTitle.Text = "??? · " .. r.name
			infoTitle.TextColor3 = r.color
			infoDesc.Text = "Todavía no la descubres. Rompe meteoritos de rareza " .. r.name .. " para encontrarla."
		end
	end)
end

local indexFolder = player:WaitForChild("Index", 30)

local function refresh()
	local found = 0
	for _, c in cards do
		local v = indexFolder and indexFolder:FindFirstChild(c.rarity.id) :: IntValue?
		local n = if v then v.Value else 0
		c.discovered = n > 0
		if c.discovered then
			found += 1
		end
		c.vf.ImageColor3 = if c.discovered then WHITE else Color3.new(0, 0, 0)
		if c.model and c.rarity.id == "Legendary" and c.discovered then
			c.vf.LightColor = Color3.fromRGB(255, 235, 200)
		end
		c.vf.ImageTransparency = if c.discovered then 0 else 0.15
		c.name.Text = if c.discovered then c.rarity.creature else "???"
		c.name.TextColor3 = if c.discovered then c.rarity.color:Lerp(WHITE, 0.3) else Color3.fromRGB(120, 115, 160)
		c.count.Text = if n > 0 then "x" .. n else ""
		c.stroke.Transparency = if c.discovered then 0 else 0.6
	end
	progressLabel.Text = string.format("%d/%d descubiertas", found, #cards)
end

if indexFolder then
	for _, v in indexFolder:GetChildren() do
		if v:IsA("IntValue") then
			v.Changed:Connect(refresh)
		end
	end
end
refresh()

indexButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
	if panel.Visible then
		refresh()
	end
end)
closeButton.Activated:Connect(function()
	panel.Visible = false
end)

RunService.RenderStepped:Connect(function()
	if not panel.Visible then
		return
	end
	local t = os.clock()
	for i, c in cards do
		if c.model then
			local offset, rot = anims[c.rarity.id](t + i * 0.37, c.height)
			c.model:PivotTo(CFrame.new(offset) * CFrame.Angles(0, math.pi + 0.6, 0) * rot)
		end
		local pet = c.pet
		if pet then
			local anim = anims[c.rarity.id]
			local offset, rot = anim(t + i * 0.37, c.height)
			pet.CFrame = CFrame.new(offset) * CFrame.Angles(0, math.pi, 0) * rot
			if c.rarity.id == "Singular" and c.discovered then
				pet.Size = c.baseSize * (1 + 0.04 * math.sin(t * 7))
				c.vf.Ambient = Color3.fromHSV((t * 0.15) % 1, 0.3, 0.8)
			elseif c.rarity.id == "Legendary" and c.discovered then
				c.vf.LightColor = Color3.fromRGB(255, 240, 200):Lerp(Color3.fromRGB(255, 190, 60), 0.5 + 0.5 * math.sin(t * 2))
			end
		end
	end
end)

-- ===== Inventario =====
local invButton = Instance.new("TextButton")
invButton.AnchorPoint = Vector2.new(0, 0.5)
invButton.Position = UDim2.new(0, 20, 0.5, 108)
invButton.Size = UDim2.fromOffset(150, 44)
invButton.BackgroundColor3 = PANEL
invButton.TextColor3 = TEXT
invButton.Font = Enum.Font.GothamBold
invButton.TextSize = 16
invButton.Text = "Mascotas"
corner(invButton, 10)
local invScale = Instance.new("UIScale")
invScale.Parent = invButton
invButton.Parent = gui
inventoryButton = invButton

local badge = Instance.new("TextLabel")
badge.AnchorPoint = Vector2.new(0.5, 0.5)
badge.Position = UDim2.new(1, -4, 0, 4)
badge.Size = UDim2.fromOffset(28, 22)
badge.BackgroundColor3 = Color3.fromRGB(255, 170, 60)
badge.TextColor3 = DARK
badge.Font = Enum.Font.GothamBlack
badge.TextSize = 13
badge.Text = ""
badge.Visible = false
corner(badge, 11)
badge.Parent = invButton
local unseen = 0

local invPanel = Instance.new("Frame")
invPanel.Name = "InventoryPanel"
invPanel.AnchorPoint = Vector2.new(0.5, 0.5)
invPanel.Position = UDim2.fromScale(0.5, 0.5)
invPanel.Size = UDim2.fromOffset(560, 470)
invPanel.BackgroundColor3 = PANEL
invPanel.Visible = false
corner(invPanel, 18)
local invStroke = Instance.new("UIStroke")
invStroke.Color = Color3.fromRGB(80, 70, 140)
invStroke.Thickness = 2
invStroke.Parent = invPanel
invPanel.Parent = gui

local invTitle = label(invPanel, "Inventario", 26, TEXT, Enum.Font.GothamBlack)
invTitle.Position = UDim2.fromOffset(24, 14)
invTitle.Size = UDim2.fromOffset(300, 36)
invTitle.TextXAlignment = Enum.TextXAlignment.Left
local invCount = label(invPanel, "", 16, Color3.fromRGB(180, 175, 220))
invCount.Position = UDim2.fromOffset(24, 46)
invCount.Size = UDim2.fromOffset(300, 22)
invCount.TextXAlignment = Enum.TextXAlignment.Left

local invClose = Instance.new("TextButton")
invClose.AnchorPoint = Vector2.new(1, 0)
invClose.Position = UDim2.new(1, -16, 0, 16)
invClose.Size = UDim2.fromOffset(40, 40)
invClose.BackgroundColor3 = DARK
invClose.Text = "X"
invClose.TextColor3 = TEXT
invClose.Font = Enum.Font.GothamBlack
invClose.TextSize = 18
corner(invClose, 10)
invClose.Parent = invPanel

local invList = Instance.new("ScrollingFrame")
invList.Position = UDim2.fromOffset(24, 80)
invList.Size = UDim2.new(1, -48, 1, -100)
invList.BackgroundTransparency = 1
invList.BorderSizePixel = 0
invList.ScrollBarThickness = 6
invList.AutomaticCanvasSize = Enum.AutomaticSize.Y
invList.CanvasSize = UDim2.new()
local invLayout = Instance.new("UIGridLayout")
invLayout.CellSize = UDim2.fromOffset(158, 160)
invLayout.CellPadding = UDim2.fromOffset(12, 12)
invLayout.SortOrder = Enum.SortOrder.LayoutOrder
invLayout.Parent = invList
invList.Parent = invPanel

local emptyLabel = label(invPanel, "Aún no tienes mascotas. ¡Rompe un meteorito!", 18, Color3.fromRGB(170, 165, 210), Enum.Font.GothamBold)
emptyLabel.AnchorPoint = Vector2.new(0.5, 0.5)
emptyLabel.Position = UDim2.fromScale(0.5, 0.55)
emptyLabel.Size = UDim2.fromOffset(460, 30)

type InvCard = { rarity: Rarities.Rarity, frame: Frame, pet: MeshPart?, model: Model?, count: TextLabel, scale: UIScale }
local invCards: { InvCard } = {}
for i = #Rarities.list, 1, -1 do
	-- las más raras primero
	local r = Rarities.list[i]
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = DARK
	frame.LayoutOrder = #Rarities.list - i
	frame.Visible = false
	corner(frame, 12)
	local st = Instance.new("UIStroke")
	st.Color = r.color
	st.Thickness = 2
	st.Parent = frame
	local sc = Instance.new("UIScale")
	sc.Parent = frame
	local vf = Instance.new("ViewportFrame")
	vf.Size = UDim2.new(1, 0, 1, -40)
	vf.BackgroundTransparency = 1
	vf.Ambient = Color3.fromRGB(170, 170, 190)
	vf.LightColor = Color3.fromRGB(255, 250, 240)
	vf.LightDirection = Vector3.new(-0.5, -1, -0.8)
	vf.Parent = frame
	local cam = Instance.new("Camera")
	cam.FieldOfView = 35
	cam.Parent = vf
	vf.CurrentCamera = cam
	local template = petsFolder:FindFirstChild(r.id) :: MeshPart?
	local pet: MeshPart? = nil
	local model: Model? = nil
	local rigTemplate = rigsFolder and rigsFolder:FindFirstChild(r.id) :: Model?
	if rigTemplate then
		local m = rigTemplate:Clone()
		m:ScaleTo(3 / ((rigTemplate:GetAttribute("Height") :: number?) or 3))
		m.Parent = vf
		model = m
		local _, ext = m:GetBoundingBox()
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.4, math.max(ext.X, ext.Y, ext.Z) * 1.9), Vector3.zero)
	elseif template then
		local p = template:Clone()
		local size = template.Size * (3 / template.Size.Y)
		p.Size = size
		p.CFrame = CFrame.Angles(0, math.pi, 0)
		p.Parent = vf
		pet = p
		cam.CFrame = CFrame.lookAt(Vector3.new(0, 0.35, math.max(size.X, size.Y, size.Z) * 1.9), Vector3.zero)
	end
	local name = label(frame, r.creature, 15, r.color:Lerp(WHITE, 0.3), Enum.Font.GothamBlack)
	name.AnchorPoint = Vector2.new(0, 1)
	name.Position = UDim2.new(0, 0, 1, -20)
	name.Size = UDim2.new(1, 0, 0, 20)
	local rar = label(frame, r.name, 12, r.color, Enum.Font.GothamBold)
	rar.AnchorPoint = Vector2.new(0, 1)
	rar.Position = UDim2.new(0, 0, 1, -4)
	rar.Size = UDim2.new(1, 0, 0, 16)
	local count = label(frame, "", 14, TEXT, Enum.Font.GothamBlack)
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.new(1, -8, 0, 6)
	count.Size = UDim2.fromOffset(50, 18)
	count.TextXAlignment = Enum.TextXAlignment.Right
	frame.Parent = invList
	table.insert(invCards, { rarity = r, frame = frame, pet = pet, model = model, count = count, scale = sc })
end

local function refreshInventory()
	local total = 0
	for _, c in invCards do
		local v = indexFolder and indexFolder:FindFirstChild(c.rarity.id) :: IntValue?
		local n = if v then v.Value else 0
		total += n
		c.frame.Visible = n > 0
		c.count.Text = "x" .. n
	end
	emptyLabel.Visible = total == 0
	invCount.Text = string.format("%d mascota%s", total, if total == 1 then "" else "s")
end
refreshInventory()

-- Llega una mascota: el botón rebota y muestra cuántas nuevas hay
onInventoryArrive = function(rarity: Rarities.Rarity)
	unseen += 1
	badge.Text = "+" .. unseen
	badge.Visible = true
	invScale.Scale = 1.3
	TweenService:Create(invScale, TweenInfo.new(0.45, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local flash = Instance.new("UIStroke")
	flash.Color = rarity.color
	flash.Thickness = 4
	flash.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	flash.Parent = invButton
	TweenService:Create(flash, TweenInfo.new(0.6), { Transparency = 1, Thickness = 10 }):Play()
	Debris:AddItem(flash, 0.7)
	refreshInventory()
	for _, c in invCards do
		if c.rarity == rarity and invPanel.Visible then
			c.scale.Scale = 1.15
			TweenService:Create(c.scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
end

if indexFolder then
	for _, v in indexFolder:GetChildren() do
		if v:IsA("IntValue") then
			v.Changed:Connect(function()
				if invPanel.Visible then
					refreshInventory()
				end
			end)
		end
	end
end

invButton.Activated:Connect(function()
	local hudOpen = player.PlayerGui:FindFirstChild("HudOpen") :: BindableEvent?
	if hudOpen then
		unseen = 0
		badge.Visible = false
		hudOpen:Fire("pets")
		return
	end
	invPanel.Visible = not invPanel.Visible
	if invPanel.Visible then
		panel.Visible = false
		unseen = 0
		badge.Visible = false
		refreshInventory()
	end
end)
invClose.Activated:Connect(function()
	invPanel.Visible = false
end)
indexButton.Activated:Connect(function()
	if panel.Visible then
		invPanel.Visible = false
	end
end)

RunService.RenderStepped:Connect(function()
	if not invPanel.Visible then
		return
	end
	local t = os.clock()
	for i, c in invCards do
		if c.model and c.frame.Visible then
			c.model:PivotTo(CFrame.new(0, math.sin(t * 2 + i) * 0.08, 0) * CFrame.Angles(0, math.pi + 0.6 + math.sin(t * 0.8 + i) * 0.6, 0))
		end
		if c.pet and c.frame.Visible then
			c.pet.CFrame = CFrame.new(0, math.sin(t * 2 + i) * 0.08, 0) * CFrame.Angles(0, math.pi + math.sin(t * 0.8 + i) * 0.6, 0)
		end
	end
end)

-- ===== Panel de pruebas (solo creador / Studio) =====
local function buildDevPanel()
	local toggle = Instance.new("TextButton")
	toggle.AnchorPoint = Vector2.new(1, 0)
	toggle.Position = UDim2.new(1, -20, 0, 80)
	toggle.Size = UDim2.fromOffset(170, 40)
	toggle.BackgroundColor3 = Color3.fromRGB(60, 40, 90)
	toggle.TextColor3 = TEXT
	toggle.Font = Enum.Font.GothamBold
	toggle.TextSize = 15
	toggle.Text = "Probar meteoritos"
	corner(toggle, 10)
	toggle.Parent = gui

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(1, 0)
	box.Position = UDim2.new(1, -20, 0, 126)
	box.Size = UDim2.fromOffset(170, 0)
	box.AutomaticSize = Enum.AutomaticSize.Y
	box.BackgroundColor3 = PANEL
	box.Visible = false
	corner(box, 12)
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = box
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = box
	for i, r in Rarities.list do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 30)
		b.BackgroundColor3 = DARK
		b.TextColor3 = r.color
		b.Font = Enum.Font.GothamBold
		b.TextSize = 15
		b.Text = r.name
		b.LayoutOrder = i
		corner(b, 8)
		local s = Instance.new("UIStroke")
		s.Color = r.color
		s.Thickness = 1
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.Parent = b
		b.Parent = box
		b.Activated:Connect(function()
			devSpawn:FireServer(r.id)
		end)
	end
	local note = label(box, "Cae frente a ti", 12, Color3.fromRGB(170, 165, 210), Enum.Font.Gotham)
	note.Size = UDim2.new(1, 0, 0, 16)
	note.LayoutOrder = 100
	box.Parent = gui
	toggle.Activated:Connect(function()
		box.Visible = not box.Visible
	end)
end

if player:GetAttribute("IsDev") == true then
	buildDevPanel()
else
	local conn: RBXScriptConnection
	conn = player:GetAttributeChangedSignal("IsDev"):Connect(function()
		if player:GetAttribute("IsDev") == true then
			conn:Disconnect()
			buildDevPanel()
		end
	end)
end

-- Comando /meteoro: el servidor lo valida; aquí solo mostramos ayuda si no se entiende
local commands = TextChatService:WaitForChild("TextChatCommands", 10)
local meteorCommand = commands and commands:FindFirstChild("MeteoroCommand") :: TextChatCommand?
if meteorCommand then
	meteorCommand.Triggered:Connect(function(source: TextSource, text: string)
		if source.UserId ~= player.UserId then
			return
		end
		local arg = text:match("^%S+%s+(.+)$")
		local rarity = if arg then Rarities.fromText(arg) else nil
		if rarity then
			devSpawn:FireServer(rarity.id)
		else
			local channels = TextChatService:FindFirstChild("TextChannels")
			local general = channels and channels:FindFirstChild("RBXGeneral") :: TextChannel?
			if general then
				general:DisplaySystemMessage("Uso: /meteoro común, poco común, rara, épica, legendaria, mítica, celestial, cósmica o singular")
			end
		end
	end)
end

gui.Parent = player:WaitForChild("PlayerGui")

]==]
return nil