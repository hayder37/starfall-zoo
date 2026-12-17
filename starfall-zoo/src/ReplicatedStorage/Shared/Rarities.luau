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
export type PetInfo = { key: string, creature: string, species: string, desc: string }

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
} :: { [string]: { PetInfo } }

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
	return list
end
function Rarities.pet(rarityId: string, key: string?): PetInfo
	local list = Rarities.speciesList(rarityId)
	for _, e in list do
		if e.key == key then return e end
	end
	return list[1] or { key = rarityId, creature = rarityId, species = "", desc = "" }
end
function Rarities.rollSpecies(rng: Random, rarityId: string): string
	local list = Rarities.speciesList(rarityId)
	if #list == 0 then return rarityId end
	return list[rng:NextInteger(1, #list)].key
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
