--!strict
-- Turistas astronautas: cada cierto tiempo uno visita tu corral, mira tus mascotas
-- y deja una bolsita de monedas (propina). La recoges tocándola.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Eco = require(ReplicatedStorage.Shared.Economy)
local Service = require(ServerStorage.Modules.EconomyService) :: any
local Zoo = require(ServerStorage.Modules.Zoo) :: any

local folder = Instance.new("Folder")
folder.Name = "Visitors"
folder.Parent = workspace

local VISOR = { Color3.fromRGB(255, 170, 60), Color3.fromRGB(90, 200, 255), Color3.fromRGB(255, 110, 190), Color3.fromRGB(140, 230, 120), Color3.fromRGB(190, 140, 255) }
local HAPPY = { "😍", "🤩", "✨", "💖", "😮", "📸" }

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function groundAt(x: number, z: number, fallback: number): number
	local ex: { Instance } = { folder }
	for _, pl in Players:GetPlayers() do
		if pl.Character then table.insert(ex, pl.Character) end
	end
	rayParams.FilterDescendantsInstances = ex
	local hit = workspace:Raycast(Vector3.new(x, fallback + 30, z), Vector3.new(0, -80, 0), rayParams)
	return if hit then hit.Position.Y else fallback
end

local function part(model: Model, name: string, shape: Enum.PartType?, size: Vector3, color: Color3, rel: CFrame, material: Enum.Material?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p:SetAttribute("Rel", rel)
	p.Parent = model
	return p
end

-- turista chiquito y cuadrado (mismo estilo cúbico del juego)
local function makeTourist(): (Model, { BasePart })
	local m = Instance.new("Model")
	m.Name = "Turista"
	local white = Color3.fromRGB(245, 245, 255)
	local visor = VISOR[math.random(1, #VISOR)]
	local parts = {
		part(m, "Body", nil, Vector3.new(1.6, 1.7, 1.1), white, CFrame.new(0, 1.85, 0)),
		part(m, "Pack", nil, Vector3.new(1.2, 1.3, 0.5), Color3.fromRGB(200, 200, 225), CFrame.new(0, 1.95, 0.75)),
		part(m, "Helmet", nil, Vector3.new(1.9, 1.7, 1.7), white, CFrame.new(0, 3.5, 0)),
		part(m, "Visor", nil, Vector3.new(1.4, 0.9, 0.2), visor, CFrame.new(0, 3.5, -0.85), Enum.Material.Neon),
		part(m, "LegL", nil, Vector3.new(0.6, 1, 0.6), white, CFrame.new(-0.42, 0.5, 0)),
		part(m, "LegR", nil, Vector3.new(0.6, 1, 0.6), white, CFrame.new(0.42, 0.5, 0)),
		part(m, "ArmL", nil, Vector3.new(0.45, 1.3, 0.45), white, CFrame.new(-1.05, 2, 0)),
		part(m, "ArmR", nil, Vector3.new(0.45, 1.3, 0.45), white, CFrame.new(1.05, 2, 0)),
		part(m, "Camera", nil, Vector3.new(0.7, 0.5, 0.4), Color3.fromRGB(60, 60, 80), CFrame.new(0, 2.2, -0.75)),
		part(m, "Antenna", Enum.PartType.Ball, Vector3.new(0.35, 0.35, 0.35), visor, CFrame.new(0.5, 4.6, 0), Enum.Material.Neon),
	}
	local bb = Instance.new("BillboardGui")
	bb.Name = "Mood"
	bb.Size = UDim2.fromOffset(60, 60)
	bb.StudsOffset = Vector3.new(0, 3, 0)
	bb.MaxDistance = 90
	bb.Enabled = false
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.TextScaled = true
	t.Text = "✨"
	t.Parent = bb
	bb.Parent = parts[3]
	m.PrimaryPart = parts[1]
	m.Parent = folder
	return m, parts
end

local function placeAt(parts: { BasePart }, root: CFrame, t: number, walking: boolean)
	local cfs = table.create(#parts)
	local swing = if walking then math.sin(t * 10) * 0.6 else 0
	local bob = if walking then math.abs(math.sin(t * 10)) * 0.15 else 0
	for i, p in parts do
		local rel = p:GetAttribute("Rel") :: CFrame
		if p.Name == "LegL" or p.Name == "ArmR" then
			rel = CFrame.new(rel.Position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(swing, 0, 0) * CFrame.new(0, -0.5, 0)
		elseif p.Name == "LegR" or p.Name == "ArmL" then
			rel = CFrame.new(rel.Position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(-swing, 0, 0) * CFrame.new(0, -0.5, 0)
		end
		cfs[i] = root * CFrame.new(0, bob, 0) * rel
	end
	workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- bolsita de propina: la toca el dueño del corral y cobra
local function dropTip(owner: Player, pos: Vector3)
	local bag = Instance.new("Part")
	bag.Name = "Propina"
	bag.Shape = Enum.PartType.Ball
	bag.Size = Vector3.new(1.8, 1.8, 1.8)
	bag.Color = Color3.fromRGB(255, 200, 50)
	bag.Material = Enum.Material.Neon
	bag.Anchored = true
	bag.CanCollide = false
	bag.CanQuery = false
	bag.Position = pos + Vector3.new(0, 1.4, 0)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(110, 36)
	bb.StudsOffset = Vector3.new(0, 2, 0)
	bb.MaxDistance = 80
	bb.AlwaysOnTop = true
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(1, 1)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 220, 90)
	t.TextStrokeTransparency = 0.2
	t.Text = "★ Propina"
	t.Parent = bb
	bb.Parent = bag
	local light = Instance.new("PointLight")
	light.Color = bag.Color
	light.Range = 6
	light.Brightness = 0.6
	light.Parent = bag
	bag.Parent = folder
	local taken = false
	bag.Touched:Connect(function(hit)
		if taken then return end
		local char = hit:FindFirstAncestorOfClass("Model")
		if char and Players:GetPlayerFromCharacter(char) == owner then
			taken = true
			bag:Destroy()
			Service.tip(owner)
		end
	end)
	local t0 = os.clock()
	task.spawn(function()
		while bag.Parent and os.clock() - t0 < 120 do
			bag.CFrame = CFrame.new(pos + Vector3.new(0, 1.4 + math.sin((os.clock() - t0) * 3) * 0.3, 0)) * CFrame.Angles(0, (os.clock() - t0) * 2, 0)
			task.wait(0.05)
		end
		if bag.Parent then bag:Destroy() end
	end)
end

local busy: { [Player]: boolean } = {}

local function visit(owner: Player)
	local land = Zoo.landOf(owner)
	if not land or busy[owner] then return end
	busy[owner] = true
	local model, parts = makeTourist()
	local center: Vector3 = land.center
	local radius: number = land.landRadius - 4
	local inner: number = land.domeRadius + 4
	-- entra por el lado que mira al centro del mapa, pasea por 3 puntos y se va
	local entry = center + land.toHub * (radius + 10)
	local route: { Vector3 } = {}
	for _ = 1, 3 do
		local a = math.random() * math.pi * 2
		local r = inner + math.random() * math.max(2, radius - inner)
		table.insert(route, center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
	end
	table.insert(route, entry)
	local pos = entry
	local heading = (route[1] - entry) * Vector3.new(1, 0, 1)
	local mood = (parts[3]:FindFirstChild("Mood") :: BillboardGui)
	local t = 0
	local function walkTo(target: Vector3)
		while model.Parent and owner.Parent do
			local dt = RunService.Heartbeat:Wait()
			t += dt
			local d = (target - pos) * Vector3.new(1, 0, 1)
			if d.Magnitude < 0.8 then break end
			heading = d.Unit
			pos += heading * math.min(d.Magnitude, 7 * dt)
			local y = groundAt(pos.X, pos.Z, center.Y)
			placeAt(parts, CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + heading), t, true)
		end
	end
	local function lookAround(seconds: number)
		mood.Enabled = true
		;(mood:FindFirstChildOfClass("TextLabel") :: TextLabel).Text = HAPPY[math.random(1, #HAPPY)]
		local stop = t + seconds
		while model.Parent and owner.Parent and t < stop do
			t += RunService.Heartbeat:Wait()
			local y = groundAt(pos.X, pos.Z, center.Y)
			local turn = CFrame.Angles(0, math.sin(t * 1.5) * 0.6, 0)
			placeAt(parts, CFrame.lookAt(Vector3.new(pos.X, y, pos.Z), Vector3.new(pos.X, y, pos.Z) + heading) * turn, t, false)
		end
		mood.Enabled = false
	end
	for i, target in route do
		walkTo(target)
		if i < #route then
			lookAround(2.5 + math.random() * 2)
			if i == 2 then
				dropTip(owner, Vector3.new(pos.X, groundAt(pos.X, pos.Z, center.Y), pos.Z))
			end
		end
	end
	model:Destroy()
	busy[owner] = nil
end

Players.PlayerRemoving:Connect(function(pl)
	busy[pl] = nil
end)

-- cada jugador recibe un turista cada cierto tiempo (un poco al azar)
task.spawn(function()
	local next: { [Player]: number } = {}
	while true do
		task.wait(2)
		local now = os.clock()
		for _, pl in Players:GetPlayers() do
			if not next[pl] then
				next[pl] = now + 20 + math.random() * 15
			elseif now >= next[pl] then
				next[pl] = now + Eco.VISITOR_EVERY + math.random() * 20
				task.spawn(visit, pl)
			end
		end
		for pl in next do
			if not pl.Parent then next[pl] = nil end
		end
	end
end)

-- DebugEconomy usa esto para probar
local bindable = Instance.new("BindableFunction")
bindable.Name = "DebugVisitor"
bindable.OnInvoke = function(pl: Player)
	task.spawn(visit, pl)
	return true
end
bindable.Parent = ServerStorage
