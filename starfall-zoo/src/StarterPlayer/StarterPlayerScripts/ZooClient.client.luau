--!strict
-- Animación del zoológico en cada cliente: mascotas que se mueven, huevos que tiemblan
-- con cuenta regresiva y el huevo holográfico del mercado.
local RunService = game:GetService("RunService")
local camera = workspace.CurrentCamera

type Entry = { model: Model, parts: { BasePart }, rel: { CFrame }, base: CFrame, seed: number, float: boolean, egg: boolean, hatchAt: number, label: TextLabel?, name: string }
local entries: { [Model]: Entry } = {}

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
	entries[model] = {
		model = model, parts = parts, rel = rel, base = base, seed = math.random() * 10,
		float = model:GetAttribute("Float") == true, egg = model:GetAttribute("Egg") == true,
		hatchAt = (model:GetAttribute("HatchAt") :: number?) or 0, label = label,
		name = if label then label.Text else "",
	}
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
	local market = hub and hub:WaitForChild("Market", 30)
	local h = market and market:WaitForChild("Holo", 30)
	if h and h:IsA("BasePart") then
		holo = h
		holoBase = h.CFrame
	end
end)

local t = 0
local lastLabel = 0
RunService.RenderStepped:Connect(function(dt)
	t += dt
	local camPos = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local updateLabels = t - lastLabel > 0.25
	if updateLabels then
		lastLabel = t
	end
	for model, e in entries do
		if (e.base.Position - camPos).Magnitude > 160 then
			continue
		end
		local s = t + e.seed
		local root: CFrame
		if e.egg then
			local left = e.hatchAt - now
			-- tiembla más cuanto menos falta
			local k = math.clamp(1 - left / 30, 0.05, 1)
			local shake = math.sin(s * (4 + k * 20)) * (0.03 + k * 0.18)
			local hop = if left < 5 then math.abs(math.sin(s * 9)) * 0.25 else 0
			root = e.base * CFrame.new(0, hop, 0) * CFrame.Angles(shake, s * 0.6, shake * 0.6)
			if updateLabels and e.label then
				e.label.Text = if left > 0 then e.name .. "\nNace en " .. mmss(left) else e.name .. "\n¡Naciendo!"
			end
		else
			local bob = if e.float then math.sin(s * 1.6) * 0.5 + 0.3 else math.abs(math.sin(s * 1.2)) * 0.06
			local look = math.sin(s * 0.35) * 0.6 + math.sin(s * 1.1) * 0.08
			local tilt = if e.float then math.sin(s * 1.6 - 0.8) * 0.06 else 0
			root = e.base * CFrame.new(0, bob, 0) * CFrame.Angles(tilt, look, 0)
		end
		local cfs = table.create(#e.parts)
		for i, rel in e.rel do
			cfs[i] = root * rel
		end
		workspace:BulkMoveTo(e.parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if holo and holoBase and (holoBase.Position - camPos).Magnitude < 200 then
		holo.CFrame = holoBase * CFrame.new(0, math.sin(t * 1.5) * 0.6, 0) * CFrame.Angles(0, t * 1.2, 0)
	end
end)
