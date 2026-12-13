--!strict
-- Animación de los corrales en cada cliente: las mascotas caminan libres dentro de su corral
-- (con saltitos, pausas y giros), los huevos tiemblan con su cuenta regresiva y el holograma gira.
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera

type Entry = {
	model: Model, parts: { BasePart }, rel: { CFrame }, base: CFrame, seed: number, float: boolean,
	egg: boolean, hatchAt: number, label: TextLabel?, name: string,
	wander: boolean, home: Vector3, radius: number, inner: number,
	pos: Vector3, heading: Vector3, target: Vector3, pause: number, speed: number, rnd: Random,
}
local entries: { [Model]: Entry } = {}

local function pickTarget(e: Entry): Vector3
	for _ = 1, 10 do
		local a = e.rnd:NextNumber() * math.pi * 2
		local d = e.inner + e.rnd:NextNumber() * (e.radius - e.inner)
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
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			table.insert(rel, base:ToObjectSpace(p.CFrame))
		end
	end
	local label = model:FindFirstChild("Text", true) :: TextLabel?
	local home = model:GetAttribute("Home")
	local seed = 0
	for k = 1, #model.Name do
		seed = (seed * 31 + string.byte(model.Name, k)) % 1000003
	end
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
	}
	e.speed = 3.5 + e.rnd:NextNumber() * 3
	e.pause = e.rnd:NextNumber() * 2
	e.target = pickTarget(e)
	entries[model] = e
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

local t = 0
local lastLabel = 0
RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	t += dt
	local camPos = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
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
			local left = e.hatchAt - now
			local k = math.clamp(1 - left / 30, 0.05, 1)
			local shake = math.sin(s * (4 + k * 20)) * (0.03 + k * 0.18)
			local hop = if left < 5 then math.abs(math.sin(s * 9)) * 0.25 else 0
			root = e.base * CFrame.new(0, hop, 0) * CFrame.Angles(shake, s * 0.6, shake * 0.6)
			if updateLabels and e.label then
				e.label.Text = if left > 0 then e.name .. "\nNace en " .. mmss(left) else e.name .. "\n¡Naciendo!"
			end
		elseif e.wander then
			-- caminar por el corral
			local moving = false
			if e.pause > 0 then
				e.pause -= dt
			else
				local to = e.target - e.pos
				local d = to.Magnitude
				if d < 0.8 then
					e.pause = 0.8 + e.rnd:NextNumber() * 3
					e.target = pickTarget(e)
				else
					local dir = to / d
					e.heading = e.heading:Lerp(dir, math.min(1, dt * 4))
					if e.heading.Magnitude < 0.01 then e.heading = dir end
					e.heading = e.heading.Unit
					e.pos += e.heading * math.min(d, e.speed * dt)
					-- no entrar a la casita
					local rel = Vector3.new(e.pos.X - e.home.X, 0, e.pos.Z - e.home.Z)
					if rel.Magnitude < e.inner then
						e.pos = Vector3.new(e.home.X, e.pos.Y, e.home.Z) + rel.Unit * e.inner
						e.target = pickTarget(e)
					end
					moving = true
				end
			end
			if far then continue end
			local hop = if moving then math.abs(math.sin(s * 9)) * 0.45 else math.abs(math.sin(s * 1.2)) * 0.06
			local bob = if e.float then math.sin(s * 1.6) * 0.5 + 0.6 else 0
			local tilt = if moving then math.sin(s * 9) * 0.06 else 0
			local look = if moving then 0 else math.sin(s * 0.5) * 0.4
			root = CFrame.lookAt(e.pos, e.pos + e.heading) * CFrame.new(0, hop + bob, 0) * CFrame.Angles(0, look, tilt)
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
