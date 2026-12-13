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
local ORDER = { "Probabilidades", "Índice", "Mascotas", "Mejoras", "Regalos", "Ir al centro", "Mercado" }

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
	return b:IsA("TextButton") and b.AnchorPoint.X == 0 and (b.Position.X.Offset == 20 or b:GetAttribute("Styled") == true) and b.Position.X.Scale == 0
end

local function railKey(b: TextButton): string
	if b.Text == "Mi corral" or b.Text == "Mi cúpula" then
		return "Ir al centro"
	end
	return b.Text
end

local rails: { TextButton } = {}

local function styleRail(b: TextButton)
	if b:GetAttribute("Styled") then return end
	b:SetAttribute("Styled", true)
	table.insert(rails, b)
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.FredokaOne
	b.TextSize = 18
	local s = Instance.new("UIStroke")
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.new(1, 1, 1)
	s.Transparency = 0.55
	s.Thickness = 2
	s.Parent = b
	local ts = Instance.new("UIStroke")
	ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ts.Color = Color3.fromRGB(30, 20, 50)
	ts.Thickness = 1.5
	ts.Parent = b
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 200))
	g.Rotation = 90
	g.Parent = b
end

local function layout()
	local s = uiScale()
	table.sort(rails, function(a, b)
		local ia = table.find(ORDER, railKey(a)) or 99
		local ib = table.find(ORDER, railKey(b)) or 99
		return ia < ib
	end)
	local step = 50 * s
	local total = step * #rails
	for i, b in rails do
		if b.Parent then
			b.Position = UDim2.new(0, 14, 0.5, -total / 2 + (i - 1) * step + 40 * s)
			b.Size = UDim2.fromOffset(math.floor(150 * s), math.floor(44 * s))
			b.TextSize = math.floor(19 * s)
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
