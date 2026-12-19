--!strict
-- Números de la economía de Starfall Zoo. Compartido: el servidor decide, el cliente solo muestra.
local Economy = {}

-- Monedas por segundo de cada criatura según su rareza (tier 1..9)
-- curva más suave: cada rareza vale ~2,3x la anterior (antes saltaba hasta 4x)
Economy.CPS = { 1, 2, 5, 11, 25, 60, 140, 330, 800, 1900, 4500 }

-- Mutaciones: se deciden al conseguir el huevo y se descubren al nacer
Economy.MUTATIONS = {
	{ id = "rainbow", name = "Arcoíris", chance = 0.0015, mult = 10, color = Color3.fromRGB(255, 120, 210), rainbow = true },
	{ id = "cosmic", name = "Cósmica", chance = 0.007, mult = 6, color = Color3.fromRGB(170, 120, 255) },
	{ id = "neon", name = "Neón", chance = 0.025, mult = 3, color = Color3.fromRGB(255, 90, 200) },
	{ id = "gold", name = "Dorada", chance = 0.06, mult = 2, color = Color3.fromRGB(255, 205, 70) },
}
Economy.MUT_BY_ID = {}
for _, m in Economy.MUTATIONS do
	Economy.MUT_BY_ID[m.id] = m
end

-- sp: clave de la especie (la de la derecha de cada huevo produce más)
-- lv: estrellas por fusión (1 a 3)
Economy.STAR_MAX = 3
Economy.STAR_MULT = { 1, 3.5, 12 }
Economy.FUSE_NEED = 3
function Economy.petCps(tier: number, mutation: string?, sp: string?, lv: number?): number
	local base = Economy.CPS[tier] or 1
	local m = mutation and Economy.MUT_BY_ID[mutation]
	local Rar = require(script.Parent:WaitForChild("Rarities")) :: any
	return math.floor(base * (if m then m.mult else 1) * Rar.speciesMult(sp) * (Economy.STAR_MULT[lv or 1] or 1) + 0.5)
end
function Economy.stars(lv: number?): string
	return string.rep("★", lv or 1)
end

-- Compañeros: mascotas equipadas que te siguen y te dan daño y suerte (fracciones: 0.2 = +20%)
Economy.EQUIP_BASE = 3
function Economy.companionBonus(tier: number, mutation: string?, lv: number?): (number, number)
	local m = mutation and Economy.MUT_BY_ID[mutation]
	local k = math.sqrt(Economy.STAR_MULT[lv or 1] or 1) * (if m then math.sqrt(m.mult) else 1)
	return tier * 0.06 * k, tier * 0.03 * k
end

Economy.SELL_FACTOR = 25 -- vender = 25 segundos de producción

-- Vida de los meteoritos: un común necesita ~7 golpes con el arma inicial
function Economy.meteorHP(tier: number): number
	return math.floor(7 * 2.2 ^ (tier - 1))
end

-- Armas: se compran en la Armería Estelar (centro). Cada una mejora mucho a la anterior.
Economy.WEAPONS = {
	{ id = "scrap", name = "Blaster de Chatarra", price = 0, damage = 1, cooldown = 0.32, range = 34, color = Color3.fromRGB(240, 150, 70), desc = "Hecho con piezas viejas. Algo es algo." },
	{ id = "lunar", name = "Blaster Lunar", price = 1500, damage = 2, cooldown = 0.3, range = 38, color = Color3.fromRGB(120, 220, 255), desc = "Ligero, blanco y fiable." },
	{ id = "nebula", name = "Blaster Nebular", price = 7500, damage = 4, cooldown = 0.29, range = 42, color = Color3.fromRGB(200, 110, 255), desc = "Dispara energía de nebulosa." },
	{ id = "comet", name = "Blaster Cometa", price = 35000, damage = 8, cooldown = 0.28, range = 46, color = Color3.fromRGB(255, 150, 60), desc = "Rápido como una cola de cometa." },
	{ id = "aurora", name = "Blaster Aurora", price = 150000, damage = 15, cooldown = 0.27, range = 50, color = Color3.fromRGB(90, 235, 190), desc = "Plasma verde que derrite la roca." },
	{ id = "nova", name = "Blaster Supernova", price = 600000, damage = 28, cooldown = 0.26, range = 54, color = Color3.fromRGB(255, 210, 80), desc = "Calor de una estrella que explota." },
	{ id = "pulsar", name = "Blaster Púlsar", price = 2500000, damage = 50, cooldown = 0.25, range = 58, color = Color3.fromRGB(110, 170, 255), desc = "Pulsos de una estrella de neutrones." },
	{ id = "galaxy", name = "Blaster Galáctico", price = 10000000, damage = 90, cooldown = 0.23, range = 62, color = Color3.fromRGB(150, 90, 255), desc = "Una galaxia entera en cada disparo." },
	{ id = "blackhole", name = "Blaster Agujero Negro", price = 40000000, damage = 160, cooldown = 0.22, range = 66, color = Color3.fromRGB(120, 60, 200), desc = "El definitivo: se traga los meteoritos." },
}
Economy.WEAPON_BY_ID = {}
for i, w in Economy.WEAPONS do
	(w :: any).index = i
	Economy.WEAPON_BY_ID[w.id] = w
end

-- Mejoras (se suman al arma que tengas)
Economy.UPGRADES = {
	{ id = "power", name = "Alcance", desc = "Disparas más lejos", max = 10, base = 40, growth = 1.75 },
	{ id = "damage", name = "Potencia", desc = "+35% de daño por nivel", max = 10, base = 60, growth = 1.8 },
	{ id = "reload", name = "Recarga", desc = "Disparas más seguido", max = 10, base = 50, growth = 1.7 },
	{ id = "luck", name = "Suerte", desc = "Tus meteoritos salen más raros", max = 10, base = 150, growth = 2.1 },
	{ id = "speed", name = "Velocidad", desc = "Caminas más rápido", max = 10, base = 80, growth = 1.85 },
	{ id = "bag", name = "Mochila", desc = "Llevas más huevos y mascotas encima", max = 5, base = 300, growth = 3.4 },
}
Economy.UPGRADE_BY_ID = {}
for _, u in Economy.UPGRADES do
	Economy.UPGRADE_BY_ID[u.id] = u
end
function Economy.upgradeCost(id: string, level: number): number
	local u = Economy.UPGRADE_BY_ID[id]
	return math.floor(u.base * u.growth ^ level)
end
function Economy.range(level: number, weaponRange: number?): number
	return (weaponRange or 34) + 6 * level
end
function Economy.damage(level: number): number -- multiplicador del daño del arma
	return 1 + 0.35 * level
end
function Economy.cooldown(level: number, weaponCooldown: number?): number
	return (weaponCooldown or 0.32) * 0.92 ^ level
end
function Economy.walkSpeed(level: number): number
	return 24 + 3 * level
end
-- multiplica el peso de las rarezas Rara y superiores en TUS meteoritos
function Economy.luck(level: number): number
	return 1 + 0.3 * level
end
-- capacidad de la mochila (objetos que no están en tu corral)
Economy.BAG = { 8, 12, 18, 25, 35, 50 }
function Economy.bagSize(level: number): number
	return Economy.BAG[math.clamp(level + 1, 1, #Economy.BAG)]
end

-- Corral (tu terreno): las mascotas viven y caminan libres adentro. Se agranda pagando.
Economy.DOME = {
	{ radius = 38, slots = 6 },
	{ radius = 46, slots = 10, cost = 1500 },
	{ radius = 54, slots = 15, cost = 9000 },
	{ radius = 62, slots = 21, cost = 50000 },
	{ radius = 70, slots = 28, cost = 250000 },
	{ radius = 78, slots = 36, cost = 1200000 },
}
Economy.LAND_RADIUS = 88 -- radio máximo posible del corral
function Economy.corralRadius(level: number): number
	return Economy.DOME[math.clamp(level, 1, #Economy.DOME)].radius
end
function Economy.slotsFor(dome: number, bonus: number): number
	return Economy.DOME[math.clamp(dome, 1, #Economy.DOME)].slots + bonus
end
-- incubadoras junto a tu casa
function Economy.incubators(dome: number): number
	return 2 + math.floor(dome / 2)
end
-- meteoritos propios a la vez (caen fuera de los terrenos, cerca de ti)
function Economy.maxMeteors(dome: number, _extra: number?): number
	return 6 + (dome - 1)
end

-- Tutorial para jugadores nuevos (cada paso da un premio)
-- Entrenamiento estelar: lo explica Lunito. text = objetivo corto; guide = lo que dice Lunito;
-- button = botón del menú que se ilumina; where = a dónde apunta la guía en el mundo.
Economy.TUTORIAL = {
	{ text = "Rompe un meteorito", coins = 150, where = "zone", icon = "☄", guide = "Sigue la flecha" },
	{ text = "Incuba tu huevo", coins = 250, where = "corral", icon = "🥚", guide = "Ve a una incubadora" },
	{ text = "Abre tu huevo", coins = 400, egg = "Rare", where = "corral", icon = "🥚", guide = "Cuando esté listo" },
	{ text = "Mira el Índice", coins = 300, button = "Índice", icon = "📖", guide = "Toca el botón que brilla" },
	{ text = "Compra una mejora", coins = 800, button = "Mejoras", icon = "⚡", guide = "Toca el botón que brilla" },
	{ text = "Compra un huevo", coins = 1000, button = "Mercado", icon = "🛒", guide = "En la Tienda" },
	{ text = "Consigue el Blaster Lunar", coins = 3000, where = "armory", icon = "🔫", guide = "Sigue la flecha" },
	{ text = "Agranda tu corral", coins = 10000, egg = "Epic", button = "Mascotas", icon = "🏠", guide = "Mascotas → Agrandar" },
	{ text = "Reclama una misión", coins = 5000, button = "Misiones", icon = "📜", guide = "Toca el botón que brilla" },
}
Economy.MAX_ITEMS = 200 -- tope de seguridad del inventario total

-- Huevos: segundos de incubación, por nivel de rareza
-- más espera: las rarezas altas tardan varios minutos (se ve la cuenta regresiva en la incubadora)
Economy.INCUBATE = { 20, 35, 60, 90, 150, 240, 360, 480, 600, 720, 900 }
-- duración aproximada de la animación de nacimiento
Economy.HATCH_SHOW = { 4, 4.5, 5, 6, 7, 8.5, 10, 11.5, 14, 14, 14 }
Economy.EGG_SELL = 0.5 -- un huevo vale la mitad que la mascota

-- Tienda de huevos del centro (se renueva)
Economy.MARKET_EVERY = 300
Economy.MARKET_SIZE = 6
Economy.MARKET_LUCK = 6
function Economy.eggPrice(tier: number): number
	return math.floor(Economy.CPS[tier] * 180 + 60)
end

-- Ganancias sin conexión
Economy.OFFLINE_CAP = 4 * 3600

-- Regalos por tiempo jugado cada día (minutos)
Economy.GIFTS = {
	{ minutes = 3, coins = 150, cpsSeconds = 30 },
	{ minutes = 8, coins = 500, cpsSeconds = 60 },
	{ minutes = 15, luckMinutes = 5 },
	{ minutes = 25, coins = 2000, cpsSeconds = 120 },
	{ minutes = 40, coins = 5000, cpsSeconds = 240, luckMinutes = 10 },
}
Economy.LUCK_MULT = 2

-- Premio semanal: racha de 7 días, cada día mejor (si faltas un día vuelves al día 1).
-- coins + cpsSec segundos de tu producción; egg = huevo; luck = minutos de suerte x2.
Economy.WEEKLY = {
	{ coins = 500, cpsSec = 60, icon = "★", art = "coin1" },
	{ coins = 1000, cpsSec = 120, icon = "★", art = "coin3" },
	{ egg = "Rare", icon = "🥚", art = "egg:Rare" },
	{ coins = 2500, cpsSec = 300, potion = { luck = 1 }, icon = "🍀", art = "potion_luck" },
	{ egg = "Epic", icon = "🥚", art = "egg:Epic" },
	{ coins = 6000, cpsSec = 600, potion = { money = 1 }, icon = "💰", art = "potion_money" },
	{ coins = 15000, cpsSec = 1200, egg = "Mythic", potion = { money = 1, luck = 1 }, icon = "👑", art = "egg:Mythic", big = true },
}

-- Pociones: se guardan y se usan cuando quieras. Duplican el dinero o la suerte por unos minutos
-- (si ya hay una activa, el tiempo se suma).
Economy.POTIONS = {
	money = { name = "Poción de dinero", short = "Dinero x2", minutes = 10, mult = 2, color = Color3.fromRGB(255, 200, 50), art = "potion_money", baseCost = 2500, cpsSec = 400 },
	luck = { name = "Poción de suerte", short = "Suerte x2", minutes = 10, mult = 2, color = Color3.fromRGB(80, 230, 110), art = "potion_luck", baseCost = 2000, cpsSec = 300 },
}
Economy.POTION_ORDER = { "money", "luck" }
function Economy.potionPrice(kind: string, cps: number): number
	local d = Economy.POTIONS[kind]
	if not d then return math.huge end
	return math.floor((d.baseCost + cps * d.cpsSec) / 50) * 50
end

-- Ruleta estelar: 1 tirada gratis al día (+1 por abrir el cofre de misiones). w = peso.
Economy.SPIN_PRIZES = {
	{ id = "c1", label = "Monedas", icon = "★", art = "coin1", w = 28, coins = 300, cpsSec = 60, tier = 1 },
	{ id = "lpot", label = "Poción de suerte", icon = "🍀", art = "potion_luck", w = 16, potion = { luck = 1 }, tier = 2 },
	{ id = "c2", label = "Muchas monedas", icon = "★", art = "coin3", w = 18, coins = 1000, cpsSec = 180, tier = 2 },
	{ id = "rare", label = "Huevo Raro", icon = "🥚", art = "egg:Rare", w = 14, egg = "Rare", tier = 3 },
	{ id = "mpot", label = "Poción de dinero", icon = "💰", art = "potion_money", w = 11, potion = { money = 1 }, tier = 3 },
	{ id = "epic", label = "Huevo Épico", icon = "🥚", art = "egg:Epic", w = 8, egg = "Epic", tier = 4 },
	{ id = "leg", label = "Huevo Legendario", icon = "🥚", art = "egg:Legendary", w = 4, egg = "Legendary", tier = 5 },
	{ id = "jack", label = "¡PREMIO MAYOR!", icon = "💎", art = "gem", w = 1, coins = 20000, cpsSec = 3600, potion = { money = 2, luck = 2 }, tier = 6 },
}

-- Oleadas: cada 5 minutos un resumen
Economy.WAVE_SECONDS = 300

-- Metas por especies distintas descubiertas
Economy.MILESTONES = {
	{ species = 2, slots = 1, coins = 200, title = "Primer par" },
	{ species = 4, slots = 1, coins = 1500, title = "Coleccionista" },
	{ species = 6, slots = 2, coins = 15000, title = "Cazador estelar" },
	{ species = 8, slots = 2, coins = 150000, title = "Leyenda cósmica" },
	{ species = 9, slots = 3, coins = 1000000, title = "Dueño de la singularidad" },
	{ species = 11, slots = 4, coins = 10000000, title = "Leyenda primordial" },
}

-- Meteorito gigante (evento de servidor), en segundos
Economy.GIANT_EVERY = 600
Economy.GIANT_FIRST = 150
Economy.GIANT_WARNING = 60
Economy.GIANT_LUCK = 4
Economy.GIANT_MIN_TIER = 4
Economy.GIANT_REWARD_SECONDS = 90

-- ===== Renacer: reinicias monedas y mejoras a cambio de un multiplicador para siempre =====
function Economy.rebirthCost(n: number): number
	return math.floor(250000 * 6 ^ n)
end
function Economy.rebirthMult(n: number): number -- monedas
	return 1 + 0.5 * n
end
function Economy.rebirthLuck(n: number): number
	return 1 + 0.1 * n
end
function Economy.equipSlots(rebirths: number, pass: boolean?): number
	return Economy.EQUIP_BASE + math.min(2, math.floor(rebirths / 2)) + (if pass then 2 else 0)
end

-- ===== Códigos (se canjean una vez por jugador) =====
Economy.CODES = {
	STARFALL = { coins = 5000, text = "★ 5.000 monedas" },
	UNMINUTO = { egg = "Rare", text = "Huevo Raro" },
	LUNA = { potion = { luck = 1 }, text = "Poción de suerte" },
	NAVIDAD = { egg = "Epic", potion = { money = 1 }, text = "Huevo Épico + poción de dinero" },
	METEORO = { spins = 2, text = "2 tiradas de ruleta" },
}

-- ===== Logros: se reclaman una vez =====
-- stat: captures, species, hatched, fused, rebirths, likes, trades, bosses, total
Economy.ACHIEVEMENTS = {
	{ id = "cap10", icon = "☄", name = "Rompe rocas", desc = "Rompe 10 meteoritos", stat = "captures", goal = 10, coins = 500 },
	{ id = "cap100", icon = "☄", name = "Cazador de meteoritos", desc = "Rompe 100 meteoritos", stat = "captures", goal = 100, egg = "Rare" },
	{ id = "cap1000", icon = "☄", name = "Lluvia de estrellas", desc = "Rompe 1.000 meteoritos", stat = "captures", goal = 1000, egg = "Legendary" },
	{ id = "hat10", icon = "🥚", name = "Incubador", desc = "Abre 10 huevos", stat = "hatched", goal = 10, coins = 1500 },
	{ id = "hat100", icon = "🥚", name = "Granja estelar", desc = "Abre 100 huevos", stat = "hatched", goal = 100, egg = "Epic" },
	{ id = "sp6", icon = "📖", name = "Explorador", desc = "Descubre 6 especies", stat = "species", goal = 6, potion = { luck = 1 } },
	{ id = "sp15", icon = "📖", name = "Naturalista lunar", desc = "Descubre 15 especies", stat = "species", goal = 15, egg = "Legendary" },
	{ id = "fuse1", icon = "✨", name = "Primera fusión", desc = "Fusiona 3 mascotas iguales", stat = "fused", goal = 1, coins = 2000 },
	{ id = "fuse10", icon = "✨", name = "Alquimista", desc = "Haz 10 fusiones", stat = "fused", goal = 10, egg = "Mythic" },
	{ id = "boss3", icon = "💥", name = "Equipo de rescate", desc = "Ayuda con 3 meteoritos gigantes", stat = "bosses", goal = 3, potion = { money = 1 } },
	{ id = "reb1", icon = "🌟", name = "Renacido", desc = "Renace 1 vez", stat = "rebirths", goal = 1, egg = "Mythic" },
	{ id = "like5", icon = "❤", name = "Corral famoso", desc = "Recibe 5 me gusta", stat = "likes", goal = 5, coins = 5000 },
	{ id = "trade1", icon = "🤝", name = "Buen negocio", desc = "Haz un intercambio", stat = "trades", goal = 1, potion = { luck = 1 } },
	{ id = "rich", icon = "💰", name = "Millonario", desc = "Gana 1.000.000 de monedas en total", stat = "total", goal = 1000000, egg = "Mythic" },
}

-- ===== Pases de Robux: passId = número del pase en Roblox (0 = todavía no creado) =====
Economy.PASSES = {
	{ id = "luck", passId = 0, icon = "🍀", name = "Suerte x2", desc = "Tus meteoritos salen más raros, para siempre" },
	{ id = "money", passId = 0, icon = "💰", name = "Monedas x2", desc = "Ganas el doble de monedas, para siempre" },
	{ id = "equip", passId = 0, icon = "🐾", name = "+2 compañeros", desc = "Dos mascotas más te acompañan" },
	{ id = "fast", passId = 0, icon = "⚡", name = "Incubación rápida", desc = "Los huevos nacen el doble de rápido" },
	{ id = "bag", passId = 0, icon = "🎒", name = "Mochila gigante", desc = "+30 espacios en la mochila" },
}
Economy.PASS_BY_ID = {}
for _, ps in Economy.PASSES do
	Economy.PASS_BY_ID[ps.id] = ps
end

-- ===== Visitantes: turistas que pasean por tu corral y dejan propinas =====
Economy.VISITOR_EVERY = 45 -- segundos entre visitantes
Economy.VISITOR_TIP = 20 -- segundos de tu producción

-- ===== Huevo de evento (tiempo limitado) =====
Economy.EVENT = {
	id = "xmas", name = "Huevo Navideño", color = Color3.fromRGB(230, 60, 70),
	starts = os.time({ year = 2026, month = 12, day = 1, hour = 0 }),
	ends = os.time({ year = 2027, month = 1, day = 10, hour = 0 }),
	price = 25000,
	species = { -- r = rareza del animal; chance dentro del huevo
		{ key = "Xmas_1", r = "Rare", chance = 0.6 },
		{ key = "Xmas_2", r = "Epic", chance = 0.3 },
		{ key = "Xmas_3", r = "Legendary", chance = 0.1 },
	},
}
function Economy.eventActive(now: number): boolean
	return now >= Economy.EVENT.starts and now < Economy.EVENT.ends
end

function Economy.format(n: number): string
	n = math.floor(n)
	if n >= 1e9 then
		return string.format("%.2fB", n / 1e9)
	elseif n >= 1e6 then
		return string.format("%.2fM", n / 1e6)
	elseif n >= 1e4 then
		return string.format("%.1fK", n / 1e3)
	end
	local s = tostring(n)
	return (s:reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", ""))
end

return Economy
