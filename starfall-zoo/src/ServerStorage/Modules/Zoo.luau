--!strict
-- Corrales de los jugadores: un terreno cercado con césped alienígena, una casita-cúpula con
-- incubadoras para los huevos y mascotas que caminan libres (el movimiento lo hace ZooClient).
-- El corral crece por niveles y se decora más en cada uno.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local Economy = require(ReplicatedStorage.Shared.Economy)

local Zoo = {}

local LANDS = 8
local RING = 255 -- distancia del centro del mapa a cada corral (cerca de la base)
-- Zona de impacto propia detrás de cada corral: ahí caen los meteoritos del dueño, con su suerte
local ZONE_START, ZONE_DEPTH, ZONE_WIDTH = 92, 140, 170
Zoo.ZONE_DEPTH, Zoo.ZONE_WIDTH = ZONE_DEPTH, ZONE_WIDTH
Zoo.RING = RING
Zoo.LANDS = LANDS
Zoo.HOUSE_R = 10
local PET_HEIGHT = 4.4
local FLYERS = { Celestial = true, Cosmic = true, Singular = true }

local WOOD = Color3.fromRGB(120, 90, 160)
local FENCE_CAPS = { Color3.fromRGB(255, 120, 170), Color3.fromRGB(110, 210, 255), Color3.fromRGB(255, 210, 90), Color3.fromRGB(140, 230, 140) }
local GRASS = Color3.fromRGB(120, 215, 170)

type Land = {
	index: number,
	model: Model,
	center: Vector3, -- centro del corral, a nivel del césped
	toHub: Vector3,
	dome: number,
	incs: number,
	ground: BasePart,
	decor: Folder,
	fence: Folder,
	house: Folder,
	padsFolder: Folder,
	petsFolder: Folder,
	sign: TextLabel,
	sub: TextLabel,
	signPart: BasePart,
	owner: Player?,
	pads: { CFrame },
}
local lands: { Land } = {}
local byPlayer: { [Player]: Land } = {}

local terrainParams = RaycastParams.new()
terrainParams.FilterType = Enum.RaycastFilterType.Include
terrainParams.FilterDescendantsInstances = { workspace.Terrain, workspace:WaitForChild("Moon"):WaitForChild("Floor") }

function Zoo.groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -700, 0), terrainParams)
	return if hit then hit.Position.Y else 2
end

function Zoo.angle(i: number): number
	return (i - 1) / LANDS * math.pi * 2 + math.pi / LANDS
end

function Zoo.centerOf(i: number): Vector3
	local a = Zoo.angle(i)
	return Vector3.new(math.cos(a) * RING, 0, math.sin(a) * RING)
end

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function disc(pos: Vector3): CFrame
	return CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
end

local function cyl(parent: Instance, pos: Vector3, height: number, diameter: number, color: Color3, mat: Enum.Material?, collide: boolean?): Part
	local p = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter), CFrame = disc(pos), Color = color, Material = mat or Enum.Material.SmoothPlastic, CanCollide = collide == true })
	p.Parent = parent
	return p
end

local function block(parent: Instance, cf: CFrame, size: Vector3, color: Color3, mat: Enum.Material?, collide: boolean?): Part
	local p = part({ Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.SmoothPlastic, CanCollide = collide == true })
	p.Parent = parent
	return p
end

local function light(p: BasePart, color: Color3, range: number, brightness: number)
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range
	l.Brightness = brightness
	l.Parent = p
end

-- pseudoazar estable por corral (la decoración no cambia de sitio al recargar)
local function rand(seed: number): () -> number
	local r = Random.new(seed)
	return function()
		return r:NextNumber()
	end
end

-- ===== Valla de bloques de colores (con 4 entradas) =====
local function gateAngles(l: Land): { number }
	local a = math.atan2(l.toHub.Z, l.toHub.X)
	return { a, a + math.pi / 2, a + math.pi, a - math.pi / 2 }
end
Zoo.gateAngles = function(l: any): { number }
	return gateAngles(l)
end

local function nearGate(a: number, gates: { number }, half: number): boolean
	for _, g in gates do
		if math.abs(((a - g + math.pi) % (2 * math.pi)) - math.pi) < half then
			return true
		end
	end
	return false
end

local function buildFence(l: Land)
	local f = l.fence
	f:ClearAllChildren()
	local R = Economy.corralRadius(l.dome)
	local c = l.center
	local n = math.max(16, math.floor(2 * math.pi * R / 6))
	local gates = gateAngles(l)
	local half = 0.09 + 6 / R
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		if nearGate(a, gates, half) then
			continue
		end
		local p = c + Vector3.new(math.cos(a) * R, 0, math.sin(a) * R)
		block(f, CFrame.new(p + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, -a, 0), Vector3.new(0.9, 3.2, 0.9), WOOD)
		block(f, CFrame.new(p + Vector3.new(0, 3.45, 0)) * CFrame.Angles(0, -a, 0), Vector3.new(1.2, 0.5, 1.2), FENCE_CAPS[k % #FENCE_CAPS + 1])
		local a2 = (k + 1) / n * math.pi * 2
		if not nearGate(a2, gates, half) then
			local q = c + Vector3.new(math.cos(a2) * R, 0, math.sin(a2) * R)
			local mid = (p + q) / 2
			local len = (q - p).Magnitude
			for _, y in { 1.1, 2.4 } do
				block(f, CFrame.lookAt(mid + Vector3.new(0, y, 0), q + Vector3.new(0, y, 0)), Vector3.new(0.35, 0.45, math.max(0.5, len - 0.95)), Color3.fromRGB(235, 225, 255))
			end
		end
	end
	-- (sin arcos propios: la puerta es la de la cúpula)
	for gi, ga in {} do
		local dir = Vector3.new(math.cos(ga), 0, math.sin(ga))
		local gate = c + dir * R
		local side = dir:Cross(Vector3.yAxis)
		for _, s in { -1, 1 } do
			block(f, CFrame.new(gate + side * s * 5 + Vector3.new(0, 3.5, 0)), Vector3.new(1.4, 7, 1.4), WOOD)
			local cap = block(f, CFrame.new(gate + side * s * 5 + Vector3.new(0, 7.6, 0)), Vector3.new(1.8, 0.6, 1.8), FENCE_CAPS[gi], Enum.Material.Neon)
			cap.CanQuery = false
		end
		local top = block(f, CFrame.new(gate + Vector3.new(0, 7.4, 0)) * CFrame.fromMatrix(Vector3.zero, side, Vector3.yAxis).Rotation, Vector3.new(11.4, 1.2, 1.6), FENCE_CAPS[gi])
		top.Name = if gi == 1 then "GateTop" else "SideGateTop"
	end
end

-- ===== Plataforma central de incubadoras =====
local function buildHouse(l: Land)
	local h = l.house
	h:ClearAllChildren()
	local c = l.center
	cyl(h, c + Vector3.new(0, 0.35, 0), 0.7, Zoo.HOUSE_R * 2, Color3.fromRGB(245, 240, 255), nil, true)
	cyl(h, c + Vector3.new(0, 0.8, 0), 0.12, Zoo.HOUSE_R * 2 - 1.5, Color3.fromRGB(200, 185, 255))
	block(h, CFrame.new(c + Vector3.new(0, 2.2, 0)), Vector3.new(0.8, 3.4, 0.8), Color3.fromRGB(220, 220, 240))
	local bulb = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6, CFrame = CFrame.new(c + Vector3.new(0, 4.3, 0)), Color = Color3.fromRGB(255, 150, 200), Material = Enum.Material.Neon })
	bulb.Parent = h
	light(bulb, bulb.Color, 18, 1.2)
end

-- ===== Cúpula de cristal sólida con estructura (corrales y base central) =====
local DOME_FRAME = {
	Color3.fromRGB(235, 240, 255), Color3.fromRGB(225, 232, 255), Color3.fromRGB(205, 225, 255),
	Color3.fromRGB(215, 205, 255), Color3.fromRGB(255, 232, 180), Color3.fromRGB(255, 212, 110),
}
function Zoo.buildDome(parent: Instance, c: Vector3, R: number, gaps: { number }?, frameColor: Color3?, level: number?)
	local L = math.clamp(level or 1, 1, 6)
	local frame = frameColor or DOME_FRAME[L]
	local accent = Color3.fromRGB(150, 110, 255):Lerp(Color3.fromRGB(255, 200, 90), (L - 1) / 5)
	local glass = part({
		Name = "Glass", Shape = Enum.PartType.Ball, Size = Vector3.one * R * 2, CFrame = CFrame.new(c),
		Color = Color3.fromRGB(175, 220, 255), Material = Enum.Material.SmoothPlastic, Transparency = 0.6, Reflectance = 0.2,
		CanQuery = false, CastShadow = false,
	})
	glass.Parent = parent
	local shimmer = part({
		Name = "GlassShine", Shape = Enum.PartType.Ball, Size = Vector3.one * (R * 2 - 0.3), CFrame = CFrame.new(c),
		Color = Color3.fromRGB(150, 215, 255), Material = Enum.Material.ForceField, Transparency = 0,
		CanQuery = false, CastShadow = false,
	})
	shimmer.Parent = parent
	local thick = math.clamp(R * 0.022, 0.7, 2.2)
	local function seg(p: Vector3, q: Vector3, t: number?, col: Color3?, mat: Enum.Material?)
		local tt = t or thick
		local p2 = block(parent, CFrame.lookAt((p + q) / 2, q), Vector3.new(tt, tt, (q - p).Magnitude + tt * 0.6), col or frame, mat)
		p2.CanQuery = false
		return p2
	end
	local function onDome(a: number, phi: number, rr: number?): Vector3
		local r = rr or R
		return c + Vector3.new(math.cos(a) * math.cos(phi) * r, math.sin(phi) * r, math.sin(a) * math.cos(phi) * r)
	end
	-- ===== Puertas =====
	-- Cada entrada es un hueco exacto con marco de esclusa. Los soportes nacen ENTRE puertas
	-- (desfasados media separación), así ninguno la cruza ni queda cortado a la mitad.
	local gapsL = gaps or {}
	local hgt = math.min(14, R * 0.5)
	local doorHalfW = if #gapsL > 4 then 7.6 else 6.2
	local frameW = 1.4
	local function angDiff(a: number, b: number): number
		return ((a - b + math.pi) % (2 * math.pi)) - math.pi
	end
	-- recorta el arco [a0, a1] (radio rr) contra todas las puertas; devuelve los tramos que quedan
	local function clipArc(a0: number, a1: number, rr: number, extra: number): { { number } }
		local pieces = { { a0, a1 } }
		for _, g in gapsL do
			local d = (doorHalfW + extra) / math.max(rr, 1)
			local out = {}
			for _, pc in pieces do
				local s0 = angDiff(pc[1], g)
				local s1 = s0 + (pc[2] - pc[1])
				if s1 <= -d or s0 >= d then
					table.insert(out, pc)
				else
					if s0 < -d then
						table.insert(out, { pc[1], pc[1] + (-d - s0) })
					end
					if s1 > d then
						table.insert(out, { pc[1] + (d - s0), pc[2] })
					end
				end
			end
			pieces = out
		end
		return pieces
	end

	local ribs = 12 + (if L >= 3 then 4 else 0)
	local ribOff = (gapsL[1] or 0) + math.pi / ribs
	for k = 0, ribs - 1 do
		local a = ribOff + k / ribs * math.pi * 2
		for j = 0, 8 do
			seg(onDome(a, j / 9 * (math.pi / 2) * 0.93), onDome(a, (j + 1) / 9 * (math.pi / 2) * 0.93))
		end
	end
	local lats = if L >= 2 then { 0.22, 0.5, 0.8, 1.1 } else { 0.32, 0.72, 1.1 }
	for _, phi in lats do
		local rr = R * math.cos(phi)
		local low = math.sin(phi) * R < hgt + 2
		for k = 0, 31 do
			local a0, a1 = k / 32 * math.pi * 2, (k + 1) / 32 * math.pi * 2
			for _, pc in if low then clipArc(a0, a1, rr, frameW * 0.5) else { { a0, a1 } } do
				if (pc[2] - pc[1]) * rr > 0.3 then
					seg(onDome(pc[1], phi), onDome(pc[2], phi), thick * 0.75)
				end
			end
		end
	end
	local top = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(thick * 1.4, R * 0.24, R * 0.24), CFrame = CFrame.new(c + Vector3.new(0, R * 0.995, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = frame, CanQuery = false })
	top.Parent = parent

	-- zócalo oscuro alrededor (termina justo en los marcos de las puertas)
	local n = math.max(48, math.floor(2 * math.pi * R / 6))
	for k = 0, n - 1 do
		local a0, a1 = k / n * math.pi * 2, (k + 1) / n * math.pi * 2
		for _, pc in clipArc(a0, a1, R, frameW * 0.5) do
			local span = (pc[2] - pc[1]) * R
			if span > 0.2 then
				local a = (pc[1] + pc[2]) / 2
				local p = c + Vector3.new(math.cos(a) * R, 0.8, math.sin(a) * R)
				local b = block(parent, CFrame.new(p) * CFrame.Angles(0, -a + math.pi / 2, 0), Vector3.new(span + 0.3, 1.6, thick * 1.6), Color3.fromRGB(110, 115, 160))
				b.CanQuery = false
				b.CanCollide = true
			end
		end
	end

	-- Caparazón de choque con la forma exacta de la cúpula (invisible): no hay forma de entrar
	-- más que por las puertas, ni saltando ni con el propulsor.
	local PANEL = math.max(7, R / 9)
	local phiD = math.asin(math.min(0.95, (hgt + 1.4) / R))
	local phiTop = math.pi / 2 * 0.96
	local bandsLow = math.max(1, math.ceil(phiD * R / PANEL))
	local bandsHigh = math.max(1, math.ceil((phiTop - phiD) * R / PANEL))
	local function shell(p0: number, p1: number, doorBand: boolean)
		local ncol = math.max(8, math.ceil(2 * math.pi * R * math.cos(p0) / PANEL))
		for k = 0, ncol - 1 do
			local a0, a1 = k / ncol * math.pi * 2, (k + 1) / ncol * math.pi * 2
			for _, pc in if doorBand then clipArc(a0, a1, R * math.cos(p1), 0) else { { a0, a1 } } do
				local da = pc[2] - pc[1]
				if da * R * math.cos(p0) > 0.05 then
					local am, pm = (pc[1] + pc[2]) / 2, (p0 + p1) / 2
					local pos = onDome(am, pm)
					local east = Vector3.new(-math.sin(am), 0, math.cos(am))
					local north = Vector3.new(-math.cos(am) * math.sin(pm), math.cos(pm), -math.sin(am) * math.sin(pm))
					local w = Instance.new("Part")
					w.Name = "Wall"
					w.Anchored = true
					w.CanQuery = false
					w.CanTouch = false
					w.CastShadow = false
					w.Transparency = 1
					w.Size = Vector3.new(2 * R * math.cos(p0) * math.sin(da / 2) + 0.5, 2 * R * math.sin((p1 - p0) / 2) + 0.5, 1.2)
					w.CFrame = CFrame.fromMatrix(pos, east, north)
					w.Parent = parent
				end
			end
		end
	end
	for b = 0, bandsLow - 1 do
		shell(b / bandsLow * phiD, (b + 1) / bandsLow * phiD, true)
	end
	for b = 0, bandsHigh - 1 do
		shell(phiD + b / bandsHigh * (phiTop - phiD), phiD + (b + 1) / bandsHigh * (phiTop - phiD), false)
	end
	local cap = part({ Name = "Wall", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 2 * R * math.cos(phiTop) + 2, 2 * R * math.cos(phiTop) + 2), CFrame = CFrame.new(c + Vector3.new(0, R * math.sin(phiTop), 0)) * CFrame.Angles(0, 0, math.rad(90)), Transparency = 1, CanCollide = true, CanQuery = false })
	cap.Parent = parent

	-- Marco de esclusa en cada puerta: paredes laterales con profundidad, dintel y luces
	for _, g in gapsL do
		local dir = Vector3.new(math.cos(g), 0, math.sin(g))
		local side = dir:Cross(Vector3.yAxis)
		local rot = CFrame.fromMatrix(Vector3.zero, side, Vector3.yAxis).Rotation
		local depth = 6.5
		local mid = c + dir * (R - 0.6)
		for _, s in { -1, 1 } do
			local sp = mid + side * s * (doorHalfW + frameW / 2)
			local wall = block(parent, CFrame.new(sp + Vector3.new(0, hgt / 2, 0)) * rot, Vector3.new(frameW, hgt, depth), frame, nil, true)
			wall.CanQuery = false
			for _, e in { -1, 1 } do
				local strip = block(parent, CFrame.new(sp - side * s * (frameW / 2 + 0.05) + dir * e * (depth / 2 - 0.5) + Vector3.new(0, hgt / 2, 0)) * rot, Vector3.new(0.1, hgt - 1.2, 0.35), accent, Enum.Material.Neon)
				strip.CanQuery = false
			end
			local foot = block(parent, CFrame.new(sp + Vector3.new(0, 0.5, 0)) * rot, Vector3.new(frameW + 0.6, 1, depth + 0.6), Color3.fromRGB(95, 98, 140), nil, true)
			foot.CanQuery = false
		end
		local lintel = block(parent, CFrame.new(mid + Vector3.new(0, hgt + 0.7, 0)) * rot, Vector3.new(2 * (doorHalfW + frameW) + 0.4, 1.4, depth + 0.4), frame, nil, true)
		lintel.CanQuery = false
		for _, e in { -1, 1 } do
			local glow = block(parent, CFrame.new(mid + dir * e * (depth / 2 + 0.25) + Vector3.new(0, hgt + 0.7, 0)) * rot, Vector3.new(2 * doorHalfW, 0.35, 0.12), accent, Enum.Material.Neon)
			glow.CanQuery = false
		end
		-- luz de aviso encima de la esclusa
		local lampP = block(parent, CFrame.new(mid + Vector3.new(0, hgt + 1.9, 0)) * rot, Vector3.new(2.2, 1, 1.2), accent, Enum.Material.Neon)
		lampP.CanQuery = false
		light(lampP, accent, 12, 0.8)
	end

	local supports = 4 + L * 2
	local footR = R + 3 + L * 0.7
	for k = 0, supports - 1 do
		local a = (k + 0.5) / supports * math.pi * 2
		if nearGate(a, gaps or {}, 14 / R) then
			continue
		end
		local phi = 0.38 + L * 0.04
		local topP = onDome(a, phi, R + 0.3)
		local foot = c + Vector3.new(math.cos(a) * footR, 0.4, math.sin(a) * footR)
		seg(foot, topP, thick * 1.5)
		local pad = block(parent, CFrame.new(foot + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, -a, 0), Vector3.new(3.4, 1, 3.4), Color3.fromRGB(95, 98, 140))
		pad.CanQuery = false
		pad.CanCollide = true
		if L >= 2 then
			local foot2 = c + Vector3.new(math.cos(a) * (footR - 1.5), 0.4, math.sin(a) * (footR - 1.5))
			local mid = onDome(a, phi * 0.45, R + 0.3)
			seg(foot2, mid, thick * 1.1)
			local tie = onDome(a, phi * 0.7, R + 0.3)
			local along = (foot - topP)
			seg(tie, tie + along.Unit * 3, thick * 0.9)
		end
		if L >= 3 then
			local bulb = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * (thick * 1.6), CFrame = CFrame.new(topP), Color = accent, Material = Enum.Material.Neon, CanQuery = false })
			bulb.Parent = parent
			if k % 2 == 0 then
				light(bulb, accent, 16, 0.9)
			end
		end
		if L >= 5 then
			local mid = foot:Lerp(topP, 0.55)
			local panel = block(parent, CFrame.lookAt(mid, mid + (mid - c) * Vector3.new(1, 0, 1)) * CFrame.Angles(math.rad(-35), 0, 0), Vector3.new(4, 0.25, 2.6), Color3.fromRGB(40, 60, 140), Enum.Material.Glass)
			panel.CanQuery = false
			local edge = block(parent, panel.CFrame * CFrame.new(0, 0.14, 0), Vector3.new(4.2, 0.05, 2.8), frame)
			edge.CanQuery = false
		end
	end
	if L >= 2 then
		local m = 24 + L * 4
		for k = 0, m - 1 do
			local a = k / m * math.pi * 2
			if nearGate(a, gaps or {}, 9 / R) then continue end
			local p = c + Vector3.new(math.cos(a) * (R + 1.2), 0.3, math.sin(a) * (R + 1.2))
			local lp = block(parent, CFrame.new(p) * CFrame.Angles(0, -a, 0), Vector3.new(0.6, 0.35, 1.6), accent, Enum.Material.Neon)
			lp.CanQuery = false
		end
	end
	if L >= 4 then
		local apex = c + Vector3.new(0, R + 0.2, 0)
		local mast = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(R * 0.22, 0.7, 0.7), CFrame = CFrame.new(apex + Vector3.new(0, R * 0.11, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = frame, CanQuery = false })
		mast.Parent = parent
		local beacon = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 2.2, CFrame = CFrame.new(apex + Vector3.new(0, R * 0.22 + 0.8, 0)), Color = accent, Material = Enum.Material.Neon, CanQuery = false })
		beacon.Parent = parent
		light(beacon, accent, 30, 1.5)
		for _, ry in { 0, math.pi / 2 } do
			local ring = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.25, 4, 4), CFrame = CFrame.new(apex + Vector3.new(0, R * 0.16, 0)) * CFrame.Angles(0, ry, 0), Color = frame, Material = Enum.Material.Neon, Transparency = 0.3, CanQuery = false })
			ring.Parent = parent
		end
	end
	if L >= 6 then
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local p = onDome(a, 1.2, R + 1)
			local star = block(parent, CFrame.lookAt(p, c) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(2.2, 2.2, 0.6), Color3.fromRGB(255, 210, 90), Enum.Material.Neon)
			star.CanQuery = false
		end
	end
	return glass
end

local function buildDomeFor(l: Land)
	local f = l.model:FindFirstChild("Dome")
	if f then f:Destroy() end
	local folder = Instance.new("Folder")
	folder.Name = "Dome"
	folder.Parent = l.model
	local R = Economy.corralRadius(l.dome) + 2
	Zoo.buildDome(folder, l.center - Vector3.new(0, 0.3, 0), R, gateAngles(l), nil, l.dome)
end

-- ===== Banda transportadora desde la base central hasta la entrada del corral =====
local function buildBelt(l: Land)
	local hub = workspace:FindFirstChild("Hub")
	if not hub then return end
	local belts = hub:FindFirstChild("Belts")
	if not belts then
		belts = Instance.new("Folder")
		belts.Name = "Belts"
		belts.Parent = hub
	end
	local old = belts:FindFirstChild("Belt" .. l.index)
	local label = old and old:FindFirstChild("Label", true) :: TextLabel?
	local text = if label then label.Text elseif l.owner then "Corral de " .. l.owner.DisplayName else "Corral libre"
	if old then old:Destroy() end
	local G = 1.9
	local R0 = 101
	local R1 = RING - Economy.corralRadius(l.dome) - 4
	local dir = -l.toHub
	local side = dir:Cross(Vector3.yAxis)
	local belt = Instance.new("Model")
	belt.Name = "Belt" .. l.index
	belt.Parent = belts
	local len = R1 - R0
	local mid = dir * ((R0 + R1) / 2)
	local TOP = G + 0.95
	for _, lane in { { off = 3.4, v = 1, name = "Ida", col = Color3.fromRGB(70, 160, 230) }, { off = -3.4, v = -1, name = "Vuelta", col = Color3.fromRGB(240, 150, 70) } } do
		local cpos = mid + side * lane.off + Vector3.new(0, TOP - 0.5, 0)
		local p = part({ Name = lane.name, Size = Vector3.new(6, 1, len), CFrame = CFrame.lookAt(cpos, cpos + dir), Color = Color3.fromRGB(60, 62, 90), CanCollide = true })
		p.AssemblyLinearVelocity = dir * 60 * lane.v
		p.Parent = belt
		local fwd = dir * lane.v
		for k = 0, math.floor(len / 10) - 1 do
			local cc = dir * (R0 + 5 + k * 10) + side * lane.off + Vector3.new(0, TOP + 0.03, 0)
			for _, sgn in { -1, 1 } do
				local arm = cc + side * sgn * 0.8 - fwd * 0.8
				local ar = part({ Name = "Arrow", Size = Vector3.new(0.35, 0.06, 2.2), CFrame = CFrame.lookAt(arm, arm + (fwd - side * sgn).Unit), Color = lane.col, CanQuery = false, CastShadow = false })
				ar.Parent = belt
			end
		end
	end
	for _, off in { -6.7, 0, 6.7 } do
		local cpos = mid + side * off + Vector3.new(0, TOP + 0.2, 0)
		block(belt, CFrame.lookAt(cpos, cpos + dir), Vector3.new(0.3, 0.4, len), Color3.fromRGB(190, 170, 255), nil, off ~= 0)
	end
	for _, r in { R0 + 1.5, R1 - 1.5 } do
		local cpos = dir * r + Vector3.new(0, G + 0.55, 0)
		block(belt, CFrame.lookAt(cpos, cpos + dir), Vector3.new(13.4, 0.5, 3), Color3.fromRGB(200, 200, 220), nil, true)
	end
	local arch = Instance.new("Model")
	arch.Name = "Arch" .. l.index
	arch.Parent = belt
	local ac = dir * 106
	for _, sgn in { -1, 1 } do
		block(arch, CFrame.new(ac + side * sgn * 8 + Vector3.new(0, G + 6, 0)), Vector3.new(1.2, 12, 1.2), Color3.fromRGB(255, 255, 255), nil, true)
	end
	local beam = block(arch, CFrame.new(ac + Vector3.new(0, G + 12.4, 0)) * CFrame.fromMatrix(Vector3.zero, side, Vector3.yAxis).Rotation, Vector3.new(17.2, 1.4, 1.4), Color3.fromHSV((l.index / 8) % 1, 0.45, 1))
	beam.Name = "Beam"
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(220, 38)
	bb.StudsOffsetWorldSpace = Vector3.new(0, 3, 0)
	bb.LightInfluence = 0
	bb.MaxDistance = 160
	local t = Instance.new("TextLabel")
	t.Name = "Label"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0.2
	t.Text = text
	t.Parent = bb
	bb.Parent = beam
end

-- ===== Decoración por nivel (árboles de bloques, flores, faroles, rocas) =====
local function tree(parent: Instance, pos: Vector3, rnd: () -> number)
	local hgt = 5 + rnd() * 4
	block(parent, CFrame.new(pos + Vector3.new(0, hgt / 2, 0)), Vector3.new(1.4, hgt, 1.4), Color3.fromRGB(150, 100, 190))
	local hue = 0.45 + rnd() * 0.45
	local leaf = Color3.fromHSV(hue % 1, 0.5, 1)
	block(parent, CFrame.new(pos + Vector3.new(0, hgt + 1.6, 0)) * CFrame.Angles(0, rnd() * 3, 0), Vector3.new(5, 3.4, 5), leaf)
	block(parent, CFrame.new(pos + Vector3.new(0, hgt + 3.8, 0)) * CFrame.Angles(0, rnd() * 3, 0), Vector3.new(3.2, 2, 3.2), leaf)
end

local function flower(parent: Instance, pos: Vector3, rnd: () -> number)
	block(parent, CFrame.new(pos + Vector3.new(0, 0.6, 0)), Vector3.new(0.25, 1.2, 0.25), Color3.fromRGB(90, 200, 120))
	block(parent, CFrame.new(pos + Vector3.new(0, 1.35, 0)) * CFrame.Angles(0, rnd() * 3, 0), Vector3.new(0.8, 0.5, 0.8), Color3.fromHSV(rnd(), 0.55, 1))
end

local function lamp(parent: Instance, pos: Vector3)
	block(parent, CFrame.new(pos + Vector3.new(0, 2.5, 0)), Vector3.new(0.5, 5, 0.5), Color3.fromRGB(200, 200, 225))
	local b = block(parent, CFrame.new(pos + Vector3.new(0, 5.4, 0)), Vector3.new(1.2, 1.2, 1.2), Color3.fromRGB(255, 230, 150), Enum.Material.Neon)
	light(b, b.Color, 14, 0.8)
end

local function rock(parent: Instance, pos: Vector3, rnd: () -> number)
	local s = 1.5 + rnd() * 2
	block(parent, CFrame.new(pos + Vector3.new(0, s * 0.35, 0)) * CFrame.Angles(rnd(), rnd() * 3, rnd() * 0.4), Vector3.new(s, s * 0.8, s * 1.1), Color3.fromRGB(180, 170, 220))
end

local function bush(parent: Instance, pos: Vector3, rnd: () -> number)
	local col = Color3.fromHSV(0.38 + rnd() * 0.12, 0.55, 0.85)
	for k = 1, 3 do
		local s = 1.6 + rnd() * 1.2
		local off = Vector3.new((rnd() - 0.5) * 2, s * 0.4, (rnd() - 0.5) * 2)
		block(parent, CFrame.new(pos + off) * CFrame.Angles(0, rnd() * 3, 0), Vector3.new(s, s * 0.8, s), col:Lerp(Color3.new(1, 1, 1), k * 0.06))
	end
	if rnd() > 0.5 then
		block(parent, CFrame.new(pos + Vector3.new(0, 1.9, 0)), Vector3.new(0.5, 0.5, 0.5), Color3.fromHSV(rnd(), 0.5, 1), Enum.Material.Neon)
	end
end

local function mushroom(parent: Instance, pos: Vector3, rnd: () -> number)
	local h = 1.5 + rnd() * 2.5
	local col = Color3.fromHSV(0.75 + rnd() * 0.2, 0.6, 1)
	block(parent, CFrame.new(pos + Vector3.new(0, h / 2, 0)), Vector3.new(0.6, h, 0.6), Color3.fromRGB(240, 235, 255))
	local cap = block(parent, CFrame.new(pos + Vector3.new(0, h + 0.4, 0)) * CFrame.Angles(0, rnd() * 3, 0), Vector3.new(2.4, 0.8, 2.4), col, Enum.Material.Neon)
	cap.Transparency = 0.1
	block(parent, CFrame.new(pos + Vector3.new(0, h + 0.95, 0)) * CFrame.Angles(0, rnd() * 3, 0), Vector3.new(1.4, 0.4, 1.4), col)
	if rnd() > 0.6 then
		light(cap, col, 8, 0.6)
	end
end

local function crystals(parent: Instance, pos: Vector3, rnd: () -> number)
	local col = Color3.fromHSV(0.5 + rnd() * 0.35, 0.5, 1)
	for _ = 1, 4 do
		local h = 1.5 + rnd() * 3
		local cf = CFrame.new(pos + Vector3.new((rnd() - 0.5) * 2.4, h * 0.4, (rnd() - 0.5) * 2.4)) * CFrame.Angles((rnd() - 0.5) * 0.7, rnd() * 3, (rnd() - 0.5) * 0.7)
		local p = block(parent, cf, Vector3.new(0.7, h, 0.7), col, Enum.Material.Neon)
		p.Transparency = 0.15
	end
	block(parent, CFrame.new(pos + Vector3.new(0, 0.3, 0)), Vector3.new(3, 0.6, 3), Color3.fromRGB(150, 140, 200))
end

local function bench(parent: Instance, pos: Vector3, facing: Vector3)
	local cf = CFrame.lookAt(pos, pos + facing)
	block(parent, cf * CFrame.new(0, 1.1, 0), Vector3.new(4, 0.35, 1.4), Color3.fromRGB(240, 200, 150))
	block(parent, cf * CFrame.new(0, 1.9, 0.6), Vector3.new(4, 1.2, 0.3), Color3.fromRGB(240, 200, 150))
	for _, x in { -1.6, 1.6 } do
		block(parent, cf * CFrame.new(x, 0.5, 0), Vector3.new(0.35, 1, 1.2), Color3.fromRGB(120, 110, 170))
	end
end

local function bowl(parent: Instance, pos: Vector3)
	cyl(parent, pos + Vector3.new(0, 0.3, 0), 0.6, 2.6, Color3.fromRGB(255, 140, 170))
	cyl(parent, pos + Vector3.new(0, 0.62, 0), 0.08, 2.1, Color3.fromRGB(255, 215, 120), Enum.Material.Neon)
end

local function floatLantern(parent: Instance, pos: Vector3, rnd: () -> number)
	local col = Color3.fromHSV(rnd(), 0.35, 1)
	local p = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.1, CFrame = CFrame.new(pos + Vector3.new(0, 7 + rnd() * 5, 0)), Color = col, Material = Enum.Material.Neon, CanQuery = false })
	p.Parent = parent
	light(p, col, 10, 0.5)
end

local function stones(parent: Instance, from: Vector3, to: Vector3)
	local d = to - from
	local n = math.floor(d.Magnitude / 3)
	for k = 1, n - 1 do
		local p = from + d * (k / n)
		cyl(parent, p + Vector3.new(0, 0.1, 0), 0.2, 2.2, Color3.fromRGB(235, 225, 250))
	end
end

local function buildDecor(l: Land)
	local f = l.decor
	f:ClearAllChildren()
	local R = Economy.corralRadius(l.dome)
	local c = l.center
	local rnd = rand(l.index * 977 + l.dome)
	local gates = gateAngles(l)
	local dirs: { Vector3 } = {}
	for _, g in gates do
		table.insert(dirs, Vector3.new(math.cos(g), 0, math.sin(g)))
	end
	local used: { Vector3 } = {}
	local function spot(minR: number, gap: number?): Vector3
		for _ = 1, 30 do
			local a = rnd() * math.pi * 2
			local d = minR + rnd() * (R - 4 - minR)
			local p = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			local rel = p - c
			local ok = true
			for _, dir in dirs do
				local along = rel:Dot(dir)
				if along > 0 and (rel - dir * along).Magnitude < 5.5 then
					ok = false
					break
				end
			end
			if ok then
				for _, u in used do
					if (u - p).Magnitude < (gap or 3) then
						ok = false
						break
					end
				end
			end
			if ok then
				table.insert(used, p)
				return p
			end
		end
		return c + l.toHub:Cross(Vector3.yAxis) * (R * 0.6)
	end
	for _ = 1, 2 + l.dome * 2 do
		tree(f, spot(16, 7), rnd)
	end
	for _ = 1, 3 + l.dome * 2 do
		bush(f, spot(14, 4), rnd)
	end
	for _ = 1, 10 + l.dome * 6 do
		flower(f, spot(12, 1.5), rnd)
	end
	for _ = 1, 2 + l.dome do
		rock(f, spot(14, 4), rnd)
	end
	for _ = 1, 1 + l.dome do
		mushroom(f, spot(14, 4), rnd)
	end
	for _ = 1, math.max(1, l.dome - 1) do
		crystals(f, spot(16, 6), rnd)
	end
	bowl(f, c + l.toHub:Cross(Vector3.yAxis) * (Zoo.HOUSE_R + 4) - l.toHub * 3)
	if l.dome >= 2 then
		for k = 0, 3 + l.dome do
			local a = k / (4 + l.dome) * math.pi * 2 + 0.3
			if nearGate(a, gates, 10 / R) then continue end
			lamp(f, c + Vector3.new(math.cos(a) * (R - 3), 0, math.sin(a) * (R - 3)))
		end
		local bp = spot(Zoo.HOUSE_R + 6, 5)
		bench(f, bp, (c - bp) * Vector3.new(1, 0, 1))
	end
	if l.dome >= 3 then
		for _ = 1, l.dome do
			floatLantern(f, spot(12, 3), rnd)
		end
	end
	for gi, dir in dirs do
		local gate = c + dir * R
		local from = c + dir * Zoo.HOUSE_R
		if gi == 1 then
			local path = (gate + from) / 2
			block(f, CFrame.lookAt(path + Vector3.new(0, 0.12, 0), gate + Vector3.new(0, 0.12, 0)), Vector3.new(5, 0.2, R - Zoo.HOUSE_R - 1), Color3.fromRGB(245, 225, 200))
		else
			stones(f, from, gate)
		end
	end
	if l.dome >= 3 then
		local pond = spot(20, 9)
		cyl(f, pond + Vector3.new(0, 0.32, 0), 0.14, 9, Color3.fromRGB(110, 190, 255), Enum.Material.Glass).Transparency = 0.2
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			rock(f, pond + Vector3.new(math.cos(a) * 5, -0.4, math.sin(a) * 5), rnd)
		end
	end
	if l.dome >= 6 then
		local p = c - l.toHub * (Zoo.HOUSE_R + 6) + l.toHub:Cross(Vector3.yAxis) * 7
		block(f, CFrame.new(p + Vector3.new(0, 1, 0)), Vector3.new(3, 2, 3), Color3.fromRGB(240, 235, 255))
		block(f, CFrame.new(p + Vector3.new(0, 4, 0)) * CFrame.Angles(0, 0, math.rad(45)), Vector3.new(2.6, 2.6, 0.8), Color3.fromRGB(255, 205, 80), Enum.Material.Neon)
	end
end

local function shape(l: Land)
	local R = Economy.corralRadius(l.dome)
	l.ground.Size = Vector3.new(0.6, R * 2 + 3, R * 2 + 3)
	l.ground.CFrame = disc(l.center - Vector3.new(0, 0.29, 0))
	l.signPart.CFrame = CFrame.new(l.center + Vector3.new(0, R + 8, 0))
	buildFence(l)
	buildDecor(l)
	buildDomeFor(l)
	buildBelt(l)
end

local function hubArch(l: Land): TextLabel?
	local hub = workspace:FindFirstChild("Hub")
	local arch = hub and hub:FindFirstChild("Arch" .. l.index, true)
	return arch and arch:FindFirstChild("Label", true) :: TextLabel?
end

function Zoo.build()
	local old = workspace:FindFirstChild("Zoos")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Zoos"
	local hub = workspace:FindFirstChild("Hub")
	local oldBelts = hub and hub:FindFirstChild("Belts")
	if oldBelts then oldBelts:ClearAllChildren() end
	for i = 1, LANDS do
		local cc = Zoo.centerOf(i)
		local center = Vector3.new(cc.X, Zoo.groundY(cc.X, cc.Z) + 0.3, cc.Z)
		local model = Instance.new("Model")
		model.Name = "Zoo" .. i
		local ground = part({ Name = "Ground", Shape = Enum.PartType.Cylinder, Color = GRASS, Material = Enum.Material.Grass, CanCollide = true })
		ground.Parent = model
		local signPart = part({ Name = "Sign", Size = Vector3.one, Transparency = 1, CanQuery = false, CFrame = CFrame.new(center + Vector3.new(0, Zoo.HOUSE_R + 8, 0)) })
		signPart.Parent = model
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(260, 64)
		bb.LightInfluence = 0
		bb.MaxDistance = 260
		bb.Parent = signPart
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0.6, 0)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 255, 255)
		title.TextStrokeTransparency = 0.2
		title.Text = "Corral libre"
		title.Parent = bb
		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromScale(0, 0.62)
		sub.Size = UDim2.new(1, 0, 0.38, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.FredokaOne
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(255, 215, 110)
		sub.TextStrokeTransparency = 0.3
		sub.Text = ""
		sub.Parent = bb
		local function sub_(name: string): Folder
			local f = Instance.new("Folder")
			f.Name = name
			f.Parent = model
			return f
		end
		local l: Land = {
			index = i, model = model, center = center, toHub = Vector3.new(-cc.X, 0, -cc.Z).Unit, dome = 1, incs = 0,
			ground = ground, decor = sub_("Decor"), fence = sub_("Fence"), house = sub_("House"),
			padsFolder = sub_("Pads"), petsFolder = sub_("Pets"), sign = title, sub = sub, signPart = signPart, owner = nil, pads = {},
		}
		model:SetAttribute("Center", center)
		model:SetAttribute("Radius", Economy.corralRadius(1))
		shape(l)
		buildHouse(l)
		buildZone(l)
		model.Parent = folder
		lands[i] = l
	end
	folder.Parent = workspace
end

-- ===== Zona de impacto (con líneas de peligro) =====
local function zoneCF(l: Land): CFrame
	local out = -l.toHub
	local zc = Vector3.new(l.center.X, 1.6, l.center.Z) + out * (ZONE_START + ZONE_DEPTH / 2)
	return CFrame.lookAt(zc, zc + out)
end

function Zoo.zoneOf(player: Player): CFrame?
	local l = byPlayer[player]
	return if l then zoneCF(l) else nil
end

-- zonas de impacto sin dueño: ahí cae la lluvia general (cualquiera puede romperlos)
function Zoo.freeZones(): { CFrame }
	local list = {}
	for _, l in lands do
		if not l.owner then
			table.insert(list, zoneCF(l))
		end
	end
	return list
end

function Zoo.inAnyZone(pos: Vector3, margin: number?): boolean
	local m = margin or 0
	for _, l in lands do
		local cf = zoneCF(l)
		local rel = cf:PointToObjectSpace(Vector3.new(pos.X, cf.Y, pos.Z))
		if math.abs(rel.X) < ZONE_WIDTH / 2 + m and math.abs(rel.Z) < ZONE_DEPTH / 2 + m then
			return true
		end
	end
	return false
end

local zoneLabels: { [number]: { TextLabel } } = {}
function setZoneOwner(l: Land, name: string?)
	for _, t in zoneLabels[l.index] or {} do
		t.Text = if name then "de " .. name .. "  •  solo el dueño los rompe" else "Libre  •  cualquiera los rompe"
	end
end

function buildZone(l: Land)
	local old = l.model:FindFirstChild("Zone")
	if old then old:Destroy() end
	local f = Instance.new("Folder")
	f.Name = "Zone"
	f.Parent = l.model
	local cf = zoneCF(l)
	local hw, hd = ZONE_WIDTH / 2, ZONE_DEPTH / 2
	local YELLOW, BLACK = Color3.fromRGB(255, 205, 40), Color3.fromRGB(32, 28, 44)
	local function stripe(a: Vector3, b: Vector3)
		local len = (b - a).Magnitude
		local n = math.floor(len / 5)
		for k = 0, n - 1 do
			local p = a:Lerp(b, (k + 0.5) / n)
			local s = block(f, CFrame.lookAt(p + Vector3.new(0, 0.3, 0), b + Vector3.new(0, 0.3, 0)), Vector3.new(2.2, 0.6, len / n), if k % 2 == 0 then YELLOW else BLACK)
			s.Material = Enum.Material.Plastic
			s.TopSurface = Enum.SurfaceType.Studs
			s.CanQuery = false
		end
	end
	local c1 = cf:PointToWorldSpace(Vector3.new(-hw, 0, -hd))
	local c2 = cf:PointToWorldSpace(Vector3.new(hw, 0, -hd))
	local c3 = cf:PointToWorldSpace(Vector3.new(hw, 0, hd))
	local c4 = cf:PointToWorldSpace(Vector3.new(-hw, 0, hd))
	stripe(c1, c2)
	stripe(c2, c3)
	stripe(c3, c4)
	stripe(c4, c1)
	for _, c in { c1, c2, c3, c4 } do
		local post = block(f, CFrame.new(c + Vector3.new(0, 2.5, 0)), Vector3.new(1.6, 5, 1.6), BLACK)
		post.CanQuery = false
		local lamp = block(f, CFrame.new(c + Vector3.new(0, 5.4, 0)), Vector3.new(1.8, 0.8, 1.8), YELLOW, Enum.Material.Neon)
		lamp.CanQuery = false
		light(lamp, YELLOW, 14, 0.8)
	end
	-- cartel en el borde que mira al corral (se lee de los dos lados)
	local near = cf:PointToWorldSpace(Vector3.new(0, 0, hd))
	for _, s in { -1, 1 } do
		local post = block(f, CFrame.new(near + cf.RightVector * s * 9 + Vector3.new(0, 3.5, 0)), Vector3.new(1, 7, 1), BLACK)
		post.CanQuery = false
	end
	local boardPos = near + Vector3.new(0, 8.5, 0)
	local board = block(f, CFrame.lookAt(boardPos, boardPos + cf.LookVector), Vector3.new(22, 5, 0.6), BLACK)
	board.CanQuery = false
	local labels = {}
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local sg = Instance.new("SurfaceGui")
		sg.Face = face
		sg.CanvasSize = Vector2.new(440, 100)
		sg.LightInfluence = 0
		sg.Parent = board
		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, 0, 0.6, 0)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = YELLOW
		t.Text = "⚠ ZONA DE IMPACTO"
		t.Parent = sg
		local o = Instance.new("TextLabel")
		o.Position = UDim2.fromScale(0, 0.6)
		o.Size = UDim2.new(1, 0, 0.36, 0)
		o.BackgroundTransparency = 1
		o.Font = Enum.Font.FredokaOne
		o.TextScaled = true
		o.TextColor3 = Color3.new(1, 1, 1)
		o.Text = "Libre"
		o.Parent = sg
		table.insert(labels, o)
	end
	zoneLabels[l.index] = labels
end

-- incubadoras en círculo sobre la plataforma central
local function incPositions(l: Land, count: number): { CFrame }
	local list = {}
	local hubA = math.atan2(l.toHub.Z, l.toHub.X)
	for k = 1, count do
		local a = hubA + (k - 0.5) / count * math.pi * 2
		local p = l.center + Vector3.new(math.cos(a) * (Zoo.HOUSE_R - 3), 0.75, math.sin(a) * (Zoo.HOUSE_R - 3))
		table.insert(list, CFrame.lookAt(p, Vector3.new(l.center.X, p.Y, l.center.Z)))
	end
	return list
end

function Zoo.assign(player: Player): number?
	if byPlayer[player] then
		return byPlayer[player].index
	end
	for _, l in lands do
		if not l.owner then
			l.owner = player
			byPlayer[player] = l
			l.sign.Text = "Corral de " .. player.DisplayName
			setZoneOwner(l, player.DisplayName)
			l.model:SetAttribute("OwnerId", player.UserId)
			player:SetAttribute("ZooIndex", l.index)
			local arch = hubArch(l)
			if arch then
				arch.Text = "Corral de " .. player.DisplayName
			end
			return l.index
		end
	end
	return nil
end

function Zoo.release(player: Player)
	local l = byPlayer[player]
	if not l then
		return
	end
	byPlayer[player] = nil
	l.owner = nil
	l.sign.Text = "Corral libre"
	setZoneOwner(l, nil)
	l.sub.Text = ""
	l.model:SetAttribute("OwnerId", nil)
	l.petsFolder:ClearAllChildren()
	l.padsFolder:ClearAllChildren()
	l.dome = 1
	l.model:SetAttribute("Radius", Economy.corralRadius(1))
	shape(l)
	local arch = hubArch(l)
	if arch then
		arch.Text = "Corral libre"
	end
end

local function label(parent: BasePart, text: string, color: Color3, offsetY: number): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(110, 32)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	bb.MaxDistance = 34
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.3
	t.Text = text
	t.Parent = bb
	bb.Parent = parent
	return t
end

local function buildPet(rarity: Rarities.Rarity, mutation: string?, at: CFrame, sp: string?, lv: number?): Model?
	local info = Rarities.pet(rarity.id, sp)
	local template = (ReplicatedStorage.Assets.PetRigs:FindFirstChild(info.key) or ReplicatedStorage.Assets.PetRigs:FindFirstChild(rarity.id)) :: Model?
	if not template then
		return nil
	end
	local h = (template:GetAttribute("Height") :: number?) or 3
	local stars = lv or 1
	local f = PET_HEIGHT / h * (if rarity.tier >= 6 then 1.25 else 1) * (1 + 0.18 * (stars - 1)) -- las fusionadas son más grandes
	local rig = template:Clone()
	local lift = if FLYERS[rarity.id] then 1.2 else 0
	local root = at * CFrame.new(0, lift, 0)
	local body: BasePart? = nil
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest") :: CFrame
			local size = p:GetAttribute("RestSize") :: Vector3
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = true
			p.Size = size * f
			p.CFrame = root * CFrame.new(rest.Position * f) * rest.Rotation
			if p:GetAttribute("Hidden") then
				p.Transparency = 1
			end
			if p.Name == "Body" then
				body = p
			end
		end
	end
	rig:SetAttribute("Rarity", rarity.id)
	rig:SetAttribute("Species", info.key)
	rig:SetAttribute("Float", FLYERS[rarity.id] == true)
	rig:SetAttribute("BaseCF", root)
	rig:SetAttribute("Wander", true)
	rig:SetAttribute("Mut", mutation)
	rig:SetAttribute("Stars", stars)
	if body then
		-- brillo de rareza: luz suave desde la Legendaria, chispas desde la Celestial
		if rarity.tier >= 5 then
			local pl = Instance.new("PointLight")
			pl.Color = rarity.color
			pl.Range = 6 + rarity.tier * 0.8
			pl.Brightness = 0.5 + (rarity.tier - 5) * 0.12
			pl.Shadows = false
			pl.Parent = body
		end
		if rarity.tier >= 7 then
			local sa = Instance.new("Attachment")
			sa.Name = "Sparkle"
			sa.Parent = body
			local sp = Instance.new("ParticleEmitter")
			sp.Color = ColorSequence.new(rarity.color, Color3.new(1, 1, 1))
			sp.LightEmission = 1
			sp.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.22), NumberSequenceKeypoint.new(1, 0) })
			sp.Speed = NumberRange.new(0.3, 0.9)
			sp.SpreadAngle = Vector2.new(180, 180)
			sp.Lifetime = NumberRange.new(0.8, 1.4)
			sp.Rate = 3 + (rarity.tier - 7) * 2
			sp.Shape = Enum.ParticleEmitterShape.Box
			sp.Parent = sa
		end
		local mut = mutation and Economy.MUT_BY_ID[mutation]
		label(body, string.format("%s%s%s\n%s/s", if stars > 1 then Economy.stars(stars) .. " " else "", if mut then mut.name .. " " else "", info.creature, Economy.format(Economy.petCps(rarity.tier, mutation, info.key, stars))),
			if mut then mut.color else rarity.color, PET_HEIGHT * 0.75 * (1 + 0.18 * (stars - 1)) + lift)
		if mut then
			local att = Instance.new("Attachment")
			att.Parent = body
			local e = Instance.new("ParticleEmitter")
			e.Color = ColorSequence.new(mut.color, Color3.new(1, 1, 1))
			e.LightEmission = 1
			e.Size = NumberSequence.new(0.35, 0)
			e.Speed = NumberRange.new(0.5, 1.5)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Lifetime = NumberRange.new(0.6, 1.2)
			e.Rate = 10
			e.Parent = att
		end
	end
	return rig
end

local function buildEgg(rarity: Rarities.Rarity, padCF: CFrame, hatchAt: number): Model
	local m = Instance.new("Model")
	local eggs = ReplicatedStorage.Assets:FindFirstChild("Eggs")
	local own = eggs and eggs:FindFirstChild(rarity.id)
	local template = own or ReplicatedStorage.Assets:FindFirstChild("Egg")
	local height = 2.2 + rarity.tier * 0.08
	local egg: BasePart
	if template and template:IsA("BasePart") then
		egg = template:Clone()
		egg.Size = template.Size * (height / template.Size.Y)
		if not own then egg.Color = rarity.color end
	else
		egg = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(height * 0.75, height, height * 0.75), Color = rarity.color })
	end
	egg.Name = "Egg"
	egg.Anchored = true
	egg.CanCollide = false
	egg.CanQuery = false
	egg.CFrame = padCF * CFrame.new(0, height / 2 + 0.4, 0)
	egg.Parent = m
	light(egg, rarity.color, 8, 1)
	local t = label(egg, "Huevo " .. rarity.name, rarity.color, height / 2 + 1.3)
	t.Parent.Size = UDim2.fromOffset(130, 40)
	m.PrimaryPart = egg
	m:SetAttribute("Egg", true)
	m:SetAttribute("HatchAt", hatchAt)
	m:SetAttribute("Rarity", rarity.id)
	m:SetAttribute("BaseCF", egg.CFrame)
	return m
end

-- punto de inicio estable para cada mascota (según su id)
local function petStart(l: Land, id: string): CFrame
	local hsh = 0
	for k = 1, #id do
		hsh = (hsh * 31 + string.byte(id, k)) % 1000003
	end
	local rnd = Random.new(hsh)
	local R = Economy.corralRadius(l.dome)
	local a = rnd:NextNumber() * math.pi * 2
	local d = Zoo.HOUSE_R + 4 + rnd:NextNumber() * (R - Zoo.HOUSE_R - 8)
	local p = l.center + Vector3.new(math.cos(a) * d, 0.35, math.sin(a) * d)
	return CFrame.lookAt(p, p + Vector3.new(math.cos(a + 1.6), 0, math.sin(a + 1.6)))
end

-- items: mascotas con slot (viven en el corral) y huevos con inc (en incubadoras)
-- Solo se rehace lo que cambió: las mascotas que siguen igual no se vuelven a crear
-- (antes todas se congelaban y parpadeaban cada vez que pasaba algo).
function Zoo.render(player: Player, items: { any }, slots: number, cps: number, dome: number, incCount: number)
	local l = byPlayer[player]
	if not l then
		return
	end
	local L = l :: any
	local domeChanged = l.dome ~= dome
	if domeChanged then
		l.dome = dome
		l.model:SetAttribute("Radius", Economy.corralRadius(dome))
		shape(l)
	end
	local byInc: { [number]: any } = {}
	local want: { [string]: string } = {}
	local placed = 0
	for _, it in items do
		if it.inc then
			byInc[it.inc] = it
		elseif it.slot and not it.hatching then
			placed += 1
			want[it.id] = string.format("%s|%s|%s|%s", tostring(it.r), tostring(it.m), tostring((it :: any).sp), tostring((it :: any).lv or 1))
		end
	end
	-- mascotas
	local have: { [string]: boolean } = {}
	for _, m in l.petsFolder:GetChildren() do
		if m:GetAttribute("Egg") or m:GetAttribute("DevLoop") then
			continue
		end
		if domeChanged or want[m.Name] == nil or m:GetAttribute("Sig") ~= want[m.Name] then
			m:Destroy()
		else
			have[m.Name] = true
		end
	end
	for _, it in items do
		if it.slot and not it.inc and not it.hatching and not have[it.id] then
			local r = Rarities.byId[it.r]
			local rig = r and buildPet(r, it.m, petStart(l, it.id), (it :: any).sp, (it :: any).lv)
			if rig then
				rig.Name = it.id
				rig:SetAttribute("Sig", want[it.id])
				rig:SetAttribute("Home", l.center)
				rig:SetAttribute("Radius", Economy.corralRadius(dome) - 3)
				rig:SetAttribute("Inner", Zoo.HOUSE_R + 3)
				rig.Parent = l.petsFolder
			end
		end
	end
	-- incubadoras: se rehacen solo si cambió algún huevo
	local sigParts = { tostring(incCount), tostring(dome) }
	for s = 1, incCount do
		local it = byInc[s]
		sigParts[#sigParts + 1] = if it then string.format("%s:%s:%s:%s:%s", it.id, it.r, tostring(it.ready), tostring(it.hatching), tostring(it.hatchAt)) else "-"
	end
	local padSig = table.concat(sigParts, ";")
	if padSig ~= L.padSig or domeChanged then
		L.padSig = padSig
		for _, m in l.petsFolder:GetChildren() do
			if m:GetAttribute("Egg") then
				m:Destroy()
			end
		end
		l.padsFolder:ClearAllChildren()
		local pads = incPositions(l, incCount)
		l.pads = pads
		for s, cf in pads do
			local it = byInc[s]
			local rarity = it and Rarities.byId[it.r]
			local color = if rarity then rarity.color else Color3.fromRGB(190, 170, 255)
			local base = cyl(l.padsFolder, cf.Position + Vector3.new(0, 0.1, 0), 0.6, 3.6, Color3.fromRGB(255, 255, 255), nil, true)
			base.Name = "Pedestal"
			local top = cyl(l.padsFolder, cf.Position + Vector3.new(0, 0.45, 0), 0.1, 3, color, Enum.Material.Neon)
			top.Name = "Pad"
			top.Transparency = if rarity then 0.25 else 0.6
			top.CanQuery = true
			top:SetAttribute("Slot", s)
			top:SetAttribute("Occupied", it ~= nil)
			top:SetAttribute("ItemName", if it and rarity then "Huevo " .. rarity.name else "")
			top:SetAttribute("ItemId", if it then it.id else "")
			top:SetAttribute("Ready", it ~= nil and it.ready == true)
			if it and rarity and not it.hatching then
				local egg = buildEgg(rarity, cf, it.hatchAt or 0)
				egg.Name = it.id
				if it.ready then
					egg:SetAttribute("Ready", true)
				end
				egg.Parent = l.petsFolder
			end
		end
	end
	l.sub.Text = string.format("Nivel %d  •  %d/%d mascotas  •  %s/s", dome, placed, slots, Economy.format(cps))
end

-- Solo para probar: pone una mascota de esa especie al lado del jugador, haciendo su
-- movimiento especial una y otra vez (no se guarda; se quita con devPetsClear)
function Zoo.devPet(player: Player, key: string): boolean
	local l = byPlayer[player]
	local rid = key:match("^(%a+)")
	local r = rid and Rarities.byId[rid]
	if not (l and r) then
		return false
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = if root then CFrame.new(root.Position + root.CFrame.LookVector * 9 - Vector3.new(0, 2.5, 0)) else l.pads[1] or CFrame.new(l.center)
	local rig = buildPet(r, nil, at, if key == rid then nil else key)
	if not rig then
		return false
	end
	rig.Name = "dev_" .. key
	rig:SetAttribute("DevLoop", true)
	rig:SetAttribute("Home", l.center)
	rig:SetAttribute("Radius", Economy.corralRadius(l.dome) - 3)
	rig:SetAttribute("Inner", Zoo.HOUSE_R + 3)
	rig.Parent = l.petsFolder
	return true
end
function Zoo.devPetsClear(player: Player)
	local l = byPlayer[player]
	if not l then return end
	for _, m in l.petsFolder:GetChildren() do
		if m:GetAttribute("DevLoop") then
			m:Destroy()
		end
	end
end

function Zoo.padPosition(player: Player, inc: number): Vector3?
	local l = byPlayer[player]
	local cf = l and l.pads[inc]
	return if cf then cf.Position + Vector3.new(0, 1, 0) else nil
end

function Zoo.homeCF(player: Player): CFrame?
	local l = byPlayer[player]
	if not l then
		return nil
	end
	local spot = l.center + l.toHub * (Zoo.HOUSE_R + 8) + Vector3.new(0, 4, 0)
	return CFrame.lookAt(spot, Vector3.new(l.center.X, spot.Y, l.center.Z))
end

export type LandInfo = { center: Vector3, domeRadius: number, landRadius: number, toHub: Vector3 }
function Zoo.landOf(player: Player): LandInfo?
	local l = byPlayer[player]
	if not l then
		return nil
	end
	return { center = l.center, domeRadius = Zoo.HOUSE_R, landRadius = Economy.corralRadius(l.dome), toHub = l.toHub }
end

function Zoo.isInLand(player: Player, pos: Vector3): boolean
	local l = byPlayer[player]
	if not l then
		return false
	end
	return Vector3.new(pos.X - l.center.X, 0, pos.Z - l.center.Z).Magnitude <= Economy.corralRadius(l.dome) + 6
end

-- ¿está este punto en la zona salvaje? (fuera de la base central, de todos los corrales y de las bandas)
function Zoo.isWild(pos: Vector3, margin: number?): boolean
	local m = margin or 0
	local flat = Vector3.new(pos.X, 0, pos.Z)
	if Zoo.inAnyZone(flat, m) then
		return false
	end
	local d = flat.Magnitude
	if d < 112 + m or d > 625 - m then
		return false
	end
	for _, l in lands do
		local R = Economy.corralRadius(l.dome)
		if (flat - Vector3.new(l.center.X, 0, l.center.Z)).Magnitude < R + 10 + m then
			return false
		end
		-- banda transportadora hacia este corral
		local dir = -l.toHub
		local along = flat:Dot(dir)
		if along > 90 and along < RING and (flat - dir * along).Magnitude < 14 + m then
			return false
		end
	end
	return true
end

return Zoo
