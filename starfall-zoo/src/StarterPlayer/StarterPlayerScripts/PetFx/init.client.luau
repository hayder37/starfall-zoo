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
	-- destello suave: antes llegaba a dejar la pantalla blanca y encandilaba
	brightness = math.min(brightness * 0.3, 0.12)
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
	p.Transparency = 0.55
	to = math.min(to, 14)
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
	p.Transparency = 0.55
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
	light.Range = 8 + tier
	light.Brightness = 0.25 + tier * 0.04 -- suave: antes dejaba el piso blanco y encandilaba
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
		-- cada especie con su propia coreografía (si la tiene); si no, la de su rareza
		local own = if Choreo.has(info.key, info.key) then info.key else nil
		local view = setmetatable({ creature = info.creature, species = info.species, rig = info.key, choreo = own }, { __index = rarity })
		spawnPet(view :: any, position, ownerName, ownerUserId or 0)
	end
end)

-- ===== Índice estelar =====
-- Una sección por rareza con TODAS sus especies (silueta si aún no la descubres) y una ficha grande
-- de la mascota elegida. Los modelos se animan por piezas: cola, orejas, alas, aletas y patas.
local Eco = require(Shared:WaitForChild("Economy"))
local gui = Instance.new("ScreenGui")
gui.Name = "PetGui"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 5

local BG = Color3.fromRGB(24, 20, 48)
local BG2 = Color3.fromRGB(38, 32, 72)
local MUTED = Color3.fromRGB(175, 168, 215)
local GOLD = Color3.fromRGB(255, 200, 80)
local ACCENT = Color3.fromRGB(70, 150, 255)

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

local function outline(t: TextLabel, color: Color3, th: number)
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Color = color
	s.Thickness = th
	s.Parent = t
end

local function gradient(parent: Instance, a: Color3, b: Color3, rot: number)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(a, b)
	g.Rotation = rot
	g.Parent = parent
	return g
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
panel.Size = UDim2.fromOffset(900, 600)
panel.BackgroundColor3 = BG
panel.Visible = false
corner(panel, 22)
local panelStroke = Instance.new("UIStroke")
panelStroke.Color = ACCENT
panelStroke.Thickness = 3
panelStroke.Parent = panel
gradient(panel, Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 140, 190), 90)
panel.Parent = gui

-- estrellitas del fondo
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
	st.Parent = panel
end

local header = Instance.new("Frame")
header.Position = UDim2.fromOffset(8, 8)
header.Size = UDim2.new(1, -16, 0, 70)
header.BackgroundColor3 = ACCENT
corner(header, 16)
gradient(header, Color3.new(1, 1, 1), Color3.fromRGB(150, 140, 170), 90)
header.Parent = panel
local shine = Instance.new("Frame")
shine.Position = UDim2.fromOffset(14, 5)
shine.Size = UDim2.new(1, -28, 0, 3)
shine.BackgroundColor3 = Color3.new(1, 1, 1)
shine.BackgroundTransparency = 0.5
shine.BorderSizePixel = 0
corner(shine, 2)
shine.Parent = header

local titleLabel = label(header, "Índice estelar", 30, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
titleLabel.Position = UDim2.fromOffset(20, 6)
titleLabel.Size = UDim2.fromOffset(360, 36)
titleLabel.TextXAlignment = Enum.TextXAlignment.Left
outline(titleLabel, Color3.fromRGB(20, 45, 100), 2.5)
local subLabel = label(header, "Descubre todas las criaturas del espacio", 14, Color3.new(1, 1, 1), Enum.Font.GothamBold)
subLabel.Position = UDim2.fromOffset(22, 42)
subLabel.Size = UDim2.fromOffset(360, 18)
subLabel.TextXAlignment = Enum.TextXAlignment.Left
subLabel.TextTransparency = 0.1

-- barra de progreso del Índice
local bar = Instance.new("Frame")
bar.AnchorPoint = Vector2.new(1, 0.5)
bar.Position = UDim2.new(1, -78, 0.5, 0)
bar.Size = UDim2.fromOffset(280, 30)
bar.BackgroundColor3 = Color3.fromRGB(20, 25, 60)
corner(bar, 15)
local barStroke = Instance.new("UIStroke")
barStroke.Color = Color3.new(1, 1, 1)
barStroke.Transparency = 0.4
barStroke.Thickness = 2
barStroke.Parent = bar
bar.Parent = header
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = GOLD
corner(fill, 15)
gradient(fill, Color3.fromRGB(255, 235, 130), Color3.fromRGB(255, 160, 40), 90)
fill.Parent = bar
local progressLabel = label(bar, "0 / 0 especies", 16, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
progressLabel.Size = UDim2.fromScale(1, 1)
progressLabel.ZIndex = 2
outline(progressLabel, Color3.fromRGB(60, 40, 10), 2)

local closeButton = Instance.new("TextButton")
closeButton.AnchorPoint = Vector2.new(1, 0.5)
closeButton.Position = UDim2.new(1, -16, 0.5, 0)
closeButton.Size = UDim2.fromOffset(44, 44)
closeButton.BackgroundColor3 = Color3.fromRGB(235, 70, 95)
closeButton.Text = "X"
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.Font = Enum.Font.FredokaOne
closeButton.TextSize = 22
corner(closeButton, 22)
local cs = Instance.new("UIStroke")
cs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
cs.Color = Color3.new(1, 1, 1)
cs.Thickness = 2
cs.Transparency = 0.3
cs.Parent = closeButton
closeButton.Parent = header

-- lista por rareza (izquierda)
local list = Instance.new("ScrollingFrame")
list.Position = UDim2.fromOffset(20, 92)
list.Size = UDim2.new(1, -340, 1, -108)
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = 6
list.ScrollBarImageColor3 = ACCENT
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Parent = panel
local listLayout = Instance.new("UIListLayout")
listLayout.Padding = UDim.new(0, 12)
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = list
local listPad = Instance.new("UIPadding")
listPad.PaddingRight = UDim.new(0, 12)
listPad.PaddingBottom = UDim.new(0, 8)
listPad.Parent = list

-- ficha (derecha)
local detail = Instance.new("Frame")
detail.AnchorPoint = Vector2.new(1, 0)
detail.Position = UDim2.new(1, -20, 0, 92)
detail.Size = UDim2.new(0, 300, 1, -108)
detail.BackgroundColor3 = BG2
corner(detail, 18)
local detailStroke = Instance.new("UIStroke")
detailStroke.Color = ACCENT
detailStroke.Thickness = 2.5
detailStroke.Parent = detail
detail.Parent = panel

local stage = Instance.new("ViewportFrame")
stage.Position = UDim2.fromOffset(10, 10)
stage.Size = UDim2.new(1, -20, 0, 210)
stage.BackgroundColor3 = Color3.fromRGB(14, 12, 34)
stage.Ambient = Color3.fromRGB(170, 170, 195)
stage.LightColor = Color3.fromRGB(255, 250, 240)
stage.LightDirection = Vector3.new(-0.5, -1, -0.8)
corner(stage, 14)
local stageGrad = gradient(stage, Color3.new(1, 1, 1), Color3.fromRGB(60, 50, 110), 90)
stage.Parent = detail
local stageCam = Instance.new("Camera")
stageCam.FieldOfView = 32
stageCam.Parent = stage
stage.CurrentCamera = stageCam
-- pedestal dibujado bajo la mascota
local pedestal = Instance.new("Frame")
pedestal.AnchorPoint = Vector2.new(0.5, 0.5)
pedestal.Position = UDim2.new(0.5, 0, 1, -26)
pedestal.Size = UDim2.fromOffset(150, 22)
pedestal.BackgroundColor3 = Color3.new(1, 1, 1)
pedestal.BackgroundTransparency = 0.82
pedestal.ZIndex = 0
corner(pedestal, 11)
pedestal.Parent = stage

local dName = label(detail, "", 26, TEXT, Enum.Font.FredokaOne)
dName.Position = UDim2.fromOffset(16, 226)
dName.Size = UDim2.new(1, -32, 0, 30)
dName.TextXAlignment = Enum.TextXAlignment.Left
outline(dName, Color3.fromRGB(15, 12, 30), 2)
local dPill = Instance.new("TextLabel")
dPill.Position = UDim2.fromOffset(16, 260)
dPill.Size = UDim2.fromOffset(110, 22)
dPill.Font = Enum.Font.FredokaOne
dPill.TextSize = 14
dPill.TextColor3 = Color3.fromRGB(20, 15, 40)
corner(dPill, 11)
dPill.Parent = detail
local dSpecies = label(detail, "", 14, MUTED, Enum.Font.GothamBold)
dSpecies.Position = UDim2.fromOffset(134, 260)
dSpecies.Size = UDim2.new(1, -150, 0, 22)
dSpecies.TextXAlignment = Enum.TextXAlignment.Left
dSpecies.TextTruncate = Enum.TextTruncate.AtEnd
local dDesc = label(detail, "", 14, TEXT, Enum.Font.Gotham)
dDesc.Position = UDim2.fromOffset(16, 290)
dDesc.Size = UDim2.new(1, -32, 0, 58)
dDesc.TextXAlignment = Enum.TextXAlignment.Left
dDesc.TextYAlignment = Enum.TextYAlignment.Top
dDesc.TextWrapped = true

local statRows: { TextLabel } = {}
for i, title in { "Produce", "Meteorito", "En su huevo", "Tienes" } do
	local row = Instance.new("Frame")
	row.Position = UDim2.new(0, 12, 0, 348 + (i - 1) * 33)
	row.Size = UDim2.new(1, -24, 0, 28)
	row.BackgroundColor3 = Color3.fromRGB(26, 22, 54)
	corner(row, 10)
	row.Parent = detail
	local t = label(row, title, 14, MUTED, Enum.Font.GothamBold)
	t.Position = UDim2.fromOffset(12, 0)
	t.Size = UDim2.new(0.5, 0, 1, 0)
	t.TextXAlignment = Enum.TextXAlignment.Left
	local v = label(row, "", 16, TEXT, Enum.Font.FredokaOne)
	v.AnchorPoint = Vector2.new(1, 0)
	v.Position = UDim2.new(1, -12, 0, 0)
	v.Size = UDim2.new(0.6, 0, 1, 0)
	v.TextXAlignment = Enum.TextXAlignment.Right
	table.insert(statRows, v)
end

-- ===== Animación por piezas (Rest/Joint del esqueleto) =====
type Posed = { model: Model, parts: { { p: BasePart, rest: CFrame, joint: Vector3, bone: string } }, h: number, flyer: boolean, seed: number }

local function prepare(key: string, height: number, parent: Instance): Posed?
	local tpl = rigsFolder and rigsFolder:FindFirstChild(key) :: Model?
	if not tpl then
		return nil
	end
	local m = tpl:Clone()
	local s = height / ((tpl:GetAttribute("Height") :: number?) or 3)
	local parts = {}
	local flyer = false
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.Size *= s
			local rest = p:GetAttribute("Rest")
			local joint = p:GetAttribute("Joint")
			if typeof(rest) == "CFrame" then
				table.insert(parts, {
					p = p,
					rest = CFrame.new(rest.Position * s) * rest.Rotation,
					joint = if typeof(joint) == "Vector3" then joint * s else rest.Position * s,
					bone = p.Name,
				})
				if p.Name == "WingL" or p.Name == "FinL" then
					flyer = true
				end
			end
		end
	end
	m.Parent = parent
	return { model = m, parts = parts, h = height, flyer = flyer, seed = math.random() * 10 }
end

local function boneRot(bone: string, t: number, flyer: boolean): CFrame
	if bone == "Tail" then
		return CFrame.Angles(math.sin(t * 2.2) * 0.12, math.sin(t * 3.1) * 0.4, 0)
	elseif bone == "Head" then
		return CFrame.Angles(math.sin(t * 1.7) * 0.09, math.sin(t * 0.8) * 0.22, math.sin(t * 1.3) * 0.05)
	elseif bone == "EarL" or bone == "EarR" then
		local s = if bone == "EarL" then 1 else -1
		return CFrame.Angles(0, 0, s * (0.05 + math.max(0, math.sin(t * 2.6)) ^ 4 * 0.35))
	elseif bone == "WingL" or bone == "WingR" then
		local s = if bone == "WingL" then 1 else -1
		return CFrame.Angles(0, 0, s * math.sin(t * 5) * 0.55)
	elseif bone == "FinL" or bone == "FinR" then
		local s = if bone == "FinL" then 1 else -1
		return CFrame.Angles(0, 0, s * math.sin(t * 2.4) * 0.4)
	elseif bone == "LegFL" or bone == "LegBR" or bone == "LegL" or bone == "LegF" or bone == "LegsF" then
		return CFrame.Angles(if flyer then 0.35 else math.sin(t * 4) * 0.35, 0, 0)
	elseif bone == "LegFR" or bone == "LegBL" or bone == "LegR" or bone == "LegB" or bone == "LegsB" or bone == "Legs" then
		return CFrame.Angles(if flyer then 0.35 else -math.sin(t * 4) * 0.35, 0, 0)
	end
	return CFrame.identity
end

local function pose(P: Posed, t: number, yaw: number)
	local tt = t + P.seed
	local lift = if P.flyer then P.h * (0.18 + math.sin(tt * 1.6) * 0.07) else math.abs(math.sin(tt * 4)) * P.h * 0.035
	local base = CFrame.new(0, lift, 0) * CFrame.Angles(0, yaw, 0)
	if P.flyer then
		base *= CFrame.Angles(math.sin(tt * 1.6) * 0.06, 0, math.sin(tt * 0.9) * 0.08)
	end
	for _, e in P.parts do
		if e.bone == "Body" then
			local breathe = CFrame.Angles(math.sin(tt * 2) * 0.03, 0, 0)
			e.p.CFrame = base * CFrame.new(e.joint) * breathe * CFrame.new(-e.joint) * e.rest
		else
			local body = CFrame.Angles(math.sin(tt * 2) * 0.03, 0, 0)
			e.p.CFrame = base * body * CFrame.new(e.joint) * boneRot(e.bone, tt, P.flyer) * CFrame.new(-e.joint) * e.rest
		end
	end
end

local function aim(cam: Camera, P: Posed, dist: number)
	local _, size = P.model:GetBoundingBox()
	local span = math.max(size.X, size.Y, size.Z)
	local cy = P.h * (if P.flyer then 0.7 else 0.5)
	cam.CFrame = CFrame.lookAt(Vector3.new(0, cy + span * 0.25, span * dist), Vector3.new(0, cy, 0))
end

-- ===== Tarjetas =====
type Card = {
	rarity: Rarities.Rarity,
	info: any,
	button: TextButton,
	vf: ViewportFrame,
	posed: Posed?,
	name: TextLabel,
	count: TextLabel,
	lock: TextLabel,
	stroke: UIStroke,
	discovered: boolean,
	n: number,
}
local cards: { Card } = {}
local sections: { { rarity: Rarities.Rarity, counter: TextLabel, cards: { Card } } } = {}
local selected: Card? = nil
local stagePosed: Posed? = nil

local totalWeight = 0
for _, r in Rarities.list do
	totalWeight += r.weight
end
local function oddsText(r: Rarities.Rarity): string
	local n = totalWeight / r.weight
	if n < 1000 then
		return string.format("1 en %d", math.floor(n + 0.5))
	elseif n < 1e6 then
		return string.format("1 en %.1fK", n / 1000)
	end
	return string.format("1 en %.1fM", n / 1e6)
end
local function short(n: number): string
	if n >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif n >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(n)
end

local function selectCard(c: Card)
	selected = c
	for _, o in cards do
		o.stroke.Thickness = if o == c then 4 else 2
		o.stroke.Color = if o == c then Color3.new(1, 1, 1) else o.rarity.color
	end
	local r = c.rarity
	if stagePosed then
		stagePosed.model:Destroy()
		stagePosed = nil
	end
	stagePosed = prepare(c.info.key, 3, stage)
	if stagePosed then
		aim(stageCam, stagePosed, 2.2)
	end
	stage.ImageColor3 = if c.discovered then WHITE else Color3.fromRGB(10, 8, 25)
	stage.BackgroundColor3 = r.color:Lerp(Color3.fromRGB(14, 12, 34), 0.78)
	detailStroke.Color = r.color
	dPill.Text = r.name
	dPill.BackgroundColor3 = r.color
	dName.Text = if c.discovered then c.info.creature else "???"
	dName.TextColor3 = if c.discovered then r.color:Lerp(WHITE, 0.35) else MUTED
	dSpecies.Text = if c.discovered then c.info.species else "Especie desconocida"
	dDesc.Text = if c.discovered then c.info.desc else ("Todavía no la descubres. Rompe meteoritos de rareza " .. r.name .. " y haz nacer sus huevos para encontrarla.")
	statRows[1].Text = "★ " .. short(Eco.petCps(r.tier, nil, c.info.key)) .. "/s"
	statRows[2].Text = oddsText(r)
	local list = Rarities.speciesList(r.id)
	local pos = 1
	for k, e in list do
		if e.key == c.info.key then pos = k end
	end
	statRows[3].Text = string.format("%d%%  %s", math.floor((c.info.chance or 1) * 100 + 0.5), string.rep("◆", pos) .. string.rep("◇", #list - pos))
	statRows[3].TextColor3 = if pos == #list and #list > 1 then GOLD else TEXT
	statRows[4].Text = if c.n > 0 then "x" .. c.n else "—"
end

for i, r in Rarities.list do
	local section = Instance.new("Frame")
	section.LayoutOrder = i
	section.Size = UDim2.new(1, 0, 0, 34 + 168)
	section.BackgroundTransparency = 1
	section.Parent = list

	local head = Instance.new("Frame")
	head.Size = UDim2.new(1, 0, 0, 30)
	head.BackgroundColor3 = r.color
	head.BackgroundTransparency = 0.15
	corner(head, 10)
	gradient(head, Color3.new(1, 1, 1), Color3.fromRGB(110, 100, 150), 0)
	head.Parent = section
	local hn = label(head, r.name, 18, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	hn.Position = UDim2.fromOffset(12, 0)
	hn.Size = UDim2.new(0.5, 0, 1, 0)
	hn.TextXAlignment = Enum.TextXAlignment.Left
	outline(hn, r.color:Lerp(Color3.new(0, 0, 0), 0.7), 2)
	local counter = label(head, "", 15, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
	counter.AnchorPoint = Vector2.new(1, 0)
	counter.Position = UDim2.new(1, -12, 0, 0)
	counter.Size = UDim2.new(0.5, 0, 1, 0)
	counter.TextXAlignment = Enum.TextXAlignment.Right
	outline(counter, r.color:Lerp(Color3.new(0, 0, 0), 0.7), 2)

	local row = Instance.new("Frame")
	row.Position = UDim2.fromOffset(0, 38)
	row.Size = UDim2.new(1, 0, 0, 160)
	row.BackgroundTransparency = 1
	row.Parent = section
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 12)
	rl.Parent = row

	local sec = { rarity = r, counter = counter, cards = {} }
	for j, info in Rarities.speciesList(r.id) do
		local b = Instance.new("TextButton")
		b.Text = ""
		b.AutoButtonColor = false
		b.LayoutOrder = j
		local nSp = #Rarities.speciesList(r.id)
		b.Size = UDim2.new(1 / nSp, -math.ceil(12 * (nSp - 1) / nSp), 0, 160)
		b.BackgroundColor3 = r.color:Lerp(BG, 0.72)
		corner(b, 14)
		gradient(b, Color3.new(1, 1, 1), Color3.fromRGB(120, 110, 160), 90)
		local st = Instance.new("UIStroke")
		st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		st.Color = r.color
		st.Thickness = 2
		st.Parent = b
		b.Parent = row

		local vf = Instance.new("ViewportFrame")
		vf.Position = UDim2.fromOffset(4, 4)
		vf.Size = UDim2.new(1, -8, 1, -38)
		vf.BackgroundTransparency = 1
		vf.Ambient = Color3.fromRGB(170, 170, 195)
		vf.LightColor = Color3.fromRGB(255, 250, 240)
		vf.LightDirection = Vector3.new(-0.5, -1, -0.8)
		vf.Parent = b
		local cam = Instance.new("Camera")
		cam.FieldOfView = 34
		cam.Parent = vf
		vf.CurrentCamera = cam
		local posed = prepare(info.key, 3, vf)
		if posed then
			aim(cam, posed, 1.7)
			pose(posed, 0, math.pi + 0.55) -- pose quieta de 3/4; se anima al pasar el mouse
		end

		local nm = label(b, "???", 17, TEXT, Enum.Font.FredokaOne)
		nm.AnchorPoint = Vector2.new(0, 1)
		nm.Position = UDim2.new(0, 0, 1, -8)
		nm.Size = UDim2.new(1, 0, 0, 22)
		outline(nm, Color3.fromRGB(15, 12, 30), 1.6)
		local cnt = label(b, "", 14, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		cnt.AnchorPoint = Vector2.new(1, 0)
		cnt.Position = UDim2.new(1, -10, 0, 6)
		cnt.Size = UDim2.fromOffset(50, 18)
		cnt.TextXAlignment = Enum.TextXAlignment.Right
		outline(cnt, Color3.fromRGB(15, 12, 30), 1.6)
		local chance = label(b, string.format("%d%%", math.floor((info.chance or 1) * 100 + 0.5)), 13, if j == #Rarities.speciesList(r.id) and j > 1 then GOLD else Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		chance.BackgroundTransparency = 0
		chance.BackgroundColor3 = r.color:Lerp(Color3.new(0, 0, 0), 0.45)
		chance.Position = UDim2.fromOffset(8, 6)
		chance.Size = UDim2.fromOffset(44, 18)
		chance.ZIndex = 3
		corner(chance, 9)
		local lock = label(b, "🔒", 26, Color3.new(1, 1, 1), Enum.Font.FredokaOne)
		lock.AnchorPoint = Vector2.new(0.5, 0.5)
		lock.Position = UDim2.fromScale(0.5, 0.42)
		lock.Size = UDim2.fromOffset(40, 40)
		lock.ZIndex = 2

		local scale = Instance.new("UIScale")
		scale.Parent = b
		local card: Card = {
			rarity = r, info = info, button = b, vf = vf, posed = posed, name = nm, count = cnt,
			lock = lock, stroke = st, discovered = false, n = 0,
		}
		table.insert(cards, card)
		table.insert(sec.cards, card)
		b.MouseEnter:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.04 }):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1 }):Play()
		end)
		b.Activated:Connect(function()
			scale.Scale = 0.94
			TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			selectCard(card)
		end)
	end
	table.insert(sections, sec)
end

local indexFolder = player:WaitForChild("Index", 30)
local speciesFolder = player:WaitForChild("SpeciesIndex", 30)

local function refresh()
	local found = 0
	for _, sec in sections do
		local got = 0
		for _, c in sec.cards do
			local v = speciesFolder and speciesFolder:FindFirstChild(c.info.key) :: IntValue?
			c.n = if v then v.Value else 0
			c.discovered = c.n > 0
			if c.discovered then
				got += 1
				found += 1
			end
			c.vf.ImageColor3 = if c.discovered then WHITE else Color3.new(0, 0, 0)
			c.vf.ImageTransparency = if c.discovered then 0 else 0.2
			c.lock.Visible = not c.discovered
			c.name.Text = if c.discovered then c.info.creature else "???"
			c.name.TextColor3 = if c.discovered then c.rarity.color:Lerp(WHITE, 0.45) else MUTED
			c.count.Text = if c.n > 0 then "x" .. c.n else ""
			c.button.BackgroundColor3 = if c.discovered then c.rarity.color:Lerp(BG, 0.62) else BG2:Lerp(BG, 0.4)
		end
		sec.counter.Text = string.format("%d/%d", got, #sec.cards)
	end
	progressLabel.Text = string.format("%d / %d especies", found, #cards)
	TweenService:Create(fill, TweenInfo.new(0.4), { Size = UDim2.fromScale(math.max(0.06, found / math.max(1, #cards)), 1) }):Play()
	if selected then
		selectCard(selected)
	elseif cards[1] then
		selectCard(cards[1])
	end
end

for _, folder in { indexFolder, speciesFolder } do
	if folder then
		for _, v in folder:GetChildren() do
			if v:IsA("IntValue") then
				v.Changed:Connect(function()
					if panel.Visible then
						refresh()
					end
				end)
			end
		end
	end
end
refresh()

-- se actualiza cada vez que se abre, venga de donde venga (botón, tecla o menú)
panel:GetPropertyChangedSignal("Visible"):Connect(function()
	if panel.Visible then
		refresh()
	end
end)

indexButton.Activated:Connect(function()
	panel.Visible = not panel.Visible
	if panel.Visible then
		panel.Size = UDim2.fromOffset(860, 570)
		TweenService:Create(panel, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(900, 600) }):Play()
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
	-- solo se animan las tarjetas que están a la vista en la lista
	-- solo la tarjeta con el mouse encima se anima (cada visor que se mueve se redibuja entero)
	local m = game:GetService("UserInputService"):GetMouseLocation()
	for _, c in cards do
		local bp, bs = c.button.AbsolutePosition, c.button.AbsoluteSize
		if c.posed and m.X >= bp.X and m.X <= bp.X + bs.X and m.Y >= bp.Y and m.Y <= bp.Y + bs.Y then
			pose(c.posed, t, math.pi + 0.55 + math.sin(t * 0.7 + c.posed.seed) * 0.35)
		end
	end
	if stagePosed then
		pose(stagePosed, t, math.pi + t * 0.6)
	end
	stageGrad.Rotation = 90 + math.sin(t * 0.5) * 10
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
