--!strict
-- Tabla de rarezas de un meteorito normal (valores iniciales, ajustar con pruebas).
-- Los pesos se normalizan solos, así que suman 100 aunque se cambien.

export type Rarity = {
	id: string,
	name: string,
	weight: number, -- porcentaje
	color: Color3,
	tier: number,
	creature: string, -- nombre de la mascota
	species: string, -- qué animal es
	desc: string, -- texto del Índice
	choreo: string?, -- coreografía de nacimiento que usa (si no tiene propia)
}
export type PetInfo = { key: string, creature: string, species: string, desc: string, chance: number?, mult: number? }

local Rarities = {}

Rarities.list = {
	{ id = "Common", name = "Común", weight = 55.8889, color = Color3.fromRGB(160, 165, 185), tier = 1,
		creature = "Lunito", species = "Conejo lunar", desc = "Salta entre cráteres y guarda polvo de luna en las orejas." },
	{ id = "Uncommon", name = "Poco común", weight = 25, color = Color3.fromRGB(70, 220, 120), tier = 2,
		creature = "Crateruga", species = "Tortuga de cráter", desc = "Su caparazón es un pedazo de luna. Tarda siglos en llegar a cualquier lado." },
	{ id = "Rare", name = "Rara", weight = 12, color = Color3.fromRGB(80, 160, 255), tier = 3,
		creature = "Zorrocometa", species = "Zorro cometa", desc = "Corre tan rápido que su cola deja una estela de polvo de estrellas." },
	{ id = "Epic", name = "Épica", weight = 6, color = Color3.fromRGB(170, 130, 255), tier = 4,
		creature = "Nebulobo", species = "Lobo de nebulosa", desc = "Su pelaje es una nebulosa entera. Aúlla a planetas que nadie ha visto." },
	{ id = "Legendary", name = "Legendaria", weight = 1, color = Color3.fromRGB(255, 190, 40), tier = 5,
		creature = "Solarex", species = "León solar", desc = "Su melena arde como una llamarada solar. Dicen que nació dentro de una estrella." },
	{ id = "Mythic", name = "Mítica", weight = 0.1, color = Color3.fromRGB(255, 100, 130), tier = 6,
		creature = "Auroragón", species = "Dragón de aurora", desc = "Pinta auroras en el cielo cuando bate las alas." },
	{ id = "Celestial", name = "Celestial", weight = 0.01, color = Color3.fromRGB(40, 210, 240), tier = 7,
		creature = "Ballenastral", species = "Ballena celestial", desc = "Nada entre constelaciones. Las estrellas de su piel forman mapas del universo." },
	{ id = "Cosmic", name = "Cósmica", weight = 0.001, color = Color3.fromRGB(255, 120, 220), tier = 8,
		creature = "Galaxifénix", species = "Fénix galáctico", desc = "Cada pluma es una galaxia. Renace cada vez que una estrella explota." },
	{ id = "Singular", name = "Singular", weight = 0.0001, color = Color3.fromRGB(255, 255, 255), tier = 9,
		creature = "Singularis", species = "Gato agujero negro", desc = "Nadie sabe qué hay dentro de él. Ni siquiera la luz se le escapa." },
	{ id = "Divine", name = "Divina", weight = 0.00002, color = Color3.fromRGB(255, 236, 150), tier = 10,
		creature = "Serafín", species = "León alado divino", desc = "Lleva un halo de oro. Donde aterriza, el polvo lunar se vuelve luz.", choreo = "Mythic" },
	{ id = "Primordial", name = "Primordial", weight = 0.000004, color = Color3.fromRGB(190, 110, 255), tier = 11,
		creature = "Titanébula", species = "Oso titán de nebulosa", desc = "Nació antes que las estrellas. Su pelaje es la nebulosa donde nacen.", choreo = "Legendary" },
} :: { Rarity }

-- Más de una mascota por rareza: el huevo de una rareza puede dar cualquiera de sus especies.
-- Cada especie nueva usa el mismo tipo de cuerpo que la original (mismas animaciones).
Rarities.extra = {
	Common = { { key = "Common_2", creature = "Hamstelar", species = "Hámster estelar", desc = "Guarda polvo de estrellas en los cachetes para el viaje." } },
	Uncommon = { { key = "Uncommon_2", creature = "Ajolunar", species = "Ajolote lunar", desc = "Siempre sonríe. Nada en los charcos de polvo lunar." } },
	Rare = { { key = "Rare_2", creature = "Mapacometa", species = "Mapache cometa", desc = "Roba trocitos de meteorito y los esconde en su cola brillante." } },
	Epic = { { key = "Epic_2", creature = "Tigrebulosa", species = "Tigre nebular", desc = "Sus rayas son nubes de gas que brillan en la oscuridad." } },
	Legendary = { { key = "Legendary_2", creature = "Cristaciervo", species = "Ciervo de cristal", desc = "Sus astas de cristal dorado atrapan la luz de mil soles." } },
	Mythic = { { key = "Mythic_2", creature = "Grifostral", species = "Grifo galáctico", desc = "Mitad águila, mitad león. Vuela de galaxia en galaxia." } },
	Celestial = { { key = "Celestial_2", creature = "Mantastral", species = "Mantarraya celestial", desc = "Planea entre las estrellas como si fueran olas." } },
	Cosmic = { { key = "Cosmic_2", creature = "Buhónix", species = "Búho cósmico", desc = "Ve todo el universo con sus ojos de galaxia." } },
	Singular = { { key = "Singular_2", creature = "Zorruántico", species = "Zorro cuántico", desc = "Está en dos lugares a la vez. Nadie sabe cuál es el real." } },
	Divine = {},
	Primordial = {},
} :: { [string]: { PetInfo } }

-- Tercera especie (la más rara y valiosa de cada huevo) y segunda de las rarezas nuevas
local MORE: { [string]: PetInfo } = {
	Common = { key = "Common_3", creature = "Ardiluna", species = "Ardilla lunar", desc = "Esconde estrellas fugaces en su cola esponjosa para el invierno." },
	Uncommon = { key = "Uncommon_3", creature = "Capilunar", species = "Capibara lunar", desc = "Nada tranquila por los cráteres. Todos quieren ser su amigo." },
	Rare = { key = "Rare_3", creature = "Pandacometa", species = "Panda rojo cometa", desc = "Su cola de fuego deja chispas naranjas cuando corre." },
	Epic = { key = "Epic_3", creature = "Eclipantera", species = "Pantera de eclipse", desc = "Solo aparece cuando la Tierra tapa el Sol. Sus ojos brillan en la sombra." },
	Legendary = { key = "Legendary_3", creature = "Solicornio", species = "Unicornio solar", desc = "Su cuerno es un rayo de sol. Galopa sobre la luz." },
	Mythic = { key = "Mythic_3", creature = "Murcilunar", species = "Murciélago lunar", desc = "Duerme de cabeza en los anillos de Saturno." },
	Celestial = { key = "Celestial_3", creature = "Koistelar", species = "Koi estelar", desc = "Nada contra la corriente del tiempo. Trae buena suerte." },
	Cosmic = { key = "Cosmic_3", creature = "Pavostral", species = "Pavo real galáctico", desc = "Cuando abre la cola se ve un cielo lleno de galaxias." },
	Singular = { key = "Singular_3", creature = "Antierizo", species = "Erizo de antimateria", desc = "Sus púas son de antimateria. Mejor no lo abraces." },
	Divine = { key = "Divine_2", creature = "Cisnelux", species = "Cisne celestial", desc = "Sus alas de luz dibujan constelaciones nuevas." },
	Primordial = { key = "Primordial_2", creature = "Mamutbula", species = "Mamut de nebulosa", desc = "Lleva un universo entero en sus colmillos." },
}
for id, info in MORE do
	table.insert(Rarities.extra[id], info)
end

-- Especies de evento (solo salen del huevo de evento; no están en los huevos normales)
Rarities.eventSpecies = {
	{ key = "Xmas_1", r = "Rare", creature = "Pinguinieve", species = "Pingüino de nieve lunar", desc = "Se desliza por los cráteres helados con su bufanda roja.", mult = 2.5, event = true },
	{ key = "Xmas_2", r = "Epic", creature = "Renostrella", species = "Reno estelar", desc = "Su nariz brilla como una estrella y guía a los cometas perdidos.", mult = 2.5, event = true },
	{ key = "Xmas_3", r = "Legendary", creature = "Osonevado", species = "Oso de nieve lunar", desc = "Nunca se quita su gorrito rojo, ni siquiera para dormir en la nieve de la Luna.", mult = 3, event = true },
} :: { any }

-- Dentro de cada huevo: la especie de la izquierda es la más común y la de la derecha la más rara
-- y valiosa (produce más monedas). chance = probabilidad dentro de su huevo; mult = producción.
local SPLIT = {
	[1] = { { 1, 1 } },
	[2] = { { 0.7, 1 }, { 0.3, 2 } },
	[3] = { { 0.6, 1 }, { 0.3, 1.6 }, { 0.1, 3 } },
	[4] = { { 0.5, 1 }, { 0.3, 1.5 }, { 0.15, 2.2 }, { 0.05, 4 } },
}

Rarities.byId = {} :: { [string]: Rarity }
for _, r in Rarities.list do
	Rarities.byId[r.id] = r
end

-- Especies de una rareza (la original primero)
function Rarities.speciesList(rarityId: string): { PetInfo }
	local r = Rarities.byId[rarityId]
	if not r then return {} end
	local list: { PetInfo } = { { key = r.id, creature = r.creature, species = r.species, desc = r.desc } }
	for _, e in Rarities.extra[rarityId] or {} do
		table.insert(list, e)
	end
	local split = SPLIT[#list] or SPLIT[4]
	for i, e in list do
		local s = split[i] or { 0, 1 }
		e.chance = s[1]
		e.mult = s[2]
	end
	return list
end

-- Datos de una especie por su clave ("Rare_2") en cualquier rareza
local byKey: { [string]: PetInfo }? = nil
function Rarities.species(key: string?): PetInfo?
	if not key then return nil end
	if not byKey then
		local t = {}
		for _, r in Rarities.list do
			for _, e in Rarities.speciesList(r.id) do
				t[e.key] = e
			end
		end
		for _, e in Rarities.eventSpecies do
			t[e.key] = e
		end
		byKey = t
	end
	return (byKey :: any)[key]
end

-- Multiplicador de producción de una especie (1 si no se conoce)
function Rarities.speciesMult(key: string?): number
	local e = Rarities.species(key)
	return if e and e.mult then e.mult else 1
end
function Rarities.pet(rarityId: string, key: string?): PetInfo
	local list = Rarities.speciesList(rarityId)
	for _, e in list do
		if e.key == key then return e end
	end
	for _, e in Rarities.eventSpecies do
		if e.key == key then return e end
	end
	return list[1] or { key = rarityId, creature = rarityId, species = "", desc = "" }
end
function Rarities.rollSpecies(rng: Random, rarityId: string): string
	local list = Rarities.speciesList(rarityId)
	if #list == 0 then return rarityId end
	local pick = rng:NextNumber()
	for _, e in list do
		pick -= e.chance or 0
		if pick <= 0 then
			return e.key
		end
	end
	return list[1].key
end

-- luck: multiplica el peso de las rarezas Rara (tier 3) y superiores; minTier: descarta las menores
function Rarities.roll(rng: Random, luck: number?, minTier: number?): Rarity
	local mult = luck or 1
	local floor = minTier or 1
	local total = 0
	for _, r in Rarities.list do
		if r.tier >= floor then
			total += r.weight * (if r.tier >= 3 then mult else 1)
		end
	end
	local pick = rng:NextNumber() * total
	for _, r in Rarities.list do
		if r.tier >= floor then
			pick -= r.weight * (if r.tier >= 3 then mult else 1)
			if pick <= 0 then
				return r
			end
		end
	end
	return Rarities.list[1]
end

-- Probabilidad exacta (0..1) de cada rareza con una suerte dada; la interfaz la muestra en vivo
function Rarities.odds(luck: number?): { [string]: number }
	local mult = luck or 1
	local total = 0
	for _, r in Rarities.list do
		total += r.weight * (if r.tier >= 3 then mult else 1)
	end
	local out = {}
	for _, r in Rarities.list do
		out[r.id] = r.weight * (if r.tier >= 3 then mult else 1) / total
	end
	return out
end

-- Convierte lo que escribe el jugador ("legendaria", "Épica", "poco común"...) en una rareza
local aliases = {
	comun = "Common", ["común"] = "Common", common = "Common",
	poco = "Uncommon", pococomun = "Uncommon", ["pococomún"] = "Uncommon", uncommon = "Uncommon",
	rara = "Rare", raro = "Rare", rare = "Rare",
	epica = "Epic", ["épica"] = "Epic", epico = "Epic", ["épico"] = "Epic", epic = "Epic",
	legendaria = "Legendary", legendario = "Legendary", legendary = "Legendary",
	mitica = "Mythic", ["mítica"] = "Mythic", mitico = "Mythic", ["mítico"] = "Mythic", mythic = "Mythic",
	celestial = "Celestial",
	cosmica = "Cosmic", ["cósmica"] = "Cosmic", cosmico = "Cosmic", ["cósmico"] = "Cosmic", cosmic = "Cosmic",
	singular = "Singular",
	divina = "Divine", divino = "Divine", divine = "Divine",
	primordial = "Primordial",
}
function Rarities.fromText(text: string): Rarity?
	local key = string.lower((text:gsub("%s+", "")))
	key = key:gsub("Ú", "ú"):gsub("É", "é"):gsub("Í", "í"):gsub("Ó", "ó")
	local id = aliases[key]
	return if id then Rarities.byId[id] else nil
end

return Rarities
