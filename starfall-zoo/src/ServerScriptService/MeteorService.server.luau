--!strict
-- Starfall Zoo · Meteoritos en la Luna
-- Caída, impacto con cráter real en el terreno, destrucción con el Rompeestrellas e incubación del huevo.
-- El servidor decide todo; el cliente solo dice a qué meteorito dispara.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Rarities = require(Shared:WaitForChild("Rarities"))
local Config = require(Shared:WaitForChild("Config"))
local Eco = require(Shared:WaitForChild("Economy"))
local Economy = require(game:GetService("ServerStorage"):WaitForChild("Modules"):WaitForChild("EconomyService"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local shootRemote = remotes:WaitForChild("Shoot") :: RemoteEvent
local captureResult = remotes:WaitForChild("CaptureResult") :: RemoteEvent
local announce = remotes:WaitForChild("Announce") :: RemoteEvent
local hatchFx = remotes:WaitForChild("HatchFx") :: RemoteEvent
local shotFx = remotes:WaitForChild("ShotFx") :: RemoteEvent
local assets = game:GetService("ServerStorage"):WaitForChild("MeteorAssets")

local terrain = workspace.Terrain
local meteorFolder = workspace:WaitForChild("Meteors") :: Folder
local eggFolder = workspace:WaitForChild("Eggs") :: Folder
local rng = Random.new()
local lastShot: { [Player]: number } = {}
local damageBy: { [Model]: { [Player]: number } } = {}
local restoreFor: { [Model]: () -> () } = {}
local stormUntil = 0

local ROCK_COLOR = Color3.fromRGB(58, 54, 62)
local FIRE_COLOR = Color3.fromRGB(255, 140, 50)
local DUST_COLOR = Color3.fromRGB(175, 172, 180)
local MOON_ROCK = Color3.fromRGB(135, 135, 142)
local LASER_COLOR = Color3.fromRGB(90, 230, 255)
-- Mientras cae, todo meteorito se ve igual (bola de fuego): la rareza se revela al tocar el suelo
local FALL_COLOR = Color3.fromRGB(255, 165, 90)
local FALL_TRAIL = ColorSequence.new(Color3.fromRGB(255, 245, 220), FIRE_COLOR)
local TOOL_NAME = "Rompeestrellas"

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { terrain, workspace:WaitForChild("Moon"):WaitForChild("Floor") }

-- ===== Jugadores =====
local function onPlayerAdded(player: Player)
	-- Herramientas de prueba solo para el creador del juego o en Studio
	if RunService:IsStudio() or (game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId) then
		player:SetAttribute("IsDev", true)
	end

	-- Equipar el Rompeestrellas al aparecer
	player.CharacterAdded:Connect(function(character)
		local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
		local backpack = player:WaitForChild("Backpack", 5)
		local tool = backpack and backpack:WaitForChild(TOOL_NAME, 5) :: Tool?
		if humanoid and tool and tool.Parent == backpack then
			humanoid:EquipTool(tool)
		end
	end)
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in Players:GetPlayers() do
	onPlayerAdded(p)
end

Players.PlayerRemoving:Connect(function(player)
	lastShot[player] = nil
	for _, t in damageBy do
		t[player] = nil
	end
end)

-- ===== Utilidades =====
local function newPart(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function rarityColors(rarity: Rarities.Rarity): ColorSequence
	if rarity.id == "Cosmic" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
			ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 220, 60)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 255, 140)),
			ColorSequenceKeypoint.new(0.75, Color3.fromRGB(80, 160, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 90, 255)),
		})
	end
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, rarity.color),
		ColorSequenceKeypoint.new(0.6, rarity.color:Lerp(FIRE_COLOR, 0.5)),
		ColorSequenceKeypoint.new(1, FIRE_COLOR),
	})
end

local function sizeFor(rarity: Rarities.Rarity): number
	return Config.METEOR_BASE_SIZE + rarity.tier * Config.METEOR_SIZE_PER_TIER
end

local function groundY(x: number, z: number): number
	local hit = workspace:Raycast(Vector3.new(x, 400, z), Vector3.new(0, -800, 0), groundParams)
	return if hit then hit.Position.Y else 0
end

type EmitOptions = {
	colors: ColorSequence,
	amount: number,
	speed: NumberRange,
	size: NumberSequence,
	lifetime: NumberRange,
	drag: number?,
	light: number?,
	transparency: NumberSequence?,
	acceleration: Vector3?,
	spread: number?,
}

local function emitAt(position: Vector3, o: EmitOptions)
	local anchor = newPart({ Transparency = 1, Size = Vector3.one, Position = position })
	local attachment = Instance.new("Attachment")
	attachment.Parent = anchor
	local e = Instance.new("ParticleEmitter")
	e.Color = o.colors
	e.Speed = o.speed
	e.Size = o.size
	e.Lifetime = o.lifetime
	e.Drag = o.drag or 0
	e.LightEmission = o.light or 1
	e.Transparency = o.transparency or NumberSequence.new(0, 1)
	e.Acceleration = o.acceleration or Vector3.zero
	local spread = o.spread or 180
	e.SpreadAngle = Vector2.new(spread, spread)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Rotation = NumberRange.new(0, 360)
	e.Enabled = false
	e.Parent = attachment
	anchor.Parent = workspace
	e:Emit(o.amount)
	Debris:AddItem(anchor, o.lifetime.Max + 0.5)
end

local function sparks(position: Vector3, colors: ColorSequence, amount: number, speed: number)
	emitAt(position, {
		colors = colors,
		amount = amount,
		speed = NumberRange.new(speed * 0.5, speed),
		size = NumberSequence.new(1.2, 0),
		lifetime = NumberRange.new(0.5, 1.1),
		drag = 2,
		acceleration = Vector3.new(0, -20, 0),
	})
end

local function dust(position: Vector3, amount: number, size: number)
	emitAt(position, {
		colors = ColorSequence.new(DUST_COLOR),
		amount = amount,
		speed = NumberRange.new(10, 35),
		size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.3),
			NumberSequenceKeypoint.new(1, size),
		}),
		lifetime = NumberRange.new(1.5, 3),
		drag = 2.5,
		light = 0,
		transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		}),
		acceleration = Vector3.new(0, 3, 0),
		spread = 80,
	})
end

local function expandRing(position: Vector3, color: Color3, fromSize: number, toSize: number, duration: number, material: Enum.Material?)
	local ring = newPart({
		Shape = Enum.PartType.Cylinder,
		Material = material or Enum.Material.Neon,
		Color = color,
		Transparency = 0.15,
		Size = Vector3.new(0.4, fromSize, fromSize),
		CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
	})
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(duration, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, toSize, toSize),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, duration + 0.1)
end

local function flashSphere(position: Vector3, color: Color3, fromSize: number, toSize: number, duration: number)
	local ball = newPart({
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = 0,
		Size = Vector3.one * fromSize,
		Position = position,
	})
	ball.Parent = workspace
	TweenService:Create(ball, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * toSize,
		Transparency = 1,
	}):Play()
	Debris:AddItem(ball, duration + 0.1)
end

local function pillar(position: Vector3, color: Color3, height: number, width: number, duration: number)
	local p = newPart({
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = color,
		Transparency = 0.1,
		Size = Vector3.new(height, width, width),
		CFrame = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	})
	p.Parent = workspace
	TweenService:Create(p, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(height, width * 4, width * 4),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, duration + 0.1)
end

local function flingRocks(position: Vector3, count: number, power: number, color: Color3, minSize: number, maxSize: number)
	for _ = 1, count do
		local s = rng:NextNumber(minSize, maxSize) * 0.55
		local p = Instance.new("Part")
		p.Size = Vector3.new(s, s, s) -- cubitos, estilo Roblox
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.Color = color
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.CFrame = CFrame.new(position + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(1, 3), rng:NextNumber(-2, 2)))
			* CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		p.Parent = workspace
		local dir = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.7, 1.5), rng:NextNumber(-1, 1)).Unit
		p.AssemblyLinearVelocity = dir * power * rng:NextNumber(0.6, 1.2)
		p.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-12, 12), rng:NextNumber(-12, 12), rng:NextNumber(-12, 12))
		Debris:AddItem(p, rng:NextNumber(1.6, 2.6))
	end
end

local function laser(from: Vector3, to: Vector3)
	local len = (to - from).Magnitude
	if len < 0.1 then
		return
	end
	local beam = newPart({
		Material = Enum.Material.Neon,
		Color = LASER_COLOR,
		Size = Vector3.new(0.4, 0.4, len),
		CFrame = CFrame.lookAt((from + to) / 2, to),
	})
	beam.Parent = workspace
	TweenService:Create(beam, TweenInfo.new(0.15), { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) }):Play()
	Debris:AddItem(beam, 0.2)
end

-- ===== Cráter real en el terreno =====
-- Guarda el terreno original y devuelve una función para restaurarlo.
-- Saca a los jugadores que quedaron enterrados (o dentro de la roca) y los pone sobre el suelo
local function unstickPlayers(center: Vector3, radius: number)
	local Players = game:GetService("Players")
	for _, plr in Players:GetPlayers() do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp then
			continue
		end
		local flat = Vector3.new(hrp.Position.X - center.X, 0, hrp.Position.Z - center.Z)
		if flat.Magnitude > radius then
			continue
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { terrain, workspace:WaitForChild("Moon"):WaitForChild("Floor") }
		local hit = workspace:Raycast(Vector3.new(hrp.Position.X, center.Y + radius + 60, hrp.Position.Z), Vector3.new(0, -(radius * 2 + 140), 0), params)
		if hit and hit.Position.Y > hrp.Position.Y - 3.2 then
			hrp.AssemblyLinearVelocity = Vector3.zero
			char:PivotTo(CFrame.new(hit.Position + Vector3.new(0, 3.5, 0)) * hrp.CFrame.Rotation)
		end
	end
end

-- Copia limpia del suelo de cada zona (terrenos y centro), tomada antes del primer cráter.
-- Así un cráter siempre se repara al suelo original, aunque se haya solapado con otro.
type Pristine = { min: Vector3, max: Vector3, mats: any, occs: any }
local pristine: { [string]: Pristine } = {}
local PRISTINE_Y0, PRISTINE_Y1 = -48, 48
local TILE = 200
local function zoneOf(pos: Vector3): (string?, Vector3?, number?)
	local tx, tz = math.floor(pos.X / TILE), math.floor(pos.Z / TILE)
	return tx .. "_" .. tz, Vector3.new(tx * TILE + TILE / 2, 0, tz * TILE + TILE / 2), TILE / 2 + 64
end
local function pristineFor(pos: Vector3): Pristine?
	local key, c, half = zoneOf(pos)
	if not key or not c or not half then
		return nil
	end
	local z = pristine[key]
	if not z then
		local region = Region3.new(
			Vector3.new(c.X - half, PRISTINE_Y0, c.Z - half),
			Vector3.new(c.X + half, PRISTINE_Y1, c.Z + half)
		):ExpandToGrid(4)
		local mats, occs = terrain:ReadVoxels(region, 4)
		local p = region.CFrame.Position
		z = { min = p - region.Size / 2, max = p + region.Size / 2, mats = mats, occs = occs }
		pristine[key] = z
	end
	return z
end
local function pristineVoxels(region: Region3): (any, any)
	local rmin = region.CFrame.Position - region.Size / 2
	local rmax = region.CFrame.Position + region.Size / 2
	local z = pristineFor(region.CFrame.Position)
	if not z or rmin.X < z.min.X or rmin.Y < z.min.Y or rmin.Z < z.min.Z or rmax.X > z.max.X or rmax.Y > z.max.Y or rmax.Z > z.max.Z then
		return nil, nil
	end
	local ox = math.floor((rmin.X - z.min.X) / 4 + 0.5)
	local oy = math.floor((rmin.Y - z.min.Y) / 4 + 0.5)
	local oz = math.floor((rmin.Z - z.min.Z) / 4 + 0.5)
	local nx = math.floor(region.Size.X / 4 + 0.5)
	local ny = math.floor(region.Size.Y / 4 + 0.5)
	local nz = math.floor(region.Size.Z / 4 + 0.5)
	local mats, occs = {}, {}
	for x = 1, nx do
		local mx, ox2 = {}, {}
		local srcM, srcO = z.mats[x + ox], z.occs[x + ox]
		for y = 1, ny do
			local my, oyy = {}, {}
			local sm, so = srcM[y + oy], srcO[y + oy]
			for zz = 1, nz do
				my[zz] = sm[zz + oz]
				oyy[zz] = so[zz + oz]
			end
			mx[y], ox2[y] = my, oyy
		end
		mats[x], occs[x] = mx, ox2
	end
	return mats, occs
end

local activeCraters: { [any]: { c: Vector3, r: number } } = {}

local CRATER_RIM = { Color3.fromRGB(112, 98, 180), Color3.fromRGB(124, 110, 192), Color3.fromRGB(102, 88, 168) }

-- Cráter de bloques (estilo Roblox): fondo hundido en dos escalones y un borde de cubos que
-- salta del piso. Se va hundiendo solo cuando ya no hay meteorito adentro.
local function carveCrater(center: Vector3, radius: number): () -> ()
	local pad = radius * 0.4 + 4
	local key = {}
	activeCraters[key] = { c = center, r = radius + pad }
	local model = Instance.new("Model")
	model.Name = "Crater"
	local y = center.Y
	local function blk(cf: CFrame, size: Vector3, col: Color3): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Plastic
		p.TopSurface = Enum.SurfaceType.Studs
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Size = size
		p.CFrame = cf
		p.Color = col
		p.Parent = model
		return p
	end
	local rot = rng:NextNumber(0, math.pi / 2)
	blk(CFrame.new(center.X, y + 0.07, center.Z) * CFrame.Angles(0, rot, 0), Vector3.new(radius * 1.75, 0.14, radius * 1.75), Color3.fromRGB(80, 68, 145))
	blk(CFrame.new(center.X, y + 0.12, center.Z) * CFrame.Angles(0, rot + math.pi / 4, 0), Vector3.new(radius * 1.15, 0.14, radius * 1.15), Color3.fromRGB(56, 46, 110))
	local count = math.clamp(math.floor(radius * 1.2), 10, 30)
	local rims = {}
	for i = 0, count - 1 do
		local a = i / count * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local s = math.clamp(radius * rng:NextNumber(0.18, 0.28), 2, 5.5)
		local h = math.clamp(s * rng:NextNumber(0.6, 1.3), 1.5, 5)
		local p = Vector3.new(center.X + math.cos(a) * radius * 0.95, y + h / 2 - 0.3, center.Z + math.sin(a) * radius * 0.95)
		local target = CFrame.new(p) * CFrame.Angles(0, -a + rng:NextNumber(-0.25, 0.25), 0)
		local b = blk(target - Vector3.new(0, h, 0), Vector3.new(s, h, s * rng:NextNumber(0.8, 1.2)), CRATER_RIM[rng:NextInteger(1, #CRATER_RIM)])
		table.insert(rims, { b, target })
	end
	for _ = 1, math.clamp(math.floor(radius * 0.6), 4, 14) do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = radius * rng:NextNumber(1.05, 1.5)
		local s = rng:NextNumber(0.8, 2)
		blk(CFrame.new(center.X + math.cos(a) * d, y + s / 2, center.Z + math.sin(a) * d) * CFrame.Angles(0, rng:NextNumber(0, 3), 0), Vector3.new(s, s, s), CRATER_RIM[rng:NextInteger(1, #CRATER_RIM)])
	end
	model.Parent = workspace
	for k, r in rims do
		TweenService:Create(r[1], TweenInfo.new(0.28 + (k % 5) * 0.04, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { CFrame = r[2] }):Play()
	end

	return function()
		-- No tapar un meteorito que cayó dentro de este cráter: esperar a que lo rompan
		local t0 = os.clock()
		while os.clock() - t0 < 180 do
			local busy = false
			for _, m in meteorFolder:GetChildren() do
				local tg = m:GetAttribute("Target")
				if m:GetAttribute("Broken") ~= true and typeof(tg) == "Vector3" and Vector3.new(tg.X - center.X, 0, tg.Z - center.Z).Magnitude < radius + pad + ((m:GetAttribute("Size") :: number?) or 10) then
					busy = true
					break
				end
			end
			if not busy then
				break
			end
			task.wait(1.5)
		end
		activeCraters[key] = nil
		for _, p in model:GetChildren() do
			if p:IsA("BasePart") then
				TweenService:Create(p, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
					CFrame = p.CFrame - Vector3.new(0, p.Size.Y + 0.5, 0), Transparency = 1,
				}):Play()
			end
		end
		task.delay(0.9, function()
			model:Destroy()
		end)
	end
end

-- ===== Diseño del meteorito =====
local function buildMeteor(rarity: Rarities.Rarity, landing: Vector3, ground: Vector3, startPos: Vector3, size: number): (Model, Part)
	local model = Instance.new("Model")
	model.Name = "Meteor"
	model:SetAttribute("Rarity", rarity.id)
	model:SetAttribute("Landed", false)
	model:SetAttribute("Target", ground)
	model:SetAttribute("Size", size)
	local hits = Eco.meteorHP(rarity.tier)
	model:SetAttribute("HP", hits)
	model:SetAttribute("MaxHP", hits)

	local core = newPart({
		Name = "Core",
		Shape = Enum.PartType.Ball,
		Material = Enum.Material.Neon,
		Color = FALL_COLOR,
		Size = Vector3.one * size * 0.85,
		CFrame = CFrame.new(startPos),
	})
	core.CanQuery = true -- para que el arma lo pueda apuntar
	core.Parent = model
	model.PrimaryPart = core

	-- Placas de roca repartidas alrededor del núcleo; la luz se asoma por las grietas
	local shardTemplate = assets:FindFirstChild("Shard") :: MeshPart?
	local function attach(part: BasePart, cf: CFrame)
		part.Anchored = false
		part.Massless = true
		part.CanCollide = false
		part.CanQuery = true
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = cf
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	local giantish = size >= 30
	local n = if giantish then 7 else 10
	for i = 1, n do
		local y = 1 - 2 * (i - 0.5) / n
		local r = math.sqrt(1 - y * y)
		local phi = i * 2.39996
		local dir = Vector3.new(math.cos(phi) * r, y, math.sin(phi) * r)
		local chunk: BasePart
		if shardTemplate then
			local k = size * (if giantish then 0.42 else 0.62) / shardTemplate.Size.Y * rng:NextNumber(0.85, 1.15)
			local mp = shardTemplate:Clone()
			mp.Size = shardTemplate.Size * k
			chunk = mp
		else
			local s = size * rng:NextNumber(0.36, 0.48)
			chunk = newPart({ Material = Enum.Material.Basalt, Color = ROCK_COLOR, Size = Vector3.new(s, s * 0.8, s * 0.6) })
		end
		chunk.Name = "Rock"
		attach(chunk, CFrame.lookAt(core.Position, core.Position + dir) * CFrame.Angles(0, 0, rng:NextNumber(0, 6.28)) * CFrame.new(0, 0, -size * 0.36))
	end

	-- (los cristales y el aura de la rareza aparecen al caer: revealRarity)
	local crystalTemplate = nil :: MeshPart?
	if crystalTemplate and rarity.tier >= 3 then
		local count = math.min(rarity.tier - 1, 7)
		for i = 1, count do
			local y = 1 - 2 * (i - 0.5) / count
			local r = math.sqrt(1 - y * y)
			local phi = i * 2.39996 + 1.2
			local dir = Vector3.new(math.cos(phi) * r, y * 0.8 + 0.2, math.sin(phi) * r).Unit
			local crystal = crystalTemplate:Clone()
			local k = size * rng:NextNumber(0.32, 0.45) / crystalTemplate.Size.Y
			crystal.Size = crystalTemplate.Size * k
			crystal.TextureID = ""
			crystal.Color = rarity.color
			crystal.Material = if rarity.tier >= 5 then Enum.Material.Neon else Enum.Material.Glass
			crystal.Transparency = if rarity.tier >= 5 then 0 else 0.1
			crystal.Name = "Rock"
			local pos = core.Position + dir * (size * 0.36 + crystal.Size.Y * 0.3)
			attach(crystal, CFrame.lookAt(pos, pos + dir) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		end
	end

	-- Aura de energía para Épica o más (al caer)
	if false then
		local aura = newPart({
			Name = "Aura",
			Shape = Enum.PartType.Ball,
			Material = Enum.Material.Neon,
			Color = rarity.color,
			Transparency = 0.95,
			Size = Vector3.one * size * 1.2,
		})
		aura.Anchored = false
		aura.Massless = true
		aura.CFrame = core.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = aura
		weld.Parent = aura
		aura.Parent = model
		TweenService:Create(aura, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.88 }):Play()
	end

	local colors = rarityColors(rarity)

	local fire = Instance.new("Fire")
	fire.Color = FALL_COLOR
	fire.SecondaryColor = FIRE_COLOR
	fire.Size = math.min(30, size * 1.6)
	fire.Heat = 25
	fire.Parent = core

	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(210, 200, 190)
	smoke.Opacity = 0.06
	smoke.Size = math.min(100, size * 1.5)
	smoke.RiseVelocity = 2
	smoke.Parent = core

	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, size / 2, 0)
	a0.Parent = core
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -size / 2, 0)
	a1.Parent = core
	local trail = Instance.new("Trail")
	trail.Name = "Trail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = FALL_TRAIL
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Lifetime = 1 + rarity.tier * 0.12
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.05, 1)
	trail.Parent = core

	local light = Instance.new("PointLight")
	light.Color = FALL_COLOR
	light.Range = math.min(40, size * 2)
	light.Brightness = 1.5 + rarity.tier * 0.2
	light.Parent = core

	local center = Instance.new("Attachment")
	center.Parent = core
	local glitter = Instance.new("ParticleEmitter")
	glitter.Name = "Sparkles"
	glitter.Color = colors
	glitter.LightEmission = 1
	glitter.Size = NumberSequence.new(0.8, 0)
	glitter.Speed = NumberRange.new(3, 8)
	glitter.SpreadAngle = Vector2.new(180, 180)
	glitter.Acceleration = Vector3.new(0, 5, 0)
	glitter.Lifetime = NumberRange.new(0.8, 1.6)
	glitter.Rate = 4 + rarity.tier * 4
	glitter.Enabled = false
	glitter.Parent = center

	-- Aviso en el suelo: un anillo que pulsa donde va a caer
	local craterRadius = size * Config.CRATER_SCALE
	local marker = newPart({
		Name = "Marker",
		Shape = Enum.PartType.Cylinder,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 225, 190),
		Transparency = 0.4,
		Size = Vector3.new(0.2, craterRadius * 2, craterRadius * 2),
		CFrame = CFrame.new(ground + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
	})
	marker.Parent = model
	TweenService:Create(marker, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
		Transparency = 0.85,
	}):Play()

	if false then
		local beam = newPart({
			Name = "Beam",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = rarity.color,
			Transparency = 0.5,
			Size = Vector3.new(Config.SPAWN_HEIGHT, 4, 4),
			CFrame = CFrame.new(ground + Vector3.new(0, Config.SPAWN_HEIGHT / 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		})
		beam.Parent = model
	end

	-- Barra de golpes (aparece al caer)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HPGui"
	gui.Size = UDim2.fromOffset(200, 46)
	gui.StudsOffset = Vector3.new(0, size * 0.75, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 120
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0.55, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.TextColor3 = rarity.color
	label.TextStrokeTransparency = 0.2
	label.Text = rarity.name
	label.Parent = gui
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.1, 0.65)
	back.Size = UDim2.fromScale(0.8, 0.25)
	back.BackgroundColor3 = Color3.fromRGB(20, 18, 40)
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = back
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = rarity.color
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill
	fill.Parent = back
	back.Parent = gui
	gui.Parent = core

	return model, core
end

-- ===== Revelar la rareza al caer =====
-- Color del núcleo, cristales, aura, anillos y (desde Legendaria) una columna de luz que se ve de lejos.
local function revealRarity(model: Model, core: Part, rarity: Rarities.Rarity, size: number)
	core.Color = rarity.color
	local fire = core:FindFirstChildOfClass("Fire")
	if fire then
		fire.Color = rarity.color
	end
	local light = core:FindFirstChildOfClass("PointLight")
	if light then
		light.Color = rarity.color
	end
	local function attach(part: BasePart, cf: CFrame)
		part.Anchored = false
		part.Massless = true
		part.CanCollide = false
		part.CanQuery = true
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = cf
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = part
		weld.Parent = part
		part.Parent = model
	end
	local crystalTemplate = assets:FindFirstChild("Crystal") :: MeshPart?
	if crystalTemplate and rarity.tier >= 2 then
		local count = math.min(rarity.tier, 9)
		for i = 1, count do
			local y = 1 - 2 * (i - 0.5) / count
			local r = math.sqrt(1 - y * y)
			local phi = i * 2.39996 + 1.2
			local dir = Vector3.new(math.cos(phi) * r, y * 0.8 + 0.2, math.sin(phi) * r).Unit
			local crystal = crystalTemplate:Clone()
			local k = size * rng:NextNumber(0.32, 0.45) / crystalTemplate.Size.Y * (if size >= 30 then 0.6 else 1)
			crystal.Size = crystalTemplate.Size * k
			crystal.TextureID = ""
			crystal.Color = rarity.color
			crystal.Material = if rarity.tier >= 4 then Enum.Material.Neon else Enum.Material.Glass
			crystal.Transparency = if rarity.tier >= 4 then 0 else 0.1
			crystal.Name = "Rock"
			local pos = core.Position + dir * (size * 0.36 + crystal.Size.Y * 0.3)
			attach(crystal, CFrame.lookAt(pos, pos + dir) * CFrame.Angles(-math.pi / 2, 0, 0) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
		end
	end
	if rarity.tier >= 4 then
		local aura = newPart({
			Name = "Aura", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = rarity.color,
			Transparency = 0.93, Size = Vector3.one * size * 1.25,
		})
		aura.Anchored = false
		aura.Massless = true
		aura.CFrame = core.CFrame
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = aura
		weld.Parent = aura
		aura.Parent = model
		TweenService:Create(aura, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.84 }):Play()
		-- anillos inclinados alrededor (dos desde Celestial)
		for k = 1, (if rarity.tier >= 7 then 2 else 1) do
			local d = size * (1.45 + k * 0.3)
			local ring = newPart({
				Name = "Ring", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = rarity.color,
				Transparency = 0.3, Size = Vector3.new(0.3, d, d),
			})
			ring.CFrame = CFrame.new(core.Position) * CFrame.Angles(0, k * 1.3, 0) * CFrame.Angles(0, 0, math.rad(90) + (if k == 1 then 0.45 else -0.6))
			ring.Parent = model
			TweenService:Create(ring, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.7 }):Play()
		end
	end
	if rarity.tier >= 5 then
		local col = newPart({
			Name = "LightColumn", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = rarity.color,
			Transparency = 0.55, Size = Vector3.new(240, math.max(2, size * 0.25), math.max(2, size * 0.25)),
		})
		col.CFrame = CFrame.new(core.Position + Vector3.new(0, 120, 0)) * CFrame.Angles(0, 0, math.rad(90))
		col.Parent = model
		TweenService:Create(col, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.8 }):Play()
	end
end

-- ===== Impacto =====
local function impact(model: Model, core: Part, rarity: Rarities.Rarity, size: number, ground: Vector3)
	local craterRadius = size * Config.CRATER_SCALE
	revealRarity(model, core, rarity, size)
	if rarity.tier >= Config.ANNOUNCE_TIER and not model:GetAttribute("Giant") then
		announce:FireAllClients(string.format("¡Cayó un meteorito de rareza %s! Busca la columna de luz", rarity.name), rarity.id)
	end
	restoreFor[model] = carveCrater(ground, craterRadius)
	model:SetAttribute("Landed", true)

	local tier = rarity.tier
	local colors = rarityColors(rarity)
	local big = tier >= Config.ANNOUNCE_TIER

	flashSphere(ground, Color3.new(1, 1, 1), size, size * 3 + tier * 3, 0.25)
	flashSphere(ground, rarity.color, size, size * 4.5 + tier * 4, 0.6)
	expandRing(ground + Vector3.new(0, 1, 0), rarity.color, size, craterRadius * 5 + tier * 6, 0.7)
	expandRing(ground + Vector3.new(0, 0.5, 0), DUST_COLOR, size, craterRadius * 3, 1.4, Enum.Material.SmoothPlastic)
	dust(ground + Vector3.new(0, 2, 0), 35 + tier * 8, size * 1.4)
	sparks(ground + Vector3.new(0, 2, 0), colors, 40 + tier * 15, 45 + tier * 6)
	flingRocks(ground, 6 + tier, 45 + tier * 6, CRATER_RIM[1], 0.8, 2.6)

	if big then
		pillar(ground, rarity.color, 400, size * 0.8, 1.4)
		task.delay(0.25, function()
			expandRing(ground + Vector3.new(0, 2, 0), rarity.color, size * 2, craterRadius * 9, 1.1)
			sparks(ground + Vector3.new(0, 4, 0), colors, 80, 70)
		end)
	end

	local trail = core:FindFirstChild("Trail") :: Trail?
	if trail then
		trail.Enabled = false
	end
	local fire = core:FindFirstChildOfClass("Fire")
	if fire then
		fire.Size = math.min(30, size * 0.6)
		fire.Heat = 6
	end
	local smoke = core:FindFirstChildOfClass("Smoke")
	if smoke then
		smoke.Opacity = 0.08
		smoke.RiseVelocity = 4
	end
	local glitter = core:FindFirstChild("Sparkles", true) :: ParticleEmitter?
	if glitter then
		glitter.Enabled = true
	end
	for _, name in { "Beam", "Marker" } do
		local x = model:FindFirstChild(name)
		if x then
			x:Destroy()
		end
	end
	local light = core:FindFirstChildOfClass("PointLight")
	if light then
		TweenService:Create(light, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Brightness = light.Brightness * 0.4,
		}):Play()
	end
	local gui = core:FindFirstChild("HPGui") :: BillboardGui?
	if gui then
		gui.Enabled = true
	end
end

local eggToPlayer: (Rarities.Rarity, Vector3, Player?) -> ()
-- ===== Huevo e incubación =====
local function hatch(rarity: Rarities.Rarity, position: Vector3, owner: Player?, restore: (() -> ())?)
	local colors = rarityColors(rarity)
	flashSphere(position, Color3.new(1, 1, 1), 3, 14 + rarity.tier * 2, 0.35)
	sparks(position, colors, 50 + rarity.tier * 15, 40)
	expandRing(position - Vector3.new(0, 2.5, 0), rarity.color, 4, 30 + rarity.tier * 4, 0.6)
	flingRocks(position, 10, 30, rarity.color:Lerp(Color3.new(1, 1, 1), 0.6), 0.4, 1)

	local mutation: string? = nil
	if owner and owner.Parent then
		mutation = Economy.onCapture(owner, rarity.id)
	end
	hatchFx:FireAllClients(rarity.id, position, if owner then owner.DisplayName else "", if owner then owner.UserId else 0, mutation)

	if owner and owner.Parent then
		captureResult:FireClient(owner, true, rarity.id, position)
		local mut = mutation and Eco.MUT_BY_ID[mutation]
		if rarity.tier >= Config.ANNOUNCE_TIER or (mut and rarity.tier >= 3) then
			announce:FireAllClients(string.format("%s consiguió a %s%s (%s)", owner.DisplayName, if mut then mut.name .. " " else "", rarity.creature, rarity.name), rarity.id)
		end
	end

	if restore then
		task.delay(Config.CRATER_RESTORE_AFTER, restore)
	end
end

local function incubate(rarity: Rarities.Rarity, ground: Vector3, owner: Player?, restore: (() -> ())?, emergeFrom: Vector3?)
	local eggFolder2 = assets:FindFirstChild("Eggs")
	local eggTemplate = ((eggFolder2 and eggFolder2:FindFirstChild(rarity.id)) or assets:FindFirstChild("Egg")) :: MeshPart?
	local egg: BasePart
	local aura: BasePart
	local eggSize: Vector3
	local function decor(p: BasePart)
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
	if eggTemplate then
		-- Más grande cuanto más raro
		eggSize = eggTemplate.Size * ((4.2 + rarity.tier * 0.3) / eggTemplate.Size.Y)
		local e = eggTemplate:Clone()
		e.Name = "Egg"
		decor(e)
		egg = e
		local a = eggTemplate:Clone()
		a.Name = "Aura"
		a.TextureID = ""
		a.Material = Enum.Material.Neon
		a.Color = rarity.color
		a.Transparency = 0.88
		decor(a)
		aura = a
	else
		eggSize = Vector3.new(2.8, 3.6, 2.8)
		egg = newPart({ Name = "Egg", Shape = Enum.PartType.Ball, Material = Enum.Material.SmoothPlastic, Color = rarity.color:Lerp(Color3.new(1, 1, 1), 0.55), Size = eggSize })
		aura = newPart({ Name = "Aura", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = rarity.color, Transparency = 0.7, Size = eggSize * 1.2 })
	end

	local light = Instance.new("PointLight")
	light.Color = rarity.color
	light.Range = 18
	light.Brightness = 2
	light.Parent = egg

	local att = Instance.new("Attachment")
	att.Parent = egg
	local glitter = Instance.new("ParticleEmitter")
	glitter.Color = rarityColors(rarity)
	glitter.LightEmission = 1
	glitter.Size = NumberSequence.new(0.5, 0)
	glitter.Speed = NumberRange.new(1, 3)
	glitter.SpreadAngle = Vector2.new(180, 180)
	glitter.Lifetime = NumberRange.new(0.6, 1.2)
	glitter.Rate = 10 + rarity.tier * 4
	glitter.Parent = att

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 56)
	gui.StudsOffset = Vector3.new(0, 3.6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 150
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.55, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextScaled = true
	title.TextColor3 = rarity.color
	title.TextStrokeTransparency = 0.2
	title.Text = if owner then string.format("Huevo de %s", owner.DisplayName) else "Huevo"
	title.Parent = gui
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.1, 0.68)
	back.Size = UDim2.fromScale(0.8, 0.22)
	back.BackgroundColor3 = Color3.fromRGB(20, 18, 40)
	local bc = Instance.new("UICorner")
	bc.CornerRadius = UDim.new(1, 0)
	bc.Parent = back
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = rarity.color
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(1, 0)
	fc.Parent = fill
	fill.Parent = back
	back.Parent = gui
	gui.Parent = egg

	local base = ground + Vector3.new(0, 2 + eggSize.Y * 0.5, 0)
	local from = emergeFrom or base
	gui.StudsOffset = Vector3.new(0, eggSize.Y * 0.5 + 1.8, 0)
	egg.Size = eggSize * 0.2
	aura.Size = eggSize * 0.25
	egg.CFrame = CFrame.new(from)
	aura.CFrame = egg.CFrame
	egg.Parent = eggFolder
	aura.Parent = eggFolder

	local duration = Config.INCUBATE_BASE + Config.INCUBATE_PER_TIER * rarity.tier
	TweenService:Create(fill, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 1) }):Play()

	-- Flota, gira y tiembla cada vez más fuerte hasta romperse
	local t = 0
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		local k = math.min(t / duration, 1)
		-- Sale del núcleo: crece con rebote y sube girando hasta flotar sobre el cráter
		local emerge = math.min(t / 0.9, 1)
		local e = 1 - (1 - emerge) ^ 3
		local grow = if emerge < 1 then 0.2 + 0.8 * e + 0.15 * math.sin(e * math.pi) else 1
		egg.Size = eggSize * grow
		aura.Size = eggSize * 1.1 * grow
		local wobble = math.sin(t * (6 + k * 34)) * (0.04 + k * 0.3)
		local pos = from:Lerp(base, e) + Vector3.new(0, math.sin(t * 2) * 0.4 * e, 0)
		local cf = CFrame.new(pos) * CFrame.Angles(0, t * (1.2 + k * 3) + (1 - e) * 8, wobble)
		egg.CFrame = cf
		aura.CFrame = cf
		aura.Transparency = 0.92 - 0.22 * math.abs(math.sin(t * (2.5 + k * 12)))
		light.Brightness = 2 + k * 4
		if t >= duration then
			conn:Disconnect()
			local pos = egg.Position
			egg:Destroy()
			aura:Destroy()
			hatch(rarity, pos, owner, restore)
		end
	end)
end

-- El huevo sale del meteorito, sube girando y vuela hasta el jugador: va a su mochila
eggToPlayer = function(rarity: Rarities.Rarity, from: Vector3, owner: Player?)
	local eggFolder2 = assets:FindFirstChild("Eggs")
	local template = ((eggFolder2 and eggFolder2:FindFirstChild(rarity.id)) or assets:FindFirstChild("Egg")) :: BasePart?
	local egg: BasePart
	local baseSize: Vector3
	if template then
		egg = template:Clone()
		baseSize = template.Size * ((3 + rarity.tier * 0.25) / template.Size.Y)
	else
		egg = newPart({ Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = rarity.color })
		baseSize = Vector3.new(2.4, 3, 2.4)
	end
	egg.Size = baseSize
	egg.Anchored = true
	egg.CanCollide = false
	egg.CanQuery = false
	egg.CFrame = CFrame.new(from)
	egg.Parent = workspace
	local light = Instance.new("PointLight")
	light.Color = rarity.color
	light.Range = 14
	light.Brightness = 3
	light.Parent = egg
	flashSphere(from, Color3.new(1, 1, 1), 2, 10 + rarity.tier * 2, 0.3)
	sparks(from, rarityColors(rarity), 40 + rarity.tier * 10, 35)
	local peak = from + Vector3.new(0, 7 + rarity.tier * 0.6, 0)
	local t0 = os.clock()
	local rise = 0.7 + rarity.tier * 0.08
	local fly = 0.55
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		local t = os.clock() - t0
		local root = owner and owner.Character and owner.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if t < rise then
			local e = 1 - (1 - t / rise) ^ 3
			egg.CFrame = CFrame.new(from:Lerp(peak, e)) * CFrame.Angles(0, t * 9, math.sin(t * 14) * 0.2)
			return
		end
		local k = math.min((t - rise) / fly, 1)
		local target = if root then root.Position else peak
		local pos = peak:Lerp(target, k * k) + Vector3.new(0, math.sin(k * math.pi) * 4, 0)
		egg.Size = baseSize * (1 - 0.6 * k)
		egg.CFrame = CFrame.new(pos) * CFrame.Angles(0, t * 14, 0)
		if k >= 1 then
			conn:Disconnect()
			flashSphere(pos, rarity.color, 1, 6, 0.25)
			egg:Destroy()
			if owner and owner.Parent then
				Economy.giveEgg(owner, rarity.id)
				captureResult:FireClient(owner, true, rarity.id, pos)
				if rarity.tier >= Config.ANNOUNCE_TIER then
					announce:FireAllClients(string.format("%s encontró un huevo %s", owner.DisplayName, rarity.name), rarity.id)
				end
			end
		end
	end)
end

-- ===== Romper el meteorito =====
local function breakOffRock(rock: BasePart, center: Vector3, power: number)
	local weld = rock:FindFirstChildOfClass("WeldConstraint")
	if weld then
		weld:Destroy()
	end
	rock.Name = "Falling"
	rock.CanQuery = false
	rock.Massless = false
	rock.CanCollide = false
	-- pedazos pequeños: que no tapen el meteorito ni se amontonen
	rock.Size = rock.Size * 0.4
	rock.Parent = workspace
	TweenService:Create(rock, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Transparency = 1 }):Play()
	-- Brasas mientras vuela
	local emberAtt = Instance.new("Attachment")
	emberAtt.Parent = rock
	local embers = Instance.new("ParticleEmitter")
	embers.Color = ColorSequence.new(FIRE_COLOR)
	embers.LightEmission = 1
	embers.Size = NumberSequence.new(0.5, 0)
	embers.Lifetime = NumberRange.new(0.3, 0.6)
	embers.Rate = 30
	embers.Speed = NumberRange.new(1, 3)
	embers.Parent = emberAtt
	task.delay(1.2, function()
		embers.Enabled = false
	end)
	local out = (rock.Position - center)
	out = if out.Magnitude > 0.01 then out.Unit else Vector3.yAxis
	rock.AssemblyLinearVelocity = out * power + Vector3.new(0, power * 0.6, 0)
	rock.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
	Debris:AddItem(rock, 1.7)
end

local function breakMeteor(meteor: Model, rarity: Rarities.Rarity, size: number)
	meteor:SetAttribute("Broken", true)
	local core = meteor.PrimaryPart :: Part
	local pos = core.Position
	local ground = meteor:GetAttribute("Target") :: Vector3

	-- El huevo es de quien más daño hizo
	local owner: Player? = nil
	local best = 0
	for p, dmg in damageBy[meteor] or {} do
		if dmg > best and p.Parent then
			owner = p
			best = dmg
		end
	end
	local ownerId = meteor:GetAttribute("OwnerId")
	if typeof(ownerId) == "number" then
		local ownerPlayer = Players:GetPlayerByUserId(ownerId)
		if ownerPlayer then
			owner = ownerPlayer
		end
	end
	if meteor:GetAttribute("Giant") then
		-- premio según lo que ayudó cada uno (el que más daño hizo gana un huevo Legendario)
		local total = 0
		local list = {}
		for p, dmg in damageBy[meteor] or {} do
			if p.Parent then
				total += dmg
				table.insert(list, { p = p, d = dmg })
			end
		end
		table.sort(list, function(a, b) return a.d > b.d end)
		for i, e in list do
			task.spawn(Economy.giantReward, e.p, e.p == owner, if total > 0 then e.d / total else 0, i)
		end
		workspace:SetAttribute("GiantActive", false)
		workspace:SetAttribute("GiantTop", nil)
		local mvp = list[1]
		announce:FireAllClients(if mvp then string.format("¡Rompieron el meteorito gigante! 🏆 %s ayudó más que nadie y gana un huevo Legendario", mvp.p.DisplayName) else "¡Rompieron el meteorito gigante!", rarity.id)
	end
	damageBy[meteor] = nil

	local colors = rarityColors(rarity)
	flashSphere(pos, Color3.new(1, 1, 1), size * 0.8, size * 2.5, 0.25)
	flashSphere(pos, rarity.color, size * 0.8, size * 3.5, 0.5)
	sparks(pos, colors, 70 + rarity.tier * 20, 55)
	expandRing(ground + Vector3.new(0, 1, 0), rarity.color, size, size * 4, 0.6)
	for _, c in meteor:GetChildren() do
		if c.Name == "Rock" and c:IsA("BasePart") then
			breakOffRock(c, pos, 55)
		end
	end

	local restore = restoreFor[meteor]
	restoreFor[meteor] = nil
	meteor:Destroy()
	if restore then
		task.delay(Config.CRATER_RESTORE_AFTER, restore)
	end
	eggToPlayer(rarity, pos, owner)
end

-- Sobrecarga: tiembla, se hincha y se pone al rojo blanco antes de explotar
local function overload(meteor: Model, rarity: Rarities.Rarity, size: number)
	meteor:SetAttribute("Broken", true)
	meteor:SetAttribute("Overload", true)
	local core = meteor.PrimaryPart :: Part
	local base = core.CFrame
	local baseSize = core.Size
	local light = core:FindFirstChildOfClass("PointLight")
	local gui = core:FindFirstChild("HPGui") :: BillboardGui?
	if gui then
		gui.Enabled = false
	end
	sparks(core.Position, rarityColors(rarity), 40, 25)
	local t = 0
	local duration = 0.75
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if not meteor.Parent then
			conn:Disconnect()
			return
		end
		local k = math.min(t / duration, 1)
		local j = size * 0.07 * k
		core.CFrame = base * CFrame.new(rng:NextNumber(-j, j), rng:NextNumber(-j, j), rng:NextNumber(-j, j))
		core.Size = baseSize * (1 + 0.2 * k + 0.06 * math.sin(t * 45))
		core.Color = rarity.color:Lerp(Color3.new(1, 1, 1), 0.45 + 0.5 * k)
		if light then
			light.Brightness = 2 + k * 6
			light.Range = math.min(50, size * 2 + k * 15)
		end
		if t >= duration then
			conn:Disconnect()
			core.CFrame = base
			breakMeteor(meteor, rarity, size)
		end
	end)
end

shootRemote.OnServerEvent:Connect(function(player: Player, target: unknown)
	-- Nunca confiar en el cliente: validar objetivo, distancia, arma y ritmo
	if typeof(target) ~= "Instance" or not target:IsA("Model") or target.Parent ~= meteorFolder then
		return
	end
	local meteor = target :: Model
	if meteor:GetAttribute("Landed") ~= true or meteor:GetAttribute("Broken") == true then
		return
	end
	local ownerId = meteor:GetAttribute("OwnerId")
	if ownerId ~= nil and ownerId ~= player.UserId and meteor:GetAttribute("Giant") ~= true then
		return
	end
	local now = os.clock()
	if now - (lastShot[player] or 0) < Economy.cooldown(player) * 0.8 then
		return
	end
	local character = player.Character
	local tool = character and character:FindFirstChild(TOOL_NAME)
	if not (tool and tool:IsA("Tool")) then
		return
	end
	local root = (character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
	local core = meteor.PrimaryPart
	if not root or not core then
		return
	end
	local size = (meteor:GetAttribute("Size") :: number?) or Config.METEOR_BASE_SIZE
	if (core.Position - root.Position).Magnitude > Economy.range(player) + size / 2 + 6 then
		return
	end
	lastShot[player] = now

	local rarity = Rarities.byId[meteor:GetAttribute("Rarity") :: string] or Rarities.list[1]
	local barrel = tool:FindFirstChild("Barrel") :: BasePart?
	local from = if barrel then barrel.Position else root.Position + Vector3.new(0, 1.5, 0)
	local toward = (from - core.Position)
	toward = if toward.Magnitude > 0.01 then toward.Unit else Vector3.yAxis
	local hitPoint = core.Position + toward * size * 0.42

	-- El rayo y las chispas los dibuja cada cliente (más fluido)
	shotFx:FireAllClients(player, hitPoint, rarity.id)

	local dmg = Economy.damage(player)
	local hp = math.max(0, (meteor:GetAttribute("HP") :: number) - dmg)
	meteor:SetAttribute("HP", hp)
	local d = damageBy[meteor] or {}
	damageBy[meteor] = d
	d[player] = (d[player] or 0) + dmg
	if meteor:GetAttribute("Giant") then
		-- podio en vivo: "Nombre:daño;Nombre:daño" (los 3 que más ayudan)
		local top = {}
		local total = 0
		for pl, v in d do
			total += v
			table.insert(top, { n = pl.DisplayName, v = v })
		end
		table.sort(top, function(a, b) return a.v > b.v end)
		local parts = {}
		for i = 1, math.min(3, #top) do
			table.insert(parts, string.format("%s:%d", (top[i].n:gsub("[:;]", "")), math.floor(top[i].v / math.max(total, 1) * 100 + 0.5)))
		end
		workspace:SetAttribute("GiantTop", table.concat(parts, ";"))
	end

	if hp <= 0 then
		overload(meteor, rarity, size)
		return
	end

	-- Se calienta: el núcleo se aclara con cada golpe
	local maxHp = (meteor:GetAttribute("MaxHP") :: number?) or 1
	core.Color = rarity.color:Lerp(Color3.new(1, 1, 1), (1 - hp / maxHp) * 0.3)

	-- Se le van cayendo pedazos de roca con cada golpe
	local rocks = {}
	for _, c in meteor:GetChildren() do
		if c.Name == "Rock" and c:IsA("BasePart") then
			table.insert(rocks, c)
		end
	end
	local drop = math.ceil(#rocks / (hp + 1))
	for i = 1, math.min(drop, #rocks) do
		breakOffRock(rocks[i], core.Position, 30)
	end
	local gui = core:FindFirstChild("HPGui")
	local fill = gui and gui:FindFirstChild("Fill", true) :: Frame?
	if fill then
		local max = (meteor:GetAttribute("MaxHP") :: number?) or 1
		TweenService:Create(fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(hp / max, 1) }):Play()
	end
end)

-- ===== Aparición =====
local function isFree(pos: Vector3, spacing: number?): boolean
	local sp = spacing or 45
	for _, cr in activeCraters do
		if Vector3.new(cr.c.X - pos.X, 0, cr.c.Z - pos.Z).Magnitude < cr.r + (if spacing then 4 else 22) then
			return false
		end
	end
	for _, m in meteorFolder:GetChildren() do
		local target = m:GetAttribute("Target")
		if typeof(target) == "Vector3" and (Vector3.new(target.X, 0, target.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude < sp then
			return false
		end
	end
	return true
end

local function clampToArena(pos: Vector3): Vector3
	local flat = Vector3.new(pos.X, 0, pos.Z)
	if flat.Magnitude > Config.ARENA_RADIUS then
		flat = flat.Unit * Config.ARENA_RADIUS
	end
	return flat
end

-- Posición para un meteorito en el terreno privado de "owner" (anillo entre cúpula y borde)
-- Los meteoritos propios caen en la zona de impacto detrás del corral del dueño
local Zoo = require(game:GetService("ServerStorage"):WaitForChild("Modules"):WaitForChild("Zoo"))
local function candidateFor(owner: Player): Vector3?
	local zcf = Zoo.zoneOf(owner)
	if not zcf then
		return nil
	end
	local hw, hd = Zoo.ZONE_WIDTH / 2 - 24, Zoo.ZONE_DEPTH / 2 - 24
	for _ = 1, 20 do
		local p = zcf:PointToWorldSpace(Vector3.new(rng:NextNumber(-hw, hw), 0, rng:NextNumber(-hd, hd)))
		local pos = Vector3.new(p.X, 0, p.Z)
		if isFree(pos, 30) then
			return pos
		end
	end
	return nil
end



local function spawnMeteor(forced: Rarities.Rarity?, at: Vector3?, giant: boolean?, owner: Player?)
	local flat = at or (owner and candidateFor(owner))
	if not flat then
		return
	end
	local luck = if owner then Economy.luck(owner) else 1
	local rarity = forced or (if giant then Rarities.roll(rng, Eco.GIANT_LUCK, Eco.GIANT_MIN_TIER) else Rarities.roll(rng, luck))
	local size = sizeFor(rarity) * (if giant then 2.1 else 1)
	local ground = Vector3.new(flat.X, groundY(flat.X, flat.Z), flat.Z)
	local landing = ground + Vector3.new(0, size * 0.05, 0)
	local side = rng:NextNumber(0, math.pi * 2)
	local startPos = landing
		+ Vector3.new(math.cos(side) * Config.SPAWN_SIDE_OFFSET, Config.SPAWN_HEIGHT, math.sin(side) * Config.SPAWN_SIDE_OFFSET)

	local model, core = buildMeteor(rarity, landing, ground, startPos, size)
	if owner then
		model:SetAttribute("OwnerId", owner.UserId)
	end
	if giant then
		model:SetAttribute("Giant", true)
		-- más vida cuantos más jugadores (y más fuertes) haya: todos tienen que ayudar
		local hp = (model:GetAttribute("HP") :: number) * 6
		for _, pl in Players:GetPlayers() do
			hp += ((pl:GetAttribute("Damage") :: number?) or 1) * 30
		end
		hp = math.floor(hp)
		model:SetAttribute("HP", hp)
		model:SetAttribute("MaxHP", hp)
	end
	model.Parent = meteorFolder

	local big = giant == true
	if giant then
		announce:FireAllClients("¡El meteorito gigante está cayendo!", rarity.id)
	end

	local fallTime = Config.FALL_TIME + (if big then Config.BIG_FALL_EXTRA else 0)
	model:SetAttribute("FallTime", fallTime)
	local endCFrame = CFrame.new(landing)
		* CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
	local fall = TweenService:Create(core, TweenInfo.new(fallTime, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = endCFrame,
	})
	fall:Play()
	fall.Completed:Connect(function()
		if model.Parent then
			impact(model, core, rarity, size, ground)
		end
	end)

	-- Se apaga si nadie lo rompe
	task.delay(fallTime + Config.METEOR_LIFETIME, function()
		if not model.Parent or model:GetAttribute("Broken") == true then
			return
		end
		model:SetAttribute("Landed", false)
		damageBy[model] = nil
		if model:GetAttribute("Giant") then
			workspace:SetAttribute("GiantActive", false)
		end
		for _, x in model:GetDescendants() do
			if x:IsA("BasePart") then
				TweenService:Create(x, TweenInfo.new(1), { Transparency = 1 }):Play()
			elseif x:IsA("Fire") or x:IsA("Smoke") or x:IsA("ParticleEmitter") then
				x.Enabled = false
			end
		end
		task.wait(1.1)
		local restore = restoreFor[model]
		restoreFor[model] = nil
		model:Destroy()
		if restore then
			task.delay(Config.CRATER_RESTORE_AFTER, restore)
		end
	end)
end

-- ===== Solo en Studio: forzar un meteorito para probar =====
-- Desde la barra de comandos (en Play, servidor):
-- game.ServerStorage.DebugSpawnMeteor:Fire("Legendary", Vector3.new(0, 0, -50))
if RunService:IsStudio() then
	local debugEvent = Instance.new("BindableEvent")
	debugEvent.Name = "DebugSpawnMeteor"
	debugEvent.Event:Connect(function(rarityId: string, at: Vector3?)
		spawnMeteor(Rarities.byId[rarityId], at)
	end)
	debugEvent.Parent = game:GetService("ServerStorage")
end

-- ===== Hacer caer un meteorito a pedido (comando /meteoro y panel de pruebas) =====
local devSpawn = remotes:WaitForChild("DevSpawn") :: RemoteEvent
local lastDevSpawn: { [Player]: number } = {}
local function devSpawnFor(player: Player, rarityId: unknown)
	if player:GetAttribute("IsDev") ~= true then
		return
	end
	if typeof(rarityId) ~= "string" or not Rarities.byId[rarityId] then
		return
	end
	local now = os.clock()
	if now - (lastDevSpawn[player] or 0) < 0.5 then
		return
	end
	lastDevSpawn[player] = now
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at: Vector3? = nil
	if root then
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
		local p = root.Position + look * 45
		at = Vector3.new(p.X, 0, p.Z)
	end
	spawnMeteor(Rarities.byId[rarityId], at, false, player)
end
devSpawn.OnServerEvent:Connect(devSpawnFor)

-- Comando de chat: /meteoro legendaria
local textChat = game:GetService("TextChatService")
local commands = textChat:FindFirstChild("TextChatCommands")
local meteorCommand = commands and commands:FindFirstChild("MeteoroCommand") :: TextChatCommand?
if meteorCommand then
	meteorCommand.Triggered:Connect(function(source: TextSource, text: string)
		local p = Players:GetPlayerByUserId(source.UserId)
		local arg = text:match("^%S+%s+(.+)$")
		local rarity = if arg then Rarities.fromText(arg) else nil
		if p and rarity then
			devSpawnFor(p, rarity.id)
		end
	end)
end

-- ===== Bucle de aparición (privado por jugador) y tormentas =====
-- Cada jugador recibe sus propios meteoritos en su terreno, solo mientras está en él.
local nextSpawn: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p)
	nextSpawn[p] = nil
	for _, m in meteorFolder:GetChildren() do
		if m:GetAttribute("OwnerId") == p.UserId and m:GetAttribute("Broken") ~= true then
			local restore = restoreFor[m]
			restoreFor[m] = nil
			m:Destroy()
			if restore then
				task.delay(1, restore)
			end
		end
	end
end)
task.spawn(function()
	local nextStorm = os.clock() + Config.STORM_EVERY
	workspace:SetAttribute("Storm", false)
	while true do
		local now = os.clock()
		if now >= nextStorm then
			stormUntil = now + Config.STORM_DURATION
			nextStorm = now + Config.STORM_EVERY
			workspace:SetAttribute("Storm", true)
			announce:FireAllClients(string.format("¡Tormenta de meteoros! Sal de tu corral: caen el doble durante %d segundos", Config.STORM_DURATION), "Storm")
		elseif workspace:GetAttribute("Storm") == true and now >= stormUntil then
			workspace:SetAttribute("Storm", false)
			announce:FireAllClients("La tormenta terminó", nil)
		end
		local storm = now < stormUntil
		local owned: { [number]: number } = {}
		for _, m in meteorFolder:GetChildren() do
			local id = m:GetAttribute("OwnerId")
			if typeof(id) == "number" and m:GetAttribute("Broken") ~= true then
				owned[id] = (owned[id] or 0) + 1
			end
		end
		for _, p in Players:GetPlayers() do
			-- cada jugador con corral tiene su zona de impacto llena de meteoritos propios
			if not Zoo.zoneOf(p) then
				continue
			end
			local max = Economy.maxMeteors(p) * (if storm then 2 else 1)
			if (owned[p.UserId] or 0) < max and now >= (nextSpawn[p] or 0) then
				nextSpawn[p] = now + Config.SPAWN_INTERVAL / (if storm then Config.STORM_RATE else 1)
				task.spawn(spawnMeteor, nil, nil, false, p)
			end
		end
		task.wait(0.5)
	end
end)

-- ===== Meteorito gigante: evento de todo el servidor =====
task.spawn(function()
	if not Eco.GIANT_ENABLED then return end -- quitado: ya no hay meteorito gigante
	task.wait(Eco.GIANT_FIRST - Eco.GIANT_WARNING)
	while true do
		local landAt = workspace:GetServerTimeNow() + Eco.GIANT_WARNING
		-- Cae fuera de la base central, en el espacio libre entre dos corrales
		local a = rng:NextInteger(0, 7) / 8 * math.pi * 2
		local spot = Vector3.new(math.cos(a) * 400, 0, math.sin(a) * 400)
		workspace:SetAttribute("GiantAt", landAt)
		workspace:SetAttribute("GiantSpot", spot)
		local sign = workspace.Hub:FindFirstChild("GiantSign") :: BasePart?
		local signGui = sign and sign:FindFirstChildOfClass("BillboardGui")
		if sign and signGui then
			sign.Position = spot + Vector3.new(0, 45, 0)
			signGui.Enabled = true
		end
		announce:FireAllClients("¡Un METEORITO GIGANTE caerá en 60 segundos! Todos los que ayuden a romperlo ganan premio", "Legendary")
		task.wait(Eco.GIANT_WARNING - Config.FALL_TIME - Config.BIG_FALL_EXTRA)
		workspace:SetAttribute("GiantActive", true)
		spawnMeteor(nil, spot, true)
		task.wait(Config.FALL_TIME + Config.BIG_FALL_EXTRA + 1)
		workspace:SetAttribute("GiantAt", nil)
		task.delay(60, function()
			if not workspace:GetAttribute("GiantActive") then
				local sign = workspace.Hub:FindFirstChild("GiantSign")
				local g = sign and sign:FindFirstChildOfClass("BillboardGui")
				if g then g.Enabled = false end
			end
		end)
		task.wait(Eco.GIANT_EVERY - Eco.GIANT_WARNING)
	end
end)

-- Solo en Studio: forzar el meteorito gigante para probar
if RunService:IsStudio() then
	local ev = Instance.new("BindableEvent")
	ev.Name = "DebugGiant"
	ev.Event:Connect(function()
		local a = rng:NextInteger(0, 7) / 8 * math.pi * 2
		local spot = Vector3.new(math.cos(a) * 400, 0, math.sin(a) * 400)
		workspace:SetAttribute("GiantSpot", spot)
		spawnMeteor(nil, spot, true)
	end)
	ev.Parent = game:GetService("ServerStorage")
end

-- ===== Lluvia general: solo dentro de las zonas de impacto libres =====
-- Nada cae fuera de una zona con líneas de peligro. Se apagan solos si nadie los rompe.
-- El huevo es de quien más daño le hizo.
local GLOBAL_MAX = 14
task.spawn(function()
	task.wait(3)
	while true do
		local storm = workspace:GetAttribute("Storm") == true
		local count = 0
		for _, m in meteorFolder:GetChildren() do
			if m:GetAttribute("OwnerId") == nil and m:GetAttribute("Giant") ~= true and m:GetAttribute("Broken") ~= true then
				count += 1
			end
		end
		local max = GLOBAL_MAX * (if storm then 1.6 else 1)
		if count < max and #Players:GetPlayers() > 0 then
			local zones = Zoo.freeZones()
			local hw, hd = Zoo.ZONE_WIDTH / 2 - 24, Zoo.ZONE_DEPTH / 2 - 24
			for _ = 1, if #zones > 0 then 12 else 0 do
				local zcf = zones[rng:NextInteger(1, #zones)]
				local p = zcf:PointToWorldSpace(Vector3.new(rng:NextNumber(-hw, hw), 0, rng:NextNumber(-hd, hd)))
				local pos = Vector3.new(p.X, 0, p.Z)
				if isFree(pos, 30) then
					task.spawn(spawnMeteor, nil, pos, false, nil)
					break
				end
			end
		end
		task.wait(if storm then 0.6 else 1.4)
	end
end)

-- ===== Red de seguridad: nadie se cae de la Luna =====
task.spawn(function()
	local Players = game:GetService("Players")
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { terrain, workspace:WaitForChild("Moon"):WaitForChild("Floor") }
	while true do
		task.wait(0.5)
		for _, plr in Players:GetPlayers() do
			local char = plr.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hrp and hrp.Position.Y < -35 then
				local hit = workspace:Raycast(Vector3.new(hrp.Position.X, 400, hrp.Position.Z), Vector3.new(0, -800, 0), params)
				hrp.AssemblyLinearVelocity = Vector3.zero
				if hit then
					char:PivotTo(CFrame.new(hrp.Position.X, hit.Position.Y + 4, hrp.Position.Z))
				else
					char:PivotTo(CFrame.new(0, 8, 0))
				end
			end
		end
	end
end)
