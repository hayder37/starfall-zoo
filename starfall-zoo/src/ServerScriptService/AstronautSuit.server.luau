--!strict
-- Traje de astronauta para todos: casco de cristal con antena, cuello, mochila de oxígeno con
-- tanques, panel en el pecho, cinturón, guantes y botas. El cuerpo queda blanco como un traje.
local Players = game:GetService("Players")

local WHITE = Color3.fromRGB(236, 238, 246)
local GRAY = Color3.fromRGB(170, 176, 196)
local DARK = Color3.fromRGB(60, 62, 85)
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
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	-- Cuerpo cuadrado y gordito (bloques clásicos de Roblox, más ancho y un poco más bajo)
	if not char:GetAttribute("Blocky") then
		char:SetAttribute("Blocky", true)
		local ok, applied = pcall(function()
			return hum:GetAppliedDescription()
		end)
		if ok and applied then
			local desc = applied:Clone()
			desc.Head, desc.Torso, desc.LeftArm, desc.RightArm, desc.LeftLeg, desc.RightLeg = 0, 0, 0, 0, 0, 0
			desc.Shirt, desc.Pants, desc.GraphicTShirt = 0, 0, 0
			desc.HatAccessory, desc.HairAccessory, desc.FaceAccessory, desc.NeckAccessory = "", "", "", ""
			desc.ShouldersAccessory, desc.FrontAccessory, desc.BackAccessory, desc.WaistAccessory = "", "", "", ""
			pcall(function()
				desc:SetAccessories({}, true)
			end)
			desc.HeightScale = 0.92
			desc.WidthScale = 1.3
			desc.DepthScale = 1.3
			desc.HeadScale = 1.1
			desc.BodyTypeScale = 0
			desc.ProportionScale = 0
			desc.TorsoColor, desc.LeftArmColor, desc.RightArmColor, desc.LeftLegColor, desc.RightLegColor = WHITE, WHITE, WHITE, WHITE, WHITE
			pcall(function()
				hum:ApplyDescription(desc)
			end)
		end
	end
	local old = char:FindFirstChild("AstronautSuit")
	if old then old:Destroy() end
	-- quitar ropa y accesorios (no caben en el casco)
	for _, c in char:GetChildren() do
		if c:IsA("Shirt") or c:IsA("Pants") or c:IsA("ShirtGraphic") or c:IsA("Accessory") then
			c:Destroy()
		end
	end
	local bc = char:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	bc.TorsoColor3 = WHITE
	bc.LeftArmColor3 = WHITE
	bc.RightArmColor3 = WHITE
	bc.LeftLegColor3 = WHITE
	bc.RightLegColor3 = WHITE
	bc.Parent = char

	local head = char:FindFirstChild("Head") :: BasePart?
	local upper = char:FindFirstChild("UpperTorso") :: BasePart?
	local lower = char:FindFirstChild("LowerTorso") :: BasePart?
	if not head or not upper or not lower then
		return
	end
	local suit = Instance.new("Folder")
	suit.Name = "AstronautSuit"
	suit.Parent = char

	-- Casco
	local hs = math.max(head.Size.X, head.Size.Y, head.Size.Z)
	local helmet = piece(suit, head, {
		Name = "Helmet", Shape = Enum.PartType.Ball, Size = Vector3.one * hs * 1.75,
		Material = Enum.Material.Glass, Color = Color3.fromRGB(200, 235, 255), Transparency = 0.45, Reflectance = 0.35,
	}, CFrame.new(0, hs * 0.08, 0))
	piece(suit, head, {
		Name = "Antenna", Size = Vector3.new(0.08, hs * 0.55, 0.08), Color = GRAY,
	}, CFrame.new(hs * 0.45, hs * 0.85, hs * 0.2) * CFrame.Angles(0, 0, math.rad(-12)))
	local tip = piece(suit, head, {
		Name = "AntennaTip", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.22, Color = ACCENT, Material = Enum.Material.Neon,
	}, CFrame.new(hs * 0.51, hs * 1.12, hs * 0.2))
	local light = Instance.new("PointLight")
	light.Color = ACCENT
	light.Range = 5
	light.Brightness = 1.2
	light.Parent = tip
	_ = helmet

	-- Cuello del traje
	local tw = upper.Size.X
	piece(suit, upper, {
		Name = "Collar", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.32, tw * 0.78, tw * 0.78), Color = WHITE,
	}, CFrame.new(0, upper.Size.Y * 0.5, 0) * CFrame.Angles(0, 0, math.rad(90)))
	piece(suit, upper, {
		Name = "CollarGlow", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, tw * 0.8, tw * 0.8), Color = ACCENT, Material = Enum.Material.Neon,
	}, CFrame.new(0, upper.Size.Y * 0.5 - 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)))

	-- Mochila de oxígeno
	local back = upper.Size.Z * 0.5
	piece(suit, upper, {
		Name = "Pack", Size = Vector3.new(tw * 0.82, upper.Size.Y * 0.95, 0.55), Color = WHITE,
	}, CFrame.new(0, 0, back + 0.28))
	piece(suit, upper, {
		Name = "PackStripe", Size = Vector3.new(tw * 0.5, 0.12, 0.05), Color = ACCENT, Material = Enum.Material.Neon,
	}, CFrame.new(0, upper.Size.Y * 0.2, back + 0.57))
	for _, sx in { -1, 1 } do
		piece(suit, upper, {
			Name = "Tank", Shape = Enum.PartType.Cylinder, Size = Vector3.new(upper.Size.Y * 1.05, 0.42, 0.42), Color = GRAY,
		}, CFrame.new(sx * tw * 0.26, -0.05, back + 0.72) * CFrame.Angles(0, 0, math.rad(90)))
		piece(suit, upper, {
			Name = "TankCap", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.14, 0.3, 0.3), Color = ACCENT, Material = Enum.Material.Neon,
		}, CFrame.new(sx * tw * 0.26, upper.Size.Y * 0.55, back + 0.72) * CFrame.Angles(0, 0, math.rad(90)))
	end

	-- Panel del pecho con luces
	piece(suit, upper, {
		Name = "ChestPanel", Size = Vector3.new(tw * 0.42, upper.Size.Y * 0.3, 0.14), Color = DARK,
	}, CFrame.new(0, upper.Size.Y * 0.05, -upper.Size.Z * 0.5 - 0.06))
	for k, col in { Color3.fromRGB(255, 90, 110), Color3.fromRGB(90, 230, 140), Color3.fromRGB(90, 190, 255) } do
		piece(suit, upper, {
			Name = "Light", Size = Vector3.new(0.13, 0.13, 0.05), Color = col, Material = Enum.Material.Neon,
		}, CFrame.new((k - 2) * tw * 0.11, upper.Size.Y * 0.05, -upper.Size.Z * 0.5 - 0.14))
	end

	-- Cinturón
	piece(suit, lower, {
		Name = "Belt", Size = Vector3.new(lower.Size.X * 1.06, 0.26, lower.Size.Z * 1.14), Color = GRAY,
	}, CFrame.new(0, lower.Size.Y * 0.2, 0))
	piece(suit, lower, {
		Name = "Buckle", Size = Vector3.new(0.34, 0.22, 0.06), Color = ACCENT, Material = Enum.Material.Neon,
	}, CFrame.new(0, lower.Size.Y * 0.2, -lower.Size.Z * 0.57 - 0.02))

	-- Guantes, botas y franjas en los brazos
	for _, n in { "LeftHand", "RightHand" } do
		local h = char:FindFirstChild(n) :: BasePart?
		if h then
			piece(suit, h, { Name = "Glove", Size = h.Size * 1.14, Color = GRAY }, CFrame.new())
		end
	end
	for _, n in { "LeftFoot", "RightFoot" } do
		local f = char:FindFirstChild(n) :: BasePart?
		if f then
			piece(suit, f, { Name = "Boot", Size = f.Size * Vector3.new(1.08, 1.2, 1.08), Color = Color3.fromRGB(215, 218, 232) }, CFrame.new(0, f.Size.Y * 0.08, 0))
			piece(suit, f, { Name = "BootStripe", Size = Vector3.new(f.Size.X * 1.2, 0.08, f.Size.Z * 1.17), Color = ACCENT, Material = Enum.Material.Neon }, CFrame.new(0, f.Size.Y * 0.62, 0))
		end
	end
	for _, n in { "LeftUpperArm", "RightUpperArm" } do
		local a = char:FindFirstChild(n) :: BasePart?
		if a then
			piece(suit, a, { Name = "ArmBand", Size = Vector3.new(a.Size.X * 1.08, 0.16, a.Size.Z * 1.08), Color = ACCENT, Material = Enum.Material.Neon }, CFrame.new(0, a.Size.Y * 0.15, 0))
		end
	end
	for _, n in { "LeftLowerLeg", "RightLowerLeg" } do
		local l = char:FindFirstChild(n) :: BasePart?
		if l then
			piece(suit, l, { Name = "KneePad", Size = Vector3.new(l.Size.X * 0.8, l.Size.Y * 0.3, 0.12), Color = GRAY }, CFrame.new(0, l.Size.Y * 0.38, -l.Size.Z * 0.5 - 0.03))
		end
	end
end

local function onPlayer(plr: Player)
	plr.CharacterAppearanceLoaded:Connect(function(char)
		dress(char)
	end)
	plr.CharacterAdded:Connect(function(char)
		-- en Studio a veces la apariencia ya cargó: vestir igual tras un momento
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
