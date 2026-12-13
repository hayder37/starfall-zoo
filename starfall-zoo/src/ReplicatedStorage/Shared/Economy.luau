--!strict
-- Números de la economía de Starfall Zoo. Compartido: el servidor decide, el cliente solo muestra.
local Economy = {}

-- Monedas por segundo de cada criatura según su rareza (tier 1..9)
Economy.CPS = { 1, 3, 8, 22, 70, 250, 800, 3000, 12000 }

-- Mutaciones: tirada independiente al capturar (una por criatura)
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

-- Mejoras del Rompeestrellas
Economy.UPGRADES = {
	{ id = "power", name = "Alcance", desc = "Dispara más lejos", max = 10, base = 40, growth = 1.75 },
	{ id = "damage", name = "Potencia", desc = "Rompe los meteoritos más rápido", max = 10, base = 60, growth = 1.8 },
	{ id = "reload", name = "Recarga", desc = "Dispara más seguido", max = 10, base = 50, growth = 1.7 },
	{ id = "luck", name = "Suerte", desc = "Tus meteoritos salen más raros", max = 10, base = 150, growth = 2.1 },
	{ id = "speed", name = "Velocidad", desc = "Caminas más rápido", max = 10, base = 80, growth = 1.85 },
	{ id = "land", name = "Terreno", desc = "Más espacio y más meteoritos a la vez", max = 6, base = 600, growth = 3.2 },
}
Economy.UPGRADE_BY_ID = {}
for _, u in Economy.UPGRADES do
	Economy.UPGRADE_BY_ID[u.id] = u
end
function Economy.upgradeCost(id: string, level: number): number
	local u = Economy.UPGRADE_BY_ID[id]
	return math.floor(u.base * u.growth ^ level)
end
function Economy.range(level: number): number
	return 40 + 6 * level
end
function Economy.damage(level: number): number
	return 1 + 0.35 * level
end
function Economy.cooldown(level: number): number
	return 0.18 * 0.92 ^ level
end
function Economy.walkSpeed(level: number): number
	return 16 + 2.4 * level
end
-- multiplica el peso de las rarezas Rara y superiores en TUS meteoritos
function Economy.luck(level: number): number
	return 1 + 0.3 * level
end

-- Cúpula del zoológico: cada nivel la agranda y da más espacios para mascotas
Economy.DOME = {
	{ radius = 26, slots = 8 },
	{ radius = 32, slots = 12, cost = 1500 },
	{ radius = 38, slots = 17, cost = 12000 },
	{ radius = 44, slots = 23, cost = 90000 },
	{ radius = 50, slots = 30, cost = 600000 },
	{ radius = 56, slots = 38, cost = 4000000 },
}
Economy.LAND_RADIUS = 166 -- radio máximo posible del terreno (para saber si estás en él)
-- borde del campo de meteoritos: crece con la cúpula y con la mejora de Terreno
function Economy.fieldRadius(dome: number, land: number): number
	local d = Economy.DOME[math.clamp(dome, 1, #Economy.DOME)]
	return d.radius + 50 + 10 * land
end
Economy.MAX_PETS = 80 -- inventario (colocadas + guardadas)
function Economy.slotsFor(dome: number, bonus: number): number
	local d = Economy.DOME[math.clamp(dome, 1, #Economy.DOME)]
	return d.slots + bonus
end
-- meteoritos propios a la vez en tu terreno
function Economy.maxMeteors(dome: number, land: number?): number
	return 3 + math.floor((dome - 1) / 2) + (land or 0)
end

-- Huevos: segundos de incubación en un espacio de la cúpula, por nivel de rareza
Economy.INCUBATE = { 8, 12, 18, 25, 35, 45, 60, 75, 90 }
-- duración aproximada de la animación de nacimiento (para mostrar la mascota al terminar)
Economy.HATCH_SHOW = { 4, 4.5, 5, 6, 7, 8.5, 10, 11.5, 14 }
Economy.EGG_SELL = 0.5 -- un huevo vale la mitad que la mascota

-- Mercado de la base central
Economy.MARKET_EVERY = 300 -- se renueva cada 5 minutos
Economy.MARKET_SIZE = 6
Economy.MARKET_LUCK = 6
function Economy.eggPrice(tier: number): number
	return math.floor(Economy.CPS[tier] * 90 + 50)
end
function Economy.petPrice(tier: number, m: string?): number
	return math.floor(Economy.petCps(tier, m) * 160 + 100)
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

-- Oleadas: cada 5 minutos un resumen (punto de parada natural)
Economy.WAVE_SECONDS = 300

-- Metas por especies distintas descubiertas
Economy.MILESTONES = {
	{ species = 2, slots = 1, coins = 200, title = "Primer par" },
	{ species = 4, slots = 1, coins = 1500, title = "Coleccionista" },
	{ species = 6, slots = 2, coins = 15000, title = "Cazador estelar" },
	{ species = 8, slots = 2, coins = 150000, title = "Leyenda cósmica" },
	{ species = 9, slots = 3, coins = 1000000, title = "Dueño de la singularidad" },
}

-- Meteorito gigante (evento de servidor)
Economy.GIANT_EVERY = 600 * 60
Economy.GIANT_FIRST = 150 * 60
Economy.GIANT_WARNING = 60
Economy.GIANT_LUCK = 4
Economy.GIANT_MIN_TIER = 4
Economy.GIANT_REWARD_SECONDS = 90 -- cada participante gana 90 s de su producción (+ base)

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
