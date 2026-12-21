--!strict
-- Barra rápida y mochila propias (reemplazan la mochila gris de Roblox).
-- Abajo: el arma y los grupos de huevos/mascotas con su modelo 3D, número de tecla y cantidad.
-- Botón o tecla ` / | : abre la mochila con TODOS sus espacios: los llenos, los vacíos y los
-- bloqueados que se abren con la mejora "Mochila". Así se ve cuánto cabe y qué da cada mejora.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local Rarities = require(ReplicatedStorage.Shared.Rarities)
local Eco = require(ReplicatedStorage.Shared.Economy)
local Kit = require(ReplicatedStorage.Shared.UiKit)
local KArt = require(ReplicatedStorage.Shared.UiArt)
local assets = ReplicatedStorage:WaitForChild("Assets")
local stateRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("State") :: RemoteEvent

task.spawn(function()
	for _ = 1, 20 do
		if pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end) then
			return
		end
		task.wait(0.5)
	end
end)

local TILE = Color3.fromRGB(38, 32, 72)
local TEXT = Color3.fromRGB(240, 236, 255)
local MUTED = Color3.fromRGB(175, 168, 215)
local GOLD = Color3.fromRGB(255, 200, 80)
local SLOT = 72

local gui = Instance.new("ScreenGui")
gui.Name = "Inventory"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 4
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(p: Instance, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end
local function stroke(p: Instance, color: Color3, th: number): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = th
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
	return s
end
local function gradient(p: Instance, bottom: Color3)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.new(1, 1, 1), bottom)
	g.Rotation = 90
	g.Parent = p
end
local function text(parent: Instance, t: string, size: number, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextSize = size
	l.TextColor3 = color
	l.Text = t
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(15, 10, 30)
	s.Thickness = 1.5
	s.Parent = l
	l.Parent = parent
	return l
end

local function eggModel(rarityId: string): Model?
	local eggs = assets:FindFirstChild("Eggs")
	local src = eggs and eggs:FindFirstChild(rarityId)
	if not (src and src:IsA("BasePart")) then return nil end
	local m = Instance.new("Model")
	local c = src:Clone()
	c.Anchored = true
	c.Parent = m
	return m
end
local function petModel(key: string, rarityId: string): Model?
	local rigs = assets:FindFirstChild("PetRigs")
	local rig = rigs and (rigs:FindFirstChild(key) or rigs:FindFirstChild(rarityId))
	if not rig then return nil end
	local m = Instance.new("Model")
	for _, p in rig:GetChildren() do
		local rest = p:GetAttribute("Rest")
		local rs = p:GetAttribute("RestSize")
		if p:IsA("BasePart") and typeof(rest) == "CFrame" and typeof(rs) == "Vector3" then
			local c = p:Clone()
			for _, x in c:GetChildren() do
				if not x:IsA("SurfaceAppearance") then x:Destroy() end
			end
			c.Anchored = true
			c.CFrame = rest
			c.Size = rs
			if p:GetAttribute("Hidden") then c.Transparency = 1 end
			c.Parent = m
		end
	end
	return m
end
local function weaponModel(id: string): Model?
	local wm = assets:FindFirstChild("WeaponModels")
	local src = wm and wm:FindFirstChild(id)
	return if src then src:Clone() :: Model else nil
end

local function viewport(parent: Instance, model: Model?, zoom: number, angle: number): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(190, 185, 220)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-0.5, -1, -0.6)
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.Parent = vp
	vp.CurrentCamera = cam
	if model then
		local cf, size = model:GetBoundingBox()
		model.WorldPivot = cf
		model:PivotTo(CFrame.Angles(0, angle, 0))
		model.Parent = vp
		local r = size.Magnitude
		cam.CFrame = CFrame.lookAt(Vector3.new(0, r * 0.22, r * 1.55 * zoom), Vector3.zero)
	end
	vp.Parent = parent
	return vp
end
local function allTools(): { Tool }
	local list = {}
	local seen = {}
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and not seen[t] then
					seen[t] = true
					table.insert(list, t)
				end
			end
		end
	end
	return list
end
local function isWeapon(t: Tool): boolean
	return t:GetAttribute("ItemId") == nil
end
local function toolTier(t: Tool): number
	local r = Rarities.byId[(t:GetAttribute("Rarity") :: string?) or ""]
	return if r then r.tier else 0
end
local function sortedTools(): { Tool }
	local list = allTools()
	table.sort(list, function(a, b)
		local wa, wb = isWeapon(a), isWeapon(b)
		if wa ~= wb then return wa end
		local ea, eb = a:GetAttribute("ItemKind") == "egg", b:GetAttribute("ItemKind") == "egg"
		if ea ~= eb then return ea end
		local ta, tb = toolTier(a), toolTier(b)
		if ta ~= tb then return ta > tb end
		return a.Name < b.Name
	end)
	return list
end
local function equipped(): Tool?
	local char = player.Character
	return char and char:FindFirstChildOfClass("Tool")
end
local function toggleTool(t: Tool)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if t.Parent == char then
		hum:UnequipTools()
	else
		hum:EquipTool(t)
	end
end

-- bandeja de la barra
local tray = Kit.bevel(gui, Color3.fromRGB(46, 38, 92))
tray.Name = "HotbarTray"
tray.AnchorPoint = Vector2.new(0.5, 1)
tray.Position = UDim2.new(0.5, 0, 1, -6)
tray.Size = UDim2.fromOffset(300, SLOT + 26)
tray.ImageTransparency = 0.15
local bar = Instance.new("Frame")
bar.Name = "Hotbar"
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -14)
bar.Size = UDim2.fromOffset(SLOT * 10 + 120, SLOT + 30)
bar.BackgroundTransparency = 1
bar.Parent = gui
local barList = Instance.new("UIListLayout")
barList.FillDirection = Enum.FillDirection.Horizontal
barList.HorizontalAlignment = Enum.HorizontalAlignment.Center
barList.VerticalAlignment = Enum.VerticalAlignment.Bottom
barList.Padding = UDim.new(0, 8)
barList.SortOrder = Enum.SortOrder.LayoutOrder
barList.Parent = bar
barList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	tray.Size = UDim2.fromOffset(barList.AbsoluteContentSize.X + 28, SLOT + 22)
end)

local nameTag = Kit.ribbon(gui, "", Color3.fromRGB(120, 90, 220), 280, 44)
nameTag.AnchorPoint = Vector2.new(0.5, 1)
nameTag.Position = UDim2.new(0.5, 0, 1, -SLOT - 74)
nameTag.Visible = false
local nameLabel = nameTag:FindFirstChildOfClass("TextLabel") :: TextLabel
local function setName(t: string, col: Color3)
	nameLabel.Text = t
	nameTag.ImageColor3 = col
end
local bagPanel: Frame
local openBag: (boolean) -> ()
local hotbarTools: { Tool } = {}
local state: any = nil

local function itemInfo(t: Tool): (Color3, Model?, number)
	if isWeapon(t) then
		local id = (t:GetAttribute("Weapon") :: string?) or "scrap"
		local w = Eco.WEAPON_BY_ID[id]
		return if w then w.color else GOLD, weaponModel(id), 0.85
	end
	local rid = (t:GetAttribute("Rarity") :: string?) or "Common"
	local r = Rarities.byId[rid] or Rarities.list[1]
	if t:GetAttribute("ItemKind") == "egg" then
		return r.color, eggModel(rid), 0.95
	end
	return r.color, petModel((t:GetAttribute("Species") :: string?) or rid, rid), 0.8
end
local function displayName(t: Tool): string
	if isWeapon(t) then
		local w = Eco.WEAPON_BY_ID[(t:GetAttribute("Weapon") :: string?) or "scrap"]
		return if w then w.name else t.Name
	end
	return (t:GetAttribute("BaseName") :: string?) or t.Name
end

local function rebuildBar()
	for _, c in bar:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	table.clear(hotbarTools)
	local list = sortedTools()
	local cur = equipped()
	for i, t in list do
		if i > 9 then break end
		hotbarTools[i] = t
		local color, model, zoom = itemInfo(t)
		local on = t == cur
		local weapon = isWeapon(t)
		local tier = if weapon then (((Eco.WEAPON_BY_ID[(t:GetAttribute("Weapon") :: string?) or "scrap"] :: any) or {}).index or 1) else toolTier(t)
		local size = if weapon then SLOT + 10 else SLOT
		-- hueco fijo; la tarjeta de adentro sube cuando está equipada
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Size = UDim2.fromOffset(size, size + 12)
		holder.LayoutOrder = i
		holder.Parent = bar
		if on or tier >= 5 then
			local rays = Instance.new("ImageLabel")
			rays.BackgroundTransparency = 1
			rays.Image = KArt.rays
			rays.ImageColor3 = if on then Color3.fromRGB(255, 235, 140) else color
			rays.ImageTransparency = if on then 0.15 else 0.45
			rays.AnchorPoint = Vector2.new(0.5, 0.5)
			rays.Position = UDim2.new(0.5, 0, 1, -size / 2 - (if on then 12 else 0))
			rays.Size = UDim2.fromOffset(size * 1.7, size * 1.7)
			rays.Parent = holder
			TweenService:Create(rays, TweenInfo.new(if on then 5 else 9, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
		end
		local card = Kit.bevel(holder, if on then Color3.fromRGB(255, 210, 90) else color:Lerp(Color3.fromRGB(70, 60, 120), 0.35), true)
		card.AnchorPoint = Vector2.new(0.5, 1)
		card.Position = UDim2.new(0.5, 0, 1, if on then -12 else 0)
		card.Size = UDim2.fromOffset(size, size)
		local inner = Instance.new("Frame")
		inner.BackgroundColor3 = color:Lerp(Color3.fromRGB(20, 15, 45), 0.55)
		inner.Position = UDim2.fromOffset(6, 6)
		inner.Size = UDim2.new(1, -12, 1, -16)
		corner(inner, 9)
		inner.Parent = card
		Kit.starfield(inner, 0.5)
		local vpHold = Instance.new("Frame")
		vpHold.BackgroundTransparency = 1
		vpHold.Size = UDim2.fromScale(1, 1)
		vpHold.Parent = inner
		viewport(vpHold, model, zoom, if weapon then math.pi / 2 + 0.35 else -0.6)
		if on then Kit.sway(vpHold, 7, 0.8) end
		-- número de tecla
		local kb = Instance.new("Frame")
		kb.BackgroundColor3 = Color3.fromRGB(28, 20, 55)
		kb.Position = UDim2.fromOffset(-4, -4)
		kb.Size = UDim2.fromOffset(22, 22)
		corner(kb, 11)
		stroke(kb, Color3.new(1, 1, 1), 2)
		kb.ZIndex = 4
		kb.Parent = card
		local key = Kit.text(kb, tostring(i), 13, Color3.new(1, 1, 1), 0)
		key.Size = UDim2.fromScale(1, 1)
		key.ZIndex = 5
		local count = (t:GetAttribute("Count") :: number?) or 1
		if count > 1 then
			local c = Kit.burst(card, "x" .. count, Color3.fromRGB(255, 190, 40), 34)
			c.AnchorPoint = Vector2.new(1, 1)
			c.Position = UDim2.new(1, 10, 1, 6)
			c.ZIndex = 5
		end
		if weapon then
			local lv = Kit.burst(card, "NV" .. tier, color, 32)
			lv.Position = UDim2.new(1, -24, 0, -10)
			lv.ZIndex = 5
		end
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = 6
		btn:SetAttribute("Polished", true)
		btn.Parent = card
		btn.Activated:Connect(function()
			toggleTool(t)
		end)
		btn.MouseEnter:Connect(function()
			if not on then card.Position = UDim2.new(0.5, 0, 1, -6) end
			setName(displayName(t) .. (if count > 1 then "  x" .. count else ""), color)
			nameTag.Visible = true
		end)
		btn.MouseLeave:Connect(function()
			if not on then card.Position = UDim2.new(0.5, 0, 1, 0) end
			local e = equipped()
			nameTag.Visible = e ~= nil
			if e then setName(displayName(e), (itemInfo(e))) end
		end)
	end
	-- mochila: botón con dibujo y barra de espacio
	local used, cap = (state and state.bag) or 0, (state and state.bagCap) or 8
	local full = used >= cap
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(SLOT + 14, SLOT + 12)
	holder.LayoutOrder = 100
	holder.Parent = bar
	local b = Kit.button(holder, "", if full then Color3.fromRGB(230, 70, 90) else Color3.fromRGB(255, 160, 60), 14)
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, 0, 1, 0)
	b.Size = UDim2.fromOffset(SLOT + 14, SLOT)
	local bi = Instance.new("ImageLabel")
	bi.BackgroundTransparency = 1
	bi.Image = KArt.bag
	bi.AnchorPoint = Vector2.new(0.5, 0)
	bi.Position = UDim2.new(0.5, 0, 0, -10)
	bi.Size = UDim2.fromOffset(50, 50)
	bi.ZIndex = 3
	bi.Parent = b
	if full then Kit.sway(bi, 10, 0.25) end
	local track = Instance.new("Frame")
	track.BackgroundColor3 = Color3.fromRGB(40, 20, 30)
	track.Position = UDim2.new(0, 10, 1, -24)
	track.Size = UDim2.new(1, -20, 0, 14)
	corner(track, 7)
	track.ZIndex = 3
	track.Parent = b
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = if full then Color3.fromRGB(255, 90, 110) else Color3.fromRGB(110, 235, 130)
	fill.Size = UDim2.fromScale(math.clamp(used / math.max(cap, 1), 0.06, 1), 1)
	corner(fill, 7)
	fill.ZIndex = 3
	fill.Parent = track
	local bt = Kit.text(track, used .. "/" .. cap, 13, Color3.new(1, 1, 1), 1.5)
	bt.Size = UDim2.fromScale(1, 1)
	bt.ZIndex = 4
	if full then
		local fb = Kit.burst(holder, "¡LLENA!", Color3.fromRGB(255, 60, 90), 44)
		fb.Position = UDim2.new(1, -26, 0, -18)
		fb.ZIndex = 6
		Kit.sway(fb, 10, 0.4)
	end
	local e = equipped()
	nameTag.Visible = e ~= nil
	if e then
		setName(displayName(e), (itemInfo(e)))
	end
	b.Activated:Connect(function()
		openBag(not bagPanel.Visible)
	end)
end

bagPanel = Instance.new("Frame") :: Frame
bagPanel.Name = "BagPanel"
bagPanel.AnchorPoint = Vector2.new(0.5, 1)
bagPanel.Position = UDim2.new(0.5, 0, 1, -SLOT - 60)
bagPanel.Size = UDim2.fromOffset(600, 390)
bagPanel.BackgroundColor3 = Color3.fromRGB(28, 22, 56)
bagPanel.Visible = false
corner(bagPanel, 20)
stroke(bagPanel, Color3.fromRGB(255, 160, 60), 4)
bagPanel.Parent = gui
Kit.starfield(bagPanel, 0.55)
local bagHead = Kit.bevel(bagPanel, Color3.fromRGB(255, 150, 50))
bagHead.Position = UDim2.fromOffset(8, 8)
bagHead.Size = UDim2.new(1, -16, 0, 66)
local bagIcon = Instance.new("ImageLabel")
bagIcon.BackgroundTransparency = 1
bagIcon.Image = KArt.bag
bagIcon.Position = UDim2.fromOffset(10, -14)
bagIcon.Size = UDim2.fromOffset(78, 78)
bagIcon.Parent = bagHead
Kit.sway(bagIcon, 6, 1.1)
local bagTitle = Kit.text(bagHead, "MOCHILA", 28, Color3.new(1, 1, 1), 3)
bagTitle.Position = UDim2.fromOffset(94, 4)
bagTitle.Size = UDim2.fromOffset(300, 32)
bagTitle.TextXAlignment = Enum.TextXAlignment.Left
local bagSub = Kit.text(bagHead, "", 14, Color3.fromRGB(255, 240, 220), 1.5)
bagSub.Position = UDim2.fromOffset(96, 36)
bagSub.Size = UDim2.new(1, -150, 0, 18)
bagSub.TextXAlignment = Enum.TextXAlignment.Left
bagSub.TextScaled = true
do
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = 14
	c.Parent = bagSub
end
local capBack = Kit.bevel(bagPanel, Color3.fromRGB(45, 30, 70), true)
capBack.Position = UDim2.fromOffset(16, 82)
capBack.Size = UDim2.new(1, -32, 0, 26)
local capFill = Kit.bevel(capBack, Color3.fromRGB(110, 235, 130), true)
capFill.Size = UDim2.fromScale(0, 1)
local capText = Kit.text(capBack, "", 15, Color3.new(1, 1, 1), 2)
capText.Size = UDim2.new(1, 0, 1, -4)
capText.ZIndex = 3
local grid = Instance.new("ScrollingFrame")
grid.Position = UDim2.fromOffset(16, 118)
grid.Size = UDim2.new(1, -32, 1, -130)
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 5
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.CanvasSize = UDim2.new()
grid.Parent = bagPanel
local gl = Instance.new("UIGridLayout")
gl.CellSize = UDim2.fromOffset(72, 72)
gl.CellPadding = UDim2.fromOffset(8, 8)
gl.SortOrder = Enum.SortOrder.LayoutOrder
gl.Parent = grid
local gp = Instance.new("UIPadding")
gp.PaddingTop = UDim.new(0, 8)
gp.PaddingLeft = UDim.new(0, 4)
gp.Parent = grid
local closeB = Kit.button(bagPanel, "X", Color3.fromRGB(235, 70, 95), 20)
closeB.AnchorPoint = Vector2.new(1, 0)
closeB.Position = UDim2.new(1, -18, 0, 16)
closeB.Size = UDim2.fromOffset(48, 48)
closeB.Activated:Connect(function()
	openBag(false)
end)

local function rebuildBag()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local items = {}
	for _, pet in (state and state.pets) or {} do
		if not pet.placed and not pet.hatching and not pet.eq then
			table.insert(items, pet)
		end
	end
	table.sort(items, function(a, b)
		if a.egg ~= b.egg then return a.egg end
		local ra, rb = Rarities.byId[a.r], Rarities.byId[b.r]
		return (ra and ra.tier or 0) > (rb and rb.tier or 0)
	end)
	local cap = (state and state.bagCap) or 8
	local lvl = (state and state.up and state.up.bag) or 0
	local nextCap = Eco.bagSize(lvl + 1)
	local maxCap = Eco.BAG[#Eco.BAG]
	bagSub.Text = if nextCap > cap then string.format("Mejora la Mochila (nv.%d) para abrir %d espacios más", lvl + 1, nextCap - cap) else "¡Mochila al máximo!"
	local full = #items >= cap
	capText.Text = string.format("%d / %d espacios", #items, cap)
	TweenService:Create(capFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(#items / cap, 0.05, 1), 1) }):Play()
	capFill.ImageColor3 = if full then Color3.fromRGB(255, 80, 100) elseif #items / cap > 0.7 then Color3.fromRGB(255, 190, 60) else Color3.fromRGB(110, 235, 130)
	local shown = math.min(maxCap, math.max(cap, nextCap))
	for i = 1, shown do
		local pet = items[i]
		local f = Instance.new("Frame")
		f.LayoutOrder = i
		f.BackgroundTransparency = 1
		f.Parent = grid
		if i > cap then
			local t = Kit.bevel(f, Color3.fromRGB(40, 34, 70), true)
			t.Size = UDim2.fromScale(1, 1)
			t.ImageTransparency = 0.3
			local lock = Kit.text(f, "🔒", 22, Color3.new(1, 1, 1), 0)
			lock.Size = UDim2.new(1, 0, 1, -6)
			lock.TextTransparency = 0.3
		elseif pet then
			local r = Rarities.byId[pet.r] or Rarities.list[1]
			local mut = pet.m and Eco.MUT_BY_ID[pet.m]
			if r.tier >= 5 or mut then
				local rays = Instance.new("ImageLabel")
				rays.BackgroundTransparency = 1
				rays.Image = KArt.rays
				rays.ImageColor3 = if mut then mut.color else r.color
				rays.ImageTransparency = 0.35
				rays.AnchorPoint = Vector2.new(0.5, 0.5)
				rays.Position = UDim2.fromScale(0.5, 0.5)
				rays.Size = UDim2.fromScale(1.5, 1.5)
				rays.Parent = f
				TweenService:Create(rays, TweenInfo.new(8, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = 360 }):Play()
			end
			local t = Kit.bevel(f, r.color, true)
			t.Size = UDim2.fromScale(1, 1)
			local inner = Instance.new("Frame")
			inner.BackgroundColor3 = r.color:Lerp(Color3.fromRGB(20, 15, 45), 0.55)
			inner.Position = UDim2.fromOffset(5, 5)
			inner.Size = UDim2.new(1, -10, 1, -14)
			corner(inner, 8)
			inner.Parent = t
			viewport(inner, if pet.egg then eggModel(pet.r) else petModel(pet.sp or pet.r, pet.r), if pet.egg then 0.95 else 0.8, -0.6)
			if mut then
				local ms = Instance.new("UIStroke")
				ms.Thickness = 3
				ms.Color = Color3.new(1, 1, 1)
				ms.Parent = inner
				if mut.rainbow then Kit.rainbow(ms, 2) else ms.Color = mut.color end
			end
			if (pet.lv or 1) > 1 then
				local st = Kit.text(f, string.rep("★", pet.lv), 12, Color3.fromRGB(255, 220, 80), 1.5)
				st.Position = UDim2.new(0, 0, 1, -18)
				st.Size = UDim2.new(1, 0, 0, 14)
			end
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromScale(1, 1)
			btn.BackgroundTransparency = 1
			btn.Text = ""
			btn.ZIndex = 3
			btn:SetAttribute("Polished", true)
			btn.Parent = f
			btn.Activated:Connect(function()
				for _, tl in allTools() do
					if tl:GetAttribute("Rarity") == pet.r and (tl:GetAttribute("ItemKind") == "egg") == (pet.egg == true) then
						toggleTool(tl)
						break
					end
				end
			end)
		else
			local t = Kit.bevel(f, Color3.fromRGB(70, 60, 120), true)
			t.Size = UDim2.fromScale(1, 1)
			t.ImageTransparency = 0.5
		end
	end
end

openBag = function(on: boolean)
	bagPanel.Visible = on
	if on then
		rebuildBag()
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	local kc = input.KeyCode
	local n = kc.Value - Enum.KeyCode.Zero.Value
	if n >= 1 and n <= 9 then
		local t = hotbarTools[n]
		if t then toggleTool(t) end
	elseif kc == Enum.KeyCode.Backquote or kc == Enum.KeyCode.BackSlash then
		openBag(not bagPanel.Visible)
	end
end)

local pending = false
local lastSig = ""
local function signature(): string
	local parts = {}
	local cur = equipped()
	for _, t in sortedTools() do
		table.insert(parts, t.Name .. ":" .. tostring(t:GetAttribute("Count")) .. ":" .. tostring(t:GetAttribute("Weapon")) .. (if t == cur then "*" else ""))
	end
	local pets = {}
	for _, pet in (state and state.pets) or {} do
		if not pet.placed and not pet.hatching then
			table.insert(pets, pet.id)
		end
	end
	return table.concat(parts, "|") .. "#" .. table.concat(pets, ",") .. "#" .. tostring(state and state.bagCap)
end
local function refresh()
	if pending then return end
	pending = true
	task.defer(function()
		pending = false
		local sig = signature()
		if sig == lastSig then return end
		lastSig = sig
		rebuildBar()
		if bagPanel.Visible then
			rebuildBag()
		end
	end)
end
stateRemote.OnClientEvent:Connect(function(s)
	state = s
	refresh()
end)
local function watch(container: Instance?)
	if not container then return end
	container.ChildAdded:Connect(refresh)
	container.ChildRemoved:Connect(refresh)
end
local function onChar(char: Model)
	watch(char)
	refresh()
end
player.CharacterAdded:Connect(onChar)
if player.Character then onChar(player.Character) end
task.spawn(function()
	while true do
		local bp = player:FindFirstChildOfClass("Backpack")
		if bp and not bp:GetAttribute("Watched") then
			bp:SetAttribute("Watched", true)
			watch(bp)
			refresh()
		end
		task.wait(1)
	end
end)
task.spawn(function()
	while true do
		task.wait(2)
		refresh()
	end
end)
