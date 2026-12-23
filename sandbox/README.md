# Claro Incremental (boceto jugable)

Boceto de un sandbox incremental en **Godot 4.6** (GDScript, renderizador *Compatibility*), con cámara ortográfica
rotable al estilo Don't Starve Together, mundo generado por semilla con relieve por niveles y multijugador LAN/IP.

Autor: **Byleem Codex**.

## Cómo abrirlo

1. Instala Godot 4.6 (también debería abrir con 4.5/4.4 cambiando `config/features` en `project.godot`).
2. Abre `sandbox/project.godot` y pulsa *Ejecutar* (F5). La primera vez el editor importa las imágenes del pack.
3. Desde la línea de comandos: `godot --path sandbox`. Opciones útiles tras `--`:
   `--solo`, `--anfitrion`, `--unirse --ip=192.168.1.20`, `--semilla=abc`, `--nombre=Ana`, `--radio=300`, `--tp=x,z`.

## Controles

| Acción | Teclado y ratón | Mando (Xbox o compatible) |
|---|---|---|
| Mover (relativo a la cámara) | WASD / flechas | Stick izquierdo (proporcional, zona muerta 0,2) |
| Andar / esprintar | Z alterna andar · Shift mantener esprinta | poca inclinación anda · a tope esprinta · L3 fija |
| Saltar; contra un escalón de un nivel, **trepar** | Espacio | A |
| Agacharse (mantener; moviéndose, andar agachado) | Ctrl | B mantenido (parado o despacio) |
| Voltereta | R o Alt | B en carrera, o R3 |
| Atacar (dos tajos encadenados; mantener = golpe fuerte) | clic izquierdo al vacío · J | RT · X si no hay nada cerca |
| Bloquear (moviéndose, avanzar cubierto) | clic derecho o K (mantener) | LT |
| Recoger / usar lo cercano (mantener repite) | F o clic sobre el objeto | X |
| Comer (lo que lleves en la mano; si no, lo más ligero) | G | D-pad arriba (sin edificio al lado) |
| Beber en la orilla (recupera aguante) | F junto al agua | X junto al agua |
| Inventario | I | View (Back) |
| Apariencia (equipamiento estético) | Tab | botón «Apariencia» del inventario |
| Barra rápida (3 huecos) | 1, 2, 3 | stick derecho arriba / abajo |
| Panel de fabricación (también F junto a una estación) | C | Y |
| Mejorar producción · desmontar estación o cofre vacío | U | D-pad arriba |
| Cerrar paneles, cancelar colocación; sin nada abierto, pausa | Esc (clic derecho cancela) | B (no abre la pausa) |
| Girar cámara | Q / E (45°) | LB / RB (45°) · stick derecho (continuo) |
| Zoom (pasos enteros) | rueda del ratón | D-pad izquierda / derecha |
| Ayuda | F1 | D-pad abajo |
| Pausa | Esc o P | Start |
| Guardar (anfitrión / solo) | F5 | menú de pausa |
| Ayudas de prueba / ir al borde del mundo | F3 / F4 | menú de pausa / — |

En los menús y paneles: D-pad o stick izquierdo para moverse, A para elegir, B para volver.

Con el mando los textos de ayuda y las indicaciones muestran el botón (p. ej. `[X] recoger`); con teclado, la tecla.

**Encuadre 3/4 frente a isométrico:** no hay interruptor aparte. Con los giros de 90° (dos pulsaciones de Q/E)
la cámara queda en el encuadre 3/4 clásico (ejes alineados); en los desplazamientos de 45° intermedios (una
pulsación) se ve en isométrico. Cada sprite elige su vista (8, 4 o 1) según `round((yaw_objeto − yaw_cámara)/45°)`.

## Animaciones y equipamiento

El jugador usa las 26 animaciones del pack en 8 direcciones: reposo (y un gesto tras un rato quieto), andar, correr y
esprintar (el ritmo sigue la velocidad real, sin patinar), salto, caída y aterrizaje, agacharse, voltereta (con el
desplazamiento de `root_motion_m`), trepar terrazas, herido (daño por caída), muerte, recoger, usar, ataques, bloqueo,
picar y talar. El recurso se pide al servidor en el fotograma de impacto. Con **pico** se pica roca y mena y con
**hacha** se talan árboles si van en la mano (al fabricarlos se empuñan solos).

El panel de apariencia cambia mano principal (espada, pico, hacha, martillo, báculo, antorcha, azada, lanza), escudo,
cabeza, armadura y espalda (capa, mochila). Es estético: se combina libremente y los demás jugadores lo ven.

### Agua, golpes y comida

- **Agua:** la franja pegada a tierra se vadea andando; el agua profunda se nada (más lento, gasta aguante, sin
  saltar ni atacar, con las manos vacías). Para salir, camina contra la orilla: un nivel se trepa solo.
- **Atacar en marcha:** andando o corriendo se golpea sin frenar (algo más lento); volver a pulsar encadena el
  segundo golpe. El golpe fuerte solo sale parado.
- **Heridas:** `hurt_front`/`hurt_back` según de dónde venga el golpe, con un pequeño retroceso; un golpe leve no
  interrumpe. Con menos de 30 de vida se cojea y no se esprinta. Se puede atacar estando herido.
  De momento solo hieren las caídas; para enemigos está `Player.take_damage(daño, origen)` (o el RPC `net_damage`).

## Economía

Sale de `../docs/diseno/` (`recetas.json`, `ECONOMIA.md`). El juego lee en tiempo de ejecución `data/recetas.json`
(copia de las 168 recetas) y `data/economia.json` (recolección, pilas, mochilas, herramientas y durabilidad, comida,
producción, piezas de construcción, hitos y kit de prueba): se ajusta sin tocar código.

- **Inventario:** 3 huecos rápidos y 9 base; la mochila se equipa sola y da +3, +6 o +9. Lo que no cabe cae al suelo.
- **Recolección:** árboles (troncos, palos, resina, semillas), rocas y guijarros (piedra), arbustos (bayas, fibra),
  hierbas (fibra, semillas) y vetas (pico de piedra o mejor). Golpes por herramienta: árbol o roca mano 14, madera 11,
  piedra 8, hierro 4. Las herramientas se gastan y se rompen. Árboles, rocas y vetas no vuelven a crecer
  en mundos nuevos; las partidas anteriores (generador 1) siguen reponiendo todo.
- **Pala:** cava tierra, arena, grava o arcilla según casilla y bioma (3 capas). Solo recoge: el terreno no baja,
  porque sale de la semilla.
- **Fabricar:** a mano en cualquier sitio; lo demás junto a su estación (a 4 m o menos), con cola y barra de progreso.
  Las estaciones son objetos que se colocan.
- **Producción:** aserradero, mina y huerto producen por minuto según su nivel, se llenan («¡LLENO!») y se mejoran con U.
  Aserradero: 8, 12, 15, 20 y 24 por minuto; mina: 8, 10,7, 13,3, 16 y 20.
- **Comida:** la barra baja 2,5 por minuto; por debajo del 20 % no vuelve el aguante. A 0 se pierde
  1 de vida cada 10 s (aviso en pantalla) y se puede morir de hambre.

### Probar la economía

- **F3** (o menú de pausa): *ayudas de prueba*, no son parte del juego. Kit de arranque, recolección ×1/×2/×5, radio de
  300 m, cronómetro con los hitos y su tiempo de diseño. Solo el anfitrión.
- **Menú de pausa → «Modo prueba de economía»:** apunta cuándo llegas a cada hito en `user://economia_log.txt`
  (misma carpeta que los mundos, ver «Guardado»). Ese archivo es el que hay que enviar.

Todavía no: forraje obligatorio, animales (cuero, lana, leche…; sin ellos no salen las mochilas intermedia y de viajero),
desplantador, combate con desgaste de armas ni efectos temporales de la comida.
Los números de animales sin forraje ya están en `data/economia.json` (`animales`), pero nada los lee aún. El bronce es
solo para armas y armadura: la receta de la mochila de viajero queda `desactivada` en `data/recetas.json`.

- **Obstáculos:** troncos, rocas, menas, arbustos y edificios frenan; flores, hierbas y huertos se pisan.
- **Aguante:** esprintar, rodar, el golpe fuerte y saltar lo gastan; vuelve tras 1 s. A cero no se esprinta ni se rueda
  y se anda más lento hasta recuperar un cuarto.
- **Relieve:** terrazas de 1 m con acantilados y rampas naturales. Andar contra un escalón de un nivel lo sube solo;
  dos niveles se alcanzan saltando contra ellos; más, no. Caer más de ~3 m
  hace daño (barra de vida); si mueres reapareces en tu última fogata o en el inicio.
- **Borde del mundo:** radio de 62 500 m (3 000 000 px a 24 px/m). Sin muro invisible: en la franja final
  (hasta 5 km) el terreno se vuelve cada vez más montañoso y termina en acantilados de decenas de metros
  imposibles de saltar. Un tope duro más allá del radio solo actúa de salvaguarda.

### Mundo generativo

El mundo se genera por chunks de 16×16 m a partir de **semilla + coordenadas** (ruido determinista, tres biomas:
bosque, nieve y playa; altura por niveles; props). Los chunks se calculan en hilos de trabajo (WorkerThreadPool),
se cargan en un radio de 3 chunks alrededor del jugador y se descargan lejos. Solo los *diffs* (recursos recogidos,
golpes, edificios) son estado del servidor: se guardan por chunk, se envían a los clientes al unirse y se emiten
en vivo. La semilla se escribe en el menú.

**Precisión en coordenadas grandes:** a 62 km un `float` de 32 bits tiene ~4 mm de resolución, así que se evita
trabajar con él. Las posiciones lógicas son `float` de 64 bits de GDScript y enteros de baldosa; la malla de cada
chunk usa coordenadas locales; y la escena usa **origen flotante** (los chunks se recolocan respecto a un origen
que se reajusta cada ~160 m), de modo que las posiciones reales de render nunca superan unos cientos de metros.

## Construcción por bloques

Modo construcción: **B** (mando: **mantener Y**; Y corto sigue abriendo fabricar). Rejilla de 1 m, capas 0 a 5 (un muro son 3).

| Acción | Teclado/ratón | Mando |
| --- | --- | --- |
| Elegir pieza | 1-9 y 0, o clic en la barra | D-pad izq./der. |
| Material | M | D-pad arriba/abajo |
| Girar pieza (escalera, tejado inclinado, puerta suelta) | T | R3 |
| Capa (auto o fija) | V | X (si no hay puerta al lado) |
| Colocar | clic o J | RT (delante del personaje) |
| Quitar (mantener) | clic derecho o K | LT |
| Abrir/cerrar puerta (también fuera del modo) | F | X |
| Salir | B o Esc | B o mantener Y |

Dentro del modo no se ataca, bloquea ni rueda, y el D-pad deja de hacer zoom.

- **Piezas:** suelo, muro, murete, puerta (3 niveles, se abre), ventana, tejado plano, tejado inclinado, escalera
  (sube un bloque), poste y cerca. Muros, muretes y cercas se unen solos según los vecinos.
- **Apoyo:** por encima de la capa 0 hace falta un bloque contiguo (los tejados admiten apoyo en diagonal).
- **Coste:** la receta de cada pieza en `recetas.json` (muro de madera: 2 tablones; puerta: 6). Primero se gasta la pieza
  ya fabricada; si no, sus ingredientes, siempre que la receta esté descubierta. Quitar devuelve el 100 %.
- **Hogar:** habitación cerrada (muros, ventanas o puerta en todo el borde, **esquinas incluidas**), con suelo y tejado en
  todo el interior (máximo 80 casillas) y al menos una puerta. Aparece «Hogar construido» y pasa a ser tu punto de
  reaparición (sin cama por ahora).
- Bajo techo se transparentan el tejado y los muros de delante; fuera, los que tapen al personaje.
- Los bloques se guardan en los diffs del mundo (`diffs[cc]["blk"]`, `homes`); las partidas anteriores cargan igual.
  En red, el servidor valida y difunde cada cambio.

### Arte de los bloques

El juego lee la lista `blocks` del `manifest.json` (contrato en `../catalog/README.md`, «Bloques de construcción»: hojas
`bloque_<pieza>_<material>`, celda 24×16 px, nivel 18 px, ancla en el borde sur, máscara N=1 E=2 S=4 O=8). Con la cámara
girada 90·k se rotan máscara y orientación. Correspondencias:

- `tejado` y `tejado_inclinado` usan `bloque_tejado_{tablilla,pizarra,teja,paja}` para madera, piedra, ladrillo y adobe
  (fotogramas `plano` y `sur/norte/este/oeste`, con 12 px de subida por hilera a partir del nivel 3).
- Un muro en la capa 3 o superior usa `bloque_hastial_<material>` (`lleno`). El suelo usa `textura_0..3` sobre la casilla 3D.
- Sin usar todavía: cumbreras, caballetes, extremos, `sombra_alero`, triángulos de hastial y materiales `troncos`/`alfombra`.

Si el pack no trae bloques (el actual no los trae hasta regenerarlo), o con la cámara a 45°, se dibujan prismas 3D con
texturas generadas en código (`building_mesh.gd`). Para probar otro pack sin instalarlo:
`godot --rendering-driver opengl3 --path . -s tools/capturas_construir.gd -- --arte=/ruta/del/pack`.

## Multijugador (LAN / IP)

ENet con el multijugador de alto nivel de Godot. Servidor autoritativo: el cliente *pide* (RPC) recoger, fabricar,
construir, mejorar o recoger producción; el servidor valida alcance y recursos y emite el resultado.
La posición, orientación, animación y vida de cada jugador se replican con `MultiplayerSpawner` +
`MultiplayerSynchronizer`. Hasta 4 jugadores; nombre y color elegibles en el menú.

1. En el PC anfitrión: menú → **Crear partida** (puerto UDP 7777). Permite el puerto en el cortafuegos.
2. Averigua su IP local (`ip addr` en Linux, `ipconfig` en Windows), p. ej. `192.168.1.20`.
3. En los otros PC: menú → escribe la IP → **Unirse**. Recibirán la semilla y los diffs del servidor.
4. Para probarlo en un solo PC, abre dos instancias: `godot --path sandbox -- --anfitrion` y
   `godot --path sandbox -- --unirse --ip=127.0.0.1 --nombre=Ana`.

## Guardado

Cada mundo (campo «Mundo» del menú) vive en `user://mundos/<nombre>/mundo.dat`, con respaldo `mundo.bak`. En Windows:
`%APPDATA%\Godot\app_userdata\Claro Incremental (boceto)\mundos\`. Se guarda al crear el mundo, cada 2 minutos,
al cerrar la ventana, al salir (menú o juego) y con F5; solo en modo solo o como anfitrión. «Continuar» abre el último.
«Exportar mundo» crea un `.paradice` (zip) en `mundos_exportados/` junto al ejecutable (o en Documentos) e «Importar
mundo» lo añade sin sobrescribir. La partida antigua `user://guardado.dat` aparece como «Mi mundo».

## Pruebas (sin cabeza)

```
godot --headless --path sandbox -s tests/test_smoke_solo.gd     # modo solo
godot --headless --path sandbox -s tests/test_multiplayer.gd    # servidor + clientes en localhost
godot --headless --path sandbox -s tests/test_worldgen.gd       # determinismo, borde infranqueable, daño por caída
godot --headless --path sandbox -s tests/test_mando.gd          # mando: stick, zona muerta, correr, salto, camara, pausa
godot --headless --path sandbox -s tests/test_fisica.gd         # escalones, obstáculos, objetos tirados, aguante, Esc
godot --headless --path sandbox -s tests/test_guardado.gd       # guardar, recargar, migrar, exportar e importar
godot --headless --path sandbox -s tests/test_movimientos.gd    # nado, ataques en marcha, comer, beber y heridas
godot --headless --path sandbox -s tests/test_construccion.gd   # construcción por bloques
godot --headless --path sandbox -s tests/test_economia.gd       # recetas, inventario, estaciones y un bot hasta la cabaña
```

La prueba multijugador arranca un anfitrión y tres clientes en el mismo proceso, tala un árbol, coloca una mesa de trabajo
y un aserradero, comprueba que el servidor y los demás pares ven los cambios y que un cliente tardío recibe los diffs.

Capturas (necesita pantalla o `xvfb`):
`xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path sandbox -s tools/capturas.gd`
(se guardan en `capturas/`; las de economía, con `tools/capturas_economia.gd`).

## El pack de assets

El juego consume `pack/manifest.json` (formato del pack del motor pixmotor: sprites con hojas de `vistas × animaciones`,
`size_m`, `anchor_px`, tiles, biomas con roles `floor`, `floor_alt`, `path`, `water`, `wall`/`cliff`). El cargador
(`scripts/pack_db.gd`) no cambia cuando el pack real sustituya al provisional: basta con reemplazar la carpeta `pack/`.

Para **regenerar el pack real** (resolución base 48: 24 px/m, tiles de 24 px = 1 m, estilo pixel y transiciones orgánicas; necesita
`pixmotor-cli` compilado):

```
tools/make_pack.sh /ruta/a/pixmotor-cli
```

Lee `tools/pack_ids.txt` (sprites del catálogo), genera 8 personas (una por rol), perro, gato, cerdo y los biomas bosque, nieve y playa;
`tools/pack_post.py` añade etiquetas de bioma y los alias de edificios. La naturaleza alta usa la «escala de juego» comprimida del catálogo
(árboles de 3,5-9 m). Cada jugador recibe una persona según su nombre. El zoom por defecto es 2 (pasos enteros, píxeles nítidos).

### Suelo

`scripts/ground.gd` compone en hilos una textura por chunk: capas de rejilla dual con prioridad por terreno y bioma, variantes periódicas
desplazadas según la semilla y los detalles sueltos (hojas, ramitas, piedrecitas…) horneados en esa textura, sin colisión, según las reglas
de cada bioma y nunca sobre agua ni desniveles. A través de un desnivel no se mezclan terrenos: las caras son de tierra con el borde del
terreno superior. Mismo resultado en todos los pares (solo semilla y coordenadas). Nieve no define detalles en su bioma, así que no los tiene.
Con un pack sin `organic` (el provisional) se usa el suelo por casillas.

Para **regenerar el pack provisional** (necesita Pillow y el CLI congelado de pixmotor):

```
python3 tools/make_placeholder_pack.py --cli /ruta/a/pixmotor-cli --catalog /ruta/a/catalog
```

El provisional (16 px/m) usa fotogramas cuadrados de 32 px y un campo extra opcional `scale` por sprite para que el objeto
tenga el tamaño de `size_m` en el mundo (1 m = 16 px, humano ≈ 1,75 m). El pack real puede omitirlo (por defecto 1).
El `row` de cada animación es la primera fila de su bloque (`indice_anim × vistas + vista`).

### Hojas de personaje

`tools/pack_split.py` (lo llama `make_pack.sh`) reparte las hojas de cada persona en páginas por grupo de animaciones
(`loco`, `mov`, `comb`, `herr`; ningún lado pasa de 4096 px). El manifest guarda `anims{page,row,col}` y rutas con
`{p}`. El juego decodifica las páginas del equipo puesto bajo demanda y compone cada animación respetando `draw_order`,
con las estelas de los golpes translúcidas. Capturas: `tools/capturas_anim.gd`.

## Estructura

- `scripts/worldgen.gd` generación determinista · `ground.gd` suelo orgánico · `chunk_builder.gd` malla de terreno y acantilados
- `scripts/world.gd` streaming, diffs, recursos, edificios y RPC · `movement.gd` cinemática, trepado y daño por caída
- `scripts/main.gd` menú, cámara, entrada (teclado y mando, en `_setup_input`) · `hud.gd` interfaz y pausa · `player.gd` jugador
  · `input_hints.gd` último dispositivo usado para los textos · `sprite_actor.gd` billboards · `char_layers.gd` composición de cuerpo + equipo · `player.gd` incluye la máquina de estados
