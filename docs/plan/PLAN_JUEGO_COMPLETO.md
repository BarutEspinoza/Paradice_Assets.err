# Paradice: plan del juego completo

Plan maestro por etapas. Los números son puntos de partida para ajustar jugando. No hay fechas: cada etapa tiene un tamaño relativo (S, M, L, XL). Lo marcado como **(supuesto)** no está comprobado ni decidido. Las rutas son relativas a la raíz del repositorio.

## Visión

Paradice es un juego de supervivencia y construcción en 3/4 con píxeles, para jugar solo o hasta 4 personas. Empiezas sin nada, sobrevives a tu primera noche, levantas una casa, crías animales, exploras, contratas gente y conviertes un claro del bosque en un pueblo que sabe defenderse.

No tiene historia escrita. La historia la hacen el mundo y la gente que vive en él.

## El pilar: «No eres el único que juega en este mundo»

Es la propuesta para que Paradice se distinga. En la mayoría de juegos parecidos el mundo espera a que llegues. Aquí no:

- **Sociedades rivales** (los Rastrojeros) talan, minan, acampan, comen y comercian con las mismas reglas que tú. Pueden ser vecinos, socios o enemigos según cómo los trates.
- **Tu propio pueblo** lo forman personas con nombre, oficio, horario, hambre, cansancio y carácter.
- **Los pueblos del mundo** tienen mercado, trabajo que ofrecer, gente sin empleo y memoria de lo que hiciste.
- **Un planeta con estaciones** que no se detiene: lo que sembraste en primavera importa en invierno.
- **Nadie hace trampas.** Aliados y enemigos solo saben lo que ven y oyen.

## El ciclo del juego

1. **De día:** recolectar, cultivar, construir, explorar, comerciar.
2. **Al atardecer:** volver, encender luces, repartir turnos.
3. **De noche:** defender, descansar o arriesgarse fuera.
4. **Cada estación:** prepararse para la siguiente (comida, abrigo, forraje).
5. **A largo plazo:** hacer crecer el pueblo, subir de tecnología hasta el tope, vencer a los grandes jefes y terminar el Gran Proyecto.

## Estado real de hoy

Repositorio `paradice_assets.err`, rama `claude/great-mendel-jqxd94`. Esta tabla sale de leer el código, los datos y la documentación. **Las pruebas no se ejecutaron al escribir el plan:** «cubierto por» indica qué prueba trata el tema, no que hoy pase.

### Ya funciona en el juego

| Qué | Dónde | Cubierto por |
|---|---|---|
| Mundo de 62,5 km a escala real, biomas, ríos, lagos, mar con profundidad | `sandbox/scripts/worldgen.gd`, `ground.gd`, `chunk_builder.gd` | `test_worldgen.gd`, `test_mundo.gd` |
| Movimiento, terrazas, caídas, obstáculos, aguante | `sandbox/scripts/player.gd`, `movement.gd` | `test_fisica.gd`, `test_movimientos.gd` |
| Multijugador para 4 (ENet) | `sandbox/scripts/main.gd`, `world.gd` | `test_multiplayer.gd`, `test_smoke_solo.gd` |
| Construcción por bloques y detección de hogar | `sandbox/scripts/building.gd`, `building_mode.gd`, `building_mesh.gd`; arte en `catalog/blocks`, `sandbox/pack/blocks` | `test_construccion.gd` |
| Economía: inventario, mochilas, estaciones, durabilidad de herramientas, producción, comida con hambre dura | `sandbox/scripts/eco.gd`, `economy.gd`, `inv.gd`; `sandbox/data` | `test_economia.gd` |
| Interfaz aprobada (título, personaje, mundo, inventario, cofre, fabricar, pausa, ajustes) | `sandbox/ui`, `sandbox/scripts/hud.gd` | `test_ui.gd`, `test_mando.gd` |
| 58 sonidos generados y 3 músicas | `catalog/sonidos`, `sandbox/audio`, `sandbox/scripts/audio.gd` | `test_audio.gd` |
| Guardado versión 3, respaldo, migración, exportar | `sandbox/scripts/save_store.gd` | `test_guardado.gd` |
| Animaciones de nadar, atacar en marcha, comer y heridas | `sandbox/scripts/player.gd`, `char_layers.gd`, `sprite_actor.gd`, `sandbox/pack/characters` | `test_movimientos.gd` |

Las pruebas están en `sandbox/tests`.

### A medias

| Qué | Qué falta |
|---|---|
| Combate | Hay golpes y heridas, pero rodar no evita daño, el escudo no lo reduce, bloquear no gasta aguante y la armadura no protege (la interfaz solo muestra puntos). Las armas no dañan a nada: no hay a quién. Hoy solo hieren las caídas y el hambre. |
| Reaparición | Se reaparece en el hogar, la fogata o el inicio. Hay receta de cama, sin función. No se pierde nada al morir. |
| Noche | El audio ya distingue día y noche si existe la variable `hora`; no existe reloj ni oscuridad. |
| Edificios de producción | Funcionan sin animal ni forraje. |
| Animales en los datos | `sandbox/data/economia.json` tiene los días para enfermar y morir; nada los lee. |
| Mochilas intermedia y de viajero | No se pueden conseguir: piden cuero o lana y no hay animales. |
| Pala | Recoge material pero el terreno no baja. No existe el desplantador en el juego. |
| Cámara a 45 grados | Los bloques se dibujan como prismas simples. |

### Solo diseño o arte, fuera del juego

| Qué | Dónde |
|---|---|
| Animales de granja y corral con crías (aprobados, sin cambios de estilo), abejas, panales, 20 peces | `engine`, `catalog` |
| Enemigos (diseños aprobados, poses fijas, sin animación) | `docs/diseno/enemigos` |
| IA de enemigos y simulador web | `docs/diseno/enemigos/IA_ENEMIGOS.md`, `simulador_ia.html` |
| Mar y buceo | `docs/diseno/mar` |
| Paleta vívida (elegida, sin aplicar) | `engine/src/palette.cpp` es donde se aplica |

No existe nada todavía de: clima, estaciones, NPC, pueblos, asaltos, facciones, jefes, tutorial.

Nota de coherencia: `docs/diseno/ECONOMIA.md` conserva textos anteriores (hambre suave, mejoras con bronce, producción más alta). Mandan las decisiones posteriores del propietario (`docs/orquestacion/DECISIONES_PROPIETARIO.md`) y `sandbox/data`: hambre dura, edificios a 8 por minuto, mejoras con hierro y bronce solo para armas y armadura.

## Las etapas de un vistazo

| Etapa | Nombre | Tamaño | Depende de | Termina en |
|---|---|---|---|---|
| 1 | Sobrevivir la primera noche | L | Lo actual | paradice_etapa1.zip |
| 2 | Las estaciones y el cielo | L | 1 | paradice_etapa2.zip |
| 3 | La granja viva | L | 1, 2 | paradice_etapa3.zip |
| 4 | Más allá del claro | XL | 1, 2, 3 | paradice_etapa4.zip |
| 5 | El pueblo | XL | 3, 4 | paradice_etapa5.zip |
| 6 | Defender el hogar | L | 1, 5 | paradice_etapa6.zip |
| 7 | No eres el único | L | 5, 6 | paradice_etapa7.zip |
| 8 | Las grandes metas | M | 4, 7 | paradice_etapa8.zip |
| 9 | Pulido y lanzamiento | L | Todas | paradice_1.0.zip |

Cada etapa termina en algo que se puede jugar. Cada entrega incluye el zip de actualización para superponer y además un zip completo por si la copia anterior se estropea. Las etapas XL se entregan en dos partes (A y B).

## Cómo repartir el trabajo entre equipos

Cada etapa se divide en **carriles**: cada carril es dueño de unos archivos y nadie más los toca en esa etapa. Así varios equipos trabajan a la vez sin pisarse.

| Carril | Dueño fijo de | Regla |
|---|---|---|
| **Integración** | `sandbox/scripts/world.gd`, `main.gd`, `player.gd`, `save_store.gd`, `sandbox/project.godot`, `sandbox/main.tscn` | Son los archivos que todo el mundo quiere tocar. Solo este carril los edita; los demás le piden un enganche (señal o función). |
| **Arte** | `engine`, `catalog` (menos sonidos), `sandbox/pack`, `sandbox/tools/pack_*` | Único que regenera el pack. |
| **Audio** | `catalog/sonidos`, `sandbox/audio`, `sandbox/scripts/audio.gd` | |
| **Interfaz** | `sandbox/ui`, `sandbox/scripts/hud.gd`, `eco_ui.gd`, `item_icons.gd` | |
| **Datos** | `sandbox/data`, `docs/diseno` | Recetas y números. Publica los identificadores antes que nadie. |
| **Sistemas** | archivos y carpetas nuevos en `sandbox/scripts` y sus pruebas nuevas | Un equipo por sistema. |

Reglas para todos:
1. **Contrato primero.** Al empezar la etapa se fijan identificadores, formatos de datos, señales y campos del guardado. Después se trabaja en paralelo.
2. Cada carril trae su prueba. Las pruebas existentes en `sandbox/tests` las cambia solo Integración.
3. Se integra en este orden: Datos, Arte y Audio, Sistemas, Interfaz, Integración final.
4. Los nombres de archivos nuevos de este plan son propuestas.
5. Un carril está aceptado cuando su prueba pasa y no rompe las anteriores; la etapa, cuando se cumple su «Hecho cuando».

## Etapa 1. Sobrevivir la primera noche

**Tamaño:** L. **Estado:** aprobada para arrancar.

### Meta
Puedes pelear de verdad, ver caer la noche, aguantar a los primeros enemigos con luz y muros, dormir en una cama y volver a ella si mueres.

### Cómo se comporta

**Primero, el color.** Se aplica en el motor de arte la paleta vívida elegida (opción B: saturación +15 %, follaje +32 % con el tono movido 8 grados hacia menos, sombras levantadas) y se regenera el pack. Los animales conservan su diseño; solo cambia el color general.

**Combate**

| Acción | Regla de partida |
|---|---|
| Golpe normal | Impacta a los 0,22 s. Sin coste de aguante. |
| Golpe fuerte | Impacta a los 0,4 s. Cuesta 25 de aguante. |
| Rodar | Cuesta 20. **Invulnerable los primeros 0,35 s.** |
| Bloquear | El escudo de madera quita 50 % del golpe; el de hierro, 75 %. **Cada golpe parado gasta 18 de aguante.** Sin escudo, el arma quita 25 % **(supuesto)**. |
| Guardia rota | Sin aguante: 0,6 s sin poder actuar. |
| Armadura | Las piezas suman. Cuero 22 %, bronce 38 %, hierro 53 % el conjunto completo. Cada golpe recibido la desgasta. |
| Daño de armas | Mano 5, garrote 9, lanza 16 (alcance 2 m), bronce 22, arco 14, hierro 30. |
| Arco | Gasta 1 flecha; tensa 0,6 s; alcance 12 m **(supuesto)**. |

El daño final es: daño del arma, menos el escudo, menos la armadura, nunca menos de 1.

**Día y noche.** Un día dura 24 minutos reales: 14 de luz (06:00 a 20:00) y 10 de noche (20:00 a 06:00). El atardecer (18:00 a 20:00) avisa con luz naranja y sonido. De noche la pantalla se oscurece y solo iluminan antorchas (5 m), fogatas (7 m) y faroles (8 m). El reloj aparece junto al minimapa.

**Primeros enemigos** (diseños ya aprobados)

| Enemigo | Cuándo | Conducta | Vida / daño | Botín |
|---|---|---|---|---|
| Limo de bosque | Día o noche, fuera del inicio | Pasivo hasta que te acercas; salta | 25 / 6 | gelatina, semilla |
| Jabalí | Día | Neutral; avisa y embiste en línea recta | 55 / 14 | carne, piel |
| Lobo (manada de 2 o 3) | Noche, desde la segunda | Acecha, rodea, huye del fuego | 45 / 11 | piel, carne |

Reglas de justicia: todo golpe enemigo avisa al menos 0,45 s antes; como máximo 2 atacan a la vez; nada aparece a menos de 25 m de un jugador a la vista, ni dentro de la luz, ni dentro de un hogar. La primera noche solo hay limos (como mucho 2 por jugador).

**IA de esta etapa:** vista en cono y oído, patrullar, perseguir, perder de vista, buscar y volver. Son los pasos 0 a 2 de `IA_ENEMIGOS.md`.

**Cama y reaparición.** La cama colocada dentro de un hogar fija tu punto de reaparición (el hogar y la fogata quedan como respaldo). Se puede dormir de 20:00 a 04:00 si no hay enemigos a menos de 15 m. La noche se salta cuando **todos** los conectados están en cama. Dormir baja 15 puntos de hambre.

**Muerte** (propuesta, D4): conservas lo equipado y la barra rápida; el resto queda en un saco en el lugar, que no desaparece. Reapareces con vida llena y al menos 50 de hambre.

**Dificultad** al crear el mundo: Tranquila (solo animales pasivos y neutrales), Normal y Dura.

### Contenido
- **Arte:** paleta vívida; animaciones de reposo, andar, atacar, herido y morir para limo, jabalí y lobo en 8 direcciones (hoy son poses fijas); flecha en vuelo; saco de botín; efectos de golpe y bloqueo; halo de luz.
- **Sonidos (unos 30):** limo, jabalí y lobo (aviso, ataque, herido, muerte), aullido, flecha, guardia rota, golpe contra armadura, grillos, búho, gallo al amanecer, dormir; música de noche tensa y de combate.
- **Recetas:** ya existen garrote, lanza, arco, flechas, espadas, escudos, armaduras, antorchas y cama. Se activa su función.
- **Criaturas:** limo de bosque, jabalí, lobo.

### Reutiliza
Golpes, rodar, bloquear, `take_damage` y `net_damage` de `player.gd`; armadura y durabilidad del inventario; `audio.gd` (ya entiende `hora`: noche antes de las 06:00 y desde las 20:00); hogar y reaparición; receta de cama; `IA_ENEMIGOS.md` y su simulador.

### Depende de
Nada nuevo.

### Archivos y sistemas
Sistemas: combate, reloj, luz, enemigos, percepción, cama y muerte, guardado versión 4.
Existentes: `sandbox/scripts/player.gd`, `world.gd`, `main.gd`, `save_store.gd`, `audio.gd`, `hud.gd`, `sandbox/data`, `sandbox/pack`, `engine/src/palette.cpp`, `catalog/sonidos`.
Nuevos: `sandbox/scripts/combat.gd`, `clock.gd`, `light.gd`, `sandbox/scripts/enemies/`, `sandbox/data/enemigos.json`, `sandbox/tests/test_combate.gd`, `test_reloj.gd`, `test_ia.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 1-A Color y arte | `engine`, `catalog`, `sandbox/pack` | primero la paleta y el pack; después animaciones de 3 enemigos | nada |
| 1-B Combate | `combat.gd`, `test_combate.gd` | reglas de daño, escudo, armadura, rodar | contrato |
| 1-C Reloj y luz | `clock.gd`, `light.gd`, `test_reloj.gd` | hora, oscuridad, antorchas | contrato |
| 1-D Enemigos | `enemies/`, `enemigos.json`, `test_ia.gd` | limo, jabalí, lobo | contrato; arte provisional sirve |
| 1-E Audio | `catalog/sonidos`, `audio.gd`, `sandbox/audio` | sonidos y músicas | identificadores de enemigos |
| 1-F Interfaz | `sandbox/ui`, `hud.gd` | reloj, saco, dificultad | 1-C |
| 1-I Integración | `player.gd`, `world.gd`, `main.gd`, `save_store.gd` | conectar, red, cama, muerte, versión 4 | 1-B, 1-C, 1-D |

Orden: la paleta va antes de cualquier captura o animación nueva. 1-B, 1-C y 1-D no comparten archivos.

### Hecho cuando
- Prueba: rodar en los primeros 0,35 s no recibe daño; rodar tarde sí.
- Prueba: el mismo golpe hace menos daño con escudo y con armadura; bloquear baja el aguante y a cero rompe la guardia.
- Prueba: el reloj avanza, se guarda y es igual en anfitrión y cliente.
- Prueba: ningún enemigo aparece en luz u hogar; no ven a través de muros; nunca atacan más de 2 a la vez.
- Prueba: morir reaparece en la cama y el saco se puede recuperar.
- Juego: un jugador nuevo, con antorchas y 4 paredes, sobrevive a la primera noche; sin preparar nada, pasa miedo pero puede huir.

### Decide o aprueba el propietario
D3 (duración del día), D4 (muerte), D6 (dureza), D14 (enemigos). Aprueba las animaciones antes de integrarlas y una captura de la paleta aplicada.

### Riesgos
Animar enemigos es el mayor coste de arte. La noche puede quedar demasiado oscura o fácil. La paleta global puede cambiar el aspecto de los animales que ya gustaron: se comparan antes y después.

### Entrega
`paradice_etapa1.zip` (guardado versión 4).

## Etapa 2. Las estaciones y el cielo

**Tamaño:** L.

### Meta
El planeta tiene un año que se repite, con clima que ves, oyes y sientes, y que te obliga a prepararte.

### Cómo se comporta
El reloj, las tablas de probabilidad y la máquina de estados están en las secciones transversales «Reloj del planeta» y «Clima». Los efectos:

**Temperatura sentida.** Cada zona tiene una temperatura base por estación. Se ajusta: noche -6, lluvia -4, viento -3, nieve -6 (la montaña ya está en su base). Abrigan: capa de piel o lana +8, armadura +2, antorcha en la mano +3, fogata a menos de 5 m +15, estar bajo techo en casa +10.

| Sentida | Efecto |
|---|---|
| Menos de 0 °C | Tiemblas; aguante se recupera a la mitad; tras 60 s pierdes 1 de vida cada 5 s |
| 0 a 8 °C | Aviso de frío; aguante se recupera 25 % más lento |
| 8 a 30 °C | Normal |
| Más de 30 °C | Aguante se recupera 30 % más lento; beber lo quita 3 minutos; la sombra ayuda |

**Rayos y fuego.** En tormenta cae un rayo cerca de los jugadores cada 20 a 40 s. Elige lo más alto (árboles, tejados, torres); una persona con metal en campo abierto puede ser blanco, con aviso de 1 s. Si toca paja o madera, 25 % de incendio; se propaga cada 6 s a la madera vecina (30 %), la lluvia lo reduce 70 % y se detiene en 30 casillas. Se apaga con cubo de agua o echando tierra con la pala. La piedra y el ladrillo no arden. El **pararrayos** (poste de hierro) protege 8 m. En Tranquila no hay incendios. Las casas de jugadores desconectados no arden.

**Nieve e hielo.** La nieve cubre suelo y tejados (solo aspecto) y deja huellas. En invierno, ríos y lagos de zonas frías se hielan y se cruzan; al deshielo el hielo cruje y se rompe. El terreno de la semilla no cambia.

**Cultivos por estación** (se aplica sobre los 8 por minuto del huerto, D11)

| Cultivo | Primavera | Verano | Otoño | Invierno |
|---|---|---|---|---|
| Trigo | x1 | x1 | x1,2 | nada |
| Verdura | x1,2 | x0,8 (regar) | x1 | nada |
| Bayas | x0,8 | x1,2 | x1 | nada |
| Con invernadero de vidrio | x1 | x1 | x1 | x0,5 |

**Animales salvajes:** crías en primavera; en otoño las aves se van y vuelven en primavera; el oso hiberna en invierno; ciervos y lobos bajan a los valles y los lobos se acercan más a las casas.

**Peces por estación:** primavera trucha y sardina; verano carpa, perca y atún; otoño salmón y bagre; invierno lucio (pesca en el hielo) y caballa. El resto se reparte igual.

**Visibilidad:** la niebla reduce a la mitad la vista de todos, también la de los enemigos; la lluvia reduce el oído 30 %; la ventisca deja 6 m de vista y frena al andar contra el viento. Los NPC y enemigos cambian horario y conducta.

**Cielo, luz y sonido:** color de la luz por hora y estación, hojas que cambian en otoño, árboles pelados en invierno, ambiente por estación y clima, y una música por estación.

### Contenido
- **Arte:** follaje y suelo por estación; capa de nieve; hielo; partículas de lluvia, nieve, hojas y niebla; rayo; fuego propagándose; nubes; abrigos.
- **Sonidos (unos 35):** lluvia suave, fuerte y en tejado, truenos cercanos y lejanos, viento en 3 fuerzas, ventisca, nieve profunda, hielo que cruje, fuego grande, apagar con agua, 8 ambientes de estación; 4 músicas de estación.
- **Recetas nuevas:** capa de piel, capa de lana, ropa de invierno, pararrayos, invernadero, brasero, pozo cubierto. Las capas de piel y lana dependen de la etapa 3 para conseguirse en cantidad; en la 2 hay ropa de fibra **(supuesto)**.
- **Criaturas:** aves migratorias, oso.

### Reutiliza
Reloj de la etapa 1, capas de ambiente y música de `audio.gd`, biomas del generador v2, tejados y hogar, huerto, cubo, vidrio.

### Depende de
Etapa 1.

### Archivos y sistemas
Sistemas: calendario, clima, temperatura, fuego, hielo, cultivos, cielo.
Existentes: `clock.gd`, `audio.gd`, `eco.gd`, `ground.gd`, `chunk_builder.gd`, `occlusion.gd`, `building.gd`, `sandbox/pack`.
Nuevos: `sandbox/scripts/weather/` (estados, temperatura, fuego, partículas), `sandbox/data/clima.json`, `sandbox/tests/test_clima.gd`, `test_estaciones.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 2-A Calendario y clima | `weather/estado.gd`, `clima.json`, `clock.gd` | estado por región y hora | contrato |
| 2-B Temperatura y fuego | `weather/temperatura.gd`, `fuego.gd` | frío, calor, rayos, incendios | 2-A (interfaz) |
| 2-C Cultivos y fauna de estación | `eco.gd`, `economia.json` | huerto y peces por estación | 2-A |
| 2-D Aspecto | `sandbox/pack`, `engine`, `ground.gd`, `chunk_builder.gd`, `weather/particulas.gd` | follaje, nieve, hielo, lluvia | contrato |
| 2-E Audio | carril de Audio | clima y músicas | identificadores de 2-A |
| 2-I Integración e interfaz | `world.gd`, `player.gd`, `save_store.gd`, `hud.gd` | efectos, iconos, versión 5 | 2-B, 2-C |

### Hecho cuando
- Prueba: con la misma semilla y hora, anfitrión y clientes ven el mismo clima.
- Prueba: el año recorre 4 estaciones y vuelve a empezar; guardar y cargar no lo mueve.
- Prueba: cada fila de probabilidades suma 100 y en 10 000 sorteos se parece a la tabla.
- Prueba: el fuego nunca supera el tope ni quema piedra; la lluvia y el agua lo apagan.
- Prueba: el huerto en invierno se detiene sin perder lo almacenado.
- Juego: se reconoce la estación sin leer texto; una tormenta de noche impone; un invierno sin preparación es duro pero se sobrevive.

### Decide o aprueba el propietario
D2 (estaciones), D10 (rayo), D11 (huerto en invierno). Aprueba capturas de las 4 estaciones.

### Riesgos
Las estaciones multiplican el arte de vegetación. Muchas partículas bajan el rendimiento. El clima demasiado molesto cansa.

### Entrega
`paradice_etapa2.zip` (guardado versión 5).

## Etapa 3. La granja viva

**Tamaño:** L.

### Meta
Capturas, alimentas, crías y cuidas animales y abejas, y ellos mueven tus edificios.

### Cómo se comporta
- **Capturar** con lazo (un buey o vaca pide unos 6 minutos entre buscar y traer). El animal te sigue hasta un cercado.
- **Estados:** sano, con hambre, enfermo, moribundo. Sin forraje 2 días de juego enferma; a los 5 muere (valores ya en los datos). Enfermo no produce ni trabaja; se cura con forraje enriquecido y un día de cuidado.
- **Forraje:** el buey o vaca de un edificio come 20 por hora real; en el corral, 10 por animal. En primavera y verano pastan solos en cercados con hierba (mitad del gasto). En invierno no hay pasto.
- **Criar:** dos adultos alimentados en el mismo cercado, sobre todo en primavera (fuera, mitad de probabilidad). Gestación 2 días; la cría tarda 3 en ser adulta. Máximo 1 animal grande por cada 9 casillas.
- **Productos:** leche, huevo, lana (con tijeras, vuelve en 3 días), plumas, miel y cera (nada en invierno).
- **Vivero 6 x 6** con máquina movida por vaca, que se ve caminando en círculo. **Mina** con vagones que salen llenos y montones que crecen. Sin animal o forraje se paran y muestran por qué.
- **Edificios:** 8 por minuto en nivel 1 y mejoras con hierro, como ya está en los datos.
- **Dos palas:** la de excavar y el desplantador (musgo, insectos, caracoles, lombrices, trasplantar).
- **Abejas:** panales silvestres en árboles y rocas; con humo se recoge la reina para el colmenar; atacar un panal trae avispones.
- **Zorro:** roba gallinas de noche si el corral está abierto.

### Contenido
- **Arte:** integrar lo aprobado (vaca, buey, caballo, cerdo, oveja, cabra, gallina, pato, conejo y crías; abejas y panales) con animaciones de andar, comer, dormir y enfermo; vagones, montones, máquina del vivero.
- **Sonidos (unos 35):** 2 o 3 voces por especie y crías, ordeñar, esquilar, lazo, abejas, comedero, cancela, vagón.
- **Recetas:** activar lazo, tijeras, comedero, bebedero, gallinero, pienso, forraje enriquecido, desplantador, mochilas intermedia y de viajero.
- **Criaturas:** 9 de granja y corral, abejas, avispones, zorro.

### Reutiliza
Arte de fauna aprobado (no se cambia el estilo), días de enfermedad y muerte de `economia.json`, edificios automáticos, estaciones de la etapa 2, percepción de la etapa 1.

### Depende de
Etapas 1 y 2.

### Archivos y sistemas
Sistemas: animales, cercados, cría, abejas, edificios con forraje, desplantador.
Existentes: `eco.gd`, `sandbox/data`, `sandbox/pack`, `building.gd` (cercas), `catalog`.
Nuevos: `sandbox/scripts/animals/` (animal, cercado, cria, abejas), `sandbox/data/animales.json`, `sandbox/tests/test_animales.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 3-A Arte de fauna | `engine`, `catalog`, `sandbox/pack` | animales en el pack, vagones, vivero | nada |
| 3-B Vida animal | `animals/`, `animales.json`, `test_animales.gd` | capturar, comer, enfermar, criar | contrato |
| 3-C Edificios y objetos | `eco.gd`, `sandbox/data` (economía y recetas) | forraje en vivero y mina, mochilas, desplantador | estados de 3-B |
| 3-D Audio | carril de Audio | voces | lista de especies |
| 3-E Interfaz | `sandbox/ui`, `hud.gd` | estado del animal, avisos | 3-B |
| 3-I Integración | `world.gd`, `player.gd`, `save_store.gd` | red, guardado versión 6 | 3-B, 3-C |

### Hecho cuando
- Prueba: sin forraje enferma a los 2 días y muere a los 5; con forraje no.
- Prueba: dos adultos alimentados tienen una cría que crece; no se supera el máximo.
- Prueba: aserradero y mina producen solo con animal y forraje, a 8 por minuto.
- Prueba: los animales se guardan, no atraviesan cercas y se ven igual en todos los equipos.
- Juego: se puede montar un corral y mantenerlo un año entero sin pasar la vida dando de comer.

### Decide o aprueba el propietario
Si el hambre de los animales solo corre con alguien en la partida (recomendado: sí). Aprueba las animaciones.

### Riesgos
Cuidar animales puede volverse tarea repetida: se compensa con comederos grandes y, desde la etapa 5, con un pastor.

### Entrega
`paradice_etapa3.zip` (guardado versión 6).

## Etapa 4. Más allá del claro

**Tamaño:** XL. Entrega A (cuevas, ruinas, monturas) y entrega B (mar, buceo, barcos).

### Meta
Viajas lejos a caballo o en barco, bajas a cuevas, ruinas y fondos del mar, y vuelves con cosas que no hay cerca de casa.

### Cómo se comporta
- **Cuevas:** entradas en montaña y acantilados. Son una capa aparte, generada por la semilla. Siempre oscuras. Vetas ricas, cristales, murciélagos, araña gigante, esqueletos. Sin estaciones ni rayos dentro.
- **Ruinas:** salas hechas a mano y colocadas por la semilla, con cofres, planos, un acertijo simple y un guardián (armadura maldita).
- **Monturas:** caballo domado con 3 manzanas o forraje enriquecido **(supuesto)**; anda a 4 y galopa a 10 m/s con su propio aguante; alforjas de 8 huecos; no entra en casas ni cuevas; si le pegan huye. Un silbido lo llama a menos de 100 m.
- **Barcos:** balsa (6 de carga, se vuelca en tormenta), canoa (4), bote de remos (12), velero (30, depende del viento). Sin ancla derivan.
- **Mar y buceo, opción A (decidida):** capas de profundidad en el mismo sitio. Capa 0 superficie; 1 arrecife (2 a 6 m); 2 algas y azul (8 a 25 m); 3 abismo y cuevas. El **oxígeno** es una barra aparte: 15 s sin equipo, 30 con snorkel, 60 con máscara y aletas, sin límite con escafandra y manguera al bote (12 casillas). Sin oxígeno pierdes 5 de vida por segundo.
- **Peligros del mar:** medusas, raya, pez globo, tiburón (ronda; embiste si llevas pescado crudo; el arpón lo ahuyenta).
- **Mapa:** se dibuja al explorar; marcas propias; las botellas con mapa señalan pecios.

**Mundos ya creados.** El mundo se calcula desde la semilla y no se anota por dónde pasaste. Por eso cuevas, ruinas y pueblos nuevos aparecen solo en mundos creados desde esta etapa (generador versión 3, D15). El generador 3 reserva ya los sitios de los pueblos de la etapa 5 para no cambiarlo otra vez.

### Contenido
- **Arte:** interiores de cueva y ruina, arrecife, algas y pecios, 20 peces ya hechos, caballo con montura, 5 barcos, equipo de buceo, jugador buceando y montado.
- **Sonidos (unos 45):** cueva (goteo, eco), bajo el agua, burbujas, falta de aire, remos, vela, casco, galope, relincho, murciélagos, araña, huesos; músicas de cueva, mar y ruinas.
- **Recetas:** snorkel, máscara, aletas, escafandra, farol estanco, arpón, silla de montar, alforjas, balsa, canoa, bote, velero, cuerda de escalar. El diseño del mar pedía bronce para escafandra y farol; se proponen de **hierro** para respetar «bronce solo para armas y armadura».
- **Criaturas:** peces, medusa, tortuga, raya, pulpo, tiburón, murciélagos, araña, esqueleto, armadura maldita, oso.

### Reutiliza
`docs/diseno/mar/MAR.md`, mar con profundidad del generador actual, 20 peces, caballo aprobado, vehículos de `catalog/entries/vehiculos`, caña de pescar, clima.

### Depende de
Etapas 1, 2 y 3.

### Archivos y sistemas
Sistemas: generador v3, capas, oxígeno, monturas, barcos, pesca, mapa.
Existentes: `worldgen.gd`, `chunk_builder.gd`, `ground.gd`, `movement.gd`, `ui/minimap.gd`, `catalog`, `sandbox/pack`.
Nuevos: `sandbox/scripts/explore/` (cuevas, ruinas, buceo, montura, barco, pesca), `sandbox/data/ruinas/`, `sandbox/tests/test_mundo3.gd`, `test_buceo.gd`, `test_monturas.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 4-A Generador 3 | `worldgen.gd`, `chunk_builder.gd`, `ground.gd`, `test_mundo3.gd` | capas, entradas, sitios de ruinas y pueblos | nada; va primero |
| 4-B Cuevas y ruinas | `explore/cuevas.gd`, `ruinas.gd`, `data/ruinas/` | interiores y guardianes | interfaz de capas de 4-A |
| 4-C Mar y buceo | `explore/buceo.gd`, `pesca.gd` | oxígeno, peligros | interfaz de capas de 4-A |
| 4-D Monturas y barcos | `explore/montura.gd`, `barco.gd` | caballo y 4 barcos | enganche en `movement.gd` |
| 4-E Arte | `engine`, `catalog`, `sandbox/pack` | todo lo visual | nada |
| 4-F Audio | carril de Audio | sonidos | lista de criaturas |
| 4-I Integración e interfaz | `world.gd`, `player.gd`, `movement.gd`, `save_store.gd`, `ui` | mapa, versión 7 | los demás |

### Hecho cuando
- Prueba: mundo v3 determinista; los mundos v1 y v2 quedan idénticos.
- Prueba: el oxígeno gasta y se recupera según el equipo; nunca apareces dentro de una pared al subir.
- Prueba: caballo y barcos se guardan con su carga y no se duplican con dos jugadores.
- Juego: desde el inicio se llega a una cueva y a la costa en menos de 5 minutos; una expedición al pecio es emocionante y justa.

### Decide o aprueba el propietario
D12 (ahogarse), D13 (depredadores del mar), D15 (mundos existentes). Aprueba el aspecto de cuevas y fondos.

### Riesgos
Es la etapa con más contenido nuevo. Las capas pueden desorientar. Dos personas en un barco es delicado en red.

### Entrega
`paradice_etapa4.zip` (guardado versión 7).

## Etapa 5. El pueblo

**Tamaño:** XL. Entrega A (pueblos, comercio, contratar) y entrega B (rutinas, misiones, reputación).

### Meta
Visitas pueblos, comercias, contratas personas, las llevas a tu finca y la ves funcionar como una aldea con horarios.

### Cómo se comporta
- **Pueblos:** aldeas (6 a 10 casas) y pueblos (15 a 25) con plaza, mercado, taberna y tablón. El primero queda a menos de 600 m del inicio. Sus habitantes duermen, trabajan y se reúnen por la tarde.
- **Comercio:** aparece la moneda. Se vende a la mitad de lo que se compra. Cada pueblo tiene existencias limitadas que se reponen cada 2 días; en invierno sube la comida.
- **Reputación** por pueblo, de -100 a 100. Sube con misiones, comercio y defensa; baja con robos y violencia. Desbloquea mejores precios (25), trabajadores expertos (50) y aliados en un asalto (75).
- **Misiones:** entregar, escoltar una caravana, cazar lobos, reparar, rescatar, encontrar una medicina. Salen del estado del mundo.
- **Contratar:** en la taberna hay gente buscando empleo, con nombre, aspecto, oficio (nivel 1 a 3), dos rasgos, sueldo y necesidades. Necesitas una cama libre. Te acompaña o llega al día siguiente.
- **Trabajar:** asignas oficio, horario y zona (con estacas marcas el área). Toman herramientas y comida de tus cofres y dejan lo producido donde indiques. Detalle en «NPC: necesidades, oficios y rutinas».
- **Producción moderada:** un leñador da unos 3 troncos por minuto y **replanta**; un minero trabaja en tu mina (las vetas no vuelven).
- **IA diaria:** van por caminos, abren y cierran puertas, se refugian de la lluvia fuerte, buscan fuego con frío, se quejan si falta algo y se van si el ánimo se hunde.

### Contenido
- **Arte:** edificios de pueblo con los bloques, mercado, campana, carteles; personas con ropa por oficio y estación, niños y ancianos; animaciones de trabajar, sentarse, dormir, charlar.
- **Sonidos (unos 70):** murmullos sin palabras (6 voces con saludo, duda, alegría, queja, miedo), mercado, taberna, yunque lejano, pasos interiores, monedas, campana de la hora; músicas de pueblo (día, noche, fiesta).
- **Recetas:** campana, estaca de zona, cartel de oficio, camas y mesas de barraca, comedor.
- **Criaturas:** personas, perro y gato.

### Reutiliza
Arquetipo `persona`, perro y gato del pack, bloques y detección de hogar, recetas y estaciones, percepción de la etapa 1, reloj.

### Depende de
Etapas 3 y 4 (generador 3 con sitios de pueblo).

### Archivos y sistemas
Sistemas: pueblos, comercio, reputación, misiones, NPC, rutas, rutinas.
Existentes: `building.gd`, `eco.gd`, `inv.gd`, `worldgen.gd` (solo lectura de sitios), `sandbox/pack/characters`.
Nuevos: `sandbox/scripts/npc/` (persona, necesidades, rutina, ruta, oficios), `sandbox/scripts/village/` (pueblo, comercio, reputacion, misiones), `sandbox/data/npc.json`, `pueblos.json`, `sandbox/ui/trade_screen.gd`, `npc_screen.gd`, `sandbox/tests/test_npc.gd`, `test_comercio.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 5-A Mente de NPC | `npc/necesidades.gd`, `rutina.gd`, `persona.gd`, `npc.json` | necesidades y horarios | contrato |
| 5-B Rutas y oficios | `npc/ruta.gd`, `npc/oficios/` | caminar sin atascos, trabajar | contrato con 5-A |
| 5-C Pueblos y comercio | `village/`, `pueblos.json`, `test_comercio.gd` | pueblos, moneda, reputación, misiones | sitios de 4-A |
| 5-D Arte | carril de Arte | ropa, mercado, animaciones | nada |
| 5-E Audio | carril de Audio | murmullos y pueblo | nada |
| 5-F Interfaz | `sandbox/ui`, `hud.gd` | comprar, contratar, horarios | datos de 5-A y 5-C |
| 5-I Integración | `world.gd`, `inv.gd`, `eco.gd`, `save_store.gd` | cofres, red, versión 8 | 5-A, 5-B, 5-C |

### Hecho cuando
- Prueba: comprar y vender nunca duplica objetos ni deja monedas negativas, con 2 jugadores a la vez.
- Prueba: un NPC cumple su horario un día entero sin atascarse; si falta herramienta o comida, lo dice.
- Prueba: 12 NPC trabajando no pasan del presupuesto de rendimiento.
- Juego: al volver de una expedición hay trabajo hecho y se entiende a simple vista quién hace qué.

### Decide o aprueba el propietario
D7 (sueldos), D8 (máximo), D9 (muerte de NPC). Aprueba el aspecto de los pueblos.

### Riesgos
Es la etapa más difícil de programar. Las rutas atascadas rompen la ilusión. Si producen demasiado, el jugador sobra.

### Entrega
`paradice_etapa5.zip` (guardado versión 8).

## Etapa 6. Defender el hogar

**Tamaño:** L.

### Meta
Fortificas tu finca, suena la campana y tu gente pelea como un grupo de verdad mientras tú decides dónde hacer falta.

### Cómo se comporta
- **Cuándo hay asalto:** solo si tienes hogar, hay alguien conectado, es Normal o Dura y pasaron al menos 7 días. Después, cada 5 a 8 días (D5). Se anuncia un día antes con humo, huellas y un explorador; espantar al explorador lo reduce. Atacan al atardecer o de noche.
- **Tamaño:** crece con tus riquezas y tu gente, de 3 a 14 atacantes.
- **Qué quieren:** robar y marcharse. Máximo 20 % de un cofre; lo robado queda en su campamento y se recupera.
- **Qué rompen:** puertas, portones, cercas, empalizadas y bloques de madera o paja. **La piedra y el ladrillo no se rompen.**
- **Fin:** pierden la mitad, cae su jefe, llenan las mochilas o amanece.

| Defensa | Aguante | Efecto |
|---|---|---|
| Empalizada | 200 | Muro barato de troncos |
| Muro de piedra con adarve | No se rompe | Los arqueros disparan desde arriba |
| Portón de madera / reforzado | 300 / 600 | Se cierra con tranca |
| Torre de vigía | 250 | El vigía ve 30 m; campana arriba |
| Foso y estacas | - | Frena y daña 15 |
| Trampa de lazo / cepo | un uso | Inmoviliza 4 s / 20 de daño |
| Perro guardián | - | Huele y ladra antes que el vigía |

**Reparar:** con el martillo, por el 30 % del coste original. Los constructores reparan solos tras el asalto.

La campana y la IA de grupo están en «Alarma de la campana» y «Tácticas de escuadrón».

### Contenido
- **Arte:** empalizada, portón, torre, foso, trampas, campana tocando, daños en bloques, bandidos animados, perro.
- **Sonidos (unos 40):** campana de alarma, gritos sin palabras, silbidos de orden, portón, golpes en la puerta, ariete, madera que se rompe, ballesta, ladridos, celebración; música de asalto en 3 fases.
- **Recetas:** las defensas, ballesta (según el tope), vendas, camilla.
- **Criaturas:** bandido, jefa, perro guardián.

### Reutiliza
Combate de la etapa 1, NPC de la etapa 5, bloques, `IA_ENEMIGOS.md` (percepción, pizarra, fichas, forzar puertas) y su simulador.

### Depende de
Etapas 1 y 5.

### Archivos y sistemas
Sistemas: asaltos, estructuras con aguante, campana, táctica de grupo.
Existentes: `enemies/`, `npc/`, `building.gd`, `building_mode.gd`, `combat.gd`, `simulador_ia.html`.
Nuevos: `sandbox/scripts/ai/` (pizarra, fichas, posiciones, roles, moral), `sandbox/scripts/defense/` (asalto, estructuras, trampas, campana), `sandbox/data/asaltos.json`, `sandbox/tests/test_asalto.gd`, `test_escuadron.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 6-A Prototipo de tácticas | `docs/diseno/enemigos/simulador_ia.html` | tácticas probadas en web | nada |
| 6-B Táctica de grupo | `ai/`, `test_escuadron.gd` (toma `pizarra`, `fichas` de `enemies/`) | muro de escudos, posiciones, moral | 6-A |
| 6-C Defensas | `defense/estructuras.gd`, `trampas.gd`, `building.gd`, `building_mode.gd` | piezas, daño, reparar | contrato |
| 6-D Asalto y campana | `defense/asalto.gd`, `campana.gd`, `asaltos.json`, `test_asalto.gd` | aviso, oleada, fin | interfaz de 6-B y 6-C |
| 6-E Arte y audio | carriles de Arte y Audio | bandidos, piezas, sonidos | nada |
| 6-I Integración e interfaz | `world.gd`, `npc/`, `save_store.gd`, `hud.gd` | órdenes, avisos, versión 9 | los demás |

### Hecho cuando
- Prueba: la campana pone a cada rol en su estado y niños y enfermos llegan al refugio.
- Prueba: los escudos se colocan entre enemigos y arqueros; nadie atraviesa muros; no hay fuego amigo.
- Prueba: sin jugadores conectados o en Tranquila no hay asalto; la piedra no recibe daño.
- Prueba: 14 atacantes y 12 aliados dentro del presupuesto.
- Juego: una finca bien preparada gana sin el jugador en primera línea; una sin muros pierde bienes, no la partida.

### Decide o aprueba el propietario
D5 (frecuencia), D6 (dureza y apagarlos), D9 (si los tuyos pueden morir), D1 (si hay ballesta).

### Riesgos
Si los asaltos destruyen mucho, frustran. La IA de grupo puede parecer torpe en pasillos: probar muchas plantas de casa.

### Entrega
`paradice_etapa6.zip` (guardado versión 9).

## Etapa 7. No eres el único

**Tamaño:** L.

### Meta
Otras sociedades viven su vida, recuerdan lo que les haces y puedes aliarte, comerciar o enfrentarte con ellas.

### Cómo se comporta
- **Los Rastrojeros** (diseño en `IA_ENEMIGOS.md`): la Capataz (escudo y espada), el Arquero y la Zurcidora (cura). Talan, minan, acampan, comen, venden. Actitud de -100 a 100: por encima de 40 comercian y ayudan; por debajo de -60 emboscan. No hacen trampas.
- **Otras dos facciones** (propuesta): la Gente del río (pescadores y barcas) y los Grises de la montaña (mineros cerrados, piden trato antes de dejar pasar).
- **Entre ellas y con los pueblos:** pueden aliarse o pelear sin ti. Tus actos con una afectan a las otras.
- **Rivales con nombre:** quien sobreviva a una pelea en la que derribó a alguien gana apodo, marca visible y una respuesta a tu táctica. Puede acabar en tregua.
- **La IA aprende** entre encuentros y olvida poco a poco.
- **Mundo vivo:** caravanas, fiestas de estación, escasez tras sequías, humo de campamentos a lo lejos. Lejos de ti todo se calcula resumido.

### Contenido
- **Arte:** ropa y estandartes por facción, campamentos, carretas, puestos de fiesta.
- **Sonidos (unos 30):** cuernos y silbidos de cada facción, hachas lejanas, carreta, fiesta; un tema por facción.
- **Recetas:** regalos, estandarte propio, tratado.
- **Criaturas:** facciones (personas).

### Reutiliza
NPC de la etapa 5 (los rivales son NPC con metas propias), comercio y reputación, combate en grupo, memoria de la IA.

### Depende de
Etapas 5 y 6.

### Archivos y sistemas
Sistemas: facciones, metas, memoria, caravanas, simulación a distancia.
Existentes: `npc/`, `village/`, `ai/`, `save_store.gd`.
Nuevos: `sandbox/scripts/factions/` (faccion, metas, rivales, memoria, caravanas), `sandbox/data/facciones.json`, `sandbox/tests/test_facciones.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 7-A Metas y campamentos | `factions/metas.gd`, `rivales.gd` | facciones que viven solas | interfaz de `npc/` |
| 7-B Diplomacia y memoria | `factions/faccion.gd`, `memoria.gd`, `facciones.json` | actitud, apodos, olvido | contrato |
| 7-C Caravanas y fiestas | `factions/caravanas.gd`, `village/` | mundo vivo | 7-B |
| 7-D Arte y audio | carriles de Arte y Audio | estandartes, temas | nada |
| 7-I Integración e interfaz | `world.gd`, `save_store.gd`, `ui` | versión 10 | los demás |

### Hecho cuando
- Prueba: los rivales pasan 10 días simulados recogiendo, comiendo y construyendo sin crear objetos de la nada.
- Prueba: la actitud cambia según las tablas y se guarda; la memoria decae.
- Juego: en un año de partida ocurre al menos una alianza o conflicto no planeado que se puede contar.

### Decide o aprueba el propietario
Cuántas facciones; si pueden quitarte recursos cercanos; si hay guerra abierta.

### Riesgos
Un mundo que se mueve solo puede sentirse injusto. Límite: no tocan piedra, no vacían cofres, no actúan contra jugadores desconectados.

### Entrega
`paradice_etapa7.zip` (guardado versión 10).

## Etapa 8. Las grandes metas

**Tamaño:** M.

### Meta
El juego tiene un final al que aspirar: jefes en los biomas, un Gran Proyecto y logros.

### Cómo se comporta
**Jefes** (se buscan, no te persiguen; 3 fases con avisos claros; vida según jugadores):

| Región | Jefe | Arte |
|---|---|---|
| Bosque | Espíritu del bosque (se calma replantando) | Diseño aprobado |
| Montaña | Gólem de piedra | Diseño aprobado |
| Cuevas | Araña madre | Variante de la araña aprobada |
| Nieve | Gran alfa blanco | Variante del lobo |
| Pantano y desierto | Criatura por diseñar | Falta arte y aprobación |
| Mar profundo | Criatura por diseñar | Falta arte y aprobación |

- **Gran Proyecto** (propuesta, D16): «El Gran Faro». Pide una pieza de cada jefe, materiales del tope tecnológico, trabajo de tu pueblo y apoyo de los pueblos. Al encenderlo hay fiesta y créditos; el mundo sigue.
- **Logros** (unos 40): primera noche, primer año, pueblo de 12, asalto sin bajas, paz con los rivales, todos los peces.

### Contenido
- **Arte:** 6 jefes animados, el faro por fases, trofeos, pantalla de logros.
- **Sonidos (unos 45):** voz, ataques y cambio de fase de cada jefe; 6 músicas de jefe y 1 de final.
- **Recetas:** piezas del faro y trofeos.
- **Criaturas:** jefes.

### Reutiliza
Combate, percepción, ruinas y cuevas, misiones.

### Depende de
Etapas 4 y 7.

### Archivos y sistemas
Sistemas: jefes, proyecto, logros, créditos.
Existentes: `enemies/`, `explore/`, `village/`, `combat.gd`.
Nuevos: `sandbox/scripts/goals/` (jefes, proyecto, logros), `sandbox/data/jefes.json`, `logros.json`, `sandbox/ui/achievements_screen.gd`, `sandbox/tests/test_jefes.gd`, `test_logros.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 8-A Jefes | `goals/jefes/` (un archivo por jefe: se reparten), `jefes.json` | 6 combates | interfaz de `enemies/` |
| 8-B Proyecto | `goals/proyecto.gd` | faro por fases | contrato |
| 8-C Logros | `goals/logros.gd`, `logros.json`, `ui/achievements_screen.gd` | 40 logros | señales de los sistemas |
| 8-D Arte y audio | carriles de Arte y Audio | jefes, músicas | nada |
| 8-I Integración | `world.gd`, `save_store.gd` | versión 11 | los demás |

### Hecho cuando
- Prueba: cada jefe se puede vencer solo y en grupo; morir no reinicia el mundo.
- Prueba: el proyecto guarda su avance y no pierde materiales.
- Juego: un grupo llega al final y quiere seguir.

### Decide o aprueba el propietario
D16 (Gran Proyecto) y los diseños de los jefes nuevos.

### Riesgos
Los jefes exigen mucho ajuste. Si piden demasiada recolección, el final se hace lento.

### Entrega
`paradice_etapa8.zip` (guardado versión 11).

## Etapa 9. Pulido y lanzamiento

**Tamaño:** L.

### Meta
Alguien que nunca vio el juego lo instala, aprende solo, juega con amigos sin configurar la red y no pierde su partida.

### Cómo se comporta
- **Tutorial** dentro del juego, saltable.
- **Controles reasignables** (teclado y mando) y avisos fuera del centro de la pantalla.
- **Accesibilidad:** tamaño de texto, alto contraste, rayos sin destellos, subtítulos de sonidos importantes, ayudas de apuntado.
- **Rendimiento:** cumplir el presupuesto en el equipo de referencia.
- **Multijugador seguro:** el anfitrión decide vida, daño, inventario y movimiento; **código de invitación**.
- **Guardado:** varias copias automáticas y recuperación si el archivo se daña.
- **Arte de personajes** mejorado y vistas a 45 grados de lo que hoy no las tiene.
- **Página de la tienda:** nombre final, capturas, video, descripción, requisitos.

### Contenido
- **Arte:** personajes, vistas a 45 grados, iconos, portada.
- **Sonidos (unos 20 y repaso general):** interfaz y mezcla; tema principal.
- **Recetas:** ninguna.
- **Criaturas:** ninguna.

### Reutiliza
Todo lo anterior y las pruebas existentes.

### Depende de
Todas.

### Archivos y sistemas
Sistemas: tutorial, controles, accesibilidad, rendimiento, seguridad de red, guardado.
Existentes: `main.gd`, `world.gd`, `player.gd`, `save_store.gd`, `input_hints.gd`, `sandbox/ui`, `sandbox/pack`.
Nuevos: `sandbox/scripts/tutorial.gd`, `sandbox/scripts/net/`, `sandbox/ui/controls_screen.gd`, `sandbox/tests/test_seguridad.gd`, `test_rendimiento.gd`, `docs/tienda/`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 9-A Red segura | `net/`, `world.gd`, `player.gd`, `main.gd` | autoridad y código | va primero: toca los archivos centrales |
| 9-B Tutorial | `tutorial.gd` | primeros pasos | 9-A |
| 9-C Controles y accesibilidad | `sandbox/ui`, `input_hints.gd` | reasignar, opciones | nada |
| 9-D Rendimiento | mediciones; cambios por sistema de uno en uno | presupuesto cumplido | 9-A |
| 9-E Arte y audio | carriles de Arte y Audio | personajes, mezcla | nada |
| 9-F Tienda | `docs/tienda/` | página | arte |
| 9-G Guardado | `save_store.gd`, `test_guardado.gd` | copias y recuperación | nada |

### Hecho cuando
- Prueba: todas las anteriores en verde; 4 jugadores, 2 horas, sin desincronización ni fugas de memoria.
- Prueba: un cliente modificado no puede darse objetos ni vida.
- Prueba: partidas de cada versión anterior cargan.
- Juego: 3 personas nuevas sobreviven la primera noche sin ayuda.

### Decide o aprueba el propietario
D17 (conexión), nombre final, dónde se vende y precio.

### Riesgos
Jugar por internet con código exige un servidor intermediario (con coste) o que el router lo permita **(supuesto: por decidir)**. Una tienda trae requisitos propios.

### Entrega
`paradice_1.0.zip` (guardado versión 12).

## Reloj del planeta (transversal)

| Unidad | En el juego | Tiempo real | Notas |
|---|---|---|---|
| Hora | 1 h | 1 minuto | |
| Día claro | 06:00 a 20:00 | 14 minutos | La luz amanece de 05:00 a 07:00 |
| Noche | 20:00 a 06:00 | 10 minutos | Coincide con lo que ya usa el audio |
| Día completo | 24 h | 24 minutos | El hambre se vacía en 40 minutos |
| Bloque de clima | 4 h | 4 minutos | 6 por día |
| Estación corta | 5 días | 2 h | Opción al crear el mundo |
| **Estación normal** | **7 días** | **2 h 48 min** | Recomendada |
| Estación larga | 10 días | 4 h | Opción |
| Año normal | 28 días | 11 h 12 min | Primavera, verano, otoño, invierno |

- El mundo empieza el primer día de primavera a las 08:00.
- El reloj solo avanza con alguien en la partida. En solitario, la pausa lo detiene.
- La estación sale del número de día; solo se guardan día y hora.
- El planeta entero comparte estación; el tiempo cambia según el sitio.

## Clima (transversal)

```
despejado <-> nublado -> lluvia <-> tormenta -> nublado
                      -> nieve  <-> ventisca -> nublado
despejado <-> niebla (sobre todo al amanecer)
Sucesos de estación: ola de calor (verano, 2 días), sequía (verano, 3 a 5 días)
```

- Cada 4 horas de juego se sortea el estado de cada región de unos 2 km con la tabla de abajo. Con 40 % de probabilidad se repite el anterior, si la estación lo permite.
- El sorteo sale de la semilla y la hora: todos ven lo mismo. El anfitrión solo envía rayos, incendios y sucesos.
- Antes de tormenta o ventisca hay 30 segundos de aviso.
- El viento es aparte: calma, brisa, fuerte o vendaval. Mueve velas, humo, árboles y lluvia.
- En sequía el pasto se seca, el riego gasta el doble y el fuego se propaga más.
- Los biomas mandan: las cumbres siempre tienen nieve y en el desierto casi no llueve.

**Temperatura base (°C)**

| Zona | Primavera | Verano | Otoño | Invierno |
|---|---|---|---|---|
| Templada (pradera, bosque) | 15 | 25 | 13 | 3 |
| Fría (nieve, taiga) | 2 | 10 | 0 | -12 |
| Seca (desierto, sabana) | 28 | 36 | 27 | 18 |
| Pantano | 20 | 29 | 18 | 9 |
| Costa y mar | 17 | 24 | 16 | 8 |
| Montaña | 6 | 14 | 4 | -8 |

**Probabilidades por bloque (%)**, en este orden: despejado / nublado / lluvia / tormenta / niebla / nieve / ventisca.

| Zona | Primavera | Verano | Otoño | Invierno |
|---|---|---|---|---|
| Templada | 40/25/22/6/7/0/0 | 55/20/10/13/2/0/0 | 30/28/22/6/14/0/0 | 30/28/8/0/9/20/5 |
| Fría | 35/30/8/0/7/17/3 | 45/30/15/4/6/0/0 | 28/34/8/0/10/16/4 | 20/25/0/0/5/32/18 |
| Seca | 80/15/3/2/0/0/0 | 90/7/0/3/0/0/0 | 75/18/4/3/0/0/0 | 70/20/6/2/2/0/0 |
| Pantano | 25/25/25/8/17/0/0 | 35/20/20/15/10/0/0 | 20/25/25/5/25/0/0 | 25/30/20/2/23/0/0 |
| Costa y mar | 40/25/18/7/10/0/0 | 60/20/8/10/2/0/0 | 25/30/20/15/10/0/0 | 25/30/22/13/7/3/0 |
| Montaña | 30/30/15/5/10/8/2 | 45/28/12/10/5/0/0 | 25/30/15/5/10/12/3 | 18/22/0/0/8/32/20 |

## NPC: necesidades, oficios y rutinas (transversal)

**Ficha de una persona** (datos que se guardan):

```json
{"id":"npc_014","nombre":"Vecina de ejemplo","pueblo":"Vado Alto","oficio":"guardia","nivel":2,
 "rasgos":["madrugadora","miedosa al fuego"],"sueldo":6,
 "necesidades":{"hambre":80,"descanso":70,"animo":60,"salud":100,"paga_debida":0},
 "cama":[120,44],"zona":"torre norte","cofre":[118,40],
 "rutina":[["06:00","comer","comedor"],["07:00","trabajar","zona"]],
 "estado":"trabajando","equipo":{"arma":"arco","armadura":"cuero"}}
```

| Necesidad | Baja por | Se cubre con | Si llega a mal |
|---|---|---|---|
| Hambre | el tiempo | 2 comidas al día | trabaja lento; luego enferma |
| Descanso | trabajar, velar | 8 h en cama bajo techo | se duerme en su puesto |
| Salud | golpes, frío, enfermedad | cama, sanador, vendas | herido, caído |
| Paga | cada día | monedas en la caja de sueldos | 3 días sin paga: se marcha |
| Ánimo (0 a 100) | hambre, frío, sin cama, ver caer a alguien | buena comida, fiestas, casa bonita | menos de 25: se niega; 0: se va |

**Estados:** dormir, ir, comer, trabajar, ocio, refugiarse, pelear, herido, caído.

**Prioridad al decidir:** peligro, salud grave, hambre o sueño extremos, clima duro, rutina, ocio.

| Oficio | Qué hace | Necesita |
|---|---|---|
| Agricultor | siembra, riega, cosecha según estación | azada, agua, semillas |
| Leñador | tala y **replanta** | hacha, plantones |
| Minero | trabaja la mina | pico, mina |
| Pastor | alimenta, ordeña, esquila, encierra de noche | forraje, corral |
| Cocinero | cocina para todos | cocina, ingredientes |
| Constructor | repara y levanta planos que marques | materiales, martillo |
| Guardia | patrulla, vigila, pelea | arma, armadura |
| Cazador | trae carne y piel | arco o lanza |
| Comerciante | vende excedentes en el pueblo | mercancía, carreta |
| Sanador | cura y rescata | vendas, tónicos |

**Rasgos** (ejemplos): valiente, prudente, madrugador, noctámbulo, glotón, ordenado, charlatán, manitas. Cambian números pequeños y frases.

**Ejemplo de rutina (guardia de día, primavera)**

| Hora | Actividad |
|---|---|
| 05:45 | Se levanta y se viste |
| 06:00 | Desayuna en el comedor |
| 06:30 | Relevo en la torre |
| 07:00 a 12:00 | Patrulla la empalizada |
| 12:00 | Come |
| 13:00 a 18:00 | Vigila el portón; entrena 1 h |
| 18:00 | Cena |
| 19:00 a 21:00 | Ocio junto a la fogata |
| 21:00 | Duerme |

El juego avisa si ningún turno de vigía cubre de 20:00 a 06:00.

## Alarma de la campana (transversal)

```
Vigía o perro percibe enemigo (vista u oído, con su tiempo de reacción)
  -> corre a la campana (o la toca si está en la torre)
  -> campana: aviso a toda la finca (60 m) y mensaje a los jugadores
  -> cada persona cambia de estado según su rol:
       niños, enfermos, heridos, cocinero -> refugio y tranca
       guardias con escudo -> portón o brecha
       arqueros -> torre o adarve
       sanador -> detrás de la línea
       resto de adultos -> arma del armero, apoyo
       animales -> el pastor los encierra si hay tiempo
  -> combate
  -> 60 s sin enemigos a la vista: fin de alarma, recuento, rescate y reparación
```

Sin vigía no hay campana a tiempo: la gente solo reacciona a lo que ve u oye. Los enemigos pueden intentar silenciar al vigía. El jugador puede tocarla y ordenar: reunir aquí, mantener, replegarse.

## Tácticas de escuadrón (transversal)

La misma IA para aliados y enemigos, ampliando `IA_ENEMIGOS.md`: vista, oído y olfato; pizarra compartida solo al alcance de la voz; reacción de 200 a 450 ms; fichas de ataque; sin leer la vida ni el aguante reales.

| Táctica | Regla |
|---|---|
| Cubrirse | Quien no tiene ficha de ataque busca casilla que corte la línea de tiro |
| Elegir posición | Puntúa casillas: altura, cobertura, línea libre, salida de escape, distancia a aliados (vale para disparar y cuerpo a cuerpo) |
| Muro de escudos | Escudo y armadura delante, hombro con hombro, entre la amenaza y los frágiles |
| Sostener el paso | Portón o brecha: 1 o 2 delante, lanzas detrás, arqueros arriba |
| Concentrar fuego | Se marca la amenaza mayor percibida (jefe, arquero, quien rompe la puerta) |
| Proteger al débil | Si atacan a un herido, el escudero más cercano se interpone |
| Rotar | Con poca vida o aguante pasa atrás y otro ocupa su sitio |
| Rescatar | Si cae alguien, uno cubre y otro lo arrastra |
| Retirada | En orden hacia el refugio, por turnos |
| Moral | Baja al ver caer aliados y verse superados; sube con el jugador cerca y la campana. Con moral baja se repliegan o se rinden |

| Rol aliado | Equipo | Posición | Prioridad |
|---|---|---|---|
| Escudero | espada, escudo, armadura | primera línea | proteger antes que matar |
| Arquero | arco o ballesta | altura y retaguardia | arqueros y rompepuertas |
| Lancero | lanza (2 m) | segunda línea | frenar embestidas y pasos |
| Sanador | vendas, cuchillo | refugio y retaguardia | levantar caídos |
| Vigía | cuerno o campana | torre | ver, avisar, señalar |

Cada táctica se prueba primero en el simulador web y después con pruebas automáticas.

## Árbol tecnológico y tope (transversal)

Sin armas de fuego en ningún nivel.

| Nivel | Nombre | Se consigue | Abre |
|---|---|---|---|
| 0 | Manos | inicio | garrote, recolectar, antorcha de resina |
| 1 | Madera | mesa | herramientas, cabaña, cama, balsa |
| 2 | Piedra | rocas | herramientas duras, lanza, horno, cerámica |
| 3 | Cobre y bronce | fundición | **solo armas y armadura** |
| 4 | Hierro | yunque | herramientas, mejoras de edificios, clavos, vidrio, ladrillo |
| 5 | **Tope** | taller | según la opción elegida |

| Opción de tope (D1) | Incluye | Qué cuesta |
|---|---|---|
| **A. Alta Edad Media (recomendada)** | acero, ballesta, molinos de viento y de agua, vidrio, mecanismos simples (polea, engranaje, puerta levadiza) | Poco contenido nuevo; encaja con el tono rural |
| B. Baja Edad Media y primer Renacimiento | A más imprenta, relojería, balistas, trabuquetes, esclusas y canales | Mucho arte y sistemas; asedios más grandes |
| C. B con automatización | B más cintas, elevadores y riego movidos por agua y viento, sin vapor | El más grande; riesgo de volverse un juego de fábricas |

Se recomienda **A**: ya da molinos y mecanismos que se ven funcionar, mantiene el foco en la gente y el clima, y permite añadir B después sin romper partidas.

## Biblioteca de audio (transversal)

Los sonidos se generan con las recetas de `catalog/sonidos`. Hoy hay 58 sonidos y 3 músicas. Las cifras son sonidos distintos; cada uno con 1 a 8 variaciones.

| Etapa | Sonidos nuevos | Músicas nuevas | Grupos |
|---|---|---|---|
| 1 | 30 | 2 | enemigos, combate, noche |
| 2 | 35 | 4 | clima, estaciones, fuego |
| 3 | 35 | 0 | animales y granja |
| 4 | 45 | 3 | cuevas, mar, montura, barcos |
| 5 | 70 | 3 | murmullos de NPC, vida de pueblo |
| 6 | 40 | 3 | asalto, defensas |
| 7 | 30 | 3 | facciones, fiestas, caravanas |
| 8 | 45 | 7 | jefes y final |
| 9 | 20 | 1 | interfaz, tema principal |
| **Total nuevo** | **350** | **26** | |

- **Meta final:** unos 400 sonidos y 29 músicas.
- **Música que se adapta:** por estación (día y noche), bioma, pueblo, combate, asalto (aviso, choque, final) y jefe, con fundidos.
- **Voces:** murmullos sin palabras, distintos por persona y ánimo.
- **Aprobación:** en cada etapa, una galería para escuchar y marcar lo que no guste. Volumen separado para música, efectos, ambiente y voces.

## Guardado y versiones (transversal)

El guardado actual es la versión 3, con migración desde la 1 y la 2, respaldo y exportación a `.paradice`.

| Versión | Etapa | Añade |
|---|---|---|
| 4 | 1 | reloj, cama, saco de muerte, dificultad |
| 5 | 2 | estación, sucesos de clima, fuego, cultivos |
| 6 | 3 | animales y colmenas |
| 7 | 4 | capas de cueva y mar, monturas, barcos, mapa |
| 8 | 5 | NPC, pueblos, monedas, reputación, misiones |
| 9 | 6 | defensas y su daño, estado de asaltos |
| 10 | 7 | facciones, actitudes, memoria de la IA |
| 11 | 8 | jefes, proyecto, logros |
| 12 | 9 | ajustes finales |

Reglas: antes de migrar se hace copia; cada versión tiene una prueba con una partida de ejemplo guardada; un juego viejo no abre una versión más nueva sin avisar. El **generador de mundo** tiene su propio número (hoy 2): el 3 llega en la etapa 4 y los mundos existentes conservan el suyo.

## Rendimiento (transversal)

Equipo de referencia **(supuesto)**: PC con Windows de gama media, 1920 x 1080. Falta saber cuál usa el propietario.

| Elemento | Presupuesto |
|---|---|
| Fotogramas | 60 por segundo (16,6 ms) |
| IA de enemigos y NPC en el anfitrión | menos de 2 ms de media, 4 ms en asalto |
| Clima y partículas | menos de 1,5 ms; 2 000 partículas |
| Enemigos en detalle completo | 16 (40 en reducido) |
| NPC contratados en detalle completo | 12 |
| Fuego | 30 casillas |
| Memoria | menos de 1 GB |
| Descarga | menos de 200 MB (hoy unos 37 MB de arte y 12 MB de audio) |
| Red | menos de 50 kB/s por cliente |

Lejos del jugador la IA piensa menos veces y a más de 60 m se calcula resumida.

## Multijugador: quién manda (transversal)

| Cosa | Hoy | Objetivo |
|---|---|---|
| Recoger, fabricar, construir | decide el anfitrión | igual |
| Posición | la envía cada cliente | el anfitrión la comprueba (etapa 9) |
| Vida, rodar, escudo | las lleva cada cliente | etapa 1: el cliente resuelve y devuelve el resultado; etapa 9: decide el anfitrión |
| Reloj, clima, fuego | no existen | anfitrión y semilla |
| Enemigos, animales, NPC, asaltos | no existen | solo el anfitrión simula |

Quien se une tarde recibe todo el estado. Nada dañino (asaltos, fuego, muerte de animales) afecta a las cosas de quien no está conectado.

## Cómo se prueba (transversal)

1. **Pruebas automáticas sin pantalla** en `sandbox/tests` (hoy: `test_smoke_solo`, `test_multiplayer`, `test_worldgen`, `test_mundo`, `test_fisica`, `test_guardado`, `test_movimientos`, `test_construccion`, `test_economia`, `test_ui`, `test_mando`, `test_audio`). Cada etapa añade las suyas, con semilla fija.
2. **Simuladores:** economía (`docs/diseno/sim_economia.py`) e IA (`simulador_ia.html`), ampliados con estaciones, sueldos y tácticas.
3. **Ayudas de prueba (F3):** se amplían para saltar de hora y estación, forzar clima, lanzar un asalto, crear animales y NPC y ajustar la recolección. Solo las usa el anfitrión.
4. **Capturas** automáticas revisadas en cada entrega.
5. **Lista de juego** para el propietario: 5 a 10 cosas que probar en cada zip.
6. Se conserva el registro de economía (`economia_log.txt`) para ajustar con datos.

Una etapa termina cuando sus pruebas pasan, las anteriores siguen pasando y el propietario la jugó. No se compila en GitHub sin su permiso.

## Decisiones pendientes del propietario

Marca tu respuesta en `docs/plan/plan_juego_completo.html` y usa «Copiar mis respuestas».

### D1. ¿Hasta dónde llega la tecnología?
- [recomendada] A: alta Edad Media (acero, ballesta, molinos, mecanismos simples)
- B: añade imprenta, relojería, balistas, trabuquetes y esclusas
- C: B más automatización con agua y viento
Por qué: A es la más pequeña y ya tiene máquinas visibles; B se puede añadir después.

### D2. ¿Cuánto dura cada estación?
- 5 días (2 horas reales)
- [recomendada] 7 días (2 h 48 min)
- 10 días (4 horas)
Por qué: con 7 se ve un año en unas 11 horas; se podrá elegir al crear el mundo.

### D3. ¿Cuánto dura un día?
- 18 minutos
- [recomendada] 24 minutos (14 de luz, 10 de noche)
- 40 minutos
Por qué: 1 hora de juego es 1 minuto y la noche no se hace larga.

### D4. ¿Qué pierdes al morir?
- Nada, solo vuelves a la cama
- [recomendada] Lo de la mochila queda en un saco; conservas lo equipado y la barra rápida
- Todo queda en el saco
Por qué: duele lo justo y se puede recuperar.

### D5. ¿Cada cuánto hay asaltos?
- Raros: cada 10 a 14 días
- [recomendada] Cada 5 a 8 días, el primero después del día 7, avisados un día antes
- Frecuentes: cada 3 a 4 días
Por qué: da tiempo a reparar y prepararse.

### D6. ¿Qué dureza, y se pueden apagar los asaltos?
- [recomendada] Tres modos (Tranquila, Normal, Dura) y los asaltos se pueden apagar en cualquiera
- Tres modos, sin poder apagar los asaltos en Normal y Dura
- Una sola dureza
Por qué: cada grupo juega a su gusto y la dureza nunca sube vida o daño a escondidas.

### D7. ¿Cómo se paga a los NPC?
- Solo comida y cama
- [recomendada] Comida, cama y sueldo diario en monedas (4 a 10 según nivel)
- Parte de lo que producen
Por qué: da sentido al comercio y un límite natural al tamaño del pueblo.

### D8. ¿Cuántas personas puedes contratar?
- 6
- [recomendada] 12 por mundo
- 20 (hay que medir el rendimiento)
Por qué: 12 ya es un pueblo y cabe en el presupuesto.

### D9. ¿Tu gente puede morir para siempre?
- No: caen heridos y se recuperan en cama
- [recomendada] En Normal se recuperan; en Dura mueren si nadie los rescata en 60 segundos
- Sí, siempre
Por qué: el riesgo real queda para quien lo pide.

### D10. ¿El rayo puede quemar tu casa?
- [recomendada] Sí, solo paja y madera, con tope, pararrayos y nunca si no estás conectado
- Solo quema árboles y campo
- No hay incendios
Por qué: enseña a construir mejor sin arrasar.

### D11. ¿El invierno detiene el huerto?
- [recomendada] Sí al aire libre; con invernadero produce la mitad
- Produce la mitad sin invernadero
- El huerto no cambia (8 por minuto todo el año)
Por qué: obliga a guardar comida. Cambia la cifra de 8 por minuto que ya decidiste, por eso se pregunta.

### D12. ¿Qué pasa al ahogarte?
- [recomendada] Despiertas en el bote o la playa; lo de la mochila queda en un saco en el fondo
- Solo vuelves a la superficie
- Como cualquier muerte: reapareces en la cama
Por qué: coherente con la muerte en tierra, sin ser cruel.

### D13. ¿Los depredadores del mar hacen daño?
- [recomendada] Sí en Normal y Dura; en Tranquila solo estorban
- Siempre solo estorban
- Siempre hacen daño
Por qué: sigue la misma regla que en tierra.

### D14. ¿Con qué enemigos empezamos?
- [recomendada] Limo de bosque, jabalí y lobo
- Solo animales (jabalí, lobo, víbora)
- Fantasía (limos, hongo, fuego fatuo)
Por qué: el limo enseña sin asustar y el lobo da miedo de noche.

### D15. ¿Los mundos que ya tienes reciben cuevas, ruinas y pueblos?
- [recomendada] No: solo mundos nuevos
- Sí, donde no haya cambios tuyos (puede aparecer algo en un sitio ya visitado)
Por qué: protege tus partidas y es igual que la regla de reaparición.

### D16. ¿Cuál es el Gran Proyecto?
- [recomendada] El Gran Faro
- La Gran Campana del pueblo
- Un barco para buscar otras tierras
Por qué: se ve de lejos y junta jefes, pueblo y comercio.

### D17. ¿Cómo se unen tus amigos por internet?
- [recomendada] Código de invitación (puede requerir un servidor intermediario con coste)
- Solo dirección IP, como hoy
- A través de la tienda donde se publique
Por qué: es lo más fácil para jugar; el coste se revisa en la etapa 9.

### D18. ¿Seguimos el orden de etapas?
- [recomendada] Sí, empezar la etapa 1 con este orden
- Adelantar la granja antes que las estaciones
- Adelantar pueblos y NPC
Por qué: cada etapa usa lo de la anterior.
