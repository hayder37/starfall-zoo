--!strict
-- Números de la economía de Starfall Zoo. Compartido: el servidor decide, el cliente solo muestra.
local Economy = {}

-- Monedas por segundo de cada criatura según su rareza (tier 1..9)
-- curva más suave: cada rareza vale ~2,3x la anterior (antes saltaba hasta 4x)
Economy.CPS = { 1, 2, 5, 11, 25, 60, 140, 330, 800 }

-- Mutaciones: se deciden al conseguir el huevo y se descubren al nacer
Economy.MUTATIONS = {
	{ id = "cosmic", name = "Cósmica", chance = 0.007, mult = 6, color = Color3.fromRGB(170, 120, 255) },
	{ id = "neon", name = "Neón", chance = 0.025, mult = 3, color = Color3.fromRGB(255, 90, 200) },
	{ id = "gold", name = "Dorada", chance = 0.06, mult = 2, color = Color3.fromRGB(255, 205, 70) },
}
Economy.MUT_BY_ID = {}
for _, m in Economy.MUTATIONS do
	Economy.MUT_BY_ID[m.id] = m
end

function Economy.petCps(tier: number, mutation: string?): number
	local base = Economy.CPS[tier] or 1
	local m = mutation and Economy.MUT_BY_ID[mutation]
	return base * (if m then m.mult else 1)
end

Economy.SELL_FACTOR = 25 -- vender = 25 segundos de producción

-- Vida de los meteoritos: un común necesita ~7 golpes con el arma inicial
function Economy.meteorHP(tier: number): number
	return math.floor(7 * 2.2 ^ (tier - 1))
end

-- Armas: se compran en la Armería Estelar (centro). Cada una mejora mucho a la anterior.
Economy.WEAPONS = {
	{ id = "scrap", name = "Pistola de Chatarra", price = 0, damage = 1, cooldown = 0.32, range = 34, color = Color3.fromRGB(150, 110, 80), desc = "Un tubo oxidado con cinta. Algo es algo." },
	{ id = "lunar", name = "Pistola Lunar", price = 2500, damage = 3, cooldown = 0.3, range = 40, color = Color3.fromRGB(120, 220, 255), desc = "Ligera y fiable." },
	{ id = "nebula", name = "Blaster Nebular", price = 30000, damage = 8, cooldown = 0.28, range = 46, color = Color3.fromRGB(200, 110, 255), desc = "Dispara energía de nebulosa." },
	{ id = "comet", name = "Rifle Cometa", price = 300000, damage = 22, cooldown = 0.26, range = 52, color = Color3.fromRGB(255, 150, 60), desc = "Largo alcance y mucha fuerza." },
	{ id = "nova", name = "Cañón Supernova", price = 3000000, damage = 60, cooldown = 0.24, range = 58, color = Color3.fromRGB(255, 220, 90), desc = "Revienta meteoritos raros." },
	{ id = "galaxy", name = "Destructor Galáctico", price = 30000000, damage = 160, cooldown = 0.22, range = 64, color = Color3.fromRGB(150, 90, 255), desc = "El arma definitiva del espacio." },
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
	{ radius = 48, slots = 10, cost = 1500 },
	{ radius = 58, slots = 15, cost = 9000 },
	{ radius = 70, slots = 21, cost = 50000 },
	{ radius = 84, slots = 28, cost = 250000 },
	{ radius = 100, slots = 36, cost = 1200000 },
}
Economy.LAND_RADIUS = 110 -- radio máximo posible del corral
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
Economy.TUTORIAL = {
	{ text = "Sal de la base y rompe un meteorito con tu arma", coins = 150 },
	{ text = "Ve a tu corral y pon el huevo en una incubadora", coins = 250 },
	{ text = "Espera a que nazca tu primera mascota", coins = 400, egg = "Rare" },
	{ text = "Compra una mejora en el botón Mejoras", coins = 800 },
	{ text = "Compra la Pistola Lunar en la Armería Estelar (centro)", coins = 3000 },
	{ text = "Agranda tu corral (Mascotas → Agrandar corral)", coins = 10000, egg = "Epic" },
}
Economy.MAX_ITEMS = 200 -- tope de seguridad del inventario total

-- Huevos: segundos de incubación, por nivel de rareza
-- más espera: las rarezas altas tardan varios minutos (se ve la cuenta regresiva en la incubadora)
Economy.INCUBATE = { 20, 35, 60, 90, 150, 240, 360, 480, 600 }
-- duración aproximada de la animación de nacimiento
Economy.HATCH_SHOW = { 4, 4.5, 5, 6, 7, 8.5, 10, 11.5, 14 }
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

-- Oleadas: cada 5 minutos un resumen
Economy.WAVE_SECONDS = 300

-- Metas por especies distintas descubiertas
Economy.MILESTONES = {
	{ species = 2, slots = 1, coins = 200, title = "Primer par" },
	{ species = 4, slots = 1, coins = 1500, title = "Coleccionista" },
	{ species = 6, slots = 2, coins = 15000, title = "Cazador estelar" },
	{ species = 8, slots = 2, coins = 150000, title = "Leyenda cósmica" },
	{ species = 9, slots = 3, coins = 1000000, title = "Dueño de la singularidad" },
}

-- Meteorito gigante (evento de servidor), en segundos
Economy.GIANT_EVERY = 600
Economy.GIANT_FIRST = 150
Economy.GIANT_WARNING = 60
Economy.GIANT_LUCK = 4
Economy.GIANT_MIN_TIER = 4
Economy.GIANT_REWARD_SECONDS = 90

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
