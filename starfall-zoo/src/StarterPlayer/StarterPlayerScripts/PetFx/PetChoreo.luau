--!strict
-- Coreografías de eclosión: cada mascota tiene esqueleto por piezas y una animación propia.
-- El motor mezcla cada pose con la anterior (sin saltos bruscos) y mueve cada pieza por su articulación.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local rigsFolder = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("PetRigs")
local WHITE = Color3.new(1, 1, 1)
local DUST = Color3.fromRGB(190, 186, 195)
local LEGS4 = { "LegFL", "LegFR", "LegBL", "LegBR" }
local AURORA = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 200)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(120, 255, 210)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 120, 255)),
})
local GALAXY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 170)),
	ColorSequenceKeypoint.new(0.35, Color3.fromRGB(170, 100, 255)),
	ColorSequenceKeypoint.new(0.7, Color3.fromRGB(90, 170, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 230, 150)),
})

local Choreo = {}
local defs: { [string]: any } = {}

-- ===== Utilidades =====
local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function spring(t: number, amp: number, freq: number, decay: number): number
	return amp * math.exp(-decay * t) * math.cos(freq * t)
end
local function ph(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function arc(k: number): number
	return math.sin(math.clamp(k, 0, 1) * math.pi)
end

-- Pose vacía. rot[hueso] = {cabeceo, giro, inclinación}; off = desplazamiento; scl = escala.
-- spin y spinRoll son vueltas completas: no se suavizan para poder girar 360°.
local function newPose()
	return { h = 0, f = 0, side = 0, sc = 1, yaw = 0, pitch = 0, roll = 0, drop = 0, spin = 0, spinRoll = 0, rate = 12, rot = {}, off = {}, scl = {} }
end
local function R(P: any, bone: string, pitch: number?, yaw: number?, roll: number?)
	local r = P.rot[bone]
	if r then
		r[1] += pitch or 0
		r[2] += yaw or 0
		r[3] += roll or 0
	else
		P.rot[bone] = { pitch or 0, yaw or 0, roll or 0 }
	end
end

-- Sale del huevo y cae en arco (o se queda flotando a `hover`)
local function emerge(t: number, P: any, ctx: any, hover: number?): boolean
	if t >= 0.6 then
		return false
	end
	local k = t / 0.6
	P.sc = math.max(0.05, 1 - (1 - k) ^ 2)
	P.h = ctx.lift * (1 - k) + (hover or 0) * ease(k) + arc(k) * 2
	P.rate = 60
	return true
end

-- Final: sube girando y se encoge (la luz la pone el motor)
local function dissolve(t: number, t0: number, P: any): boolean
	if t < t0 then
		return false
	end
	local k = math.clamp(t - t0, 0, 1)
	P.h += k * k * 4
	P.spin += k * k * 10
	P.sc = math.max(0.01, 1 - k * k)
	P.rate = 40
	return true
end

-- Paso de cuadrúpedo: patas cruzadas
local function quadWalk(P: any, phase: number, amp: number)
	local s = math.sin(phase) * amp
	R(P, "LegFL", s)
	R(P, "LegBR", s)
	R(P, "LegFR", -s)
	R(P, "LegBL", -s)
	P.drop += -math.abs(math.cos(phase)) * 0.06 * (amp / 0.4)
end

-- Alas o aletas: `up` positivo las levanta (cada lado gira al revés)
local function wings(P: any, ctx: any, a: string, b: string, up: number, pitch: number?)
	local A, B = ctx.bones[a], ctx.bones[b]
	if A then
		R(P, a, pitch or 0, 0, up * A.side)
	end
	if B then
		R(P, b, pitch or 0, 0, up * B.side)
	end
end

local function landFx(ctx: any, size: number, strength: number)
	local feet = ctx.feet()
	ctx.H.ring(feet, DUST, 2, size, 0.6)
	ctx.H.burst(feet, ColorSequence.new(DUST), math.floor(size * 2), size, 1.2)
	if ctx.isOwner then
		ctx.H.shake(strength, 0.3)
	end
end

-- Onda que viaja en una dirección (rugidos, aullidos, cantos)
local function wave(ctx: any, origin: Vector3, dir: Vector3, color: Color3, delay: number, size: number)
	task.delay(delay, function()
		local cf = CFrame.lookAt(origin, origin + dir) * CFrame.Angles(0, math.rad(90), 0)
		local p = ctx.H.fxPart(Enum.PartType.Cylinder, color, Vector3.new(0.3, 2, 2), cf)
		p.Transparency = 0.15
		TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.1, size, size),
			Transparency = 1,
			CFrame = cf + dir * size * 0.45,
		}):Play()
		Debris:AddItem(p, 0.8)
	end)
end

local function emitter(parent: Instance, o: { [string]: any }): ParticleEmitter
	local att = Instance.new("Attachment")
	att.Position = o.pos or Vector3.zero
	att.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Color = o.color
	e.LightEmission = o.light or 1
	e.Size = o.size or NumberSequence.new(0.8, 0)
	e.Speed = o.speed or NumberRange.new(1, 3)
	e.SpreadAngle = o.spread or Vector2.new(180, 180)
	e.Lifetime = o.life or NumberRange.new(0.4, 0.8)
	e.Acceleration = o.accel or Vector3.zero
	e.Rate = o.rate or 0
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Transparency = o.transparency or NumberSequence.new(0, 1)
	e.Drag = o.drag or 0
	if o.texture then
		e.Texture = o.texture
		e.LightInfluence = 0
	end
	e.Parent = att
	return e
end

local function trail(part: BasePart, a: Vector3, b: Vector3, color: ColorSequence, life: number): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = a
	a0.Parent = part
	local a1 = Instance.new("Attachment")
	a1.Position = b
	a1.Parent = part
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Color = color
	tr.LightEmission = 1
	tr.Lifetime = life
	tr.FaceCamera = true
	tr.Transparency = NumberSequence.new(0.1, 1)
	tr.Enabled = false
	tr.Parent = part
	return tr
end

-- Piedras o estrellas que orbitan un punto durante un rato
local function orbiters(ctx: any, count: number, radius: number, color: Color3, size: number, duration: number, material: Enum.Material?)
	local parts = {}
	for i = 1, count do
		parts[i] = ctx.H.fxPart(Enum.PartType.Ball, color, Vector3.one * size, CFrame.new(ctx.pet.Position), material or Enum.Material.Neon)
	end
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local k = t / duration
		local c = ctx.pet.Position
		local r = radius * math.min(1, t * 3) * (1 - math.max(0, k - 0.8) * 5)
		for i, p in parts do
			local a = i / count * math.pi * 2 + t * 3
			p.Position = c + Vector3.new(math.cos(a) * r, math.sin(a * 2 + t) * 0.4, math.sin(a) * r)
		end
		if t >= duration then
			conn:Disconnect()
			for _, p in parts do
				p:Destroy()
			end
		end
	end)
end

-- Partículas que caen en espiral hacia un punto (gravedad)
local function spiralIn(ctx: any, count: number, radius: number, duration: number)
	local motes = {}
	for i = 1, count do
		local dir = Vector3.new(math.random() - 0.5, (math.random() - 0.5) * 0.5, math.random() - 0.5).Unit
		motes[i] = {
			part = ctx.H.fxPart(Enum.PartType.Ball, Color3.fromHSV(0.72 + math.random() * 0.15, 0.4, 1), Vector3.one * 0.3, CFrame.new(ctx.pet.Position + dir * radius)),
			dir = dir,
			delay = math.random() * duration * 0.4,
		}
	end
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		t += dt
		local c = ctx.pet.Position
		for _, m in motes do
			local kk = math.clamp((t - m.delay) / (duration - m.delay), 0, 1)
			local r = radius * (1 - kk * kk)
			local sw = kk * 7
			local d = m.dir
			m.part.Position = c + Vector3.new(d.X * math.cos(sw) - d.Z * math.sin(sw), d.Y, d.X * math.sin(sw) + d.Z * math.cos(sw)) * r
		end
		if t >= duration then
			conn:Disconnect()
			for _, m in motes do
				m.part:Destroy()
			end
		end
	end)
end

-- ===================================================================
-- COREOGRAFÍAS (tiempos en segundos; la última es la disolución)
-- ===================================================================

-- Lunito · conejo lunar: asoma con rebote (orejas primero), se sienta alerta, se lava la cara,
-- da UN salto lunar con las orejas girando como hélices, se sacude y golpea el suelo
defs.Common = {
	span = 3.6,
	total = 7.0,
	turn = 0.5,
	feet = { "LegF", "LegB" },
	pose = function(t, P, ctx)
		local function ears(p: number, out: number)
			R(P, "EarL", p, 0, -out * ctx.bones.EarL.side)
			R(P, "EarR", p, 0, -out * ctx.bones.EarR.side)
		end
		P.drop = -math.sin(t * 4) * 0.02
		if t < 0.7 then
			P.sc = math.max(0.05, 1 + spring(t, -0.95, 9, 4))
			ears(0.35 * (1 - t / 0.7), 0)
			P.rate = 60
			return
		end
		if dissolve(t, 6.0, P) then
			ears(-0.3, 0.2)
			P.f = 2.4
			return
		end
		if t < 2.0 then
			local k = ease(ph(t, 0.7, 1.0))
			P.pitch = 0.3 * k
			P.drop = -0.12 * k
			R(P, "LegF", -0.3 * k)
			R(P, "Head", -0.25 * k + math.sin(t * 30) * 0.03)
			R(P, "EarL", 0, math.max(0, math.sin(t * 3)) * math.sin(t * 9) * 0.3)
			R(P, "EarR", 0, math.max(0, math.sin(t * 2.5 + 1)) * math.sin(t * 11) * 0.3)
		elseif t < 3.4 then
			-- se lava la cara con las patitas
			local k = ease(ph(t, 2.0, 2.2)) * (1 - ease(ph(t, 3.2, 3.4)))
			P.pitch = 0.35
			P.drop = -0.14
			R(P, "LegF", -0.3 + 1.1 * k + math.sin(t * 16) * 0.18 * k)
			R(P, "Head", -0.3 - 0.15 * k + math.sin(t * 16) * 0.06 * k)
			ears(-0.35 * k, 0.1 * k)
		elseif t < 4.7 then
			-- un salto lunar larguísimo
			local k = ph(t, 3.6, 4.7)
			local crouch = ease(ph(t, 3.4, 3.6)) * (1 - ph(t, 3.6, 3.7))
			P.drop = 0.2 * crouch
			P.h = arc(k) * 3.4
			P.f = 2.4 * ease(k)
			P.pitch = 0.2 * (1 - 2 * k)
			R(P, "LegB", -0.9 * arc(k))
			R(P, "LegF", 0.5 * arc(k))
			R(P, "Tail", -0.4 * arc(k))
			R(P, "EarL", 0, math.sin(t * 25) * 0.6 * arc(k))
			R(P, "EarR", 0, -math.sin(t * 25) * 0.6 * arc(k))
			P.rate = 20
		elseif t < 5.4 then
			-- se sacude como perrito
			local s = 1 - ph(t, 4.8, 5.4)
			P.f = 2.4
			P.roll = math.sin(t * 35) * 0.12 * s
			R(P, "Head", 0, math.sin(t * 35) * 0.3 * s)
			ears(0, math.sin(t * 35) * 0.4 * s)
		else
			local k = ph(t, 5.4, 6.0)
			P.f = 2.4
			R(P, "LegB", math.sin(k * math.pi * 3) * 0.5 * (1 - k))
			R(P, "Head", 0.1)
			ears(0.15, 0)
		end
	end,
	events = {
		{ 0.0, function(ctx)
			ctx.H.burst(ctx.feet() + Vector3.new(0, 1, 0), ColorSequence.new(Color3.fromRGB(220, 210, 255), WHITE), 25, 8, 0.6)
		end },
		{ 4.7, function(ctx)
			landFx(ctx, 10, 0.5)
			ctx.H.burst(ctx.feet(), ColorSequence.new(Color3.fromRGB(180, 200, 255)), 20, 6, 0.5)
		end },
		{ 5.5, function(ctx)
			ctx.H.ring(ctx.feet(), Color3.fromRGB(170, 190, 255), 2, 18, 0.6)
			if ctx.isOwner then
				ctx.H.shake(0.8, 0.3)
			end
		end },
	},
}

-- Crateruga · tortuga de cráter: cae escondida girando como una luna, saca las patas y la cabeza,
-- camina pesado, lanza rocas lunares que la orbitan y se esconde de golpe
defs.Uncommon = {
	span = 4.0,
	total = 8.0,
	turn = 0.7,
	feet = LEGS4,
	pose = function(t, P, ctx)
		local function tuck(k: number)
			for _, n in { "LegFL", "LegFR", "LegBL", "LegBR", "Tail" } do
				P.scl[n] = 1 - 0.75 * k
			end
			P.scl.Head = 1 - 0.7 * k
			P.off.Head = Vector3.new(0, -0.1 * k, 0.5 * k)
			P.drop += 0.25 * k
		end
		if t < 0.6 then
			-- cae del cielo escondida en su caparazón, girando como una luna
			local k = t / 0.6
			P.sc = math.max(0.05, ease(k * 2))
			P.h = (ctx.lift + 3) * (1 - k * k)
			tuck(1)
			P.spin = t * 12
			P.rate = 60
			return
		end
		if dissolve(t, 7.0, P) then
			tuck(1)
			P.f = 1.6
			return
		end
		if t < 1.6 then
			-- gira sobre el caparazón como una luna y frena
			tuck(1)
			local k = ph(t, 0.6, 1.6)
			P.spin = 7.2 + (4 * math.pi - 7.2) * (1 - (1 - k) ^ 2)
			P.roll = math.sin(t * 20) * 0.05 * (1 - k)
		elseif t < 2.4 then
			-- las patas salen una por una
			for i, n in { "LegFL", "LegBR", "LegFR", "LegBL", "Tail" } do
				local ki = ease(ph(t, 1.6 + i * 0.12, 1.6 + i * 0.12 + 0.15))
				P.scl[n] = 0.25 + 0.75 * ki
			end
			P.scl.Head = 0.3
			P.off.Head = Vector3.new(0, -0.1, 0.5)
			P.drop = 0.25 * (1 - ph(t, 1.6, 2.2))
			P.rate = 20
		elseif t < 4.2 then
			-- asoma la cabeza con cuidado y mira a los lados
			local k = ease(ph(t, 2.4, 3.0))
			P.scl.Head = 0.3 + 0.7 * k
			P.off.Head = Vector3.new(0, -0.1 * (1 - k), 0.5 * (1 - k))
			R(P, "Head", 0.05, math.sin(ph(t, 3.0, 4.2) * math.pi * 2) * 0.5 * k)
		elseif t < 5.8 then
			-- camina lento y pesado
			local tt = t - 4.2
			quadWalk(P, tt * 4, 0.3)
			P.f = 1.6 * ease(tt / 1.6)
			P.roll = math.sin(tt * 4) * 0.05
			R(P, "Head", math.sin(tt * 8) * 0.03)
		elseif t < 6.8 then
			-- estira el cuello hacia el cielo
			local k = ease(ph(t, 5.8, 6.2))
			P.f = 1.6
			P.off.Head = Vector3.new(0, 0.12 * k, -0.25 * k)
			R(P, "Head", 0.4 * k)
			P.pitch = 0.08 * k
		else
			-- ¡se esconde de golpe!
			P.f = 1.6
			tuck(ease(ph(t, 6.8, 6.95)))
			P.rate = 30
		end
	end,
	events = {
		{ 0.6, function(ctx) landFx(ctx, 10, 0.6) end },
		{ 6.0, function(ctx)
			ctx.H.burst(ctx.bonePos("Body"), ColorSequence.new(Color3.fromRGB(200, 255, 220)), 20, 8, 0.6)
			orbiters(ctx, 8, 3.2, Color3.fromRGB(150, 150, 160), 0.6, 1.1, Enum.Material.Slate)
		end },
		{ 6.85, function(ctx) ctx.H.burst(ctx.bonePos("Body"), ColorSequence.new(DUST), 15, 6, 0.8) end },
	},
}

-- Zorrocometa · zorro cometa: ladea la cabeza curioso, persigue su cola de cometa,
-- se marea, mueve la colita y hace el clavado de zorro con impacto de cometa
defs.Rare = {
	span = 4.4,
	total = 7.8,
	turn = 0.55,
	feet = LEGS4,
	setup = function(ctx)
		local tail = ctx.bones.Tail.part
		ctx.state.trail = trail(tail, Vector3.new(0, 0.25, 0), Vector3.new(0, -0.25, 0), ColorSequence.new(Color3.fromRGB(120, 230, 255), WHITE), 0.5)
		ctx.state.sparks = emitter(tail, { color = ColorSequence.new(Color3.fromRGB(120, 230, 255), WHITE), size = NumberSequence.new(0.35, 0), rate = 12 })
	end,
	pose = function(t, P, ctx)
		R(P, "Tail", -0.2, math.sin(t * 3) * 0.3)
		if t < 0.6 then
			-- entra corriendo de lado dejando su estela de cometa y frena
			local k = t / 0.6
			P.sc = math.min(1, 0.3 + k * 2)
			P.side = -7 * (1 - ease(k))
			quadWalk(P, t * 20, 0.6 * (1 - k))
			P.rate = 60
			return
		end
		if dissolve(t, 6.8, P) then
			P.f = 2.8
			return
		end
		if t < 1.0 then
			P.drop = spring(t - 0.6, 0.22, 18, 8)
		elseif t < 2.0 then
			-- ladea la cabeza, curioso
			local k = ph(t, 1.0, 2.0)
			R(P, "Head", 0.1, math.sin(k * math.pi * 2) * 0.15, math.sin(k * math.pi * 2) * 0.3)
			R(P, "Tail", 0, math.sin(t * 9) * 0.4)
		elseif t < 3.4 then
			-- persigue su cola de cometa dando vueltas
			local tt = t - 2.0
			P.spin = 4 * math.pi * ease(tt / 1.4)
			quadWalk(P, tt * 14, 0.5)
			R(P, "Tail", -0.2, 0.7)
			R(P, "Head", -0.1, -0.35)
			P.roll = 0.15
		elseif t < 3.8 then
			-- mareado
			local k = ph(t, 3.4, 3.8)
			P.roll = math.sin(k * 20) * 0.12 * (1 - k)
			R(P, "Head", 0, math.sin(k * 14) * 0.25 * (1 - k), 0.2 * (1 - k))
		elseif t < 4.4 then
			-- se agacha y mueve la colita antes de saltar
			local k = ease(ph(t, 3.8, 4.0))
			P.drop = 0.3 * k
			P.pitch = -0.12 * k
			P.roll = math.sin(t * 25) * 0.05 * k
			R(P, "Head", -0.15 * k)
			R(P, "Tail", -0.2, math.sin(t * 25) * 0.35)
		elseif t < 5.2 then
			-- clavado de zorro: salta alto y cae de cabeza
			local k = ph(t, 4.4, 5.2)
			P.h = arc(k) * 3.6
			P.f = 2.8 * ease(k)
			P.pitch = 0.4 - 1.2 * k
			R(P, "LegFL", 0.9 * arc(k))
			R(P, "LegFR", 0.9 * arc(k))
			R(P, "LegBL", -0.7 * arc(k))
			R(P, "LegBR", -0.7 * arc(k))
			R(P, "Tail", -0.5 * arc(k))
			P.rate = 22
		else
			-- se sienta orgulloso con la cola enrollada
			local k = ease(ph(t, 5.2, 5.6))
			P.f = 2.8
			P.pitch = 0.25 * k
			R(P, "LegBL", 0.8 * k)
			R(P, "LegBR", 0.8 * k)
			R(P, "Head", 0.15 * k, math.sin(t * 1.2) * 0.2)
			R(P, "Tail", 0.2 * k, 0.9 * k)
		end
	end,
	events = {
		{ 0.0, function(ctx) ctx.state.trail.Enabled = true end },
		{ 0.6, function(ctx)
			ctx.state.trail.Enabled = false
			landFx(ctx, 7, 0.3)
		end },
		{ 2.0, function(ctx) ctx.state.trail.Enabled = true end },
		{ 3.5, function(ctx) ctx.state.trail.Enabled = false end },
		{ 4.4, function(ctx) ctx.state.trail.Enabled = true end },
		{ 5.15, function(ctx)
			local feet = ctx.feet()
			ctx.H.ball(feet, Color3.fromRGB(140, 230, 255), 1, 9, 0.35)
			ctx.H.ring(feet, Color3.fromRGB(120, 220, 255), 2, 22, 0.7)
			ctx.H.burst(feet, ColorSequence.new(Color3.fromRGB(120, 230, 255), WHITE), 50, 22, 0.8)
			landFx(ctx, 12, 1.0)
		end },
		{ 5.3, function(ctx) ctx.state.trail.Enabled = false end },
	},
}

-- Nebulobo · lobo de nebulosa: acecha agachado, se sienta y aúlla: nace una nebulosa
-- y aparecen estrellas en el cielo, luego sacude el pelaje
defs.Epic = {
	span = 5.4,
	total = 8.4,
	turn = 0.6,
	feet = LEGS4,
	camera = true,
	setup = function(ctx)
		ctx.state.mist = emitter(ctx.bones.Body.part, {
			color = ColorSequence.new(Color3.fromRGB(150, 90, 255), Color3.fromRGB(80, 40, 160)),
			size = NumberSequence.new(1.2, 2.5),
			transparency = NumberSequence.new(0.7, 1),
			speed = NumberRange.new(0.5, 1.5),
			life = NumberRange.new(1, 2),
			rate = 5,
			light = 0.6,
		})
		ctx.state.stars = {}
	end,
	pose = function(t, P, ctx)
		R(P, "Tail", 0.1, math.sin(t * 1.5) * 0.15)
		if t < 0.6 then
			-- se forma desde una nube de nebulosa, con la cabeza baja
			local k = t / 0.6
			P.sc = 0.15 + 0.85 * ease(k)
			R(P, "Head", -0.3 * (1 - k))
			P.rate = 60
			return
		end
		if dissolve(t, 7.4, P) then
			P.f = 1.8
			return
		end
		local function sit(k: number)
			P.pitch += 0.38 * k
			R(P, "LegBL", 0.95 * k)
			R(P, "LegBR", 0.95 * k)
			R(P, "LegFL", -0.3 * k)
			R(P, "LegFR", -0.3 * k)
			P.drop += 0.15 * k
		end
		if t < 1.0 then
			P.drop = spring(t - 0.6, 0.4, 15, 6)
		elseif t < 2.6 then
			-- acecha agachado
			local tt = t - 1.0
			quadWalk(P, tt * 6, 0.35)
			P.f = 1.8 * ease(tt / 1.6)
			P.drop += 0.18
			R(P, "Head", -0.2, math.sin(tt * 2) * 0.15)
		elseif t < 3.0 then
			P.f = 1.8
			R(P, "Head", 0.1, math.sin(ph(t, 2.6, 3.0) * math.pi * 2) * 0.3)
		elseif t < 5.6 then
			-- se sienta y aúlla al cielo
			P.f = 1.8
			sit(ease(ph(t, 3.0, 3.5)))
			local hk = ease(ph(t, 3.5, 3.9))
			R(P, "Head", 0.55 * hk + math.sin(t * 14) * 0.03 * hk)
			R(P, "Tail", 0.2)
		elseif t < 6.2 then
			-- se levanta y sacude el pelaje
			P.f = 1.8
			sit(1 - ease(ph(t, 5.6, 5.9)))
			local s = 1 - ph(t, 5.8, 6.2)
			P.roll = math.sin(t * 30) * 0.12 * s
			R(P, "Head", 0, math.sin(t * 30) * 0.25 * s, math.sin(t * 30) * 0.15 * s)
		else
			P.f = 1.8
			R(P, "Head", 0.1, -0.35 * ease(ph(t, 6.2, 6.6)))
		end
	end,
	events = {
		{ 0.0, function(ctx)
			ctx.H.burst(ctx.feet() + Vector3.new(0, 2, 0), ColorSequence.new(Color3.fromRGB(170, 110, 255), Color3.fromRGB(90, 60, 200)), 45, 6, 3)
		end },
		{ 3.9, function(ctx)
			local mouth = ctx.mouth()
			local up = (ctx.fwd * 0.4 + Vector3.yAxis).Unit
			for i = 0, 2 do
				wave(ctx, mouth, up, Color3.fromRGB(180, 130, 255), i * 0.3, 16)
			end
			ctx.H.burst(mouth, ColorSequence.new(Color3.fromRGB(170, 110, 255), Color3.fromRGB(90, 60, 200)), 40, 10, 2.5)
			ctx.state.mist.Rate = 25
			ctx.H.screenFlash(0.15, Color3.fromRGB(200, 170, 255))
			if ctx.isOwner then
				ctx.H.shake(1, 1.2)
			end
			-- aparecen estrellas en el cielo
			for i = 1, 16 do
				task.delay(i * 0.08, function()
					local pos = ctx.pet.Position + Vector3.new(math.random(-14, 14), 10 + math.random() * 8, math.random(-14, 14))
					local s = ctx.H.fxPart(Enum.PartType.Ball, Color3.fromRGB(230, 210, 255), Vector3.one * 0.5, CFrame.new(pos))
					table.insert(ctx.state.stars, s)
				end)
			end
		end },
		{ 5.6, function(ctx) ctx.state.mist.Rate = 5 end },
	},
	cleanup = function(ctx)
		for _, s in ctx.state.stars do
			TweenService:Create(s, TweenInfo.new(1), { Transparency = 1 }):Play()
			Debris:AddItem(s, 1.1)
		end
	end,
}

-- Solarex · león solar: surge del suelo envuelto en luz solar, olfatea, camina, se para en dos
-- patas dando zarpazos al aire, pisa fuerte y ruge con la corona de sol encendida
defs.Legendary = {
	span = 6.2,
	total = 8.6,
	turn = 0.6,
	feet = LEGS4,
	camera = true,
	setup = function(ctx)
		local flameColor = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 150)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 150, 40)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 60, 20)),
		})
		ctx.state.flames = emitter(ctx.bones.Head.part, {
			pos = Vector3.new(0, 0.2, 0.25),
			color = flameColor,
			size = NumberSequence.new(1.1, 0),
			speed = NumberRange.new(2, 6),
			spread = Vector2.new(70, 70),
			life = NumberRange.new(0.3, 0.6),
			accel = Vector3.new(0, 8, 0),
			rate = 8,
		})
		ctx.state.tailFlame = emitter(ctx.bones.Tail.part, {
			pos = Vector3.new(0, 0.5, 0.4),
			color = flameColor,
			size = NumberSequence.new(0.7, 0),
			speed = NumberRange.new(1, 3),
			life = NumberRange.new(0.3, 0.6),
			accel = Vector3.new(0, 8, 0),
			rate = 18,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 200, 100)
		light.Range = 14
		light.Brightness = 0.5
		light.Parent = ctx.bones.Head.part
	end,
	pose = function(t, P, ctx)
		P.drop = -math.sin(t * 3) * 0.03
		R(P, "Tail", -0.15 + math.sin(t * 1.3) * 0.1, math.sin(t * 2.2) * 0.3)
		if t < 0.8 then
			local k = ease(t / 0.8)
			P.sc = math.max(0.05, 0.3 + 0.7 * k)
			P.h = -1.5 * (1 - k)
			R(P, "Head", 0.3 * (1 - k))
			P.rate = 60
			return
		end
		if dissolve(t, 7.6, P) then
			P.f = 2.9
			return
		end
		if t < 2.2 then
			local k = ph(t, 0.8, 2.2)
			R(P, "Head", math.sin(k * math.pi * 6) * 0.04 - 0.03, math.sin(k * math.pi * 2) * 0.3)
			P.yaw = math.sin(k * math.pi * 2) * 0.1
		elseif t < 3.6 then
			local tt = t - 2.2
			local amp = 0.42 * math.min(1, tt * 4, (1.4 - tt) * 4)
			quadWalk(P, tt * 8.5, amp)
			P.f = 2.6 * ease(tt / 1.4)
			R(P, "Head", math.sin(tt * 17) * 0.03, math.sin(tt * 2) * 0.08)
		elseif t < 4.6 then
			-- se para en dos patas y da zarpazos al aire
			local k = ease(ph(t, 3.6, 3.95)) * (1 - ease(ph(t, 4.35, 4.6)))
			P.f = 2.6
			P.pitch = 0.5 * k
			P.h = 0.9 * k
			R(P, "LegBL", -0.45 * k)
			R(P, "LegBR", -0.45 * k)
			R(P, "LegFL", 0.4 * k + math.sin(t * 14) * 0.5 * k)
			R(P, "LegFR", 0.4 * k - math.sin(t * 14) * 0.5 * k)
			R(P, "Head", -0.2 * k)
			R(P, "Tail", -0.3 * k)
			P.rate = 16
		elseif t < 5.0 then
			P.f = 2.6
			P.drop = spring(t - 4.6, 0.35, 15, 6)
		elseif t < 5.4 then
			local k = ease(ph(t, 5.0, 5.4))
			P.f = 2.6
			R(P, "Head", 0.35 * k)
			P.pitch = 0.06 * k
			P.drop = -0.08 * k
			R(P, "Tail", -0.3 * k)
		elseif t < 6.4 then
			local tt = t - 5.4
			local k = math.min(tt / 0.15, 1)
			P.f = 2.6 + 0.3 * k
			R(P, "Head", 0.35 - 0.5 * k + math.sin(tt * 30) * 0.035 * math.exp(-tt * 3), math.sin(tt * 20) * 0.1 * math.exp(-tt * 2.5))
			P.pitch = 0.06 - 0.1 * k
			P.sc = 1 + 0.06 * math.exp(-tt * 4)
			R(P, "Tail", -0.4, math.sin(tt * 16) * 0.35 * math.exp(-tt * 2))
			P.rate = 20
		else
			local k = ease(ph(t, 6.4, 7.0))
			P.f = 2.9
			R(P, "Head", 0.1 * k, -0.3 * k + math.sin(t * 1.4) * 0.05)
		end
	end,
	events = {
		{ 0.0, function(ctx)
			local feet = ctx.feet()
			ctx.H.column(feet, Color3.fromRGB(255, 200, 80), 35, 3, 1.0)
			ctx.H.ball(feet + Vector3.new(0, 2, 0), Color3.fromRGB(255, 220, 120), 2, 14, 0.7)
			ctx.H.ring(feet, Color3.fromRGB(255, 190, 60), 2, 20, 0.8)
		end },
		{ 4.6, function(ctx) landFx(ctx, 18, 1.3) end },
		{ 5.45, function(ctx)
			local mouth = ctx.mouth()
			ctx.state.flames:Emit(80)
			ctx.state.flames.Rate = 100
			ctx.H.ball(mouth, Color3.fromRGB(255, 220, 120), 1, 8, 0.35)
			for i = 0, 2 do
				wave(ctx, mouth, ctx.fwd, Color3.fromRGB(255, 210, 90), i * 0.14, 22)
			end
			ctx.H.ring(ctx.feet(), ctx.rarity.color, 3, 34, 0.9)
			ctx.H.burst(mouth, ctx.colors, 60, 32, 1)
			ctx.H.screenFlash(0.15, WHITE:Lerp(ctx.rarity.color, 0.12))
			ctx.H.shake(if ctx.isOwner then 3 else 1.2, 0.8)
		end },
		{ 6.3, function(ctx) ctx.state.flames.Rate = 8 end },
		{ 7.6, function(ctx)
			ctx.state.flames.Rate = 0
			ctx.state.tailFlame.Rate = 0
		end },
	},
}

-- Auroragón · dragón de aurora (erguido, dos patas): surge encorvado entre cristales de aurora,
-- se yergue abriendo las alas, da dos pisotones enormes, inhala, lanza un chorro de fuego de
-- aurora barriendo el suelo, da dos aletazos que lo elevan y aterriza rugiendo al cielo.
local function auroraColor(k: number): Color3
	return Color3.fromHSV((0.45 + k * 0.4) % 1, 0.55, 1)
end
defs.Mythic = {
	span = 9.6,
	total = 9.8,
	turn = 0.55,
	feet = { "LegL", "LegR" },
	camera = true,
	setup = function(ctx)
		local tail = ctx.bones.Tail
		ctx.state.tailFlame = emitter(tail.part, {
			pos = Vector3.new(-tail.size.X * 0.42, -tail.size.Y * 0.25, tail.size.Z * 0.15),
			color = ColorSequence.new(Color3.fromRGB(140, 255, 230), Color3.fromRGB(255, 120, 210)),
			texture = "rbxasset://textures/particles/fire_main.dds",
			light = 0.8,
			size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0.2) }),
			speed = NumberRange.new(1, 2.5),
			spread = Vector2.new(20, 20),
			life = NumberRange.new(0.35, 0.6),
			accel = Vector3.new(0, 10, 0),
			rate = 40,
		})
		local head = ctx.bones.Head
		local breath = emitter(head.part, {
			pos = Vector3.new(0, -head.size.Y * 0.1, -head.size.Z * 0.5),
			color = AURORA,
			texture = "rbxasset://textures/particles/fire_main.dds",
			light = 0.85,
			size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 3.6) }),
			speed = NumberRange.new(30, 38),
			spread = Vector2.new(9, 9),
			life = NumberRange.new(0.45, 0.6),
			transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
			rate = 0,
		})
		breath.EmissionDirection = Enum.NormalId.Front
		ctx.state.breath = breath
		for _, w in { "WingL", "WingR", "Body" } do
			local wb = ctx.bones[w]
			emitter(wb.part, {
				color = AURORA,
				size = NumberSequence.new(0.35, 0),
				speed = NumberRange.new(0.3, 1),
				life = NumberRange.new(0.8, 1.4),
				accel = Vector3.new(0, 1.5, 0),
				rate = 14,
			})
		end
		ctx.state.trails = {}
		for _, w in { "WingL", "WingR" } do
			local wb = ctx.bones[w]
			table.insert(ctx.state.trails, trail(wb.part, Vector3.new(wb.side * wb.size.X * 0.45, 0, 0), Vector3.new(0, 0, 0), AURORA, 0.35))
		end
	end,
	pose = function(t, P, ctx)
		R(P, "Tail", -0.05, math.sin(t * 1.7) * 0.25)
		P.drop = -math.sin(t * 2.4) * 0.05
		if t < 0.8 then
			-- surge encorvado, envuelto en sus alas
			local k = ease(t / 0.8)
			P.sc = math.max(0.05, k)
			P.pitch = -0.35
			P.drop = 0.35
			R(P, "Head", -0.4)
			wings(P, ctx, "WingL", "WingR", -0.5, 0.6)
			P.rate = 60
			return
		end
		if dissolve(t, 8.8, P) then
			wings(P, ctx, "WingL", "WingR", 0.7)
			R(P, "Head", 0.4)
			P.f = 3
			return
		end
		if t < 1.8 then
			-- se yergue y abre las alas de golpe
			local k = ease(ph(t, 0.8, 1.15))
			P.pitch = -0.35 + 0.45 * k
			P.drop = 0.35 * (1 - k)
			R(P, "Head", -0.4 + 0.85 * k, math.sin(t * 9) * 0.06 * k)
			wings(P, ctx, "WingL", "WingR", -0.5 + 1.45 * k, 0.6 * (1 - k))
			R(P, "Tail", -0.35 * k, math.sin(t * 5) * 0.4 * k)
			P.sc = 1 + 0.07 * k * math.exp(-(t - 1.15) * 4)
			P.rate = 20
		elseif t < 3.6 then
			-- dos pisotones pesados: levanta la pata, se ladea, y ¡PUM!
			local tt = t - 1.8
			local step = math.min(1, math.floor(tt / 0.9))
			local st = math.clamp((tt - step * 0.9) / 0.9, 0, 1)
			local leg = if step == 0 then "LegL" else "LegR"
			local sideSign = if step == 0 then 1 else -1
			local up = ease(math.clamp(st / 0.45, 0, 1))
			local slam = math.clamp((st - 0.45) / 0.12, 0, 1)
			local lifted = up * (1 - slam)
			R(P, leg, 0.85 * lifted)
			P.roll = sideSign * 0.14 * lifted
			P.h = 0.25 * lifted
			P.f = (step + ease(math.clamp(st / 0.57, 0, 1))) * 1.5
			P.pitch = 0.08 * lifted
			local after = math.max(0, st - 0.57)
			P.drop = if st > 0.57 then spring(after * 0.9, 0.45, 16, 7) else 0
			wings(P, ctx, "WingL", "WingR", 0.6 + 0.25 * lifted - 0.35 * slam * math.exp(-after * 8))
			R(P, "Head", 0.15 - 0.25 * slam * math.exp(-after * 6), 0)
			R(P, "Tail", -0.2, -sideSign * 0.35 * lifted)
			P.rate = if st > 0.45 and st < 0.65 then 45 else 14
		elseif t < 4.4 then
			-- inhala: se echa atrás, hincha el pecho, alas arriba
			local k = ease(ph(t, 3.6, 4.3))
			P.f = 3
			P.pitch = 0.28 * k
			P.sc = 1 + 0.07 * k
			R(P, "Head", 0.15 + 0.5 * k)
			wings(P, ctx, "WingL", "WingR", 0.6 + 0.45 * k)
			R(P, "Tail", -0.4 * k)
			P.rate = 9
		elseif t < 5.9 then
			-- chorro de fuego de aurora barriendo el suelo de lado a lado
			local k = ph(t, 4.4, 5.9)
			P.f = 3
			P.pitch = -0.18
			P.yaw = 0.6 * math.cos(k * math.pi)
			P.sc = 1 + 0.015 * math.sin(t * 45)
			R(P, "Head", -0.3, 0.2 * math.cos(k * math.pi))
			wings(P, ctx, "WingL", "WingR", 0.9 + math.sin(t * 30) * 0.05)
			R(P, "Tail", 0.1, -0.4 * math.cos(k * math.pi))
			P.rate = 12
		elseif t < 7.5 then
			-- aletazos: se agacha con las alas arriba, golpea hacia abajo y se eleva; aterriza con todo su peso
			local function flap(t0: number): number
				local u = math.clamp((t - t0) / 0.5, 0, 1)
				-- arriba → abajo rápido → recupera
				if u < 0.35 then
					return 1.15 - 2.0 * ease(u / 0.35)
				end
				return -0.85 + 2.0 * ease((u - 0.35) / 0.65)
			end
			P.f = 3
			local wingUp: number
			if t < 6.25 then
				local k = ease(ph(t, 5.9, 6.25))
				P.drop = 0.4 * k
				P.pitch = -0.1 * k
				wingUp = 0.9 + 0.25 * k
			elseif t < 7.0 then
				wingUp = if t < 6.75 then flap(6.25) else flap(6.75)
				local k = ease(ph(t, 6.25, 6.6))
				P.h = 2.6 * k + math.sin((t - 6.25) * 12) * 0.15
				P.pitch = 0.05
				R(P, "LegL", 0.45 * k)
				R(P, "LegR", 0.3 * k)
			else
				local k = ease(ph(t, 7.0, 7.3))
				P.h = 2.6 * (1 - k)
				wingUp = 0.9 * (1 - k) + 0.7 * k
				R(P, "LegL", 0.45 * (1 - k))
				R(P, "LegR", 0.3 * (1 - k))
				if t > 7.3 then
					P.drop = spring(t - 7.3, 0.55, 14, 6)
				end
			end
			wings(P, ctx, "WingL", "WingR", wingUp)
			R(P, "Head", 0.2)
			P.rate = 30
		else
			-- ruge al cielo con las alas abiertas y luego las pliega
			local k = ease(ph(t, 7.5, 7.9))
			local fold = ease(ph(t, 8.2, 8.7))
			P.f = 3
			P.pitch = 0.18 * k * (1 - fold)
			R(P, "Head", 0.7 * k * (1 - fold) + 0.2 * fold + math.sin(t * 40) * 0.03 * k * (1 - fold), 0)
			wings(P, ctx, "WingL", "WingR", (0.8 + 0.2 * k) * (1 - fold) - 0.2 * fold)
			R(P, "Tail", -0.4 * k, math.sin(t * 5) * 0.4)
			P.rate = 16
		end
	end,
	events = {
		{ 0.0, function(ctx)
			local feet = ctx.feet()
			ctx.H.burst(feet + Vector3.new(0, 2, 0), AURORA, 70, 12, 1.2)
			ctx.H.ring(feet, Color3.fromRGB(140, 255, 220), 2, 18, 0.7)
		end },
		{ 1.0, function(ctx)
			if ctx.H.auroraRibbons then
				ctx.H.auroraRibbons(function() return ctx.bonePos("Body") + Vector3.new(0, 3, 0) end, 2.6)
			end
			ctx.H.burst(ctx.pet.Position + Vector3.new(0, 2, 0), AURORA, 90, 30, 1.2)
			ctx.H.ring(ctx.feet(), Color3.fromRGB(170, 140, 255), 3, 32, 0.8)
			ctx.H.shake(if ctx.isOwner then 1.6 else 0.6, 0.45)
		end },
		{ 2.33, function(ctx)
			landFx(ctx, 20, 1.8)
			ctx.H.ring(ctx.feet(), Color3.fromRGB(140, 255, 220), 2, 22, 0.5)
		end },
		{ 3.23, function(ctx)
			landFx(ctx, 24, 2.2)
			ctx.H.ring(ctx.feet(), Color3.fromRGB(190, 150, 255), 2, 26, 0.5)
		end },
		{ 3.7, function(ctx)
			-- la aurora se concentra en su boca
			ctx.H.burst(ctx.mouth(), AURORA, 40, 4, 0.6)
		end },
		{ 4.4, function(ctx)
			ctx.state.breath.Rate = 220
			ctx.H.screenFlash(0.1, Color3.fromRGB(200, 255, 240))
			ctx.H.shake(if ctx.isOwner then 1.0 else 0.4, 1.5)
			-- chorro: bolas de fuego que salen de la boca en la dirección que mira la cabeza
			task.spawn(function()
				local head = ctx.bones.Head.part
				local i = 0
				while ctx.state.breath.Rate > 0 and head.Parent do
					i += 1
					local mouth = ctx.mouth()
					local dir = head.CFrame.LookVector
					dir = (Vector3.new(dir.X, math.min(dir.Y, -0.18), dir.Z)).Unit
					local p = ctx.H.fxPart(Enum.PartType.Ball, auroraColor((i % 12) / 12), Vector3.one * 0.5, CFrame.new(mouth))
					p.Transparency = 0.45
					TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
						Size = Vector3.one * 2.2,
						Transparency = 1,
						CFrame = CFrame.new(mouth + dir * 15),
					}):Play()
					Debris:AddItem(p, 0.6)
					if i % 4 == 0 then
						local hit = mouth + dir * 15
						ctx.H.ring(Vector3.new(hit.X, ctx.groundY + 0.3, hit.Z), auroraColor((i % 12) / 12), 1, 7, 0.5)
					end
					task.wait(0.045)
				end
			end)
		end },
		{ 5.9, function(ctx) ctx.state.breath.Rate = 0 end },
		{ 6.3, function(ctx)
			for _, tr in ctx.state.trails do
				tr.Enabled = true
			end
			ctx.H.ring(ctx.feet(), DUST, 3, 34, 0.7)
			ctx.H.burst(ctx.feet(), ColorSequence.new(DUST), 60, 34, 1.4)
			ctx.H.shake(if ctx.isOwner then 1.2 else 0.5, 0.4)
		end },
		{ 6.8, function(ctx)
			ctx.H.ring(ctx.feet(), DUST, 3, 30, 0.7)
			ctx.H.burst(ctx.feet(), AURORA, 40, 26, 1)
		end },
		{ 7.32, function(ctx)
			landFx(ctx, 28, 2.4)
			ctx.H.ring(ctx.feet(), Color3.fromRGB(140, 255, 220), 3, 40, 0.9)
			for _, tr in ctx.state.trails do
				tr.Enabled = false
			end
		end },
		{ 7.6, function(ctx)
			if ctx.H.auroraRibbons then
				ctx.H.auroraRibbons(function() return ctx.bonePos("Body") + Vector3.new(0, 4, 0) end, 1.6)
			end
			local mouth = ctx.mouth()
			for i = 0, 3 do
				wave(ctx, mouth, Vector3.new(0, 1, 0), auroraColor(i / 4), i * 0.12, 16)
			end
			ctx.H.burst(mouth, AURORA, 80, 30, 1.2)
			ctx.H.shake(if ctx.isOwner then 1.8 else 0.7, 0.8)
		end },
		{ 8.8, function(ctx) ctx.state.tailFlame.Rate = 0 end },
	},
}

-- Ballenastral · ballena celestial: nada por el aire ondulando, salta, da una vuelta completa,
-- sopla un chorro de estrellas y canta (sus constelaciones brillan)
defs.Celestial = {
	span = 7.2,
	total = 9.0,
	turn = 0.9,
	camera = true,
	setup = function(ctx)
		ctx.state.trails = {}
		for _, w in { "FinL", "FinR" } do
			local b = ctx.bones[w]
			if b then
				table.insert(ctx.state.trails, trail(b.part, Vector3.new(0, 0.15, 0), Vector3.new(0, -0.15, 0), ColorSequence.new(WHITE, Color3.fromRGB(120, 220, 255)), 0.9))
			end
		end
		emitter(ctx.bones.Body.part, { color = ColorSequence.new(WHITE, Color3.fromRGB(120, 220, 255)), size = NumberSequence.new(0.35, 0), rate = 12 })
		local hl = Instance.new("Highlight")
		hl.FillTransparency = 1
		hl.OutlineColor = Color3.fromRGB(150, 240, 255)
		hl.OutlineTransparency = 1
		hl.Adornee = ctx.rig
		hl.Parent = ctx.rig
		ctx.state.hl = hl
	end,
	pose = function(t, P, ctx)
		-- nado: el cuerpo ondula y la cola bate a destiempo
		local w = t * 2.2
		P.pitch = math.sin(w) * 0.08
		R(P, "Head", math.sin(w + 0.8) * 0.06)
		R(P, "Tail", -math.sin(w - 1.2) * 0.45)
		wings(P, ctx, "FinL", "FinR", math.sin(w) * 0.35)
		if t < 0.6 then
			-- sale nadando de un portal de estrellas
			local k = t / 0.6
			P.sc = math.max(0.05, ease(k))
			P.h = 3.5
			P.f = -6 * (1 - ease(k))
			P.rate = 60
			return
		end
		if dissolve(t, 8.0, P) then
			P.h += 3.5
			return
		end
		if t < 4.2 then
			-- nada en círculo
			local tt = t - 0.6
			local a = ease(tt / 3.6) * math.pi * 2
			P.f = 5 * math.sin(a)
			P.side = 5 * (1 - math.cos(a))
			P.spin = -a
			P.h = 3.5 + math.sin(tt * 1.5) * 0.6
			P.roll = -0.2
		elseif t < 5.2 then
			-- salta hacia arriba
			local k = ph(t, 4.2, 5.2)
			P.h = 3.5 + 3 * arc(k)
			P.pitch += 0.5 * arc(k) - 0.2 * k
			P.f = 1.5 * k
		elseif t < 6.2 then
			-- vuelta completa en el aire
			local k = ph(t, 5.2, 6.2)
			P.h = 3.5
			P.f = 1.5
			P.spinRoll = math.pi * 2 * ease(k)
		elseif t < 7.2 then
			-- sopla un chorro de estrellas
			P.h = 3.5
			P.f = 1.5
			R(P, "Head", 0.15 * arc(ph(t, 6.3, 6.9)))
		else
			-- canta mirándote
			P.h = 3.5 + math.sin(t * 2) * 0.2
			P.f = 1.5
			P.yaw = -0.5 * ease(ph(t, 7.2, 7.6))
			R(P, "Head", 0.12)
		end
	end,
	events = {
		{ 0.0, function(ctx)
			local portal = ctx.home - ctx.fwd * 6 + Vector3.new(0, 3.5, 0)
			ctx.H.ball(portal, Color3.fromRGB(120, 220, 255), 6, 0.5, 0.8)
			ctx.H.burst(portal, ColorSequence.new(WHITE, Color3.fromRGB(120, 220, 255)), 50, 10, 0.5)
		end },
		{ 0.8, function(ctx)
			for _, tr in ctx.state.trails do
				tr.Enabled = true
			end
		end },
		{ 6.4, function(ctx)
			local top = ctx.bonePos("Head") + Vector3.new(0, 1.5, 0)
			ctx.H.column(top, WHITE, 14, 0.8, 1.2)
			ctx.H.burst(top + Vector3.new(0, 6, 0), ColorSequence.new(WHITE, Color3.fromRGB(150, 230, 255)), 60, 10, 0.6)
		end },
		{ 7.3, function(ctx)
			local mouth = ctx.mouth()
			for i = 0, 3 do
				wave(ctx, mouth, ctx.toCam, Color3.fromRGB(120, 220, 255), i * 0.25, 20)
			end
			local hl = ctx.state.hl
			hl.OutlineTransparency = 0
			TweenService:Create(hl, TweenInfo.new(0.9), { OutlineTransparency = 1 }):Play()
			orbiters(ctx, 10, 5, WHITE, 0.4, 1.4)
		end },
	},
}

-- Galaxifénix · fénix galáctico (Cósmica): nace de una estrella que colapsa, se eleva mientras
-- una galaxia espiral se forma bajo sus alas, con cada aletazo crea planetas que lo orbitan,
-- dibuja su propia constelación en el cielo, absorbe toda la galaxia en su pecho y la libera
-- en un Big Bang; luego baja flotando entre lluvia de estrellas.
local FIRE_TEX = "rbxasset://textures/particles/fire_main.dds"
local FIRE_GALAXY = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 120, 225)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 70, 190)),
	ColorSequenceKeypoint.new(0.6, Color3.fromRGB(140, 70, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(40, 60, 200)),
})
-- Silueta de fénix para la constelación (x, y), con las líneas que unen estrellas
local PHX_STARS = {
	Vector2.new(0, 3.2), Vector2.new(0, 1.4), Vector2.new(0, -1.2), Vector2.new(-1.3, -3.4), Vector2.new(1.3, -3.4), Vector2.new(0, -3.9),
	Vector2.new(-2.2, 2.4), Vector2.new(-4.3, 3.9), Vector2.new(-6.2, 3.6), Vector2.new(-5.2, 1.6), Vector2.new(-3, 0.9),
	Vector2.new(2.2, 2.4), Vector2.new(4.3, 3.9), Vector2.new(6.2, 3.6), Vector2.new(5.2, 1.6), Vector2.new(3, 0.9),
}
local PHX_LINES = {
	{ 1, 2 }, { 2, 3 }, { 3, 4 }, { 3, 5 }, { 3, 6 },
	{ 2, 7 }, { 7, 8 }, { 8, 9 }, { 9, 10 }, { 10, 11 }, { 11, 2 },
	{ 2, 12 }, { 12, 13 }, { 13, 14 }, { 14, 15 }, { 15, 16 }, { 16, 2 },
}

defs.Cosmic = {
	span = 7.0,
	total = 10.0,
	turn = 0.35,
	feet = { "Legs" },
	camera = true,
	setup = function(ctx)
		local flames = {}
		local function fire(bone: string, pos: Vector3, size: number, rate: number, speed: number)
			local bb = ctx.bones[bone]
			local e = emitter(bb.part, {
				pos = pos,
				color = FIRE_GALAXY,
				texture = FIRE_TEX,
				light = 1,
				size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.9), NumberSequenceKeypoint.new(0.4, size * 1.4), NumberSequenceKeypoint.new(1, size * 0.3) }),
				speed = NumberRange.new(speed * 0.5, speed),
				spread = Vector2.new(25, 25),
				life = NumberRange.new(0.35, 0.65),
				accel = Vector3.new(0, 7, 0),
				transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }),
				drag = 3,
				rate = rate,
			})
			e.RotSpeed = NumberRange.new(-30, 30)
			e.Rotation = NumberRange.new(-15, 15)
			table.insert(flames, { e = e, base = rate })
		end
		for _, w in { "WingL", "WingR" } do
			local wb = ctx.bones[w]
			fire(w, Vector3.new(wb.side * wb.size.X * 0.4, wb.size.Y * 0.3, 0), 1.0, 30, 2)
			fire(w, Vector3.new(wb.side * wb.size.X * 0.15, 0, 0), 0.8, 20, 1.5)
		end
		local tb = ctx.bones.Tail
		fire("Tail", Vector3.new(0, -tb.size.Y * 0.35, 0), 1.2, 40, 1)
		fire("Head", Vector3.new(0, ctx.bones.Head.size.Y * 0.4, 0), 0.6, 25, 2)
		ctx.state.setFire = function(m: number)
			for _, f in flames do
				f.e.Rate = f.base * m
			end
		end
		ctx.state.stars = emitter(ctx.bones.Body.part, {
			color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 180, 255)),
			size = NumberSequence.new(0.22, 0),
			speed = NumberRange.new(1, 4),
			life = NumberRange.new(0.8, 1.4),
			rate = 25,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(220, 110, 255)
		light.Range = 16
		light.Brightness = 0.55
		light.Parent = ctx.bones.Body.part

		-- ===== Cosmos: galaxia espiral + planetas, controlados desde la pose =====
		local S = ctx.state
		S.gs = 0 -- tamaño de la galaxia (0..1+)
		S.gspin = 0
		S.suck = 0 -- 0 = normal, 1 = todo absorbido en el pecho
		S.planets = {}
		local dots = {}
		local N = 110
		for i = 1, N do
			local arm = i % 3
			local d = (i / N)
			local big = i % 9 == 0
			dots[i] = {
				part = ctx.H.fxPart(Enum.PartType.Ball, Color3.new(1, 1, 1), Vector3.one * (if big then 0.32 else 0.17), CFrame.new(ctx.pet.Position)),
				d = d,
				arm = arm,
				jitter = (math.random() - 0.5) * 0.5,
				hue = 0.85 - d * 0.35 + (math.random() - 0.5) * 0.06,
				y = (math.random() - 0.5) * 0.35,
			}
		end
		local core = ctx.H.fxPart(Enum.PartType.Ball, Color3.fromRGB(255, 210, 250), Vector3.one * 0.1, CFrame.new(ctx.pet.Position))
		local t = 0
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function(dt)
			local sp = workspace:GetAttribute("ChoreoSpeed")
			if typeof(sp) == "number" and sp > 0 then
				dt *= sp
			end
			t += dt
			local body = ctx.bonePos("Body")
			local gc = body - Vector3.new(0, 1.6, 0) - ctx.toCam * 1.5
			local up = Vector3.new(0, 1, 0)
			local e1 = up:Cross(ctx.toCam).Unit
			local tilt = math.rad(38)
			local e2 = (-ctx.toCam * math.cos(tilt) + up * math.sin(tilt)).Unit
			local nrm = e1:Cross(e2)
			local R = 7 * S.gs
			S.gspin += dt * (0.6 + S.suck * 5)
			for _, dot in dots do
				local r = dot.d * R * (1 - S.suck)
				local ang = dot.arm * (2 * math.pi / 3) + dot.d * 4.2 + dot.jitter + S.gspin
				local p = gc + e1 * (math.cos(ang) * r) + e2 * (math.sin(ang) * r) + nrm * (dot.y * (1 - S.suck))
				p = p:Lerp(body, S.suck * S.suck)
				dot.part.Position = p
				dot.part.Color = Color3.fromHSV(dot.hue % 1, 0.55, 1)
				dot.part.Transparency = if S.gs <= 0.01 then 1 else 0.05 + 0.4 * dot.d
			end
			core.Position = gc:Lerp(body, S.suck)
			core.Size = Vector3.one * (1.4 * S.gs * (1 - S.suck) + 0.05)
			core.Transparency = if S.gs <= 0.01 then 1 else 0.3
			for _, pl in S.planets do
				local age = t - pl.born
				local grow = math.min(1, age * 2.5)
				local r = pl.r * grow * (1 - S.suck)
				local ang = pl.a0 + age * pl.w
				local local3 = Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
				local tilted = CFrame.Angles(pl.tilt, 0, pl.tilt * 0.6):VectorToWorldSpace(local3)
				pl.part.Position = body + tilted
				pl.part.Size = Vector3.one * pl.size * grow * (1 - S.suck * 0.9)
			end
			if t > 10.5 or not ctx.pet.Parent then
				conn:Disconnect()
				for _, dot in dots do
					dot.part:Destroy()
				end
				core:Destroy()
				for _, pl in S.planets do
					pl.part:Destroy()
				end
			end
		end)
		S.addPlanet = function(color: Color3, r: number, size: number)
			local p = ctx.H.fxPart(Enum.PartType.Ball, color, Vector3.one * 0.05, CFrame.new(ctx.bonePos("Body")))
			p.Transparency = 0
			local tr = Instance.new("Trail")
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 0.2, 0)
			a0.Parent = p
			local a1 = Instance.new("Attachment")
			a1.Position = Vector3.new(0, -0.2, 0)
			a1.Parent = p
			tr.Attachment0 = a0
			tr.Attachment1 = a1
			tr.Color = ColorSequence.new(color)
			tr.LightEmission = 1
			tr.Lifetime = 0.5
			tr.Transparency = NumberSequence.new(0.3, 1)
			tr.Parent = p
			table.insert(S.planets, { part = p, r = r, size = size, a0 = math.random() * 6.28, w = 1.6 + math.random() * 0.8, tilt = (math.random() - 0.5) * 0.9, born = t })
		end
	end,
	pose = function(t, P, ctx)
		local S = ctx.state
		local function flap(phase: number, amp: number, base: number)
			local s = math.sin(phase)
			local shaped = if s < 0 then s else s * 0.75
			wings(P, ctx, "WingL", "WingR", base + shaped * amp, 0.1 * math.cos(phase))
			P.h += -math.sin(phase - 0.9) * amp * 0.35
			R(P, "Tail", 0.12 * math.sin(phase - 1.6), 0)
		end
		R(P, "Legs", -0.5)
		R(P, "Tail", 0, math.sin(t * 1.3) * 0.2)
		if t < 0.9 then
			-- una estrella colapsa y de ella sale el fénix, envuelto en sus alas
			local k = ease(ph(t, 0.35, 0.9))
			P.sc = math.max(0.03, k)
			P.h = 1.5
			wings(P, ctx, "WingL", "WingR", -0.75)
			R(P, "Head", -0.35)
			P.rate = 60
			return
		end
		if dissolve(t, 9.0, P) then
			flap(t * 7, 0.35, 0.1)
			P.h += 2.4
			return
		end
		if t < 2.4 then
			-- se eleva despacio abriendo las alas; la galaxia nace bajo él
			local k = ease(ph(t, 0.9, 2.2))
			S.gs = k
			P.h = 1.5 + 2.2 * k
			wings(P, ctx, "WingL", "WingR", -0.75 + 0.95 * ease(ph(t, 0.9, 1.5)) + math.sin(t * 3) * 0.08 * k)
			R(P, "Head", -0.35 + 0.6 * k)
			P.pitch = 0.08 * k
			P.yaw = math.sin(t * 0.8) * 0.1
			P.rate = 10
		elseif t < 4.6 then
			-- tres aletazos fuertes: cada uno crea un planeta
			local tt = t - 2.4
			S.gs = 1
			P.h = 3.7
			local beat = (tt % 0.73) / 0.73
			local down = if beat < 0.3 then ease(beat / 0.3) else 1 - ease((beat - 0.3) / 0.7)
			wings(P, ctx, "WingL", "WingR", 0.45 - 1.0 * down, -0.15 * down)
			P.h += 0.5 * down
			P.pitch = -0.1 * down
			R(P, "Head", 0.15 + 0.15 * down, math.sin(tt * 1.6) * 0.3)
			P.rate = 18
		elseif t < 6.0 then
			-- se queda quieto con las alas abiertas: su constelación aparece en el cielo
			local k = ph(t, 4.6, 6.0)
			P.h = 3.9 + math.sin(t * 2) * 0.12
			flap(t * 2.6, 0.12, 0.35)
			R(P, "Head", 0.45)
			P.pitch = 0.12
			P.sc = 1 + 0.02 * math.sin(t * 6)
			P.rate = 8
		elseif t < 7.1 then
			-- absorbe la galaxia entera: se envuelve en sus alas y brilla
			local k = ease(ph(t, 6.0, 7.0))
			S.suck = k
			P.h = 3.9
			wings(P, ctx, "WingL", "WingR", 0.35 - 1.15 * k, 0.4 * k)
			R(P, "Head", 0.45 - 0.8 * k)
			P.pitch = -0.15 * k
			P.sc = 1 - 0.12 * k + math.sin(t * 40) * 0.015 * k
			P.roll = math.sin(t * 25) * 0.02 * k
			P.rate = 14
		elseif t < 7.8 then
			-- ¡Big Bang! abre las alas de golpe
			local k = ease(ph(t, 7.1, 7.3))
			S.suck = 0
			S.gs = 0
			P.h = 4.1 + 0.4 * k
			wings(P, ctx, "WingL", "WingR", -0.8 + 1.4 * k)
			R(P, "Head", -0.35 + 0.85 * k)
			P.pitch = 0.2 * k
			P.sc = 0.88 + 0.22 * k * math.exp(-(t - 7.3) * 3)
			P.rate = 40
		else
			-- baja flotando y canta entre la lluvia de estrellas
			local tt = t - 7.8
			local k = ease(ph(t, 7.8, 8.9))
			P.h = 4.5 - 2 * k
			flap(tt * 5, 0.3, 0.2)
			R(P, "Head", 0.35 + math.sin(t * 9) * 0.12, math.sin(t * 2) * 0.15)
			P.rate = 12
		end
	end,
	events = {
		{ 0.0, function(ctx)
			-- estrella que brilla y colapsa
			local c = ctx.pet.Position + Vector3.new(0, 1.5, 0)
			ctx.H.ball(c, Color3.fromRGB(255, 240, 255), 0.4, 6, 0.35)
			ctx.H.burst(c, ColorSequence.new(Color3.new(1, 1, 1)), 40, 18, 0.5)
		end },
		{ 0.4, function(ctx)
			local c = ctx.pet.Position + Vector3.new(0, 1.5, 0)
			ctx.H.ring(c, Color3.fromRGB(230, 120, 255), 1, 16, 0.6)
			ctx.H.burst(c, FIRE_GALAXY, 70, 14, 1.2)
		end },
		{ 1.2, function(ctx)
			ctx.state.setFire(2)
			ctx.H.burst(ctx.bonePos("Body"), FIRE_GALAXY, 60, 20, 1.1)
		end },
		{ 1.8, function(ctx) ctx.state.setFire(1) end },
		-- cada aletazo lanza una estrella que se vuelve planeta
		{ 2.62, function(ctx)
			ctx.state.addPlanet(Color3.fromRGB(110, 200, 255), 2.8, 0.6)
			ctx.H.ring(ctx.bonePos("Body"), Color3.fromRGB(110, 200, 255), 1, 12, 0.5)
		end },
		{ 3.35, function(ctx)
			ctx.state.addPlanet(Color3.fromRGB(255, 130, 200), 3.6, 0.8)
			ctx.H.ring(ctx.bonePos("Body"), Color3.fromRGB(255, 130, 200), 1, 14, 0.5)
		end },
		{ 4.08, function(ctx)
			ctx.state.addPlanet(Color3.fromRGB(255, 210, 120), 4.4, 0.5)
			ctx.H.ring(ctx.bonePos("Body"), Color3.fromRGB(255, 210, 120), 1, 16, 0.5)
		end },
		{ 4.6, function(ctx)
			-- constelación del fénix detrás de él, mirando a la cámara
			local center = ctx.bonePos("Body") - ctx.toCam * 7 + Vector3.new(0, 2.5, 0)
			local right = Vector3.new(0, 1, 0):Cross(ctx.toCam).Unit
			local parts = {}
			for i, v in PHX_STARS do
				local pos = center + right * v.X * 1.5 + Vector3.new(0, v.Y * 1.5, 0)
				local s = ctx.H.fxPart(Enum.PartType.Ball, Color3.new(1, 1, 1), Vector3.one * 0.05, CFrame.new(pos))
				local att = Instance.new("Attachment")
				att.Parent = s
				parts[i] = { part = s, att = att }
				task.delay(i * 0.05, function()
					if s.Parent then
						TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Size = Vector3.one * 0.6 }):Play()
					end
				end)
			end
			for j, l in PHX_LINES do
				task.delay(0.3 + j * 0.05, function()
					local p0, p1 = parts[l[1]], parts[l[2]]
					if not (p0.part.Parent and p1.part.Parent) then
						return
					end
					local beam = Instance.new("Beam")
					beam.Attachment0 = p0.att
					beam.Attachment1 = p1.att
					beam.Color = ColorSequence.new(Color3.fromRGB(255, 170, 240), Color3.fromRGB(160, 150, 255))
					beam.LightEmission = 1
					beam.Width0 = 0.14
					beam.Width1 = 0.14
					beam.FaceCamera = true
					beam.Transparency = NumberSequence.new(0.15)
					beam.Parent = p0.part
				end)
			end
			-- se desvanece cuando el fénix absorbe la galaxia
			task.delay(2.3, function()
				for _, p in parts do
					if p.part.Parent then
						TweenService:Create(p.part, TweenInfo.new(0.5), { Size = Vector3.one * 0.05, Transparency = 1 }):Play()
						Debris:AddItem(p.part, 0.6)
					end
				end
			end)
		end },
		{ 6.0, function(ctx)
			ctx.state.setFire(0.4)
			ctx.state.stars.Rate = 0
		end },
		{ 7.1, function(ctx)
			local c = ctx.bonePos("Body")
			ctx.state.setFire(3)
			ctx.state.stars.Rate = 40
			ctx.H.ball(c, Color3.fromRGB(255, 220, 255), 1, 26, 0.55)
			ctx.H.ring(c, Color3.fromRGB(255, 100, 210), 2, 50, 1)
			ctx.H.ring(c + Vector3.new(0, 0.3, 0), Color3.fromRGB(120, 150, 255), 2, 40, 1.2)
			ctx.H.burst(c, FIRE_GALAXY, 160, 45, 1.6)
			ctx.H.burst(c, ColorSequence.new(Color3.new(1, 1, 1)), 90, 35, 0.6)
			if ctx.H.galaxyDisc then
				ctx.H.galaxyDisc(function() return ctx.bonePos("Body") + Vector3.new(0, 2, 0) end, 2.6)
			end
			ctx.H.screenFlash(0.2, Color3.fromRGB(245, 215, 255))
			ctx.H.shake(if ctx.isOwner then 2.4 else 1, 0.7)
		end },
		{ 7.8, function(ctx)
			ctx.state.setFire(1.2)
			-- lluvia de estrellas
			for i = 1, 14 do
				task.delay(i * 0.08, function()
					local c = ctx.bonePos("Body") + Vector3.new((math.random() - 0.5) * 14, 7, (math.random() - 0.5) * 14)
					local s = ctx.H.fxPart(Enum.PartType.Ball, Color3.fromHSV(0.7 + math.random() * 0.2, 0.3, 1), Vector3.one * 0.35, CFrame.new(c))
					TweenService:Create(s, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
						Position = Vector3.new(c.X, ctx.groundY + 0.3, c.Z),
						Transparency = 0.6,
					}):Play()
					Debris:AddItem(s, 1.2)
				end)
			end
		end },
		{ 9.0, function(ctx)
			ctx.state.setFire(0)
			ctx.state.stars.Rate = 0
		end },
	},
}

-- Singularis · gatito agujero negro (la más rara, versión épica):
-- el cielo se oscurece y se abre un agujero negro gigante; de su centro sale flotando el gatito
-- y el agujero se encoge hasta volverse su juguete. Juega con él como con un estambre (cada
-- golpe deja ondas de gravedad), lo pone a orbitar dejando un anillo de luz, lo equilibra sobre
-- sus patitas mientras las rocas del suelo flotan a su alrededor y las estrellas caen en espiral,
-- mira a la cámara, lanza el juguete al cielo donde vuelve a ser un agujero gigante que lo atrae
-- y lo hace desaparecer... y renace de un agujero blanco en un estallido de luz, con su juguete.
defs.Singular = {
	span = 4.3,
	total = 13.6,
	turn = 0.5,
	feet = { "LegsF", "LegsB" },
	camera = true,
	customExit = true,
	setup = function(ctx)
		local S = ctx.state
		local H = ctx.H
		S.camYaw = 0
		S.dark = 0
		S.bigScale = 0
		S.bigPos = ctx.home + Vector3.new(0, 6, 0)
		S.lift = 0
		S.pull = 0
		S.debrisSpin = 0
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(190, 150, 255)
		light.Range = 12
		light.Brightness = 0.45
		light.Parent = ctx.bones.Body.part
		S.light = light

		-- oscurecer el ambiente solo para el dueño
		if ctx.isOwner then
			local cc = Instance.new("ColorCorrectionEffect")
			cc.Name = "SingularisDark"
			cc.Parent = game:GetService("Lighting")
			S.cc = cc
		end

		-- ===== agujero negro grande =====
		local bigCore = H.fxPart(Enum.PartType.Ball, Color3.new(0, 0, 0), Vector3.one, CFrame.new(S.bigPos), Enum.Material.Neon)
		local photon = H.fxPart(Enum.PartType.Ball, Color3.fromRGB(235, 210, 255), Vector3.one, CFrame.new(S.bigPos))
		local bigGlow = H.fxPart(Enum.PartType.Ball, Color3.fromRGB(150, 90, 255), Vector3.one, CFrame.new(S.bigPos))
		local diskA = H.fxPart(Enum.PartType.Cylinder, Color3.fromRGB(255, 170, 235), Vector3.one, CFrame.new(S.bigPos))
		local diskB = H.fxPart(Enum.PartType.Cylinder, Color3.fromRGB(140, 110, 255), Vector3.one, CFrame.new(S.bigPos))
		S.bigParts = { bigCore, photon, bigGlow, diskA, diskB }
		S.bigSpin = 0
		S.drawBig = function(dt: number)
			S.bigSpin += dt * 1.6
			local s = S.bigScale
			local vis = s > 0.02
			local p = S.bigPos
			bigCore.Size = Vector3.one * 3 * s
			photon.Size = Vector3.one * 3.35 * s
			bigGlow.Size = Vector3.one * 5.2 * s
			diskA.Size = Vector3.new(0.05, 9 * s, 9 * s)
			diskB.Size = Vector3.new(0.05, 12 * s, 12 * s)
			bigCore.CFrame = CFrame.new(p)
			photon.CFrame = CFrame.new(p)
			bigGlow.CFrame = CFrame.new(p)
			diskA.CFrame = CFrame.new(p) * CFrame.Angles(0.35, S.bigSpin, 0.12) * CFrame.Angles(0, 0, math.rad(90))
			diskB.CFrame = CFrame.new(p) * CFrame.Angles(0.35, -S.bigSpin * 0.6, 0.12) * CFrame.Angles(0, 0, math.rad(90))
			bigCore.Transparency = if vis then 0 else 1
			photon.Transparency = if vis then 0.8 else 1
			bigGlow.Transparency = if vis then 0.93 else 1
			diskA.Transparency = if vis then 0.35 else 1
			diskB.Transparency = if vis then 0.7 else 1
		end

		-- ===== juguete: mini agujero negro =====
		local core = H.fxPart(Enum.PartType.Ball, Color3.new(0, 0, 0), Vector3.one * 0.55, CFrame.new(ctx.home), Enum.Material.Neon)
		local ring = H.fxPart(Enum.PartType.Ball, Color3.fromRGB(235, 210, 255), Vector3.one * 0.62, CFrame.new(ctx.home))
		local disc = H.fxPart(Enum.PartType.Cylinder, Color3.fromRGB(255, 160, 230), Vector3.new(0.03, 1.3, 1.3), CFrame.new(ctx.home))
		local swirl = emitter(core, {
			color = ColorSequence.new(Color3.fromRGB(255, 180, 240), Color3.fromRGB(140, 100, 255)),
			size = NumberSequence.new(0.12, 0),
			speed = NumberRange.new(-2, -1.2),
			life = NumberRange.new(0.35, 0.5),
			rate = 25,
		})
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.18, 0)
		a0.Parent = core
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.18, 0)
		a1.Parent = core
		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Color = ColorSequence.new(Color3.fromRGB(255, 170, 240), Color3.fromRGB(120, 140, 255))
		tr.LightEmission = 1
		tr.FaceCamera = true
		tr.Lifetime = 0.35
		tr.WidthScale = NumberSequence.new(1, 0.2)
		tr.Transparency = NumberSequence.new(0.15, 1)
		tr.Parent = core
		S.toyTrail = tr
		S.toyParts = { core, ring, disc }
		S.toySwirl = swirl
		S.toySpin = 0
		S.toyPos = S.bigPos
		S.toyVel = Vector3.zero
		S.drawToy = function(scale: number, dt: number)
			S.toySpin += dt * 6
			local vis = scale > 0.02
			local pos = S.toyPos
			core.Size = Vector3.one * 0.55 * scale
			ring.Size = Vector3.one * 0.64 * scale
			disc.Size = Vector3.new(0.03, 1.3 * scale, 1.3 * scale)
			core.CFrame = CFrame.new(pos)
			ring.CFrame = CFrame.new(pos)
			disc.CFrame = CFrame.new(pos) * CFrame.Angles(0.5, S.toySpin, 0.25) * CFrame.Angles(0, 0, math.rad(90))
			core.Transparency = if vis then 0 else 1
			ring.Transparency = if vis then 0.78 else 1
			disc.Transparency = if vis then 0.25 else 1
			swirl.Rate = if vis then 25 else 0
			tr.Enabled = vis
		end
		S.stepToy = function(target: Vector3, dt: number, stiff: number?)
			local k = stiff or 30
			local c = 2 * math.sqrt(k) * 0.55
			local acc = (target - S.toyPos) * k - S.toyVel * c
			S.toyVel += acc * dt
			S.toyPos += S.toyVel * dt
		end
		S.kick = function(v: Vector3)
			S.toyVel += v
		end

		-- ===== rocas que flotan por la gravedad del gatito =====
		S.debris = {}
		for i = 1, 9 do
			local sz = 0.25 + math.random() * 0.45
			local p = H.fxPart(Enum.PartType.Ball, Color3.fromRGB(95 + math.random(0, 25), 88, 125), Vector3.new(sz, sz * 0.75, sz * 0.9), CFrame.new(ctx.home), Enum.Material.Slate)
			p.Transparency = 1
			table.insert(S.debris, {
				part = p,
				a = i / 9 * math.pi * 2 + math.random() * 0.4,
				r = 3.2 + math.random() * 2.4,
				y = 1.8 + math.random() * 3,
				rot = Vector3.new(math.random(), math.random(), math.random()) * 3,
			})
		end
		S.drawDebris = function(dt: number)
			S.debrisSpin += dt * (0.5 + S.lift * 0.6)
			for _, d in S.debris do
				local vis = S.lift > 0.02 and S.pull < 0.97
				local ang = d.a + S.debrisSpin
				local base = ctx.home + Vector3.new(math.cos(ang) * d.r, 0.2 + d.y * S.lift, math.sin(ang) * d.r)
				local pos = base:Lerp(S.bigPos, S.pull * S.pull)
				d.part.CFrame = CFrame.new(pos) * CFrame.Angles(d.rot.X * S.debrisSpin, d.rot.Y * S.debrisSpin, d.rot.Z * S.debrisSpin)
				d.part.Transparency = if vis then 0 else 1
			end
		end

		-- onda de gravedad que mira a la cámara
		S.ripple = function(pos: Vector3, size: number?, color: Color3?)
			local cam = workspace.CurrentCamera.CFrame.Position
			local cf = CFrame.lookAt(pos, cam) * CFrame.Angles(0, math.rad(90), 0)
			local p = H.fxPart(Enum.PartType.Cylinder, color or Color3.fromRGB(210, 180, 255), Vector3.new(0.04, 0.4, 0.4), cf)
			p.Transparency = 0.35
			TweenService:Create(p, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.02, size or 6, size or 6),
				Transparency = 1,
			}):Play()
			Debris:AddItem(p, 0.8)
		end
		S.drawBig(0)
		S.drawToy(0, 0)
		S.drawDebris(0)
	end,
	cleanup = function(ctx)
		local S = ctx.state
		for _, p in S.toyParts do p:Destroy() end
		for _, p in S.bigParts do p:Destroy() end
		for _, d in S.debris do d.part:Destroy() end
		if S.cc then
			local cc = S.cc
			TweenService:Create(cc, TweenInfo.new(0.6), { Brightness = 0, Saturation = 0, TintColor = Color3.new(1, 1, 1) }):Play()
			Debris:AddItem(cc, 0.7)
		end
	end,
	pose = function(t, P, ctx, dt)
		dt = dt or 0
		local S = ctx.state
		local up = Vector3.new(0, 1, 0)
		local bodyPart = ctx.bones.Body.part
		local headPart = ctx.bones.Head.part
		local BODY_H = 1.75 -- altura del centro del cuerpo sobre la raíz
		local function camDir(): Vector3
			local cam = workspace.CurrentCamera.CFrame.Position
			local d = Vector3.new(cam.X - ctx.home.X, 0, cam.Z - ctx.home.Z)
			return if d.Magnitude > 0.1 then d.Unit else ctx.toCam
		end
		do
			local d = camDir()
			local target = math.atan2(-d:Dot(ctx.right), d:Dot(ctx.fwd))
			while target - S.camYaw > math.pi do target -= 2 * math.pi end
			while target - S.camYaw < -math.pi do target += 2 * math.pi end
			S.camYaw = target
		end
		local function chest(): Vector3
			return bodyPart.Position
		end
		-- coloca al gato para que el centro de su cuerpo quede en "p"
		local function catAt(p: Vector3)
			local rel = p - ctx.home
			P.f = rel:Dot(ctx.fwd)
			P.side = rel:Dot(ctx.right)
			P.h = rel.Y - BODY_H
		end
		-- mirada suave: el cuerpo gira hacia el objetivo y la cabeza solo un poco (sin deformar)
		local function look(p: Vector3, amount: number)
			local d = p - chest()
			local yaw = math.atan2(-d:Dot(ctx.right), d:Dot(ctx.fwd))
			P.yaw = yaw * 0.7 * amount
			local hd = bodyPart.CFrame:VectorToObjectSpace(p - headPart.Position)
			local flat = math.sqrt(hd.X * hd.X + hd.Z * hd.Z)
			local hy = math.clamp(math.atan2(-hd.X, -hd.Z), -0.3, 0.3)
			local hp = math.clamp(math.atan2(hd.Y, math.max(flat, 0.01)), -0.2, 0.25)
			R(P, "Head", hp * amount, hy * amount)
		end

		-- ===== flotación base =====
		local fl = t * 2.0
		local baseF, baseS = S.catF or 0, S.catS or 0
		P.f = baseF
		P.side = baseS
		P.h = 2.0 + math.sin(fl) * 0.18
		P.pitch = math.sin(fl - 0.9) * 0.04
		P.roll = math.sin(t * 1.1) * 0.03
		R(P, "LegsF", 0.1 * math.sin(fl - 1.3))
		R(P, "LegsB", -0.08 * math.sin(fl - 1.6))
		R(P, "Tail", -0.3 + 0.15 * math.sin(t * 1.6), 0.4 * math.sin(t * 1.2))
		P.rate = 8
		local toyScale = 0
		local toyTarget = ctx.home + ctx.fwd * 2.2 + ctx.right * 0.8 + up * 3.4
		local toyStiff = 20
		local trailLife = 0.35
		local dark = 0.2

		if t < 2.3 then
			-- el cielo se oscurece, se abre el agujero negro gigante y de él sale el gatito
			S.bigPos = ctx.home + up * 6.2 - camDir() * 1.5
			local open = ease(ph(t, 0.0, 0.7))
			local close = ease(ph(t, 1.5, 2.3))
			S.bigScale = open * (1 - close * 0.92)
			if t > 1.5 then
				S.bigPos = S.bigPos:Lerp(ctx.home + ctx.fwd * 2.2 + ctx.right * 0.8 + up * 3.4, close)
			end
			dark = 0.75 * open - 0.55 * close
			local k = ease(ph(t, 0.6, 2.1))
			local from = ctx.home + up * 6.2 - camDir() * 1.5
			local to = ctx.home + up * (2.0 + BODY_H)
			catAt(from:Lerp(to, k))
			P.sc = math.max(0.01, ease(ph(t, 0.6, 1.3)))
			P.spin = (1 - k) * math.pi * 2
			R(P, "LegsF", -0.5 * (1 - k))
			R(P, "LegsB", -0.5 * (1 - k))
			R(P, "Tail", -0.8 * (1 - k), 0.5)
			P.rate = 40
			S.toyPos = S.bigPos
			S.toyVel = Vector3.zero
			if t > 2.15 then
				toyScale = 1
				S.bigScale = 0
			end
		elseif t < 3.0 then
			-- el juguete flota frente a él; lo observa y menea el trasero
			toyScale = 1
			local u = t - 2.3
			toyTarget = ctx.home + ctx.fwd * (2.2 + math.sin(u * 3) * 0.2) + ctx.right * 0.8 + up * (3.4 + math.sin(u * 4) * 0.15)
			look(S.toyPos, 0.8)
			local w = ease(ph(t, 2.6, 2.8))
			P.pitch = -0.1 * w
			R(P, "LegsB", -0.35 * w)
			P.roll = math.sin(t * 18) * 0.06 * w
			R(P, "Tail", -0.2, math.sin(t * 18) * 0.4 * w)
		elseif t < 4.2 then
			-- dos zarpazos: lo manda de lado y luego hacia arriba; lo persigue flotando
			toyScale = 1
			local u = t - 3.0
			local tap = math.max(arc(math.clamp((t - 3.05) / 0.25, 0, 1)), arc(math.clamp((t - 3.85) / 0.25, 0, 1)))
			R(P, "LegsF", 0.85 * tap)
			local k = ease(ph(t, 3.3, 4.0))
			S.catF = 0.9 * k
			S.catS = 1.4 * k
			P.f = S.catF
			P.side = S.catS
			P.h += arc(ph(t, 3.3, 4.0)) * 0.5
			toyTarget = ctx.home + ctx.fwd * 2.6 + ctx.right * (0.8 + 2.4 * ease(math.min(1, u * 2))) + up * 3.6
			look(S.toyPos, 1)
			toyStiff = 12
			P.rate = 14
		elseif t < 6.2 then
			-- lo pone a orbitar a su alrededor: deja un anillo de luz y el gatito gira siguiéndolo
			toyScale = 1
			local u = t - 4.2
			local ang = u * (2.2 + u * 0.6)
			local c = chest()
			toyTarget = c + (ctx.fwd * math.cos(ang) + ctx.right * math.sin(ang)) * 2.4 + up * (-0.2 + math.sin(ang * 2) * 0.3)
			toyStiff = 60
			trailLife = 1.1
			look(S.toyPos, 0.8)
			R(P, "LegsF", 0.25 + 0.2 * math.sin(t * 5))
			R(P, "Tail", -0.4, 0.6 * math.sin(t * 4))
			P.rate = 10
		elseif t < 7.9 then
			-- control de la gravedad: equilibra el juguete sobre sus patitas, las rocas flotan,
			-- las estrellas caen en espiral y el ambiente se oscurece
			toyScale = 1
			local k = ease(ph(t, 6.2, 6.8))
			S.lift = k
			dark = 0.2 + 0.4 * k
			R(P, "LegsF", 0.75 * k)
			P.pitch = 0.12 * k
			R(P, "Head", 0.2 * k)
			R(P, "Tail", -0.8 * k, 0.3 * math.sin(t * 3))
			toyTarget = chest() + (bodyPart.CFrame.LookVector * 1.9) + up * (0.15 + math.sin(t * 5) * 0.12)
			toyStiff = 40
			P.h += 0.4 * k
			P.rate = 8
		elseif t < 8.9 then
			-- mira a la cámara, ladea la cabecita; el juguete gira despacio junto a su pata
			toyScale = 1
			S.lift = 1
			dark = 0.6
			local k = ease(ph(t, 7.9, 8.3))
			P.yaw = S.camYaw * k
			P.h += 0.4
			R(P, "Head", 0.1 * k, 0, 0.2 * math.sin((t - 7.9) * 3) * k)
			R(P, "Tail", -0.7, 0.35 * math.sin(t * 3))
			local ang = (t - 7.9) * 2
			toyTarget = chest() + ctx.right * 1.3 * math.cos(ang) + camDir() * 0.6 + up * (0.6 + 0.2 * math.sin(ang))
			toyStiff = 30
		elseif t < 10.0 then
			-- lanza el juguete al cielo: se vuelve un agujero negro gigante que atrae las rocas y al gatito
			local throw = ease(ph(t, 8.9, 9.15))
			R(P, "LegsF", 0.9 * arc(ph(t, 8.9, 9.2)))
			P.yaw = S.camYaw
			local sky = ctx.home + up * 7 - camDir() * 2.5
			S.bigPos = sky
			if t < 9.2 then
				toyScale = 1
				toyTarget = sky
				toyStiff = 80
			else
				toyScale = 0
				S.toyPos = sky
			end
			local grow = ease(ph(t, 9.1, 9.5))
			local collapse = math.clamp((t - 9.85) / 0.15, 0, 1)
			S.bigScale = 1.25 * grow * (1 - collapse)
			S.lift = 1
			S.pull = ease(ph(t, 9.3, 9.8))
			dark = 0.6 + 0.3 * grow
			local pull = ease(ph(t, 9.4, 9.95))
			local start = ctx.home + ctx.fwd * (S.catF or 0) + ctx.right * (S.catS or 0) + up * (2.4 + BODY_H)
			catAt(start:Lerp(sky, pull))
			P.spin = pull * pull * 6
			P.sc = math.max(0.01, 1 - math.max(0, (pull - 0.7) / 0.3))
			R(P, "LegsF", 0.6 * pull)
			R(P, "LegsB", -0.5 * pull)
			R(P, "Tail", 0.4 * pull, 0)
			P.rate = 30
		elseif t < 10.5 then
			-- silencio: todo desapareció
			toyScale = 0
			S.bigScale = 0
			S.lift = 0
			S.pull = 1
			dark = 0.9
			S.catF, S.catS = 1.0, -0.4
			catAt(ctx.home + ctx.fwd * 1.0 - ctx.right * 0.4 + up * (3.4 + BODY_H))
			P.sc = 0.01
			P.rate = 60
		elseif t < 11.8 then
			-- ¡agujero blanco! renace en un estallido de luz y baja flotando, majestuoso
			local u = t - 10.5
			toyScale = 0
			S.pull = 1
			dark = -0.25 * math.exp(-u * 2.5)
			P.sc = math.max(0.01, 1 + spring(u, -1, 9, 3.6))
			local k = ease(math.min(1, u / 1.1))
			catAt(ctx.home + ctx.fwd * 1.0 - ctx.right * 0.4 + up * (3.4 - 1.4 * k + BODY_H))
			P.yaw = S.camYaw
			P.spin = (1 - ease(math.min(1, u / 0.8))) * -math.pi * 2
			R(P, "Head", 0.25 * (1 - k) + 0.1, 0, 0)
			R(P, "Tail", -0.9, 0.5 * math.sin(t * 4))
			R(P, "LegsF", 0.3 * (1 - k))
			P.rate = 30
		elseif t < 12.8 then
			-- posa mirándote; su juguete vuelve y le da vueltas
			local u = t - 11.8
			toyScale = ease(math.min(1, u * 3))
			if u < 0.05 then
				S.toyPos = chest() + up * 2
				S.toyVel = Vector3.zero
			end
			local ang = u * 3
			toyTarget = chest() + (ctx.right * math.cos(ang) + camDir() * math.sin(ang) * 0.6) * 1.8 + up * 0.5
			toyStiff = 40
			trailLife = 0.8
			P.yaw = S.camYaw
			P.f = 1.0
			P.side = -0.4
			R(P, "Head", 0.12, 0, 0.18 * math.sin(u * 3))
			R(P, "Tail", -0.8, 0.4 * math.sin(t * 4))
			dark = 0.1
		else
			-- se despide: él y su juguete se funden en una singularidad diminuta
			local k = math.clamp((t - 12.8) / 0.8, 0, 1)
			P.f = 1.0
			P.side = -0.4
			P.yaw = S.camYaw
			P.sc = math.max(0.01, 1 - ease(k))
			P.spin = k * k * 10
			toyScale = 1 - k
			toyTarget = chest()
			toyStiff = 80
			dark = 0.1 + 0.3 * k
			P.rate = 30
		end

		S.toyTrail.Lifetime = trailLife
		S.stepToy(toyTarget, dt, toyStiff)
		S.drawToy(toyScale, dt)
		S.drawBig(dt)
		S.drawDebris(dt)
		S.dark += (dark - S.dark) * math.min(1, dt * 4)
		if S.cc then
			local d = S.dark
			S.cc.Brightness = -0.22 * math.max(0, d) + 0.25 * math.max(0, -d)
			S.cc.Saturation = 0.15 * math.max(0, d)
			S.cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(200, 180, 255), math.clamp(d, 0, 1))
		end
		S.light.Brightness = 0.4 + 0.6 * math.max(0, S.dark)
	end,
	events = {
		{ 0.05, function(ctx)
			spiralIn(ctx, 45, 14, 1.6)
			ctx.state.ripple(ctx.state.bigPos, 14, Color3.fromRGB(200, 170, 255))
			if ctx.isOwner then
				ctx.H.shake(0.6, 0.6)
			end
		end },
		{ 0.6, function(ctx) ctx.state.ripple(ctx.state.bigPos, 12) end },
		{ 2.15, function(ctx)
			ctx.H.burst(ctx.state.toyPos, ColorSequence.new(Color3.fromRGB(255, 170, 240), Color3.fromRGB(130, 90, 255)), 30, 6, 0.35)
			ctx.state.ripple(ctx.state.toyPos, 5)
		end },
		{ 3.12, function(ctx)
			ctx.state.kick(ctx.right * 4.5 + ctx.fwd * 0.6 + Vector3.new(0, 1, 0))
			ctx.state.ripple(ctx.state.toyPos, 5)
		end },
		{ 3.92, function(ctx)
			ctx.state.kick(Vector3.new(0, 4, 0) - ctx.right * 1.5)
			ctx.state.ripple(ctx.state.toyPos, 5)
		end },
		{ 6.3, function(ctx)
			spiralIn(ctx, 40, 12, 1.6)
			ctx.state.ripple(ctx.bonePos("Body"), 10, Color3.fromRGB(170, 140, 255))
		end },
		{ 6.9, function(ctx) ctx.state.ripple(ctx.bonePos("Body"), 9) end },
		{ 7.5, function(ctx) ctx.state.ripple(ctx.bonePos("Body"), 9) end },
		{ 9.15, function(ctx)
			ctx.state.ripple(ctx.state.bigPos, 16, Color3.fromRGB(220, 190, 255))
			if ctx.isOwner then
				ctx.H.shake(1.2, 0.9)
			end
		end },
		{ 9.95, function(ctx)
			local c = ctx.state.bigPos
			ctx.H.ball(c, Color3.fromRGB(20, 0, 40), 4, 0.1, 0.2)
			ctx.H.ring(c, Color3.fromRGB(210, 170, 255), 2, 18, 0.5)
		end },
		{ 10.5, function(ctx)
			local c = ctx.home + ctx.fwd * 1.0 - ctx.right * 0.4 + Vector3.new(0, 5.1, 0)
			ctx.H.screenFlash(0.25, Color3.new(1, 1, 1))
			ctx.H.ball(c, Color3.new(1, 1, 1), 1, 14, 0.5)
			ctx.H.ring(c, Color3.fromRGB(255, 200, 245), 1, 26, 0.8)
			ctx.H.ring(c, Color3.fromRGB(170, 200, 255), 1, 18, 1.0)
			ctx.H.burst(c, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(255, 170, 240)), 120, 30, 0.7)
			ctx.state.ripple(c, 18, Color3.new(1, 1, 1))
			if ctx.H.galaxyDisc then
				ctx.H.galaxyDisc(function() return ctx.bonePos("Body") + Vector3.new(0, 2.2, 0) end, 2.4)
			end
			if ctx.isOwner then
				ctx.H.shake(2, 0.6)
			end
		end },
		{ 12.85, function(ctx)
			local c = ctx.bonePos("Body")
			ctx.state.ripple(c, 8)
			ctx.H.ring(c, Color3.fromRGB(180, 140, 255), 5, 0.3, 0.6)
		end },
	},
}



-- ===================================================================
-- 2ª y 3ª ESPECIE DE CADA RAREZA: coreografías propias (antes copiaban la de su rareza).
-- Funcionan con cualquier cuerpo: patas, alas, aletas u orejas, si las tiene.
-- ===================================================================
local LEG_A = { "LegFL", "LegBR", "LegF", "LegL", "LegsF", "Legs" }
local LEG_B = { "LegFR", "LegBL", "LegB", "LegR", "LegsB" }
local FRONT = { "LegFL", "LegFR", "LegF", "LegsF" }
local function legsAll(P: any, ctx: any, phase: number, amp: number)
	local s = math.sin(phase) * amp
	for _, n in LEG_A do
		if ctx.bones[n] then R(P, n, s) end
	end
	for _, n in LEG_B do
		if ctx.bones[n] then R(P, n, -s) end
	end
end
local function frontUp(P: any, ctx: any, a: number)
	for _, n in FRONT do
		if ctx.bones[n] then R(P, n, a) end
	end
end
local function flapAll(P: any, ctx: any, up: number)
	wings(P, ctx, "WingL", "WingR", up)
	wings(P, ctx, "FinL", "FinR", up * 0.8)
	wings(P, ctx, "EarL", "EarR", up * 0.35)
end
local function wagTail(P: any, ctx: any, t: number, amp: number, up: number?)
	if ctx.bones.Tail then
		R(P, "Tail", up or 0.2, math.sin(t * 14) * amp)
	end
end
local function sparkle(ctx: any, pos: Vector3, color: Color3, n: number, speed: number?)
	ctx.H.burst(pos, ColorSequence.new(color, WHITE), n, speed or 7, 0.5)
end

local STYLES: { [string]: any } = {}

-- Se para en dos patas como un ciervo, patalea en el aire y pisa fuerte con destellos
STYLES.prance = {
	total = 6.4,
	pose = function(t, P, ctx)
		if t < 1.8 then
			local tt = t - 0.6
			P.f = math.sin(tt * 2.6) * 1.2
			P.side = (1 - math.cos(tt * 2.6)) * 0.9
			P.yaw = math.sin(tt * 2.6) * 0.5
			legsAll(P, ctx, tt * 13, 0.45)
			P.h = math.abs(math.sin(tt * 13)) * 0.25
			R(P, "Head", 0.15)
			wagTail(P, ctx, t, 0.3)
		elseif t < 3.0 then
			local k = ease(ph(t, 1.8, 2.2))
			P.pitch = 0.65 * k
			P.h = 0.7 * k
			frontUp(P, ctx, -0.8 * k + math.sin(t * 14) * 0.35 * k)
			flapAll(P, ctx, 0.9 * k)
			R(P, "Head", 0.35 * k)
		elseif t < 3.4 then
			local k = ease(ph(t, 3.0, 3.15))
			P.pitch = 0.65 * (1 - k)
			P.h = 0.7 * (1 - k)
			P.rate = 30
		else
			local tt = t - 3.4
			P.h = math.abs(math.sin(tt * 5)) * 0.5
			R(P, "Head", 0.2 + math.sin(tt * 10) * 0.15, math.sin(tt * 2.5) * 0.4)
			wagTail(P, ctx, t, 0.5)
			flapAll(P, ctx, math.abs(math.sin(tt * 5)) * 0.5)
		end
	end,
	events = function(col)
		return {
			{ 0.6, function(ctx) landFx(ctx, 7, 0.3) end },
			{ 3.12, function(ctx)
				landFx(ctx, 12, 0.6)
				ctx.H.ring(ctx.feet(), col, 2, 16, 0.7)
				sparkle(ctx, ctx.bonePos("Head") + Vector3.new(0, 1, 0), col, 26, 9)
			end },
			{ 4.2, function(ctx) sparkle(ctx, ctx.bonePos("Head") + Vector3.new(0, 1.2, 0), col, 12) end },
		}
	end,
}

-- Se agacha, salta y da una voltereta hacia atrás; cae y presume moviendo la cola
STYLES.flip = {
	total = 6.0,
	pose = function(t, P, ctx)
		if t < 1.5 then
			local k = ease(ph(t, 0.6, 1.5))
			P.drop = 0.3 * k
			P.pitch = -0.12 * k
			P.roll = math.sin(t * 24) * 0.04 * k
			wagTail(P, ctx, t, 0.5 * k)
		elseif t < 2.6 then
			local k = ph(t, 1.5, 2.6)
			P.h = arc(k) * 5
			P.pitch = math.pi * 2 * ease(k)
			frontUp(P, ctx, -0.7 * arc(k))
			flapAll(P, ctx, arc(k) * 1.0)
			P.rate = 50
		elseif t < 3.2 then
			P.drop = spring(t - 2.6, 0.3, 16, 7)
		else
			local k = ph(t, 3.2, 4.1)
			P.h = arc(k) * 2.4
			P.spin = math.pi * 2 * ease(k)
			flapAll(P, ctx, arc(k) * 0.8)
			if t > 4.1 then
				R(P, "Head", 0.2, math.sin(t * 3) * 0.3)
				wagTail(P, ctx, t, 0.6)
			end
		end
	end,
	events = function(col)
		return {
			{ 0.6, function(ctx) landFx(ctx, 7, 0.3) end },
			{ 1.5, function(ctx) ctx.H.ring(ctx.feet(), col, 1, 8, 0.4) end },
			{ 2.0, function(ctx) sparkle(ctx, ctx.bonePos("Body"), col, 18, 6) end },
			{ 2.6, function(ctx) landFx(ctx, 11, 0.6) end },
			{ 4.1, function(ctx) landFx(ctx, 7, 0.2) end },
		}
	end,
}

-- Saltitos y luego gira como bailarina dentro de un remolino de chispas
STYLES.twirl = {
	total = 6.2,
	pose = function(t, P, ctx)
		if t < 2.0 then
			local tt = t - 0.6
			P.h = math.abs(math.sin(tt * 6.5)) * 1.1
			R(P, "Head", 0.1, math.sin(tt * 3.2) * 0.35)
			flapAll(P, ctx, math.abs(math.sin(tt * 6.5)) * 0.6)
			wagTail(P, ctx, t, 0.4)
		elseif t < 4.0 then
			local k = ph(t, 2.0, 4.0)
			P.h = arc(k) * 1.6
			P.spin = math.pi * 2 * 3 * ease(k)
			P.roll = 0.12 * arc(k)
			frontUp(P, ctx, -0.5 * arc(k))
			flapAll(P, ctx, 0.8 * arc(k))
			R(P, "Head", 0.25 * arc(k))
		else
			local k = ease(ph(t, 4.0, 4.4)) * (1 - ease(ph(t, 4.9, 5.2)))
			P.pitch = -0.3 * k
			R(P, "Head", -0.3 * k)
			frontUp(P, ctx, -0.4 * k)
			wagTail(P, ctx, t, 0.3)
		end
	end,
	events = function(col)
		return {
			{ 0.6, function(ctx) landFx(ctx, 6, 0.2) end },
			{ 2.0, function(ctx) orbiters(ctx, 8, 2.6, col, 0.45, 2.0) end },
			{ 3.0, function(ctx) sparkle(ctx, ctx.bonePos("Body"), col, 20, 8) end },
			{ 4.0, function(ctx)
				ctx.H.ring(ctx.feet(), col, 2, 14, 0.6)
				sparkle(ctx, ctx.bonePos("Body") + Vector3.new(0, 1, 0), col, 24, 10)
			end },
		}
	end,
}

-- Carreras en zigzag, derrape con polvo y se sacude
STYLES.zigzag = {
	total = 6.2,
	pose = function(t, P, ctx)
		if t < 3.2 then
			local tt = t - 0.6
			local seg = math.floor(tt / 0.65)
			local k = (tt % 0.65) / 0.65
			local from = if seg % 2 == 0 then -2.5 else 2.5
			P.side = from + (-2 * from) * ease(k)
			P.f = math.sin(tt * 1.4) * 1.4
			P.yaw = if seg % 2 == 0 then 0.9 else -0.9
			P.roll = if seg % 2 == 0 then -0.2 else 0.2
			legsAll(P, ctx, tt * 20, 0.7)
			flapAll(P, ctx, math.sin(tt * 20) * 0.5)
			P.h = math.abs(math.sin(tt * 20)) * 0.3
			R(P, "Tail", -0.3, 0)
		elseif t < 3.8 then
			local k = ph(t, 3.2, 3.8)
			P.side = 2.5 * (1 - ease(k))
			P.yaw = -0.9 * (1 - k)
			P.roll = 0.25 * (1 - k)
			P.pitch = -0.15 * (1 - k)
		else
			local k = 1 - ease(ph(t, 3.9, 4.8))
			P.roll = math.sin(t * 38) * 0.18 * k
			R(P, "Head", 0, math.sin(t * 38) * 0.3 * k)
			flapAll(P, ctx, math.sin(t * 38) * 0.4 * k)
			if t > 4.8 then
				R(P, "Head", 0.2, math.sin(t * 2) * 0.3)
				wagTail(P, ctx, t, 0.5)
			end
		end
	end,
	events = function(col)
		local ev = { { 0.6, function(ctx) landFx(ctx, 6, 0.2) end } }
		for i = 0, 3 do
			table.insert(ev, { 0.9 + i * 0.65, function(ctx) ctx.H.burst(ctx.feet(), ColorSequence.new(DUST), 8, 5, 0.6) end })
		end
		table.insert(ev, { 3.3, function(ctx)
			ctx.H.burst(ctx.feet(), ColorSequence.new(DUST), 25, 9, 0.9)
			sparkle(ctx, ctx.bonePos("Body"), col, 10)
		end })
		table.insert(ev, { 4.0, function(ctx) sparkle(ctx, ctx.bonePos("Body"), Color3.fromRGB(160, 220, 255), 30, 9) end })
		return ev
	end,
}

-- Sale con sueño: bosteza, se estira, se queda dormido y despierta de un brinco
STYLES.sleepy = {
	total = 6.6,
	pose = function(t, P, ctx)
		if t < 1.6 then
			local k = arc(ph(t, 0.6, 1.6))
			R(P, "Head", 0.5 * k, 0, math.sin(t * 3) * 0.1 * k)
			P.pitch = 0.1 * k
			flapAll(P, ctx, 0.4 * k)
		elseif t < 2.4 then
			local k = arc(ph(t, 1.6, 2.4))
			P.pitch = -0.25 * k
			frontUp(P, ctx, -0.9 * k)
			R(P, "Tail", 0.6 * k)
		elseif t < 4.4 then
			local k = ease(ph(t, 2.4, 2.8))
			P.drop = 0.35 * k
			P.h = -0.2 * k
			R(P, "Head", -0.3 * k)
			P.sc = 1 + math.sin(t * 3) * 0.03 * k
			flapAll(P, ctx, -0.2 * k)
		elseif t < 5.0 then
			local k = ph(t, 4.4, 5.0)
			P.h = arc(k) * 2.6
			frontUp(P, ctx, -0.6 * arc(k))
			flapAll(P, ctx, 1.0 * arc(k))
			R(P, "Head", 0.3 * arc(k))
			P.rate = 40
		else
			R(P, "Head", 0.1, math.sin(t * 6) * 0.25)
			wagTail(P, ctx, t, 0.4)
		end
	end,
	events = function(col)
		local function zzz(ctx)
			local p = ctx.bonePos("Head") + Vector3.new(0, 1.2, 0)
			ctx.H.burst(p, ColorSequence.new(Color3.fromRGB(200, 220, 255)), 4, 2, 0.5)
		end
		return {
			{ 0.6, function(ctx) landFx(ctx, 6, 0.2) end },
			{ 2.9, zzz }, { 3.4, zzz }, { 3.9, zzz },
			{ 4.4, function(ctx)
				ctx.H.ring(ctx.feet(), col, 1, 10, 0.5)
				sparkle(ctx, ctx.bonePos("Head") + Vector3.new(0, 1.5, 0), col, 16, 8)
			end },
			{ 5.0, function(ctx) landFx(ctx, 8, 0.3) end },
		}
	end,
}

-- Flota y nada en círculos por el aire (aletas o alas), y baja planeando
STYLES.floaty = {
	total = 6.6,
	pose = function(t, P, ctx)
		local up = ease(ph(t, 0.6, 1.4)) * (1 - ease(ph(t, 4.4, 5.2)))
		local a = (t - 0.6) * 1.9
		P.h = 2.6 * up + math.sin(t * 2.4) * 0.3 * up
		P.f = math.sin(a) * 2.2 * up
		P.side = (1 - math.cos(a)) * 1.6 * up
		P.yaw = math.cos(a) * 0.9 * up
		P.roll = -0.22 * up
		P.pitch = math.sin(t * 2.4) * 0.12 * up
		flapAll(P, ctx, math.sin(t * 7) * 0.7 * up + 0.1)
		legsAll(P, ctx, t * 6, 0.3 * up)
		R(P, "Tail", 0, math.sin(t * 5) * 0.5)
		R(P, "Head", 0.1, math.sin(t * 1.5) * 0.2)
	end,
	events = function(col)
		local ev = { { 0.6, function(ctx) landFx(ctx, 6, 0.2) end } }
		for i = 0, 6 do
			table.insert(ev, { 1.2 + i * 0.45, function(ctx)
				ctx.H.burst(ctx.bonePos("Body"), ColorSequence.new(col, WHITE), 5, 2, 0.45)
			end })
		end
		table.insert(ev, { 5.2, function(ctx)
			ctx.H.ring(ctx.feet(), col, 2, 12, 0.6)
			sparkle(ctx, ctx.bonePos("Body"), col, 14)
		end })
		return ev
	end,
}

-- Huele el suelo avanzando, estornuda y se sienta feliz
STYLES.sniff = {
	total = 6.0,
	pose = function(t, P, ctx)
		if t < 2.8 then
			local tt = t - 0.6
			P.f = 1.8 * ease(tt / 2.2)
			P.pitch = -0.12
			R(P, "Head", -0.4 + math.sin(t * 16) * 0.06, math.sin(t * 2.2) * 0.35)
			legsAll(P, ctx, tt * 7, 0.3)
			wagTail(P, ctx, t, 0.25)
		elseif t < 3.4 then
			local k = ease(ph(t, 2.8, 3.3))
			P.f = 1.8
			R(P, "Head", 0.45 * k)
			P.pitch = 0.12 * k
		elseif t < 3.8 then
			P.f = 1.8 - 0.4 * arc(ph(t, 3.4, 3.8))
			R(P, "Head", -0.5)
			P.pitch = -0.2
			P.rate = 50
		else
			local k = ease(ph(t, 3.8, 4.2))
			P.f = 1.6
			P.pitch = 0.25 * k
			R(P, "Head", 0.15, math.sin(t * 2) * 0.3, math.sin(t * 2) * 0.15)
			wagTail(P, ctx, t, 0.6)
			flapAll(P, ctx, math.sin(t * 8) * 0.25)
		end
	end,
	events = function(col)
		return {
			{ 0.6, function(ctx) landFx(ctx, 6, 0.2) end },
			{ 1.2, function(ctx) ctx.H.burst(ctx.mouth(), ColorSequence.new(DUST), 5, 3, 0.4) end },
			{ 2.0, function(ctx) ctx.H.burst(ctx.mouth(), ColorSequence.new(DUST), 5, 3, 0.4) end },
			{ 3.42, function(ctx)
				ctx.H.burst(ctx.mouth(), ColorSequence.new(WHITE, col), 30, 12, 0.6)
				ctx.H.ring(ctx.mouth(), col, 1, 8, 0.5)
			end },
			{ 4.2, function(ctx) sparkle(ctx, ctx.bonePos("Head") + Vector3.new(0, 1.4, 0), col, 10) end },
		}
	end,
}

-- Pisotones pesados de lado a lado y un barrito/rugido final
STYLES.stomp = {
	total = 6.6,
	pose = function(t, P, ctx)
		if t < 3.4 then
			local tt = t - 0.6
			local k = (tt % 0.7) / 0.7
			local side = if math.floor(tt / 0.7) % 2 == 0 then 1 else -1
			P.roll = 0.16 * side * arc(k)
			P.h = 0.35 * arc(k)
			for _, n in (if side > 0 then { "LegFL", "LegBL", "LegF", "LegsF", "LegL" } else { "LegFR", "LegBR", "LegB", "LegsB", "LegR" }) do
				if ctx.bones[n] then R(P, n, -0.5 * arc(k)) end
			end
			R(P, "Head", 0.05, 0.2 * side * arc(k))
			P.rate = 20
		elseif t < 4.6 then
			local k = ease(ph(t, 3.4, 3.8))
			P.pitch = 0.4 * k
			P.h = 0.5 * k
			frontUp(P, ctx, -0.7 * k)
			R(P, "Head", 0.5 * k)
			R(P, "Tail", 0.4 * k, math.sin(t * 20) * 0.2 * k)
			P.sc = 1 + math.sin(t * 40) * 0.012 * k
		else
			local k = 1 - ease(ph(t, 4.6, 4.8))
			P.pitch = 0.4 * k
			P.h = 0.5 * k
			R(P, "Head", 0.1, math.sin(t * 1.5) * 0.2)
		end
	end,
	events = function(col)
		local ev = { { 0.6, function(ctx) landFx(ctx, 8, 0.4) end } }
		for i = 1, 4 do
			table.insert(ev, { 0.6 + i * 0.7 - 0.05, function(ctx)
				ctx.H.ring(ctx.feet(), col:Lerp(DUST, 0.4), 2, 10 + i * 2, 0.5)
				ctx.H.burst(ctx.feet(), ColorSequence.new(DUST), 10, 6, 0.8)
				if ctx.isOwner then ctx.H.shake(0.5, 0.25) end
			end })
		end
		table.insert(ev, { 3.9, function(ctx)
			wave(ctx, ctx.mouth(), ctx.fwd + Vector3.new(0, 0.4, 0), col, 0, 12)
			wave(ctx, ctx.mouth(), ctx.fwd + Vector3.new(0, 0.4, 0), col, 0.2, 16)
		end })
		table.insert(ev, { 4.75, function(ctx) landFx(ctx, 12, 0.7) end })
		return ev
	end,
}

local function makeGeneric(style: string, span: number, color: Color3)
	local S = STYLES[style]
	return {
		span = span,
		total = S.total,
		turn = 0.55,
		pose = function(t, P, ctx)
			if emerge(t, P, ctx) then
				return
			end
			if dissolve(t, S.total - 1, P) then
				return
			end
			S.pose(t, P, ctx)
		end,
		events = S.events(color),
	}
end

-- especie -> estilo (dentro de una misma rareza nunca se repite)
local SPECIES_STYLE: { [string]: { any } } = {
	Common_2 = { "twirl", 3.6, Color3.fromRGB(255, 220, 160) },
	Common_3 = { "zigzag", 3.6, Color3.fromRGB(255, 190, 120) },
	Uncommon_2 = { "floaty", 4.0, Color3.fromRGB(150, 235, 255) },
	Uncommon_3 = { "sleepy", 4.0, Color3.fromRGB(200, 230, 160) },
	Rare_2 = { "sniff", 4.4, Color3.fromRGB(150, 130, 230) },
	Rare_3 = { "flip", 4.4, Color3.fromRGB(255, 255, 255) },
	Epic_2 = { "zigzag", 5.4, Color3.fromRGB(255, 150, 80) },
	Epic_3 = { "twirl", 5.4, Color3.fromRGB(170, 110, 255) },
	Legendary_2 = { "prance", 6.2, Color3.fromRGB(150, 230, 255) },
	Legendary_3 = { "flip", 6.2, Color3.fromRGB(255, 220, 120) },
	Mythic_2 = { "floaty", 8.0, Color3.fromRGB(120, 230, 255) },
	Mythic_3 = { "twirl", 7.0, Color3.fromRGB(190, 150, 255) },
	Celestial_2 = { "floaty", 6.5, Color3.fromRGB(140, 200, 255) },
	Celestial_3 = { "zigzag", 6.0, Color3.fromRGB(255, 160, 110) },
	Cosmic_2 = { "twirl", 6.0, Color3.fromRGB(255, 160, 220) },
	Cosmic_3 = { "prance", 6.0, Color3.fromRGB(120, 255, 210) },
	Singular_2 = { "flip", 4.3, Color3.fromRGB(170, 110, 255) },
	Singular_3 = { "sniff", 4.3, Color3.fromRGB(200, 150, 255) },
	Divine_2 = { "floaty", 7.0, Color3.fromRGB(255, 240, 190) },
	Primordial_2 = { "stomp", 7.5, Color3.fromRGB(210, 150, 255) },
	-- base de Divina y Primordial (antes no tenían coreografía propia)
	Divine = { "twirl", 7.0, Color3.fromRGB(255, 230, 150) },
	Primordial = { "sleepy", 7.5, Color3.fromRGB(230, 170, 255) },
	-- evento de Navidad
	Xmas_1 = { "zigzag", 5.0, Color3.fromRGB(150, 220, 255) },
	Xmas_2 = { "prance", 5.5, Color3.fromRGB(255, 110, 110) },
	Xmas_3 = { "sleepy", 6.0, Color3.fromRGB(170, 255, 220) },
}
for key, s in SPECIES_STYLE do
	defs[key] = makeGeneric(s[1], s[2], s[3])
end


function Choreo.has(id: string, rig: string?): boolean
	return defs[id] ~= nil and (rigsFolder:FindFirstChild(rig or id) ~= nil or rigsFolder:FindFirstChild(id) ~= nil)
end

function Choreo.run(H: any, rarity: any, pet: BasePart, start: Vector3, isOwner: boolean, billboard: BillboardGui, delay: number)
	local def = defs[rarity.choreo or rarity.id]
	local template = (rigsFolder:FindFirstChild(rarity.rig or rarity.id) or rigsFolder:FindFirstChild(rarity.id)) :: Model
	local rig = template:Clone()
	local span = (template:GetAttribute("Span") :: number?) or (template:GetAttribute("Height") :: number?) or 3
	local K = def.span / span
	local bones = {}
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest") :: CFrame
			bones[p.Name] = {
				part = p,
				rest = rest,
				joint = p:GetAttribute("Joint") :: Vector3,
				size = p:GetAttribute("RestSize") :: Vector3,
				side = if rest.Position.X >= 0 then 1 else -1,
				follow = p:GetAttribute("Follow") :: string?,
				hidden = p:GetAttribute("Hidden") == true,
			}
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.Transparency = 1
		end
	end
	rig.Parent = workspace

	pet.Transparency = 1
	pet.Size = Vector3.one * 0.2
	billboard.StudsOffset = Vector3.new(0, def.span * 0.5 + 1.5, 0)

	local camPos = H.camera.CFrame.Position
	local toCam = Vector3.new(camPos.X - start.X, 0, camPos.Z - start.Z)
	toCam = if toCam.Magnitude > 0.1 then toCam.Unit else Vector3.new(0, 0, 1)
	local turn = def.turn or 0.6
	local fwd = Vector3.new(toCam.X * math.cos(turn) - toCam.Z * math.sin(turn), 0, toCam.X * math.sin(turn) + toCam.Z * math.cos(turn))
	local facing = CFrame.lookAt(Vector3.zero, fwd).Rotation
	local groundY = H.groundBelow(start)
	local home = Vector3.new(start.X, groundY, start.Z)

	local ctx: any = {
		H = H,
		rarity = rarity,
		colors = H.rarityColors(rarity),
		fwd = fwd,
		right = facing.RightVector,
		toCam = toCam,
		home = home,
		groundY = groundY,
		lift = math.max(0, start.Y - groundY),
		bones = bones,
		pet = pet,
		rig = rig,
		isOwner = isOwner,
		K = K,
		state = {},
	}
	ctx.feet = function(): Vector3
		local p = pet.Position
		return Vector3.new(p.X, groundY + 0.3, p.Z)
	end
	ctx.bonePos = function(name: string): Vector3
		local b = bones[name]
		return if b then b.part.Position else pet.Position
	end
	ctx.mouth = function(): Vector3
		local b = bones.Head
		if not b then
			return pet.Position
		end
		return b.part.Position + fwd * b.part.Size.Z * 0.45
	end
	if def.setup then
		def.setup(ctx)
	end

	local function getPos(): Vector3
		return pet.Position
	end

	local cur: { [string]: number } = {}
	local fired: { [any]: boolean } = {}
	local started = false
	local t = -delay
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function(dt)
		-- Solo para probar: Workspace.ChoreoSpeed = 0.2 pone las coreografías en cámara lenta
		local speed = workspace:GetAttribute("ChoreoSpeed")
		if typeof(speed) == "number" and speed > 0 then
			dt *= speed
		end
		t += dt
		if t < 0 then
			return
		end
		if not started then
			started = true
			for _, b in bones do
				b.part.Transparency = if b.hidden then 1 else (b.part:GetAttribute("Alpha") or 0)
			end
			if isOwner and (def.camera or rarity.tier >= 4) then
				local sp = workspace:GetAttribute("ChoreoSpeed")
				local factor = if typeof(sp) == "number" and sp > 0 then sp else 1
				H.cinematic(getPos, (def.total - 1.1) / factor, rarity.tier, toCam)
			end
		end

		local P = newPose()
		def.pose(t, P, ctx, dt)

		-- Mezcla suave hacia la pose nueva
		local a = 1 - math.exp(-dt * P.rate)
		local function sm(key: string, target: number): number
			local c = cur[key]
			if c == nil then
				c = target
			else
				c += (target - c) * a
			end
			cur[key] = c
			return c
		end
		local h = sm("h", P.h)
		local f = sm("f", P.f)
		local sd = sm("side", P.side)
		local yaw = sm("yaw", P.yaw)
		local pitch = sm("pitch", P.pitch)
		local roll = sm("roll", P.roll)
		local drop = sm("drop", P.drop)
		local sc = sm("sc", P.sc)
		local s = K * sc

		local base = CFrame.new(home + fwd * f + ctx.right * sd + Vector3.new(0, h, 0)) * facing
		local bc = bones.Body.joint * s
		local bodyCF = base * CFrame.new(bc) * CFrame.Angles(pitch, yaw + P.spin, roll + P.spinRoll) * CFrame.new(-bc)
		local xf: { [string]: CFrame } = {}
		local xs: { [string]: number } = {}
		for name, b in bones do
			if b.follow then
				continue
			end
			local r = P.rot[name]
			local rp = sm(name .. "p", if r then r[1] else 0)
			local ry = if name == "Ring" and r then r[2] else sm(name .. "y", if r then r[2] else 0)
			local rr = sm(name .. "r", if r then r[3] else 0)
			local o = P.off[name] or Vector3.zero
			local off = Vector3.new(sm(name .. "ox", o.X), sm(name .. "oy", o.Y), sm(name .. "oz", o.Z))
			local bs = sm(name .. "s", P.scl[name] or 1)
			local isFoot = def.feet and table.find(def.feet, name) ~= nil
			local lower = if isFoot then CFrame.new() else CFrame.new(0, -drop * s, 0)
			local j = b.joint * s
			local m = bodyCF * lower * CFrame.new(off * s) * CFrame.new(j) * CFrame.Angles(rp, ry, rr) * CFrame.new(-j)
			xf[name] = m
			xs[name] = math.max(bs, 0.01)
			b.part.Size = b.size * s * xs[name]
			b.part.CFrame = m * CFrame.new(b.rest.Position * s) * b.rest.Rotation
		end
		for _, b in bones do
			if b.follow then
				local m = xf[b.follow] or bodyCF
				b.part.Size = b.size * s * (xs[b.follow] or 1)
				b.part.CFrame = m * CFrame.new(b.rest.Position * s) * b.rest.Rotation
			end
		end
		pet.CFrame = bones.Body.part.CFrame

		for i, ev in def.events or {} do
			if not fired[i] and t >= ev[1] then
				fired[i] = true
				ev[2](ctx)
			end
		end
		if not fired.exit and t >= def.total - 1 then
			fired.exit = true
			billboard.Enabled = false
			if not def.customExit then
				H.dissolveFx(rarity, getPos, 1.0)
			end
		end
		if t >= def.total then
			conn:Disconnect()
			local last = pet.Position
			if def.cleanup then
				def.cleanup(ctx)
			end
			rig:Destroy()
			pet:Destroy()
			if not def.customExit then
				H.ball(last, WHITE, 0.5, 6, 0.35)
				H.burst(last, ctx.colors, 30, 14, 0.7)
			end
			if isOwner then
				H.flyToInventory(rarity, last)
			end
		end
	end)
end

return Choreo
