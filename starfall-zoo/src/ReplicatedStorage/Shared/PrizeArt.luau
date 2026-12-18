--!strict
-- Premios en 3D con piezas (mismo estilo cúbico que las mascotas): monedas, pociones,
-- diamante y los huevos reales del juego. Se usan en la ruleta, las cajas y los regalos.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PrizeArt = {}

local GOLD = Color3.fromRGB(255, 196, 40)
local GOLD_DARK = Color3.fromRGB(214, 140, 20)
local GOLD_LIGHT = Color3.fromRGB(255, 236, 140)

local function part(m: Model, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end

-- estrella cuadrada (dos cubos girados), como las de la interfaz
local function star(m: Model, cf: CFrame, s: number, color: Color3)
	part(m, Vector3.new(s, s, 0.12), cf, color, Enum.Material.SmoothPlastic)
	part(m, Vector3.new(s, s, 0.12), cf * CFrame.Angles(0, 0, math.rad(45)), color, Enum.Material.SmoothPlastic)
end

local function coin(m: Model, cf: CFrame, r: number)
	-- moneda gorda: borde oscuro, cara clara y estrella en relieve
	local face = cf * CFrame.Angles(0, math.rad(90), 0)
	part(m, Vector3.new(r * 0.36, r * 2, r * 2), face, GOLD_DARK, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	part(m, Vector3.new(r * 0.42, r * 1.62, r * 1.62), face, GOLD, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	star(m, cf * CFrame.new(0, 0, -r * 0.24), r * 0.62, GOLD_LIGHT)
	star(m, cf * CFrame.new(0, 0, r * 0.24), r * 0.62, GOLD_LIGHT)
	-- brillo
	part(m, Vector3.new(r * 0.22, r * 0.5, 0.1), cf * CFrame.new(-r * 0.55, r * 0.45, -r * 0.25) * CFrame.Angles(0, 0, math.rad(35)), Color3.new(1, 1, 1), Enum.Material.Neon)
end

local function potion(m: Model, liquid: Color3, kind: string)
	local glass = Color3.fromRGB(200, 235, 255)
	-- botella cúbica: vidrio, líquido brillante, cuello, corcho
	local body = part(m, Vector3.new(2.6, 2.6, 2.6), CFrame.new(0, 0, 0), glass, Enum.Material.Glass)
	body.Transparency = 0.55
	part(m, Vector3.new(2.25, 1.75, 2.25), CFrame.new(0, -0.35, 0), liquid, Enum.Material.Neon)
	part(m, Vector3.new(2.28, 0.18, 2.28), CFrame.new(0, 0.52, 0), liquid:Lerp(Color3.new(1, 1, 1), 0.45), Enum.Material.Neon)
	local neck = part(m, Vector3.new(1.1, 0.9, 1.1), CFrame.new(0, 1.75, 0), glass, Enum.Material.Glass)
	neck.Transparency = 0.45
	part(m, Vector3.new(1.25, 0.6, 1.25), CFrame.new(0, 2.45, 0), Color3.fromRGB(150, 95, 50))
	part(m, Vector3.new(1.4, 0.18, 1.4), CFrame.new(0, 2.05, 0), Color3.fromRGB(110, 60, 140))
	-- burbujas
	part(m, Vector3.new(0.35, 0.35, 0.35), CFrame.new(0.55, -0.1, -1.0), Color3.new(1, 1, 1), Enum.Material.Neon)
	part(m, Vector3.new(0.22, 0.22, 0.22), CFrame.new(0.25, 0.25, -1.05), Color3.new(1, 1, 1), Enum.Material.Neon)
	-- etiqueta al frente con su símbolo
	part(m, Vector3.new(1.5, 1.2, 0.1), CFrame.new(-0.2, -0.3, -1.33), Color3.fromRGB(255, 248, 225))
	if kind == "money" then
		coin(m, CFrame.new(-0.2, -0.3, -1.45), 0.42)
	else
		local c = Color3.fromRGB(60, 190, 80)
		for _, o in { Vector2.new(-0.22, 0.22), Vector2.new(0.22, 0.22), Vector2.new(-0.22, -0.22), Vector2.new(0.22, -0.22) } do
			part(m, Vector3.new(0.4, 0.4, 0.14), CFrame.new(-0.2 + o.X, -0.25 + o.Y, -1.42) * CFrame.Angles(0, 0, math.rad(45)), c)
		end
		part(m, Vector3.new(0.1, 0.45, 0.12), CFrame.new(0.0, -0.7, -1.42) * CFrame.Angles(0, 0, math.rad(25)), Color3.fromRGB(40, 130, 50))
	end
	-- brillo del vidrio
	part(m, Vector3.new(0.18, 1.6, 0.1), CFrame.new(-1.0, 0.2, -1.32), Color3.new(1, 1, 1), Enum.Material.Neon).Transparency = 0.2
end

local function gem(m: Model)
	local tilt = CFrame.Angles(math.rad(45), 0, math.rad(45))
	local outer = part(m, Vector3.new(2.6, 2.6, 2.6), tilt, Color3.fromRGB(120, 230, 255), Enum.Material.Glass)
	outer.Transparency = 0.25
	part(m, Vector3.new(1.7, 1.7, 1.7), tilt, Color3.fromRGB(60, 200, 255), Enum.Material.Neon)
	star(m, CFrame.new(1.6, 1.5, -1.0), 0.6, Color3.new(1, 1, 1))
	star(m, CFrame.new(-1.5, -1.2, -1.0), 0.4, Color3.new(1, 1, 1))
end

-- Devuelve un modelo nuevo para ese premio (o nil si no se conoce)
function PrizeArt.build(art: string?): Model?
	if not art then return nil end
	local m = Instance.new("Model")
	m.Name = art
	m.WorldPivot = CFrame.new() -- sin giro: el frente mira a -Z
	if art == "coin1" then
		coin(m, CFrame.new(), 1.4)
	elseif art == "coin3" then
		coin(m, CFrame.new(-0.9, -0.5, 0.4) * CFrame.Angles(0, 0, math.rad(-12)), 1.05)
		coin(m, CFrame.new(0.9, -0.4, 0.3) * CFrame.Angles(0, 0, math.rad(14)), 1.05)
		coin(m, CFrame.new(0, 0.6, -0.2), 1.15)
	elseif art == "potion_money" then
		potion(m, Color3.fromRGB(255, 190, 30), "money")
	elseif art == "potion_luck" then
		potion(m, Color3.fromRGB(70, 230, 100), "luck")
	elseif art == "gem" then
		gem(m)
	elseif art:sub(1, 4) == "egg:" then
		local eggs = ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("Eggs")
		local src = eggs and eggs:FindFirstChild(art:sub(5))
		if not (src and src:IsA("BasePart")) then return nil end
		local c = src:Clone()
		c.Anchored = true
		c.CFrame = CFrame.new()
		for _, x in c:GetChildren() do
			if x:IsA("Light") or x:IsA("ParticleEmitter") or x:IsA("BillboardGui") or x:IsA("Script") then x:Destroy() end
		end
		c.Parent = m
	else
		return nil
	end
	return m
end

-- Vista 3D lista para poner en la interfaz. Gira despacio si spin = true.
local spinning: { { m: Model, base: CFrame, t: number, speed: number } } = {}
local started = false
function PrizeArt.view(parent: Instance, art: string?, opts: { zoom: number?, spin: boolean?, yaw: number? }?): ViewportFrame
	local o = opts or {}
	local vp = Instance.new("ViewportFrame")
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1, 1)
	vp.Ambient = Color3.fromRGB(215, 210, 235)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-0.6, -1, -0.8)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = parent
	local m = PrizeArt.build(art)
	if m then
		local cf, size = m:GetBoundingBox()
		m.WorldPivot = CFrame.new(cf.Position)
		local base = CFrame.Angles(0, math.rad(o.yaw or 22), 0)
		m:PivotTo(base)
		m.Parent = vp
		local r = size.Magnitude
		cam.CFrame = CFrame.lookAt(Vector3.new(0, r * 0.25, -r * 1.75 * (o.zoom or 1)), Vector3.zero)
		if o.spin then
			table.insert(spinning, { m = m, base = base, t = math.random() * 6, speed = 1 })
			if not started then
				started = true
				game:GetService("RunService").RenderStepped:Connect(function(dt)
					for i = #spinning, 1, -1 do
						local s = spinning[i]
						if not s.m:IsDescendantOf(game) then
							table.remove(spinning, i)
						else
							s.t += dt
							s.m:PivotTo(CFrame.new(0, math.sin(s.t * 2.2) * 0.15, 0) * CFrame.Angles(0, math.sin(s.t * 0.9) * 0.6, math.sin(s.t * 1.3) * 0.08) * s.base)
						end
					end
				end)
			end
		end
	end
	return vp
end

return PrizeArt
