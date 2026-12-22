--!strict
-- Economía de Starfall Zoo: perfiles guardados, monedas por segundo, mascotas, zoológico,
-- mejoras, regalos por tiempo, oleadas con resumen, metas por especies y ganancias sin conexión.
-- El servidor es la única autoridad: el cliente solo pide acciones y se validan aquí.
local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local Rarities = require(ReplicatedStorage.Shared.Rarities)
local Eco = require(ReplicatedStorage.Shared.Economy)
local Zoo = require(ServerStorage.Modules.Zoo)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stateRemote = remotes:WaitForChild("State") :: RemoteEvent
local actionRemote = remotes:WaitForChild("Action") :: RemoteEvent
local notifyRemote = remotes:WaitForChild("Notify") :: RemoteEvent
local hatchFx = remotes:WaitForChild("HatchFx") :: RemoteEvent
local announceRemote = remotes:WaitForChild("Announce") :: RemoteEvent
local rng = Random.new()

local Service = {}

-- Un objeto del inventario: huevo o mascota. slot = espacio de la cúpula donde está (nil = en la mochila)
type Pet = { id: string, r: string, m: string?, slot: number?, inc: number?, egg: boolean?, hatchAt: number?, left: number?, hatching: boolean?, placed: any }
type Profile = {
	v: number,
	coins: number,
	total: number,
	pets: { Pet },
	index: { [string]: number },
	captures: number,
	up: { [string]: number },
	slots: number, -- espacios extra ganados con metas
	dome: number,
	last: number,
	day: string,
	play: number,
	gifts: { [string]: boolean },
	milestones: { [string]: boolean },
	luckUntil: number,
	weapons: { [string]: boolean },
	weapon: string,
	tut: number,
}
type Session = {
	waveStart: number,
	waveCaptures: number,
	waveCoins: number,
	waveBest: number,
	lastAction: number,
	actionBudget: number,
	dirtyState: boolean,
}

local profiles: { [Player]: Profile } = {}
local sessions: { [Player]: Session } = {}

-- Pases de Robux comprados (no se guardan: se revisan al entrar)
local MarketplaceService = game:GetService("MarketplaceService")
local passOf: { [any]: { [string]: boolean } } = setmetatable({}, { __mode = "k" }) :: any
local function pass(p: any, id: string): boolean
	local o = passOf[p]
	return o ~= nil and o[id] == true
end

-- ===== Guardado (DataStore con candado de sesión) =====
local STORE_NAME = "StarfallZoo_v1"
local store: DataStore? = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	end
end
local storeWorks = false
if store then
	local ok = pcall(function()
		return (store :: DataStore):GetAsync("__probe")
	end)
	storeWorks = ok
	if not ok then
		warn("[Economía] El guardado no está disponible (en Studio: activa 'Enable Studio Access to API Services'). Los datos de esta sesión no se guardarán.")
	end
end

local function today(): string
	return os.date("!%Y-%m-%d") :: string
end

local function defaultProfile(): Profile
	local index = {}
	for _, r in Rarities.list do
		index[r.id] = 0
	end
	return {
		v = 1, coins = 0, total = 0, pets = {}, index = index, captures = 0,
		up = { power = 0, damage = 0, reload = 0, luck = 0, speed = 0, bag = 0 }, slots = 0, dome = 1,
		weapons = { scrap = true }, weapon = "scrap", tut = 1,
		last = 0, day = today(), play = 0, gifts = {}, milestones = {}, luckUntil = 0, spx = {}, tutv = 2,
		reb = 0, codes = {}, ach = {}, st = {}, likes = 0, liked = {},
	}
end

local function reconcile(data: any): Profile
	local d = defaultProfile()
	if type(data) ~= "table" then
		return d
	end
	if data.tut == nil then
		-- jugadores que ya habían jugado no necesitan el tutorial
		data.tut = if (data.captures or 0) > 0 then #Eco.TUTORIAL + 1 else 1
	end
	if data.tutv ~= 2 then
		-- entrenamiento nuevo de 9 pasos: quien ya terminó el anterior no lo repite
		local map = { 1, 2, 3, 5, 7, 8 }
		local old = data.tut or 1
		data.tut = if old > 6 then #Eco.TUTORIAL + 1 else (map[old] or 1)
		data.tutv = 2
	end
	for k, v in d :: any do
		if data[k] == nil then
			data[k] = v
		end
	end
	for _, r in Rarities.list do
		data.index[r.id] = data.index[r.id] or 0
	end
	-- especies descubiertas (para el Índice): se completa con las mascotas que ya tenía
	if type(data.spx) ~= "table" then
		data.spx = {}
	end
	for _, pet in data.pets or {} do
		if type(pet) == "table" and not pet.egg and type(pet.r) == "string" then
			local key = pet.sp or pet.r
			data.spx[key] = math.max(1, data.spx[key] or 0)
		end
	end
	for _, u in Eco.UPGRADES do
		data.up[u.id] = data.up[u.id] or 0
	end
	-- migración: antes era placed=true/false; ahora cada colocada tiene su espacio
	local nextSlot = 1
	for _, pet in data.pets do
		if pet.placed == true and pet.slot == nil then
			pet.slot = nextSlot
			nextSlot += 1
		end
		pet.placed = nil
		if pet.hatching then
			pet.hatching = nil
			pet.egg = nil
		end
		;(pet :: any).opening = nil
		-- los huevos ahora van en incubadoras, no en los espacios del corral
		if pet.egg and pet.slot then
			pet.slot = nil
			pet.hatchAt = nil
		end
	end
	if not data.weapons or not data.weapons.scrap then
		data.weapons = data.weapons or {}
		data.weapons.scrap = true
	end
	if not data.weapon or not Eco.WEAPON_BY_ID[data.weapon] then
		data.weapon = "scrap"
	end
	return data
end

local function retry<T>(fn: () -> T): (boolean, T?)
	for attempt = 1, 4 do
		local ok, res = pcall(fn)
		if ok then
			return true, res
		end
		warn("[Economía] Error de DataStore, reintento " .. attempt .. ": " .. tostring(res))
		task.wait(2 ^ attempt)
	end
	return false, nil
end

local function loadProfile(player: Player): Profile
	if not storeWorks then
		return defaultProfile()
	end
	local key = "p_" .. player.UserId
	local loaded: any = nil
	local stolen = false
	for attempt = 1, 5 do
		stolen = attempt >= 5
		local ok = retry(function()
			return (store :: DataStore):UpdateAsync(key, function(old: any)
				local now = os.time()
				if type(old) == "table" and old.lock and old.lock.job ~= game.JobId and now - (old.lock.t or 0) < 120 and not stolen then
					loaded = nil
					return nil -- otro servidor lo tiene: no tocar
				end
				local data = reconcile(old)
				;(data :: any).lock = { job = game.JobId, t = now }
				loaded = data
				return data
			end)
		end)
		if ok and loaded then
			return reconcile(loaded)
		end
		task.wait(6)
	end
	return reconcile(loaded)
end

local function saveProfile(player: Player, release: boolean)
	local data = profiles[player]
	if not data or not storeWorks then
		return
	end
	data.last = os.time()
	local key = "p_" .. player.UserId
	retry(function()
		return (store :: DataStore):UpdateAsync(key, function(old: any)
			if type(old) == "table" and old.lock and old.lock.job ~= game.JobId then
				return nil -- perdimos el candado: no sobrescribir
			end
			local copy = table.clone(data :: any)
			copy.lock = if release then nil else { job = game.JobId, t = os.time() }
			return copy
		end)
	end)
end

-- ===== Cálculos =====
local function rarityOf(pet: Pet): Rarities.Rarity
	return Rarities.byId[pet.r]
end

local function slotsOf(p: Profile): number
	return Eco.slotsFor(p.dome, p.slots)
end

-- mascotas colocadas que producen (no huevos ni naciendo)
local function producing(pet: Pet): boolean
	return pet.slot ~= nil and not pet.egg and not pet.hatching
end

local function placedItems(p: Profile): { Pet }
	local list = {}
	for _, pet in p.pets do
		if pet.slot or pet.inc then
			table.insert(list, pet)
		end
	end
	return list
end

local function incsOf(p: Profile): number
	return Eco.incubators(p.dome)
end

-- objetos que llevas en la mochila (ni en el corral ni incubando)
local function bagCount(p: Profile): number
	local n = 0
	for _, pet in p.pets do
		if not pet.slot and not pet.inc and not (pet :: any).eq then
			n += 1
		end
	end
	return n
end
local function bagCap(p: Profile): number
	return Eco.bagSize(p.up.bag or 0) + (if pass(p, "bag") then 30 else 0)
end

-- compañeros equipados: suman daño y suerte
local function companionStats(p: Profile): (number, number)
	local dmg, luck = 0, 0
	for _, pet in p.pets do
		if (pet :: any).eq and not pet.egg then
			local r = Rarities.byId[pet.r]
			if r then
				local d, l = Eco.companionBonus(r.tier, pet.m, (pet :: any).lv)
				dmg += d
				luck += l
			end
		end
	end
	return dmg, luck
end
-- bono de amigos: +10% de monedas por cada amigo en el mismo servidor (máx. +30%)
local friendsOf: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any
local function friendBonus(p: Profile): number
	return 1 + 0.1 * math.min(friendsOf[p] or 0, 3)
end
local function coinMult(p: Profile): number
	return friendBonus(p) * Eco.rebirthMult((p :: any).reb or 0) * (if pass(p, "money") then 2 else 1) * (if pass(p, "vip") then 1.25 else 1)
end
local function equipMax(p: Profile): number
	return Eco.equipSlots((p :: any).reb or 0, pass(p, "equip"))
end

local function weaponOf(p: Profile)
	return Eco.WEAPON_BY_ID[p.weapon] or Eco.WEAPONS[1]
end

-- pociones guardadas y efectos activos (hasta cuándo)
local function potionsOf(p: Profile): { [string]: number }
	local q = p :: any
	if type(q.potions) ~= "table" then q.potions = { money = 0, luck = 0 } end
	return q.potions
end
local function boostsOf(p: Profile): { [string]: number }
	local q = p :: any
	if type(q.boost) ~= "table" then q.boost = { money = 0, luck = 0 } end
	return q.boost
end
local function boostActive(p: Profile, k: string): boolean
	return (boostsOf(p)[k] or 0) > os.time()
end

local function luckOf(p: Profile): number
	local _, compLuck = companionStats(p)
	return Eco.luck(p.up.luck or 0) * (if p.luckUntil > os.time() then Eco.LUCK_MULT else 1)
		* (if boostActive(p, "luck") then Eco.POTIONS.luck.mult else 1)
		* Eco.rebirthLuck((p :: any).reb or 0) * (1 + compLuck) * (if pass(p, "luck") then 2 else 1)
		* (if Eco.weekendActive(os.time()) then Eco.WEEKEND_LUCK else 1)
end

local function cpsOf(p: Profile): number
	local total = 0
	for _, pet in p.pets do
		if producing(pet) then
			local r = rarityOf(pet)
			if r then
				total += Eco.petCps(r.tier, pet.m, (pet :: any).sp, (pet :: any).lv)
			end
		end
	end
	return total
end

local function speciesOf(p: Profile): number
	local n = 0
	for _, c in p.index do
		if c > 0 then
			n += 1
		end
	end
	return n
end

local function petValue(pet: Pet): number
	local r = rarityOf(pet)
	if not r then
		return 0
	end
	local v = Eco.petCps(r.tier, pet.m, (pet :: any).sp, (pet :: any).lv) * Eco.SELL_FACTOR
	return math.floor(if pet.egg then Eco.CPS[r.tier] * Eco.SELL_FACTOR * Eco.EGG_SELL else v)
end

local function findPet(p: Profile, id: string): (Pet?, number?)
	for i, pet in p.pets do
		if pet.id == id then
			return pet, i
		end
	end
	return nil, nil
end

local function occupant(p: Profile, slot: number): Pet?
	for _, pet in p.pets do
		if pet.slot == slot then
			return pet
		end
	end
	return nil
end

local function occupantInc(p: Profile, inc: number): Pet?
	for _, pet in p.pets do
		if pet.inc == inc then
			return pet
		end
	end
	return nil
end

local function freeInc(p: Profile): number?
	for i = 1, incsOf(p) do
		if not occupantInc(p, i) then
			return i
		end
	end
	return nil
end

local function freeSlot(p: Profile): number?
	for s = 1, slotsOf(p) do
		if not occupant(p, s) then
			return s
		end
	end
	return nil
end

local function newId(): string
	return HttpService:GenerateGUID(false):sub(1, 8)
end

-- colocar / quitar (los huevos guardan su progreso de incubación)
-- mascotas: slot = vive en el corral. huevos: inc = incubadora
local function putIn(item: Pet, where: number)
	if item.egg then
		local r = rarityOf(item)
		item.inc = where
		item.hatchAt = os.time() + (item.left or Eco.INCUBATE[r.tier])
		item.left = nil
	else
		item.slot = where
	end
end

local function takeOut(item: Pet)
	if (item :: any).opening then
		return -- se está abriendo ahora mismo
	end
	if item.egg and item.hatchAt then
		item.left = math.max(0, item.hatchAt - os.time())
		item.hatchAt = nil
	end
	item.slot = nil
	item.inc = nil
end

-- ===== Inventario de Roblox (mochila) =====
-- Cada huevo y mascota guardada es una herramienta: se equipa y se pone en un espacio de la cúpula
local toolsOf: { [Player]: { [string]: Tool } } = {}

local function makeTool(pet: Pet): Tool
	local r = rarityOf(pet)
	local mut = pet.m and Eco.MUT_BY_ID[pet.m]
	local tool = Instance.new("Tool")
	tool.CanBeDropped = false
	local lv = (pet :: any).lv or 1
	tool.Name = if pet.egg then (if (pet :: any).ev then Eco.EVENT.name else "Huevo " .. r.name)
		else (if lv > 1 then Eco.stars(lv) .. " " else "") .. (if mut then mut.name .. " " else "") .. Rarities.pet(r.id, (pet :: any).sp).creature
	tool:SetAttribute("Species", if pet.egg then nil else ((pet :: any).sp or r.id))
	tool.ToolTip = if pet.egg then "Ponlo en un espacio de tu cúpula para que nazca" else "Ponlo en un espacio de tu cúpula para que produzca"
	tool:SetAttribute("ItemId", pet.id)
	tool:SetAttribute("ItemKind", if pet.egg then "egg" else "pet")
	tool:SetAttribute("Rarity", r.id)
	tool:SetAttribute("BaseName", tool.Name)
	local eggs = ReplicatedStorage.Assets:FindFirstChild("Eggs")
	local template = eggs and eggs:FindFirstChild(r.id)
	-- ícono en la barra: miniatura del modelo (huevo o cabeza de la mascota)
	local iconPart: MeshPart? = nil
	if pet.egg and template and template:IsA("MeshPart") then
		iconPart = template
	else
		local rigs = ReplicatedStorage.Assets:FindFirstChild("PetRigs")
		local rig = rigs and (rigs:FindFirstChild((pet :: any).sp or r.id) or rigs:FindFirstChild(r.id))
		local head = rig and (rig:FindFirstChild("Head") or rig:FindFirstChild("Body"))
		if head and head:IsA("MeshPart") then
			iconPart = head
		end
	end
	local meshNum = iconPart and string.match(iconPart.MeshId, "%d+")
	if meshNum then
		tool.TextureId = "rbxthumb://type=Asset&id=" .. meshNum .. "&w=150&h=150"
	end
	local handle: BasePart
	local rigs = ReplicatedStorage.Assets:FindFirstChild("PetRigs")
	local rig = rigs and (rigs:FindFirstChild((pet :: any).sp or r.id) or rigs:FindFirstChild(r.id))
	if pet.egg and template and template:IsA("BasePart") then
		handle = template:Clone()
		handle.Size = template.Size * (2.3 / template.Size.Y)
		for _, c in handle:GetChildren() do
			if not c:IsA("SurfaceAppearance") then
				c:Destroy()
			end
		end
	elseif not pet.egg and rig then
		-- la mascota en miniatura en la mano
		local h = Instance.new("Part")
		h.Size = Vector3.new(0.5, 0.5, 0.5)
		h.Transparency = 1
		handle = h
		local height = (rig:GetAttribute("Height") :: number?) or 3
		local k = 2.2 / height
		for _, bp in rig:GetChildren() do
			local rest = bp:GetAttribute("Rest")
			local rs = bp:GetAttribute("RestSize")
			if bp:IsA("BasePart") and typeof(rest) == "CFrame" and typeof(rs) == "Vector3" then
				local c = bp:Clone()
				for _, x in c:GetChildren() do
					if not x:IsA("SurfaceAppearance") then x:Destroy() end
				end
				c.Size = rs * k
				c.CFrame = CFrame.new(0, 0, 0) * CFrame.new(rest.Position * k - Vector3.new(0, 0.4, 0)) * rest.Rotation
				if bp:GetAttribute("Hidden") then c.Transparency = 1 end
				c.Anchored = false
				c.CanCollide = false
				c.CanQuery = false
				c.CanTouch = false
				c.Massless = true
				c.Name = "Mini"
				local w = Instance.new("Weld")
				w.Part0 = h
				w.Part1 = c
				w.C0 = c.CFrame
				w.Parent = c
				c.Parent = tool
			end
		end
	else
		local orb = Instance.new("Part")
		orb.Shape = Enum.PartType.Ball
		orb.Size = Vector3.one * 1.1
		orb.Material = Enum.Material.Neon
		orb.Color = if mut then mut.color else r.color
		handle = orb
		local sp = Instance.new("Sparkles")
		sp.SparkleColor = orb.Color
		sp.Parent = orb
	end
	handle.Name = "Handle"
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanQuery = false
	handle.Massless = true
	local light = Instance.new("PointLight")
	light.Color = r.color
	light.Range = 6
	light.Parent = handle
	handle.Parent = tool
	-- sostenido al frente, un poco arriba de la mano
	tool.Grip = if pet.egg then CFrame.new(0, -0.55, 0.2) else CFrame.new(0, -0.3, 0.3) * CFrame.Angles(0, math.pi, 0)
	return tool
end

local function syncTools(player: Player)
	local p = profiles[player]
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not p or not backpack then
		return
	end
	-- Una herramienta por grupo (mismo tipo, rareza, especie y mutación visible): "Huevo Raro x3"
	local function groupKey(pet: Pet): string
		if pet.egg then
			return "egg:" .. pet.r .. (if (pet :: any).ev then ":ev" else "")
		end
		return "pet:" .. pet.r .. ":" .. tostring((pet :: any).sp or "") .. ":" .. tostring(pet.m or "") .. ":" .. tostring((pet :: any).lv or 1)
	end
	local have: { [string]: Tool } = {}
	for _, container in { backpack, player.Character } do
		if container then
			for _, t in container:GetChildren() do
				local key = t:IsA("Tool") and t:GetAttribute("GroupKey")
				if typeof(key) == "string" and not have[key] then
					have[key] = t
				elseif t:IsA("Tool") and t:GetAttribute("ItemId") then
					t:Destroy() -- herramienta vieja (sin grupo) o repetida
				end
			end
		end
	end
	local groups: { [string]: { Pet } } = {}
	for _, pet in p.pets do
		if not pet.slot and not pet.inc and not pet.hatching and not (pet :: any).eq then
			local key = groupKey(pet)
			groups[key] = groups[key] or {}
			table.insert(groups[key], pet)
		end
	end
	for key, t in have do
		if not groups[key] then
			t:Destroy()
			have[key] = nil
		end
	end
	for key, list in groups do
		local t = have[key]
		if not t then
			t = makeTool(list[1])
			t:SetAttribute("GroupKey", key)
			t.Parent = backpack
		end
		local tool = t :: Tool
		tool:SetAttribute("ItemId", list[1].id)
		tool:SetAttribute("Count", #list)
		local base = (tool:GetAttribute("BaseName") :: string?) or tool.Name
		local want = if #list > 1 then base .. " x" .. #list else base
		if tool.Name ~= want then
			tool.Name = want
		end
	end
end

-- ===== Mercado (igual para todo el servidor) =====
type Offer = { key: string, kind: string, r: string, m: string?, price: number, stock: number }
local market: { Offer } = {}
local marketAt = 0

local function rollMutation(): string?
	local roll = math.random()
	local acc = 0
	for _, mu in Eco.MUTATIONS do
		acc += mu.chance
		if roll < acc then
			return mu.id
		end
	end
	return nil
end

local function restockMarket()
	table.clear(market)
	for i = 1, Eco.MARKET_SIZE do
		local r = Rarities.roll(rng, Eco.MARKET_LUCK)
		local kind = "egg"
		local mut: string? = nil
		table.insert(market, {
			key = newId(), kind = kind, r = r.id, m = mut,
			price = Eco.eggPrice(r.tier),
			stock = if r.tier >= 5 then 1 else rng:NextInteger(2, 4),
		})
	end
	marketAt = os.time() + Eco.MARKET_EVERY
end

-- ===== Estado hacia el cliente =====
local function applyAttributes(player: Player, p: Profile)
	local w = weaponOf(p)
	player:SetAttribute("Range", Eco.range(p.up.power, w.range))
	local compDmg = companionStats(p)
	player:SetAttribute("Damage", w.damage * Eco.damage(p.up.damage) * (1 + compDmg))
	player:SetAttribute("Rebirths", (p :: any).reb or 0)
	player:SetAttribute("Likes", (p :: any).likes or 0)
	local comp = {}
	for _, pet in p.pets do
		if (pet :: any).eq and not pet.egg then
			table.insert(comp, string.format("%s|%s|%d", tostring((pet :: any).sp or pet.r), tostring(pet.m or ""), (pet :: any).lv or 1))
		end
	end
	player:SetAttribute("Companions", table.concat(comp, ";"))
	player:SetAttribute("Cooldown", Eco.cooldown(p.up.reload, w.cooldown))
	player:SetAttribute("Weapon", w.id)
	player:SetAttribute("LuckUntil", p.luckUntil)
	player:SetAttribute("Luck", luckOf(p))
	player:SetAttribute("Dome", p.dome)
	player:SetAttribute("BagCap", bagCap(p))
	player:SetAttribute("CPS", cpsOf(p))
	local speed = Eco.walkSpeed(p.up.speed or 0)
	player:SetAttribute("WalkSpeed", speed)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.WalkSpeed = speed
	end
end

local function clientPets(p: Profile): { any }
	local list = {}
	for _, pet in p.pets do
		table.insert(list, {
			id = pet.id, r = pet.r, m = if pet.egg then nil else pet.m, -- la mutación se descubre al nacer
			placed = pet.slot ~= nil or pet.inc ~= nil, slot = pet.slot, inc = pet.inc, egg = pet.egg == true, hatchAt = pet.hatchAt, left = pet.left,
			sp = if pet.egg then nil else ((pet :: any).sp or pet.r), name = if pet.egg then nil else Rarities.pet(pet.r, (pet :: any).sp).creature,
			hatching = pet.hatching == true,
			ready = (pet :: any).ready == true and not (pet :: any).opening,
			lv = (pet :: any).lv or 1, eq = (pet :: any).eq == true, ev = (pet :: any).ev,
		})
	end
	return list
end

-- números para los logros
local function statsOf(p: Profile): { [string]: number }
	local q = p :: any
	local st = if type(q.st) == "table" then q.st else {}
	local sp = 0
	for _, c in (if type(q.spx) == "table" then q.spx else {}) do
		if c > 0 then sp += 1 end
	end
	return {
		captures = p.captures, species = sp, hatched = st.hatched or 0, fused = st.fused or 0,
		rebirths = q.reb or 0, likes = q.likes or 0, trades = st.trades or 0, bosses = st.bosses or 0, total = p.total,
	}
end

local ensureMissions: (Player, Profile) -> any -- (se define más abajo, en Misiones diarias)
local weeklyInfo: (Profile) -> any
local spinsOf: (Profile) -> number

-- Pase Estelar: progreso de la temporada actual (se reinicia cuando cambia la temporada)
local function seasonOf(p: Profile): any
	local q = p :: any
	if type(q.season) ~= "table" or q.season.id ~= Eco.SEASON.id then
		q.season = { id = Eco.SEASON.id, xp = 0, f = {}, pr = {}, prem = false }
	end
	return q.season
end

local function sendState(player: Player)
	local p = profiles[player]
	local s = sessions[player]
	if not p or not s then
		return
	end
	stateRemote:FireClient(player, {
		pets = clientPets(p),
		slots = slotsOf(p),
		dome = p.dome,
		luck = luckOf(p),
		up = p.up,
		play = p.play,
		gifts = p.gifts,
		milestones = p.milestones,
		index = p.index,
		luckUntil = p.luckUntil,
		waveEnds = s.waveStart + Eco.WAVE_SECONDS,
		cps = cpsOf(p) * coinMult(p),
		reb = (p :: any).reb or 0,
		rebCost = Eco.rebirthCost((p :: any).reb or 0),
		equipMax = equipMax(p),
		codes = (p :: any).codes or {},
		ach = (p :: any).ach or {},
		stats = statsOf(p),
		likes = (p :: any).likes or 0,
		passes = passOf[p] or {},
		species = speciesOf(p),
		captures = p.captures,
		noSave = not storeWorks,
		serverNow = os.time(),
		market = market,
		marketAt = marketAt,
		bag = bagCount(p),
		bagCap = bagCap(p),
		incs = incsOf(p),
		weapons = p.weapons,
		weapon = p.weapon,
		tut = p.tut,
		mis = ensureMissions(player, p),
		week = weeklyInfo(p),
		spins = spinsOf(p),
		potions = potionsOf(p),
		boost = boostsOf(p),
		season = seasonOf(p),
		friends = friendsOf[p] or 0,
		wmis = (p :: any).wmis,
		weekend = Eco.weekendActive(os.time()),
		weekendEnds = Eco.weekendEnds(os.time()),
		bought = (p :: any).bought or {},
		hatchTokens = (p :: any).hatchTokens or 0,
	})
end

local function refreshZoo(player: Player)
	local p = profiles[player]
	if p then
		Zoo.render(player, placedItems(p), slotsOf(p), cpsOf(p), p.dome, incsOf(p))
	end
end

local function syncWeapon(player: Player)
	local p = profiles[player]
	if not p then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	local current = (char and char:FindFirstChild("Rompeestrellas")) or (backpack and backpack:FindFirstChild("Rompeestrellas"))
	if current and current:GetAttribute("Weapon") == p.weapon then
		return
	end
	local models = ServerStorage:FindFirstChild("Weapons")
	local template = models and models:FindFirstChild(p.weapon) :: Tool?
	if not template or not backpack then
		return
	end
	local wasEquipped = current ~= nil and current.Parent == char
	if current then
		current:Destroy()
	end
	local tool = template:Clone()
	tool.Name = "Rompeestrellas"
	tool:SetAttribute("Weapon", p.weapon)
	tool.Parent = backpack
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and (wasEquipped or not current) then
		hum:EquipTool(tool)
	end
end

local function syncAll(player: Player)
	local p = profiles[player]
	if not p then
		return
	end
	applyAttributes(player, p)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats :: any).Monedas.Value = math.floor(p.coins)
		;(stats :: any).Especies.Value = speciesOf(p)
	end
	local index = player:FindFirstChild("Index")
	if index then
		for id, c in p.index do
			local v = index:FindFirstChild(id) :: IntValue?
			if v then
				v.Value = c
			end
		end
	end
	local spIndex = player:FindFirstChild("SpeciesIndex")
	if spIndex then
		for key, c in (p :: any).spx or {} do
			local v = spIndex:FindFirstChild(key) :: IntValue?
			if v then
				v.Value = c
			end
		end
	end
	syncTools(player)
	syncWeapon(player)
	sendState(player)
end

local function notify(player: Player, payload: { [string]: any })
	notifyRemote:FireClient(player, payload)
end

-- contadores para los logros
local function stat(p: Profile, k: string, n: number)
	local q = p :: any
	if type(q.st) ~= "table" then
		q.st = {}
	end
	q.st[k] = (q.st[k] or 0) + n
end

-- XP del Pase Estelar por jugar
local function seasonXP(player: Player, p: Profile, k: string, mult: number?)
	if os.time() >= Eco.SEASON.ends then return end
	local n = (Eco.SEASON_XP[k] or 0) * (mult or 1)
	if n <= 0 then return end
	local se = seasonOf(p)
	local before = Eco.seasonLevel(se.xp)
	se.xp += n
	local after = Eco.seasonLevel(se.xp)
	if after > before then
		notify(player, { kind = "seasonUp", lvl = after })
	end
end

-- ===== Misiones diarias =====
-- 4 misiones cada día (iguales para el mismo jugador ese día) y un cofre al completarlas todas.
local MISSION_POOL = {
	{ id = "break", text = "Rompe %d meteoritos", icon = "☄", amounts = { 8, 15, 25 }, base = 300 },
	{ id = "hatch", text = "Haz nacer %d huevos", icon = "🥚", amounts = { 2, 4, 6 }, base = 400 },
	{ id = "rare", text = "Consigue %d meteoritos Raros o mejores", icon = "💎", amounts = { 1, 3, 5 }, base = 500 },
	{ id = "epic", text = "Consigue %d meteoritos Épicos o mejores", icon = "🌟", amounts = { 1, 2 }, base = 900 },
	{ id = "coins", text = "Gana ★%s monedas", icon = "★", amounts = { 1, 2, 3 }, base = 350 },
	{ id = "shop", text = "Compra %d huevos en la Tienda", icon = "🛒", amounts = { 1, 2 }, base = 450 },
	{ id = "upgrade", text = "Compra %d mejoras", icon = "⚡", amounts = { 1, 2, 3 }, base = 400 },
	{ id = "sell", text = "Vende %d mascotas o huevos", icon = "💰", amounts = { 2, 4 }, base = 300 },
	{ id = "discover", text = "Descubre %d especie nueva", icon = "📖", amounts = { 1 }, base = 1000 },
}
local MISSIONS_PER_DAY = 4
local payingMission = false
local misPushAt: { [Player]: number } = {}

function ensureMissions(player: Player, p: Profile): any
	local mis = (p :: any).mis
	if type(mis) == "table" and mis.day == today() then
		return mis
	end
	local day = today()
	local seed = player.UserId % 100000
	for k = 1, #day do
		seed = (seed * 31 + string.byte(day, k)) % 2147483
	end
	local r = Random.new(seed)
	local cps = math.max(1, cpsOf(p))
	local pool = table.clone(MISSION_POOL)
	local list = {}
	while #list < MISSIONS_PER_DAY and #pool > 0 do
		local def = table.remove(pool, r:NextInteger(1, #pool))
		local k = r:NextInteger(1, #def.amounts)
		local need = def.amounts[k]
		local text
		if def.id == "coins" then
			need = math.max(2000, math.floor(cps * 240 * k / 100) * 100)
			text = string.format(def.text, Eco.format(need))
		else
			text = string.format(def.text, need)
		end
		local coins = math.floor((def.base * k + cps * 60 * k) / 10) * 10
		table.insert(list, { id = def.id, icon = def.icon, text = text, need = need, have = 0, claimed = false, coins = coins })
	end
	mis = {
		day = day, list = list, chest = false,
		chestCoins = math.floor((3000 + cps * 300) / 10) * 10, chestLuck = 10,
		chestEgg = if p.dome >= 4 then "Legendary" elseif p.dome >= 2 then "Epic" else "Rare",
	}
	;(p :: any).mis = mis
	return mis
end

-- ===== Misiones semanales: 3 metas largas con premios grandes (se renuevan cada lunes) =====
local WEEKLY_POOL = {
	{ id = "break", text = "Rompe %d meteoritos", icon = "☄", need = { 150, 250, 400 }, egg = "Legendary" },
	{ id = "hatch", text = "Haz nacer %d huevos", icon = "🥚", need = { 20, 35, 50 }, egg = "Legendary" },
	{ id = "rare", text = "Consigue %d meteoritos Raros o mejores", icon = "💎", need = { 25, 40, 60 }, egg = "Mythic" },
	{ id = "shop", text = "Compra %d huevos en la Tienda", icon = "🛒", need = { 6, 10, 15 }, egg = "Legendary" },
	{ id = "upgrade", text = "Compra %d mejoras", icon = "⚡", need = { 6, 10, 15 }, egg = "Epic" },
	{ id = "discover", text = "Descubre %d especies nuevas", icon = "📖", need = { 2, 3, 4 }, egg = "Mythic" },
	{ id = "sell", text = "Vende %d mascotas o huevos", icon = "💰", need = { 15, 25, 40 }, egg = "Epic" },
}
local function weekId(): number
	-- semanas que empiezan el lunes 00:00 UTC
	return (os.time() - 345600) // 604800
end
function Service.weekEnds(): number
	return (weekId() + 1) * 604800 + 345600
end
local function ensureWeeklyMissions(player: Player, p: Profile): any
	local q = p :: any
	local w = weekId()
	if type(q.wmis) == "table" and q.wmis.week == w then
		return q.wmis
	end
	local r = Random.new((player.UserId % 100000) * 7919 + w)
	local cps = math.max(1, cpsOf(p))
	local pool = table.clone(WEEKLY_POOL)
	local list = {}
	while #list < 3 and #pool > 0 do
		local def = table.remove(pool, r:NextInteger(1, #pool))
		local k = r:NextInteger(1, #def.need)
		table.insert(list, {
			id = def.id, icon = def.icon, text = string.format(def.text, def.need[k]), need = def.need[k], have = 0,
			claimed = false, coins = math.floor((8000 * k + cps * 900 * k) / 10) * 10, egg = def.egg,
		})
	end
	q.wmis = { week = w, list = list, ends = Service.weekEnds() }
	return q.wmis
end

-- suma progreso a las misiones del tipo "id"
local function missionEvent(player: Player, p: Profile, id: string, amount: number)
	if payingMission or amount <= 0 then
		return
	end
	-- también cuenta para las semanales
	local wm = ensureWeeklyMissions(player, p)
	for _, m in wm.list do
		if m.id == id and not m.claimed and m.have < m.need then
			m.have = math.min(m.need, m.have + amount)
		end
	end
	local mis = ensureMissions(player, p)
	local changed, finished = false, nil
	for _, m in mis.list do
		if m.id == id and not m.claimed and m.have < m.need then
			m.have = math.min(m.need, m.have + amount)
			changed = true
			if m.have >= m.need then
				finished = m
			end
		end
	end
	if not changed then
		return
	end
	if finished then
		notifyRemote:FireClient(player, { kind = "misDone", text = finished.text, icon = finished.icon, mis = mis })
		misPushAt[player] = os.clock()
	elseif id ~= "coins" or os.clock() - (misPushAt[player] or 0) > 2 then
		misPushAt[player] = os.clock()
		notifyRemote:FireClient(player, { kind = "mis", mis = mis })
	end
end

local function addCoins(player: Player, p: Profile, amount: number)
	if amount > 0 and boostActive(p, "money") then
		amount *= Eco.POTIONS.money.mult -- poción de dinero
	end
	if amount > 0 then
		amount = math.floor(amount * coinMult(p)) -- renacer y pase de monedas
	end
	missionEvent(player, p, "coins", amount)
	p.coins += amount
	p.total += amount
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats :: any).Monedas.Value = math.floor(p.coins)
	end
end

local function checkMilestones(player: Player, p: Profile)
	local species = speciesOf(p)
	for i, ms in Eco.MILESTONES do
		local key = tostring(i)
		if species >= ms.species and not p.milestones[key] then
			p.milestones[key] = true
			p.slots += ms.slots
			addCoins(player, p, ms.coins)
			notify(player, { kind = "milestone", title = ms.title, slots = ms.slots, coins = ms.coins, species = ms.species })
		end
	end
end

-- llena los espacios libres con las mejores mascotas guardadas (no toca huevos)
local function autoPlace(p: Profile)
	local stored = {}
	for _, pet in p.pets do
		if not pet.slot and not pet.inc and not pet.egg and not (pet :: any).eq then
			table.insert(stored, pet)
		end
	end
	table.sort(stored, function(a, b)
		return petValue(a) > petValue(b)
	end)
	for _, pet in stored do
		local s = freeSlot(p)
		if not s then
			break
		end
		putIn(pet, s)
	end
end

-- ===== Tutorial =====
local function tutorialStep(player: Player, p: Profile, step: number)
	if p.tut ~= step then
		return
	end
	local t = Eco.TUTORIAL[step]
	if not t then
		return
	end
	p.tut = step + 1
	addCoins(player, p, t.coins)
	if t.egg then
		table.insert(p.pets, { id = newId(), r = t.egg, m = rollMutation(), egg = true })
	end
	notify(player, { kind = "tut", done = step, coins = t.coins, egg = t.egg, finished = p.tut > #Eco.TUTORIAL })
	task.defer(syncAll, player)
end

-- ===== API para MeteorService =====
function Service.isReady(player: Player): boolean
	return profiles[player] ~= nil
end
function Service.range(player: Player): number
	return (player:GetAttribute("Range") :: number?) or Eco.range(0)
end
function Service.cooldown(player: Player): number
	return (player:GetAttribute("Cooldown") :: number?) or Eco.cooldown(0)
end
function Service.damage(player: Player): number
	return (player:GetAttribute("Damage") :: number?) or 1
end
function Service.luck(player: Player): number
	local p = profiles[player]
	return if p then luckOf(p) else 1
end

-- Al romper un meteorito: el huevo va a la mochila. La mutación se decide ya, pero se ve al nacer.
function Service.giveEgg(player: Player, rarityId: string): boolean
	local p = profiles[player]
	local s = sessions[player]
	local rarity = Rarities.byId[rarityId]
	if not p or not s or not rarity then
		return false
	end
	p.captures += 1
	seasonXP(player, p, "capture")
	p.index[rarityId] = (p.index[rarityId] or 0) + 1
	missionEvent(player, p, "break", 1)
	if rarity.tier >= 3 then missionEvent(player, p, "rare", 1) end
	if rarity.tier >= 4 then missionEvent(player, p, "epic", 1) end
	s.waveCaptures += 1
	s.waveBest = math.max(s.waveBest, rarity.tier)
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		(stats :: any).Capturas.Value = p.captures
	end
	local sold = 0
	if #p.pets >= Eco.MAX_ITEMS or bagCount(p) >= bagCap(p) then
		sold = math.floor(Eco.CPS[rarity.tier] * Eco.SELL_FACTOR * Eco.EGG_SELL)
		addCoins(player, p, sold)
	else
		table.insert(p.pets, { id = newId(), r = rarityId, m = rollMutation(), egg = true })
	end
	checkMilestones(player, p)
	notify(player, { kind = "egg", r = rarityId, sold = sold, first = p.captures <= 2 })
	syncAll(player)
	tutorialStep(player, p, 1)
	return true
end
-- compatibilidad
Service.onCapture = function(player: Player, rarityId: string): string?
	Service.giveEgg(player, rarityId)
	return nil
end

function Service.landOf(player: Player)
	return Zoo.landOf(player)
end
function Service.isInLand(player: Player, pos: Vector3): boolean
	return Zoo.isInLand(player, pos)
end
function Service.domeOf(player: Player): number
	local p = profiles[player]
	return if p then p.dome else 1
end
function Service.maxMeteors(player: Player): number
	local p = profiles[player]
	return if p then Eco.maxMeteors(p.dome) else 3
end
-- Propina de un visitante (segundos de producción)
function Service.tip(player: Player): number
	local p = profiles[player]
	if not p then return 0 end
	local amount = math.floor(25 + cpsOf(p) * Eco.VISITOR_TIP)
	addCoins(player, p, amount)
	notify(player, { kind = "tip", coins = math.floor(amount * coinMult(p)) })
	syncAll(player)
	return amount
end
-- datos para las tablas de líderes
function Service.boardStats(player: Player): { [string]: number }?
	local p = profiles[player]
	if not p then return nil end
	local s = statsOf(p)
	return { total = math.floor(p.total), species = s.species, rebirths = s.rebirths, likes = s.likes }
end

function Service.isWild(pos: Vector3, margin: number?): boolean
	return Zoo.isWild(pos, margin)
end

function Service.giantReward(player: Player, breaker: boolean, share: number?, rank: number?)
	local p = profiles[player]
	if not p then
		return
	end
	local sh = math.clamp(share or 0, 0, 1)
	local amount = math.floor((500 + cpsOf(p) * Eco.GIANT_REWARD_SECONDS) * (if breaker then 2 else 1) * (1 + sh * 2))
	missionEvent(player, p, "giant", 1)
	stat(p, "bosses", 1)
	seasonXP(player, p, "giant")
	addCoins(player, p, amount)
	-- huevo según lo que ayudaste: el que más daño hizo gana un Legendario
	local egg = if rank == 1 then "Legendary" elseif sh >= 0.15 then "Epic" elseif sh >= 0.03 then "Rare" else nil
	if egg and #p.pets < Eco.MAX_ITEMS then
		table.insert(p.pets, { id = newId(), r = egg, m = rollMutation(), egg = true })
	end
	notify(player, { kind = "giantReward", coins = amount, breaker = breaker, egg = egg, rank = rank, share = sh })
	syncAll(player)
end

local function addSpecies(p: Profile, key: string)
	local spx = (p :: any).spx
	if type(spx) ~= "table" then
		spx = {}
		;(p :: any).spx = spx
	end
	spx[key] = (spx[key] or 0) + 1
	return spx[key] == 1 -- ¿es nueva?
end

-- ===== Nacimiento de huevos en la cúpula =====
local function hatchEgg(player: Player, p: Profile, item: Pet)
	local r = rarityOf(item)
	local pos = Zoo.padPosition(player, item.inc :: number)
	-- la especie se descubre al nacer: cualquiera de las de su rareza
	if not (item :: any).sp then
		(item :: any).sp = Rarities.rollSpecies(rng, r.id)
	end
	local info = Rarities.pet(r.id, (item :: any).sp)
	if addSpecies(p, info.key) then
		missionEvent(player, p, "discover", 1)
	end
	missionEvent(player, p, "hatch", 1)
	stat(p, "hatched", 1)
	seasonXP(player, p, "hatch")
	;(item :: any).ready = nil
	;(item :: any).opening = nil
	item.egg = nil
	item.hatchAt = nil
	item.inc = nil
	item.slot = freeSlot(p)
	item.hatching = true
	refreshZoo(player)
	if pos then
		hatchFx:FireAllClients(r.id, pos, player.DisplayName, player.UserId, item.m, info.key)
	end
	local mut = item.m and Eco.MUT_BY_ID[item.m]
	if r.tier >= 6 or (mut and r.tier >= 3) then
		announceRemote:FireAllClients(string.format("¡En la cúpula de %s nació %s%s (%s)!", player.DisplayName, if mut then mut.name .. " " else "", info.creature, r.name), r.id)
	end
	task.delay(Eco.HATCH_SHOW[r.tier] or 5, function()
		if profiles[player] ~= p then
			return
		end
		item.hatching = nil
		notify(player, { kind = "hatched", r = r.id, m = item.m, sp = info.key, name = info.creature, toBag = item.slot == nil })
		tutorialStep(player, p, 3)
		refreshZoo(player)
		syncAll(player)
	end)
end

-- ===== Acciones del cliente (todo validado) =====
local handlers: { [string]: (Player, Profile, any) -> () } = {}

-- Abrir un huevo listo: primero la tira tipo caja (en la pantalla del jugador) y recién
-- cuando termina, el huevo se rompe en el corral. Así no se ve antes qué salió.
local function openEgg(player: Player, p: Profile, id: string?)
	local item: Pet? = nil
	for _, it in p.pets do
		local x = it :: any
		if it.egg and it.inc and x.ready and not x.opening and not it.hatching and (id == nil or it.id == id) then
			item = it
			break
		end
	end
	if not item then return end
	local x = item :: any
	x.opening = true
	local r = rarityOf(item)
	if not x.sp then
		x.sp = Rarities.rollSpecies(rng, r.id)
	end
	local info = Rarities.pet(r.id, x.sp)
	local spx = (p :: any).spx
	local isNew = not (type(spx) == "table" and (spx[info.key] or 0) > 0)
	notify(player, { kind = "hatchRoll", id = item.id, r = r.id, m = item.m, sp = info.key, name = info.creature, new = isNew })
	syncAll(player)
	local it = item
	task.delay(25, function() -- por si el cliente nunca avisa
		if profiles[player] == p and (it :: any).opening and it.egg then
			hatchEgg(player, p, it)
		end
	end)
end
handlers.weeklyMission = function(player, p, msg)
	local wm = ensureWeeklyMissions(player, p)
	local i = tonumber(msg.i)
	local m = i and wm.list[i]
	if not m or m.claimed or m.have < m.need then return end
	m.claimed = true
	payingMission = true
	addCoins(player, p, m.coins)
	payingMission = false
	local gotEgg = nil
	if m.egg and #p.pets < Eco.MAX_ITEMS then
		table.insert(p.pets, { id = newId(), r = m.egg, m = rollMutation(), egg = true })
		gotEgg = m.egg
	end
	seasonXP(player, p, "chest")
	notify(player, { kind = "wmisClaim", coins = m.coins, egg = gotEgg, text = m.text })
end

handlers.open = function(player, p, msg)
	openEgg(player, p, if type(msg.id) == "string" then msg.id else nil)
end
-- Prueba de animaciones del corral: solo el dueño del juego (o en Studio)
local function canDev(player: Player): boolean
	return game:GetService("RunService"):IsStudio() or player.UserId == game.CreatorId
end
handlers.devPet = function(player, _p, msg)
	if not canDev(player) or type(msg.key) ~= "string" then return end
	Zoo.devPet(player, msg.key)
end
handlers.devPetsClear = function(player, _p, _msg)
	if not canDev(player) then return end
	Zoo.devPetsClear(player)
end
handlers.reelDone = function(player, p, msg)
	if type(msg.id) ~= "string" then return end
	local it = findPet(p, msg.id)
	if it and (it :: any).opening and it.egg and it.inc then
		hatchEgg(player, p, it)
	end
end
game:GetService("ProximityPromptService").PromptTriggered:Connect(function(prompt, player)
	if prompt.Name ~= "OpenEgg" or prompt:GetAttribute("Owner") ~= player.UserId then return end
	local p = profiles[player]
	local id = prompt:GetAttribute("EggId")
	if p and type(id) == "string" then
		prompt.Enabled = false
		openEgg(player, p, id)
	end
end)

handlers.place = function(player, p, msg)
	if type(msg.id) ~= "string" then return end
	local pet = findPet(p, msg.id)
	if not pet or pet.slot or pet.inc or pet.hatching then return end
	local s = if pet.egg then freeInc(p) else freeSlot(p)
	if not s then
		notify(player, { kind = "error", text = if pet.egg then "Todas tus incubadoras están ocupadas." else "Tu corral está lleno. Agrándalo o guarda una mascota." })
		return
	end
	putIn(pet, s)
	;(pet :: any).eq = nil
	if pet.egg then
		notify(player, { kind = "incubating", r = pet.r, seconds = (pet.hatchAt :: number) - os.time() })
		tutorialStep(player, p, 2)
	end
end

handlers.store = function(player, p, msg)
	if type(msg.id) ~= "string" then return end
	local pet = findPet(p, msg.id)
	if pet and (pet.slot or pet.inc) and not pet.hatching then
		if bagCount(p) >= bagCap(p) then
			notify(player, { kind = "error", text = "Tu mochila está llena. Mejórala o vende algo." })
			return
		end
		takeOut(pet)
	end
end

-- poner algo de la mochila en un espacio concreto (o vaciarlo si no viene id)
handlers.slotSet = function(player, p, msg)
	local slot = tonumber(msg.slot)
	if not slot or slot ~= math.floor(slot) or slot < 1 or slot > incsOf(p) then return end
	local current = occupantInc(p, slot)
	if current and current.hatching then return end
	if type(msg.id) == "string" then
		local item = findPet(p, msg.id)
		if not item or item.slot or item.inc or item.hatching or not item.egg then
			if item and not item.egg then
				notify(player, { kind = "error", text = "Las incubadoras son para huevos. Suelta la mascota en tu corral." })
			end
			return
		end
		if current then
			takeOut(current)
		end
		putIn(item, slot)
		if item.egg then
			notify(player, { kind = "incubating", r = item.r, seconds = (item.hatchAt :: number) - os.time() })
			tutorialStep(player, p, 2)
		end
	elseif current then
		if bagCount(p) >= bagCap(p) then
			notify(player, { kind = "error", text = "Tu mochila está llena." })
			return
		end
		takeOut(current)
	end
end

handlers.buyWeapon = function(player, p, msg)
	local w = type(msg.id) == "string" and Eco.WEAPON_BY_ID[msg.id]
	if not w then return end
	if p.weapons[w.id] then
		p.weapon = w.id
		notify(player, { kind = "weapon", name = w.name, equipped = true })
		return
	end
	local prev = Eco.WEAPONS[(w :: any).index - 1]
	if prev and not p.weapons[prev.id] then
		notify(player, { kind = "error", text = "Primero consigue " .. prev.name .. "." })
		return
	end
	if p.coins < w.price then
		notify(player, { kind = "error", text = "Te faltan monedas." })
		return
	end
	p.coins -= w.price
	p.weapons[w.id] = true
	p.weapon = w.id
	notify(player, { kind = "weapon", name = w.name, bought = true })
	tutorialStep(player, p, 7)
end

handlers.sell = function(player, p, msg)
	if type(msg.id) ~= "string" then return end
	local pet, i = findPet(p, msg.id)
	if not pet or not i or pet.hatching then return end
	local value = petValue(pet)
	table.remove(p.pets, i)
	missionEvent(player, p, "sell", 1)
	addCoins(player, p, value)
	notify(player, { kind = "sold", coins = value, count = 1 })
end

handlers.sellStored = function(player, p, _msg)
	local total, count = 0, 0
	for i = #p.pets, 1, -1 do
		local pet = p.pets[i]
		if not pet.slot and not pet.inc and not pet.egg and not (pet :: any).eq then
			total += petValue(pet)
			count += 1
			table.remove(p.pets, i)
		end
	end
	if count > 0 then
		missionEvent(player, p, "sell", count)
		addCoins(player, p, total)
		notify(player, { kind = "sold", coins = total, count = count })
	end
end

handlers.autoPlace = function(player, p, _msg)
	for _, pet in p.pets do
		if pet.slot and not pet.hatching then
			pet.slot = nil
		end
	end
	autoPlace(p)
end

handlers.upgrade = function(player, p, msg)
	local u = type(msg.id) == "string" and Eco.UPGRADE_BY_ID[msg.id]
	if not u then return end
	local level = p.up[u.id] or 0
	if level >= u.max then return end
	local cost = Eco.upgradeCost(u.id, level)
	if p.coins < cost then
		notify(player, { kind = "error", text = "Te faltan monedas." })
		return
	end
	p.coins -= cost
	p.up[u.id] = level + 1
	notify(player, { kind = "upgraded", name = u.name, level = level + 1 })
	missionEvent(player, p, "upgrade", 1)
	tutorialStep(player, p, 5)
end

handlers.dome = function(player, p, _msg)
	local nextLevel = Eco.DOME[p.dome + 1]
	if not nextLevel then return end
	if p.coins < nextLevel.cost then
		notify(player, { kind = "error", text = "Te faltan monedas." })
		return
	end
	p.coins -= nextLevel.cost
	p.dome += 1
	notify(player, { kind = "dome", level = p.dome, slots = slotsOf(p), meteors = Eco.maxMeteors(p.dome) })
	tutorialStep(player, p, 8)
end

handlers.buy = function(player, p, msg)
	if type(msg.key) ~= "string" then return end
	local offer: Offer? = nil
	for _, o in market do
		if o.key == msg.key then
			offer = o
		end
	end
	if not offer then return end
	if offer.stock <= 0 then
		notify(player, { kind = "error", text = "Se agotó. Espera a que el mercado se renueve." })
		return
	end
	if p.coins < offer.price then
		notify(player, { kind = "error", text = "Te faltan monedas." })
		return
	end
	if #p.pets >= Eco.MAX_ITEMS or bagCount(p) >= bagCap(p) then
		notify(player, { kind = "error", text = "Tu mochila está llena. Mejórala o vende algo." })
		return
	end
	p.coins -= offer.price
	offer.stock -= 1
	local rarity = Rarities.byId[offer.r]
	if offer.kind == "egg" then
		table.insert(p.pets, { id = newId(), r = offer.r, m = rollMutation(), egg = true })
	else
		local boughtSp = Rarities.rollSpecies(rng, offer.r)
		addSpecies(p, boughtSp)
		table.insert(p.pets, { id = newId(), r = offer.r, m = offer.m, sp = boughtSp } :: any)
		if (p.index[offer.r] or 0) == 0 then
			p.index[offer.r] = 1
			checkMilestones(player, p)
		end
	end
	notify(player, { kind = "bought", name = if offer.kind == "egg" then "Huevo " .. rarity.name else rarity.creature, price = offer.price })
	if offer.kind == "egg" then
		missionEvent(player, p, "shop", 1)
	end
	tutorialStep(player, p, 6)
	-- el stock cambió para todos
	for other in profiles do
		if other ~= player then
			sendState(other)
		end
	end
end

handlers.gift = function(player, p, msg)
	local n = tonumber(msg.n)
	local g = n and Eco.GIFTS[n]
	if not g or p.gifts[tostring(n)] then return end
	if p.play < g.minutes * 60 then return end
	p.gifts[tostring(n)] = true
	seasonXP(player, p, "gift")
	local coins = 0
	if g.coins then
		coins = g.coins + math.floor(cpsOf(p) * (g.cpsSeconds or 0))
		addCoins(player, p, coins)
	end
	if g.luckMinutes then
		p.luckUntil = math.max(p.luckUntil, os.time()) + g.luckMinutes * 60
	end
	notify(player, { kind = "gift", coins = coins, luckMinutes = g.luckMinutes })
end

handlers.noop = function() end

-- el jugador abrió el Índice (paso del entrenamiento)
handlers.tutIndex = function(player, p, _msg)
	tutorialStep(player, p, 4)
end

-- reclamar una misión diaria
handlers.mission = function(player, p, msg)
	local mis = ensureMissions(player, p)
	local i = tonumber(msg.i)
	local m = i and mis.list[i]
	if not m or m.claimed or m.have < m.need then return end
	m.claimed = true
	seasonXP(player, p, "mission")
	payingMission = true
	addCoins(player, p, m.coins)
	payingMission = false
	notify(player, { kind = "misClaim", coins = m.coins, text = m.text, mis = mis })
	tutorialStep(player, p, 9)
end

-- cofre del día: al reclamar todas las misiones
handlers.missionChest = function(player, p, _msg)
	local mis = ensureMissions(player, p)
	if mis.chest then return end
	for _, m in mis.list do
		if not m.claimed then return end
	end
	mis.chest = true
	seasonXP(player, p, "chest")
	payingMission = true
	addCoins(player, p, mis.chestCoins)
	payingMission = false
	p.luckUntil = math.max(p.luckUntil, os.time()) + mis.chestLuck * 60
	local gotEgg = false
	if #p.pets < Eco.MAX_ITEMS then
		table.insert(p.pets, { id = newId(), r = mis.chestEgg, m = rollMutation(), egg = true })
		gotEgg = true
	end
	;(p :: any).spins = ((p :: any).spins or 0) + 1 -- el cofre regala una tirada de la ruleta
	notify(player, { kind = "misChest", coins = mis.chestCoins, luck = mis.chestLuck, egg = if gotEgg then mis.chestEgg else nil, mis = mis, spin = true })
end

-- da un premio (monedas escaladas, huevo a la mochila, minutos de suerte)
local function grantPrize(player: Player, p: Profile, prize: any): (number, string?)
	local coins = 0
	if prize.coins then
		coins = math.floor(prize.coins + cpsOf(p) * (prize.cpsSec or 0))
		addCoins(player, p, coins)
	end
	if prize.luck then
		p.luckUntil = math.max(p.luckUntil, os.time()) + prize.luck * 60
	end
	local egg = nil
	if prize.egg and #p.pets < Eco.MAX_ITEMS then
		table.insert(p.pets, { id = newId(), r = prize.egg, m = rollMutation(), egg = true })
		egg = prize.egg
	end
	if type(prize.pet) == "table" and #p.pets < Eco.MAX_ITEMS then
		table.insert(p.pets, { id = newId(), r = prize.pet.r, sp = prize.pet.sp or prize.pet.r, m = prize.pet.m } :: any)
		addSpecies(p, prize.pet.sp or prize.pet.r)
	end
	if type(prize.potion) == "table" then
		local pots = potionsOf(p)
		for k, n in prize.potion do
			if Eco.POTIONS[k] then
				pots[k] = (pots[k] or 0) + n
			end
		end
	end
	return coins, egg
end

-- ===== Pociones =====
handlers.usePotion = function(player, p, msg)
	local k = msg.k
	local def = type(k) == "string" and Eco.POTIONS[k]
	if not def then return end
	local pots = potionsOf(p)
	if (pots[k] or 0) < 1 then return end
	pots[k] -= 1
	local b = boostsOf(p)
	b[k] = math.max(b[k] or 0, os.time()) + def.minutes * 60
	notify(player, { kind = "potionUsed", k = k, untilT = b[k] })
end
handlers.buyPotion = function(player, p, msg)
	local k = msg.k
	if type(k) ~= "string" or not Eco.POTIONS[k] then return end
	local price = Eco.potionPrice(k, cpsOf(p))
	if p.coins < price then
		notify(player, { kind = "error", text = "Te faltan monedas para esa poción." })
		return
	end
	p.coins -= price
	local pots = potionsOf(p)
	pots[k] = (pots[k] or 0) + 1
	notify(player, { kind = "potionBought", k = k })
end

-- ===== Premio semanal: racha de 7 días, cada día mejor =====
local function yesterday(): string
	return os.date("!%Y-%m-%d", os.time() - 86400) :: string
end
function weeklyInfo(p: Profile): any
	local w = (p :: any).week
	if type(w) ~= "table" then
		w = { streak = 0, last = "" }
		;(p :: any).week = w
	end
	local claimed = w.last == today()
	local day = if claimed then w.streak elseif w.last == yesterday() then (w.streak % #Eco.WEEKLY) + 1 else 1
	return { day = math.max(1, day), claimed = claimed }
end
handlers.weekly = function(player, p, _msg)
	local info = weeklyInfo(p)
	if info.claimed then return end
	local prize = Eco.WEEKLY[info.day]
	if not prize then return end
	local coins, egg = grantPrize(player, p, prize)
	local w = (p :: any).week
	w.streak = info.day
	w.last = today()
	seasonXP(player, p, "weekly")
	notify(player, { kind = "weekly", day = info.day, coins = coins, egg = egg, potion = prize.potion, big = prize.big, pet = prize.pet })
	if prize.pet then
		refreshZoo(player)
		syncAll(player)
	end
end

-- ===== Ruleta estelar: 1 tirada gratis al día =====
function spinsOf(p: Profile): number
	local q = p :: any
	if q.spinDay ~= today() then
		q.spinDay = today()
		q.spins = (q.spins or 0) + (if pass(p, "vip") then 2 else 1)
	end
	return q.spins or 0
end
handlers.spin = function(player, p, _msg)
	if spinsOf(p) < 1 then return end
	local q = p :: any
	q.spins -= 1
	local total = 0
	for _, pr in Eco.SPIN_PRIZES do
		total += pr.w
	end
	local pick = rng:NextNumber() * total
	local index = #Eco.SPIN_PRIZES
	for i, pr in Eco.SPIN_PRIZES do
		pick -= pr.w
		if pick <= 0 then
			index = i
			break
		end
	end
	local prize = Eco.SPIN_PRIZES[index]
	local coins, egg = grantPrize(player, p, prize)
	notify(player, { kind = "spinResult", i = index, coins = coins, egg = egg, potion = prize.potion, spins = q.spins })
end

-- ===== Fusión: 3 iguales (especie, mutación y estrellas) se vuelven 1 con una estrella más =====
local function fuseKey(pet: Pet): string
	local x = pet :: any
	return string.format("%s|%s|%s|%d", pet.r, tostring(x.sp or pet.r), tostring(pet.m), x.lv or 1)
end
local function fusable(pet: Pet): boolean
	local x = pet :: any
	return not pet.egg and not pet.hatching and not x.opening
end
handlers.fuse = function(player, p, msg)
	if type(msg.id) ~= "string" then return end
	local base = findPet(p, msg.id)
	if not base or not fusable(base) then return end
	local lv = (base :: any).lv or 1
	if lv >= Eco.STAR_MAX then
		notify(player, { kind = "error", text = "Esta mascota ya tiene todas sus estrellas." })
		return
	end
	local key = fuseKey(base)
	local picks: { Pet } = { base }
	-- primero las de la mochila; después las del corral
	for pass2 = 1, 2 do
		for _, pet in p.pets do
			if #picks >= Eco.FUSE_NEED then break end
			local inCorral = pet.slot ~= nil
			if pet ~= base and fusable(pet) and (inCorral == (pass2 == 2)) and not table.find(picks, pet) and fuseKey(pet) == key then
				table.insert(picks, pet)
			end
		end
	end
	if #picks < Eco.FUSE_NEED then
		notify(player, { kind = "error", text = string.format("Necesitas %d iguales: misma especie, mutación y estrellas.", Eco.FUSE_NEED) })
		return
	end
	local slot: number? = nil
	for _, pet in picks do
		slot = slot or pet.slot
	end
	for i = #p.pets, 1, -1 do
		local pet = p.pets[i]
		if pet ~= base and table.find(picks, pet) then
			table.remove(p.pets, i)
		end
	end
	local k = base :: any
	k.lv = lv + 1
	if not base.slot and slot then
		base.slot = slot -- la nueva se queda en el corral donde estaba una de ellas
		k.eq = nil
	end
	stat(p, "fused", 1)
	local r = rarityOf(base)
	local info = Rarities.pet(r.id, k.sp)
	notify(player, { kind = "fused", name = info.creature, sp = info.key, r = r.id, m = base.m, lv = k.lv })
	if k.lv >= 3 then
		announceRemote:FireAllClients(string.format("%s fusionó un %s %s", player.DisplayName, info.creature, Eco.stars(k.lv)), r.id)
	end
end

-- ===== Compañeros: te siguen y te dan daño y suerte =====
handlers.equip = function(player, p, msg)
	if type(msg.id) ~= "string" then return end
	local pet = findPet(p, msg.id)
	if not pet or pet.egg or pet.hatching or (pet :: any).opening then return end
	local x = pet :: any
	if x.eq then
		x.eq = nil
		if bagCount(p) > bagCap(p) then
			x.eq = true
			notify(player, { kind = "error", text = "Tu mochila está llena: no hay dónde guardarla." })
		end
		return
	end
	local n = 0
	for _, it in p.pets do
		if (it :: any).eq then n += 1 end
	end
	if n >= equipMax(p) then
		notify(player, { kind = "error", text = string.format("Ya tienes %d compañeros. Quita uno primero.", equipMax(p)) })
		return
	end
	if pet.slot then
		takeOut(pet)
	end
	x.eq = true
	notify(player, { kind = "equipped", name = Rarities.pet(pet.r, x.sp).creature })
end
-- equipa los mejores compañeros automáticamente (de la mochila)
handlers.equipBest = function(player, p, _msg)
	for _, it in p.pets do
		(it :: any).eq = nil
	end
	local list = {}
	for _, it in p.pets do
		if not it.egg and not it.hatching and not it.slot and not it.inc then
			table.insert(list, it)
		end
	end
	table.sort(list, function(a, b)
		local ra, rb = rarityOf(a), rarityOf(b)
		local da = Eco.companionBonus(ra.tier, a.m, (a :: any).lv)
		local db = Eco.companionBonus(rb.tier, b.m, (b :: any).lv)
		return da > db
	end)
	for i = 1, math.min(equipMax(p), #list) do
		(list[i] :: any).eq = true
	end
end

-- ===== Renacer =====
handlers.rebirth = function(player, p, _msg)
	local q = p :: any
	local n = q.reb or 0
	local cost = Eco.rebirthCost(n)
	if p.coins < cost then
		notify(player, { kind = "error", text = "Necesitas ★" .. Eco.format(cost) .. " para renacer." })
		return
	end
	q.reb = n + 1
	p.coins = 0
	for _, u in Eco.UPGRADES do
		if u.id ~= "bag" then
			p.up[u.id] = 0
		end
	end
	local stats = player:FindFirstChild("leaderstats")
	if stats and stats:FindFirstChild("Renacer") then
		(stats :: any).Renacer.Value = q.reb
	end
	announceRemote:FireAllClients(string.format("%s renació por %dª vez", player.DisplayName, q.reb), "Legendary")
	notify(player, { kind = "rebirth", n = q.reb, mult = Eco.rebirthMult(q.reb), luck = Eco.rebirthLuck(q.reb) })
end

-- ===== Códigos =====
handlers.code = function(player, p, msg)
	local raw = if type(msg.code) == "string" then msg.code:sub(1, 30) else ""
	local code = string.upper((raw:gsub("%s+", "")))
	local c = Eco.CODES[code]
	if not c then
		notify(player, { kind = "code", ok = false, text = "Ese código no existe." })
		return
	end
	local q = p :: any
	if type(q.codes) ~= "table" then q.codes = {} end
	if q.codes[code] then
		notify(player, { kind = "code", ok = false, text = "Ya usaste ese código." })
		return
	end
	q.codes[code] = true
	grantPrize(player, p, c)
	if c.spins then
		spinsOf(p)
		q.spins = (q.spins or 0) + c.spins
	end
	notify(player, { kind = "code", ok = true, text = "¡Canjeado! " .. c.text })
end

-- ===== Logros =====
handlers.ach = function(player, p, msg)
	local a = nil
	for _, it in Eco.ACHIEVEMENTS do
		if it.id == msg.id then a = it end
	end
	if not a then return end
	local q = p :: any
	if type(q.ach) ~= "table" then q.ach = {} end
	if q.ach[a.id] or (statsOf(p)[a.stat] or 0) < a.goal then return end
	q.ach[a.id] = true
	local coins, egg = grantPrize(player, p, a)
	notify(player, { kind = "ach", name = a.name, icon = a.icon, coins = coins, egg = egg, potion = a.potion })
end

-- ===== Me gusta (uno por corral al día) =====
handlers.like = function(player, p, msg)
	local uid = tonumber(msg.uid)
	local target = uid and Players:GetPlayerByUserId(uid)
	local tp = target and profiles[target]
	if not target or target == player or not tp then return end
	local q = p :: any
	if type(q.liked) ~= "table" then q.liked = {} end
	if q.liked[tostring(uid)] == today() then
		notify(player, { kind = "error", text = "Ya le diste me gusta hoy. ¡Vuelve mañana!" })
		return
	end
	q.liked[tostring(uid)] = today()
	local tq = tp :: any
	tq.likes = (tq.likes or 0) + 1
	target:SetAttribute("Likes", tq.likes)
	notify(target, { kind = "liked", name = player.DisplayName, likes = tq.likes })
	notify(player, { kind = "likeSent", name = target.DisplayName })
	sendState(target)
end

-- ===== Huevo de evento =====
handlers.buyEvent = function(player, p, _msg)
	local ev = Eco.EVENT
	if not Eco.eventActive(os.time()) then
		notify(player, { kind = "error", text = "El evento ya terminó." })
		return
	end
	if p.coins < ev.price then
		notify(player, { kind = "error", text = "Te faltan monedas para el " .. ev.name .. "." })
		return
	end
	if #p.pets >= Eco.MAX_ITEMS or bagCount(p) >= bagCap(p) then
		notify(player, { kind = "error", text = "Tu mochila está llena." })
		return
	end
	local pick = rng:NextNumber()
	local chosen = ev.species[1]
	for _, s in ev.species do
		pick -= s.chance
		if pick <= 0 then
			chosen = s
			break
		end
	end
	p.coins -= ev.price
	table.insert(p.pets, { id = newId(), r = chosen.r, m = rollMutation(), egg = true, sp = chosen.key, ev = ev.id } :: any)
	notify(player, { kind = "eventEgg" })
end

-- ===== Intercambios (todo lo valida el servidor) =====
type Trade = { a: Player, b: Player, offer: { [Player]: { string } }, ready: { [Player]: boolean } }
local tradeOf: { [Player]: Trade } = {}
local tradeReq: { [Player]: { [Player]: number } } = {}
local TRADE_MAX = 6
local function tradeable(pet: Pet?): boolean
	if not pet then return false end
	local x = pet :: any
	return not pet.slot and not pet.inc and not pet.hatching and not x.opening and not x.eq and not x.ready
end
local function pushTrade(t: Trade)
	local function list(pl: Player)
		local out = {}
		local pp = profiles[pl]
		for _, id in t.offer[pl] or {} do
			local pet = pp and findPet(pp, id)
			if pet then
				local x = pet :: any
				table.insert(out, {
					id = pet.id, r = pet.r, egg = pet.egg == true, m = if pet.egg then nil else pet.m,
					sp = if pet.egg then nil else (x.sp or pet.r), lv = x.lv or 1, ev = x.ev,
					name = if pet.egg then nil else Rarities.pet(pet.r, x.sp).creature,
				})
			end
		end
		return out
	end
	for _, me in { t.a, t.b } do
		local other = if me == t.a then t.b else t.a
		notify(me, { kind = "trade", open = true, other = other.DisplayName, otherId = other.UserId, mine = list(me), theirs = list(other), readyMe = t.ready[me] == true, readyThem = t.ready[other] == true })
	end
end
local function endTrade(t: Trade, text: string?)
	for _, pl in { t.a, t.b } do
		if tradeOf[pl] == t then
			tradeOf[pl] = nil
		end
		if pl.Parent then
			notify(pl, { kind = "trade", open = false, text = text })
		end
	end
end
handlers.tradeReq = function(player, _p, msg)
	local target = Players:GetPlayerByUserId(tonumber(msg.uid) or 0)
	if not target or target == player or not profiles[target] then return end
	if tradeOf[player] or tradeOf[target] then
		notify(player, { kind = "error", text = "Esa persona ya está en un intercambio." })
		return
	end
	tradeReq[target] = tradeReq[target] or {}
	tradeReq[target][player] = os.clock()
	notify(target, { kind = "tradeReq", from = player.UserId, name = player.DisplayName })
	notify(player, { kind = "info", text = "Solicitud enviada a " .. target.DisplayName })
end
handlers.tradeAccept = function(player, _p, msg)
	local from = Players:GetPlayerByUserId(tonumber(msg.uid) or 0)
	local reqs = tradeReq[player]
	local at = from and reqs and reqs[from]
	if not from or not at or os.clock() - at > 60 then return end
	if reqs then
		reqs[from] = nil
	end
	if tradeOf[player] or tradeOf[from] or not profiles[from] then return end
	local t: Trade = { a = from, b = player, offer = { [from] = {}, [player] = {} }, ready = {} }
	tradeOf[from] = t
	tradeOf[player] = t
	pushTrade(t)
end
handlers.tradeSet = function(player, p, msg)
	local t = tradeOf[player]
	if not t or type(msg.ids) ~= "table" then return end
	local ids, seen = {}, {}
	for _, id in msg.ids do
		if type(id) == "string" and not seen[id] and #ids < TRADE_MAX and tradeable(findPet(p, id)) then
			seen[id] = true
			table.insert(ids, id)
		end
	end
	t.offer[player] = ids
	t.ready = {} -- cualquier cambio quita el "listo" de los dos
	pushTrade(t)
end
handlers.tradeReady = function(player, _p, _msg)
	local t = tradeOf[player]
	if not t then return end
	t.ready[player] = true
	if not (t.ready[t.a] and t.ready[t.b]) then
		pushTrade(t)
		return
	end
	local pa, pb = profiles[t.a], profiles[t.b]
	if not pa or not pb then
		endTrade(t, "Se canceló el intercambio.")
		return
	end
	local function collect(pp: Profile, ids: { string }): { Pet }?
		local out = {}
		for _, id in ids do
			local pet = findPet(pp, id)
			if not pet or not tradeable(pet) then return nil end
			table.insert(out, pet)
		end
		return out
	end
	local moveA, moveB = collect(pa, t.offer[t.a] or {}), collect(pb, t.offer[t.b] or {})
	if not moveA or not moveB then
		endTrade(t, "Algo cambió y se canceló el intercambio.")
		return
	end
	if #moveA == 0 and #moveB == 0 then
		endTrade(t, "No había nada que cambiar.")
		return
	end
	if bagCount(pa) - #moveA + #moveB > bagCap(pa) or bagCount(pb) - #moveB + #moveA > bagCap(pb) then
		endTrade(t, "Una de las mochilas no tiene espacio.")
		return
	end
	local function move(from: Profile, to: Profile, list: { Pet })
		for _, pet in list do
			local _, i = findPet(from, pet.id)
			if i then
				table.remove(from.pets, i)
				table.insert(to.pets, pet)
				if not pet.egg then
					addSpecies(to, (pet :: any).sp or pet.r)
				end
			end
		end
	end
	move(pa, pb, moveA)
	move(pb, pa, moveB)
	stat(pa, "trades", 1)
	stat(pb, "trades", 1)
	endTrade(t, "¡Intercambio hecho!")
	for _, pl in { t.a, t.b } do
		refreshZoo(pl)
		syncAll(pl)
	end
end
handlers.tradeCancel = function(player, _p, _msg)
	local t = tradeOf[player]
	if t then
		endTrade(t, player.DisplayName .. " canceló el intercambio.")
	end
end

local HUB_CF = CFrame.lookAt(Vector3.new(0, 6, 72), Vector3.new(0, 6, 0))
Service.syncWeapon = syncWeapon
Service.HUB_CF = HUB_CF
handlers.tp = function(player, p, msg)
	local char = player.Character
	if not char then return end
	if msg.where == "home" or msg.where == "zoo" then
		local cf = Zoo.homeCF(player)
		if cf then
			char:PivotTo(cf)
		end
	elseif msg.where == "giant" then
		local spot = workspace:GetAttribute("GiantSpot")
		if typeof(spot) == "Vector3" and (workspace:GetAttribute("GiantAt") or workspace:GetAttribute("GiantActive")) then
			-- quedar a un lado del cráter, mirando hacia él
			local from = spot - spot.Unit * 70
			char:PivotTo(CFrame.lookAt(from + Vector3.new(0, 8, 0), spot + Vector3.new(0, 8, 0)))
		else
			char:PivotTo(HUB_CF)
		end
	elseif msg.where == "hub" or msg.where == "arena" then
		char:PivotTo(HUB_CF)
	elseif msg.where == "shop" then
		-- frente a la Tienda de huevos, mirándola
		local hub = workspace:FindFirstChild("Hub")
		local shop = hub and hub:FindFirstChild("EggShop") :: Model?
		if shop then
			local pv = shop:GetPivot()
			local spot = pv.Position + pv.LookVector * 13
			spot = Vector3.new(spot.X, 6, spot.Z)
			char:PivotTo(CFrame.lookAt(spot, Vector3.new(pv.Position.X, 6, pv.Position.Z)))
		else
			char:PivotTo(HUB_CF)
		end
	elseif msg.where == "visit" then
		local target = Players:GetPlayerByUserId(tonumber(msg.uid) or 0)
		local cf = target and Zoo.homeCF(target)
		if cf then
			char:PivotTo(cf)
		end
	end
end

actionRemote.OnServerEvent:Connect(function(player: Player, msg: unknown)
	local p = profiles[player]
	local s = sessions[player]
	if not p or not s or type(msg) ~= "table" then
		return
	end
	local now = os.clock()
	s.actionBudget = math.min(8, s.actionBudget + (now - s.lastAction) * 8)
	s.lastAction = now
	if s.actionBudget < 1 then
		return
	end
	s.actionBudget -= 1
	local m = msg :: any
	local h = type(m.a) == "string" and handlers[m.a]
	if not h then
		return
	end
	h(player, p, m)
	refreshZoo(player)
	syncAll(player)
end)

-- ===== Tienda con Robux =====
local productKeyById: { [number]: string } = {}
for k, d in Eco.PRODUCTS do
	if d.productId > 0 then
		productKeyById[d.productId] = k
	end
end
local hatchTarget: { [Player]: string } = setmetatable({}, { __mode = "k" }) :: any

local function rollNova(): (string, string?)
	local x = rng:NextNumber()
	local pick = Eco.NOVA_ODDS[1].r
	for _, o in Eco.NOVA_ODDS do
		x -= o.chance
		if x <= 0 then
			pick = o.r
			break
		end
	end
	local m: string? = nil
	if rng:NextNumber() < Eco.NOVA_MUT then
		local y = rng:NextNumber()
		m = if y < 0.04 then "rainbow" elseif y < 0.16 then "cosmic" elseif y < 0.45 then "neon" else "gold"
	end
	return pick, m
end

-- el huevo elegido (o el que más le falta) de la incubadora nace ya
local function hatchNow(p: Profile, id: string?): boolean
	local target: Pet? = nil
	for _, it in p.pets do
		local x = it :: any
		if it.egg and it.inc and not x.ready and not it.hatching and it.hatchAt and it.hatchAt > os.time() then
			if id ~= nil and it.id == id then
				target = it
				break
			end
			if target == nil or (it.hatchAt or 0) > ((target :: Pet).hatchAt or 0) then
				target = it
			end
		end
	end
	if not target then return false end
	(target :: Pet).hatchAt = os.time()
	return true
end

local function grantProduct(player: Player, p: Profile, key: string): boolean
	local d = Eco.PRODUCTS[key]
	if not d then return false end
	local q = p :: any
	q.bought = q.bought or {}
	if d.prize then
		local prize = d.prize
		local coins, egg = grantPrize(player, p, prize)
		if prize.spins then
			spinsOf(p)
			q.spins = (q.spins or 0) + prize.spins
		end
		notify(player, { kind = "shopGot", key = key, coins = coins, egg = egg, potion = prize.potion, pet = prize.pet, spins = prize.spins })
	elseif d.minutes then
		local c = Eco.coinPack(key, cpsOf(p) * coinMult(p))
		p.coins += c
		p.total += c
		notify(player, { kind = "shopGot", key = key, coins = c })
	elseif d.nova then
		local got = {}
		for _ = 1, d.nova do
			local r, m = rollNova()
			local sp = Rarities.rollSpecies(rng, r)
			table.insert(p.pets, { id = newId(), r = r, sp = sp, m = m } :: any)
			addSpecies(p, sp)
			p.index[r] = math.max(1, p.index[r] or 0)
			table.insert(got, { r = r, sp = sp, m = m })
			local rr = Rarities.byId[r]
			if rr and rr.tier >= 6 then
				local info = Rarities.species(sp) :: any
				announceRemote:FireAllClients(string.format("¡%s sacó %s %s del Huevo Supernova!", player.DisplayName, if info then info.creature else rr.name, rr.name), r)
			end
		end
		notify(player, { kind = "nova", got = got })
	elseif key == "hatch" then
		if not hatchNow(p, hatchTarget[player]) then
			q.hatchTokens = (q.hatchTokens or 0) + 1
		end
		hatchTarget[player] = nil
		notify(player, { kind = "shopGot", key = key })
	elseif key == "hatchAll" then
		local n = 0
		while hatchNow(p, nil) do
			n += 1
			if n > 20 then break end
		end
		if n == 0 then
			q.hatchTokens = (q.hatchTokens or 0) + 2
		end
		notify(player, { kind = "shopGot", key = key })
	elseif key == "season" then
		seasonOf(p).prem = true
		notify(player, { kind = "seasonPrem" })
		announceRemote:FireAllClients(string.format("%s desbloqueó el Pase Estelar Premium", player.DisplayName), "Mythic")
	elseif key == "seasonLvl" then
		local se = seasonOf(p)
		local lvl, into, need = Eco.seasonLevel(se.xp)
		if need > 0 then
			se.xp += need - into
			notify(player, { kind = "seasonUp", lvl = lvl + 1 })
		end
	else
		return false
	end
	q.bought[key] = (q.bought[key] or 0) + 1
	refreshZoo(player)
	syncAll(player)
	return true
end

-- compras de prueba en Studio (sin cobrar): solo cuando el producto todavía no existe en Roblox
handlers.devBuy = function(player, p, msg)
	if not game:GetService("RunService"):IsStudio() then return end
	local key = msg.k
	if type(key) ~= "string" or not Eco.PRODUCTS[key] or Eco.PRODUCTS[key].productId > 0 then return end
	if key == "hatch" and type(msg.id) == "string" then
		hatchTarget[player] = msg.id
	end
	grantProduct(player, p, key)
end
handlers.devPass = function(player, p, msg)
	if not game:GetService("RunService"):IsStudio() then return end
	local ps = type(msg.id) == "string" and Eco.PASS_BY_ID[msg.id]
	if not ps or ps.passId > 0 then return end
	passOf[p] = passOf[p] or {}
	passOf[p][ps.id] = true
	notify(player, { kind = "pass", name = ps.name })
end
-- el cliente avisa qué huevo quiere hacer nacer antes de abrir la compra
handlers.hatchTarget = function(player, _p, msg)
	if type(msg.id) == "string" and #msg.id < 40 then
		hatchTarget[player] = msg.id
	end
end
-- usar un "Nacer ya" guardado (si compró sin tener huevos incubando)
handlers.hatchToken = function(player, p, msg)
	local q = p :: any
	if (q.hatchTokens or 0) < 1 then return end
	if hatchNow(p, if type(msg.id) == "string" then msg.id else nil) then
		q.hatchTokens -= 1
	end
end

-- ===== Pase Estelar: reclamar premios =====
local function claimSeason(player: Player, p: Profile, l: number, track: string): any?
	local se = seasonOf(p)
	local lvl = Eco.seasonLevel(se.xp)
	if l < 1 or l > lvl then return nil end
	if track == "pr" and not se.prem then return nil end
	local list = se[track]
	if type(list) ~= "table" or list[tostring(l)] then return nil end
	local rw = Eco.SEASON_REWARDS[l]
	if not rw then return nil end
	list[tostring(l)] = true
	local prize = if track == "pr" then rw.prem else rw.free
	local coins, egg = grantPrize(player, p, prize)
	return { l = l, t = track, coins = coins, egg = egg, potion = prize.potion, pet = prize.pet, big = prize.big, icon = prize.icon }
end
handlers.seasonClaim = function(player, p, msg)
	local l = tonumber(msg.l)
	local t = msg.t
	if not l or (t ~= "f" and t ~= "pr") then return end
	local got = claimSeason(player, p, math.floor(l), t)
	if got then
		got.kind = "seasonGot"
		notify(player, got)
	end
end
handlers.seasonAll = function(player, p, _msg)
	local se = seasonOf(p)
	local lvl = Eco.seasonLevel(se.xp)
	local coins, n = 0, 0
	local eggs, pets, pots = {}, {}, 0
	for l = 1, lvl do
		for _, t in { "f", "pr" } do
			local got = claimSeason(player, p, l, t)
			if got then
				n += 1
				coins += got.coins or 0
				if got.egg then table.insert(eggs, got.egg) end
				if got.pet then table.insert(pets, got.pet) end
				if got.potion then
					for _, c in got.potion do pots += c end
				end
			end
		end
	end
	if n > 0 then
		notify(player, { kind = "seasonAll", n = n, coins = coins, eggs = eggs, pets = pets, pots = pots })
	end
end

-- ===== Entrada y salida de jugadores =====
local function onPlayerAdded(player: Player)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, n in { "Monedas", "Especies", "Renacer", "Capturas" } do
		local v = Instance.new("IntValue")
		v.Name = n
		v.Parent = stats
	end
	stats.Parent = player
	local index = Instance.new("Folder")
	index.Name = "Index"
	for _, r in Rarities.list do
		local v = Instance.new("IntValue")
		v.Name = r.id
		v.Parent = index
	end
	index.Parent = player
	local spIndex = Instance.new("Folder")
	spIndex.Name = "SpeciesIndex"
	for _, r in Rarities.list do
		for _, info in Rarities.speciesList(r.id) do
			local v = Instance.new("IntValue")
			v.Name = info.key
			v.Parent = spIndex
		end
	end
	spIndex.Parent = player

	local p = loadProfile(player)
	if not player.Parent then
		return
	end
	ensureWeeklyMissions(player, p)
	if p.day ~= today() then
		p.day = today()
		p.play = 0
		p.gifts = {}
	end
	-- ningún objeto fuera de los espacios disponibles
	for _, pet in p.pets do
		if (pet.slot and pet.slot > slotsOf(p)) or (pet.inc and pet.inc > incsOf(p)) then
			takeOut(pet)
		end
	end
	profiles[player] = p
	;(stats :: any).Renacer.Value = (p :: any).reb or 0
	-- solo se guardan los me gusta dados hoy
	local q = p :: any
	if type(q.liked) == "table" then
		for k, d in q.liked do
			if d ~= today() then q.liked[k] = nil end
		end
	end
	passOf[p] = {}
	task.spawn(function()
		for _, ps in Eco.PASSES do
			if ps.passId > 0 then
				local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, ps.passId)
				if ok and has then
					passOf[p][ps.id] = true
				end
			end
		end
		if player.Parent and profiles[player] == p then
			syncAll(player)
		end
	end)
	sessions[player] = {
		waveStart = os.time(), waveCaptures = 0, waveCoins = 0, waveBest = 0,
		lastAction = os.clock(), actionBudget = 8, dirtyState = false,
	}
	;(stats :: any).Capturas.Value = p.captures
	Zoo.assign(player)
	refreshZoo(player)
	syncAll(player)
	local function onCharacter(char: Model)
		task.wait(0.15)
		local cf = Zoo.homeCF(player)
		if cf and char.Parent then
			char:PivotTo(cf)
		end
		task.wait(0.2)
		-- la mochila se reinicia al reaparecer: devolver huevos y mascotas
		if profiles[player] then
			applyAttributes(player, p)
			syncTools(player)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
	player:SetAttribute("NoSave", not storeWorks)

	if p.last > 0 then
		local away = math.min(os.time() - p.last, Eco.OFFLINE_CAP)
		local earned = math.floor(cpsOf(p) * away)
		if away > 60 and earned > 0 then
			addCoins(player, p, earned)
			task.delay(3, function()
				if player.Parent then
					notify(player, { kind = "offline", coins = earned, seconds = away })
				end
			end)
		end
	end
	p.last = os.time()
end

local function onPlayerRemoving(player: Player)
	local t = tradeOf[player]
	if t then
		endTrade(t, player.DisplayName .. " se fue del juego.")
	end
	tradeReq[player] = nil
	saveProfile(player, true)
	profiles[player] = nil
	sessions[player] = nil
	toolsOf[player] = nil
	Zoo.release(player)
end

-- ===== Ciclo de 1 segundo =====
local function tick()
	local now = os.time()
	if now >= marketAt then
		restockMarket()
		for player in profiles do
			sendState(player)
			notify(player, { kind = "market" })
		end
	end
	for player, p in profiles do
		local s = sessions[player]
		if not s then
			continue
		end
		local cps = cpsOf(p)
		if cps > 0 then
			addCoins(player, p, cps)
			s.waveCoins += cps
		end
		p.play += 1
		local readyNow = 0
		local fast = pass(p, "fast")
		for _, item in p.pets do
			if fast and item.egg and item.inc and item.hatchAt and not (item :: any).ready then
				item.hatchAt -= 1 -- pase de incubación rápida: el doble de rápido
			end
			if item.egg and item.inc and item.hatchAt and now >= item.hatchAt and not (item :: any).ready then
				-- ya no nace solo: queda listo para que el jugador lo abra
				local x = item :: any
				x.ready = true
				readyNow += 1
				notify(player, { kind = "eggReady", r = item.r })
			end
		end
		if readyNow > 0 then
			refreshZoo(player)
			syncAll(player)
		end
		for i, g in Eco.GIFTS do
			if p.play == g.minutes * 60 and not p.gifts[tostring(i)] then
				notify(player, { kind = "giftReady", n = i })
				sendState(player)
			end
		end
		if Eco.WAVES_ENABLED and now - s.waveStart >= Eco.WAVE_SECONDS then
			local species = speciesOf(p)
			local nextGoal: string? = nil
			for _, ms in Eco.MILESTONES do
				if species < ms.species then
					nextGoal = string.format("Descubre %d especies (%d/%d) para «%s»", ms.species, species, ms.species, ms.title)
					break
				end
			end
			notify(player, {
				kind = "wave", captures = s.waveCaptures, coins = s.waveCoins,
				best = if s.waveBest > 0 then Rarities.list[s.waveBest].id else nil, goal = nextGoal,
			})
			s.waveStart = now
			s.waveCaptures, s.waveCoins, s.waveBest = 0, 0, 0
			sendState(player)
		end
	end
end

local started = false
function Service.start()
	if started then
		return
	end
	started = true
	Zoo.build()
	restockMarket()
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	MarketplaceService.ProcessReceipt = function(info: any)
		local player = Players:GetPlayerByUserId(info.PlayerId)
		local p = player and profiles[player]
		if not player or not p then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local q = p :: any
		q.rc = q.rc or {}
		if q.rc[info.PurchaseId] then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		local key = productKeyById[info.ProductId]
		if not key then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, granted = pcall(grantProduct, player, p, key)
		if not ok or not granted then
			warn("[Tienda] No se pudo entregar", key, granted)
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		q.rc[info.PurchaseId] = os.time()
		-- se guardan solo los últimos recibos
		local n = 0
		local oldestK, oldestT = nil, math.huge
		for k, t in q.rc do
			n += 1
			if t < oldestT then oldestK, oldestT = k, t end
		end
		if n > 60 and oldestK then q.rc[oldestK] = nil end
		task.spawn(saveProfile, player, false)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, bought: boolean)
		local p = profiles[player]
		if not bought or not p then return end
		for _, ps in Eco.PASSES do
			if ps.passId == passId and ps.passId > 0 then
				passOf[p] = passOf[p] or {}
				passOf[p][ps.id] = true
				notify(player, { kind = "pass", name = ps.name })
				syncAll(player)
			end
		end
	end)
	for _, pl in Players:GetPlayers() do
		task.spawn(onPlayerAdded, pl)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			tick()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(12)
			local list = Players:GetPlayers()
			for _, pl in list do
				local p = profiles[pl]
				if p then
					local n = 0
					for _, other in list do
						if other ~= pl then
							local ok, yes = pcall(pl.IsFriendsWith, pl, other.UserId)
							if ok and yes then n += 1 end
						end
					end
					if (friendsOf[p] or 0) ~= n then
						friendsOf[p] = n
						if n > 0 then
							notify(pl, { kind = "info", text = string.format("¡Bono de amigos! +%d%% monedas por jugar con %d amigo%s", math.min(n, 3) * 10, n, if n > 1 then "s" else "") })
						end
						syncAll(pl)
					end
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(4)
			for pl, p in profiles do
				local head = pl.Character and pl.Character:FindFirstChild("Head")
				if head and pass(p, "vip") and not head:FindFirstChild("VipTag") then
					local bb = Instance.new("BillboardGui")
					bb.Name = "VipTag"
					bb.Size = UDim2.fromOffset(110, 34)
					bb.StudsOffset = Vector3.new(0, 3.2, 0)
					bb.MaxDistance = 90
					bb.LightInfluence = 0
					local t = Instance.new("TextLabel")
					t.BackgroundColor3 = Color3.fromRGB(255, 185, 40)
					t.Size = UDim2.fromScale(1, 1)
					t.Text = "VIP"
					t.Font = Enum.Font.FredokaOne
					t.TextScaled = true
					t.TextColor3 = Color3.new(1, 1, 1)
					local c = Instance.new("UICorner")
					c.CornerRadius = UDim.new(1, 0)
					c.Parent = t
					local st = Instance.new("UIStroke")
					st.Color = Color3.fromRGB(28, 14, 48)
					st.Thickness = 2
					st.Parent = t
					t.Parent = bb
					bb.Parent = head
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(120)
			for player in profiles do
				task.spawn(saveProfile, player, false)
			end
		end
	end)
	if game:GetService("RunService"):IsStudio() then
		local dbg = Instance.new("BindableFunction")
		dbg.Name = "DebugEconomy"
		dbg.OnInvoke = function(cmd: string, player: Player, arg: any)
			local p = profiles[player]
			if not p then
				return "sin perfil"
			end
			if cmd == "capture" or cmd == "egg" then
				return Service.giveEgg(player, arg)
			elseif cmd == "pet" then
				local dsp = Rarities.rollSpecies(rng, arg)
				addSpecies(p, dsp)
				table.insert(p.pets, { id = newId(), r = arg, m = nil, sp = dsp } :: any)
				p.index[arg] = math.max(1, p.index[arg] or 0)
				autoPlace(p)
				refreshZoo(player)
				syncAll(player)
				return "ok"
			elseif cmd == "hatchAll" then
				for _, item in p.pets do
					if item.egg and item.inc then
						item.hatchAt = os.time()
					end
				end
				return "ok"
			elseif cmd == "tut" then
				p.tut = arg
				sendState(player)
				return p.tut
			elseif cmd == "restock" then
				marketAt = 0
				return "ok"
			elseif cmd == "coins" then
				addCoins(player, p, arg)
				syncAll(player)
				return p.coins
			elseif cmd == "play" then
				p.play = arg
				sendState(player)
				return p.play
			elseif cmd == "wave" then
				local s = sessions[player]
				s.waveStart = os.time() - Eco.WAVE_SECONDS
				return "ok"
			elseif cmd == "offline" then
				notify(player, { kind = "offline", coins = arg, seconds = 3600 })
				return "ok"
			elseif cmd == "pass" then
				passOf[p] = passOf[p] or {}
				passOf[p][arg] = not passOf[p][arg]
				syncAll(player)
				return passOf[p][arg]
			elseif cmd == "petx" then
				-- arg = { r, sp, m, lv, n }
				for _ = 1, arg.n or 1 do
					table.insert(p.pets, { id = newId(), r = arg.r, m = arg.m, sp = arg.sp or arg.r, lv = arg.lv } :: any)
				end
				addSpecies(p, arg.sp or arg.r)
				refreshZoo(player)
				syncAll(player)
				return #p.pets
			elseif cmd == "raw" then
				return p
			elseif cmd == "likes" then
				(p :: any).likes = arg
				syncAll(player)
				return arg
			elseif cmd == "get" then
				local eggs, stored, placed = 0, 0, 0
				for _, it in p.pets do
					if it.egg then eggs += 1 end
					if it.slot or it.inc then placed += 1 else stored += 1 end
				end
				return { coins = p.coins, items = #p.pets, eggs = eggs, placed = placed, stored = stored, slots = slotsOf(p), dome = p.dome, luck = luckOf(p), cps = cpsOf(p), up = p.up, market = #market, bag = bagCount(p), bagCap = bagCap(p), weapon = p.weapon, incs = incsOf(p) }
			end
			return "?"
		end
		dbg.Parent = game:GetService("ServerStorage")
	end
	game:BindToClose(function()
		local pending = 0
		for player in profiles do
			pending += 1
			task.spawn(function()
				saveProfile(player, true)
				pending -= 1
			end)
		end
		local t0 = os.clock()
		while pending > 0 and os.clock() - t0 < 25 do
			task.wait(0.2)
		end
	end)
end

return Service
