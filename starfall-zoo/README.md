# Starfall Zoo

Juego de Roblox (place id 132792031154803, lugar "zoológico", Team Create). En la Luna caen meteoritos
en el terreno privado de cada jugador; al romperlos con el arma **Rompeestrellas** sale un **huevo** que va a la
mochila. El huevo se incuba en un pedestal de la **cúpula** del jugador, nace una criatura con una animación propia
de su rareza y produce monedas por segundo. Con las monedas se compran mejoras, se agranda la cúpula y se compra o
vende en el **Mercado Estelar** de la base central.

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
    Modules/Zoo.luau             Terrenos privados: cúpula por niveles con decoración, valla de energía del borde,
                                 pedestales, huevos incubando y mascotas colocadas, punto de aparición
    DevTools/RigBuilder.luau     Herramienta de desarrollo para armar los rigs por piezas de las criaturas
  StarterPack/Rompeestrellas/    Tool del arma (ToolClient: apuntar y disparar)
  StarterPlayer/StarterPlayerScripts/
    HudClient.client.luau        Interfaz: monedas, oleada, suerte, barra de metas, aviso del gigante, menú lateral,
                                 paneles Mascotas / Mejoras / Regalos / Mercado, avisos y ventanas
    InventoryClient.client.luau  Poner/quitar huevos y mascotas en los pedestales (ProximityPrompt y clic), abrir mercado
    ZooClient.client.luau        Animación local de mascotas y huevos (cuenta regresiva) y holograma del mercado
    GameClient.client.luau       Efectos de meteoritos, disparo, revelación, anuncios, panel de probabilidades
    FirstPerson.client.luau      Primera persona: arma en pantalla (viewmodel) y mira
    PetFx/init.client.luau       Nacimiento de criaturas, Índice animado
    PetFx/PetChoreo.luau         Coreografías únicas por criatura (motor por piezas)
docs/  Documento de diseño original
default.project.json   Mapa para Rojo
```

## Flujo principal

1. `MeteorService` hace caer meteoritos solo en el terreno del jugador que está en él (máximo según cúpula y mejora
   Terreno). La rareza sale de `Rarities.roll` con la suerte del jugador (`EconomyService.luck`).
2. El jugador dispara (`Remotes.Shoot`); el servidor valida distancia, ritmo, dueño (`OwnerId`) y resta vida.
3. Al romperse: `eggToPlayer` anima el huevo hasta el jugador y llama `EconomyService.giveEgg` (decide la mutación,
   oculta hasta nacer). El cráter se repara a los 8 s con `pristineVoxels`.
4. El huevo es una Tool en la mochila (`syncTools`). En la cúpula, `InventoryClient` manda `slotSet` y
   `EconomyService` lo pone en el pedestal con `hatchAt`.
5. En `tick()` (cada 1 s) los huevos con `hatchAt` vencido llaman `hatchEgg`: `HatchFx` a todos los clientes
   (PetFx/PetChoreo en el pedestal) y, al terminar la animación, la mascota produce monedas.

## Remotes (`ReplicatedStorage.Remotes`)

| Remote | Dirección | Uso |
|---|---|---|
| Action | cliente → servidor | `{a = ...}`: place, store, slotSet, sell, sellStored, autoPlace, upgrade, dome, buy, gift, tp, noop (8/s máx.) |
| State | servidor → cliente | Estado completo del jugador (inventario, mejoras, cúpula, mercado, regalos...) |
| Notify | servidor → cliente | Avisos: egg, incubating, hatched, bought, market, milestone, gift, dome, upgraded, sold, wave, offline, giantReward, error |
| Shoot / ShotFx | ambos | Disparo validado en servidor y efecto para todos |
| HatchFx | servidor → todos | Animación de nacimiento en una posición |
| Announce | servidor → todos | Anuncios globales (capturas raras, gigante, tormentas) |
| CaptureResult | servidor → dueño | Texto de revelación del huevo |
| DevSpawn | cliente → servidor | Solo desarrolladores: forzar un meteorito |

## Datos del jugador (DataStore `StarfallZoo_v1`, clave `p_<UserId>`)

`coins, total, pets[{id, r, m, slot?, egg?, hatchAt?, left?}], index, captures, up{power, damage, reload, luck,
speed, land}, slots (extra por metas), dome, last, day, play, gifts, milestones, luckUntil`.
Candado de sesión con UpdateAsync, autoguardado cada 120 s y BindToClose.

## Mundo (no está en el código, se construyó en Studio)

- `workspace.Hub`: base central con cúpula de cristal, plaza, decoración, `Market` (ProximityPrompt `MarketPrompt`)
  y `Belts` (8 bandas ida/vuelta hacia cada terreno, con arcos `ArchN`).
- `workspace.Zoos`: lo genera `Zoo.build()` al iniciar (8 terrenos a 450 studs del centro).
- `ReplicatedStorage.Assets`: rigs de criaturas (`PetRigs`), meteoritos y huevo.

## Herramientas de prueba (solo Studio)

`ServerStorage.DebugEconomy:Invoke(cmd, player, arg)` con cmd = egg, pet, hatchAll, restock, coins, play, wave,
offline, get. También `DebugSpawnMeteor:Fire(rareza, pos)` y `DebugGiant:Fire()`.
