--!strict
-- Vida en los corrales (cada cliente): las mascotas caminan con patas, cola y cabeza animadas,
-- rodean la plataforma central sin atascarse y cada especie hace cosas propias de vez en cuando:
-- el conejo da saltos enormes, la tortuga se esconde en su caparazón, el zorro corre en círculos,
-- el lobo aúlla, el león ruge, el dragón y el fénix vuelan, la ballena salta y el gato se
-- teletransporta por un agujero negro. También tiemblan los huevos y gira el holograma.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local camera = workspace.CurrentCamera
local playerPos: Vector3? = nil -- dónde está el jugador (las mascotas lo saludan)

type Bone = { part: BasePart, name: string, rel: CFrame, joint: Vector3, size: Vector3, side: number, follow: string? }
type Entry = {
	model: Model, parts: { BasePart }, rel: { CFrame }, base: CFrame, seed: number, float: boolean,
	egg: boolean, hatchAt: number, label: TextLabel?, name: string,
	wander: boolean, home: Vector3, radius: number, inner: number,
	pos: Vector3, heading: Vector3, target: Vector3, pause: number, speed: number, rnd: Random,
	kind: string, bones: { [string]: Bone }, boneList: { Bone }, scale: number, phase: number,
	mode: string, st: number, nextSpecial: number, alt: number, lastSc: number, hidden: boolean,
	orbitA: number, orbitR: number, trail: Trail?, gui: BillboardGui?, extra: { [string]: any },
	shadow: BasePart?, shadowW: number, groundY: number, greetAt: number, near: boolean,
}
local entries: { [Model]: Entry } = {}

local SPECIES: { [string]: { gait: string, speed: number, special: string, every: number, trail: Color3? } } = {
	Common = { gait = "hop", speed = 5, special = "superHop", every = 9 },
	Uncommon = { gait = "walk", speed = 1.7, special = "shell", every = 12 },
	Rare = { gait = "run", speed = 7, special = "zoomies", every = 11, trail = Color3.fromRGB(255, 190, 120) },
	Epic = { gait = "walk", speed = 4.5, special = "howl", every = 12 },
	Legendary = { gait = "walk", speed = 4, special = "roar", every = 12 },
	Mythic = { gait = "walk", speed = 3.5, special = "dragon", every = 10, trail = Color3.fromRGB(140, 255, 210) },
	Celestial = { gait = "swim", speed = 3, special = "breach", every = 11 },
	Cosmic = { gait = "fly", speed = 5.5, special = "phoenix", every = 8, trail = Color3.fromRGB(255, 140, 80) },
	Singular = { gait = "prowl", speed = 3.5, special = "blackhole", every = 10 },
	Divine = { gait = "walk", speed = 3.5, special = "halo", every = 10, trail = Color3.fromRGB(255, 236, 150) },
	Primordial = { gait = "walk", speed = 3, special = "quake", every = 10 },
	-- segunda especie de cada rareza: movimientos propios
	Common_2 = { gait = "run", speed = 5.5, special = "roll", every = 9 },
	Uncommon_2 = { gait = "walk", speed = 2.5, special = "bubbles", every = 10 },
	Rare_2 = { gait = "walk", speed = 5, special = "dig", every = 10 },
	Epic_2 = { gait = "walk", speed = 5, special = "pounce", every = 9 },
	Legendary_2 = { gait = "walk", speed = 4, special = "glow", every = 11 },
	Mythic_2 = { gait = "walk", speed = 4, special = "dive", every = 10, trail = Color3.fromRGB(120, 230, 255) },
	Celestial_2 = { gait = "swim", speed = 3.5, special = "loop", every = 9, trail = Color3.fromRGB(140, 200, 255) },
	Cosmic_2 = { gait = "fly", speed = 5, special = "spin", every = 8 },
	Singular_2 = { gait = "prowl", speed = 4, special = "split", every = 9 },
	-- tercera especie (la más rara) y segunda de Divina y Primordial
	Common_3 = { gait = "run", speed = 6.5, special = "sniff", every = 9 },
	Uncommon_3 = { gait = "walk", speed = 1.8, special = "nap", every = 11 },
	Rare_3 = { gait = "walk", speed = 5, special = "wag", every = 9 },
	Epic_3 = { gait = "prowl", speed = 4.5, special = "backflip", every = 9 },
	Legendary_3 = { gait = "run", speed = 6, special = "twirl", every = 10, trail = Color3.fromRGB(255, 220, 120) },
	Mythic_3 = { gait = "walk", speed = 4, special = "barrel", every = 9, trail = Color3.fromRGB(190, 150, 255) },
	Celestial_3 = { gait = "swim", speed = 3.5, special = "leap", every = 9 },
	Cosmic_3 = { gait = "walk", speed = 3.5, special = "strut", every = 9 },
	Singular_3 = { gait = "walk", speed = 3.5, special = "spikes", every = 9 },
	Divine_2 = { gait = "walk", speed = 3.5, special = "soar", every = 9, trail = Color3.fromRGB(255, 245, 200) },
	Primordial_2 = { gait = "walk", speed = 2.6, special = "stomp", every = 10 },
	Xmas_1 = { gait = "walk", speed = 3.2, special = "spin", every = 8 },
	Xmas_2 = { gait = "run", speed = 6, special = "wag", every = 9 },
	Xmas_3 = { gait = "walk", speed = 3, special = "stomp", every = 11 },
}
local DURATION = {
	superHop = 3.2, shell = 4.5, zoomies = 4.5, howl = 3.4, roar = 2.6, fly = 8, breach = 4.5, soar = 8, blackhole = 3.6, dragon = 9.5, phoenix = 9,
	nap = 5.5, roll = 3.6, bubbles = 4, dig = 4, pounce = 2.6, glow = 3.4, dive = 6, loop = 3.6, spin = 3, split = 2.8, halo = 7, quake = 3.2,
	sniff = 4, wag = 3.4, backflip = 2.4, leap = 2.6, twirl = 3, barrel = 4.2, strut = 4, spikes = 3, stomp = 3.6,
}
local TRAIL_MODES = { zoomies = true, fly = true, soar = true, dragon = true, phoenix = true, dive = true, loop = true, halo = true, twirl = true, barrel = true }

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function arc(k: number): number
	return math.sin(math.clamp(k, 0, 1) * math.pi)
end

local function fxPart(shape: Enum.PartType, color: Color3, size: Vector3, cf: CFrame, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Material = mat or Enum.Material.Neon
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

local function ring(pos: Vector3, color: Color3, from: number, to: number, dur: number, up: number?)
	local cf = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	local p = fxPart(Enum.PartType.Cylinder, color, Vector3.new(0.25, from, from), cf)
	p.Transparency = 0.2
	TweenService:Create(p, TweenInfo.new(dur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, to, to), Transparency = 1, CFrame = cf + Vector3.new(0, up or 0, 0),
	}):Play()
	Debris:AddItem(p, dur + 0.1)
end

local function burst(pos: Vector3, color: Color3, count: number, speed: number, size: number)
	local att = Instance.new("Attachment")
	att.WorldPosition = pos
	att.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	e.LightEmission = 1
	e.Size = NumberSequence.new(size, 0)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.4, 0.9)
	e.Drag = 3
	e.Rate = 0
	e.Parent = att
	e:Emit(count)
	Debris:AddItem(att, 1.2)
end

-- un emoji que sube y se desvanece
local function emote(pos: Vector3, text: string, color: Color3)
	local att = Instance.new("Attachment")
	att.WorldPosition = pos
	att.Parent = workspace.Terrain
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(42, 42)
	bb.LightInfluence = 0
	bb.MaxDistance = 90
	bb.Adornee = att
	bb.Parent = att
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = color
	l.TextStrokeTransparency = 0.3
	l.Parent = bb
	local sc = Instance.new("UIScale")
	sc.Scale = 0.3
	sc.Parent = l
	TweenService:Create(sc, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(bb, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 3.5, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.9), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(att, 1.6)
end

local function bubble(pos: Vector3)
	local s = 0.35 + math.random() * 0.4
	local p = fxPart(Enum.PartType.Ball, Color3.fromRGB(180, 235, 255), Vector3.one * s, CFrame.new(pos), Enum.Material.Glass)
	p.Transparency = 0.35
	local to = pos + Vector3.new(math.random() * 2 - 1, 4 + math.random() * 2, math.random() * 2 - 1)
	TweenService:Create(p, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = CFrame.new(to), Transparency = 1, Size = Vector3.one * s * 1.6 }):Play()
	Debris:AddItem(p, 1.5)
end

local function lightPillar(pos: Vector3, color: Color3, dur: number)
	local cf = CFrame.new(pos + Vector3.new(0, 14, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local p = fxPart(Enum.PartType.Cylinder, color, Vector3.new(28, 0.4, 0.4), cf)
	p.Transparency = 0.25
	TweenService:Create(p, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(28, 4, 4) }):Play()
	task.delay(dur, function()
		TweenService:Create(p, TweenInfo.new(0.6), { Size = Vector3.new(28, 0.1, 0.1), Transparency = 1 }):Play()
	end)
	Debris:AddItem(p, dur + 0.7)
end

local function blackHole(pos: Vector3, grow: boolean, dur: number)
	local size = 4.5
	local core = fxPart(Enum.PartType.Ball, Color3.new(0, 0, 0), Vector3.one * (if grow then 0.2 else size), CFrame.new(pos), Enum.Material.SmoothPlastic)
	local hl = Instance.new("Highlight")
	hl.FillTransparency = 1
	hl.OutlineColor = Color3.fromRGB(190, 120, 255)
	hl.Parent = core
	local disc = fxPart(Enum.PartType.Cylinder, Color3.fromRGB(170, 90, 255), Vector3.new(0.15, (if grow then 0.4 else size * 2.2), (if grow then 0.4 else size * 2.2)), CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90)))
	disc.Transparency = 0.35
	local att = Instance.new("Attachment")
	att.Parent = core
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.fromRGB(200, 140, 255), Color3.fromRGB(80, 40, 160))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.4, 0)
	e.Speed = NumberRange.new(-8, -5)
	e.Lifetime = NumberRange.new(0.5, 0.7)
	e.Rate = 60
	e.Shape = Enum.ParticleEmitterShape.Sphere
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	e.Parent = att
	local ti = TweenInfo.new(dur * 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	if grow then
		TweenService:Create(core, ti, { Size = Vector3.one * size }):Play()
		TweenService:Create(disc, ti, { Size = Vector3.new(0.15, size * 2.2, size * 2.2) }):Play()
	end
	local spin = RunService.RenderStepped:Connect(function(dt)
		disc.CFrame = disc.CFrame * CFrame.Angles(dt * 6, 0, 0)
	end)
	task.delay(dur * 0.65, function()
		local tc = TweenInfo.new(dur * 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.In)
		TweenService:Create(core, tc, { Size = Vector3.one * 0.1 }):Play()
		TweenService:Create(disc, tc, { Size = Vector3.new(0.1, 0.1, 0.1), Transparency = 1 }):Play()
		e.Enabled = false
		task.delay(dur * 0.36, function()
			spin:Disconnect()
			core:Destroy()
			disc:Destroy()
		end)
	end)
end

local function ensureTrail(e: Entry, color: Color3)
	if e.trail then
		return
	end
	local body = e.bones.Body and e.bones.Body.part
	if not body then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, body.Size.Y * 0.3, 0)
	a0.Parent = body
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -body.Size.Y * 0.3, 0)
	a1.Parent = body
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
	tr.LightEmission = 1
	tr.Transparency = NumberSequence.new(0.2, 1)
	tr.Lifetime = 0.7
	tr.Enabled = false
	tr.Parent = body
	e.trail = tr
end

local function pickTarget(e: Entry): Vector3
	local cur = Vector3.new(e.pos.X - e.home.X, 0, e.pos.Z - e.home.Z)
	local curA = math.atan2(cur.Z, cur.X)
	for _ = 1, 12 do
		local a = curA + (e.rnd:NextNumber() - 0.5) * math.pi * 1.1
		local d = e.inner + 2 + e.rnd:NextNumber() * math.max(1, e.radius - e.inner - 4)
		local p = e.home + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
		if (p - e.pos).Magnitude > 6 then
			return Vector3.new(p.X, e.pos.Y, p.Z)
		end
	end
	return e.pos
end

local function track(model: Model)
	if entries[model] then return end
	local base = model:GetAttribute("BaseCF")
	if typeof(base) ~= "CFrame" then return end
	local parts, rel = {}, {}
	local bones: { [string]: Bone } = {}
	local boneList: { Bone } = {}
	local scale = 1
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			local r = base:ToObjectSpace(p.CFrame)
			table.insert(rel, r)
			local joint = p:GetAttribute("Joint")
			local restSize = p:GetAttribute("RestSize")
			if p.Parent == model and typeof(joint) == "Vector3" and typeof(restSize) == "Vector3" then
				scale = p.Size.X / math.max(restSize.X, 0.001)
				local b: Bone = {
					part = p, name = p.Name, rel = r, joint = joint, size = p.Size,
					side = if r.Position.X >= 0 then 1 else -1, follow = p:GetAttribute("Follow") :: string?,
				}
				bones[p.Name] = b
				table.insert(boneList, b)
			end
		end
	end
	for _, b in boneList do
		b.joint *= scale
	end
	local label = model:FindFirstChild("Text", true) :: TextLabel?
	local home = model:GetAttribute("Home")
	local seed = 0
	for k = 1, #model.Name do
		seed = (seed * 31 + string.byte(model.Name, k)) % 1000003
	end
	local kind = (model:GetAttribute("Rarity") :: string?) or ""
	local spKey = model:GetAttribute("Species")
	if typeof(spKey) == "string" and SPECIES[spKey] then
		kind = spKey
	end
	local sp = SPECIES[kind]
	local e: Entry = {
		model = model, parts = parts, rel = rel, base = base, seed = (seed % 1000) / 100,
		float = model:GetAttribute("Float") == true, egg = model:GetAttribute("Egg") == true,
		hatchAt = (model:GetAttribute("HatchAt") :: number?) or 0, label = label,
		name = if label then label.Text else "",
		wander = model:GetAttribute("Wander") == true and typeof(home) == "Vector3",
		home = if typeof(home) == "Vector3" then home else base.Position,
		radius = (model:GetAttribute("Radius") :: number?) or 20,
		inner = (model:GetAttribute("Inner") :: number?) or 10,
		pos = base.Position, heading = base.LookVector, target = base.Position,
		pause = 0, speed = 0, rnd = Random.new(seed),
		kind = kind, bones = bones, boneList = boneList, scale = scale, phase = 0,
		mode = "walk", st = 0, nextSpecial = 0, alt = 0, lastSc = 1, hidden = false,
		orbitA = 0, orbitR = 0, trail = nil, gui = model:FindFirstChildWhichIsA("BillboardGui", true), extra = {},
		shadow = nil, shadowW = 0, groundY = base.Position.Y, greetAt = 0, near = false,
	}
	-- sombra suave bajo la mascota (se encoge y aclara cuando vuela)
	if e.wander and bones.Body then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { model }
		local hit = workspace:Raycast(base.Position + Vector3.new(0, 2, 0), Vector3.new(0, -14, 0), params)
		e.groundY = if hit then hit.Position.Y else base.Position.Y
		local bs = bones.Body.size
		e.shadowW = math.max(bs.X, bs.Z) * 1.15 + 0.6
		local sh = Instance.new("Part")
		sh.Name = "Shadow"
		sh.Shape = Enum.PartType.Cylinder
		sh.Size = Vector3.new(0.06, e.shadowW, e.shadowW)
		sh.Color = Color3.fromRGB(10, 6, 30)
		sh.Material = Enum.Material.SmoothPlastic
		sh.Transparency = 0.55
		sh.Anchored = true
		sh.CanCollide = false
		sh.CanQuery = false
		sh.CanTouch = false
		sh.CastShadow = false
		sh.CFrame = CFrame.new(base.Position.X, e.groundY + 0.05, base.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
		sh.Parent = model
		e.shadow = sh
	end
	e.speed = (if sp then sp.speed else 4) * (0.85 + e.rnd:NextNumber() * 0.3)
	e.pause = e.rnd:NextNumber() * 2
	e.nextSpecial = os.clock() + 3 + e.rnd:NextNumber() * ((if sp then sp.every else 12))
	e.target = pickTarget(e)
	if sp and sp.trail then
		ensureTrail(e, sp.trail)
	end
	if e.egg then
		-- el letrero con la cuenta regresiva queda quieto aunque el huevo tiemble
		local bb = model:FindFirstChildWhichIsA("BillboardGui", true)
		local holder = bb and bb.Parent
		if bb and holder and holder:IsA("BasePart") then
			local att = Instance.new("Attachment")
			att.Name = "EggLabelAnchor"
			att.WorldPosition = holder.Position
			att.Parent = workspace.Terrain
			bb.Adornee = att
			model.AncestryChanged:Connect(function()
				if not model:IsDescendantOf(workspace) then
					att:Destroy()
				end
			end)
		end
	end
	entries[model] = e
	if model:GetAttribute("DevLoop") then
		-- mascota de prueba: hace su movimiento especial una y otra vez, con su nombre encima
		local ex = e :: any
		ex.dev = true
		e.nextSpecial = os.clock() + 1
		local body = model:FindFirstChild("Body") :: BasePart?
		if body then
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromOffset(260, 46)
			bb.StudsOffset = Vector3.new(0, 4.5, 0)
			bb.AlwaysOnTop = true
			local tl = Instance.new("TextLabel")
			tl.Size = UDim2.fromScale(1, 1)
			tl.BackgroundTransparency = 1
			tl.Font = Enum.Font.FredokaOne
			tl.TextScaled = true
			tl.TextColor3 = Color3.new(1, 1, 1)
			tl.TextStrokeTransparency = 0.2
			local key = model.Name:gsub("^dev_", "")
			local sp = SPECIES[key]
			tl.Text = key .. "  •  " .. (if sp then sp.special else "?")
			tl.Parent = bb
			bb.Parent = body
		end
	end
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			entries[model] = nil
		end
	end)
end

local function scan()
	local zoos = workspace:FindFirstChild("Zoos")
	if not zoos then return end
	for _, z in zoos:GetChildren() do
		local pets = z:FindFirstChild("Pets")
		if pets then
			for _, m in pets:GetChildren() do
				if m:IsA("Model") and not entries[m] then
					task.defer(track, m)
				end
			end
		end
	end
end

task.spawn(function()
	while true do
		scan()
		task.wait(0.5)
	end
end)

local function mmss(s: number): string
	s = math.max(0, math.floor(s))
	return string.format("%d:%02d", s // 60, s % 60)
end

local holo: BasePart? = nil
local holoBase: CFrame? = nil
task.spawn(function()
	local hub = workspace:WaitForChild("Hub", 30)
	if not hub then return end
	for _ = 1, 30 do
		local h = hub:FindFirstChild("Holo", true) or hub:FindFirstChild("BigEgg", true)
		if h and h:IsA("BasePart") then
			holo = h
			holoBase = h.CFrame
			return
		end
		task.wait(1)
	end
end)

local function stepWalk(e: Entry, dt: number, speedMul: number): boolean
	local to = e.target - e.pos
	to = Vector3.new(to.X, 0, to.Z)
	local d = to.Magnitude
	if d < 0.8 then
		return false
	end
	local dir = to / d
	local rel = Vector3.new(e.pos.X - e.home.X, 0, e.pos.Z - e.home.Z)
	local rm = rel.Magnitude
	if rm < e.inner + 2.5 and rm > 0.01 and dir:Dot(rel / rm) < 0.2 then
		local tan = Vector3.new(-rel.Z, 0, rel.X) / rm
		if tan:Dot(to) < 0 then
			tan = -tan
		end
		dir = (tan + rel / rm * 0.25).Unit
	end
	e.heading = e.heading:Lerp(dir, math.min(1, dt * 5))
	if e.heading.Magnitude < 0.01 then e.heading = dir end
	e.heading = e.heading.Unit
	e.pos += e.heading * math.min(d, e.speed * speedMul * dt)
	rel = Vector3.new(e.pos.X - e.home.X, 0, e.pos.Z - e.home.Z)
	if rel.Magnitude < e.inner and rel.Magnitude > 0.01 then
		e.pos = Vector3.new(e.home.X, e.pos.Y, e.home.Z) + rel.Unit * e.inner
	elseif rel.Magnitude > e.radius - 1.5 then
		e.pos = Vector3.new(e.home.X, e.pos.Y, e.home.Z) + rel.Unit * (e.radius - 1.5)
		e.target = pickTarget(e)
	end
	return true
end

local function R(P: { [string]: Vector3 }, name: string, pitch: number, yaw: number?, roll: number?)
	local v = P[name]
	P[name] = (v or Vector3.zero) + Vector3.new(pitch, yaw or 0, roll or 0)
end

local LEGS4 = { LegFL = 1, LegBR = 1, LegFR = -1, LegBL = -1 }

local function legs(e: Entry, P: { [string]: Vector3 }, phase: number, amp: number)
	local s = math.sin(phase) * amp
	for n, sg in LEGS4 do
		if e.bones[n] then R(P, n, s * sg) end
	end
	if e.bones.LegF then R(P, "LegF", s) end
	if e.bones.LegB then R(P, "LegB", -s) end
	if e.bones.LegsF then R(P, "LegsF", s) end
	if e.bones.LegsB then R(P, "LegsB", -s) end
	if e.bones.LegL then R(P, "LegL", s) end
	if e.bones.LegR then R(P, "LegR", -s) end
	if e.bones.Legs then R(P, "Legs", s * 0.3) end
end

local function wings(e: Entry, P: { [string]: Vector3 }, flap: number)
	for _, n in { "WingL", "WingR", "FinL", "FinR" } do
		local b = e.bones[n]
		if b then R(P, n, 0, 0, flap * b.side) end
	end
end

local function startSpecial(e: Entry)
	local sp = SPECIES[e.kind]
	if not sp then return end
	e.mode = sp.special
	e.st = 0
	e.extra = {}
	local rel = Vector3.new(e.pos.X - e.home.X, 0, e.pos.Z - e.home.Z)
	e.orbitA = math.atan2(rel.Z, rel.X)
	e.orbitR = math.clamp(rel.Magnitude, e.inner + 4, math.max(e.inner + 4, e.radius - 5))
	if e.trail and TRAIL_MODES[e.mode] then
		e.trail.Enabled = true
	end
end

local function endSpecial(e: Entry)
	e.mode = "walk"
	e.pause = 0.5 + e.rnd:NextNumber() * 1.5
	local sp = SPECIES[e.kind]
	e.nextSpecial = os.clock() + (if sp then sp.every else 12) * (0.7 + e.rnd:NextNumber() * 0.8)
	if (e :: any).dev then
		e.nextSpecial = os.clock() + 1.5 -- prueba: lo repite enseguida
	end
	if e.trail then e.trail.Enabled = false end
	e.target = pickTarget(e)
end

local function orbit(e: Entry, dt: number, speed: number, height: number, k: number): number
	e.orbitA += dt * speed / math.max(e.orbitR, 4)
	local p = e.home + Vector3.new(math.cos(e.orbitA) * e.orbitR, 0, math.sin(e.orbitA) * e.orbitR)
	local tan = Vector3.new(-math.sin(e.orbitA), 0, math.cos(e.orbitA))
	local flat = Vector3.new(p.X, e.pos.Y, p.Z)
	e.pos = e.pos:Lerp(flat, math.min(1, dt * 3 * (0.3 + k)))
	e.heading = e.heading:Lerp(tan, math.min(1, dt * 4)).Unit
	return height
end

local function animate(e: Entry, dt: number, s: number): (number, number, number, number, { [string]: Vector3 }, number)
	local P: { [string]: Vector3 } = {}
	local sp = SPECIES[e.kind]
	local gait = if sp then sp.gait else "walk"
	local h, pitch, roll, sc, tuck = 0, 0, 0, 1, 0
	local moving = false

	-- ¿el jugador está cerca? se detiene, lo mira y lo saluda
	local greeting = false
	if e.mode == "walk" and playerPos then
		local to = Vector3.new(playerPos.X - e.pos.X, 0, playerPos.Z - e.pos.Z)
		local near = to.Magnitude < 9 and to.Magnitude > 0.5
		if near then
			greeting = true
			e.pause = math.max(e.pause, 0.4)
			e.heading = e.heading:Lerp(to.Unit, math.min(1, dt * 4)).Unit
			if not e.near and os.clock() - e.greetAt > 12 then
				e.greetAt = os.clock()
				local head = e.bones.Head and e.bones.Head.part
				emote((if head then head.Position else e.pos) + Vector3.new(0, 1.5, 0), "❤", Color3.fromRGB(255, 110, 160))
			end
		end
		e.near = near
	end

	if e.mode == "walk" then
		if e.pause > 0 then
			e.pause -= dt
			if os.clock() >= e.nextSpecial and not greeting then
				startSpecial(e)
			end
		else
			moving = stepWalk(e, dt, 1)
			if not moving then
				e.pause = 0.8 + e.rnd:NextNumber() * 3
				e.target = pickTarget(e)
			end
		end
	else
		e.st += dt
	end

	local stride = if gait == "run" then 13 elseif gait == "hop" then 7 else 9
	if moving then
		e.phase += dt * stride * math.clamp(e.speed / 4, 0.4, 1.6)
	end

	if gait == "hop" then
		if moving then
			h = math.abs(math.sin(e.phase)) * 1.4
			local k = math.sin(e.phase * 2)
			R(P, "LegF", -k * 0.5)
			R(P, "LegB", k * 0.6)
			pitch = -math.cos(e.phase) * 0.12
		end
		R(P, "EarL", math.sin(s * 2) * 0.12, 0, -0.1 + (if moving then math.cos(e.phase) * 0.25 else 0))
		R(P, "EarR", math.sin(s * 2 + 1) * 0.12, 0, 0.1 - (if moving then math.cos(e.phase) * 0.25 else 0))
	elseif gait == "swim" then
		-- la ballena nada a media altura de la cúpula
		h = 6 + math.sin(s * 1.2) * 1.6
		pitch = math.sin(s * 1.6) * 0.06
		R(P, "Tail", math.sin(s * 2.6) * 0.45)
		wings(e, P, math.sin(s * 1.8) * 0.4)
	elseif gait == "fly" then
		h = 1.3 + math.sin(s * 1.8) * 0.5
		wings(e, P, math.sin(s * (if moving then 7 else 3.5)) * (if moving then 0.7 else 0.35))
		R(P, "Tail", math.sin(s * 2) * 0.2)
		if moving then pitch = -0.08 end
	else
		if moving then
			legs(e, P, e.phase, if gait == "run" then 0.75 else 0.5)
			h = math.abs(math.sin(e.phase)) * (if gait == "run" then 0.35 else 0.15)
			roll = math.sin(e.phase) * 0.03
		end
		if gait == "prowl" then
			h += 1.8 + math.sin(s * 1.5) * 0.5
		end
	end
	if gait ~= "swim" then
		R(P, "Tail", 0, math.sin(s * (if moving then 7 else 2.5)) * (if moving then 0.35 else 0.25))
	end
	if greeting then
		local g = os.clock() - e.greetAt
		if g < 1.2 then
			h += math.abs(math.sin(g * 9)) * 0.35 * (1 - g / 1.2)
		end
		R(P, "Head", 0.22, 0, math.sin(s * 3) * 0.12)
		R(P, "Tail", 0, math.sin(s * 10) * 0.35)
		wings(e, P, 0.25 + math.sin(s * 6) * 0.2)
	elseif not moving and e.mode == "walk" then
		R(P, "Head", math.sin(s * 0.9) * 0.06, math.sin(s * 0.45) * 0.45)
		wings(e, P, 0.15 + math.sin(s * 1.5) * 0.08)
	else
		R(P, "Head", math.sin(e.phase * 2) * 0.05)
	end
	sc = 1 + math.sin(s * 2.2) * 0.012

	local t = e.st
	local D = DURATION[e.mode] or 0
	local body = e.bones.Body and e.bones.Body.part
	local bodyPos = if body then body.Position else e.pos
	if e.mode == "superHop" then
		local n = math.floor(t / 1.05)
		local k = (t % 1.05) / 1.05
		h = arc(k) * (3 + n * 2.2)
		R(P, "LegF", -arc(k) * 0.7)
		R(P, "LegB", arc(k) * 0.9)
		if n == 2 then
			pitch = -k * math.pi * 2
		end
		if k < 0.06 and not e.extra["h" .. n] then
			e.extra["h" .. n] = true
			ring(Vector3.new(e.pos.X, e.home.Y + 0.3, e.pos.Z), Color3.fromRGB(220, 230, 255), 1, 6 + n * 2, 0.5)
		end
	elseif e.mode == "shell" then
		tuck = ease(t / 0.4) * (1 - ease((t - (D - 0.6)) / 0.5))
		roll = math.sin(t * 9) * 0.04 * tuck
		if t > 1.4 and t < D - 0.8 then
			R(P, "Head", 0, math.sin(t * 5) * 0.4)
			tuck *= 0.85
		end
	elseif e.mode == "zoomies" then
		orbit(e, dt, 18, 0, 1)
		e.phase += dt * 16
		legs(e, P, e.phase, 0.9)
		h = math.abs(math.sin(e.phase)) * 0.4
		roll = -0.18
		if math.floor(t * 6) ~= math.floor((t - dt) * 6) then
			burst(bodyPos, Color3.fromRGB(255, 200, 120), 4, 3, 0.5)
		end
	elseif e.mode == "howl" then
		local k = ease(t / 0.5) * (1 - ease((t - (D - 0.5)) / 0.5))
		pitch = 0.35 * k
		R(P, "Head", 0.75 * k)
		R(P, "LegBL", -0.9 * k)
		R(P, "LegBR", -0.9 * k)
		R(P, "Tail", -0.4 * k)
		local head = e.bones.Head and e.bones.Head.part
		if t > 0.6 and t < D - 0.6 and math.floor(t / 0.5) ~= math.floor((t - dt) / 0.5) and head then
			ring(head.Position + Vector3.new(0, 1, 0), Color3.fromRGB(170, 120, 255), 1, 9, 0.9, 4)
		end
	elseif e.mode == "roar" then
		local crouch = ease(t / 0.5) * (1 - ease((t - 0.7) / 0.2))
		local roar = ease((t - 0.7) / 0.15) * (1 - ease((t - (D - 0.5)) / 0.5))
		pitch = -0.15 * crouch + 0.12 * roar
		h = -0.3 * crouch
		R(P, "Head", -0.2 * crouch + 0.35 * roar)
		R(P, "Tail", 0.6 * roar, math.sin(t * 20) * 0.3 * roar)
		sc += math.sin(t * 40) * 0.015 * roar
		if t >= 0.75 and not e.extra.roar then
			e.extra.roar = true
			local head = e.bones.Head and e.bones.Head.part
			local hp = if head then head.Position else bodyPos
			burst(hp, Color3.fromRGB(255, 150, 40), 40, 14, 1.2)
			ring(hp, Color3.fromRGB(255, 190, 80), 2, 14, 0.6)
			ring(Vector3.new(e.pos.X, e.home.Y + 0.3, e.pos.Z), Color3.fromRGB(255, 120, 40), 2, 16, 0.7)
		end
	elseif e.mode == "dragon" then
		-- DRAGÓN: despegue pesado, vuelo bajo y poderoso por la cúpula, se detiene en el aire,
		-- echa aliento de aurora y aterriza haciendo temblar el suelo
		local domeR = e.radius + 5
		local top = math.min(math.sqrt(math.max(0, domeR * domeR - e.orbitR * e.orbitR)) * 0.55, 18)
		local up = ease(t / 1.8)
		local down = ease((t - (D - 1.4)) / 1.4)
		local k = up * (1 - down)
		local hover = t > 5.6 and t < 7.6
		if not hover then
			orbit(e, dt, 8, top, k)
		else
			local toC = Vector3.new(e.home.X - e.pos.X, 0, e.home.Z - e.pos.Z)
			if toC.Magnitude > 0.1 then
				e.heading = e.heading:Lerp(toC.Unit, math.min(1, dt * 3)).Unit
			end
		end
		h = top * k + math.sin(t * 2) * 1.2 * k
		wings(e, P, math.sin(t * (if hover then 7 else 4.5)) * 1.1 * (0.3 + k))
		pitch = if hover then 0.25 * k else -0.18 * k
		roll = if hover then 0 else -0.3 * k
		if e.bones.LegL then R(P, "LegL", 0.7 * k) end
		if e.bones.LegR then R(P, "LegR", 0.7 * k) end
		R(P, "Tail", math.sin(t * 3) * 0.5 * k)
		if hover then
			R(P, "Head", -0.35)
			if math.floor(t * 10) ~= math.floor((t - dt) * 10) then
				local head = e.bones.Head and e.bones.Head.part
				local hp = (if head then head.Position else bodyPos) + e.heading * 2
				burst(hp + e.heading * 2, if math.random() < 0.5 then Color3.fromRGB(120, 255, 200) else Color3.fromRGB(255, 160, 70), 10, 22, 1.1)
			end
		end
		if t < 0.2 and not e.extra.lift then
			e.extra.lift = true
			ring(Vector3.new(e.pos.X, e.home.Y + 0.3, e.pos.Z), Color3.fromRGB(140, 255, 210), 2, 16, 0.7)
		end
		if down > 0.97 and not e.extra.land then
			e.extra.land = true
			ring(Vector3.new(e.pos.X, e.home.Y + 0.3, e.pos.Z), Color3.fromRGB(255, 255, 255), 3, 20, 0.6)
			burst(Vector3.new(e.pos.X, e.home.Y + 0.6, e.pos.Z), Color3.fromRGB(200, 190, 230), 25, 14, 1)
		end
	elseif e.mode == "phoenix" then
		-- FÉNIX: sube en espiral hasta lo más alto de la cúpula dejando fuego, renace en una
		-- explosión de llamas y baja planeando en círculos amplios
		local domeR = e.radius + 5
		local rise = if t < 4 then ease(t / 4) elseif t < 5 then 1 else 1 - ease((t - 5) / (D - 5))
		local baseR = math.clamp(e.radius * 0.6, e.inner + 3, e.radius - 4)
		e.orbitR = baseR * (1 - 0.65 * rise) + 2
		local top = math.sqrt(math.max(0, domeR * domeR - e.orbitR * e.orbitR)) - 5
		orbit(e, dt, if t < 5 then 16 else 9, top, 1)
		h = 1.3 + math.max(0, top - 1.3) * rise
		wings(e, P, if t > 5 then 0.35 + math.sin(t * 2) * 0.15 else math.sin(t * 8) * 0.8)
		pitch = if t < 5 then -0.25 else 0.1
		roll = -0.45 * (1 - rise * 0.3)
		if t > 4 and t < 5 and math.floor(t * 12) ~= math.floor((t - dt) * 12) then
			burst(bodyPos, Color3.fromRGB(255, 170, 60), 14, 18, 1.4)
		end
		if t > 4.4 and not e.extra.reborn then
			e.extra.reborn = true
			ring(bodyPos, Color3.fromRGB(255, 140, 60), 2, 30, 1)
			ring(bodyPos, Color3.fromRGB(255, 230, 120), 1, 18, 0.7)
			sc += 0.25
		end
	elseif e.mode == "fly" or e.mode == "soar" then
		local top = if e.mode == "soar" then 15 else 12
		local up = ease(t / 1.3)
		local down = ease((t - (D - 1.5)) / 1.5)
		local k = up * (1 - down)
		orbit(e, dt, if e.mode == "soar" then 11 else 9, top, k)
		h = top * k + math.sin(t * 2.4) * 0.8 * k + (if gait == "fly" then 1.3 else 0)
		wings(e, P, math.sin(t * 9) * 0.9 * (0.4 + k))
		pitch = -0.15 * k
		roll = -0.25 * k
		for n in LEGS4 do
			if e.bones[n] then R(P, n, 0.6 * k) end
		end
		if e.bones.LegL then R(P, "LegL", 0.6 * k) end
		if e.bones.LegR then R(P, "LegR", 0.6 * k) end
		if t < 0.15 and not e.extra.lift then
			e.extra.lift = true
			ring(Vector3.new(e.pos.X, e.home.Y + 0.3, e.pos.Z), Color3.fromRGB(220, 230, 255), 2, 12, 0.6)
		end
		if down > 0.95 and not e.extra.land then
			e.extra.land = true
			ring(Vector3.new(e.pos.X, e.home.Y + 0.3, e.pos.Z), Color3.fromRGB(220, 230, 255), 2, 10, 0.5)
		end
	elseif e.mode == "breach" then
		local k = math.clamp(t / D, 0, 1)
		h += arc(k) * math.min(16, e.radius * 0.35)
		pitch = math.cos(k * math.pi) * 0.7
		e.pos += e.heading * dt * 5
		if not e.extra.splash and k > 0.92 then
			e.extra.splash = true
			burst(bodyPos, Color3.fromRGB(150, 230, 255), 50, 16, 0.8)
			ring(Vector3.new(e.pos.X, e.home.Y + 0.4, e.pos.Z), Color3.fromRGB(150, 230, 255), 3, 16, 0.8)
		end
		local rel = Vector3.new(e.pos.X - e.home.X, 0, e.pos.Z - e.home.Z)
		if rel.Magnitude > e.radius - 3 then
			e.heading = -e.heading
		end
	elseif e.mode == "blackhole" then
		if not e.extra.open then
			e.extra.open = true
			blackHole(bodyPos, true, 1.6)
		end
		if t < 1.0 then
			sc = 1 - ease((t - 0.35) / 0.6)
			h += t * 0.6
			pitch = 0
			e.heading = (CFrame.Angles(0, dt * 12 * t, 0) * CFrame.lookAt(Vector3.zero, e.heading)).LookVector
		elseif t < 1.6 then
			sc = 0
			if not e.extra.jump then
				e.extra.jump = true
				local a = e.rnd:NextNumber() * math.pi * 2
				local d = e.inner + 4 + e.rnd:NextNumber() * math.max(1, e.radius - e.inner - 8)
				e.pos = Vector3.new(e.home.X + math.cos(a) * d, e.pos.Y, e.home.Z + math.sin(a) * d)
				blackHole(e.pos + Vector3.new(0, 2.2, 0), true, 2.0)
			end
		else
			sc = ease((t - 1.6) / 0.7)
			e.heading = (CFrame.Angles(0, -dt * 10 * (1 - sc), 0) * CFrame.lookAt(Vector3.zero, e.heading)).LookVector
			if not e.extra.pop and sc > 0.95 then
				e.extra.pop = true
				burst(bodyPos, Color3.fromRGB(190, 120, 255), 25, 8, 0.6)
			end
		end
	end
	if e.mode == "nap" then
		-- CAPIBARA: se echa a dormir una siesta
		local k = ease(t / 0.8) * (1 - ease((t - (D - 0.7)) / 0.7))
		h = -0.35 * k
		pitch = -0.05 * k
		R(P, "Head", -0.25 * k + math.sin(t * 1.4) * 0.04 * k)
		for n in LEGS4 do
			if e.bones[n] then R(P, n, 0.9 * k * (if n == "LegFL" or n == "LegFR" then -1 else 1)) end
		end
		sc += math.sin(t * 2) * 0.015 * k
		if k > 0.8 and math.floor(t / 1.2) ~= math.floor((t - dt) / 1.2) then
			local head = e.bones.Head and e.bones.Head.part
			emote((if head then head.Position else bodyPos) + Vector3.new(0, 1.4, 0), "Z", Color3.fromRGB(200, 220, 255))
		end
	elseif e.mode == "roll" then
		-- HÁMSTER: se hace bolita y rueda en círculos
		tuck = ease(t / 0.35) * (1 - ease((t - (D - 0.45)) / 0.45))
		orbit(e, dt, 11, 0, 1)
		pitch = -math.pi * 2 * 4 * ease(t / D)
		h = 0.45 * tuck
		if math.floor(t * 5) ~= math.floor((t - dt) * 5) then
			burst(Vector3.new(e.pos.X, e.groundY + 0.4, e.pos.Z), Color3.fromRGB(255, 230, 180), 4, 3, 0.4)
		end
		if t > D - 0.4 and not e.extra.puff then
			e.extra.puff = true
			emote(bodyPos + Vector3.new(0, 2.2, 0), "✨", Color3.fromRGB(255, 230, 150))
		end
	elseif e.mode == "bubbles" then
		-- AJOLOTE: se para, chapotea en el aire y suelta burbujas
		local k = ease(t / 0.4) * (1 - ease((t - (D - 0.5)) / 0.5))
		pitch = 0.32 * k
		roll = math.sin(t * 6) * 0.1 * k
		h = 0.3 * k
		R(P, "Head", -0.15 * k + math.sin(t * 4) * 0.15 * k, math.sin(t * 3) * 0.3 * k)
		R(P, "Tail", 0, math.sin(t * 9) * 0.6 * k)
		legs(e, P, t * 10, 0.45 * k)
		local head = e.bones.Head and e.bones.Head.part
		if k > 0.5 and math.floor(t * 6) ~= math.floor((t - dt) * 6) then
			bubble((if head then head.Position else bodyPos) + Vector3.new(0, 0.6, 0) + e.heading * 0.6)
		end
		if t > 1.2 and not e.extra.sing then
			e.extra.sing = true
			emote((if head then head.Position else bodyPos) + Vector3.new(0, 1.6, 0), "♪", Color3.fromRGB(150, 235, 255))
		end
	elseif e.mode == "dig" then
		-- MAPACHE: escarba como loco y saca un cristal brillante
		local k = ease(t / 0.4) * (1 - ease((t - (D - 0.6)) / 0.6))
		pitch = -0.35 * k
		R(P, "Head", -0.45 * k)
		R(P, "LegFL", math.sin(t * 18) * 0.9 * k)
		R(P, "LegFR", -math.sin(t * 18) * 0.9 * k)
		R(P, "Tail", 0.3 * k, math.sin(t * 6) * 0.5)
		if k > 0.5 and t < D - 1.1 and math.floor(t * 7) ~= math.floor((t - dt) * 7) then
			burst(Vector3.new(e.pos.X, e.groundY + 0.4, e.pos.Z) + e.heading * 1.6, Color3.fromRGB(150, 130, 210), 6, 6, 0.45)
		end
		if t > D - 1.1 then
			h += arc((t - (D - 1.1)) / 0.6) * 1.4
			if not e.extra.found then
				e.extra.found = true
				emote(bodyPos + Vector3.new(0, 2.4, 0), "💎", Color3.fromRGB(120, 220, 255))
				burst(bodyPos + Vector3.new(0, 1, 0), Color3.fromRGB(120, 220, 255), 16, 7, 0.5)
			end
		end
	elseif e.mode == "pounce" then
		-- TIGRE: se agazapa moviendo la cola y salta encima de algo invisible
		if t < 1.0 then
			local k = ease(t / 0.4)
			h = -0.35 * k
			pitch = -0.12 * k
			roll = math.sin(t * 22) * 0.035 * k
			R(P, "Tail", 0.2, math.sin(t * 14) * 0.5)
			R(P, "Head", -0.1 * k)
		elseif t < 1.8 then
			local k = (t - 1.0) / 0.8
			h = arc(k) * 4
			pitch = 0.35 * math.cos(k * math.pi)
			R(P, "LegFL", -0.9)
			R(P, "LegFR", -0.9)
			R(P, "LegBL", 0.9)
			R(P, "LegBR", 0.9)
			local np = e.pos + e.heading * dt * 13
			local rel = Vector3.new(np.X - e.home.X, 0, np.Z - e.home.Z)
			if rel.Magnitude < e.radius - 2 and rel.Magnitude > e.inner + 1 then
				e.pos = np
			end
		else
			if not e.extra.land then
				e.extra.land = true
				ring(Vector3.new(e.pos.X, e.groundY + 0.3, e.pos.Z), Color3.fromRGB(200, 140, 255), 2, 12, 0.5)
				burst(Vector3.new(e.pos.X, e.groundY + 0.5, e.pos.Z), Color3.fromRGB(200, 170, 255), 14, 8, 0.6)
			end
			local k = 1 - ease((t - 1.8) / 0.8)
			h = -0.25 * k
			R(P, "Tail", 0, math.sin(t * 10) * 0.4 * k)
		end
	elseif e.mode == "glow" then
		-- CIERVO DE CRISTAL: se levanta en dos patas y sus astas iluminan todo
		local k = ease(t / 0.5) * (1 - ease((t - (D - 0.7)) / 0.7))
		pitch = 0.5 * k
		h = 0.4 * k
		R(P, "LegFL", -0.9 * k)
		R(P, "LegFR", -0.7 * k)
		R(P, "Head", 0.3 * k)
		local head = e.bones.Head and e.bones.Head.part
		local hp = if head then head.Position else bodyPos
		if t > 0.6 and not e.extra.flash then
			e.extra.flash = true
			ring(hp, Color3.fromRGB(255, 225, 120), 1, 18, 0.8)
			ring(Vector3.new(e.pos.X, e.groundY + 0.3, e.pos.Z), Color3.fromRGB(255, 240, 180), 2, 14, 0.8)
			emote(hp + Vector3.new(0, 2, 0), "✦", Color3.fromRGB(255, 225, 120))
		end
		if k > 0.6 and math.floor(t * 4) ~= math.floor((t - dt) * 4) then
			burst(hp + Vector3.new(0, 1, 0), Color3.fromRGB(255, 220, 110), 8, 5, 0.4)
		end
	elseif e.mode == "dive" then
		-- GRIFO: sube alto girando y cae en picada hasta el suelo
		local domeR = e.radius + 5
		local top = math.min(math.sqrt(math.max(0, domeR * domeR - e.orbitR * e.orbitR)) * 0.72, 22)
		if t < 3.2 then
			local k = ease(t / 2)
			orbit(e, dt, 10, top, k)
			h = top * k + math.sin(t * 2.5) * 0.8 * k
			wings(e, P, math.sin(t * 8) * 0.9 * (0.4 + k))
			pitch = -0.15 * k
			roll = -0.3 * k
		elseif t < 4.3 then
			local k = (t - 3.2) / 1.1
			orbit(e, dt, 20, top, 1)
			h = top * (1 - ease(k))
			pitch = -0.75 * (1 - ease((k - 0.8) / 0.2))
			wings(e, P, -0.6)
		else
			if not e.extra.land then
				e.extra.land = true
				ring(Vector3.new(e.pos.X, e.groundY + 0.3, e.pos.Z), Color3.fromRGB(120, 230, 255), 3, 20, 0.7)
				burst(Vector3.new(e.pos.X, e.groundY + 0.6, e.pos.Z), Color3.fromRGB(200, 240, 255), 25, 14, 0.9)
			end
			local k = 1 - ease((t - 4.3) / 1.2)
			wings(e, P, 1.0 * k + math.sin(t * 6) * 0.2 * k)
			pitch = 0.15 * k
		end
		if e.bones.LegL then R(P, "LegL", 0.6) end
		if e.bones.LegR then R(P, "LegR", 0.6) end
	elseif e.mode == "loop" then
		-- MANTARRAYA: da una vuelta completa en el aire dejando estela
		local th = math.pi * 2 * ease(t / D)
		h += 4 * (1 - math.cos(th))
		pitch = th
		e.pos += e.heading * dt * 5
		local rel = Vector3.new(e.pos.X - e.home.X, 0, e.pos.Z - e.home.Z)
		if rel.Magnitude > e.radius - 3 then
			e.heading = -e.heading
		end
		wings(e, P, math.sin(t * 5) * 0.6)
		if math.floor(t * 8) ~= math.floor((t - dt) * 8) then
			burst(bodyPos, Color3.fromRGB(160, 210, 255), 4, 2, 0.5)
		end
	elseif e.mode == "spin" then
		-- BÚHO: gira la cabeza completa, ulula y esponja las plumas
		R(P, "Head", 0, math.pi * 2 * ease(t / 1.3))
		local k = ease((t - 1.3) / 0.3) * (1 - ease((t - (D - 0.4)) / 0.4))
		wings(e, P, 0.7 * k)
		sc += 0.06 * k * (0.5 + 0.5 * math.sin(t * 12))
		if t > 1.35 and not e.extra.hoot then
			e.extra.hoot = true
			local head = e.bones.Head and e.bones.Head.part
			local hp = if head then head.Position else bodyPos
			ring(hp, Color3.fromRGB(255, 160, 220), 1, 10, 0.7)
			emote(hp + Vector3.new(0, 1.8, 0), "★", Color3.fromRGB(255, 180, 230))
		end
	elseif e.mode == "split" then
		-- ZORRO CUÁNTICO: parpadea entre tres lugares
		local seg = math.floor(t / 0.7)
		local k = (t % 0.7)
		sc = if k < 0.12 then 0 else ease((k - 0.12) / 0.12)
		if not e.extra["j" .. seg] and k < 0.12 and seg > 0 then
			e.extra["j" .. seg] = true
			burst(bodyPos, Color3.fromRGB(170, 110, 255), 10, 5, 0.5)
			local a = e.rnd:NextNumber() * math.pi * 2
			local d = e.inner + 4 + e.rnd:NextNumber() * math.max(1, e.radius - e.inner - 8)
			e.pos = Vector3.new(e.home.X + math.cos(a) * d, e.pos.Y, e.home.Z + math.sin(a) * d)
		end
		R(P, "Tail", 0.3, math.sin(t * 16) * 0.5)
	elseif e.mode == "halo" then
		-- SERAFÍN: sube despacio con las alas abiertas dentro de un pilar de luz dorada
		local k = ease(t / 2) * (1 - ease((t - (D - 1.8)) / 1.8))
		h = 9 * k + math.sin(t * 1.6) * 0.6 * k
		wings(e, P, 0.9 * k + math.sin(t * 2.2) * 0.35 * k)
		pitch = 0.1 * k
		if e.bones.LegL then R(P, "LegL", 0.5 * k) end
		if e.bones.LegR then R(P, "LegR", 0.5 * k) end
		R(P, "Head", 0.25 * k)
		if t > 1.4 and not e.extra.pillar then
			e.extra.pillar = true
			lightPillar(Vector3.new(e.pos.X, e.groundY, e.pos.Z), Color3.fromRGB(255, 230, 140), 3.4)
			ring(Vector3.new(e.pos.X, e.groundY + 0.3, e.pos.Z), Color3.fromRGB(255, 236, 160), 2, 18, 0.9)
		end
		if k > 0.7 and math.floor(t * 5) ~= math.floor((t - dt) * 5) then
			burst(bodyPos, Color3.fromRGB(255, 240, 170), 6, 4, 0.5)
		end
	elseif e.mode == "quake" then
		-- TITANÉBULA: se para en dos patas y golpea el suelo con ondas de nebulosa
		local up = ease(t / 1.0)
		local slam = ease((t - 1.0) / 0.18)
		local k = up * (1 - slam)
		pitch = 0.6 * k - 0.08 * slam * (1 - ease((t - 1.6) / 0.8))
		h = 0.8 * k
		R(P, "LegFL", -1.0 * k)
		R(P, "LegFR", -1.0 * k)
		R(P, "Head", 0.35 * k)
		if slam > 0.9 and not e.extra.slam then
			e.extra.slam = true
			local g = Vector3.new(e.pos.X, e.groundY + 0.3, e.pos.Z)
			for i, col in { Color3.fromRGB(200, 120, 255), Color3.fromRGB(255, 130, 200), Color3.fromRGB(120, 170, 255) } do
				task.delay((i - 1) * 0.18, function()
					ring(g, col, 2, 18 + i * 6, 0.8)
				end)
			end
			burst(g + Vector3.new(0, 0.4, 0), Color3.fromRGB(210, 150, 255), 40, 16, 1.1)
		end
		sc += math.sin(t * 30) * 0.01 * slam * (1 - ease((t - 1.3) / 0.5))
	end
	-- ===== Movimientos nuevos (para que ninguna especie repita la de otra) =====
	local function stepFwd(speed: number)
		local np = e.pos + e.heading * dt * speed
		local rel = Vector3.new(np.X - e.home.X, 0, np.Z - e.home.Z)
		if rel.Magnitude < e.radius - 2 and rel.Magnitude > e.inner + 1 then
			e.pos = np
		end
	end
	local function turn(rate: number)
		e.heading = CFrame.Angles(0, rate * dt, 0):VectorToWorldSpace(e.heading)
	end
	local groundAt = Vector3.new(e.pos.X, e.groundY + 0.3, e.pos.Z)
	local headPart = e.bones.Head and e.bones.Head.part
	local headPos = if headPart then headPart.Position else bodyPos
	if e.mode == "sniff" then
		-- ARDILLA: olfatea el piso, estornuda y se sacude
		if t < 2.2 then
			local k = ease(t / 0.3)
			pitch = -0.12 * k
			R(P, "Head", -0.4 * k + math.sin(t * 16) * 0.05, math.sin(t * 2.4) * 0.35)
			e.phase += dt * 7
			legs(e, P, e.phase, 0.3)
			stepFwd(1.6)
		elseif t < 2.8 then
			R(P, "Head", 0.4 * ease((t - 2.2) / 0.5))
			pitch = 0.1
		elseif t < 3.1 then
			R(P, "Head", -0.45)
			if not e.extra.achoo then
				e.extra.achoo = true
				burst(headPos + e.heading * 0.8, Color3.fromRGB(240, 240, 255), 12, 6, 0.4)
				emote(headPos + Vector3.new(0, 1.6, 0), "!", Color3.fromRGB(255, 220, 120))
			end
		else
			local k = 1 - ease((t - 3.1) / 0.8)
			roll = math.sin(t * 38) * 0.14 * k
		end
	elseif e.mode == "wag" then
		-- PANDA: se sienta, mueve la colita y saluda con las patitas
		local k = ease(t / 0.4) * (1 - ease((t - (D - 0.5)) / 0.5))
		pitch = 0.28 * k
		h = -0.15 * k
		R(P, "Tail", 0.3 * k, math.sin(t * 16) * 0.6 * k)
		R(P, "LegFL", (-0.9 + math.sin(t * 9) * 0.35) * k)
		R(P, "LegFR", (-0.9 - math.sin(t * 9) * 0.35) * k)
		R(P, "Head", 0.15 * k, 0, math.sin(t * 3) * 0.25 * k)
		if t > 1 and not e.extra.heart then
			e.extra.heart = true
			emote(headPos + Vector3.new(0, 1.6, 0), "♥", Color3.fromRGB(255, 120, 170))
		end
	elseif e.mode == "backflip" or e.mode == "leap" then
		-- PANTERA / KOI: se agacha y da una voltereta hacia atrás
		local col = if e.mode == "leap" then Color3.fromRGB(140, 210, 255) else Color3.fromRGB(190, 140, 255)
		if t < 0.5 then
			h = -0.3 * ease(t / 0.4)
			pitch = -0.12 * ease(t / 0.4)
		elseif t < 1.6 then
			local k = (t - 0.5) / 1.1
			h = arc(k) * (if e.mode == "leap" then 6 else 4.5)
			pitch = math.pi * 2 * ease(k)
			wings(e, P, arc(k) * 0.8)
			if not e.extra.jump then
				e.extra.jump = true
				if e.mode == "leap" then
					for i = 1, 4 do
						bubble(bodyPos + Vector3.new((math.random() - 0.5) * 2, 0, (math.random() - 0.5) * 2))
					end
				end
				ring(groundAt, col, 1, 8, 0.4)
			end
		else
			if not e.extra.land then
				e.extra.land = true
				ring(groundAt, col, 2, 12, 0.5)
				burst(groundAt + Vector3.new(0, 0.4, 0), col, 14, 7, 0.5)
			end
			h = -0.2 * (1 - ease((t - 1.6) / 0.5))
			R(P, "Tail", 0, math.sin(t * 12) * 0.4)
		end
	elseif e.mode == "twirl" then
		-- UNICORNIO: gira como bailarina dejando chispas doradas
		local k = ease(t / 0.4) * (1 - ease((t - (D - 0.5)) / 0.5))
		turn(14 * k)
		h = 1.2 * k + math.abs(math.sin(t * 6)) * 0.3 * k
		pitch = 0.2 * k
		R(P, "LegFL", -0.6 * k)
		R(P, "LegFR", -0.6 * k)
		R(P, "Head", 0.25 * k)
		if math.floor(t * 6) ~= math.floor((t - dt) * 6) then
			burst(bodyPos, Color3.fromRGB(255, 225, 130), 5, 4, 0.4)
		end
		if t > D - 0.6 and not e.extra.star then
			e.extra.star = true
			emote(headPos + Vector3.new(0, 1.8, 0), "★", Color3.fromRGB(255, 225, 130))
		end
	elseif e.mode == "barrel" then
		-- MURCIÉLAGO: sube aleteando y hace un tirabuzón en el aire
		local up = ease(t / 1.0) * (1 - ease((t - (D - 1.0)) / 1.0))
		h = 6 * up
		wings(e, P, math.sin(t * 14) * 0.9 * (0.3 + up))
		stepFwd(5 * up)
		roll = math.pi * 2 * ease((t - 1.2) / 1.4)
		if t > 1.2 and t < 2.6 and math.floor(t * 8) ~= math.floor((t - dt) * 8) then
			burst(bodyPos, Color3.fromRGB(190, 150, 255), 4, 3, 0.5)
		end
	elseif e.mode == "strut" then
		-- PAVO ESTELAR: camina presumido con la cola abierta y suelta destellos
		local k = ease(t / 0.5) * (1 - ease((t - (D - 0.5)) / 0.5))
		R(P, "Tail", 0.9 * k, math.sin(t * 5) * 0.15 * k)
		R(P, "Head", 0.2 * k + math.sin(t * 8) * 0.18 * k)
		pitch = 0.08 * k
		e.phase += dt * 6
		legs(e, P, e.phase, 0.35 * k)
		stepFwd(1.8 * k)
		sc += 0.03 * k * math.abs(math.sin(t * 4))
		if k > 0.8 and math.floor(t * 3) ~= math.floor((t - dt) * 3) then
			burst(bodyPos + Vector3.new(0, 1, 0) - e.heading, Color3.fromRGB(120, 255, 210), 8, 5, 0.45)
		end
	elseif e.mode == "spikes" then
		-- ERIZO: se hace bolita, gira y lanza púas de luz
		tuck = ease(t / 0.35) * (1 - ease((t - (D - 0.4)) / 0.4))
		turn(10 * tuck)
		h = 0.3 * tuck
		if t > 1.4 and not e.extra.pop then
			e.extra.pop = true
			ring(bodyPos, Color3.fromRGB(200, 150, 255), 1, 12, 0.5)
			burst(bodyPos, Color3.fromRGB(220, 170, 255), 28, 14, 0.4)
		end
	elseif e.mode == "stomp" then
		-- MAMUT: pisotones de lado a lado y barrito con la trompa arriba
		if t < 2.4 then
			local kk = (t % 0.6) / 0.6
			local side = if math.floor(t / 0.6) % 2 == 0 then 1 else -1
			roll = 0.14 * side * arc(kk)
			h = 0.3 * arc(kk)
			R(P, if side > 0 then "LegFL" else "LegFR", -0.6 * arc(kk))
			R(P, if side > 0 then "LegBL" else "LegBR", -0.4 * arc(kk))
			local n = math.floor(t / 0.6)
			if kk > 0.9 and not e.extra["s" .. n] then
				e.extra["s" .. n] = true
				ring(groundAt, Color3.fromRGB(200, 170, 230), 2, 9, 0.5)
			end
		else
			local k = ease((t - 2.4) / 0.3) * (1 - ease((t - (D - 0.4)) / 0.4))
			R(P, "Head", 0.5 * k)
			pitch = 0.2 * k
			if not e.extra.trumpet then
				e.extra.trumpet = true
				ring(headPos, Color3.fromRGB(210, 150, 255), 1, 12, 0.7)
				emote(headPos + Vector3.new(0, 1.8, 0), "♪", Color3.fromRGB(220, 180, 255))
			end
		end
	end
	if e.mode ~= "walk" and t >= D then
		endSpecial(e)
	end
	return h, pitch, roll, sc, P, tuck
end

local t = 0
local lastLabel = 0
RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	t += dt
	local camPos = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local myChar = Players.LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart") :: BasePart?
	playerPos = if myRoot then myRoot.Position else nil
	local updateLabels = t - lastLabel > 0.25
	if updateLabels then
		lastLabel = t
	end
	for model, e in entries do
		local far = (e.pos - camPos).Magnitude > 170
		local s = t + e.seed
		local root: CFrame
		if e.egg then
			if far then continue end
			if not e.label then
				-- a veces el letrero llega después que el huevo: lo buscamos de nuevo (así no se queda sin reloj)
				local lb = e.model:FindFirstChild("Text", true) :: TextLabel?
				if lb then
					e.label = lb
					e.name = lb.Text
				end
			end
			local left = e.hatchAt - now
			local k = math.clamp(1 - left / 30, 0.05, 1)
			local shake = math.sin(s * (3 + k * 9)) * (0.02 + k * 0.07)
			local hop = if left < 5 then math.abs(math.sin(s * 7)) * 0.12 else 0
			root = e.base * CFrame.new(0, hop, 0) * CFrame.Angles(shake, s * 0.6, shake * 0.6)
			if updateLabels and e.label then
				e.label.Text = if left > 0 then e.name .. "\nNace en " .. mmss(left) else e.name .. "\n✨ ¡Listo para abrir!"
			end
		elseif e.wander and e.bones.Body then
			if far then
				if e.mode == "walk" and e.pause <= 0 and not stepWalk(e, dt, 1) then
					e.pause = 1 + e.rnd:NextNumber() * 3
					e.target = pickTarget(e)
				elseif e.pause > 0 then
					e.pause -= dt
				end
				continue
			end
			local h, pitch, roll, sc, P, tuck = animate(e, dt, s)
			local hidden = sc < 0.03
			if hidden ~= e.hidden then
				e.hidden = hidden
				for _, p in e.parts do
					p.LocalTransparencyModifier = if hidden then 1 else 0
				end
				if e.gui then e.gui.Enabled = not hidden end
				if e.shadow then e.shadow.LocalTransparencyModifier = if hidden then 1 else 0 end
			end
			if hidden then
				continue
			end
			local sh = e.shadow
			if sh then
				local air = math.max(0, h + (if e.float then 1.2 else 0))
				local k = 1 - math.clamp(air / 18, 0, 0.65)
				local w = e.shadowW * k * sc
				if math.abs(sh.Size.Y - w) > 0.05 then
					sh.Size = Vector3.new(0.06, w, w)
					sh.Transparency = 0.55 + (1 - k) * 0.5
				end
				sh.CFrame = CFrame.new(e.pos.X, e.groundY + 0.05, e.pos.Z) * CFrame.Angles(0, 0, math.rad(90))
			end
			sc = math.max(sc, 0.03)
			local rootCF = CFrame.lookAt(e.pos, e.pos + e.heading) * CFrame.new(0, h, 0)
			local bj = e.bones.Body.joint
			local bodyT = CFrame.new(bj * sc) * CFrame.Angles(pitch, 0, roll) * CFrame.new(-bj * sc)
			local xf: { [string]: CFrame } = {}
			local cfs = table.create(#e.parts)
			local partsOut = table.create(#e.parts)
			local bodyRel = e.bones.Body.rel.Position
			for _, b in e.boneList do
				if b.follow then continue end
				local r = P[b.name]
				local j = b.joint * sc
				local m = bodyT
				if r then
					m = bodyT * CFrame.new(j) * CFrame.Angles(r.X, r.Y, r.Z) * CFrame.new(-j)
				end
				if tuck > 0 and b.name ~= "Body" then
					m = m * CFrame.new((bodyRel - b.rel.Position) * 0.55 * tuck * sc)
				end
				xf[b.name] = m
			end
			for _, b in e.boneList do
				local m = xf[b.follow or b.name] or bodyT
				table.insert(partsOut, b.part)
				table.insert(cfs, rootCF * m * CFrame.new(b.rel.Position * sc) * b.rel.Rotation)
			end
			if math.abs(sc - e.lastSc) > 0.004 then
				e.lastSc = sc
				for _, b in e.boneList do
					b.part.Size = b.size * sc
				end
			end
			workspace:BulkMoveTo(partsOut, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			continue
		elseif e.wander then
			local moving = false
			if e.pause > 0 then
				e.pause -= dt
			else
				moving = stepWalk(e, dt, 1)
				if not moving then
					e.pause = 0.8 + e.rnd:NextNumber() * 3
					e.target = pickTarget(e)
				end
			end
			if far then continue end
			local hop = if moving then math.abs(math.sin(s * 9)) * 0.45 else 0
			root = CFrame.lookAt(e.pos, e.pos + e.heading) * CFrame.new(0, hop, 0)
		else
			if far then continue end
			local bob = if e.float then math.sin(s * 1.6) * 0.5 + 0.3 else math.abs(math.sin(s * 1.2)) * 0.06
			root = e.base * CFrame.new(0, bob, 0) * CFrame.Angles(0, math.sin(s * 0.35) * 0.6, 0)
		end
		local cfs = table.create(#e.parts)
		for i, rel in e.rel do
			cfs[i] = root * rel
		end
		workspace:BulkMoveTo(e.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if holo and holoBase and (holoBase.Position - camPos).Magnitude < 220 then
		holo.CFrame = holoBase * CFrame.new(0, math.sin(t * 1.5) * 0.6, 0) * CFrame.Angles(0, t * 1.2, 0)
	end
end)
