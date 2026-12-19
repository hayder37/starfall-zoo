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

-- ===== El cartel =====
local HUB_FLOOR = 2.66
local pos = Vector3.new(-34, HUB_FLOOR, 46)
local faceTo = Vector3.new(0, HUB_FLOOR, 74)
local model = Instance.new("Model")
model.Name = "Leaderboard"
local W, H = 26, 13
local base = CFrame.lookAt(pos, Vector3.new(faceTo.X, pos.Y, faceTo.Z))
local function block(name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end
local frameCol = Color3.fromRGB(245, 215, 230)
block("LegL", Vector3.new(1.4, 6, 1.4), base * CFrame.new(-W / 2 + 2, 3, 0), frameCol)
block("LegR", Vector3.new(1.4, 6, 1.4), base * CFrame.new(W / 2 - 2, 3, 0), frameCol)
local screen = block("Screen", Vector3.new(W, H, 0.8), base * CFrame.new(0, 6 + H / 2, 0), Color3.fromRGB(36, 26, 70))
block("Top", Vector3.new(W + 1.4, 1, 1.6), base * CFrame.new(0, 6 + H + 0.5, 0), frameCol)
block("Bottom", Vector3.new(W + 1.4, 1, 1.6), base * CFrame.new(0, 6 - 0.5, 0), frameCol)
local glow = block("Glow", Vector3.new(W - 1, 0.25, 0.3), base * CFrame.new(0, 6 + H + 1.05, 0), Color3.fromRGB(255, 200, 80), Enum.Material.Neon)
glow.CanCollide = false
model.Parent = workspace

local gui = Instance.new("SurfaceGui")
gui.Face = Enum.NormalId.Front
gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
gui.PixelsPerStud = 40
gui.LightInfluence = 0
gui.Brightness = 1.4
gui.MaxDistance = 220
gui.Parent = screen
local title = Instance.new("TextLabel")
title.BackgroundTransparency = 1
title.Size = UDim2.new(1, 0, 0, 70)
title.Font = Enum.Font.FredokaOne
title.TextScaled = true
title.TextColor3 = Color3.fromRGB(255, 220, 110)
title.Text = "🏆 Mejores astronautas"
title.Parent = gui
local cols: { Frame } = {}
for i, b in BOARDS do
	local col = Instance.new("Frame")
	col.BackgroundColor3 = Color3.fromRGB(56, 42, 100)
	col.Position = UDim2.new((i - 1) / 3, 10, 0, 80)
	col.Size = UDim2.new(1 / 3, -20, 1, -94)
	col.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 18)
	c.Parent = col
	local st = Instance.new("UIStroke")
	st.Color = b.color
	st.Thickness = 4
	st.Parent = col
	local head = Instance.new("TextLabel")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 48)
	head.Font = Enum.Font.FredokaOne
	head.TextScaled = true
	head.TextColor3 = b.color
	head.Text = b.title
	head.Parent = col
	local list = Instance.new("Frame")
	list.Name = "List"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(12, 54)
	list.Size = UDim2.new(1, -24, 1, -62)
	list.Parent = col
	local lay = Instance.new("UIListLayout")
	lay.Padding = UDim.new(0, 4)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = list
	cols[i] = list
end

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
		t.Size = UDim2.new(1, 0, 0.1, -4)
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
