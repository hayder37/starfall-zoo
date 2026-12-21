--!strict
-- UiKit: piezas con look de juego (bisel 3D, cintas, etiquetas, pedestales, estallidos).
-- Todo se dibuja en gris y se tiñe con ImageColor3, así un mismo dibujo sirve para cualquier color.
local TweenService = game:GetService("TweenService")
local UiArt = require(script.Parent.UiArt)

local UiKit = {}
local INK = Color3.fromRGB(28, 14, 48)
UiKit.INK = INK

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

-- texto gordo con borde oscuro
function UiKit.text(parent: Instance, text: string, size: number, color: Color3?, strokeTh: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextSize = size
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.TextWrapped = false
	l.Parent = parent
	if (strokeTh or 2) > 0 then
		local s = Instance.new("UIStroke")
		s.Color = INK
		s.Thickness = strokeTh or 2
		s.LineJoinMode = Enum.LineJoinMode.Round
		s.Parent = l
	end
	return l
end

-- tarjeta con bisel (9-slice). small = esquinas más chicas
function UiKit.bevel(parent: Instance, color: Color3, small: boolean?): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Name = "Bevel"
	i.BackgroundTransparency = 1
	i.Image = if small then UiArt.bevelSmall else UiArt.bevel
	i.ImageColor3 = color
	i.ScaleType = Enum.ScaleType.Slice
	if small then
		i.SliceCenter = Rect.new(24, 24, 104, 96)
	else
		i.SliceCenter = Rect.new(32, 32, 96, 84)
	end
	i.SliceScale = if small then 0.5 else 0.55
	i.Parent = parent
	return i
end

-- botón con bisel, se hunde al apretar
function UiKit.button(parent: Instance, text: string, color: Color3, size: number?): (ImageButton, TextLabel)
	local b = Instance.new("ImageButton")
	b.Name = "KitButton"
	b.BackgroundTransparency = 1
	b.Image = UiArt.bevel
	b.ImageColor3 = color
	b.ScaleType = Enum.ScaleType.Slice
	b.SliceCenter = Rect.new(32, 32, 96, 84)
	b.SliceScale = 0.5
	b.AutoButtonColor = false
	b:SetAttribute("Polished", true)
	b.Parent = parent
	local t = UiKit.text(b, text, size or 20, Color3.new(1, 1, 1), 2.5)
	t.Size = UDim2.new(1, -16, 1, -10)
	t.Position = UDim2.fromOffset(8, 2)
	t.TextScaled = false
	t.TextWrapped = true
	local sc = Instance.new("UIScale")
	sc.Parent = b
	b.MouseEnter:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.12), { Scale = 1.04 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.06), { Scale = 0.95 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1.04 }):Play()
	end)
	return b, t
end

-- cinta con colas para títulos de sección
function UiKit.ribbon(parent: Instance, text: string, color: Color3, w: number, h: number?): ImageLabel
	local hh = h or 46
	local r = Instance.new("ImageLabel")
	r.Name = "Ribbon"
	r.BackgroundTransparency = 1
	r.Image = UiArt.ribbon
	r.ImageColor3 = color
	r.Size = UDim2.fromOffset(w, hh)
	r.Parent = parent
	local t = UiKit.text(r, text, math.floor(hh * 0.42), Color3.new(1, 1, 1), 2)
	t.Position = UDim2.fromScale(0.12, 0.1)
	t.Size = UDim2.fromScale(0.76, 0.58)
	t.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = math.floor(hh * 0.42)
	c.Parent = t
	return r
end

-- etiqueta de precio colgando
function UiKit.tag(parent: Instance, text: string, color: Color3, w: number?, h: number?): ImageLabel
	local tg = Instance.new("ImageLabel")
	tg.Name = "PriceTag"
	tg.BackgroundTransparency = 1
	tg.Image = UiArt.tag
	tg.ImageColor3 = color
	tg.Size = UDim2.fromOffset(w or 110, h or 46)
	tg.Parent = parent
	local t = UiKit.text(tg, text, 18, Color3.new(1, 1, 1), 2)
	t.Position = UDim2.fromScale(0.22, 0.08)
	t.Size = UDim2.fromScale(0.72, 0.72)
	t.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 20
	c.Parent = t
	return tg
end

function UiKit.pedestal(parent: Instance, color: Color3): ImageLabel
	local p = Instance.new("ImageLabel")
	p.Name = "Pedestal"
	p.BackgroundTransparency = 1
	p.Image = UiArt.pedestal
	p.ImageColor3 = color
	p.Parent = parent
	return p
end

-- estallido con texto (porcentajes, "NUEVO")
function UiKit.burst(parent: Instance, text: string, color: Color3, size: number?): ImageLabel
	local s = size or 52
	local b = Instance.new("ImageLabel")
	b.Name = "Burst"
	b.BackgroundTransparency = 1
	b.Image = UiArt.burst
	b.ImageColor3 = color
	b.Size = UDim2.fromOffset(s, s)
	b.Rotation = -10
	b.Parent = parent
	local t = UiKit.text(b, text, math.floor(s * 0.3), Color3.new(1, 1, 1), 2)
	t.Size = UDim2.fromScale(0.8, 0.8)
	t.Position = UDim2.fromScale(0.1, 0.1)
	t.TextScaled = true
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = math.floor(s * 0.32)
	c.Parent = t
	return b
end

function UiKit.badge(parent: Instance, ok: boolean, size: number?): ImageLabel
	local b = Instance.new("ImageLabel")
	b.BackgroundTransparency = 1
	b.Image = if ok then UiArt.badgeOk else UiArt.badgeNo
	b.Size = UDim2.fromOffset(size or 26, size or 26)
	b.Parent = parent
	return b
end

-- rayas diagonales que se deslizan (para cabeceras y escenarios)
function UiKit.stripes(parent: GuiObject, transparency: number?, tile: number?): ImageLabel
	local holder = Instance.new("Frame")
	holder.Name = "StripesClip"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromScale(1, 1)
	holder.ClipsDescendants = true
	holder.ZIndex = parent.ZIndex
	holder.Parent = parent
	local c = parent:FindFirstChildOfClass("UICorner")
	if c then c:Clone().Parent = holder end
	local s = Instance.new("ImageLabel")
	s.BackgroundTransparency = 1
	s.Image = UiArt.stripes
	s.ImageTransparency = transparency or 0.9
	s.ScaleType = Enum.ScaleType.Tile
	local t = tile or 40
	s.TileSize = UDim2.fromOffset(t, t)
	s.Size = UDim2.new(1, t, 1, 0)
	s.Position = UDim2.fromOffset(-t, 0)
	s.ZIndex = parent.ZIndex
	s.Parent = holder
	return s
end

-- cielo de estrellitas de fondo
function UiKit.starfield(parent: GuiObject, transparency: number?): ImageLabel
	local s = Instance.new("ImageLabel")
	s.Name = "Starfield"
	s.BackgroundTransparency = 1
	s.Image = UiArt.starfield
	s.ImageTransparency = transparency or 0.55
	s.ScaleType = Enum.ScaleType.Tile
	s.TileSize = UDim2.fromOffset(128, 128)
	s.Size = UDim2.fromScale(1, 1)
	s.ZIndex = parent.ZIndex
	s.Parent = parent
	return s
end

-- escenario redondo: fondo de color con rayos y estrellas
function UiKit.stage(parent: Instance, color: Color3): Frame
	local st = Instance.new("Frame")
	st.Name = "KitStage"
	st.BackgroundColor3 = color:Lerp(Color3.new(0, 0, 0), 0.35)
	st.ClipsDescendants = true
	corner(st, 14)
	st.Parent = parent
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.15), color:Lerp(Color3.new(0, 0, 0), 0.6))
	g.Rotation = 90
	g.Parent = st
	local rays = Instance.new("ImageLabel")
	rays.BackgroundTransparency = 1
	rays.Image = UiArt.rays
	rays.ImageColor3 = Color3.new(1, 1, 1)
	rays.ImageTransparency = 0.82
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.55)
	rays.Size = UDim2.fromScale(1.6, 1.6)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXX
	rays.Parent = st
	TweenService:Create(rays, TweenInfo.new(24, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	UiKit.starfield(st, 0.5)
	local s = Instance.new("UIStroke")
	s.Color = INK
	s.Thickness = 3
	s.Parent = st
	return st
end

-- Brillo que cruza un botón de lado a lado. Se anima el Offset de un degradado (no píxeles),
-- así se ve fluido aunque el juego vaya a pocos FPS.
function UiKit.shine(g: GuiObject, every: number?)
	local holder = Instance.new("Frame")
	holder.Name = "Shine"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, -8, 1, -12)
	holder.Position = UDim2.fromOffset(4, 4)
	holder.ClipsDescendants = true
	holder.ZIndex = g.ZIndex + 1
	holder.Parent = g
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = holder
	local band = Instance.new("Frame")
	band.BackgroundColor3 = Color3.new(1, 1, 1)
	band.BorderSizePixel = 0
	band.Size = UDim2.fromScale(1, 1)
	band.ZIndex = g.ZIndex + 1
	band.Parent = holder
	local gr = Instance.new("UIGradient")
	gr.Rotation = 20
	gr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.42, 1),
		NumberSequenceKeypoint.new(0.5, 0.45),
		NumberSequenceKeypoint.new(0.58, 1),
		NumberSequenceKeypoint.new(1, 1),
	})
	gr.Offset = Vector2.new(-1, 0)
	gr.Parent = band
	TweenService:Create(gr, TweenInfo.new(0.9, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, every or 1.4), { Offset = Vector2.new(1, 0) }):Play()
	return holder
end

-- degradado arcoíris que gira (se anima la rotación del degradado: fluido)
local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 90)),
	ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 170, 40)),
	ColorSequenceKeypoint.new(0.34, Color3.fromRGB(255, 235, 60)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(80, 230, 120)),
	ColorSequenceKeypoint.new(0.67, Color3.fromRGB(60, 190, 255)),
	ColorSequenceKeypoint.new(0.84, Color3.fromRGB(150, 100, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 80, 200)),
})
UiKit.RAINBOW = RAINBOW
function UiKit.rainbow(g: Instance, speed: number?): UIGradient
	local gr = Instance.new("UIGradient")
	gr.Color = RAINBOW
	gr.Parent = g
	TweenService:Create(gr, TweenInfo.new(speed or 4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
	return gr
end

-- balanceo suave (solo rotación: no se ve a saltos)
function UiKit.sway(g: GuiObject, deg: number, period: number)
	g.Rotation = -deg
	TweenService:Create(g, TweenInfo.new(period, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Rotation = deg }):Play()
end

return UiKit
