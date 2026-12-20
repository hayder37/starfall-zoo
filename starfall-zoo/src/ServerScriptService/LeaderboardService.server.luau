--!strict
-- Tabla de líderes en la base central: monedas ganadas, especies y renacimientos.
-- Usa OrderedDataStore (todos los servidores). Si no funciona (Studio), muestra a los de este servidor.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")

local Eco = require(game:GetService("ReplicatedStorage").Shared.Economy)
local Service = require(ServerStorage.Modules.EconomyService) :: any

local BOARDS = {
	{ id = "total", title = "★ Monedas ganadas", color = Color3.fromRGB(255, 200, 60), store = "SZ_Total_v1" },
	{ id = "species", title = "📖 Especies", color = Color3.fromRGB(120, 220, 255), store = "SZ_Species_v1" },
	{ id = "rebirths", title = "🌟 Renacimientos", color = Color3.fromRGB(255, 130, 220), store = "SZ_Rebirths_v1" },
}
local stores: { [string]: OrderedDataStore? } = {}
local storeOk = true
for _, b in BOARDS do
	local ok, s = pcall(function() return DataStoreService:GetOrderedDataStore(b.store) end)
	if ok then stores[b.id] = s else storeOk = false end
end

-- ===== Pantallas holográficas alrededor del proyector del centro =====
-- Una pantalla por tabla, flotando sobre un emisor de luz. (HubFx las hace flotar y brillar.)
local HUB_FLOOR = 2.66
local CYAN = Color3.fromRGB(80, 230, 255)
local folder = Instance.new("Folder")
folder.Name = "Leaderboards"
local SPOTS = { -- ángulo (grados) alrededor del centro; 90 = hacia la entrada principal
	60, 120, 270, -- dos a los lados de la entrada (sin tapar el planeta) y uno atrás
}
local RADIUS = 28
local W, H = 15, 10.5
local cols: { Frame } = {}
for i, bd in BOARDS do
	local ang = math.rad(SPOTS[i])
	local pos = Vector3.new(math.cos(ang) * RADIUS, HUB_FLOOR, math.sin(ang) * RADIUS)
	local out = Vector3.new(math.cos(ang), 0, math.sin(ang))
	local base = CFrame.lookAt(pos, pos + out)
	local m = Instance.new("Model")
	m.Name = "Board_" .. bd.id
	local function block(name: string, shape: Enum.PartType, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material, transp: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.Transparency = transp or 0
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = m
		return p
	end
	-- emisor en el piso
	local em = block("Emitter", Enum.PartType.Cylinder, Vector3.new(0.8, 5, 5), base * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(60, 55, 110), Enum.Material.Metal)
	em.CanCollide = true
	block("EmitterGlow", Enum.PartType.Cylinder, Vector3.new(0.2, 4, 4), base * CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)), bd.color, Enum.Material.Neon)
	-- cono de luz hacia la pantalla
	local beam = block("Beam", Enum.PartType.Block, Vector3.new(W * 0.8, 3.6, 0.2), base * CFrame.new(0, 2.8, 0), bd.color, Enum.Material.Neon, 0.86)
	beam:AddTag("HoloBeam")
	-- pantalla: vidrio oscuro con marco de neón
	local cy = 4.6 + H / 2
	local screen = block("Screen", Enum.PartType.Block, Vector3.new(W, H, 0.3), base * CFrame.new(0, cy, 0), Color3.fromRGB(12, 14, 40), Enum.Material.Glass, 0.15)
	for _, f in {
		{ Vector3.new(W + 0.6, 0.3, 0.4), CFrame.new(0, H / 2 + 0.15, 0) }, { Vector3.new(W + 0.6, 0.3, 0.4), CFrame.new(0, -H / 2 - 0.15, 0) },
		{ Vector3.new(0.3, H, 0.4), CFrame.new(W / 2 + 0.15, 0, 0) }, { Vector3.new(0.3, H, 0.4), CFrame.new(-W / 2 - 0.15, 0, 0) },
	} do
		block("Frame", Enum.PartType.Block, f[1], screen.CFrame * f[2], bd.color, Enum.Material.Neon)
	end
	-- esquinas brillantes
	for _, cx in { -1, 1 } do
		for _, cyy in { -1, 1 } do
			block("Corner", Enum.PartType.Block, Vector3.new(0.9, 0.9, 0.5), screen.CFrame * CFrame.new(cx * (W / 2 + 0.15), cyy * (H / 2 + 0.15), 0), Color3.new(1, 1, 1), Enum.Material.Neon)
		end
	end
	m.PrimaryPart = screen
	m:SetAttribute("Float", true)
	m:AddTag("HoloBoard")
	m.Parent = folder
	-- contenido
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front -- mira hacia afuera (LookVector)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.MaxDistance = 200
	gui.Parent = screen
	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(10, 14, 40)
	bg.BackgroundTransparency = 0.15
	bg.Parent = gui
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(bd.color:Lerp(Color3.new(0, 0, 0), 0.55), Color3.fromRGB(8, 10, 30))
	grad.Rotation = 90
	grad.Parent = bg
	-- líneas de escaneo (se mueven en HubFx)
	local scan = Instance.new("Frame")
	scan.Name = "Scan"
	scan.Size = UDim2.new(1, 0, 0, 60)
	scan.BackgroundColor3 = bd.color
	scan.BackgroundTransparency = 0.85
	scan.BorderSizePixel = 0
	scan.ZIndex = 5
	scan.Parent = bg
	local head = Instance.new("TextLabel")
	head.BackgroundTransparency = 1
	head.Position = UDim2.fromOffset(0, 14)
	head.Size = UDim2.new(1, 0, 0, 80)
	head.Font = Enum.Font.FredokaOne
	head.TextScaled = true
	head.TextColor3 = bd.color
	head.Text = bd.title
	head.ZIndex = 3
	head.Parent = bg
	local hs = Instance.new("UIStroke")
	hs.Color = Color3.new(0, 0, 0)
	hs.Thickness = 3
	hs.Parent = head
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromOffset(0, 92)
	sub.Size = UDim2.new(1, 0, 0, 34)
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(190, 200, 255)
	sub.Text = "TOP 10 • ESTACIÓN LUNAR"
	sub.ZIndex = 3
	sub.Parent = bg
	local line = Instance.new("Frame")
	line.Position = UDim2.new(0.06, 0, 0, 134)
	line.Size = UDim2.new(0.88, 0, 0, 4)
	line.BackgroundColor3 = bd.color
	line.BorderSizePixel = 0
	line.ZIndex = 3
	line.Parent = bg
	local list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.new(0.06, 0, 0, 150)
	list.Size = UDim2.new(0.88, 0, 1, -166)
	list.ZIndex = 3
	list.Parent = bg
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 6)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = list
	cols[i] = list
end
folder.Parent = workspace

local MEDAL = { Color3.fromRGB(255, 205, 60), Color3.fromRGB(210, 215, 235), Color3.fromRGB(230, 150, 90) }
local function fill(i: number, rows: { { name: string, value: number } })
	local list = cols[i]
	for _, c in list:GetChildren() do
		if c:IsA("TextLabel") then c:Destroy() end
	end
	for k = 1, math.min(10, #rows) do
		local r = rows[k]
		local t = Instance.new("TextLabel")
		t.LayoutOrder = k
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 0.1, -6)
		t.ZIndex = 4
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = MEDAL[k] or Color3.fromRGB(235, 230, 255)
		t.Text = string.format("%d. %s  —  %s", k, r.name, Eco.format(r.value))
		t.Parent = list
	end
	if #rows == 0 then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, 0.1, 0)
		t.Font = Enum.Font.FredokaOne
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(170, 160, 210)
		t.Text = "¡Sé el primero!"
		t.Parent = list
	end
end

local names: { [number]: string } = {}
local function nameOf(uid: number): string
	if names[uid] then return names[uid] end
	local pl = Players:GetPlayerByUserId(uid)
	if pl then
		names[uid] = pl.DisplayName
		return pl.DisplayName
	end
	local ok, n = pcall(Players.GetNameFromUserIdAsync, Players, uid)
	names[uid] = if ok then n else "Astronauta"
	return names[uid]
end

local function localRows(id: string)
	local rows = {}
	for _, pl in Players:GetPlayers() do
		local s = Service.boardStats(pl)
		if s and (s[id] or 0) > 0 then
			table.insert(rows, { name = pl.DisplayName, value = s[id] })
		end
	end
	table.sort(rows, function(a, b) return a.value > b.value end)
	return rows
end

local function update()
	-- guardar los números de los que están jugando
	if storeOk then
		for _, pl in Players:GetPlayers() do
			local s = Service.boardStats(pl)
			if s then
				for _, b in BOARDS do
					local st = stores[b.id]
					if st and (s[b.id] or 0) > 0 then
						local ok = pcall(function()
							(st :: OrderedDataStore):SetAsync(tostring(pl.UserId), math.floor(s[b.id]))
						end)
						if not ok then storeOk = false end
					end
				end
			end
		end
	end
	for i, b in BOARDS do
		local rows = nil
		local st = stores[b.id]
		if storeOk and st then
			local ok, pages = pcall(function()
				return (st :: OrderedDataStore):GetSortedAsync(false, 10)
			end)
			if ok and pages then
				rows = {}
				for _, e in (pages :: DataStorePages):GetCurrentPage() do
					table.insert(rows, { name = nameOf(tonumber(e.key) or 0), value = e.value })
				end
			else
				storeOk = false
			end
		end
		fill(i, rows or localRows(b.id))
	end
end

task.spawn(function()
	task.wait(8)
	while true do
		local ok, err = pcall(update)
		if not ok then warn("[Líderes] " .. tostring(err)) end
		task.wait(if storeOk then 120 else 20)
	end
end)
