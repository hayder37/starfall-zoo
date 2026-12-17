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
local SLOT = 64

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

local spinning: { [ViewportFrame]: Model } = {}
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
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for vp, m in spinning do
		if not vp.Parent then
			spinning[vp] = nil
		else
			m:PivotTo(CFrame.Angles(0, t * 2, 0))
		end
	end
end)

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

local bar = Instance.new("Frame")
bar.Name = "Hotbar"
bar.AnchorPoint = Vector2.new(0.5, 1)
bar.Position = UDim2.new(0.5, 0, 1, -10)
bar.Size = UDim2.fromOffset(SLOT * 10 + 90, SLOT + 16)
bar.BackgroundTransparency = 1
bar.Parent = gui
local barList = Instance.new("UIListLayout")
barList.FillDirection = Enum.FillDirection.Horizontal
barList.HorizontalAlignment = Enum.HorizontalAlignment.Center
barList.VerticalAlignment = Enum.VerticalAlignment.Bottom
barList.Padding = UDim.new(0, 6)
barList.SortOrder = Enum.SortOrder.LayoutOrder
barList.Parent = bar

local nameTag = text(gui, "", 20, TEXT)
nameTag.AnchorPoint = Vector2.new(0.5, 1)
nameTag.Position = UDim2.new(0.5, 0, 1, -SLOT - 30)
nameTag.Size = UDim2.fromOffset(400, 24)
nameTag.Visible = false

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
		local f = Instance.new("Frame")
		f.Size = if on then UDim2.fromOffset(SLOT + 8, SLOT + 8) else UDim2.fromOffset(SLOT, SLOT)
		f.BackgroundColor3 = color:Lerp(TILE, 0.72)
		f.LayoutOrder = i
		f:SetAttribute("Polished", true)
		corner(f, 12)
		gradient(f, Color3.fromRGB(150, 145, 175))
		stroke(f, if on then Color3.new(1, 1, 1) else color, if on then 3 else 2)
		f.Parent = bar
		local vp = viewport(f, model, zoom, -0.6)
		if on and model then
			spinning[vp] = model
		end
		local key = text(f, tostring(i), 13, MUTED)
		key.Position = UDim2.fromOffset(5, 2)
		key.Size = UDim2.fromOffset(14, 14)
		key.TextXAlignment = Enum.TextXAlignment.Left
		local count = (t:GetAttribute("Count") :: number?) or 1
		if count > 1 then
			local c = text(f, "x" .. count, 15, GOLD)
			c.AnchorPoint = Vector2.new(1, 1)
			c.Position = UDim2.new(1, -4, 1, -2)
			c.Size = UDim2.fromOffset(40, 16)
			c.TextXAlignment = Enum.TextXAlignment.Right
		end
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromScale(1, 1)
		btn.BackgroundTransparency = 1
		btn.Text = ""
		btn.ZIndex = 3
		btn.Parent = f
		btn.Activated:Connect(function()
			toggleTool(t)
		end)
		btn.MouseEnter:Connect(function()
			nameTag.Text = displayName(t) .. (if count > 1 then "  x" .. count else "")
			nameTag.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35)
			nameTag.Visible = true
		end)
		btn.MouseLeave:Connect(function()
			local e = equipped()
			nameTag.Visible = e ~= nil
			if e then nameTag.Text = displayName(e) end
		end)
	end
	local used, cap = (state and state.bag) or 0, (state and state.bagCap) or 8
	local full = used >= cap
	local b = Instance.new("TextButton")
	b.Size = UDim2.fromOffset(78, SLOT)
	b.LayoutOrder = 100
	b.BackgroundColor3 = if full then Color3.fromRGB(200, 70, 90) else Color3.fromRGB(240, 150, 70)
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextSize = 15
	b.Text = "🎒\n" .. used .. "/" .. cap
	b.TextWrapped = true
	corner(b, 12)
	gradient(b, Color3.fromRGB(190, 185, 200))
	stroke(b, Color3.new(1, 1, 1), 2).Transparency = 0.5
	b.Parent = bar
	local e = equipped()
	nameTag.Visible = e ~= nil
	if e then
		nameTag.Text = displayName(e)
		local color = itemInfo(e)
		nameTag.TextColor3 = color:Lerp(Color3.new(1, 1, 1), 0.35)
	end
	b.Activated:Connect(function()
		openBag(not bagPanel.Visible)
	end)
end

bagPanel = Instance.new("Frame") :: Frame
bagPanel.Name = "BagPanel"
bagPanel.AnchorPoint = Vector2.new(0.5, 1)
bagPanel.Position = UDim2.new(0.5, 0, 1, -SLOT - 40)
bagPanel.Size = UDim2.fromOffset(560, 360)
bagPanel.BackgroundColor3 = Color3.new(1, 1, 1)
bagPanel.Visible = false
corner(bagPanel, 18)
do
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(Color3.fromRGB(48, 40, 100), Color3.fromRGB(18, 15, 40))
	g.Rotation = 90
	g.Parent = bagPanel
end
stroke(bagPanel, Color3.fromRGB(240, 150, 70), 3)
bagPanel.Parent = gui
local bagTitle = text(bagPanel, "Mochila", 24, Color3.new(1, 1, 1))
bagTitle.Position = UDim2.fromOffset(20, 10)
bagTitle.Size = UDim2.new(1, -40, 0, 30)
bagTitle.TextXAlignment = Enum.TextXAlignment.Left
local bagSub = text(bagPanel, "", 14, MUTED)
bagSub.Position = UDim2.fromOffset(20, 40)
bagSub.Size = UDim2.new(1, -40, 0, 18)
bagSub.TextXAlignment = Enum.TextXAlignment.Left
local capBack = Instance.new("Frame")
capBack.Position = UDim2.fromOffset(20, 64)
capBack.Size = UDim2.new(1, -40, 0, 10)
capBack.BackgroundColor3 = Color3.fromRGB(14, 12, 30)
corner(capBack, 5)
capBack.Parent = bagPanel
local capFill = Instance.new("Frame")
capFill.Size = UDim2.fromScale(0, 1)
capFill.BackgroundColor3 = Color3.fromRGB(240, 150, 70)
corner(capFill, 5)
capFill.Parent = capBack
local grid = Instance.new("ScrollingFrame")
grid.Position = UDim2.fromOffset(16, 84)
grid.Size = UDim2.new(1, -32, 1, -96)
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 5
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.CanvasSize = UDim2.new()
grid.Parent = bagPanel
local gl = Instance.new("UIGridLayout")
gl.CellSize = UDim2.fromOffset(58, 58)
gl.CellPadding = UDim2.fromOffset(7, 7)
gl.SortOrder = Enum.SortOrder.LayoutOrder
gl.Parent = grid
local closeB = Instance.new("TextButton")
closeB.AnchorPoint = Vector2.new(1, 0)
closeB.Position = UDim2.new(1, -14, 0, 12)
closeB.Size = UDim2.fromOffset(36, 36)
closeB.BackgroundColor3 = Color3.fromRGB(235, 70, 95)
closeB.Font = Enum.Font.FredokaOne
closeB.Text = "X"
closeB.TextColor3 = Color3.new(1, 1, 1)
closeB.TextSize = 18
corner(closeB, 18)
closeB.Parent = bagPanel
closeB.Activated:Connect(function()
	openBag(false)
end)

local function rebuildBag()
	for _, c in grid:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
	local items = {}
	for _, pet in (state and state.pets) or {} do
		if not pet.placed and not pet.hatching then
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
	bagSub.Text = string.format("%d de %d espacios usados  •  %s", #items, cap,
		if nextCap > cap then string.format("la mejora Mochila (nv.%d) abre %d más", lvl + 1, nextCap - cap) else "mochila al máximo")
	TweenService:Create(capFill, TweenInfo.new(0.3), { Size = UDim2.fromScale(math.clamp(#items / cap, 0, 1), 1) }):Play()
	capFill.BackgroundColor3 = if #items >= cap then Color3.fromRGB(235, 70, 95) else Color3.fromRGB(240, 150, 70)
	local shown = math.min(maxCap, math.max(cap, nextCap))
	for i = 1, shown do
		local pet = items[i]
		local f = Instance.new("Frame")
		f.LayoutOrder = i
		f.BackgroundColor3 = TILE
		f:SetAttribute("Polished", true)
		corner(f, 10)
		f.Parent = grid
		if i > cap then
			f.BackgroundColor3 = Color3.fromRGB(16, 14, 30)
			stroke(f, Color3.fromRGB(70, 60, 110), 1.5)
			local lock = text(f, "🔒", 20, MUTED)
			lock.Size = UDim2.fromScale(1, 1)
			lock.TextTransparency = 0.4
		elseif pet then
			local r = Rarities.byId[pet.r] or Rarities.list[1]
			f.BackgroundColor3 = r.color:Lerp(TILE, 0.7)
			gradient(f, Color3.fromRGB(150, 145, 175))
			stroke(f, r.color, 2)
			viewport(f, if pet.egg then eggModel(pet.r) else petModel(pet.sp or pet.r, pet.r), if pet.egg then 0.95 else 0.8, -0.6)
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.fromScale(1, 1)
			btn.BackgroundTransparency = 1
			btn.Text = ""
			btn.ZIndex = 3
			btn.Parent = f
			btn.Activated:Connect(function()
				for _, t in allTools() do
					if t:GetAttribute("Rarity") == pet.r and (t:GetAttribute("ItemKind") == "egg") == (pet.egg == true) then
						toggleTool(t)
						break
					end
				end
			end)
		else
			stroke(f, Color3.fromRGB(110, 95, 180), 1.5).Transparency = 0.4
			f.BackgroundTransparency = 0.35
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
