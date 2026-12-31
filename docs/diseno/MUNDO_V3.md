# Mundo v3: diseño del generador
© 2026 Byleem Codex. Para la etapa 4, previsto para las etapas 5 a 9. Lo marcado [medir] es objetivo sin comprobar.

## 1. Decisiones que mandan
1. v3 es una clase nueva, `WorldGen3 extends WorldGen` (`scripts/worldgen3.gd`), con los mismos formatos. El código de v1 y v2 no se toca.
2. Las capas son «planos» del mismo espacio: el subsuelo de (x,z) está en (x+desplazamiento, z+desplazamiento). Casillas, diffs, objetos, bloques y red no añaden parámetros.
3. (0,0) sigue siendo el inicio; lo que se mueve es el centro del disco (`wg.center`).
4. Lo grande se calcula en nodos cada 64 m y se interpola; lo fino, por casilla. Un punto suelto y un trozo completo dan lo mismo.
5. Los sitios (pueblos, reinos, ruinas, jefes) quedan fijados ya; las etapas 5 a 9 los llenan.

## 2. Tamaño y coordenadas
- Radio 250 000 m fijo en mundos v3 (un radio menor, solo para pruebas, recorta con montaña). `band` 5 000, `d0` 245 000 desde `center`.
- Casilla 1 m, chunk 16 m; norte −Z, este +X. `center` sale de la semilla, múltiplo de 64, unos 75 km al sur del inicio.
- Planos, con `S = 524288`: 0 superficie (0,0); 1 Subsuelo (S,0), 2 Cavernas (−S,0), 3 Profundo (0,S), 4 Corazón (0,−S); 5 Arrecife (S,S), 6 Algas y azul (−S,S), 7 Abismo (S,−S); 8 interiores (−S,−S). Regiones 11 a 18 en ese orden.
- El ruido recibe siempre coordenadas de superficie; la sal suma `plano × 1009`.
- Precisión (Vector2/3 son float32): la posición se acumula en float64; Vector2 solo para diferencias. Corregir `Movement.push_out`, `Animal._at`, `Enemy._measure` y el tope del borde en `Movement.step` (`wg.outside`).

## 3. Hemisferios
`lat = z − center.z` (negativa = norte). Central < 20 km: primavera permanente, sin heladas ni sucesos. Cálida 20–60: sabana y desierto. Templada 60–160. Fría > 160: taiga y nieve.
- `sky.season()` = calendario común; lo local usa `sky.season_at(x,z)` (norte = calendario, sur = +2, central = 0). v1/v2: igual que hoy. Temperatura mezclada entre 20 y 25 km.
- Verano del sur: `events_for(semilla, día + 2×season_days, …)`. Deshielo solo donde hubo invierno.
- Usan `season_at`: climate, hielo, estilo, audio, clock_widget, enemies, animals, cria, abejas, aves.
- Planos 1–4 y 8: sin estación ni clima; temperatura 12, 14, 18, 38 (interiores 14). Planos 5–7: la de costa, sin cielo.

## 4. Tierra, reinos y biomas
- **8 reinos** en anillo a 140 km del centro (22,5° + 45°k, ±5°, ±8 km); 4 al norte y 4 al sur. Radio 65 km, contorno con ruido (±9 km a 45 km; ±1,5 km a 7 km).
- 8 fronteras: las 2 del ecuador son estrechos (8–14 km); de las otras 6, entre 2 y 4 cordilleras (con paso, < 40 m) y el resto estrechos. Mar interior de 75 km con isla central de 12 km; archipiélagos en rejilla de 30 km (1 de 3, islas de 2–9 km). Tierra 45–50 %.
- **Costa** (`c` = metros a la costa, ±60 m de ruido): 0–60 playa; 0 a −40 mar 1; −40 a −250 mar 2 (Arrecife); −250 a −6 000 mar 3 (Algas); menos, mar 4 (Abismo). Ríos y lagos como v2.
- **Biomas** en parcelas de 24 km (centro ±35 %, frontera ±3 km), 10–40 km. Cupos por reino: 1 pantano, 1 montaña, 2 bosques, 1 pradera; desierto y sabana si toca franja cálida; taiga y nieve si toca la fría; el resto por latitud. Volcánico: 3 en el mundo, en reinos distintos, nunca el inicial.
- Regiones nuevas al final: `R_VOLCANIC 9` (clima seca), `R_TAIGA 10` (fría). Mezcla 50–200 m; relieve fundido en 600 m, máximo 1 nivel por casilla fuera de acantilados.
- **Inicio:** reino del norte a unos 129 km de latitud, frente al mar interior. Garantizado: pradera, bosque, laguna y pedregal < 150 m; campamento del viejo minero 90–140 m; sima 2×2 con sala, túnel y hierro 250–400 m; primera aldea 350–550; primera ruina 700–1 200; costa con profundidad 2 < 2 700 m. La comarca domina 3 km y funde hasta 4,5.
- **Recursos:** estaño solo bajo un reino vecino unido por cordillera; especias, seda y madera ligera, uno cada una en ambos hemisferios; sal, ámbar, mármol y añil en los otros cuatro (propuesta).

## 5. Minería por capas
- Roca maciza nivel 4; suelo 1–2; agua 0. Se dibuja recortada (choca 3 m, se pinta 1,25 m con techo negro). Subsuelo: túneles 3–5 m; Cavernas: salas 20–60 m con lagos; Profundo: grietas; Corazón: plataformas entre lava (`W_LAVA = 5`, pared).
- **Paredes sí, suelos nunca** (planos 1–4), con el pico mínimo de la capa. Casilla excavada a la altura del suelo vecino, sin contorno orgánico.
- `ore_at`: veta en celdas 8×8 de un solo mineral; porcentajes en `data/minerales.json` (los del plan). Sin estaño, su parte va a carbón y cobre. Volcánico, planos 3–4: ×1,5 vetas. Mineral único del mundo, solo en Corazón. No reaparecen.
- **Agujeros** (plano n → n+1, clave = casilla noroeste): sima 1×1/2×2/3×3 (cuerda, escalera o montacargas); boca de cueva 3×3 andando (0→1); pozo de taladro o carga 1×1, ensanchable. Simas naturales: 0→1 por celda de 600 m, 1→2 de 1 200, 2→3 de 2 400, 3→4 ninguna. Sala de 4 m en ambos extremos; pozo nuevo excava 5×5. No se perfora sobre agua, lava, rampas, sitios o a < 8 m de otro. Nadie cae sin querer (se baja con F). Si no hay suelo al llegar, se abre en espiral; en pausa, «Volver a mi cama» (deja saco).
- Viaje entre planos: precarga de 9 trozos a < 3 m, `srv_use_hole` validado por el anfitrión, fundido 0,4 s; montura y animales con lazo van juntos.

## 6. Sitios
`{id: Vector3i(tipo, celda x, celda z), kind, plane, pos, radius, rot, kingdom, tier, seed}`.

| Tipo (en orden de prioridad) | Rejilla | Radio | Etapa |
|---|---|---|---|
| Capital | 1 por reino | 160 | 7 |
| Ciudad | 3 por reino, 1 con puerto | 110 | 5, 7 |
| Pueblo | 18 km | 70 | 5 |
| Aldea | 6 km | 45 | 5 (campamento en la 4) |
| Campamento de facción | 4 km | 20 | 6, 7 |
| Ruina / subterránea / pecio | 1,5 / 1 / 2 km | 14 / 14 / 12 | 4 |
| Guarida de jefe | 8 fijas | 28 | 9 |
| Mástil de amarre | en capital, ciudad y puerto | — | 8 |

- Un sitio menor desaparece si pisa la reserva de uno mayor. Suelo aplanado, sin recursos ni agua, transición 12 m. Antes de su etapa se ve un claro con cimientos; no se puede construir dentro.
- Edificios de los sitios: base que no se guarda (`SiteStamps`, plantillas en `data/ruinas/`); `diffs` guarda solo cambios (quitado = `{}`). Se recuerda la versión de plantilla del sitio visitado.
- Jefes: bosque (inicial), montaña (reino del estaño), nieve, pantano, desierto, cueva (plano 3), mar profundo (plano 7), bosque del sur. Ninguno a < 8 km del inicio. Globos sobre el plano 0 (`far_sample` y amarres); sin islas flotantes.

## 7. Mar y buceo
Planos 5–7 en la misma posición; transitables según profundidad. Fondo = suelo seco para el motor; bucear se deduce del plano (`buceo.gd`). Subir: hasta 6 m de desvío si hay barco. Pecios y guaridas cerradas en el plano 8.

## 8. Compatibilidad
- Con `gen` 1 o 2 se carga `WorldGen` tal cual: un solo plano, sin sitios.
- Antes de tocar nada, huellas de la v2 (hoy solo hay de la v1).
- **Trampa:** los recursos v1 salen de listas del pack filtradas por bioma (`PackDB.sprites_of`): un árbol nuevo o un bioma `sabana` cambiaría mundos viejos. Congelar en `data/pools_v1.json`. Biomas de dibujo nuevos, al final del manifiesto.
- `World.new_gen` (3 al terminar la etapa). El menú deja de ofrecer tres tamaños para mundos nuevos; los guardados conservan su radio.

## 9. Guardado, versión 7
`diffs[cc].exc` (bit por casilla excavada), `diffs[cc].hole[casilla] = {s, by, eq, items}`, `boats`, `animals[].tack`, `maps[nombre] = {blk, marks}`, `quests[nombre]`, `sites`. La migración solo añade claves vacías. Mapa en celdas de 250 m (~500 KB por jugador con todo descubierto).

## 10. Rendimiento, 4 jugadores [medir]
`gen_chunk` v3 no más lento que v2; preparar semilla < 300 ms; copia para hilo < 2 ms; cambio de plano < 0,5 s; rehacer trozo < 150 ms en hilo; consultas del anfitrión < 1 ms; generador < 30 MB. El anfitrión no genera mallas ajenas; topes de criaturas globales; excavar envía casilla y golpes.

## 11. Interfaces
```gdscript
# worldgen.gd (en v1/v2, valores neutros)
static func make(gen) -> WorldGen; func for_thread() -> WorldGen
func outside(x, z) -> bool; func plane_of(x, z) -> int; func to_plane(x, z, plane) -> Array; func latitude(z) -> float
func kingdom_at(x, z) -> int; func kingdom(i) -> Dictionary
func sites_near(x, z, r, kind := -1) -> Array; func site_at(t) -> Dictionary; func holes_near(x, z, r) -> Array
func ore_at(tx, tz) -> String; func richness(x, z) -> float; func is_rock(tx, tz) -> bool
func far_sample(x, z) -> Vector4i; func map_color(x, z) -> Color; var carved: Callable
# explore/capas.gd (world.layers, autoridad del anfitrión)
signal terrain_changed(tiles); signal hole_changed(tile, hole); signal plane_changed(peer, from, to)
hole_at, holes_near, can_pass(hole, what) -> String, can_drill(t, size), set_hole, carve, safe_exit, travel, srv_use_hole
# clima y mundo
Climate.season_at(x, z), events_at(x, z), outdoors(x, z); World.preload_area(x, z)
# explore/sellos.gd
SiteStamps.blocks(cc) -> Dictionary
```
`terrain_changed` obliga a limpiar `_wins`, `_prop_cache`, `Building._levels` y rehacer trozos. Los hilos reciben copia de `exc`, nunca `diffs`.

## 12. Etapa 4 por carriles (un archivo, un dueño; máximo 3 subagentes)
| Orden | Carril | Dueño de | Entrega y prueba |
|---|---|---|---|
| 1 | 4-0a Congelar (solo) | worldgen.gd, data/pools_v1.json, tests/test_compat.gd | huellas: 5 trozos v1 y 8 v2 idénticos, también con un pack con árboles y bioma `sabana`; `make` e interfaz neutra |
| 2 | 4-0b Mundo grande | worldgen3.gd, explore/macro.gd, test_mundo3.gd, tools/mapa_mundo.gd | §2–4 y §6; 200 semillas: 8 reinos, cupos, biomas 10–40 km (9/10), garantías del inicio, sitios sin solaparse, sin escalones > 1 |
| 2 | 4-I0 Planos | world.gd, movement.gd, enemy.gd, animal.gd, test_planos.gd | andar 200 m en planos 0–8 y a 240 km recorre igual (±1 %); 4 jugadores en 4 planos no se tocan |
| 2 | 4-H Hemisferios | weather/, clock_widget.gd, test_hemisferios.gd | §3; sin rayos ni lluvia bajo tierra |
| 3 | 4-0c Capas y fondos | explore/planos_gen.gd, chunk_builder.gd, ground.gd, test_capas_gen.gd | vetas ±1,5 puntos (20 000 por capa); toda sima llega a suelo; túnel de 1 m transitable |
| 3 | 4-S Sitios con bloques | building.gd, explore/sellos.gd | un bloque base quitado sigue quitado al cargar |
| 3 | 4-E Arte, 4-F Audio | engine, catalog, pack / audio.gd | §13 |
| 4 | 4A-1 Minería | explore/capas.gd, mineria.gd, minerales.json, test_capas.gd | ningún pico abre suelo; tamaños; 200 semillas sin atrapados |
| 4 | 4A-2 Ruinas | explore/ruinas.gd, data/ruinas/ | salidas y cofres alcanzables |
| 4 | 4A-4 Brújula y mapa | ui/minimap.gd, explore/mapa.gd | solo lo descubierto; se guarda; sin coordenadas |
| 5 | 4A-3 Monturas, 4B-1 Buceo, 4B-2 Barcos | explore/montura.gd, buceo.gd, pesca.gd, barco.gd | carga sin duplicados; oxígeno; nunca salir dentro de pared |
| 6 | 4-I Integración | world, player, movement, save_store, hud, front | versión 7, `new_gen = 3`, partida v6 real, objetivos de §10 medidos |

Entre 4-I0 y 4-I nadie toca `world.gd` ni `movement.gd`. **Punto de no retorno:** al entregar se graban las huellas v3; antes, 20 mapas revisados y 200 semillas.

## 13. Arte
Suelos con acantilado: subsuelo, cavernas, profundo, corazón, arrecife, algas, abismo, volcánico, desierto, pantano. Vetas (también incrustadas), agujeros en 3 tamaños, boca de cueva, lava, cimientos. Mientras falte, se reutiliza bosque, nieve y playa teñidos.

## 14. Dudas de gusto
Ver `docs/orquestacion/PARA_REVISAR.md`, etapa 4.

## 15. Riesgos
Un fallo del terreno v3 no se arregla en mundos creados (200 semillas y congelar al final). Temblores por float32 (4-I0 antes que el contenido). Código que ignora el plano (todo pasa por `outdoors()`). Arte nuevo que altera v1 (listas congeladas). Mundo vacío entre aldeas (ajustar densidad antes de congelar). Tirones al excavar (hilo). Capas que desorientan (brújula y mapa por capa). El cliente decide su posición (validar agujeros; cierre en la etapa 10).
