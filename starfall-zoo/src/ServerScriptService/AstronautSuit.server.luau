--!strict
-- Cada jugador conserva su propia skin (cuerpo, ropa y accesorios). Solo se le agrega un
-- propulsor espacial a la espalda: mochila con dos tanques y toberas que se encienden al hacer
-- el doble salto (JetpackClient).
local Players = game:GetService("Players")

local WHITE = Color3.fromRGB(236, 238, 246)
local GRAY = Color3.fromRGB(170, 176, 196)
local ACCENT = Color3.fromRGB(140, 95, 255)

local function piece(parent: Instance, to: BasePart, props: { [string]: any }, offset: CFrame): BasePart
	local p = Instance.new("Part")
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.CFrame = to.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = to
	w.Part1 = p
	w.C0 = offset
	w.Parent = p
	p.Parent = parent
	return p
end

local function dress(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if not hum then
		return
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end
	local old = char:FindFirstChild("AstronautSuit")
	if old then old:Destroy() end
	local suit = Instance.new("Folder")
	suit.Name = "AstronautSuit"
	suit.Parent = char
	local tw = torso.Size.X
	local back = torso.Size.Z * 0.5
	piece(suit, torso, { Name = "Pack", Size = Vector3.new(tw * 0.7, torso.Size.Y * 0.85, 0.5), Color = WHITE }, CFrame.new(0, 0, back + 0.26))
	piece(suit, torso, { Name = "PackStripe", Size = Vector3.new(tw * 0.45, 0.12, 0.05), Color = ACCENT, Material = Enum.Material.Neon }, CFrame.new(0, torso.Size.Y * 0.18, back + 0.52))
	for _, sx in { -1, 1 } do
		piece(suit, torso, { Name = "Tank", Shape = Enum.PartType.Cylinder, Size = Vector3.new(torso.Size.Y * 0.95, 0.4, 0.4), Color = GRAY }, CFrame.new(sx * tw * 0.24, 0, back + 0.66) * CFrame.Angles(0, 0, math.rad(90)))
		piece(suit, torso, { Name = "TankCap", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 0.3, 0.3), Color = ACCENT, Material = Enum.Material.Neon }, CFrame.new(sx * tw * 0.24, torso.Size.Y * 0.5, back + 0.66) * CFrame.Angles(0, 0, math.rad(90)))
		-- tobera abajo de cada tanque (de aquí sale el fuego del propulsor)
		local nz = piece(suit, torso, { Name = "Nozzle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 0.34, 0.34), Color = Color3.fromRGB(90, 92, 120) }, CFrame.new(sx * tw * 0.24, -torso.Size.Y * 0.55, back + 0.66) * CFrame.Angles(0, 0, math.rad(90)))
		local a = Instance.new("Attachment")
		a.Name = "Thrust"
		a.Position = Vector3.new(-0.2, 0, 0)
		a.Parent = nz
	end
	local tip = piece(suit, torso, { Name = "AntennaTip", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.22, Color = ACCENT, Material = Enum.Material.Neon }, CFrame.new(tw * 0.3, torso.Size.Y * 0.75, back + 0.3))
	piece(suit, torso, { Name = "Antenna", Size = Vector3.new(0.07, torso.Size.Y * 0.35, 0.07), Color = GRAY }, CFrame.new(tw * 0.3, torso.Size.Y * 0.55, back + 0.3))
	local light = Instance.new("PointLight")
	light.Color = ACCENT
	light.Range = 5
	light.Brightness = 1
	light.Parent = tip
end

local function onPlayer(plr: Player)
	plr.CharacterAppearanceLoaded:Connect(function(char)
		dress(char)
	end)
	plr.CharacterAdded:Connect(function(char)
		task.delay(2, function()
			if char.Parent and not char:FindFirstChild("AstronautSuit") then
				dress(char)
			end
		end)
	end)
	if plr.Character then
		dress(plr.Character)
	end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do
	task.spawn(onPlayer, p)
end
