-- Construye las armas en estilo cúbico (como las mascotas). Cada nivel suma piezas, brillo y tamaño,
-- así se nota a simple vista que la siguiente es más fuerte.
-- Espacio del mango: el cañón apunta a -Z, arriba es +Y y la mano está en el origen.
local B = {}
local C = Color3.fromRGB
B.TIERS = {
	scrap = { t = 1, main = C(140, 128, 118), dark = C(84, 74, 72), acc = C(205, 115, 60) },
	lunar = { t = 2, main = C(236, 238, 248), dark = C(150, 160, 195), acc = C(110, 190, 255) },
	nebula = { t = 3, main = C(175, 115, 235), dark = C(95, 62, 150), acc = C(255, 120, 220) },
	comet = { t = 4, main = C(255, 150, 60), dark = C(175, 82, 30), acc = C(255, 232, 90) },
	aurora = { t = 5, main = C(90, 222, 192), dark = C(36, 122, 122), acc = C(160, 255, 120) },
	nova = { t = 6, main = C(255, 210, 70), dark = C(205, 130, 30), acc = C(255, 255, 210) },
	pulsar = { t = 7, main = C(72, 150, 255), dark = C(30, 60, 150), acc = C(120, 255, 255) },
	galaxy = { t = 8, main = C(96, 64, 190), dark = C(40, 25, 92), acc = C(255, 90, 220) },
	blackhole = { t = 9, main = C(40, 34, 58), dark = C(16, 12, 26), acc = C(195, 95, 255), gold = C(255, 200, 80) },
}
-- devuelve una lista de piezas { name, size, cf, color, material, shape?, transparency? } y la punta del cañón
function B.spec(id: string, k: number?)
	local d = B.TIERS[id]
	local t = d.t
	local s = (0.85 + 0.035 * (t - 1)) * (k or 1)
	local parts = {}
	local function add(name, size, cf, color, mat, extra)
		table.insert(parts, { name = name, size = size * s, cf = CFrame.new(cf.Position * s) * cf.Rotation, color = color, mat = mat or Enum.Material.SmoothPlastic, extra = extra })
	end
	local w = 0.46 + 0.03 * t
	local bh = 0.62 + 0.035 * t
	local bl = 1.5 + 0.09 * t
	local brl = 0.6 + 0.06 * t
	local zBack = 0.45
	local zFront = zBack - bl
	local by = 0.32
	local NEON = Enum.Material.Neon
	-- base
	add("Grip", Vector3.new(w * 0.78, 0.9, 0.44), CFrame.new(0, -0.22, 0.05) * CFrame.Angles(math.rad(-14), 0, 0), d.dark)
	add("Body", Vector3.new(w, bh, bl), CFrame.new(0, by, zBack - bl / 2), d.main)
	add("BodyTop", Vector3.new(w * 0.86, 0.12, bl * 0.8), CFrame.new(0, by + bh / 2 + 0.06, zBack - bl * 0.45), d.dark)
	add("Barrel", Vector3.new(w * 0.62, bh * 0.56, brl), CFrame.new(0, by + bh * 0.08, zFront - brl / 2), d.dark)
	add("Guard", Vector3.new(w * 0.3, 0.08, 0.42), CFrame.new(0, -0.1, -0.28), d.dark)
	add("GuardF", Vector3.new(w * 0.3, 0.3, 0.08), CFrame.new(0, -0.02, -0.46), d.dark)
	add("Sight", Vector3.new(w * 0.34, 0.16, 0.3), CFrame.new(0, by + bh / 2 + 0.2, zBack - 0.35), d.dark)
	local tipZ = zFront - brl
	if t == 1 then
		-- chatarra: parches y tornillos
		add("Patch", Vector3.new(w + 0.04, bh * 0.4, 0.35), CFrame.new(0, by + 0.05, zBack - bl * 0.55) * CFrame.Angles(0, 0, math.rad(6)), d.acc)
		add("Bolt", Vector3.new(w + 0.08, 0.1, 0.1), CFrame.new(0, by + bh * 0.3, zBack - 0.25), C(60, 60, 64))
		add("Bolt", Vector3.new(w + 0.08, 0.1, 0.1), CFrame.new(0, by - bh * 0.3, zFront + 0.25), C(60, 60, 64))
		add("Tape", Vector3.new(w * 0.82, 0.14, 0.46), CFrame.new(0, -0.35, 0.08) * CFrame.Angles(math.rad(-14), 0, 0), C(200, 190, 160))
	end
	if t >= 2 then
		add("Stripe", Vector3.new(w + 0.03, 0.09, bl * 0.75), CFrame.new(0, by - bh * 0.18, zBack - bl / 2), d.acc, NEON)
	end
	if t >= 3 then
		local cs = 0.26 + 0.02 * t
		add("Core", Vector3.new(cs, cs, cs), CFrame.new(0, by + bh / 2 + 0.12 + cs / 2, zBack - bl * 0.62), d.acc, NEON)
		if t >= 5 then
			add("CoreGlass", Vector3.new(cs + 0.14, cs + 0.14, cs + 0.14), CFrame.new(0, by + bh / 2 + 0.12 + cs / 2, zBack - bl * 0.62), C(220, 240, 255), Enum.Material.Glass, { Transparency = 0.6 })
		end
	end
	if t >= 4 then
		-- aleta de cola y dos alas cortas hacia abajo
		add("Fin", Vector3.new(0.08, 0.5, 0.5), CFrame.new(0, by + bh / 2 + 0.22, zBack - 0.12) * CFrame.Angles(math.rad(-25), 0, 0), d.acc, if t >= 6 then NEON else nil)
		for _, sx in { -1, 1 } do
			add("Wing", Vector3.new(0.34, 0.07, 0.42), CFrame.new(sx * (w / 2 + 0.14), by - bh * 0.15, zBack - 0.3) * CFrame.Angles(0, 0, sx * math.rad(-25)), d.acc, if t >= 6 then NEON else nil)
		end
	end
	if t >= 5 then
		local rs = w * 0.62 + 0.18
		add("MuzzleRingT", Vector3.new(rs, 0.09, 0.16), CFrame.new(0, by + bh * 0.08 + bh * 0.28 + 0.05, tipZ + 0.08), d.acc, NEON)
		add("MuzzleRingB", Vector3.new(rs, 0.09, 0.16), CFrame.new(0, by + bh * 0.08 - bh * 0.28 - 0.05, tipZ + 0.08), d.acc, NEON)
		add("MuzzleRingL", Vector3.new(0.09, bh * 0.56 + 0.2, 0.16), CFrame.new(-rs / 2, by + bh * 0.08, tipZ + 0.08), d.acc, NEON)
		add("MuzzleRingR", Vector3.new(0.09, bh * 0.56 + 0.2, 0.16), CFrame.new(rs / 2, by + bh * 0.08, tipZ + 0.08), d.acc, NEON)
	end
	if t >= 6 then
		add("Barrel2", Vector3.new(w * 0.4, bh * 0.3, brl * 0.8), CFrame.new(0, by - bh * 0.34, zFront - brl * 0.4), d.main)
		add("Pack", Vector3.new(w * 1.15, bh * 0.75, 0.42), CFrame.new(0, by + 0.04, zBack + 0.2), d.dark)
		add("PackGlow", Vector3.new(w * 1.18, 0.1, 0.44), CFrame.new(0, by + 0.04, zBack + 0.2), d.acc, NEON)
	end
	if t >= 7 then
		for k = 1, 3 do
			local z = zFront - brl * (0.2 + 0.25 * k)
			local r = w * 0.62 + 0.3
			local yy = by + bh * 0.08
			add("Ring", Vector3.new(r, 0.07, 0.07), CFrame.new(0, yy + r / 2 * 0.9, z), d.acc, NEON)
			add("Ring", Vector3.new(r, 0.07, 0.07), CFrame.new(0, yy - r / 2 * 0.9, z), d.acc, NEON)
			add("Ring", Vector3.new(0.07, r * 0.9, 0.07), CFrame.new(-r / 2, yy, z), d.acc, NEON)
			add("Ring", Vector3.new(0.07, r * 0.9, 0.07), CFrame.new(r / 2, yy, z), d.acc, NEON)
		end
	end
	if t >= 8 then
		add("Antenna", Vector3.new(0.08, 0.5, 0.08), CFrame.new(0, by + bh / 2 + 0.4, zBack - 0.05) * CFrame.Angles(math.rad(-20), 0, 0), d.dark)
		add("AntennaTip", Vector3.new(0.16, 0.16, 0.16), CFrame.new(0, by + bh / 2 + 0.66, zBack + 0.04), d.acc, NEON)
	end
	if t == 9 then
		-- agujero negro: esfera oscura en la boca con anillo dorado y bordes de oro
		add("Vortex", Vector3.new(0.75, 0.75, 0.75), CFrame.new(0, by + bh * 0.08, tipZ - 0.2), C(10, 6, 20), Enum.Material.SmoothPlastic, { Shape = Enum.PartType.Ball })
		add("VortexRing", Vector3.new(0.1, 1.15, 1.15), CFrame.new(0, by + bh * 0.08, tipZ - 0.2) * CFrame.Angles(0, math.rad(90), 0), d.acc, NEON, { Shape = Enum.PartType.Cylinder })
		add("GoldTop", Vector3.new(w + 0.06, 0.08, bl + 0.04), CFrame.new(0, by + bh / 2, zBack - bl / 2), d.gold)
		add("GoldBot", Vector3.new(w + 0.06, 0.08, bl + 0.04), CFrame.new(0, by - bh / 2, zBack - bl / 2), d.gold)
		tipZ -= 0.55
	end
	local tip = Vector3.new(0, by + bh * 0.08, tipZ) * s
	return parts, tip, d
end
-- efectos: luz y chispas desde el nivel 8 (el 9 con remolino)
function B.fx(id: string, core: BasePart?)
	local d = B.TIERS[id]
	if not core or d.t < 8 then return end
	local l = Instance.new("PointLight")
	l.Color = d.acc
	l.Range = 7
	l.Brightness = 1.2
	l.Parent = core
	local pe = Instance.new("ParticleEmitter")
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Rate = if d.t == 9 then 14 else 8
	pe.Lifetime = NumberRange.new(0.5, 0.9)
	pe.Speed = NumberRange.new(0.4, 1.2)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
	pe.LightEmission = 1
	pe.Color = ColorSequence.new(d.acc)
	pe.Parent = core
end
-- arma una lista de piezas bajo `parent` en el marco `root`
function B.build(id: string, root: CFrame, parent: Instance, anchored: boolean, k: number?): ({ BasePart }, Vector3)
	local spec, tip = B.spec(id, k)
	local out = {}
	local core: BasePart? = nil
	for _, p in spec do
		local part = Instance.new("Part")
		part.Name = "W_" .. p.name
		part.Size = p.size
		part.CFrame = root * p.cf
		part.Color = p.color
		part.Material = p.mat
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = anchored
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.CastShadow = false
		if p.extra then for k, v in p.extra do (part :: any)[k] = v end end
		part.Parent = parent
		if p.name == "Core" or (p.name == "Vortex") then core = part end
		table.insert(out, part)
	end
	B.fx(id, core)
	return out, tip
end
function B.length(id: string): number
	local _, tip = B.spec(id)
	local d = B.TIERS[id]
	local s = 0.85 + 0.035 * (d.t - 1)
	return 0.45 * s - tip.Z
end
return B
