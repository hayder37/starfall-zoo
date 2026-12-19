--!strict
-- Estilo general de la interfaz: todo más pequeño (más aún en pantallas chicas), el menú de la
-- izquierda ordenado para que no se salga de la pantalla, y botones de colores vivos.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local pg = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local SKIP = { Freecam = true, TouchGui = true, BubbleChat = true, Chat = true }
local RAIL_COLORS = {
	["Probabilidades"] = Color3.fromRGB(140, 90, 255),
	["Índice"] = Color3.fromRGB(70, 150, 255),
	["Mascotas"] = Color3.fromRGB(50, 185, 105),
	["Mejoras"] = Color3.fromRGB(255, 140, 40),
	["Regalos"] = Color3.fromRGB(255, 85, 155),
	["Ir al centro"] = Color3.fromRGB(30, 180, 200),
	["Mi corral"] = Color3.fromRGB(30, 180, 200),
	["Mercado"] = Color3.fromRGB(235, 170, 30),
}
RAIL_COLORS["Misiones"] = Color3.fromRGB(40, 175, 150)
RAIL_COLORS["Semanal"] = Color3.fromRGB(255, 100, 70)
RAIL_COLORS["Ruleta"] = Color3.fromRGB(215, 60, 200)
RAIL_COLORS["Social"] = Color3.fromRGB(60, 140, 235)
RAIL_COLORS["Pases"] = Color3.fromRGB(40, 200, 120)
RAIL_COLORS["Logros"] = Color3.fromRGB(230, 150, 30)
RAIL_COLORS["Renacer"] = Color3.fromRGB(160, 80, 240)
RAIL_COLORS["Evento"] = Color3.fromRGB(220, 50, 70)
local ORDER = { "Probabilidades", "Índice", "Mascotas", "Mejoras", "Misiones", "Regalos", "Semanal", "Ruleta", "Ir al centro", "Mercado", "Social", "Pases", "Logros", "Renacer", "Evento" }

local RIGHT = { ["Misiones"] = true, ["Regalos"] = true, ["Semanal"] = true, ["Ruleta"] = true, ["Logros"] = true, ["Renacer"] = true, ["Evento"] = true }

local function uiScale(): number
	local h = camera.ViewportSize.Y
	if h < 520 then
		return 0.6
	elseif h < 760 then
		return 0.7
	end
	return 0.8
end

local function isRail(b: Instance): boolean
	if b:GetAttribute("Styled") == true then
		return true
	end
	return b:IsA("TextButton") and b.AnchorPoint.X == 0 and b.Position.X.Offset == 20 and b.Position.X.Scale == 0
end

local function railKey(b: TextButton): string
	if b.Text == "Mi corral" or b.Text == "Mi cúpula" then
		return "Ir al centro"
	end
	return b.Text
end

local rails: { TextButton } = {}

-- Menú de la izquierda: baldosas cuadradas con ícono grande y nombre abajo (en dos columnas)
local ICONS = {
	["Probabilidades"] = "🎲", ["Índice"] = "📖", ["Mascotas"] = "🐾", ["Mejoras"] = "⚡",
	["Regalos"] = "🎁", ["Ir al centro"] = "🏠", ["Mercado"] = "🥚", ["Misiones"] = "📜",
	["Semanal"] = "📅", ["Ruleta"] = "🎰",
	["Social"] = "👥", ["Pases"] = "💎", ["Logros"] = "🏅", ["Renacer"] = "🌟", ["Evento"] = "🎄",
}
local CAPTIONS = { ["Mercado"] = "Tienda", ["Ir al centro"] = "Mi corral", ["Probabilidades"] = "Suerte" }
local TweenService0 = game:GetService("TweenService")

local function styleRail(b: TextButton)
	if b:GetAttribute("Styled") then return end
	b:SetAttribute("Styled", true)
	table.insert(rails, b)
	b.TextTransparency = 1 -- el texto real lo usan los scripts; se muestra con ícono + nombre
	b.AutoButtonColor = false
	local cr = b:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	cr.CornerRadius = UDim.new(0.22, 0)
	cr.Parent = b
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.new(1, 1, 1)
	s.Transparency = 0.15
	s.Thickness = 2.5
	s.Parent = b
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(165, 160, 190))
	g.Rotation = 90
	g.Parent = b
	-- brillo arriba
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.6
	shine.BorderSizePixel = 0
	shine.Position = UDim2.new(0.12, 0, 0.06, 0)
	shine.Size = UDim2.new(0.76, 0, 0.07, 0)
	local sc = Instance.new("UICorner")
	sc.CornerRadius = UDim.new(1, 0)
	sc.Parent = shine
	shine.Parent = b
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.4)
	icon.Size = UDim2.fromScale(0.62, 0.52)
	icon.TextScaled = true
	icon.Font = Enum.Font.FredokaOne
	icon.Parent = b
	local cap = Instance.new("TextLabel")
	cap.Name = "Caption"
	cap.BackgroundTransparency = 1
	cap.AnchorPoint = Vector2.new(0.5, 1)
	cap.Position = UDim2.new(0.5, 0, 1, -4)
	cap.Size = UDim2.new(1, -6, 0.27, 0)
	cap.TextScaled = true
	cap.Font = Enum.Font.FredokaOne
	cap.TextColor3 = Color3.new(1, 1, 1)
	cap.Parent = b
	local cs = Instance.new("UIStroke")
	cs.Color = Color3.fromRGB(25, 15, 45)
	cs.Thickness = 1.6
	cs.Parent = cap
	local function sync()
		local key = railKey(b)
		icon.Text = ICONS[key] or ICONS[b.Text] or "⭐"
		cap.Text = CAPTIONS[key] or b.Text
	end
	sync()
	b:GetPropertyChangedSignal("Text"):Connect(sync)
	-- al pasar el mouse el ícono se inclina y crece
	b.MouseEnter:Connect(function()
		TweenService0:Create(icon, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = -10, Size = UDim2.fromScale(0.74, 0.6) }):Play()
		TweenService0:Create(s, TweenInfo.new(0.15), { Transparency = 0 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService0:Create(icon, TweenInfo.new(0.2), { Rotation = 0, Size = UDim2.fromScale(0.62, 0.52) }):Play()
		TweenService0:Create(s, TweenInfo.new(0.2), { Transparency = 0.15 }):Play()
	end)
	b.Activated:Connect(function()
		icon.Rotation = 12
		TweenService0:Create(icon, TweenInfo.new(0.35, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Rotation = 0 }):Play()
	end)
end

local function layout()
	local s = uiScale()
	table.sort(rails, function(a, b)
		local ia = table.find(ORDER, railKey(a)) or 99
		local ib = table.find(ORDER, railKey(b)) or 99
		return ia < ib
	end)
	local tile = math.floor(84 * s)
	local gap = math.floor(8 * s)
	-- izquierda: tienda, mascotas, mejoras...  derecha: premios (misiones, regalos, semanal, ruleta)
	local left, right = {}, {}
	for _, b in rails do
		table.insert(if RIGHT[railKey(b)] then right else left, b)
	end
	local pos: { [TextButton]: UDim2 } = {}
	local function place(list: { TextButton }, onRight: boolean)
		local rows = math.ceil(#list / 2)
		local total = rows * (tile + gap) - gap
		for i, b in list do
			local col = (i - 1) % 2
			local row = (i - 1) // 2
			local y = -total / 2 + row * (tile + gap) + 30 * s
			pos[b] = if onRight
				then UDim2.new(1, -14 - tile - (1 - col) * (tile + gap), 0.5, y)
				else UDim2.new(0, 14 + col * (tile + gap), 0.5, y)
		end
	end
	place(left, false)
	place(right, true)
	for i, b in rails do
		if b.Parent then
			b.Position = pos[b] or b.Position
			b.Size = UDim2.fromOffset(tile, tile)
			local own = b:FindFirstChildOfClass("UIScale")
			if own and own.Name == "AutoScale" then own:Destroy() end
			local col = RAIL_COLORS[railKey(b)] or RAIL_COLORS[b.Text]
			if col then
				b.BackgroundColor3 = col
			end
		end
	end
end

local function scaleChild(c: Instance)
	if not c:IsA("GuiObject") then return end
	if c.Size.X.Scale >= 0.99 and c.Size.Y.Scale >= 0.99 then return end -- capas de pantalla completa
	if isRail(c) then
		-- los botones del menú se dimensionan en layout(), sin UIScale
		styleRail(c :: TextButton)
		return
	end
	local u = c:FindFirstChild("AutoScale") :: UIScale?
	if not u then
		local own = c:FindFirstChildOfClass("UIScale")
		if own then
			-- ya tiene su propia escala (animación): la usamos como tamaño base
			own.Scale = uiScale()
			return
		end
		u = Instance.new("UIScale")
		u.Name = "AutoScale"
		u.Parent = c
	end
	u.Scale = uiScale()
end

local function hookGui(g: Instance)
	if not g:IsA("ScreenGui") or SKIP[g.Name] then return end
	for _, c in g:GetChildren() do
		scaleChild(c)
	end
	g.ChildAdded:Connect(function(c)
		task.defer(function()
			scaleChild(c)
			layout()
		end)
	end)
	layout()
end

for _, g in pg:GetChildren() do
	hookGui(g)
end
pg.ChildAdded:Connect(function(g)
	task.wait(0.2)
	hookGui(g)
end)
camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and not SKIP[g.Name] then
			for _, c in g:GetChildren() do
				local u = c:FindFirstChild("AutoScale") :: UIScale?
				if u then u.Scale = uiScale() end
			end
		end
	end
	layout()
end)
-- los textos del menú cambian (Ir al centro / Mi corral): reordenar de vez en cuando
task.spawn(function()
	while true do
		task.wait(2)
		layout()
	end
end)

-- ===== Pulido general: que nada se vea plano =====
-- Tarjetas oscuras con degradado y un borde de luz; botones con volumen, borde y rebote al tocar.
local TweenService = game:GetService("TweenService")
local POLISH_SKIP = { Crosshair = true }

local function lum(c: Color3): number
	return c.R * 0.3 + c.G * 0.59 + c.B * 0.11
end

local function bounce(b: GuiButton)
	-- los elementos sueltos en pantalla ya usan su UIScale para el tamaño: no tocarlos
	if b.Parent and b.Parent:IsA("ScreenGui") or b:FindFirstChildOfClass("UIScale") then
		return
	end
	local sc = Instance.new("UIScale")
	sc.Name = "Press"
	sc.Parent = b
	b.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.07), { Scale = 0.93 }):Play()
	end)
	local function up()
		TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
end

local function polish(d: Instance)
	if not d:IsA("GuiObject") or d:GetAttribute("Polished") then
		return
	end
	if d:FindFirstAncestorWhichIsA("ViewportFrame") then
		return
	end
	local size = d.AbsoluteSize
	if d:IsA("TextButton") or d:IsA("ImageButton") then
		if d.BackgroundTransparency > 0.5 or size.Y < 22 or size.X < 22 then
			return
		end
		d:SetAttribute("Polished", true)
		if d:IsA("TextButton") and (d.Font == Enum.Font.GothamBlack or d.Font == Enum.Font.GothamBold) then
			d.Font = Enum.Font.FredokaOne
		end
		if not d:FindFirstChildOfClass("UIGradient") then
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190))
			g.Rotation = 90
			g.Parent = d
		end
		local hasBorder = false
		for _, c in d:GetChildren() do
			if c:IsA("UIStroke") and c.ApplyStrokeMode == Enum.ApplyStrokeMode.Border then
				hasBorder = true
			end
		end
		if not hasBorder then
			local st = Instance.new("UIStroke")
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Thickness = 2
			st.Transparency = 0.25
			st.Color = d.BackgroundColor3:Lerp(Color3.new(1, 1, 1), 0.3)
			st.Parent = d
			d:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
				st.Color = d.BackgroundColor3:Lerp(Color3.new(1, 1, 1), 0.3)
			end)
		end
		bounce(d)
	elseif d:IsA("Frame") then
		if d.BackgroundTransparency > 0.35 or size.X < 70 or size.Y < 40 then
			return
		end
		if lum(d.BackgroundColor3) > 0.32 then
			return
		end
		d:SetAttribute("Polished", true)
		if not d:FindFirstChildOfClass("UIGradient") then
			local g = Instance.new("UIGradient")
			g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 170, 190))
			g.Rotation = 90
			g.Parent = d
		end
		if not d:FindFirstChildOfClass("UIStroke") then
			local st = Instance.new("UIStroke")
			st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			st.Thickness = 1.5
			st.Color = Color3.fromRGB(190, 175, 255)
			st.Transparency = 0.7
			st.Parent = d
		end
	end
end

local function hookPolish(g: Instance)
	if not g:IsA("ScreenGui") or SKIP[g.Name] or POLISH_SKIP[g.Name] then return end
	for _, d in g:GetDescendants() do
		polish(d)
	end
	g.DescendantAdded:Connect(function(d)
		task.defer(polish, d)
	end)
end
for _, g in pg:GetChildren() do
	hookPolish(g)
end
pg.ChildAdded:Connect(function(g)
	task.wait(0.25)
	hookPolish(g)
end)
-- algunos se crean ocultos (tamaño 0): revisar de nuevo al abrirse
task.spawn(function()
	while true do
		task.wait(1.5)
		for _, g in pg:GetChildren() do
			if g:IsA("ScreenGui") and g.Enabled and not SKIP[g.Name] and not POLISH_SKIP[g.Name] then
				for _, d in g:GetDescendants() do
					if not d:GetAttribute("Polished") and d:IsA("GuiObject") and d.Visible then
						polish(d)
					end
				end
			end
		end
	end
end)
