--!strict
-- Traje de astronauta ENCIMA de la skin de cada jugador: su cuerpo, ropa, cara y pelo se siguen
-- viendo. Se agregan casco de cristal, cuello, placa en el pecho, hombreras, cinturón, puños,
-- rodilleras y botas, más el propulsor de la espalda (sus toberas las enciende JetpackClient).
local Players = game:GetService("Players")

local WHITE = Color3.fromRGB(236, 238, 246)
local GRAY = Color3.fromRGB(170, 176, 196)
local ACCENT = Color3.fromRGB(140, 95, 255)
local DARK = Color3.fromRGB(70, 72, 100)
local ORANGE = Color3.fromRGB(255, 160, 70)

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

	local function get(name: string): BasePart?
		return char:FindFirstChild(name) :: BasePart?
	end
	-- Casco: burbuja de cristal grande (la cara y el pelo se ven adentro) con aro en el cuello
	local head = get("Head")
	if head then
		local hs = math.max(head.Size.X, head.Size.Y, head.Size.Z)
		local d = hs * 1.95
		piece(suit, head, { Name = "Helmet", Shape = Enum.PartType.Ball, Size = Vector3.one * d, Color = Color3.fromRGB(200, 230, 255), Material = Enum.Material.Glass, Transparency = 0.82, Reflectance = 0.25 }, CFrame.new(0, hs * 0.18, 0))
		piece(suit, head, { Name = "HelmetShine", Size = Vector3.new(d * 0.18, d * 0.08, 0.05), Color = Color3.new(1, 1, 1), Material = Enum.Material.Neon, Transparency = 0.35 }, CFrame.new(-d * 0.22, hs * 0.18 + d * 0.26, -d * 0.42) * CFrame.Angles(0, math.rad(-25), math.rad(20)))
		piece(suit, head, { Name = "HelmetRing", Shape = Enum.PartType.Cylinder, Size = Vector3.new(hs * 0.32, d * 0.86, d * 0.86), Color = WHITE }, CFrame.new(0, -hs * 0.62, 0) * CFrame.Angles(0, 0, math.rad(90)))
		piece(suit, head, { Name = "HelmetRingStripe", Shape = Enum.PartType.Cylinder, Size = Vector3.new(hs * 0.08, d * 0.88, d * 0.88), Color = ACCENT, Material = Enum.Material.Neon }, CFrame.new(0, -hs * 0.56, 0) * CFrame.Angles(0, 0, math.rad(90)))
	end
	-- Pecho: placa de control con botones (no tapa toda la ropa)
	local front = -torso.Size.Z * 0.5
	piece(suit, torso, { Name = "ChestPlate", Size = Vector3.new(tw * 0.5, torso.Size.Y * 0.36, 0.18), Color = WHITE }, CFrame.new(0, torso.Size.Y * 0.12, front - 0.09))
	for i, col in { Color3.fromRGB(255, 90, 110), Color3.fromRGB(90, 230, 140), Color3.fromRGB(90, 170, 255) } do
		piece(suit, torso, { Name = "Button", Size = Vector3.new(tw * 0.09, tw * 0.09, 0.06), Color = col, Material = Enum.Material.Neon }, CFrame.new((i - 2) * tw * 0.13, torso.Size.Y * 0.16, front - 0.2))
	end
	piece(suit, torso, { Name = "ChestScreen", Size = Vector3.new(tw * 0.36, torso.Size.Y * 0.08, 0.06), Color = Color3.fromRGB(60, 220, 255), Material = Enum.Material.Neon, Transparency = 0.2 }, CFrame.new(0, torso.Size.Y * 0.03, front - 0.2))
	-- Correas del propulsor sobre los hombros
	for _, sx in { -1, 1 } do
		piece(suit, torso, { Name = "Strap", Size = Vector3.new(tw * 0.12, torso.Size.Y * 1.02, torso.Size.Z + 0.12), Color = DARK }, CFrame.new(sx * tw * 0.3, 0, 0))
	end
	-- Hombreras
	for _, n in { "LeftUpperArm", "RightUpperArm" } do
		local arm = get(n)
		if arm then
			piece(suit, arm, { Name = "ShoulderPad", Size = Vector3.new(arm.Size.X * 1.3, arm.Size.Y * 0.32, arm.Size.Z * 1.3), Color = WHITE }, CFrame.new(0, arm.Size.Y * 0.36, 0))
			piece(suit, arm, { Name = "ShoulderStripe", Size = Vector3.new(arm.Size.X * 1.32, arm.Size.Y * 0.07, arm.Size.Z * 1.32), Color = ORANGE }, CFrame.new(0, arm.Size.Y * 0.2, 0))
		end
	end
	-- Puños de los guantes
	for _, n in { "LeftLowerArm", "RightLowerArm" } do
		local arm = get(n)
		if arm then
			piece(suit, arm, { Name = "Cuff", Size = Vector3.new(arm.Size.X * 1.35, arm.Size.Y * 0.3, arm.Size.Z * 1.35), Color = WHITE }, CFrame.new(0, -arm.Size.Y * 0.36, 0))
			piece(suit, arm, { Name = "CuffStripe", Size = Vector3.new(arm.Size.X * 1.37, arm.Size.Y * 0.07, arm.Size.Z * 1.37), Color = ACCENT, Material = Enum.Material.Neon }, CFrame.new(0, -arm.Size.Y * 0.2, 0))
		end
	end
	-- Cinturón con hebilla
	local lower = get("LowerTorso")
	if lower then
		piece(suit, lower, { Name = "Belt", Size = Vector3.new(lower.Size.X * 1.08, lower.Size.Y * 0.4, lower.Size.Z * 1.12), Color = DARK }, CFrame.new(0, lower.Size.Y * 0.1, 0))
		piece(suit, lower, { Name = "Buckle", Size = Vector3.new(lower.Size.X * 0.24, lower.Size.Y * 0.34, 0.08), Color = ORANGE, Material = Enum.Material.Neon }, CFrame.new(0, lower.Size.Y * 0.1, -lower.Size.Z * 0.56 - 0.04))
	end
	-- Rodilleras y botas
	for _, n in { "LeftLowerLeg", "RightLowerLeg" } do
		local leg = get(n)
		if leg then
			piece(suit, leg, { Name = "KneePad", Size = Vector3.new(leg.Size.X * 0.8, leg.Size.Y * 0.28, 0.16), Color = WHITE }, CFrame.new(0, leg.Size.Y * 0.36, -leg.Size.Z * 0.5 - 0.06))
			piece(suit, leg, { Name = "BootTop", Size = Vector3.new(leg.Size.X * 1.3, leg.Size.Y * 0.42, leg.Size.Z * 1.3), Color = WHITE }, CFrame.new(0, -leg.Size.Y * 0.3, 0))
			piece(suit, leg, { Name = "BootStripe", Size = Vector3.new(leg.Size.X * 1.32, leg.Size.Y * 0.07, leg.Size.Z * 1.32), Color = ORANGE }, CFrame.new(0, -leg.Size.Y * 0.1, 0))
		end
	end
	for _, n in { "LeftFoot", "RightFoot" } do
		local foot = get(n)
		if foot then
			piece(suit, foot, { Name = "Boot", Size = Vector3.new(foot.Size.X * 1.25, foot.Size.Y * 1.25, foot.Size.Z * 1.2), Color = WHITE }, CFrame.new(0, foot.Size.Y * 0.1, -foot.Size.Z * 0.05))
			piece(suit, foot, { Name = "Sole", Size = Vector3.new(foot.Size.X * 1.3, foot.Size.Y * 0.35, foot.Size.Z * 1.28), Color = DARK }, CFrame.new(0, -foot.Size.Y * 0.45, -foot.Size.Z * 0.05))
		end
	end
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
