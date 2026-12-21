--!strict
-- Animaciones de la plaza futurista del centro (solo en tu pantalla, así van fluidas):
-- planeta holográfico que gira, cubitos en órbita, luces del piso que laten hacia afuera,
-- pantallas de líderes que flotan y líneas de escaneo.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local camera = workspace.CurrentCamera
local CENTER = Vector3.new(0, 2.66, 0)

local function tracked(tag: string): { [BasePart]: CFrame }
	local t: { [BasePart]: CFrame } = {}
	local function add(p: Instance)
		if p:IsA("BasePart") then t[p] = p.CFrame end
	end
	for _, p in CollectionService:GetTagged(tag) do add(p) end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(p)
		t[p :: BasePart] = nil
	end)
	return t
end

local spin = tracked("HoloSpin")
local orbit = tracked("HoloOrbit")
local spokes = tracked("HoloSpoke")
local pulses = tracked("HoloPulse")
local beams = tracked("HoloBeam")
local shopSpin = tracked("ShopSpin") -- huevos y armas de las tiendas: giran en su sitio y flotan
local shopBlink = tracked("ShopBlink") -- luces que parpadean

-- pantallas (modelos)
local boards: { [Model]: { parts: { BasePart }, base: { CFrame }, seed: number, scan: Frame? } } = {}
local function addBoard(m: Instance)
	if not m:IsA("Model") then return end
	task.wait(0.5)
	local parts, base = {}, {}
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Emitter" and d.Name ~= "EmitterGlow" then
			table.insert(parts, d)
			table.insert(base, d.CFrame)
		end
	end
	local scan = m:FindFirstChild("Scan", true) :: Frame?
	boards[m] = { parts = parts, base = base, seed = math.random() * 6, scan = scan }
end
for _, m in CollectionService:GetTagged("HoloBoard") do task.spawn(addBoard, m) end
CollectionService:GetInstanceAddedSignal("HoloBoard"):Connect(function(m) task.spawn(addBoard, m) end)

local acc = 0
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local near = (camera.CFrame.Position - CENTER).Magnitude < 180
	if not near then return end
	-- planeta y anillo: giran sobre el eje vertical del centro
	local spinParts, spinCfs = {}, {}
	local rot = CFrame.Angles(0, t * 0.35, 0)
	for p, cf in spin do
		if p.Name == "Beam" then continue end
		local rel = CFrame.new(CENTER):ToObjectSpace(cf)
		local bob = CFrame.new(0, math.sin(t * 1.2) * 0.6, 0)
		table.insert(spinParts, p)
		table.insert(spinCfs, CFrame.new(CENTER) * bob * rot * rel)
	end
	for p, cf in orbit do
		local a = ((p:GetAttribute("Orbit") :: number?) or 0) + t * 0.6
		local r = 12
		table.insert(spinParts, p)
		table.insert(spinCfs, CFrame.new(math.cos(a) * r, cf.Y + math.sin(t * 2 + a * 3) * 1.2, math.sin(a) * r) * CFrame.Angles(t * 1.3, t * 0.9 + a, 0))
	end
	-- vitrinas de las tiendas
	for p, cf in shopSpin do
		local seed = cf.X * 0.37 + cf.Z * 0.21
		local sp = (p:GetAttribute("Speed") :: number?) or 1
		local bob = (p:GetAttribute("Bob") :: number?) or 0.25
		table.insert(spinParts, p)
		table.insert(spinCfs, CFrame.new(cf.Position + Vector3.new(0, math.sin(t * 1.6 + seed) * bob, 0)) * CFrame.Angles(0, t * sp + seed, 0) * cf.Rotation)
	end
	-- pantallas flotando
	for m, b in boards do
		if not m.Parent then
			boards[m] = nil
			continue
		end
		local off = CFrame.new(0, math.sin(t * 1.1 + b.seed) * 0.35, 0)
		for i, p in b.parts do
			table.insert(spinParts, p)
			table.insert(spinCfs, off * b.base[i])
		end
		if b.scan then
			b.scan.Position = UDim2.new(0, 0, ((t * 0.25 + b.seed) % 1.2) - 0.1, 0)
		end
	end
	if #spinParts > 0 then
		workspace:BulkMoveTo(spinParts, spinCfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- luces: 20 veces por segundo basta
	acc += dt
	if acc < 0.05 then return end
	acc = 0
	for p, cf in spokes do
		local i = (p:GetAttribute("Index") :: number?) or 0
		p.Transparency = 0.25 + 0.5 * (0.5 + 0.5 * math.sin(t * 3 - i * 0.8))
	end
	for p, cf in pulses do
		local ring = (p:GetAttribute("Ring") :: number?) or 1
		p.Transparency = 0.15 + 0.6 * (0.5 + 0.5 * math.sin(t * 2.5 - ring * 1.4))
	end
	for p in shopBlink do
		local ph = (p:GetAttribute("Phase") :: number?) or 0
		p.Transparency = if math.sin(t * 4 + ph) > 0.2 then 0 else 0.7
	end
	for p in beams do
		p.Transparency = 0.8 + math.sin(t * 9 + p.Position.X) * 0.05
	end
	local beam = workspace:FindFirstChild("Hub") and (workspace :: any).Hub:FindFirstChild("Plaza") and (workspace :: any).Hub.Plaza:FindFirstChild("Beam")
	if beam then
		beam.Transparency = 0.78 + math.sin(t * 7) * 0.06
	end
end)
