--!strict
-- Compañeros que siguen a cada jugador (se dibujan en cada cliente: fluido y sin lag del servidor)
-- y brillo especial de las mascotas con mutación (Dorada, Neón, Cósmica y Arcoíris).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Rarities = require(ReplicatedStorage.Shared.Rarities)
local Eco = require(ReplicatedStorage.Shared.Economy)
local rigs = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("PetRigs")
local localPlayer = Players.LocalPlayer

local folder = Instance.new("Folder")
folder.Name = "Companions"
folder.Parent = workspace

local FLOAT = { Celestial = true, Cosmic = true, Singular = true }
local SIZE = 2.6 -- alto de un compañero
-- lugares alrededor del jugador (x = lado, z = atrás); los dos primeros un poco adelante para verlos en primera persona
local SPOTS = {
	Vector3.new(-4.5, 0, -2.5), Vector3.new(4.5, 0, -2.5), Vector3.new(0, 0, 5),
	Vector3.new(-6.5, 0, 2), Vector3.new(6.5, 0, 2), Vector3.new(-3.5, 0, 7), Vector3.new(3.5, 0, 7),
}

local function rarityOfKey(key: string): string
	for _, e in Rarities.eventSpecies do
		if e.key == key then return e.r end
	end
	return (key:match("^(%a+)") or key)
end

type Comp = { model: Model, parts: { BasePart }, rel: { CFrame }, pos: Vector3, heading: Vector3, float: boolean, seed: number, half: number }
type Owner = { sig: string, comps: { Comp } }
local owners: { [Player]: Owner } = {}

local function build(key: string, mut: string?, lv: number): Comp?
	local rid = rarityOfKey(key)
	local template = (rigs:FindFirstChild(key) or rigs:FindFirstChild(rid)) :: Model?
	if not template then return nil end
	local h = (template:GetAttribute("Height") :: number?) or 3
	local f = SIZE / h * (1 + 0.15 * (lv - 1))
	local m = template:Clone()
	local parts, rel = {}, {}
	local half = SIZE * 0.5
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local rest = p:GetAttribute("Rest") :: CFrame?
			local size = p:GetAttribute("RestSize") :: Vector3?
			if rest and size then
				p.Anchored = true
				p.CanCollide = false
				p.CanTouch = false
				p.CanQuery = false
				p.CastShadow = false
				p.Size = size * f
				if p:GetAttribute("Hidden") then p.Transparency = 1 end
				table.insert(parts, p)
				table.insert(rel, CFrame.new(rest.Position * f) * rest.Rotation)
			else
				p:Destroy()
			end
		elseif not p:IsA("Attachment") then
			p:Destroy()
		end
	end
	if #parts == 0 then
		m:Destroy()
		return nil
	end
	if mut and mut ~= "" then
		m:SetAttribute("Mut", mut)
		local mu = Eco.MUT_BY_ID[mut]
		local body = m:FindFirstChild("Body")
		if mu and body then
			local att = Instance.new("Attachment")
			att.Parent = body
			local e = Instance.new("ParticleEmitter")
			e.Color = if (mu :: any).rainbow
				then ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 90, 90)), ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 90)), ColorSequenceKeypoint.new(0.66, Color3.fromRGB(90, 220, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(220, 110, 255)) })
				else ColorSequence.new(mu.color, Color3.new(1, 1, 1))
			e.LightEmission = 1
			e.Size = NumberSequence.new(0.25, 0)
			e.Speed = NumberRange.new(0.4, 1.2)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Lifetime = NumberRange.new(0.5, 1)
			e.Rate = 8
			e.Parent = att
		end
	end
	m:SetAttribute("Stars", lv)
	m.Parent = folder
	return { model = m, parts = parts, rel = rel, pos = Vector3.zero, heading = Vector3.new(0, 0, -1), float = FLOAT[rid] == true, seed = math.random() * 10, half = half }
end

local function clear(o: Owner)
	for _, c in o.comps do
		c.model:Destroy()
	end
	o.comps = {}
end

local function refresh(pl: Player)
	local sig = (pl:GetAttribute("Companions") :: string?) or ""
	local o = owners[pl]
	if o and o.sig == sig then return end
	if not o then
		o = { sig = "", comps = {} }
		owners[pl] = o
	end
	local own = o :: Owner
	clear(own)
	own.sig = sig
	local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for entry in sig:gmatch("[^;]+") do
		local key, mut, lv = entry:match("^([^|]*)|([^|]*)|(%d+)$")
		if key and #own.comps < #SPOTS then
			local c = build(key, mut, tonumber(lv) or 1)
			if c then
				c.pos = if hrp then hrp.Position else Vector3.zero
				table.insert(own.comps, c)
			end
		end
	end
end

local function watch(pl: Player)
	pl:GetAttributeChangedSignal("Companions"):Connect(function()
		refresh(pl)
	end)
	refresh(pl)
end
for _, pl in Players:GetPlayers() do
	task.spawn(watch, pl)
end
Players.PlayerAdded:Connect(watch)
Players.PlayerRemoving:Connect(function(pl)
	local o = owners[pl]
	if o then
		clear(o)
		owners[pl] = nil
	end
end)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local lastFilter = 0

RunService.RenderStepped:Connect(function(dt)
	local now = os.clock()
	if now - lastFilter > 1 then
		lastFilter = now
		local ex: { Instance } = { folder }
		for _, pl in Players:GetPlayers() do
			if pl.Character then table.insert(ex, pl.Character) end
		end
		local zoos = workspace:FindFirstChild("Zoos")
		local meteors = workspace:FindFirstChild("Meteors")
		if meteors then table.insert(ex, meteors) end
		if zoos then
			for _, z in zoos:GetChildren() do
				local pets = z:FindFirstChild("Pets")
				if pets then table.insert(ex, pets) end
			end
		end
		rayParams.FilterDescendantsInstances = ex
	end
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local allParts: { BasePart } = {}
	local allCfs: { CFrame } = {}
	for pl, o in owners do
		local hrp = pl.Character and pl.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not hrp or #o.comps == 0 then continue end
		local far = (hrp.Position - camPos).Magnitude > 260
		local look = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude < 0.01 then look = Vector3.new(0, 0, -1) end
		local basis = CFrame.lookAt(hrp.Position, hrp.Position + look.Unit)
		for i, c in o.comps do
			local want = (basis * CFrame.new(SPOTS[i])).Position
			local delta = want - c.pos
			if delta.Magnitude > 60 then
				c.pos = want -- se teletransportó: aparecer al lado
			else
				c.pos = c.pos:Lerp(want, math.clamp(dt * 6, 0, 1))
			end
			if far then continue end
			local flat = Vector3.new(delta.X, 0, delta.Z)
			local moving = flat.Magnitude > 0.6
			if moving then
				c.heading = c.heading:Lerp(flat.Unit, math.clamp(dt * 8, 0, 1))
			else
				c.heading = c.heading:Lerp(look.Unit, math.clamp(dt * 3, 0, 1))
			end
			local hit = workspace:Raycast(c.pos + Vector3.new(0, 6, 0), Vector3.new(0, -30, 0), rayParams)
			local ground = if hit then hit.Position.Y else hrp.Position.Y - 3
			local t = now + c.seed
			local y = ground + (if c.float then 2.4 + math.sin(t * 2) * 0.5 elseif moving then math.abs(math.sin(t * 11)) * 0.7 else math.abs(math.sin(t * 2.2)) * 0.12)
			local h = c.heading
			if h.Magnitude < 0.01 then h = Vector3.new(0, 0, -1) end
			local root = CFrame.lookAt(Vector3.new(c.pos.X, y, c.pos.Z), Vector3.new(c.pos.X, y, c.pos.Z) + h.Unit)
				* CFrame.Angles(if moving then -0.08 else 0, 0, if moving then math.sin(t * 11) * 0.08 else 0)
			for k, p in c.parts do
				table.insert(allParts, p)
				table.insert(allCfs, root * c.rel[k])
			end
		end
	end
	if #allParts > 0 then
		workspace:BulkMoveTo(allParts, allCfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- ===== Brillo de mutaciones (en el corral y en los compañeros) =====
-- Roblox permite pocos Highlight a la vez: solo las 24 más cercanas a la cámara.
local MAX_GLOW = 24
local glowing: { [Model]: Highlight } = {}
local candidates: { [Model]: boolean } = {}
local function consider(m: Instance)
	if m:IsA("Model") and m:GetAttribute("Mut") then
		candidates[m] = true
	end
end
local function hookTree(root: Instance)
	for _, d in root:GetDescendants() do consider(d) end
	root.DescendantAdded:Connect(function(d)
		task.defer(consider, d)
	end)
end
hookTree(folder)
task.spawn(function()
	local zoos = workspace:WaitForChild("Zoos", 30)
	if zoos then hookTree(zoos) end
end)

task.spawn(function()
	while true do
		task.wait(1)
		local cam = workspace.CurrentCamera
		if not cam then continue end
		local camPos = cam.CFrame.Position
		local list = {}
		for m in candidates do
			if not m.Parent then
				candidates[m] = nil
			else
				local ok, piv = pcall(m.GetPivot, m)
				local body = m:FindFirstChild("Body") :: BasePart?
				local pos = if body then body.Position elseif ok then piv.Position else nil
				if pos then
					local d = (pos - camPos).Magnitude
					if d < 140 then
						table.insert(list, { m = m, d = d })
					end
				end
			end
		end
		table.sort(list, function(a, b) return a.d < b.d end)
		local keep: { [Model]: boolean } = {}
		for i = 1, math.min(MAX_GLOW, #list) do
			keep[list[i].m] = true
		end
		for m, hl in glowing do
			if not keep[m] or not m.Parent then
				hl:Destroy()
				glowing[m] = nil
			end
		end
		for m in keep do
			if not glowing[m] then
				local mu = Eco.MUT_BY_ID[m:GetAttribute("Mut") :: string]
				if mu then
					local hl = Instance.new("Highlight")
					hl.Name = "MutGlow"
					hl.Adornee = m
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.FillColor = mu.color
					hl.FillTransparency = 0.55
					hl.OutlineColor = mu.color:Lerp(Color3.new(1, 1, 1), 0.35)
					hl.OutlineTransparency = 0.15
					hl:SetAttribute("Rainbow", (mu :: any).rainbow == true)
					hl.Parent = m
					glowing[m] = hl
				end
			end
		end
	end
end)

-- Arcoíris: el color recorre todos los tonos
RunService.Heartbeat:Connect(function()
	local hue = (os.clock() * 0.25) % 1
	for _, hl in glowing do
		if hl:GetAttribute("Rainbow") then
			local c = Color3.fromHSV(hue, 0.75, 1)
			hl.FillColor = c
			hl.OutlineColor = Color3.fromHSV((hue + 0.15) % 1, 0.5, 1)
		end
	end
end)
