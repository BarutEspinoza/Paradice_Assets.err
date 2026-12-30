# Paradice: plan del juego completo

Plan maestro por etapas. Los números son puntos de partida para ajustar jugando. No hay fechas: cada etapa tiene un tamaño relativo (S, M, L, XL). Lo marcado como **(supuesto)** no está comprobado ni decidido. Las rutas son relativas a la raíz del repositorio.

## Visión

Paradice es un juego de supervivencia y construcción en 3/4 con píxeles, para jugar solo o hasta 4 personas. Empiezas sin nada, sobrevives a tu primera noche, levantas una casa, crías animales, exploras, contratas gente y conviertes un claro del bosque en un pueblo que sabe defenderse y que, con el tiempo, puede llegar a ser un reino que viaja por el cielo.

No tiene historia escrita. La historia la hacen el mundo y la gente que vive en él.

## El pilar: «No eres el único que juega en este mundo»

Es la propuesta para que Paradice se distinga. En la mayoría de juegos parecidos el mundo espera a que llegues. Aquí no:

- **Sociedades rivales** (los Rastrojeros) talan, minan, acampan, comen y comercian con las mismas reglas que tú. Pueden ser vecinos, socios o enemigos según cómo los trates.
- **Tu propio pueblo** lo forman personas con nombre, oficio, horario, hambre, cansancio y carácter.
- **Los pueblos y reinos del mundo** tienen mercado, trabajo que ofrecer, gente sin empleo, ejércitos, noticias y memoria de lo que hiciste. También pueden asaltarte y asaltarse entre ellos.
- **Un planeta con estaciones** que no se detiene: lo que sembraste en primavera importa en invierno.
- **Nadie hace trampas.** Aliados y enemigos solo saben lo que ven y oyen.

## El ciclo del juego

1. **De día:** recolectar, cultivar, construir, explorar, comerciar.
2. **Al atardecer:** volver, encender luces, repartir turnos.
3. **De noche:** defender, descansar o arriesgarse fuera.
4. **Cada estación:** prepararse para la siguiente (comida, abrigo, forraje).
5. **A largo plazo:** hacer crecer el pueblo, subir de tecnología hasta el tope, bajar hasta el Corazón del mundo, viajar entre reinos, vencer a los grandes jefes y terminar el Gran Proyecto.

## Novedades: aprobado y propuesto

**Ya aprobado por el propietario** (integrado en las etapas):

| Tema | Qué cambia | Etapa |
|---|---|---|
| Minería por capas | 5 capas bajo el mundo, simas, pozos, cuerdas, escaleras y montacargas | 4 |
| Faro y campana juntos | Campanario de vigía, después torre de piedra y al final el Gran Faro | 6 y 9 |
| Viaje aéreo | Globos de 3 tamaños y dirigible con tripulación y carga | 8 (nueva) |
| Población | Sin tope fijo; mantenerla es el reto | 5 |
| Ejército propio | Unas 20 unidades, murallas y asaltos tuyos | 6 |
| Gaceta | Noticias por temporada y lista de proscritos | 5 y 6 |
| Rivales | Pueblos y reinos asaltan, a ti y entre ellos | 7 y 8 |

**Propuestas nuevas, pendientes de tu respuesta** (se marcan como «propuesta» con su número de decisión):

| Propuesta | Decisiones |
|---|---|
| Mundo mucho más grande con biomas gigantescos | D19, D15 |
| Aldea, pueblo, ciudad y reino | D26 |
| Motivos para viajar lejos y hemisferios | D20, D24 |
| Viaje con rumbo y tiempo acelerado | D21, D22, D23 |
| Brújula sin coordenadas | D25 |

## Estado real de hoy

Repositorio del juego, rama de trabajo actual. Esta tabla sale de leer el código, los datos y la documentación. **Las pruebas no se ejecutaron al escribir el plan:** «cubierto por» indica qué prueba trata el tema, no que hoy pase.

### Ya funciona en el juego

| Qué | Dónde | Cubierto por |
|---|---|---|
| Mundo redondo de 62,5 km de radio (1 casilla = 1 m, 24 píxeles por metro), regiones de 1,5 a 1,9 km, mar de unos 4,5 km, ríos y lagos; generadores v1 y v2 | `sandbox/scripts/worldgen.gd`, `ground.gd`, `chunk_builder.gd` | `test_worldgen.gd`, `test_mundo.gd` |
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

El minimapa muestra hoy las coordenadas (por ejemplo «X -92 · Z -272 · N»).

No existe nada todavía de: minería por capas, clima, estaciones, NPC, pueblos, asaltos, facciones, jefes, tutorial.

Nota de coherencia: `docs/diseno/ECONOMIA.md` conserva textos anteriores (hambre suave, mejoras con bronce, producción más alta). Mandan las decisiones posteriores del propietario (`docs/orquestacion/DECISIONES_PROPIETARIO.md`) y `sandbox/data`: hambre dura, edificios a 8 por minuto, mejoras con hierro y bronce solo para armas y armadura.

## Las etapas de un vistazo

| Etapa | Nombre | Tamaño | Depende de | Termina en |
|---|---|---|---|---|
| 1 | Sobrevivir la primera noche | L | Lo actual | paradice_etapa1.zip |
| 2 | Las estaciones y el cielo | L | 1 | paradice_etapa2.zip |
| 3 | La granja viva | L | 1, 2 | paradice_etapa3.zip |
| 4 | Más allá del claro (capas y mar) | XL | 1, 2, 3 | paradice_etapa4.zip |
| 5 | El pueblo | XL | 3, 4 | paradice_etapa5.zip |
| 6 | Defender y asaltar | XL | 1, 5 | paradice_etapa6.zip |
| 7 | No eres el único | L | 5, 6 | paradice_etapa7.zip |
| 8 | El cielo (nueva) | XL | 4, 5, 6, 7 | paradice_etapa8.zip |
| 9 | Las grandes metas | M | 4, 7, 8 | paradice_etapa9.zip |
| 10 | Pulido y lanzamiento | L | Todas | paradice_1.0.zip |

Cada etapa termina en algo que se puede jugar. Cada entrega incluye el zip de actualización para superponer y además un zip completo por si la copia anterior se estropea. Las etapas XL se entregan en dos partes (A y B).

**Orden crítico:** el generador de mundo nuevo (v3) se diseña completo antes de la etapa 4, porque capas, reinos, recursos de cada región, hemisferios y sitios de pueblos salen de él y un mundo ya creado no cambia después. Por eso D15, D19, D20 y D24 conviene responderlas antes de la etapa 4, y D20 antes de la etapa 2.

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
El reloj, las tablas de probabilidad y la máquina de estados están en las secciones transversales «Reloj del planeta» y «Clima». La estación se pide siempre como «estación en este lugar, este día» (propuesta, D20): así los hemisferios se activan en los mundos v3 sin rehacer nada, y los mundos actuales tienen una sola estación. Los efectos:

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

**Tamaño:** XL. Entrega A (mundo nuevo, minería por capas, cuevas, ruinas, monturas) y entrega B (mar, buceo, barcos).

### Meta
Bajas capa por capa bajo tus pies, viajas lejos a caballo o en barco, entras en ruinas y fondos del mar, y vuelves con cosas que no hay cerca de casa.

### Cómo se comporta

**Capas bajo el mundo.** Cada punto del mapa tiene debajo otras capas, en las mismas posiciones.

| Capa | Nombre | Cómo es | Pico mínimo |
|---|---|---|---|
| 0 | Superficie | el mundo de siempre | madera o piedra |
| 1 | Subsuelo | túneles cortos, raíces, agua | piedra |
| 2 | Cavernas | salas grandes, lagos, murciélagos | hierro |
| 3 | Profundo | oscuridad total, peligro alto | acero |
| 4 | Corazón | calor, lava, muy pocas vetas valiosas | acero |

**Reparto de vetas (%) por capa.** Cada columna suma 100. Carbón, cobre y hierro están en todas; cada capa añade algo más raro. Números de partida.

| Mineral | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| Carbón | 55 | 30 | 22 | 15 | 10 |
| Cobre | 40 | 25 | 15 | 10 | 8 |
| Hierro | 5 | 30 | 24 | 18 | 14 |
| Estaño | - | 15 | 9 | 7 | 5 |
| Plata | - | - | 12 | 9 | 7 |
| Cuarzo | - | - | 10 | 8 | 6 |
| Azufre | - | - | 8 | 7 | 6 |
| Oro | - | - | - | 9 | 9 |
| Amatista | - | - | - | 7 | 7 |
| Esmeralda | - | - | - | 4 | 6 |
| Obsidiana | - | - | - | 6 | 7 |
| Rubí | - | - | - | - | 6 |
| Zafiro | - | - | - | - | 6 |
| Mineral único del mundo (uno distinto según la semilla) | - | - | - | - | 3 |

Con la propuesta de recursos por región (D24), el estaño solo aparece bajo uno de los reinos y el hueco de los demás se reparte entre carbón y cobre.

**Picos y bajada.** El pico solo sirve para minar: uno mejor rompe roca más dura, pero **ningún pico atraviesa el suelo de una capa**. Se baja así:

| Medio | Desde cuándo | Cómo |
|---|---|---|
| Simas naturales | desde el inicio | agujeros de varios tamaños que ya existen |
| Pozo de mina con taladro de tornillo | con hierro | barrena movida a mano o por un buey; lenta y segura |
| Carga de minería (pólvora) | con azufre, capa 2 | abre suelos duros de golpe. La pólvora es **solo para minar**: nunca armas de fuego |

| Tamaño del agujero | Se baja y sube con | Qué pasa por él |
|---|---|---|
| 1 x 1 | cuerda o rapel; para subir hace falta un anclaje arriba | una persona |
| 2 x 2 | escalera de mano | personas con mochila |
| 3 x 3 o más | montacargas con torno | carretas, cofres y animales |

Un pozo se puede ensanchar con más trabajo.

**Primera misión.** En la primera aldea un viejo minero te da una **vara de zahorí** que apunta a la sima más cercana y dice lo rico que es el subsuelo de ese lugar. La misión: traer hierro de la capa 1. Enseña a bajar, iluminar, minar y volver a subir. Hasta la etapa 5 el minero es un personaje fijo en un campamento junto al inicio.

**Lo demás**
- **Cuevas:** son las capas subterráneas, generadas por la semilla; también se entra por montañas y acantilados. Siempre oscuras. Murciélagos, araña gigante, esqueletos. Sin estaciones ni rayos dentro.
- **Ruinas:** salas hechas a mano y colocadas por la semilla, con cofres, planos, un acertijo simple y un guardián (armadura maldita).
- **Monturas:** caballo domado con 3 manzanas o forraje enriquecido **(supuesto)**; anda a 4 y galopa a 10 m/s con su propio aguante; alforjas de 8 huecos; no entra en casas ni cuevas (sí baja en montacargas); si le pegan huye. Un silbido lo llama a menos de 100 m.
- **Barcos:** balsa (6 de carga, se vuelca en tormenta), canoa (4), bote de remos (12), velero (30, depende del viento). Sin ancla derivan. El velero estrena el viaje con rumbo y tiempo acelerado (propuesta, D21 a D23).
- **Mar y buceo, opción A (decidida):** profundidades en el mismo sitio. 0 superficie; 1 arrecife (2 a 6 m); 2 algas y azul (8 a 25 m); 3 abismo y cuevas. El **oxígeno** es una barra aparte: 15 s sin equipo, 30 con snorkel, 60 con máscara y aletas, sin límite con escafandra y manguera al bote (12 casillas). Sin oxígeno pierdes 5 de vida por segundo.
- **Peligros del mar:** medusas, raya, pez globo, tiburón (ronda; embiste si llevas pescado crudo; el arpón lo ahuyenta).
- **Brújula y mapa** (propuesta, D25): se quitan las coordenadas bajo el minimapa. El mapa solo muestra lo descubierto; marcas propias; las botellas con mapa señalan pecios. Detalle en «Viajar».

**Mundo nuevo (generador v3).** Solo para mundos creados desde esta etapa (D15); los actuales conservan su generador y su terreno. El v3 reúne: capas, simas y ruinas, sitios de pueblos y, si se aprueban, el mundo grande con reinos (D19), recursos por región (D24) y hemisferios (D20). Detalle en «Mundo grande y reinos».

### Contenido
- **Arte:** 4 capas subterráneas, vetas de 14 minerales, simas, cuerdas, escaleras, montacargas, taladro, ruinas, arrecife, algas y pecios, 20 peces ya hechos, caballo con montura, 5 barcos, equipo de buceo, jugador colgado, buceando y montado.
- **Sonidos (unos 55):** cueva (goteo, eco), pico en cada roca, cuerda, torno, taladro, derrumbe, carga de minería, bajo el agua, burbujas, remos, vela, casco, galope, murciélagos, araña, huesos; músicas de cueva, mar y ruinas.
- **Recetas:** cuerda, anclaje, escalera, montacargas, taladro de tornillo, carga de minería, vara de zahorí, brújula, snorkel, máscara, aletas, escafandra, farol estanco, arpón, silla de montar, alforjas, balsa, canoa, bote, velero. El diseño del mar pedía bronce para escafandra y farol; se proponen de **hierro** para respetar «bronce solo para armas y armadura».
- **Criaturas:** peces, medusa, tortuga, raya, pulpo, tiburón, murciélagos, araña, esqueleto, armadura maldita, oso.

### Reutiliza
`docs/diseno/mar/MAR.md`, `docs/ux/MUNDO.md`, origen flotante y carga por trozos de `world.gd`, mar con profundidad del generador actual, 20 peces, caballo aprobado, vehículos de `catalog/entries/vehiculos`, caña de pescar, clima.

### Depende de
Etapas 1, 2 y 3.

### Archivos y sistemas
Sistemas: generador v3, capas, minería y bajada, brújula y mapa, oxígeno, monturas, barcos, pesca.
Existentes: `worldgen.gd`, `chunk_builder.gd`, `ground.gd`, `movement.gd`, `world.gd`, `ui/minimap.gd`, `catalog`, `sandbox/pack`.
Nuevos: `sandbox/scripts/explore/` (capas, mineria, ruinas, buceo, montura, barco, pesca, mapa), `sandbox/data/minerales.json`, `sandbox/data/ruinas/`, `sandbox/tests/test_mundo3.gd`, `test_capas.gd`, `test_buceo.gd`, `test_monturas.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 4-0 Generador v3 | `worldgen.gd`, `chunk_builder.gd`, `ground.gd`, `test_mundo3.gd` | capas, simas, sitios, mundo grande | decisiones D15, D19, D20, D24; va primero |
| 4A-1 Minería y bajada | `explore/capas.gd`, `mineria.gd`, `minerales.json`, `test_capas.gd` | vetas, picos, taladro, cuerdas, montacargas, misión | interfaz de capas de 4-0 |
| 4A-2 Cuevas y ruinas | `explore/ruinas.gd`, `data/ruinas/` | interiores y guardianes | interfaz de capas de 4-0 |
| 4A-3 Monturas | `explore/montura.gd` | caballo | enganche en `movement.gd` |
| 4A-4 Brújula y mapa | `ui/minimap.gd`, `explore/mapa.gd` | brújula, mapa descubierto | interfaz de 4-0 |
| 4B-1 Mar y buceo | `explore/buceo.gd`, `pesca.gd` | oxígeno, peligros | interfaz de 4-0 |
| 4B-2 Barcos | `explore/barco.gd` | 4 barcos y rumbo | enganche en `movement.gd` |
| 4-E Arte | `engine`, `catalog`, `sandbox/pack` | todo lo visual | nada |
| 4-F Audio | carril de Audio | sonidos | lista de criaturas |
| 4-I Integración e interfaz | `world.gd`, `player.gd`, `movement.gd`, `save_store.gd`, `hud.gd` | versión 7 | los demás |

### Hecho cuando
- Prueba: mundo v3 determinista; los mundos v1 y v2 quedan idénticos.
- Prueba: cada capa reparte las vetas según la tabla; ningún pico atraviesa el suelo de una capa.
- Prueba: según el tamaño del agujero solo pasa lo que dice la tabla y nadie queda atrapado sin forma de subir o reaparecer.
- Prueba: el oxígeno gasta y se recupera según el equipo; nunca apareces dentro de una pared al subir.
- Prueba: caballo, barcos y montacargas se guardan con su carga y no se duplican con dos jugadores.
- Juego: desde el inicio se llega a una sima y a la costa en menos de 5 a 10 minutos, y un jugador nuevo completa la misión del hierro sin ayuda.

### Decide o aprueba el propietario
D12 (ahogarse), D13 (depredadores del mar), D15, D19, D20, D24, D25. Aprueba el aspecto de capas y fondos.

### Riesgos
Es la etapa con más contenido nuevo. Las capas pueden desorientar. El generador v3 no se puede corregir en mundos ya creados: hace falta probar muchas semillas antes de entregar. Dos personas en un barco es delicado en red.

### Entrega
`paradice_etapa4.zip` (guardado versión 7).

## Etapa 5. El pueblo

**Tamaño:** XL. Entrega A (pueblos, comercio, contratar) y entrega B (rutinas, misiones, reputación).

### Meta
Visitas pueblos, comercias, contratas personas, las llevas a tu finca y la ves funcionar como una aldea con horarios.

### Cómo se comporta
- **Pueblos:** aldeas (6 a 10 casas) y pueblos (15 a 25) con plaza, mercado, taberna y gaceta. El primero queda a menos de 600 m del inicio. Sus habitantes duermen, trabajan y se reúnen por la tarde. Las categorías mayores están en «Aldea, pueblo, ciudad y reino».
- **Gaceta:** tablón de noticias que construyes en tu plaza; cada pueblo tiene el suyo. Sale una edición nueva cada estación: quién asaltó a quién, qué escasea y sus precios, ferias y caravanas, recompensas y encargos con plazo.
- **Población sin tope fijo** (aprobado): el límite es poder mantenerla. Cada persona pide casa, comida, paga, comodidad y seguridad. **Casa propia:** mejor ánimo, cuesta más. **Barraca:** dormitorio para varios, barata, peor ánimo. Hacinamiento, hambre o paga atrasada bajan el ánimo: trabajan peor y algunos se van. Lejos de ti se calculan de forma resumida.
- **Comercio:** aparece la moneda. Se vende a la mitad de lo que se compra. Cada pueblo tiene existencias limitadas que se reponen cada 2 días; en invierno sube la comida. Si vendes mucho de lo mismo baja su precio. Entre reinos los precios son distintos (propuesta, D24). Un cartógrafo vende y dibuja mapas.
- **Reputación** por pueblo, de -100 a 100. Sube con misiones, comercio y defensa; baja con robos y violencia. Desbloquea mejores precios (25), trabajadores expertos (50) y aliados en un asalto (75).
- **Misiones:** entregar, escoltar una caravana, cazar lobos, reparar, rescatar, encontrar una medicina. Salen del estado del mundo.
- **Contratar:** en la taberna hay gente buscando empleo, con nombre, aspecto, oficio (nivel 1 a 3), dos rasgos, sueldo y necesidades. Necesitas una cama libre en casa o barraca. Te acompaña o llega al día siguiente.
- **Trabajar:** asignas oficio, horario y zona (con estacas marcas el área). Toman herramientas y comida de tus cofres y dejan lo producido donde indiques. Detalle en «NPC: necesidades, oficios y rutinas».
- **Producción moderada:** un leñador da unos 3 troncos por minuto y **replanta**; un minero trabaja en tu mina (las vetas no vuelven).
- **IA diaria:** van por caminos, abren y cierran puertas, se refugian de la lluvia fuerte, buscan fuego con frío, se quejan si falta algo y se van si el ánimo se hunde.

### Contenido
- **Arte:** edificios de pueblo con los bloques, casas, barracas, mercado, gaceta, carteles; personas con ropa por oficio y estación, niños y ancianos; animaciones de trabajar, sentarse, dormir, charlar.
- **Sonidos (unos 70):** murmullos sin palabras (6 voces con saludo, duda, alegría, queja, miedo), mercado, taberna, yunque lejano, pasos interiores, monedas, campana de la hora; músicas de pueblo (día, noche, fiesta).
- **Recetas:** gaceta, estaca de zona, cartel de oficio, camas y mesas de barraca, comedor.
- **Criaturas:** personas, perro y gato.

### Reutiliza
Arquetipo `persona`, perro y gato del pack, bloques y detección de hogar, recetas y estaciones, percepción de la etapa 1, reloj.

### Depende de
Etapas 3 y 4 (generador 3 con sitios de pueblo).

### Archivos y sistemas
Sistemas: pueblos, comercio, gaceta, reputación, misiones, población y vivienda, NPC, rutas, rutinas.
Existentes: `building.gd`, `eco.gd`, `inv.gd`, `worldgen.gd` (solo lectura de sitios), `sandbox/pack/characters`.
Nuevos: `sandbox/scripts/npc/` (persona, necesidades, rutina, ruta, oficios), `sandbox/scripts/village/` (pueblo, comercio, reputacion, misiones, gaceta), `sandbox/data/npc.json`, `pueblos.json`, `sandbox/ui/trade_screen.gd`, `npc_screen.gd`, `sandbox/tests/test_npc.gd`, `test_comercio.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 5-A Mente de NPC | `npc/necesidades.gd`, `rutina.gd`, `persona.gd`, `npc.json` | necesidades y horarios | contrato |
| 5-B Rutas y oficios | `npc/ruta.gd`, `npc/oficios/` | caminar sin atascos, trabajar | contrato con 5-A |
| 5-C Pueblos y comercio | `village/`, `pueblos.json`, `test_comercio.gd` | pueblos, moneda, reputación, misiones, gaceta | sitios de 4-0 |
| 5-D Arte | carril de Arte | ropa, mercado, animaciones | nada |
| 5-E Audio | carril de Audio | murmullos y pueblo | nada |
| 5-F Interfaz | `sandbox/ui`, `hud.gd` | comprar, contratar, horarios | datos de 5-A y 5-C |
| 5-I Integración | `world.gd`, `inv.gd`, `eco.gd`, `save_store.gd` | cofres, red, versión 8 | 5-A, 5-B, 5-C |

### Hecho cuando
- Prueba: comprar y vender nunca duplica objetos ni deja monedas negativas, con 2 jugadores a la vez.
- Prueba: un NPC cumple su horario un día entero sin atascarse; si falta herramienta o comida, lo dice.
- Prueba: 12 NPC cerca y 60 lejos (resumidos) no pasan del presupuesto de rendimiento.
- Prueba: sin casa, comida o paga el ánimo baja y alguien termina por irse; con todo cubierto se queda.
- Prueba: la gaceta saca una edición por estación con hechos que ocurrieron de verdad.
- Juego: al volver de una expedición hay trabajo hecho y se entiende a simple vista quién hace qué.

### Decide o aprueba el propietario
D7 (sueldos), D9 (muerte de NPC). Aprueba el aspecto de los pueblos.

### Riesgos
Es la etapa más difícil de programar. Las rutas atascadas rompen la ilusión. Si producen demasiado, el jugador sobra.

### Entrega
`paradice_etapa5.zip` (guardado versión 8).

## Etapa 6. Defender y asaltar

**Tamaño:** XL. Entrega A (defensas, campana, asaltos que recibes) y entrega B (milicia, tus asaltos, proscritos).

### Meta
Fortificas tu finca, suena la campana y tu gente pelea como un grupo de verdad; y cuando quieras, sales con tu propio ejército.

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
| Campanario de vigía (primer paso de la torre) | 250 | El vigía ve 30 m; la campana de alarma va arriba |
| Torre de piedra (segundo paso) | No se rompe | Ve 50 m; arqueros; base del futuro Gran Faro |
| Foso y estacas | - | Frena y daña 15 |
| Trampa de lazo / cepo | un uso | Inmoviliza 4 s / 20 de daño |
| Perro guardián | - | Huele y ladra antes que el vigía |

**Reparar:** con el martillo, por el 30 % del coste original. Los constructores reparan solos tras el asalto.

**Milicia propia** (aprobado): hasta unas 20 unidades. Se entrenan en un **cuartel** y se equipan desde tu armería (lo que no fabriques, no lo llevan). Usan la IA de escuadrón: muro de escudos, arqueros cubiertos y rescate de heridos. Comen y cobran como los demás.

**Tus asaltos.** Puedes asaltar fincas, campamentos y pueblos: eliges tropa y equipo, viajas, peleas y vuelves con lo que puedan cargar.

| Objetivo | Consecuencia |
|---|---|
| Inocente | pierdes reputación con **todos** y la gaceta te marca proscrito 1 a 2 estaciones |
| Marcado proscrito en la gaceta | sin castigo; ganas recompensa y fama |

Estar proscrito sube los precios, cierra contratos y atrae cazarrecompensas. Propuesta de reglas: no se daña a niños ni a quien se rinde, se roba como máximo un 20 % y nunca se asalta a un jugador desconectado.

La campana y la IA de grupo están en «Alarma de la campana» y «Tácticas de escuadrón».

### Contenido
- **Arte:** cuartel, armero, soldados con tu estandarte, empalizada, muralla, portón, campanario, torre de piedra, foso, trampas, campana tocando, daños en bloques, bandidos animados, perro.
- **Sonidos (unos 40):** campana de alarma, gritos sin palabras, silbidos de orden, portón, golpes en la puerta, ariete, madera que se rompe, ballesta, ladridos, celebración; música de asalto en 3 fases.
- **Recetas:** las defensas, cuartel, armero, ballesta (según el tope), vendas, camilla.
- **Criaturas:** bandido, jefa, perro guardián, soldado.

### Reutiliza
Combate de la etapa 1, NPC de la etapa 5, bloques, `IA_ENEMIGOS.md` (percepción, pizarra, fichas, forzar puertas) y su simulador.

### Depende de
Etapas 1 y 5.

### Archivos y sistemas
Sistemas: asaltos en los dos sentidos, estructuras con aguante, campana, táctica de grupo, milicia, proscritos.
Existentes: `enemies/`, `npc/`, `building.gd`, `building_mode.gd`, `combat.gd`, `simulador_ia.html`.
Nuevos: `sandbox/scripts/ai/` (pizarra, fichas, posiciones, roles, moral), `sandbox/scripts/defense/` (asalto, estructuras, trampas, campana, milicia, expedicion), `sandbox/data/asaltos.json`, `sandbox/tests/test_asalto.gd`, `test_escuadron.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 6-A Prototipo de tácticas | `docs/diseno/enemigos/simulador_ia.html` | tácticas probadas en web | nada |
| 6-B Táctica de grupo | `ai/`, `test_escuadron.gd` (toma `pizarra`, `fichas` de `enemies/`) | muro de escudos, posiciones, moral | 6-A |
| 6-C Defensas | `defense/estructuras.gd`, `trampas.gd`, `building.gd`, `building_mode.gd` | piezas, daño, reparar | contrato |
| 6-D Asalto y campana | `defense/asalto.gd`, `campana.gd`, `asaltos.json`, `test_asalto.gd` | aviso, oleada, fin | interfaz de 6-B y 6-C |
| 6-E Arte y audio | carriles de Arte y Audio | bandidos, piezas, sonidos | nada |
| 6-G Milicia y expediciones | `defense/milicia.gd`, `expedicion.gd`, `village/gaceta.gd` | cuartel, tus asaltos, proscritos | 6-B |
| 6-I Integración e interfaz | `world.gd`, `npc/`, `save_store.gd`, `hud.gd` | órdenes, avisos, versión 9 | los demás |

### Hecho cuando
- Prueba: la campana pone a cada rol en su estado y niños y enfermos llegan al refugio.
- Prueba: los escudos se colocan entre enemigos y arqueros; nadie atraviesa muros; no hay fuego amigo.
- Prueba: sin jugadores conectados o en Tranquila no hay asalto; la piedra no recibe daño.
- Prueba: 14 atacantes y 12 aliados dentro del presupuesto.
- Prueba: asaltar a un inocente baja la reputación y marca proscrito; asaltar a un proscrito no castiga; la marca caduca.
- Prueba: la milicia no usa equipo que no esté en la armería y no lo duplica.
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
- **Asaltos de todos** (aprobado): pueblos, facciones y reinos rivales te asaltan y se asaltan entre ellos, con sus ejércitos y, desde la etapa 8, con dirigibles. La gaceta lo cuenta y marca proscritos.
- **Reinos y política** (propuesta, D26): capital y pueblos vasallos, alianzas, guerras y tributos.
- **Mundo vivo:** caravanas que puedes escoltar, migraciones de animales y peces, fiestas de estación, escasez tras sequías, humo de campamentos a lo lejos. Lejos de ti todo se calcula resumido.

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
- Prueba: dos rivales pueden asaltarse sin ti y el resultado queda en la gaceta.
- Juego: en un año de partida ocurre al menos una alianza o conflicto no planeado que se puede contar.

### Decide o aprueba el propietario
Cuántas facciones; si pueden quitarte recursos cercanos; si hay guerra abierta.

### Riesgos
Un mundo que se mueve solo puede sentirse injusto. Límite: no tocan piedra, no vacían cofres, no actúan contra jugadores desconectados.

### Entrega
`paradice_etapa7.zip` (guardado versión 10).

## Etapa 8. El cielo

**Tamaño:** XL. Entrega A (globos, viento, mástiles) y entrega B (dirigibles y flotas).

### Meta
Cruzas reinos por el aire con tu carga, lees el viento, capeas tormentas y, al final, mandas un dirigible con su tripulación.

### Cómo se comporta
Es la **excepción aeronáutica** al tope tecnológico (aprobada): hay globos y dirigibles, pero no vapor, motores ni armas de fuego.

**Globos.** Queman carbón para subir y bajar. No tienen volante: el viento los lleva, y se gobierna eligiendo la altura cuyo viento sopla hacia donde quieres ir (3 alturas; las nubes y una veleta lo muestran).

| Globo | Personas | Carga |
|---|---|---|
| Pequeño | 1 | 4 huecos |
| Mediano | 2 | 1 cofre |
| Grande | 4 | 3 cofres |

**Dirigible** (muy avanzado). Tripulantes NPC pedalean o giran las hélices, así que **sí se gobierna**. Usa **gas de pantano** recogido en los pantanos y tiene bodega con cofres. El casco (pequeño, mediano, grande) fija cuánto gas, tripulación, tropa y carga admite; el tipo depende de cómo repartas esos huecos. Ejemplo con casco grande (números de partida):

| Tipo | Tripulación | Tropa o pasaje | Cofres | Velocidad |
|---|---|---|---|---|
| Carguero | 4 | 0 | 12 | 15 m/s |
| Pasaje | 4 | 16 pasajeros | 2 | 18 m/s |
| Asalto | 6 | 20 soldados | 2 | 16 m/s |
| Explorador | 3 | 0 | 2 | 25 m/s |

**Aterrizar.** Para aterrizar bien hace falta un **mástil de amarre**: en tu finca, en pueblos y en lo alto del Gran Faro. Sin mástil el globo puede posarse en claro con riesgo de dañar tela o carga; el dirigible se queda anclado en el aire y se baja por cuerda **(propuesta)**.

**Tormentas.** En el aire son peligrosas: desvían, rompen tela y pueden caer rayos. Puedes maniobrar (cambiar de altura, soltar lastre) o aterrizar en plena tormenta.

**Viaje con rumbo y tiempo acelerado** (propuesta, D21 a D23): detalle en «Viajar».

**Rivales.** Las ciudades usan globos y los reinos varios dirigibles de distintos tipos.

### Contenido
- **Arte:** 3 globos, 3 cascos de dirigible y sus variantes, mástil de amarre, hélices con tripulantes, nubes y sombra sobre el suelo, vista desde la altura, piratas del cielo.
- **Sonidos (unos 35) y 2 músicas:** quemador, viento en altura, tela, cuerdas, hélices, crujidos, alarma de gas, amarre, rayo en el aire.
- **Recetas:** tela encerada, cesta, quemador, globos, mástil de amarre, barriles de gas, cascos, hélices, ancla.
- **Criaturas:** piratas del cielo (personas).

### Reutiliza
Viento y tormentas de la etapa 2, barcos y rumbo de la 4, tripulación NPC de la 5, milicia de la 6, reinos de la 7.

### Depende de
Etapas 4, 5, 6 y 7.

### Archivos y sistemas
Sistemas: vuelo, viento por altura, gas, mástiles, viaje acelerado, sucesos de viaje.
Existentes: `explore/barco.gd`, `explore/mapa.gd`, `weather/`, `npc/`, `defense/expedicion.gd`, `factions/`, `clock.gd`.
Nuevos: `sandbox/scripts/air/` (globo, dirigible, viento, mastil), `sandbox/scripts/travel/` (rumbo, sucesos), `sandbox/data/aeronaves.json`, `sandbox/tests/test_vuelo.gd`, `test_viaje.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 8-A Globos y viento | `air/globo.gd`, `viento.gd`, `test_vuelo.gd` | vuelo, carbón, mástil | contrato |
| 8-B Dirigibles | `air/dirigible.gd`, `aeronaves.json` | cascos, tipos, tripulación, gas | 8-A |
| 8-C Viaje acelerado | `travel/`, `test_viaje.gd` | rumbo, reloj, interrupciones | contrato con 8-A |
| 8-D Vista aérea | `chunk_builder.gd`, `ground.gd` | terreno simplificado desde arriba | va primero: es el mayor riesgo |
| 8-E Rivales en el aire | `factions/` | flotas | 8-B |
| 8-F Arte y audio | carriles de Arte y Audio | todo lo visual y sonoro | nada |
| 8-I Integración e interfaz | `world.gd`, `player.gd`, `clock.gd`, `save_store.gd`, `hud.gd` | versión 11 | los demás |

### Hecho cuando
- Prueba: el globo se mueve según el viento de su altura y sin carbón desciende sin estrellarse de golpe.
- Prueba: el dirigible sin tripulación o sin gas no avanza; la carga nunca se pierde ni se duplica.
- Prueba: acelerar 2 horas da la misma posición, hambre, clima y consumo que esperarlas; una interrupción detiene el reloj.
- Prueba: con 2 jugadores, el tiempo no se acelera sin el acuerdo que fije D23.
- Juego: ir a otro reino en globo es una aventura que se puede contar, y en dirigible se siente como un logro.

### Decide o aprueba el propietario
D21, D22, D23. Aprueba el aspecto de globos y dirigibles.

### Riesgos
Ver desde el aire obliga a dibujar mucho terreno y deprisa: se prototipa primero. Personas moviéndose sobre un vehículo en red es delicado.

### Entrega
`paradice_etapa8.zip` (guardado versión 11).

## Etapa 9. Las grandes metas

**Tamaño:** M.

### Meta
El juego tiene un final al que aspirar: jefes en los biomas, el Gran Faro y logros.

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

- **Gran Proyecto** (aprobado: faro y campana juntos): «El Gran Faro», último paso tras el campanario y la torre de piedra; conserva la campana. Pide una pieza de cada jefe, materiales del tope tecnológico, materiales de **todos los reinos** (propuesta, D24), trabajo de tu pueblo y apoyo de otros. Su cima es un mástil de amarre para dirigibles. Al encenderlo hay fiesta y créditos; el mundo sigue.
- **Logros** (unos 40): primera noche, primer año, llegar al Corazón, pueblo de 12, asalto sin bajas, paz con los rivales, todos los peces.

### Contenido
- **Arte:** 6 jefes animados, el faro por fases, trofeos, pantalla de logros.
- **Sonidos (unos 45):** voz, ataques y cambio de fase de cada jefe; 6 músicas de jefe y 1 de final.
- **Recetas:** piezas del faro y trofeos.
- **Criaturas:** jefes.

### Reutiliza
Combate, percepción, ruinas y cuevas, misiones.

### Depende de
Etapas 4, 7 y 8.

### Archivos y sistemas
Sistemas: jefes, proyecto, logros, créditos.
Existentes: `enemies/`, `explore/`, `village/`, `combat.gd`.
Nuevos: `sandbox/scripts/goals/` (jefes, proyecto, logros), `sandbox/data/jefes.json`, `logros.json`, `sandbox/ui/achievements_screen.gd`, `sandbox/tests/test_jefes.gd`, `test_logros.gd`.

### Carriles en paralelo

| Carril | Es dueño de | Entrega | Espera a |
|---|---|---|---|
| 9-A Jefes | `goals/jefes/` (un archivo por jefe: se reparten), `jefes.json` | 6 combates | interfaz de `enemies/` |
| 9-B Proyecto | `goals/proyecto.gd` | faro por fases | contrato |
| 9-C Logros | `goals/logros.gd`, `logros.json`, `ui/achievements_screen.gd` | 40 logros | señales de los sistemas |
| 9-D Arte y audio | carriles de Arte y Audio | jefes, músicas | nada |
| 9-I Integración | `world.gd`, `save_store.gd` | versión 12 | los demás |

### Hecho cuando
- Prueba: cada jefe se puede vencer solo y en grupo; morir no reinicia el mundo.
- Prueba: el proyecto guarda su avance y no pierde materiales.
- Juego: un grupo llega al final y quiere seguir.

### Decide o aprueba el propietario
Los diseños de los jefes nuevos.

### Riesgos
Los jefes exigen mucho ajuste. Si piden demasiada recolección, el final se hace lento.

### Entrega
`paradice_etapa9.zip` (guardado versión 12).

## Etapa 10. Pulido y lanzamiento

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
| 10-A Red segura | `net/`, `world.gd`, `player.gd`, `main.gd` | autoridad y código | va primero: toca los archivos centrales |
| 10-B Tutorial | `tutorial.gd` | primeros pasos | 10-A |
| 10-C Controles y accesibilidad | `sandbox/ui`, `input_hints.gd` | reasignar, opciones | nada |
| 10-D Rendimiento | mediciones; cambios por sistema de uno en uno | presupuesto cumplido | 10-A |
| 10-E Arte y audio | carriles de Arte y Audio | personajes, mezcla | nada |
| 10-F Tienda | `docs/tienda/` | página | arte |
| 10-G Guardado | `save_store.gd`, `test_guardado.gd` | copias y recuperación | nada |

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
`paradice_1.0.zip` (guardado versión 13).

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
- La estación sale del número de día y, con hemisferios, del lugar; solo se guardan día y hora.
- **Hemisferios** (propuesta, D20, solo mundos v3): en el sur la estación va opuesta a la del norte (invierno arriba es verano abajo). Una franja central de unos 40 km tiene clima templado estable. Empiezas en el norte. Las tablas de clima, cultivos, peces y animales sirven igual: se consultan con la estación del lugar. La gaceta y las proscripciones cuentan estaciones del calendario común.
- Sin hemisferios, el planeta entero comparte estación; el tiempo cambia según el sitio.
- El viaje acelerado hace correr este mismo reloj para todo el mundo.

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

## Mundo grande y reinos (transversal)

**Propuesta (D19).** Hoy las regiones miden 1,5 a 1,9 km: se cruzan en minutos. No se busca escala real, sí una escala creíble.

| Nivel | Qué es | Tamaño |
|---|---|---|
| Mundo | disco con norte y sur | 250 km de radio (recomendado) |
| Reino o gran región | separado de otros por mares y cordilleras | unos 80 a 150 km |
| Bioma | bosque, desierto, taiga, pantano, volcánico | **10 a 40 km** |
| Comarca de inicio | mezcla pequeña para aprender: bosque, laguna, rocas, sima, aldea y costa cercana | unos 3 km |

**Cuánto se tarda** (tiempo real moviéndote, sin paradas; a pie 4,5, caballo 10, vela 7, globo 10 y dirigible 20 m/s):

| Trayecto | A pie | Caballo | Barco | Globo | Dirigible |
|---|---|---|---|---|---|
| Un bioma (20 km) | 1 h 14 min | 33 min | 48 min | 33 min (22 a 67) | 17 min |
| Un reino (100 km) | 6 h 10 min | 2 h 47 min | 3 h 58 min | 2 h 47 min | 1 h 23 min |
| Todo el mundo (500 km) | 31 h | 14 h | 20 h | 14 h | 7 h |

Un minuto real es una hora de juego: cruzar un reino a caballo dura 7 días de juego, una estación entera. Con barco, globo o dirigible se puede acelerar el tiempo (ver «Viajar»): a 20 veces más rápido, un reino en dirigible son unos 4 minutos de espera.

**Opciones de tamaño:** 125 km de radio (unos 4 reinos, viajes a la mitad); 250 km (unos 8 reinos, **recomendado**); 500 km (viajes al doble, cuesta llenarlo de cosas); o sin fin de este a oeste (nunca se acaba, pero «todos los reinos» deja de tener sentido y complica el mapa).

**¿Se puede hacer?**

| Asunto | Situación |
|---|---|
| Terreno | ya se calcula por trozos solo alrededor del jugador, a partir de la semilla |
| Partida guardada | solo guarda los cambios; crece por lo que construyes y minas, no por el tamaño del mundo |
| Mapa | un mapa general de 1 punto por km sale de la semilla en segundos **(supuesto)**; lo descubierto, en celdas de 250 m, ocupa menos de 1 MB |
| Minimapa | usa solo lo cargado alrededor: no cambia |
| Precisión lejos del inicio | el juego ya recentra el origen cada 160 m. A 250 km el error de los cálculos sencillos es de unos 2 cm (menos de un píxel); a 500 km, unos 3 cm. Hay que revisar esos cálculos **(supuesto: falta medirlo)** |
| Multijugador | cada equipo calcula su terreno; el anfitrión simula hasta 4 zonas separadas y resume el resto |
| Desde el aire | es lo más difícil: hace falta un terreno simplificado para ver lejos y cargar rápido |

**Versiones.** Es un generador nuevo (v3) **solo para mundos nuevos**. Los mundos existentes conservan su generador y su tamaño.

## Aldea, pueblo, ciudad y reino (transversal)

**Propuesta (D26).** Los asentamientos crecen, y su tecnología se ve en cómo se transportan. Las cifras de habitantes son de partida.

| Categoría | Habitantes | Se transporta con | Tiene |
|---|---|---|---|
| Aldea | hasta 10 | carretas | plaza y gaceta |
| Pueblo | 11 a 30 | caballos y barcazas | mercado, taberna, campanario, empalizada |
| Ciudad | 31 o más | barcos de vela y globos | murallas, puerto, cuartel, cartógrafo |
| Reino | capital y pueblos vasallos | varios dirigibles de cada tipo | ejército, faro o mástiles |

- Tu finca puede subir de categoría si mantiene a su gente.
- Los reinos hacen política: alianzas, guerras y tributos (etapa 7).
- Un vasallo paga tributo y pide protección; si no la recibe, se rebela **(supuesto)**.

## Viajar: motivos, rumbo y brújula (transversal)

### Motivos para ir lejos
**Propuesta (D24).**

| Motivo | Cómo tira de ti | ¿En el conjunto recomendado? |
|---|---|---|
| Recursos por región | algunos minerales y cultivos solo existen en un reino: estaño (bronce), especias, seda, madera ligera para dirigibles | sí |
| Precios distintos | las rutas de comercio dan beneficio | sí |
| Gran Faro | pide materiales de todos los reinos | sí |
| Encargos y caravanas | recompensas de la gaceta con plazo y escoltas | sí |
| Jefes, ruinas y volcanes | los mejores están lejos; en regiones volcánicas las capas hondas son más ricas | sí |
| Hemisferios (D20) | en invierno puedes cultivar y pescar en el sur | después, probando |
| Migraciones | animales y peces cambian de reino según la estación | después, probando |

El estaño y el gas de pantano no pueden bloquear la partida: el hierro está en todas partes y hay pantanos en todos los reinos.

Aviso sobre hemisferios: llegar al sur puede llevar una estación entera. Sirve más para tener una **segunda finca** atendida por tu gente que para ir y volver cada año.

### Rumbo y tiempo acelerado
**Propuesta.** En barco, globo o dirigible marcas un **rumbo** y una **duración** con un reloj de arena («acelerar 2 horas») y el tiempo corre deprisa: hambre, carbón, clima y estaciones avanzan igual.

- **Cuánto se avanza (D21, decidida por el propietario: en tiempo de juego):** el reloj adelanta horas del juego, así que acelerando puede llegar a oscurecer; con la misma escala que a mano, 2 horas de juego en dirigible son 2,4 km. Para ir lejos se eligen tramos largos: 2 h, 6 h, hasta el amanecer, 1 o 3 días.
- **Lo interrumpe** (D22): una tormenta que te desvía (maniobras o aterrizas en plena tormenta), un cambio de viento, combustible casi agotado, piratas del cielo, algo que merece la pena ver o un aviso de asalto en tu casa.
- **Con amigos** (D23): todos los que van a bordo deben aceptar y el anfitrión decide. Como el reloj es de todo el mundo, quien esté fuera del vehículo también debe aceptar.

### Brújula sin coordenadas
**Propuesta (D25).**
- Se quita el texto de coordenadas bajo el minimapa (hoy «X -92 · Z -272 · N»). Queda la brújula.
- El mapa solo muestra lo que has descubierto. Un cartógrafo dibuja y vende mapas.
- Te orientas con montañas y monumentos, hogueras de los faros y, de noche, las estrellas.
- Tus compañeros se ven como marcas en la brújula **(supuesto)**.
- Opción de accesibilidad «mostrar coordenadas», apagada de fábrica.

## Árbol tecnológico y tope (transversal)

Sin armas de fuego en ningún nivel. La pólvora existe solo como carga de minería.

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

**Excepción aeronáutica** (aprobada): globos y dirigibles se añaden a cualquiera de las opciones, movidos por viento, carbón en el quemador y fuerza de la tripulación.

Se recomienda **A**: ya da molinos y mecanismos que se ven funcionar, mantiene el foco en la gente y el clima, y permite añadir B después sin romper partidas.

## Biblioteca de audio (transversal)

Los sonidos se generan con las recetas de `catalog/sonidos`. Hoy hay 58 sonidos y 3 músicas. Las cifras son sonidos distintos; cada uno con 1 a 8 variaciones.

| Etapa | Sonidos nuevos | Músicas nuevas | Grupos |
|---|---|---|---|
| 1 | 30 | 2 | enemigos, combate, noche |
| 2 | 35 | 4 | clima, estaciones, fuego |
| 3 | 35 | 0 | animales y granja |
| 4 | 55 | 3 | capas, minería, cuevas, mar, montura, barcos |
| 5 | 70 | 3 | murmullos de NPC, vida de pueblo |
| 6 | 40 | 3 | asalto, defensas, milicia |
| 7 | 30 | 3 | facciones, fiestas, caravanas |
| 8 | 35 | 2 | globos y dirigibles |
| 9 | 45 | 7 | jefes y final |
| 10 | 20 | 1 | interfaz, tema principal |
| **Total nuevo** | **395** | **28** | |

- **Meta final:** unos 450 sonidos y 31 músicas.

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
| 7 | 4 | cambios por capa, agujeros, monturas, barcos, mapa descubierto |
| 8 | 5 | NPC, viviendas, pueblos, monedas, reputación, gaceta |
| 9 | 6 | defensas y su daño, milicia, asaltos, proscritos |
| 10 | 7 | facciones, reinos, actitudes, memoria de la IA |
| 11 | 8 | aeronaves, mástiles, viaje en curso |
| 12 | 9 | jefes, faro, logros |
| 13 | 10 | ajustes finales |

Reglas: antes de migrar se hace copia; cada versión tiene una prueba con una partida de ejemplo guardada; un juego viejo no abre una versión más nueva sin avisar. El **generador de mundo** tiene su propio número (hoy 2; el 1 se conserva): el 3 llega en la etapa 4 y los mundos existentes conservan el suyo.

## Rendimiento (transversal)

Equipo de referencia **(supuesto)**: PC con Windows de gama media, 1920 x 1080. Falta saber cuál usa el propietario.

| Elemento | Presupuesto |
|---|---|
| Fotogramas | 60 por segundo (16,6 ms) |
| IA de enemigos y NPC en el anfitrión | menos de 2 ms de media, 4 ms en asalto |
| Clima y partículas | menos de 1,5 ms; 2 000 partículas |
| Enemigos en detalle completo | 16 (40 en reducido) |
| NPC en detalle completo | 12 en la vida diaria, 32 en batalla **(supuesto: medir)**; el resto reducido o resumido |
| Fuego | 30 casillas |
| Memoria | menos de 1 GB |
| Descarga | menos de 200 MB (hoy unos 37 MB de arte y 12 MB de audio) |
| Red | menos de 50 kB/s por cliente |

Lejos del jugador la IA piensa menos veces y a más de 60 m se calcula resumida.

## Multijugador: quién manda (transversal)

| Cosa | Hoy | Objetivo |
|---|---|---|
| Recoger, fabricar, construir | decide el anfitrión | igual |
| Posición | la envía cada cliente | el anfitrión la comprueba (etapa 10) |
| Vida, rodar, escudo | las lleva cada cliente | etapa 1: el cliente resuelve y devuelve el resultado; etapa 10: decide el anfitrión |
| Reloj, clima, fuego | no existen | anfitrión y semilla |
| Enemigos, animales, NPC, asaltos | no existen | solo el anfitrión simula |
| Vehículos y tiempo acelerado | no existen | el anfitrión decide, con el acuerdo de los jugadores (D23) |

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

**Todas decididas el 2026-12-30:** el propietario tomó las opciones recomendadas; D21, en tiempo de juego.

Marca tu respuesta en `docs/plan/plan_juego_completo.html` y usa «Copiar mis respuestas». También puedes contestar de palabra con el número.

Ya no se preguntan: D8 (máximo de personas), porque no habrá tope fijo y el límite lo ponen casa, comida, paga, comodidad y seguridad; y D16 (Gran Proyecto), porque se aprobó faro y campana juntos.

### D1. ¿Hasta dónde llega la tecnología?
**Decidida por el propietario (2026-12-30): A: alta Edad Media (acero, ballesta, molinos, mecanismos simples).**
- [recomendada] A: alta Edad Media (acero, ballesta, molinos, mecanismos simples)
- B: añade imprenta, relojería, balistas, trabuquetes y esclusas
- C: B más automatización con agua y viento
Por qué: A es la más pequeña y ya tiene máquinas visibles; B se puede añadir después. Los globos y dirigibles ya están aprobados como excepción en las tres.

### D2. ¿Cuánto dura cada estación?
**Decidida por el propietario (2026-12-30): 7 días (2 h 48 min).**
- 5 días (2 horas reales)
- [recomendada] 7 días (2 h 48 min)
- 10 días (4 horas)
Por qué: con 7 se ve un año en unas 11 horas; se podrá elegir al crear el mundo.

### D3. ¿Cuánto dura un día?
**Decidida por el propietario (2026-12-30): 24 minutos (14 de luz, 10 de noche).**
- 18 minutos
- [recomendada] 24 minutos (14 de luz, 10 de noche)
- 40 minutos
Por qué: 1 hora de juego es 1 minuto y la noche no se hace larga.

### D4. ¿Qué pierdes al morir?
**Decidida por el propietario (2026-12-30): Lo de la mochila queda en un saco; conservas lo equipado y la barra rápida.**
- Nada, solo vuelves a la cama
- [recomendada] Lo de la mochila queda en un saco; conservas lo equipado y la barra rápida
- Todo queda en el saco
Por qué: duele lo justo y se puede recuperar.

### D5. ¿Cada cuánto hay asaltos?
**Decidida por el propietario (2026-12-30): Cada 5 a 8 días, el primero después del día 7, avisados un día antes.**
- Raros: cada 10 a 14 días
- [recomendada] Cada 5 a 8 días, el primero después del día 7, avisados un día antes
- Frecuentes: cada 3 a 4 días
Por qué: da tiempo a reparar y prepararse.

### D6. ¿Qué dureza, y se pueden apagar los asaltos?
**Decidida por el propietario (2026-12-30): Tres modos (Tranquila, Normal, Dura) y los asaltos se pueden apagar en cualquiera.**
- [recomendada] Tres modos (Tranquila, Normal, Dura) y los asaltos se pueden apagar en cualquiera
- Tres modos, sin poder apagar los asaltos en Normal y Dura
- Una sola dureza
Por qué: cada grupo juega a su gusto y la dureza nunca sube vida o daño a escondidas.

### D7. ¿Cómo se paga a los NPC?
**Decidida por el propietario (2026-12-30): Comida, cama y sueldo diario en monedas (4 a 10 según nivel).**
- Solo comida y cama
- [recomendada] Comida, cama y sueldo diario en monedas (4 a 10 según nivel)
- Parte de lo que producen
Por qué: da sentido al comercio y un límite natural al tamaño del pueblo.


### D9. ¿Tu gente puede morir para siempre?
**Decidida por el propietario (2026-12-30): En Normal se recuperan; en Dura mueren si nadie los rescata en 60 segundos.**
- No: caen heridos y se recuperan en cama
- [recomendada] En Normal se recuperan; en Dura mueren si nadie los rescata en 60 segundos
- Sí, siempre
Por qué: el riesgo real queda para quien lo pide.

### D10. ¿El rayo puede quemar tu casa?
**Decidida por el propietario (2026-12-30): Sí, solo paja y madera, con tope, pararrayos y nunca si no estás conectado.**
- [recomendada] Sí, solo paja y madera, con tope, pararrayos y nunca si no estás conectado
- Solo quema árboles y campo
- No hay incendios
Por qué: enseña a construir mejor sin arrasar.

### D11. ¿El invierno detiene el huerto?
**Decidida por el propietario (2026-12-30): Sí al aire libre; con invernadero produce la mitad.**
- [recomendada] Sí al aire libre; con invernadero produce la mitad
- Produce la mitad sin invernadero
- El huerto no cambia (8 por minuto todo el año)
Por qué: obliga a guardar comida. Cambia la cifra de 8 por minuto que ya decidiste, por eso se pregunta.

### D12. ¿Qué pasa al ahogarte?
**Decidida por el propietario (2026-12-30): Despiertas en el bote o la playa; lo de la mochila queda en un saco en el fondo.**
- [recomendada] Despiertas en el bote o la playa; lo de la mochila queda en un saco en el fondo
- Solo vuelves a la superficie
- Como cualquier muerte: reapareces en la cama
Por qué: coherente con la muerte en tierra, sin ser cruel.

### D13. ¿Los depredadores del mar hacen daño?
**Decidida por el propietario (2026-12-30): Sí en Normal y Dura; en Tranquila solo estorban.**
- [recomendada] Sí en Normal y Dura; en Tranquila solo estorban
- Siempre solo estorban
- Siempre hacen daño
Por qué: sigue la misma regla que en tierra.

### D14. ¿Con qué enemigos empezamos?
**Decidida por el propietario (2026-12-30): Limo de bosque, jabalí y lobo.**
- [recomendada] Limo de bosque, jabalí y lobo
- Solo animales (jabalí, lobo, víbora)
- Fantasía (limos, hongo, fuego fatuo)
Por qué: el limo enseña sin asustar y el lobo da miedo de noche.

### D15. ¿Los mundos que ya tienes reciben el mundo nuevo (capas, ruinas, pueblos, biomas grandes)?
**Decidida por el propietario (2026-12-30): No: solo mundos nuevos.**
- [recomendada] No: solo mundos nuevos
- Solo capas, ruinas y pueblos donde no haya cambios tuyos (puede aparecer algo en un sitio ya visitado)
Por qué: protege tus partidas; los biomas gigantes no se pueden meter en un mundo ya hecho.

### D17. ¿Cómo se unen tus amigos por internet?
**Decidida por el propietario (2026-12-30): Código de invitación (puede requerir un servidor intermediario con coste).**
- [recomendada] Código de invitación (puede requerir un servidor intermediario con coste)
- Solo dirección IP, como hoy
- A través de la tienda donde se publique
Por qué: es lo más fácil para jugar; el coste se revisa en la etapa 10.

### D18. ¿Seguimos el orden de etapas?
**Decidida por el propietario (2026-12-30): Sí, seguir este orden de 10 etapas.**
- [recomendada] Sí, seguir este orden de 10 etapas
- Adelantar la granja antes que las estaciones
- Adelantar pueblos y NPC
Por qué: cada etapa usa lo de la anterior.

### D19. ¿De qué tamaño es el mundo nuevo?
**Decidida por el propietario (2026-12-30): 250 km de radio (biomas de 10 a 40 km, unos 8 reinos).**
- 125 km de radio
- [recomendada] 250 km de radio (biomas de 10 a 40 km, unos 8 reinos)
- 500 km de radio
- Sin fin de este a oeste
Por qué: con 250 km caben reinos de verdad y en dirigible se cruza en unas 7 horas, o en minutos acelerando.

### D20. ¿Hay hemisferios con estaciones opuestas?
**Decidida por el propietario (2026-12-30): Sí, en los mundos nuevos.**
- [recomendada] Sí, en los mundos nuevos
- No: una sola estación para todo el planeta
Por qué: da otro motivo para viajar y cuesta poco si se prevé en la etapa 2.

### D21. ¿Cuánto se avanza al «acelerar 2 horas»?
**Decidida por el propietario (2026-12-30): en tiempo de juego.** Acelerar con el reloj adelanta horas del juego; puede llegar a oscurecer.
- [recomendada] Lo mismo que esperando 2 horas; para ir lejos se eligen tramos de hasta 3 días
- El viaje acelerado rinde 10 veces más distancia (2 horas en dirigible serían 24 km)
Por qué: el mundo queda coherente; la segunda opción se siente más rápida, pero el tiempo y la distancia dejan de cuadrar.

### D22. ¿Cada cuánto se interrumpe un viaje?
**Decidida por el propietario (2026-12-30): Medio: uno por día de viaje, nunca dos en menos de 6 horas.**
- Poco: un suceso cada 2 o 3 días de viaje
- [recomendada] Medio: uno por día de viaje, nunca dos en menos de 6 horas
- Mucho: varios por día
Por qué: viajar sigue siendo un juego sin volverse pesado; en Tranquila no hay piratas.

### D23. Con amigos, ¿quién tiene que aceptar acelerar el tiempo?
**Decidida por el propietario (2026-12-30): Todos los conectados; los de a bordo lo proponen y el anfitrión decide.**
- [recomendada] Todos los conectados; los de a bordo lo proponen y el anfitrión decide
- Solo los de a bordo; a los demás les pasa el tiempo sin preguntar
- Con más de un jugador no se acelera
Por qué: el reloj es de todos, igual que al dormir.

### D24. ¿Qué motivos obligan a viajar lejos?
**Decidida por el propietario (2026-12-30): Recursos por región, precios, Gran Faro, encargos, jefes y volcanes; después hemisferios y migraciones.**
- [recomendada] Recursos por región, precios, Gran Faro, encargos, jefes y volcanes; después hemisferios y migraciones
- Solo recursos por región y precios
- Todos desde el principio
Por qué: el conjunto recomendado da motivos sin bloquear a quien prefiere quedarse cerca un tiempo.

### D25. ¿Qué hacemos con las coordenadas?
**Decidida por el propietario (2026-12-30): Quitarlas y dejarlas como opción de accesibilidad apagada.**
- [recomendada] Quitarlas y dejarlas como opción de accesibilidad apagada
- Quitarlas del todo
- Dejarlas como hoy
Por qué: con brújula y mapa explorar tiene sentido, y quien lo necesite puede activarlas.

### D26. ¿Tu asentamiento puede llegar a reino?
**Decidida por el propietario (2026-12-30): Sí: aldea, pueblo, ciudad y reino con vasallos.**
- [recomendada] Sí: aldea, pueblo, ciudad y reino con vasallos
- Hasta ciudad; los reinos son solo de los rivales
- Sin categorías
Por qué: da una meta larga y muestra el progreso en los vehículos.
