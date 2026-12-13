# Starfall Zoo

Juego de Roblox (place id 132792031154803, lugar "zoológico", Team Create), estilo cúbico tipo Roblox. En la
Luna caen meteoritos en la **zona salvaje** (fuera de los corrales y de la base central), cerca de cada jugador,
con su suerte, y solo él puede romperlos. Al romperlos con el arma sale un **huevo** que va a la **mochila**
(capacidad mejorable). En su **corral** el jugador lo pone en una **incubadora**; nace una criatura cúbica con una
animación propia y luego **camina libre** por el corral produciendo monedas. Con las monedas se compran mejoras,
se agranda el corral y, en la base central, se compran **armas** (Armería Estelar, en orden: Chatarra → Lunar →
Nebular → Cometa → Supernova → Galáctico) y **huevos** (Tienda de Huevos, se renueva cada 5 min).

Todo el código está en Luau. El servidor es la única autoridad: los clientes solo piden acciones por remotes y el
servidor las valida.

## Estructura

```
src/
  ReplicatedStorage/Shared/
    Rarities.luau        9 rarezas (Common → Singular): pesos, colores, criatura, roll(rng, suerte, minTier), odds(suerte)
    Economy.luau         Configuración compartida: monedas/s por rareza, mutaciones, mejoras, cúpula, terreno,
                         incubación, mercado, regalos, metas, meteorito gigante, format()
    Config.luau          Ajustes de meteoritos: tamaños, caída, cráteres, tormentas, tiempos
  ServerScriptService/
    EconomyBoot.server.luau   Arranca EconomyService
    MeteorService.server.luau Meteoritos: aparición privada por jugador según su suerte, caída, cráter, disparo
                              (solo el dueño rompe los suyos), huevo que vuela al jugador, meteorito gigante, tormentas,
                              reparación de cráteres desde una copia limpia del terreno, red de seguridad anti-caída
  ServerStorage/
    Modules/EconomyService.luau  Perfiles (DataStore con candado de sesión), inventario (huevos y mascotas como Tools
                                 en la mochila), incubación y nacimiento, mejoras, cúpula, mercado rotativo, regalos,
                                 oleadas, metas, ganancias offline, acciones del cliente
    Modules/Zoo.luau             Corrales: césped, valla, cúpula de cristal con estructura (Zoo.buildDome, también
                                 usada para la base central), plataforma de incubadoras, decoración por nivel,
                                 mascotas sueltas, bandas que se ajustan al corral; isWild() = zona de meteoritos
    Weapons/<id>                 Las 6 armas (Tools de bloques); EconomyService.syncWeapon cambia la del jugador
    DevTools/RigBuilder.luau     Herramienta de desarrollo para armar los rigs por piezas de las criaturas
  StarterPack/Rompeestrellas/    Tool del arma (ToolClient: apuntar y disparar)
  StarterPlayer/StarterPlayerScripts/
    HudClient.client.luau        Interfaz: monedas, oleada, suerte, barra de metas, aviso del gigante, menú lateral,
                                 paneles Mascotas / Mejoras / Regalos / Mercado, avisos y ventanas
    InventoryClient.client.luau  Poner/quitar huevos y mascotas en los pedestales (ProximityPrompt y clic), abrir mercado
    ZooClient.client.luau        Mascotas que caminan libres por el corral, huevos con cuenta regresiva, holograma
    UiStyle.client.luau          Interfaz más pequeña según la pantalla, menú izquierdo ordenado y de colores
    TutorialClient.client.luau   Tutorial de 6 pasos: tarjeta, línea guía al objetivo y botón que parpadea
    SkyFollow.client.luau        El cielo (workspace.Space: nebulosas en SurfaceGui y planetas) sigue a la cámara
    GameClient.client.luau       Efectos de meteoritos, disparo, revelación, anuncios, panel de probabilidades
    FirstPerson.client.luau      Primera persona: arma en pantalla (viewmodel) y mira
    PetFx/init.client.luau       Nacimiento de criaturas, Índice animado
    PetFx/PetChoreo.luau         Coreografías únicas por criatura (motor por piezas)
docs/  Documento de diseño original
default.project.json   Mapa para Rojo
```

## Flujo principal

1. `MeteorService` hace caer meteoritos cerca del jugador cuando está en la zona salvaje (`Zoo.isWild`). La rareza
   sale de `Rarities.roll` con su suerte; la vida es `Economy.meteorHP(tier)` (común = 7 golpes con la Chatarra).
2. El jugador dispara (`Remotes.Shoot`); el servidor valida distancia, ritmo, dueño (`OwnerId`) y resta vida.
3. Al romperse: `eggToPlayer` anima el huevo hasta el jugador y llama `EconomyService.giveEgg` (decide la mutación,
   oculta hasta nacer). El cráter se repara a los 8 s con `pristineVoxels`.
4. El huevo es una Tool en la mochila (`syncTools`, capacidad `Economy.bagSize`). En el corral, `InventoryClient`
   manda `slotSet` (incubadora, campo `inc`) y `EconomyService` le pone `hatchAt`. Las mascotas usan `slot` (corral).
5. En `tick()` (cada 1 s) los huevos con `hatchAt` vencido llaman `hatchEgg`: `HatchFx` a todos los clientes
   (PetFx/PetChoreo en el pedestal) y, al terminar la animación, la mascota produce monedas.

## Tutorial

`Economy.TUTORIAL` define 6 pasos con premio (monedas y huevos). El perfil guarda `tut`; `EconomyService.tutorialStep`
avanza cuando ocurre cada acción (romper meteorito, incubar, nacer, mejorar, comprar arma, agrandar corral).

## Remotes (`ReplicatedStorage.Remotes`)

| Remote | Dirección | Uso |
|---|---|---|
| Action | cliente → servidor | `{a = ...}`: place, store, slotSet, sell, sellStored, autoPlace, upgrade, dome, buy, buyWeapon, gift, tp, noop (8/s máx.) |
| State | servidor → cliente | Estado completo del jugador (inventario, mejoras, cúpula, mercado, regalos...) |
| Notify | servidor → cliente | Avisos: egg, incubating, hatched, bought, market, milestone, gift, dome, upgraded, sold, wave, offline, giantReward, error |
| Shoot / ShotFx | ambos | Disparo validado en servidor y efecto para todos |
| HatchFx | servidor → todos | Animación de nacimiento en una posición |
| Announce | servidor → todos | Anuncios globales (capturas raras, gigante, tormentas) |
| CaptureResult | servidor → dueño | Texto de revelación del huevo |
| DevSpawn | cliente → servidor | Solo desarrolladores: forzar un meteorito |

## Datos del jugador (DataStore `StarfallZoo_v1`, clave `p_<UserId>`)

`coins, total, pets[{id, r, m, slot?, inc?, egg?, hatchAt?, left?}], index, captures, up{power, damage, reload, luck,
speed, bag}, slots (extra por metas), dome (nivel del corral), weapons, weapon, last, day, play, gifts, milestones, luckUntil`.
Candado de sesión con UpdateAsync, autoguardado cada 120 s y BindToClose.

## Mundo (no está en el código, se construyó en Studio)

- `workspace.Hub`: base central con cúpula de cristal, plaza, `Armory` (prompt `ArmoryPrompt`), `EggShop`
  (prompt `MarketPrompt`) y `Belts` (8 bandas ida/vuelta hacia cada corral, con arcos `ArchN`).
- `workspace.Zoos`: lo genera `Zoo.build()` al iniciar (8 corrales a 320 studs del centro).
- `workspace.Space`: planetas del cielo. `ReplicatedStorage.Assets.PetRigs`: las 9 criaturas cúbicas
  (respaldo del estilo anterior en `ServerStorage.DevTools.Respaldo_Pokemon_2026-12-13`).
- `ReplicatedStorage.Assets`: rigs de criaturas (`PetRigs`), meteoritos y huevo.

## Herramientas de prueba (solo Studio)

`ServerStorage.DebugEconomy:Invoke(cmd, player, arg)` con cmd = egg, pet, hatchAll, restock, coins, play, wave,
offline, get. También `DebugSpawnMeteor:Fire(rareza, pos)` y `DebugGiant:Fire()`.
