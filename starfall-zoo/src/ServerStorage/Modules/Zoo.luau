--!strict
-- Terrenos privados: cada jugador tiene un terreno con una cúpula (su zoológico) y un campo
-- de meteoritos alrededor, limitado por una valla de energía. La cúpula se decora y crece por nivel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local Economy = require(ReplicatedStorage.Shared.Economy)

local Zoo = {}

local LANDS = 8
local RING = 450
Zoo.RING = RING
Zoo.LANDS = LANDS
local PET_HEIGHT = 4.4
local FLYERS = { Celestial = true, Cosmic = true, Singular = true }

local METAL = Color3.fromRGB(70, 74, 104)
local METAL_DARK = Color3.fromRGB(42, 44, 66)
local GLOW = Color3.fromRGB(150, 120, 255)
local CYAN = Color3.fromRGB(90, 230, 255)

type Land = {
	index: number,
	model: Model,
	center: Vector3,
	toHub: Vector3,
	dome: number,
	land: number,
	parts: { dome: BasePart, floor: BasePart, rim: BasePart, base: BasePart },
	decor: Folder,
	fence: Folder,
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

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function disc(center: Vector3, height: number, radius: number): CFrame
	return CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90))
end

local function cyl(parent: Instance, pos: Vector3, height: number, diameter: number, color: Color3, mat: Enum.Material, collide: boolean?): Part
	local p = part({
		Shape = Enum.PartType.Cylinder, Size = Vector3.new(height, diameter, diameter),
		CFrame = disc(pos), Color = color, Material = mat, CanCollide = collide == true,
	})
	p.Parent = parent
	return p
end

local function ball(parent: Instance, pos: Vector3, d: number, color: Color3, mat: Enum.Material): Part
	local p = part({ Shape = Enum.PartType.Ball, Size = Vector3.one * d, CFrame = CFrame.new(pos), Color = color, Material = mat, CastShadow = false })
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

-- ===== Decoración por nivel =====
local function lamp(parent: Instance, base: Vector3, color: Color3)
	cyl(parent, base + Vector3.new(0, 0.3, 0), 0.6, 1.6, METAL_DARK, Enum.Material.Metal)
	local post = part({ Size = Vector3.new(0.45, 6, 0.45), CFrame = CFrame.new(base + Vector3.new(0, 3.3, 0)), Color = METAL, Material = Enum.Material.Metal })
	post.Parent = parent
	local bulb = ball(parent, base + Vector3.new(0, 6.6, 0), 1.3, color, Enum.Material.Neon)
	light(bulb, color, 14, 1.4)
end

local function planter(parent: Instance, base: Vector3, color: Color3, seed: number)
	cyl(parent, base + Vector3.new(0, 0.6, 0), 1.2, 2.6, METAL_DARK, Enum.Material.Metal)
	cyl(parent, base + Vector3.new(0, 1.25, 0), 0.15, 2.2, Color3.fromRGB(40, 70, 50), Enum.Material.Grass)
	for k = 0, 2 do
		local a = seed + k * 2.1
		local h = 1.4 + ((seed * 7 + k * 3) % 5) * 0.35
		local stem = part({
			Size = Vector3.new(0.18, h, 0.18),
			CFrame = CFrame.new(base + Vector3.new(math.cos(a) * 0.5, 1.3 + h / 2, math.sin(a) * 0.5)) * CFrame.Angles(math.cos(a) * 0.25, 0, math.sin(a) * 0.25),
			Color = Color3.fromRGB(60, 200, 140), Material = Enum.Material.SmoothPlastic,
		})
		stem.Parent = parent
		ball(parent, stem.CFrame * Vector3.new(0, h / 2 + 0.2, 0), 0.6, color, Enum.Material.Neon)
	end
end

local function tank(parent: Instance, base: Vector3)
	cyl(parent, base + Vector3.new(0, 2.2, 0), 4.4, 2.2, Color3.fromRGB(220, 225, 240), Enum.Material.SmoothPlastic)
	ball(parent, base + Vector3.new(0, 4.4, 0), 2.2, Color3.fromRGB(220, 225, 240), Enum.Material.SmoothPlastic)
	cyl(parent, base + Vector3.new(0, 1.5, 0), 0.35, 2.3, CYAN, Enum.Material.Neon)
	cyl(parent, base + Vector3.new(0, 3, 0), 0.35, 2.3, CYAN, Enum.Material.Neon)
	local label = part({ Size = Vector3.new(0.1, 0.8, 1.2), CFrame = CFrame.new(base + Vector3.new(0, 2.25, 0)), Transparency = 1 })
	label.Parent = parent
end

local function buildDecor(l: Land)
	local f = l.decor
	f:ClearAllChildren()
	local r = Economy.DOME[l.dome].radius
	local c = l.center
	local lvl = l.dome
	local hue = 0.72 + lvl * 0.02
	local accent = Color3.fromHSV(hue % 1, 0.45, 1)
	local right = l.toHub:Cross(Vector3.yAxis)
	local function edge(a: number, extra: number): Vector3
		local p = c + Vector3.new(math.cos(a) * (r + extra), 0, math.sin(a) * (r + extra))
		return Vector3.new(p.X, Zoo.groundY(p.X, p.Z), p.Z)
	end
	local hubA = math.atan2(l.toHub.Z, l.toHub.X)
	-- faroles alrededor de la cúpula (más con cada nivel), dejando libre la entrada
	local lamps = 4 + lvl * 2
	for k = 0, lamps - 1 do
		local a = hubA + (k + 0.5) / lamps * math.pi * 2
		lamp(f, edge(a, 3), accent)
		if lvl >= 2 then
			planter(f, edge(a + math.pi / lamps, 4.5), Color3.fromHSV((hue + 0.1 * (k % 3)) % 1, 0.6, 1), k)
		end
	end
	-- centro de la cúpula: cristal que crece por nivel
	local core = part({
		Size = Vector3.new(1.2, 2.5 + lvl * 0.9, 1.2), CFrame = CFrame.new(c + Vector3.new(0, 1.4 + lvl * 0.45, 0)) * CFrame.Angles(0, math.rad(45), math.rad(8)),
		Color = accent, Material = Enum.Material.Neon, CastShadow = false,
	})
	core.Parent = f
	light(core, accent, 18 + lvl * 3, 1.2)
	cyl(f, c + Vector3.new(0, 0.5, 0), 0.6, 4.2, METAL_DARK, Enum.Material.Metal)
	-- nivel 2: camino de baldosas hasta la entrada
	if lvl >= 2 then
		for k = 0, 5 do
			local p = c + l.toHub * (r + 1.5 + k * 3.2)
			local y = Zoo.groundY(p.X, p.Z)
			local tile = part({ Size = Vector3.new(0.3, 4.6, 2.8), CFrame = CFrame.lookAt(Vector3.new(p.X, y + 0.1, p.Z), Vector3.new(p.X, y + 0.1, p.Z) + l.toHub) * CFrame.Angles(0, math.rad(90), math.rad(90)), Color = METAL, Material = Enum.Material.DiamondPlate, CanCollide = true })
			tile.Parent = f
		end
	end
	-- nivel 3: tanques de oxígeno y arco de entrada
	if lvl >= 3 then
		local gate = c + l.toHub * (r + 1)
		for _, side in { -1, 1 } do
			local p = gate + right * side * 5.5
			tank(f, Vector3.new(p.X, Zoo.groundY(p.X, p.Z), p.Z))
			local q = gate + right * side * 3.2
			local pillar = part({ Size = Vector3.new(0.9, 9, 0.9), CFrame = CFrame.new(Vector3.new(q.X, Zoo.groundY(q.X, q.Z) + 4.5, q.Z)), Color = METAL, Material = Enum.Material.Metal })
			pillar.Parent = f
		end
		local top = part({
			Size = Vector3.new(7.4, 0.8, 0.9),
			CFrame = CFrame.lookAt(gate + Vector3.new(0, 9.3, 0), gate + Vector3.new(0, 9.3, 0) + right),
			Color = accent, Material = Enum.Material.Neon,
		})
		top.CFrame = CFrame.lookAt(gate + Vector3.new(0, Zoo.groundY(gate.X, gate.Z) - gate.Y + 9.3 + gate.Y - gate.Y, 0), gate + Vector3.new(0, 9.3, 0) + l.toHub) 
		top.CFrame = CFrame.new(Vector3.new(gate.X, Zoo.groundY(gate.X, gate.Z) + 9.3, gate.Z)) * CFrame.fromMatrix(Vector3.zero, right, Vector3.yAxis).Rotation
		top.Parent = f
	end
	-- nivel 4: césped brillante alrededor y fuente de energía en el centro
	if lvl >= 4 then
		cyl(f, c + Vector3.new(0, -0.2, 0), 0.5, r * 2 + 14, Color3.fromRGB(50, 120, 90), Enum.Material.Grass)
		local ring = cyl(f, c + Vector3.new(0, 1.2, 0), 0.4, 4.6, CYAN, Enum.Material.Neon)
		ring.Transparency = 0.3
		local att = Instance.new("Attachment")
		att.Parent = ring
		local fountain = Instance.new("ParticleEmitter")
		fountain.Color = ColorSequence.new(CYAN, accent)
		fountain.LightEmission = 1
		fountain.Size = NumberSequence.new(0.4, 0)
		fountain.Speed = NumberRange.new(10, 14)
		fountain.SpreadAngle = Vector2.new(12, 12)
		fountain.Acceleration = Vector3.new(0, -18, 0)
		fountain.Lifetime = NumberRange.new(1.2, 1.6)
		fountain.Rate = 40
		fountain.EmissionDirection = Enum.NormalId.Top
		fountain.Parent = att
	end
	-- nivel 5: faroles flotantes dentro de la cúpula
	if lvl >= 5 then
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local lantern = ball(f, c + Vector3.new(math.cos(a) * r * 0.55, r * 0.55 + (k % 2) * 3, math.sin(a) * r * 0.55), 1.6, Color3.fromHSV((hue + k * 0.06) % 1, 0.5, 1), Enum.Material.Neon)
			lantern.Name = "Lantern"
			light(lantern, lantern.Color, 16, 0.8)
		end
	end
	-- nivel 6: aro dorado y polvo de estrellas
	if lvl >= 6 then
		local gold = cyl(f, c + Vector3.new(0, r * 0.32, 0), 0.6, r * 2 * 0.95, Color3.fromRGB(255, 210, 90), Enum.Material.Neon)
		gold.Transparency = 0.2
		local att = Instance.new("Attachment")
		att.Position = Vector3.new(0, 0, 0)
		att.Parent = core
		local dust = Instance.new("ParticleEmitter")
		dust.Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), accent)
		dust.LightEmission = 1
		dust.Size = NumberSequence.new(0.3, 0)
		dust.Speed = NumberRange.new(3, 8)
		dust.SpreadAngle = Vector2.new(180, 180)
		dust.Lifetime = NumberRange.new(3, 5)
		dust.Rate = 25
		dust.Parent = att
	end
end

-- ===== Valla de energía (borde del terreno) =====
local function buildFence(l: Land)
	local f = l.fence
	f:ClearAllChildren()
	local R = Economy.fieldRadius(l.dome, l.land) + 8
	local c = l.center
	local n = math.floor(2 * math.pi * R / 9)
	for k = 0, n - 1 do
		local a1 = k / n * math.pi * 2
		local a2 = (k + 1) / n * math.pi * 2
		local p1 = c + Vector3.new(math.cos(a1) * R, 0, math.sin(a1) * R)
		local p2 = c + Vector3.new(math.cos(a2) * R, 0, math.sin(a2) * R)
		local y1, y2 = Zoo.groundY(p1.X, p1.Z), Zoo.groundY(p2.X, p2.Z)
		p1 = Vector3.new(p1.X, y1, p1.Z)
		p2 = Vector3.new(p2.X, y2, p2.Z)
		local mid = (p1 + p2) / 2
		local len = (p2 - p1).Magnitude
		local wall = part({
			Name = "Fence", Size = Vector3.new(len + 0.2, 3.5, 0.25),
			CFrame = CFrame.lookAt(mid + Vector3.new(0, 1.75, 0), mid + Vector3.new(0, 1.75, 0) + (p2 - p1).Unit) * CFrame.Angles(0, math.rad(90), 0),
			Color = GLOW, Material = Enum.Material.ForceField, CanQuery = false, CastShadow = false,
		})
		wall.Parent = f
		local post = part({ Size = Vector3.new(0.6, 4.4, 0.6), CFrame = CFrame.new(p1 + Vector3.new(0, 2.2, 0)), Color = METAL, Material = Enum.Material.Metal, CanQuery = false })
		post.Parent = f
		if k % 3 == 0 then
			ball(f, p1 + Vector3.new(0, 4.6, 0), 0.8, GLOW, Enum.Material.Neon)
		end
	end
	-- línea brillante en el suelo
	local line = cyl(f, c + Vector3.new(0, 0.05, 0), 0.1, R * 2 + 0.6, GLOW, Enum.Material.Neon)
	line.Transparency = 0.75
	line.Name = "BorderGlow"
end

local function shape(l: Land)
	local r = Economy.DOME[l.dome].radius
	local c = l.center
	l.parts.base.Size = Vector3.new(3, r * 2 + 4, r * 2 + 4)
	l.parts.base.CFrame = disc(c - Vector3.new(0, 1.5, 0))
	l.parts.floor.Size = Vector3.new(0.4, r * 2, r * 2)
	l.parts.floor.CFrame = disc(c + Vector3.new(0, 0.1, 0))
	l.parts.rim.Size = Vector3.new(0.2, r * 2 + 8, r * 2 + 8)
	l.parts.rim.CFrame = disc(c)
	l.parts.dome.Size = Vector3.one * r * 2
	l.parts.dome.CFrame = CFrame.new(c)
	l.signPart.CFrame = CFrame.new(c + Vector3.new(0, r + 6, 0))
	buildDecor(l)
	buildFence(l)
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
	for i = 1, LANDS do
		local a = Zoo.angle(i)
		local cx, cz = math.cos(a) * RING, math.sin(a) * RING
		local gy = Zoo.groundY(cx, cz)
		local center = Vector3.new(cx, gy + 1.4, cz)
		local model = Instance.new("Model")
		model.Name = "Zoo" .. i
		local base = part({ Name = "Base", Shape = Enum.PartType.Cylinder, Color = METAL_DARK, Material = Enum.Material.Metal, CanCollide = true })
		local floor = part({ Name = "Floor", Shape = Enum.PartType.Cylinder, Color = Color3.fromRGB(62, 54, 104), Material = Enum.Material.SmoothPlastic, CanCollide = true })
		local rim = part({ Name = "Rim", Shape = Enum.PartType.Cylinder, Color = GLOW, Material = Enum.Material.Neon })
		local dome = part({
			Name = "Dome", Shape = Enum.PartType.Ball, Color = Color3.fromRGB(150, 170, 255),
			Material = Enum.Material.Glass, Transparency = 0.85, Reflectance = 0.15, CanQuery = false, CastShadow = false,
		})
		for _, p in { base, floor, rim, dome } do
			p.Parent = model
		end
		local signPart = part({ Name = "Sign", Size = Vector3.one, Transparency = 1, CanQuery = false })
		signPart.Parent = model
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromOffset(360, 96)
		bb.LightInfluence = 0
		bb.MaxDistance = 320
		bb.Parent = signPart
		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, 0, 0.6, 0)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(235, 225, 255)
		title.TextStrokeTransparency = 0.3
		title.Text = "Terreno libre"
		title.Parent = bb
		local sub = Instance.new("TextLabel")
		sub.Position = UDim2.fromScale(0, 0.6)
		sub.Size = UDim2.new(1, 0, 0.4, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamBold
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(255, 210, 100)
		sub.TextStrokeTransparency = 0.4
		sub.Text = ""
		sub.Parent = bb
		local function sub_(name: string): Folder
			local f = Instance.new("Folder")
			f.Name = name
			f.Parent = model
			return f
		end
		local l: Land = {
			index = i, model = model, center = center, toHub = Vector3.new(-cx, 0, -cz).Unit, dome = 1, land = 0,
			parts = { dome = dome, floor = floor, rim = rim, base = base },
			decor = sub_("Decor"), fence = sub_("Fence"), padsFolder = sub_("Pads"), petsFolder = sub_("Pets"),
			sign = title, sub = sub, signPart = signPart, owner = nil, pads = {},
		}
		model:SetAttribute("Center", center)
		shape(l)
		model.Parent = folder
		lands[i] = l
	end
	folder.Parent = workspace
end

-- posiciones de los espacios: anillos de adentro hacia afuera
local function padPositions(l: Land, count: number): { CFrame }
	local r = Economy.DOME[l.dome].radius
	local list = {}
	local ringR = 8
	while #list < count and ringR <= r - 4 do
		local n = math.max(4, math.floor(2 * math.pi * ringR / 7))
		for k = 0, n - 1 do
			if #list >= count then
				break
			end
			local a = k / n * math.pi * 2 + ringR * 0.37
			local pos = l.center + Vector3.new(math.cos(a) * ringR, 0.7, math.sin(a) * ringR)
			table.insert(list, CFrame.lookAt(pos, pos + l.toHub))
		end
		ringR += 7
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
			l.sign.Text = "Cúpula de " .. player.DisplayName
			l.model:SetAttribute("OwnerId", player.UserId)
			player:SetAttribute("ZooIndex", l.index)
			local arch = hubArch(l)
			if arch then
				arch.Text = "Cúpula de " .. player.DisplayName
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
	l.sign.Text = "Terreno libre"
	l.sub.Text = ""
	l.model:SetAttribute("OwnerId", nil)
	l.petsFolder:ClearAllChildren()
	l.padsFolder:ClearAllChildren()
	l.dome, l.land = 1, 0
	shape(l)
	local arch = hubArch(l)
	if arch then
		arch.Text = "Terreno libre"
	end
end

local function label(parent: BasePart, text: string, color: Color3, offsetY: number): TextLabel
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(130, 38)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	bb.MaxDistance = 40
	bb.LightInfluence = 0
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.TextScaled = true
	t.TextColor3 = color
	t.TextStrokeTransparency = 0.25
	t.Text = text
	t.Parent = bb
	bb.Parent = parent
	return t
end

local function buildPet(rarity: Rarities.Rarity, mutation: string?, padCF: CFrame): Model?
	local template = ReplicatedStorage.Assets.PetRigs:FindFirstChild(rarity.id) :: Model?
	if not template then
		return nil
	end
	local h = (template:GetAttribute("Height") :: number?) or 3
	local f = PET_HEIGHT / h * (if rarity.tier >= 6 then 1.25 else 1)
	local rig = template:Clone()
	local lift = if FLYERS[rarity.id] then 1.2 else 0
	local root = padCF * CFrame.new(0, lift, 0)
	local body: BasePart? = nil
	for _, p in rig:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest") :: CFrame
			local size = p:GetAttribute("RestSize") :: Vector3
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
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
			light(body, mut.color, 8, 1.2)
		end
	end
	return rig
end

local function buildEgg(rarity: Rarities.Rarity, padCF: CFrame, hatchAt: number): Model
	local m = Instance.new("Model")
	local eggs = ReplicatedStorage.Assets:FindFirstChild("Eggs")
	local template = (eggs and eggs:FindFirstChild(rarity.id)) or ReplicatedStorage.Assets:FindFirstChild("Egg")
	local egg: BasePart
	local height = 2.6 + rarity.tier * 0.12
	if template and template:IsA("BasePart") then
		egg = template:Clone()
		egg.Size = template.Size * (height / template.Size.Y)
	else
		egg = part({ Shape = Enum.PartType.Ball, Size = Vector3.new(height * 0.75, height, height * 0.75), Color = rarity.color, Material = Enum.Material.SmoothPlastic })
	end
	egg.Name = "Egg"
	egg.Anchored = true
	egg.CanCollide = false
	egg.CanQuery = false
	egg.CFrame = padCF * CFrame.new(0, height / 2 + 0.1, 0)
	egg.Parent = m
	light(egg, rarity.color, 9, 1.5)
	local t = label(egg, "Huevo " .. rarity.name, rarity.color, height / 2 + 1.4)
	t.Parent.Size = UDim2.fromOffset(150, 44)
	m.PrimaryPart = egg
	m:SetAttribute("Egg", true)
	m:SetAttribute("HatchAt", hatchAt)
	m:SetAttribute("Rarity", rarity.id)
	m:SetAttribute("BaseCF", egg.CFrame)
	return m
end

-- items: { { id, r, m, slot, egg, hatchAt, hatching } } colocados
function Zoo.render(player: Player, items: { any }, slots: number, cps: number, dome: number, landLevel: number)
	local l = byPlayer[player]
	if not l then
		return
	end
	if l.dome ~= dome or l.land ~= landLevel then
		l.dome, l.land = dome, landLevel
		shape(l)
	end
	l.petsFolder:ClearAllChildren()
	l.padsFolder:ClearAllChildren()
	local pads = padPositions(l, slots)
	l.pads = pads
	local bySlot: { [number]: any } = {}
	for _, it in items do
		if it.slot then
			bySlot[it.slot] = it
		end
	end
	for s, cf in pads do
		local it = bySlot[s]
		local rarity = it and Rarities.byId[it.r]
		local color = if rarity then rarity.color else GLOW
		local pedestal = cyl(l.padsFolder, cf.Position - Vector3.new(0, 0.25, 0), 0.9, 5.4, METAL_DARK, Enum.Material.Metal, true)
		pedestal.Name = "Pedestal"
		local top = cyl(l.padsFolder, cf.Position + Vector3.new(0, 0.25, 0), 0.15, 4.8, color, Enum.Material.Neon)
		top.Name = "Pad"
		top.Transparency = if rarity then 0.15 else 0.65
		top.CanQuery = true
		top:SetAttribute("Slot", s)
		top:SetAttribute("Occupied", it ~= nil)
		top:SetAttribute("ItemName", if it and rarity then (if it.egg then "Huevo " .. rarity.name else rarity.creature) else "")
		if it and rarity then
			if it.egg or it.hatching then
				if not it.hatching then
					local egg = buildEgg(rarity, cf + Vector3.new(0, 0.3, 0), it.hatchAt or 0)
					egg.Name = it.id
					egg.Parent = l.petsFolder
				end
			else
				local rig = buildPet(rarity, it.m, cf + Vector3.new(0, 0.35, 0))
				if rig then
					rig.Name = it.id
					rig.Parent = l.petsFolder
				end
				light(top, rarity.color, 7, 0.8)
			end
		end
	end
	l.sub.Text = string.format("Cúpula nivel %d  •  %s monedas/s", dome, Economy.format(cps))
end

function Zoo.padPosition(player: Player, slot: number): Vector3?
	local l = byPlayer[player]
	local cf = l and l.pads[slot]
	return if cf then cf.Position + Vector3.new(0, 0.5, 0) else nil
end

function Zoo.homeCF(player: Player): CFrame?
	local l = byPlayer[player]
	if not l then
		return nil
	end
	local r = Economy.DOME[l.dome].radius
	local spot = l.center + l.toHub * (r + 10) + Vector3.new(0, 4, 0)
	return CFrame.lookAt(spot, Vector3.new(l.center.X, spot.Y, l.center.Z))
end

export type LandInfo = { center: Vector3, domeRadius: number, landRadius: number, toHub: Vector3 }
function Zoo.landOf(player: Player): LandInfo?
	local l = byPlayer[player]
	if not l then
		return nil
	end
	return { center = l.center, domeRadius = Economy.DOME[l.dome].radius, landRadius = Economy.fieldRadius(l.dome, l.land), toHub = l.toHub }
end

function Zoo.isInLand(player: Player, pos: Vector3): boolean
	local l = byPlayer[player]
	if not l then
		return false
	end
	return Vector3.new(pos.X - l.center.X, 0, pos.Z - l.center.Z).Magnitude <= Economy.fieldRadius(l.dome, l.land) + 20
end

return Zoo
