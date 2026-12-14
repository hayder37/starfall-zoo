--!strict
-- Tutorial para jugadores nuevos: tarjeta con el paso actual y su premio, una línea de luz
-- que guía hasta el objetivo y el botón del menú que hay que usar parpadeando.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local Eco = require(ReplicatedStorage.Shared.Economy)
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent

local TOTAL = #Eco.TUTORIAL
local step = TOTAL + 1

-- ===== Tarjeta =====
local gui = Instance.new("ScreenGui")
gui.Name = "Tutorial"
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local card = Instance.new("Frame")
card.AnchorPoint = Vector2.new(1, 0)
card.Position = UDim2.new(1, -16, 0, 120)
card.Size = UDim2.fromOffset(240, 72)
card.BackgroundTransparency = 0.12
card.BackgroundColor3 = Color3.fromRGB(30, 24, 60)
card.Visible = false
card.Parent = gui
Instance.new("UICorner", card).CornerRadius = UDim.new(0, 14)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 205, 80)
stroke.Thickness = 2.5
stroke.Parent = card
local function label(text: string, size: number, color: Color3, y: number, h: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Position = UDim2.fromOffset(14, y)
	l.Size = UDim2.new(1, -28, 0, h)
	l.Text = text
	l.Parent = card
	return l
end
local title = label("Tutorial 1/" .. TOTAL, 12, Color3.fromRGB(255, 205, 80), 5, 14)
local body = label("", 13, Color3.new(1, 1, 1), 19, 32)
local reward = label("", 11, Color3.fromRGB(120, 235, 150), 51, 13)
local bar = Instance.new("Frame")
bar.Position = UDim2.new(0, 14, 1, -6)
bar.Size = UDim2.new(1, -28, 0, 3)
bar.BackgroundColor3 = Color3.fromRGB(60, 50, 100)
bar.BorderSizePixel = 0
bar.Parent = card
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = Color3.fromRGB(255, 205, 80)
fill.BorderSizePixel = 0
fill.Parent = bar

-- ===== Línea guía =====
local anchor = Instance.new("Part")
anchor.Name = "TutorialTarget"
anchor.Anchored = true
anchor.CanCollide = false
anchor.CanQuery = false
anchor.CanTouch = false
anchor.Transparency = 1
anchor.Size = Vector3.one
anchor.Parent = workspace
local a1 = Instance.new("Attachment")
a1.Parent = anchor
local beam = Instance.new("Beam")
beam.Attachment1 = a1
beam.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 150, 220))
beam.Transparency = NumberSequence.new(0.15, 0.4)
beam.Width0 = 0.5
beam.Width1 = 0.5
beam.FaceCamera = true
beam.LightEmission = 1
beam.Segments = 20
beam.Enabled = false
beam.Parent = anchor
local marker = Instance.new("BillboardGui")
marker.Size = UDim2.fromOffset(120, 60)
marker.StudsOffsetWorldSpace = Vector3.new(0, 7, 0)
marker.AlwaysOnTop = true
marker.LightInfluence = 0
marker.Enabled = false
marker.Parent = anchor
local mk = Instance.new("TextLabel")
mk.Size = UDim2.fromScale(1, 1)
mk.BackgroundTransparency = 1
mk.Font = Enum.Font.FredokaOne
mk.TextScaled = true
mk.TextColor3 = Color3.fromRGB(255, 220, 90)
mk.TextStrokeTransparency = 0.2
mk.Text = "▼\nAquí"
mk.Parent = marker

local function myCorral(): (Vector3?, Vector3?)
	local zi = player:GetAttribute("ZooIndex")
	local zoos = workspace:FindFirstChild("Zoos")
	local z = zi and zoos and zoos:FindFirstChild("Zoo" .. tostring(zi))
	local c = z and z:GetAttribute("Center")
	if typeof(c) ~= "Vector3" then return nil, nil end
	return c, Vector3.new(-c.X, 0, -c.Z).Unit
end

local function target(): Vector3?
	if step == 1 then
		-- un meteorito tuyo, o la zona salvaje junto a tu corral
		local best, bd = nil, math.huge
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local folder = workspace:FindFirstChild("Meteors")
		if folder and root then
			for _, m in folder:GetChildren() do
				if m:GetAttribute("OwnerId") == player.UserId and m:GetAttribute("Landed") and not m:GetAttribute("Broken") then
					local d = (m:GetPivot().Position - root.Position).Magnitude
					if d < bd then best, bd = m:GetPivot().Position, d end
				end
			end
		end
		if best then return best end
		local c = myCorral()
		if c then
			local a = math.atan2(c.Z, c.X) + 0.4
			return Vector3.new(math.cos(a) * 200, 3, math.sin(a) * 200)
		end
	elseif step == 2 or step == 3 then
		local c = myCorral()
		return c
	elseif step == 5 then
		local hub = workspace:FindFirstChild("Hub")
		local counter = hub and hub:FindFirstChild("Counter", true)
		if counter and counter:IsA("BasePart") and counter.Parent and counter.Parent.Name == "Armory" then
			return counter.Position
		end
		local armory = hub and hub:FindFirstChild("Armory")
		return armory and (armory :: Model):GetPivot().Position
	end
	return nil
end

-- botón del menú que hay que usar
local pulseTarget: TextButton? = nil
local function findButton(text: string): TextButton?
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") then
			for _, b in g:GetChildren() do
				if b:IsA("TextButton") and b.Text == text then
					return b
				end
			end
		end
	end
	return nil
end

local function refresh()
	if step > TOTAL then
		card.Visible = false
		beam.Enabled = false
		marker.Enabled = false
		pulseTarget = nil
		return
	end
	local t = Eco.TUTORIAL[step]
	card.Visible = true
	title.Text = string.format("Tutorial %d/%d", step, TOTAL)
	body.Text = t.text
	local r = "Premio: ★" .. Eco.format(t.coins)
	if t.egg then
		r ..= " + Huevo " .. Rarities.byId[t.egg].name
	end
	reward.Text = r
	TweenService:Create(fill, TweenInfo.new(0.4), { Size = UDim2.fromScale((step - 1) / TOTAL, 1) }):Play()
	pulseTarget = if step == 4 then findButton("Mejoras") elseif step == 6 then findButton("Mascotas") else nil
end

stateRemote.OnClientEvent:Connect(function(s: any)
	if typeof(s.tut) == "number" and s.tut ~= step then
		step = s.tut
		refresh()
	end
end)

notifyRemote.OnClientEvent:Connect(function(n: any)
	if n.kind ~= "tut" then return end
	-- celebración en la tarjeta
	local done = Eco.TUTORIAL[n.done]
	card.Visible = true
	title.Text = if n.finished then "¡Tutorial completo!" else "¡Paso completado!"
	body.Text = done and done.text or ""
	reward.Text = "+★" .. Eco.format(n.coins) .. (if n.egg then " y un Huevo " .. Rarities.byId[n.egg].name .. " en tu mochila" else "")
	local sc = card:FindFirstChildOfClass("UIScale") or Instance.new("UIScale", card)
	sc.Scale = 1.15
	TweenService:Create(sc, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	task.delay(2.5, refresh)
end)

local t0 = 0
RunService.RenderStepped:Connect(function(dt)
	t0 += dt
	if step > TOTAL then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = target()
	if root and pos and (pos - root.Position).Magnitude > 12 then
		anchor.Position = pos
		local a0 = root:FindFirstChild("TutorialAtt") :: Attachment?
		if not a0 then
			a0 = Instance.new("Attachment")
			a0.Name = "TutorialAtt"
			a0.Position = Vector3.new(0, -1.5, 0)
			a0.Parent = root
		end
		beam.Attachment0 = a0
		beam.Enabled = true
		marker.Enabled = true
		beam.TextureSpeed = 1
	else
		beam.Enabled = false
		marker.Enabled = pos ~= nil and step ~= 1
		if pos then anchor.Position = pos end
	end
	stroke.Transparency = 0.2 + 0.5 * (0.5 + 0.5 * math.sin(t0 * 4))
	if pulseTarget and pulseTarget.Parent then
		local st = pulseTarget:FindFirstChild("TutorialGlow") :: UIStroke?
		if not st then
			st = Instance.new("UIStroke")
			st.Name = "TutorialGlow"
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Color = Color3.fromRGB(255, 230, 90)
			st.Thickness = 4
			st.Parent = pulseTarget
		end
		st.Transparency = 0.5 + 0.5 * math.sin(t0 * 6)
	end
	for _, g in player.PlayerGui:GetChildren() do
		if g:IsA("ScreenGui") then
			for _, b in g:GetChildren() do
				local st = b:FindFirstChild("TutorialGlow")
				if st and b ~= pulseTarget then st:Destroy() end
			end
		end
	end
end)
