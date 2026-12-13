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
}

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
} :: { Rarity }

Rarities.byId = {} :: { [string]: Rarity }
for _, r in Rarities.list do
	Rarities.byId[r.id] = r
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
}
function Rarities.fromText(text: string): Rarity?
	local key = string.lower((text:gsub("%s+", "")))
	key = key:gsub("Ú", "ú"):gsub("É", "é"):gsub("Í", "í"):gsub("Ó", "ó")
	local id = aliases[key]
	return if id then Rarities.byId[id] else nil
end

return Rarities
