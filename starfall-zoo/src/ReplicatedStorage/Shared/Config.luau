--!strict
-- Números de ajuste. Cambia aquí y prueba; no hace falta tocar el resto del código.
return {
	-- Rompeestrellas (arma)
	TOOL_RANGE = 40, -- studs desde el borde del meteorito
	FIRE_COOLDOWN = 0.18, -- segundos entre disparos
	BASE_HITS = 3, -- golpes para romper uno común...
	HITS_PER_TIER = 1, -- ...más esto por cada nivel de rareza

	-- Huevo
	INCUBATE_BASE = 3, -- segundos de incubación...
	INCUBATE_PER_TIER = 0.6, -- ...más esto por nivel de rareza

	-- Meteoritos
	METEOR_BASE_SIZE = 9, -- tamaño de uno común (studs)
	METEOR_SIZE_PER_TIER = 1.4, -- crece con la rareza
	CRATER_SCALE = 1.25, -- radio del cráter respecto al tamaño del meteorito
	CRATER_RESTORE_AFTER = 8, -- segundos hasta que el cráter se rellena

	-- Aparición
	SPAWN_INTERVAL = 1.5, -- segundos entre meteoritos con 1 jugador (baja con más jugadores)
	MAX_METEORS_BASE = 4,
	MAX_METEORS_PER_PLAYER = 2,
	NEAR_PLAYER_CHANCE = 0.7, -- probabilidad de que caiga cerca de un jugador
	NEAR_MIN = 30,
	NEAR_MAX = 70,
	ARENA_RADIUS = 160,
	SPAWN_HEIGHT = 450,
	SPAWN_SIDE_OFFSET = 320, -- entra en diagonal desde este desplazamiento
	FALL_TIME = 3.2, -- segundos de caída
	BIG_FALL_EXTRA = 3, -- las legendarias o más tardan esto de más, para que se vean venir
	METEOR_LIFETIME = 45, -- segundos en el suelo antes de apagarse

	-- Avisos y eventos
	ANNOUNCE_TIER = 5, -- desde Legendaria se avisa a todo el servidor
	STORM_EVERY = 240,
	STORM_DURATION = 45,
	STORM_RATE = 3,
}
