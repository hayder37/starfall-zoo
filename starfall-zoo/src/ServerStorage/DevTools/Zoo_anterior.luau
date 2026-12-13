--!strict
-- Corrales de los jugadores: un terreno cercado con césped alienígena, una casita-cúpula con
-- incubadoras para los huevos y mascotas que caminan libres (el movimiento lo hace ZooClient).
-- El corral crece por niveles y se decora más en cada uno.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local Economy = require(ReplicatedStorage.Shared.Economy)

local Zoo = {}

local LANDS = 8
local RING = 320 -- distancia del centro del mapa a cada corral (más cerca de la base)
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
terrainParams.FilterDescendantsInstances = { workspace.Terrain }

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

-- ===== Valla de bloques de colores =====
local function buildFence(l: Land)
	local f = l.fence
	f:ClearAllChildren()
	local R = Economy.corralRadius(l.dome)
	local c = l.center
	local n = math.max(16, math.floor(2 * math.pi * R / 6))
	local gateA = math.atan2(l.toHub.Z, l.toHub.X)
	for k = 0, n - 1 do
		local a = k / n * math.pi * 2
		-- hueco de entrada mirando a la base central
		local da = math.abs(((a - gateA + math.pi) % (2 * math.pi)) - math.pi)
		if da < 0.09 + 6 / R then
			continue
		end
		local p = c + Vector3.new(math.cos(a) * R, 0, math.sin(a) * R)
		block(f, CFrame.new(p + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0, -a, 0), Vector3.new(0.9, 3.2, 0.9), WOOD)
		block(f, CFrame.new(p + Vector3.new(0, 3.45, 0)) * CFrame.Angles(0, -a, 0), Vector3.new(1.2, 0.5, 1.2), FENCE_CAPS[k % #FENCE_CAPS + 1])
		local a2 = (k + 1) / n * math.pi * 2
		local da2 = math.abs(((a2 - gateA + math.pi) % (2 * math.pi)) - math.pi)
		if da2 >= 0.09 + 6 / R then
			local q = c + Vector3.new(math.cos(a2) * R, 0, math.sin(a2) * R)
			local mid = (p + q) / 2
			local len = (q - p).Magnitude
			for _, y in { 1.1, 2.4 } do
				block(f, CFrame.lookAt(mid + Vector3.new(0, y, 0), q + Vector3.new(0, y, 0)), Vector3.new(0.35, 0.45, math.max(0.5, len - 0.95)), Color3.fromRGB(235, 225, 255))
			end
		end
	end
	-- arco de entrada
	local gate = c + l.toHub * R
	local side = l.toHub:Cross(Vector3.yAxis)
	for _, s in { -1, 1 } do
		block(f, CFrame.new(gate + side * s * 5 + Vector3.new(0, 3.5, 0)), Vector3.new(1.4, 7, 1.4), WOOD)
	end
	local top = block(f, CFrame.new(gate + Vector3.new(0, 7.4, 0)) * CFrame.fromMatrix(Vector3.zero, side, Vector3.yAxis).Rotation, Vector3.new(11.4, 1.2, 1.6), FENCE_CAPS[1])
	top.Name = "GateTop"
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

-- ===== Cúpula de cristal con estructura (corrales y base central) =====
function Zoo.buildDome(parent: Instance, c: Vector3, R: number, gaps: { number }?, frameColor: Color3?)
	local frame = frameColor or Color3.fromRGB(235, 240, 255)
	local glass = part({
		Name = "Glass", Shape = Enum.PartType.Ball, Size = Vector3.one * R * 2, CFrame = CFrame.new(c),
		Color = Color3.fromRGB(190, 230, 255), Material = Enum.Material.SmoothPlastic, Transparency = 0.7, Reflectance = 0.3,
		CanQuery = false, CastShadow = false,
	})
	glass.Parent = parent
	local thick = math.clamp(R * 0.022, 0.7, 2.2)
	local function seg(p: Vector3, q: Vector3, t: number?)
		local tt = t or thick
		local p2 = block(parent, CFrame.lookAt((p + q) / 2, q), Vector3.new(tt, tt, (q - p).Magnitude + tt * 0.6), frame)
		p2.CanQuery = false
		return p2
	end
	local function onDome(a: number, phi: number): Vector3
		return c + Vector3.new(math.cos(a) * math.cos(phi) * R, math.sin(phi) * R, math.sin(a) * math.cos(phi) * R)
	end
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		for j = 0, 8 do
			seg(onDome(a, j / 9 * (math.pi / 2) * 0.93), onDome(a, (j + 1) / 9 * (math.pi / 2) * 0.93))
		end
	end
	for _, phi in { 0.32, 0.72, 1.1 } do
		for k = 0, 31 do
			seg(onDome(k / 32 * math.pi * 2, phi), onDome((k + 1) / 32 * math.pi * 2, phi), thick * 0.75)
		end
	end
	local top = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(thick * 1.4, R * 0.24, R * 0.24), CFrame = CFrame.new(c + Vector3.new(0, R * 0.995, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color = frame, CanQuery = false })
	top.Parent = parent
	local n = 48
	for k = 0, n - 1 do
		local a = (k + 0.5) / n * math.pi * 2
		local skip = false
		for _, g in gaps or {} do
			if math.abs(((a - g + math.pi) % (2 * math.pi)) - math.pi) < 9 / R then
				skip = true
			end
		end
		if not skip then
			local p = c + Vector3.new(math.cos(a) * R, 0.8, math.sin(a) * R)
			local b = block(parent, CFrame.new(p) * CFrame.Angles(0, -a + math.pi / 2, 0), Vector3.new(2 * math.pi * R / n + 0.4, 1.6, thick * 1.6), Color3.fromRGB(110, 115, 160))
			b.CanQuery = false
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
	Zoo.buildDome(folder, l.center - Vector3.new(0, 0.3, 0), R, { math.atan2(l.toHub.Z, l.toHub.X) })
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

local function buildDecor(l: Land)
	local f = l.decor
	f:ClearAllChildren()
	local R = Economy.corralRadius(l.dome)
	local c = l.center
	local rnd = rand(l.index * 977 + l.dome)
	local function spot(minR: number): Vector3
		for _ = 1, 20 do
			local a = rnd() * math.pi * 2
			local d = minR + rnd() * (R - 4 - minR)
			local p = c + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			-- dejar libre el camino de la entrada a la casa
			local rel = p - c
			local along = rel:Dot(l.toHub)
			if along > 0 and (rel - l.toHub * along).Magnitude < 5 then
				continue
			end
			return p
		end
		return c + l.toHub:Cross(Vector3.yAxis) * (R * 0.6)
	end
	for _ = 1, 2 + l.dome * 2 do
		tree(f, spot(16), rnd)
	end
	for _ = 1, 8 + l.dome * 6 do
		flower(f, spot(12), rnd)
	end
	for _ = 1, 2 + l.dome do
		rock(f, spot(14), rnd)
	end
	if l.dome >= 2 then
		for k = 0, 3 + l.dome do
			local a = k / (4 + l.dome) * math.pi * 2 + 0.3
			lamp(f, c + Vector3.new(math.cos(a) * (R - 3), 0, math.sin(a) * (R - 3)))
		end
	end
	-- camino de la entrada a la casa
	local gate = c + l.toHub * R
	local path = (gate + c + l.toHub * Zoo.HOUSE_R) / 2
	local len = R - Zoo.HOUSE_R
	block(f, CFrame.lookAt(path + Vector3.new(0, 0.12, 0), gate + Vector3.new(0, 0.12, 0)), Vector3.new(5, 0.2, len - 1), Color3.fromRGB(245, 225, 200))
	if l.dome >= 4 then
		-- estanque
		local pond = spot(20)
		cyl(f, pond + Vector3.new(0, 0.32, 0), 0.14, 9, Color3.fromRGB(110, 190, 255), Enum.Material.Glass).Transparency = 0.2
	end
	if l.dome >= 6 then
		-- estatua dorada de estrella
		local p = c - l.toHub * (Zoo.HOUSE_R + 6)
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
		model.Parent = folder
		lands[i] = l
	end
	folder.Parent = workspace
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

local function buildPet(rarity: Rarities.Rarity, mutation: string?, at: CFrame): Model?
	local template = ReplicatedStorage.Assets.PetRigs:FindFirstChild(rarity.id) :: Model?
	if not template then
		return nil
	end
	local h = (template:GetAttribute("Height") :: number?) or 3
	local f = PET_HEIGHT / h * (if rarity.tier >= 6 then 1.25 else 1)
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
	rig:SetAttribute("Float", FLYERS[rarity.id] == true)
	rig:SetAttribute("BaseCF", root)
	rig:SetAttribute("Wander", true)
	if body then
		local mut = mutation and Economy.MUT_BY_ID[mutation]
		label(body, string.format("%s%s\n%s/s", if mut then mut.name .. " " else "", rarity.creature, Economy.format(Economy.petCps(rarity.tier, mutation))),
			if mut then mut.color else rarity.color, PET_HEIGHT * 0.75 + lift)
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
function Zoo.render(player: Player, items: { any }, slots: number, cps: number, dome: number, incCount: number)
	local l = byPlayer[player]
	if not l then
		return
	end
	if l.dome ~= dome then
		l.dome = dome
		l.model:SetAttribute("Radius", Economy.corralRadius(dome))
		shape(l)
	end
	l.petsFolder:ClearAllChildren()
	l.padsFolder:ClearAllChildren()
	local pads = incPositions(l, incCount)
	l.pads = pads
	local byInc: { [number]: any } = {}
	local placed = 0
	for _, it in items do
		if it.inc then
			byInc[it.inc] = it
		elseif it.slot and not it.hatching then
			placed += 1
			local r = Rarities.byId[it.r]
			local rig = r and buildPet(r, it.m, petStart(l, it.id))
			if rig then
				rig.Name = it.id
				rig:SetAttribute("Home", l.center)
				rig:SetAttribute("Radius", Economy.corralRadius(dome) - 3)
				rig:SetAttribute("Inner", Zoo.HOUSE_R + 3)
				rig.Parent = l.petsFolder
			end
		end
	end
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
		if it and rarity and not it.hatching then
			local egg = buildEgg(rarity, cf, it.hatchAt or 0)
			egg.Name = it.id
			egg.Parent = l.petsFolder
		end
	end
	l.sub.Text = string.format("Nivel %d  •  %d/%d mascotas  •  %s/s", dome, placed, slots, Economy.format(cps))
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
