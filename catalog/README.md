<!-- © 2026 Byleem Codex. -->
# Catálogo de recetas y entradas (DSL JSON)

El catálogo describe objetos del mundo (árboles, plantas, mobiliario, luces, herramientas, contenedores, rocas,
vehículos…) como **datos**, sin tocar C++. Hay dos tipos de archivo:

- **Receta** (`catalog/recipes/**.json`): la *plantilla* paramétrica de un tipo de objeto (huesos, partes, materiales,
  animaciones y el esquema de parámetros que verá un editor).
- **Entrada** (`catalog/entries/**.json`): un objeto concreto = receta + valores de parámetros + `variation`.
  Es lo que el usuario elige en una paleta ("Roble", "Pino nevado", "Carreta con heno").

`catalog/categories.json` define el árbol de categorías. La categoría por defecto de una receta/entrada es la ruta de
su carpeta (`recipes/naturaleza/arboles/x.json` -> `naturaleza/arboles`), salvo que el archivo indique `category`.

Un archivo puede contener un objeto o una lista de objetos. El motor C++ (`engine/`) es la única implementación.
La referencia Python (`generator/`) está congelada y no entiende este formato.

## Herramientas

```
pixmotor-cli catalog list     [--category C] [--catalog DIR]
pixmotor-cli catalog render   <entrada> [--seed S] [--anim a,b] [--view V] [--dirs N] [--size PX] [--icon] [--param K=V] --out DIR
pixmotor-cli catalog sheet    <categoría> [--sizes 16,32,64] [--seed S] [--cols N] --out FILE.png
pixmotor-cli catalog validate [--catalog DIR]
pixmotor-cli catalog export   <dir> [--variants N] [--dirs N] [--size PX] [--view V]
pixmotor-cli sizes humanoid,pig --out hoja.png         # comparativa 16/32/64 de arquetipos
```

El directorio se toma de `--catalog`, de `$PIXMOTOR_CATALOG` o de `./catalog`.
`catalog validate` construye y renderiza **cada entrada a 16, 32 y 64 px** (más 3 semillas) y comprueba que no esté vacía,
que sea cerrada a la paleta y (a 32 px) que no toque el borde del frame. Los errores llevan `archivo:ruta`
(p. ej. `catalog/recipes/x.json:parts[3].size[1]: variable desconocida 'hh' (disponibles: ...)`).

API C (`engine/include/pixmotor.h`): `pm_catalog_create/free/load_dir/load_json/categories/list_entries/entry_info/
entry_schema/entry_params/entry_animations/build_model/validate` y `pm_model_animations`. `pm_catalog_build_model(c, id, overrides,
has_seed, seed, px, &model)` devuelve un `pm_model` normal que se renderiza con `pm_renderer_create`.

## Receta: campos

```json
{
  "id": "tree.broadleaf", "label_es": "Árbol de hoja ancha", "category": "naturaleza/arboles", "tags": ["árbol"],
  "extends": "otra.receta", "abstract": false, "weathering": true,
  "params": [ ... ], "vars": { ... }, "bones": { ... }, "parts": [ ... ], "materials": { ... },
  "shadow": { ... }, "fit": 0.9, "icon": { "roll": 0, "yaw": 0 }, "weather": { ... }, "animations": [ ... ]
}
```

| Campo | Descripción |
|---|---|
| `id` | Identificador único (`familia.nombre`). |
| `label_es`, `tags`, `category` | Texto de interfaz, etiquetas de búsqueda y categoría. |
| `extends` | Hereda de otra receta (ver más abajo). |
| `abstract` | `true`: no se puede usar en entradas; solo sirve de base. |
| `weathering` | `false`: no se añaden los parámetros automáticos de desgaste (grupo `desgaste`). |
| `params` | Esquema de parámetros (mismo formato que `pm_archetype_schema`). |
| `vars` | Variables derivadas, evaluadas en orden. Se pueden usar en todo lo posterior. |
| `bones` | Objeto `nombre -> {parent, pos, rot}`. Un padre debe declararse antes que sus hijos. Admite `if`, `repeat`/`as`, `let`. |
| `parts` | Lista de partes (ver abajo). |
| `materials` | `nombre -> {ramp: "<id de rampa>" \| "$param"}`. |
| `shadow` | `{off:[x,z], ...}`: sombra manual. Si falta, se calcula sola. |
| `fit` | Escala de encuadre. Número = fijo; ausente o `"auto"` = automático (ver "Encuadre"). |
| `icon` | `{roll, yaw}` para la vista de icono (herramientas apoyadas, etc.). |
| `weather` | Valores por defecto de desgaste y rampas propias (`moss_ramp`, `dirt_ramp`). |
| `animations` | Lista de clips (ver "Animadores"). |

### Parámetros

```json
{"id":"height","label_es":"Altura","type":"float","min":0.6,"max":1.6,"step":0.01,"default":1.0,"group":"tronco"}
{"id":"lobes","type":"int","min":3,"max":8,"default":5}
{"id":"snow","type":"bool","default":false}
{"id":"leaf","type":"enum","options":[{"id":"leaf_green","label_es":"Verde"}],"default":"leaf_green"}
{"id":"leaf","type":"enum","options_family":"leaf","default":"leaf_green"}      // opciones = rampas de la familia
```

Los valores llegan a las expresiones por su `id`. Los enum se comparan con cadenas: `leaf=='leaf_green'`.

### Partes

Cada parte es un objeto con `id`, `bone`, `shape`, `material` y la geometría:

- `shape`: `ellipsoid`, `box` (usan `pos` y `size` [x,y,z]), `capsule`, `cylinder`, `cone`, `frustum`
  (usan `from`/`to` [x,y,z] y `radius`, `radius2`, o bien `pos`/`rot`/`half`).
- Coordenadas en el espacio local del hueso. Los ejes son y arriba.
- `rot`: grados (x,y,z). Todos los valores numéricos admiten expresiones: `"size": ["0.30*c", "h*0.2", 0.1]`.

Modificadores de parte:

| Campo | Efecto |
|---|---|
| `if` | La parte (o hueso) existe solo si la expresión es verdadera: `"if": "px>=32"`. |
| `repeat` + `as` | Repite N veces (máx. 512) con la variable del bucle (`as`, por defecto `i`, desde 0). |
| `let` | `{nombre: expr}`: variables locales para esa parte y sus hijas. |
| `mirror` | `"x"`, `"y"`, `"z"` o combinaciones (`"xz"`): crea las copias espejo (2 o 4 piezas). |
| `mirror_bone` | Hueso al que van las copias espejo (p. ej. rueda izquierda -> rueda derecha). |
| `jitter` | `{pos, rot, size}`: variación sembrada por parte (determinista con la semilla). |
| `parts` | Grupo anidado: las partes del grupo ven el `if`, los `let` y la variable de `repeat` del grupo (no hereda `bone` ni `material`). |
| `remove` | `true` (solo en recetas que extienden): elimina la parte heredada con ese `id`. |

Los `id` admiten interpolación `{expr}`: `"id": "leaf_{i}"`. Con `repeat` conviene incluir la variable del bucle en el `id`
para poder distinguir cada instancia en los mensajes de error.

Ejemplo de ruedas con repeat, mirror y giro (carreta):

```json
"bones": {"wheel_l": {"parent":"root","pos":["ax","R",-0.02]}, "wheel_r": {"parent":"root","pos":["-ax","R",-0.02]}},
"parts": [{"id":"spoke","repeat":"spokes/2","as":"k","bone":"wheel_l","shape":"box","rot":["k*360/spokes",0,0],
           "size":[0.008,"R*0.92",0.011],"material":"wood","mirror":"x","mirror_bone":"wheel_r"}],
"animations": [{"name":"drive","animator":"drive","params":{"wheels":["wheel_l","wheel_r"],"degrees":"720*speed/spokes"}}]
```

## Expresiones

Cualquier valor numérico, booleano o de texto en una receta puede ser un número, un booleano, una cadena o una
expresión (cadena). `$nombre` se acorta a `nombre` para referirse a un parámetro como cadena de rampa o enum.

- Operadores: `+ - * / % ^` (`^` asocia por la derecha), comparaciones `< <= > >= == !=`, lógicos `&& || !`,
  ternario `c ? a : b`, paréntesis y cadenas `'texto'` (para enums).
- Funciones: `min max clamp abs sin cos lerp floor ceil round sqrt pow rand randi choice`.
  `sin`/`cos` trabajan en **grados**. `lerp(a,b,t)`, `clamp(x,lo,hi)`, `rand(a,b)` (real en [a,b)),
  `randi(a,b)` (entero en [a,b]), `choice(a,b,c,...)` (uno de los valores).
- Constantes: `pi`, `true`, `false`.
- Variables: parámetros, `vars`, `let`, la variable del `repeat`, `px` (tamaño del frame en píxeles: 16, 32, 64…) y `seed`.
- Límites: 600 caracteres y profundidad 48. Los errores indican archivo, ruta y columna.

El azar (`rand`, `randi`, `choice`, `jitter`) es **determinista**: cada parte tiene su propio flujo PCG32 derivado de la
semilla y del id de la receta, así que añadir una parte no cambia el azar de las demás de forma impredecible, y
el mismo (receta, parámetros, semilla) da siempre los mismos píxeles en cualquier compilador.

## extends

`"extends": "furniture.chair_base"` toma el cuerpo de la receta base y aplica encima el del hijo:

- `params`, `parts` y `animations` se fusionan por clave (`id` o `name`): la misma clave sustituye; una clave nueva se añade.
- `vars`, `bones`, `materials`, `shadow`, `icon` y `weather` se fusionan por clave (el hijo gana).
- `parts_replace: true` descarta las partes heredadas.
- `{"id":"respaldo","remove":true}` elimina una parte heredada. (El `id` es el de la plantilla; no se pueden eliminar
  instancias sueltas de un `repeat`.)
- Se detectan ciclos. Una receta `abstract` no se puede instanciar.

## Entradas

```json
{"id":"oak_old_mossy","recipe":"tree.broadleaf","label_es":"Roble viejo con musgo","tags":["roble"],
 "params":{"height":1.15,"moss":0.6,"age":0.4},
 "variation":{"height":0.1,"canopy":0.1,"lobes":1.5}}
```

`params` solo cambia lo que difiere del defecto de la receta. Con **semilla** (`has_seed`), `variation` desplaza el preset:

- `float`/`int`: dispersión **absoluta** (el valor se elige uniforme en `±dispersión` y se recorta a `min..max`;
  para `int` se redondea). `"height": 0.15` = ±0,15 sobre el valor del preset.
- `enum`/`bool`: **probabilidad** (0..1) de salirse del preset hacia otra opción / de invertir el valor.
- **Sin semilla** se obtiene exactamente el preset. La variación usa `PCG32(seed, fnv1a64("var:"+id))`, independiente
  del azar de la receta.

## Desgaste (weathering)

Es una característica del **renderizador**, no de la receta: funciona en todas las vistas y direcciones, es
determinista y cerrada a la paleta (usa rampas propias `moss` y `dirt`). Cada receta recibe automáticamente cinco
parámetros en el grupo `desgaste` (salvo `"weathering": false`):

| Parámetro | Efecto |
|---|---|
| `age` | Desatura los colores hacia un neutro cálido. |
| `moss` | Musgo en las caras superiores y en zonas bajas húmedas. |
| `dirt` | Suciedad en la base y tizne. |
| `cracks` | Grietas (cortes oscuros) en la superficie. |
| `damage` | Mellas: píxeles borrados en el borde y esquinas rotas. |

Valores 0..1. `weather` en la receta fija sus defectos y puede cambiar `moss_ramp`/`dirt_ramp`.
Las grietas y el musgo se calculan con ruido en el espacio **local** del objeto, así que no "nadan" al rotar la vista.

## Animadores

Cada elemento de `animations` es `{name, animator, params, frames, fps}`. Todos los `params` aceptan expresiones.
Los parámetros admitidos por animador están en la tabla `anim_defs` (`engine/src/animators.cpp`); uno desconocido da error.
`bones` admite un comodín de prefijo (`"frond_*"`). Los clips con bucle usan fases periódicas (el frame N+1 = frame 0);
los demás empiezan y terminan en poses exactas (`u = frame/(frames-1)`).

| Animador | Uso | Parámetros |
|---|---|---|
| `static` | Pose de reposo. | - |
| `sway` | Viento en cadena de huesos. | `bones amp freq lag lag_by_height gust power axis_mix preset` (`gentle gusty palm grass`) |
| `flicker` | Llama. | `bones amp lean shift shift_thr` |
| `bob` | Flotar/cabecear. | `bones amp freq roll pitch spread` |
| `spin` | Giro continuo. | `bones axis degrees` |
| `hinge` | Abrir/cerrar (sin bucle). | `bones axis angle reverse dx dy dz` |
| `pulse` | Respiración de escala. | `bones amp freq squash shift shift_thr` |
| `stages` | Un parámetro de la receta pasa de `from` a `to` en N frames (cultivo). | `param from to` |
| `crack` | Grietas crecientes. | `max damage` |
| `shake` | Golpe amortiguado (sin bucle). | `bones amp cycles decay power shift` |
| `fall` | Caída con rebote (sin bucle). | `bone axis angle bounce dx` |
| `shatter` | Rotura: trozos con gravedad, giro, un rebote, encogen y se desvanecen, más píxeles de escombro. | `chunks debris speed gravity spin bounce shrink` |
| `drive` | Vehículo en marcha: ruedas + rebote. | `wheels body axis degrees bob rock freq` |
| `biped`, `quadruped` | Marchas de personaje con el esqueleto de la receta. | los del arquetipo |

Notas:

- `stages` y `crack` generan un modelo por etapa (se vuelven a construir con el mismo encuadre y ancla).
- `shatter` es un efecto 2D sobre la silueta renderizada (trozos Voronoi con bordes ruidosos): sirve en cualquier
  vista y dirección y respeta la paleta, pero los trozos no son geometría 3D.
- Las poses admiten escala por hueso y desplazamiento de rampa (`shift`), que usan `flicker` y `pulse`.

## Encuadre, ancla y escala

Si la receta **no** define `fit`, el motor mide la geometría en reposo (a 40° de cabeceo) y ajusta `fit` y `anchor_y`
para que el objeto llene el frame con margen y apoye en el suelo. Eso hace que cualquier receta salga bien
a la primera, pero **todos los objetos llenan su frame**: un arbusto y un roble ocuparán lo mismo. Para tamaños
relativos reales (una flor más pequeña que un árbol) fija un `fit` numérico en la receta y deja el resto a ojo.
Con `fit` explícito se desactiva el ancla automática; revisa que `catalog validate` no avise de "toca el borde".

Las animaciones `stages`/`crack` usan el `fit` máximo de todas las etapas para que el objeto no salte de tamaño.

## 16, 32 y 64 px (LOD)

Todo sprite debe poder generarse a 16, 32 y 64 px (`--size`, o `px` en `pm_catalog_build_model`).

- La variable **`px`** permite quitar detalle: `"if": "px>=32"` en radios, nervaduras, tornillos, hojas pequeñas.
- A ≤16 px el renderizador aplica reglas propias: contorno exterior más claro (sin contorno interior), rampas de
  4 tonos reducidas a 3, cobertura de muestreo menor y limpieza que **conserva** rasgos finos (no elimina píxeles
  huérfanos de 1 px que son parte de la silueta).
- Los rasgos de 1 px se mantienen: una vela o un mango fino no deben desaparecer, por eso conviene dibujarlos
  con un grosor mínimo de ~1/`px` del frame.

## Buenas prácticas para siluetas legibles a 32 px

1. **Silueta primero.** Una forma reconocible en negro (copa + tronco, caja + tapa). Los detalles solo ayudan.
2. **Pocas formas grandes**: 3-6 volúmenes principales; el resto son parejas `mirror` o `repeat` pequeños con `if: "px>=32"`.
3. **Contraste de valor** entre partes vecinas (usa materiales distintos o `*_shade`), no solo de tono.
4. **Grosores mínimos**: a 32 px, un elemento de menos de ~0,03 unidades queda en 1 px o desaparece. Engrosa asas, patas y radios.
5. **Evita simetrías perfectas** con `jitter` pequeño (`pos` 0.02, `size` 0.1) y deja que `variation` haga el resto.
6. **Pruébalo a 16, 32 y 64**: `pixmotor-cli catalog sheet <categoría> --sizes 16,32,64 --out hoja.png`.
7. **Rampas, no colores sueltos**: el desgaste y la paleta cerrada solo funcionan con rampas del motor.
8. **Animaciones sutiles**: amplitudes de 1-3° en la punta del árbol bastan a 32 px; más se ve como un temblor.
9. Mantén `catalog validate` sin errores ni avisos antes de subir cambios (también corre en CI).

## Tiles y biomas

El sistema de tiles (hito 5a) comparte carpeta con el catálogo pero es independiente de él: `catalog/tiles/<categoría>/*.json`
(recetas de tile, muro y roca) y `catalog/biomes/*.json` (biomas). `pixmotor-cli catalog validate` no los toca;
`pixmotor-cli tiles validate` construye todo a 16, 24, 32 y 64 px y los 4 estados de cada bioma.
A la resolución base 48 (24 px por metro) un tile mide 24 px = 1 m (`--size 24`).

### Estilo "pixel" (opcional)

`--style pixel` en cualquier subcomando de `tiles` (y en `pack`), o `"style":"pixel"` en el JSON de un bioma, repinta los
tiles como píxel art: rampas con giro de tono, matas, guijarros, biseles, estratos, tejas, olas y limpieza de píxeles
sueltos sin romper la continuidad (`tiles validate --style pixel`). En `tiles autotile`, `--style` sigue siendo también el
preajuste de borde; para combinar ambos se usa `--style grass --art pixel`. Sin la opción la salida no cambia.

### Transiciones orgánicas y detalles sueltos (opcional)

`--transitions organic` en `tiles preview-map` y `tiles biome` (sin la opción la salida no cambia). `tiles scatter --size 24 --out hoja.png`
dibuja todas las variantes de detalles.

- **Bordes**: rejilla dual (medio tile desplazada) con 16 máscaras de esquina y 64 variantes por posición (periodo 8). El terreno
  superior solapa al inferior con labio, sombra, briznas o granos según su tipo (`grass`, `soft`, `hard`); el agua recibe orilla.
- **Antirrepetición**: cada suelo se genera como superbloque de 8x8 tiles sin costuras y con manchas suaves de tono.
- **Claves de bioma**: `transitions` = `{"order":[de abajo arriba], "edges":{rol:tipo}, "params":{rol:{...}}, "stumps":n, "macro":0.055}`
  (orden por defecto: water, edge, path, floor_alt, floor) y `scatter` = lista de reglas
  `{"kind", "on":[roles], "density", "near":"edge|water|wall|stump|rock", "radius", "boost", "only", "cluster", "variants", "colors"}`.
  Tipos: twig, leaf, petal, pebble, tuft, clover, mushroom, flower, root, puddle, crack, moss, ripple, shell, stump.
- **Godot**: `tiles biome ... --transitions organic` añade los PNG `*_org_*`, `*_det_*` y la tabla de reglas `*_organico.json`
  (atlas: columna = máscara, fila = posición del vértice módulo 8).

### Receta de tile

```json
{"id":"floor.grass","label_es":"Césped","tags":["hierba"],"category":"suelos",
 "params":[{"id":"tufts","label_es":"Matas","type":"float","min":0,"max":40,"default":14}],
 "gen":{"type":"grass","ramp":"grass","tufts":"tufts"},
 "animation":{"frames":6,"fps":5}}
```

- `params`: igual que en las recetas de modelos (`float`, `int`, `bool`, `enum` con `options` u `options_ramps`).
  Cada receta recibe además los parámetros de **desgaste** `age`, `moss`, `dirt`, `cracks`, `damage` (0..1).
- `gen.type`: `grass dirt sand snow slabs cobble bricks planks tiles marble carpet gravel water lava ice cave_rock road flat`
  y los de superposición con alfa `rubble rock`. Las claves de `gen` aceptan números, cadenas, `"$param"` (valor de enum/rampa)
  y **expresiones** del parser de recetas (`"n*2"`, `"px/8"`). Una clave desconocida es un error con la lista de las válidas.
- `extends`: hereda `params` y `gen` de otra receta y los combina (los parámetros se sustituyen por `id`).
- `animation.frames` (4-8) y `fps`: el agua y la lava son periódicas en el tiempo, así que el último frame enlaza con el primero.
- `kind`: `tile` (por defecto), `rock` (rocas y escombros, con alfa) o `feature`; es `wall` si la receta tiene la clave `wall`.
- Todos los generadores son **funciones de coordenadas con módulo** (ruido periódico): el tile no tiene costura, es
  determinista (PCG32 + semilla) y su paleta es la de las rampas usadas (`pixmotor-cli tiles ramps` las lista).

### Autotiles

`pixmotor-cli tiles autotile <A> <B|none> --style grass|curb|shore|dark|shadow|rim [--mode blob47|corners16] --out atlas.png --tres ts.tres`.
La pieza de A se dibuja sobre B con un borde de ruido; `--spec` admite `inset`, `noise`, `noise_freq`, `round` y `trims`
(rampas de borde: `side` a|b, `dirs` `all` o letras `NESW` o `=S`, `ramp`, `width`, `tone`, `jitter`, `fringe`, `alpha`).
`blob47` genera las 47 piezas de *Match Corners and Sides* y escribe un `.tres` de Godot 4 con `terrain_set_0/mode = 0`
y `terrains_peering_bit/*`; `corners16` usa `mode = 1`. Los bordes de cada pieza dependen solo de los vecinos que los tocan,
así que cualquier combinación de vecinos encaja.

### Muros 3/4

Una receta con clave `wall` produce: **tapas** (47 piezas blob sobre la huella, borde claro), **frentes** de 1 a 3 filas
(`r<fila>_L<izq>R<der>`; extremo 0 continúa, 1 abierto, 2 pegado a otro muro) con cornisa, zócalo claro y sombra suave, la
pieza `wall_shadow` y **ornamentos** (`window_square window_arched window_barred window_stained window_broken door_wood
door_iron arch_open gate door_wood_broken pillar torch torch_lit banner`). Claves de `wall`: `height`, `cap`, `cornice`,
`trim`, `frame`, `glass`, `door`, `metal`, `cloth`, `stone`, `pillar`, `outline`. Hoja de piezas: `pixmotor-cli tiles wall <receta> --height 2 --out hoja.png`.

### Rocas rompibles

`pixmotor-cli tiles render rock.boulder` y la API `breakable` dan 4 etapas de grietas (0..3), escombros (`rubble.*`) y una tira
de *shatter* de 6 frames. Los biomas la exportan como `rock_stage0..3`, `rubble` y `rock_shatter`.

### Entradas de tile (`tile_entries`)

Una *receta* (`catalog/tiles/`) es el generador con sus parámetros; una *entrada* (`catalog/tile_entries/<categoría>/*.json`) es una
variante concreta lista para usar: receta + valores + variación. Pensadas para escribir cientos sin tocar el motor. Cada archivo es un
array; la categoría es la carpeta (`suelos/exterior`, `muros/ornamentos`...).

```json
[{"id":"suelo.cesped_florido","label_es":"Césped florido","recipe":"floor.grass","tags":["hierba","flores"],
  "params":{"flowers":6},"variation":{"mottle":[0.25,0.4]}},
 {"id":"ornamento.ventana_arco_castillo","label_es":"Ventana en arco","recipe":"wall.castle","feature":"window_arched","tags":["ventana"]},
 {"id":"pareja.cesped_tierra","label_es":"Césped sobre tierra","pair":["suelo.cesped_florido","suelo.tierra_rodadas"],"style":"grass","tags":["transición"]}]
```

- Campos: `id` (minúsculas, dígitos, `_` y `.`; único en todo el catálogo), `label_es`, `recipe`, `params` (valores fijos; también
  `age/moss/dirt/cracks/damage`), `variation`, `tags` (al menos uno), `kind` opcional (se deduce de la receta), `seed` opcional,
  `gen`/`wall`/`animation` para sobrescribir partes de la receta sin crear otra, y `height` en muros.
- `variation`: por parámetro `[min,max]` (número en rango), `["a","b"]` (elige uno) o una lista de números; se sortea con la semilla de
  quien la pide (cada bioma/rol/semilla da una variante distinta, siempre la misma para la misma semilla).
- **Ornamentos**: con `feature` sobre una receta de muro (`window_square`, `window_arched`, `window_barred`, `window_stained`,
  `window_broken`, `door_wood`, `door_iron`, `arch_open`, `gate`, `door_wood_broken`, `pillar`, `torch`, `torch_lit`, `banner`).
- **Parejas**: `pair:[A,B]` (entradas o recetas; `B` puede ser `"none"`), `style` (`grass`, `curb`, `shore`, `dark`, `shadow`, `rim`) y
  opcionalmente `trim_ramp`, `trim2_ramp`, `mode` (`blob47`/`corners16`) o `spec`.
- Los biomas usan una entrada en un rol con `"entry":"suelo.cesped_florido"` (en vez de `recipe`); `params` del rol se aplican encima y el
  desgaste del estado se suma al de la entrada.
- Comandos: `tiles entries list [--category C]`, `tiles entries info <id>`, `tiles entries sheet <categoría|all> --size 16|32` (hoja
  etiquetada con muestras 2x2 para ver las costuras), `tiles entries render <id> [--seed S] [--gif]`. `tiles validate` construye cada
  entrada a 16/32/64 px y con 2 semillas y comprueba: continuidad (sin costura), paleta cerrada, bucle de las animaciones, piezas de muro
  y empalmes de vías y parejas. Los errores salen como `archivo:id@px/sN`. Con hilos en nativo (`--jobs N`); en WASM va en serie.
- API C: `pm_tiles_entries_categories/list/info/schema/params/render`, igual que `pm_catalog_*`.

**Guía rápida de autoría**

1. Parte de una receta existente y cambia pocos parámetros; para otro aspecto usa `variation` en lugar de duplicar entradas.
2. Legible a 16 px: pocos tonos (3 a 5), juntas de 1 px, formas de 3 px o más, nada de ruido fino. Mira siempre `tiles entries sheet`
   a 16 px antes que a 32.
3. Evitar repetición: sube el número de piezas (`cells`, `boards`) con moderación y combina 2 o 3 entradas del mismo rol en vez de una
   textura enorme; `moss` ~0.5 da musgo en juntas y base, 1 es denso pero la piedra se sigue leyendo.
4. Un ornamento no es una receta nueva: reutiliza el muro y elige `feature`. Una transición es una pareja, no un tile pintado.
5. Elige una etiqueta de `tags` por material, lugar y época; ayudan a buscar entre cientos de entradas.

**Tipos nuevos de receta** (cada uno con receta y entrada de ejemplo): vallas y empalizadas (`gen fence`: `logs`, `pickets`, `rails`) y
setos (`hedge`) como muros; acantilados (`cliff`) como muro de 1-2 filas con tapa de hierba o grava; escaleras (`stairs`: `dir`, `face`,
`steps`); puentes (`bridge`: madera o piedra, `dir`); tierra arada (`farmland`, con `crop`); tejados (`roof`: `thatch`, `clay`, `slate`,
`shingle`, y `piece` = `surface`, `ridge`, `eave`, `edge_l`, `edge_r`); suelos `tatami` y `parquet`; `sidewalk` (con `kerb`) y marcas viales
(`road`: añade `stopline` y `parking`); vías (`rails`, 16 piezas por máscara N=1 E=2 S=4 O=8: rectas, curvas, bifurcaciones y cruce) y
calcomanías (`decal`: `cracks`, `puddle`, `leaves`, `stain`, `footprints`, con alfa).

### Biomas

```json
{"id":"castillo","label_es":"Castillo","tags":["medieval"],
 "tiles":{"floor":{"recipe":"floor.grass"},
          "floor_alt":{"recipe":"floor.dirt","autotile":{"style":"grass","trim_ramp":"grass"},"over":"floor"},
          "floor_in":{"recipe":"floor.flagstone"},
          "path":{"recipe":"floor.cobble","params":{"ramp":"flag"},"autotile":{"style":"curb","trim_ramp":"wall_stone"}},
          "water":{"recipe":"liquid.water","autotile":{"style":"shore","trim_ramp":"foam"}},
          "wall":{"recipe":"wall.castle","height":2,"rubble":"rubble.stone","features":{"door":"door_wood","window":"window_arched"}},
          "rock":{"recipe":"rock.boulder","rubble":"rubble.stone"}},
 "props":{"categories":["mobiliario","iluminacion"],"tags":["medieval"],"density":0.1},
 "states":{"ruinas":{"weathering":{"cracks":0.9},"rubble":0.5}}}
```

- Roles: `floor` (obligatorio), `floor_alt`, `floor_in`, `path`, `water`, `edge`, `wall`, `rock` y `decor*`. Con `autotile` el rol es un
  terreno (47 piezas sobre `over`, por defecto `floor`); `terrain_names` renombra los terrenos (por ejemplo `Barro`, `Pasto`, `Piedras`, `Camino`).
- Estados de conservación `nuevo`, `gastado`, `musgoso`, `ruinas`: fijan `age/moss/dirt/cracks/damage` en cada tile (multiplicados por un
  factor según el generador: el agua no se desgasta, la hierba no se agrieta; se cambia con `wx` en el rol), `swaps` (ornamentos
  sustitutos, p. ej. `window_square` por `window_broken`), `rubble` (fracción de muro derruido en el mapa de ejemplo) y `broken`.
- `props.categories`/`tags` enlazan con el catálogo de objetos (`catalog/categories.json`).
- `pixmotor-cli tiles biome <id> --state musgoso --size 32 --out dir` exporta atlas PNG, `<id>_<estado>_<px>.tres` y `.json`;
  `tiles preview-map` dibuja un mapa de ejemplo (sala amurallada, puerta, ventanas, estanque, rocas) y `--gif` anima el agua.
- API C: `pm_tiles_*` (cargar, listar, `render`, `autotile`, `wall`, `validate`) y `pm_tile_pack_*` (paquete de un bioma: meta JSON,
  PNG de cada fuente, `.tres`, mapa de vista previa). Demo: `python3 catalog/make_tiles_demo.py` -> `catalog/out_demo/tiles/`.

## Paquete JSON (web y escritorio)

Para cargar el catálogo sin sistema de archivos (WebAssembly) y sin pasar rutas al motor (app de escritorio), la carpeta se
empaqueta como `{format:1, categories, recipes:[{source, category, data}], entries:[…]}` (`category` = carpeta del archivo
dentro de `recipes/` o `entries/`) y se carga con `pm_catalog_load_json`. `creator/tools/bundle_catalog.js` lo genera para la
web (`creator/dist/catalog-data.js`, lo hace `creator/build.sh`) y `desktop/src/catalog_bundle.cpp` lo lee de disco.

## Escala real y paquetes de juego

Por defecto cada sprite se encuadra para llenar un frame cuadrado (un arbusto y un roble ocupan lo mismo). El modo **escala real**
(opt-in) fija una unidad por píxel y deja que el lienzo crezca con el objeto.

**Definición.** El modo de resolución (16, 32, 64) es el tamaño del frame de un personaje. `px_per_m = modo/2` (8, 16, 32 px por metro).
A 32: 1 px = 6,25 cm, 1 tile de 16 px = 1 m, un humano de 1,75 m mide ~25 px de alto en el frame de 32 (la cámara `rpg34` tiene **40° de cabeceo**,
así que las alturas se acortan por cos 40° = 0,77 y la huella se comprime por sen 40° = 0,64). Los tiles tienen `tile_px = modo/2` (16 a modo 32,
32 a modo 64; a modo 16 los tiles no bajan de 16 px, por lo que 1 tile = 2 m y el manifest lo indica en `tile_m`).

**Motor.** `pixmotor-cli render|catalog render <id> --scale real --res 32` (o la opción `"scale":"real"` del renderer, con `"size"` = modo).
El frame es NO cuadrado y se calcula una vez por asset: caja de todas las partes en todas las poses de todas las animaciones, proyectada con los 8
acimuts de 45° (+ sombra y 2 px de margen). `pm_renderer_frame_size` devuelve ancho y alto; `pm_renderer_anchor` el suelo (centro horizontal, y entero),
idéntico en todas las celdas. El metadato JSON añade `scale` (`px_per_m`, `size_m` [ancho, fondo, alto], `anchor_px`).
Los modos existentes no cambian (los goldens son idénticos).

**Tabla `catalog/escala_real.json`.** Las recetas están normalizadas (~1 unidad); la tabla dice cuántos metros mide cada cosa y el motor escala el modelo
de forma uniforme (`asset.real_scale`, metros por unidad), sin tocar la geometría. Prioridad: `entries` (o `size_m` en la entrada) > `recipes` > `categories`
(se aplica a cada receta sin objetivo propio) > ninguno (1 unidad = 1 m). Objetivo: `{"h": m}` alto, `{"l": m}` lado horizontal mayor, `{"max": m}` mayor
dimensión; en receta/categoría se mide con los parámetros por defecto, así las variantes conservan proporciones. `range` = rango plausible para la auditoría.

**Escala de juego para la naturaleza alta.** Personas, mobiliario, vehículos y objetos usan escala real, pero los árboles y los cactus columnares usan una
escala de juego comprimida para que quepan en pantalla: árboles normales 3,5-6 m, jóvenes 2,5-4 m, grandes/viejos hasta ~8 m y gigantes (secuoya, selva)
limitados a ~9 m; arbustos y setos <= ~2 m; cactus columnares <= 3 m. Los rangos de auditoría reflejan esta escala.
`archetypes` hace lo mismo con personajes y animales.

```
pixmotor-cli catalog audit [--category C] [--out informe.json]   # tamaño en metros de cada entrada frente a su rango; sale 1 si hay valores fuera
pixmotor-cli catalog measure                                     # TSV id categoría receta ancho fondo alto
```

## Vistas (cámara rotable)

Cada objeto se renderiza con 8 vistas (pasos de 45°), con la misma convención que las 8 direcciones de los personajes: vista k = azimut de cámara -45°·k
(0 abajo/frente, 1 abajo-derecha, 2 derecha, 3 arriba-derecha, 4 arriba, 5 arriba-izquierda, 6 izquierda, 7 abajo-izquierda). Los objetos simétricos
guardan menos vistas únicas: `views` = 1 (todas idénticas) o 4 (la vista k+4 repite la k); `view_map[k]` da la fila almacenada de la vista lógica k.

## Paquete de juego (`pack`)

```
pixmotor-cli pack --catalog catalog --res 32 --out DIR [--ids archivo|a,b] [--categories a,b] [--characters humanoid,dog,persona:7:herrero] [--keep-anims idle,walk] [--max-sheet-kb N] [--tiles id,id] [--biome bosque,desierto] [--state nuevo] [--seed N] [--style pixel] [--transitions organic]
```

`--style pixel` aplica el estilo pixel a sprites, personajes y tiles (a `--res 48` las personas usan además la variante de detalle intermedio).

Sin `--ids` ni `--categories` empaqueta todo el catálogo. Salida: `DIR/manifest.json`, `sprites/<id>.png`, `characters/<id>.png`, `tiles/<id>.png`.

```json
{"version":1,"res":32,"px_per_m":16,"tile_px":16,"tile_m":1,"camera_pitch_deg":40,
 "sprites":[{"id":"nat_oak","category":"naturaleza/arboles","png":"sprites/nat_oak.png","frame_w":218,"frame_h":247,"views":8,"view_map":[0,1,2,3,4,5,6,7],
   "anims":{"idle":{"row":0,"frames":8,"fps":6,"loop":true},"fall":{"row":24,"frames":10,"fps":10,"loop":false,"break":true}},
   "size_m":[8.16,8.08,11.0],"anchor_px":[109,159],"breakable":true,"break_anims":["fall"],"tags":[...]}],
 "characters":[{...misma forma, views = 8 direcciones, anims walk/idle/run, "directions":[...]}],
 "tiles":[{"id":"bosque.floor","png":"tiles/bosque.floor.png","kind":"floor|wall|liquid|decal|rock|rock_break","type":"tile|autotile|wall|breakable|strip",
   "frames":1,"fps":0,"autotile":"blob47|corners16|none","atlas":{...celdas con máscara y posición...}}],
 "biomes":[{"id":"bosque","roles":{"floor":"bosque.floor","water":"bosque.water",...},"props":{...},"terrains":[...]}]}
```

**Hoja de un sprite:** celdas de `frame_w` x `frame_h`; fila = `indice_anim*views + vista_almacenada`, columnas = fotogramas. `anims.<n>.row` ya vale
`indice_anim*views`; para la vista lógica k (0..7) usa la fila `row + view_map[k]`. `anchor_px` es el punto del suelo bajo el objeto, común a todas las celdas:
dibuja la celda de modo que ese punto caiga en la posición del mundo. `size_m` = [ancho, fondo, alto] en reposo. Las animaciones de rotura (`stages`/`crack`,
`shatter`, `fall`) van marcadas con `"break": true` y el sprite con `"breakable": true`. Los frames de entradas con rotura incluyen holgura para los trozos.
Los biomas resuelven sus roles a ids de tile del paquete (`<bioma>.<rol>`).

**Transiciones orgánicas y detalles (`--transitions organic`).** Cada bioma añade `organic` (rutas relativas al paquete, PNG en `tiles/<bioma>_org_*` y `tiles/<bioma>_det_*`):

```json
"organic":{"tile_px":24,"periodo":8,"regla":"texto con la regla de la rejilla dual",
 "capas":[{"indice":0,"rol":"water","borde":"liquid","superbloque":"tiles/bosque_org_water_base.png","frames":6},
          {"indice":1,"rol":"path","borde":"soft","superbloque":"...","frames":1,"atlas":"tiles/bosque_org_path_bordes.png"}],
 "orilla":"tiles/bosque_org_orilla.png","interior":"tiles/bosque_org_interior.png",
 "detalles":[{"tipo":"leaf","atlas":"tiles/bosque_det_2_leaf.png","celda_w":12,"celda_h":11,"variantes":18,"sobre":["floor","path"],
              "densidad":0.16,"cerca":"stump","radio":2.5,"agrupacion":0.85,"impulso":4,"solo_cerca":false}]}
```

`capas` va de abajo arriba. El superbloque mide `periodo × periodo` tiles (los frames, en horizontal); el atlas de bordes tiene 16 columnas (máscara) y
`periodo²` filas. `detalles` es una tira de variantes por regla; `densidad` = elementos por tile, `cerca`/`radio`/`impulso`/`solo_cerca` como en las reglas
`scatter` del bioma. El juego decide dónde colocarlos (conviene hacerlo de forma determinista con su semilla).

## Bloques de construcción (`catalog/blocks/`, categoría `construccion/bloques`)

Piezas para construir casas celda a celda. Datos en `catalog/blocks/*.json` (`id` = `bloque_<pieza>_<material>`, `ramps`
`main/joint/trim/door`); la geometría pixel art es `engine/src/blocks.cpp` (no usa el trazador 3D, para que encajen al píxel).
`pixmotor-cli catalog blocks [--ids a,b] [--out DIR]` las lista o exporta; `catalog validate` las comprueba.
Evidencia: `out_demo/construccion/bloques/` (`python3 catalog/make_demo_bloques.py <dir blocks> <persona_idle.png> <salida>`).

**Rejilla (solo res 48 = 24 px/m).** Celda de 1 m = **24 px de ancho x 16 px de fondo**; nivel = **18 px** (~0,98 m). Es la cámara
`rpg34` redondeada a enteros (cabeceo ~42° frente a 40°). Un muro son 3 niveles = 54 px (~2,94 m); la puerta ocupa los 3 niveles
y su hueco con marco mide 24 x 38 px (1 m x ~2,1 m). Muro, murete: grosor 0,5 m centrado en la celda.

**Fotogramas y ancla.** PNG en rejilla de celdas `frame_w` (24) x `frame_h`, índice = `fila*cols + columna`, nombres en `frames`.
Ancla `[12, frame_h]` = centro del borde SUR de la huella, en el suelo. Una pieza en la celda (cx, cz) a nivel `lvl` px se dibuja con
su borde inferior en `y = (cz+1)*16 - lvl`, `x = cx*24`. Orden de pintado: filas de norte a sur y, dentro de cada fila, de abajo arriba;
los tejados se pintan después de los muros.

| pieza | frame_h | fotogramas |
|---|---|---|
| `muro` | 34 | 16 columnas = máscara; fila 0 `normal`, fila 1 `apilado` |
| `murete` / `cerca` | 25 / 34 | 16 columnas = máscara |
| `poste` | 34 | `normal`, `apilado` |
| `puerta` | 70 | fila `cerrada_*`, fila `abierta_*`; columnas `s n e o` |
| `ventana` | 34 | fila `normal_*`, fila `apilado_*`; columnas `s n e o` (va en el nivel 1) |
| `escalera` | 34 | `sube_n sube_e sube_s sube_o` (dirección hacia donde sube; 1 nivel) |
| `hastial` | 28 | `oeste este centro lleno` (triángulo de fachada bajo faldones este/oeste) |
| `suelo` | 24 | fila `textura_0..3` (cenital 24x24, para suelo 3D o tiles); fila `plano_0..3` (24x16 pegado abajo, para 2D) |
| `tejado` | 34 | `sur norte este oeste cumbrera_eo cumbrera_ns caballete_eo caballete_ns plano`, extremos `sur_o sur_e norte_o norte_e cumbrera_eo_o cumbrera_eo_e`, `sombra_alero` |

**Máscara** (columna 0..15): N=1, E=2, S=4, O=8 = hay muro/murete/cerca (o puerta/ventana) en esa vecina. Así salen aislado, extremos,
rectos, esquinas, T y cruz. **Apilado:** si hay otro bloque justo encima se usa la fila `apilado` (sin cara superior ni labio de luz);
el bloque más alto usa `normal`. En tramos puramente norte-sur, `apilado` puede estar vacío (no se ve ninguna cara). Para muros de 3
niveles: `apilado`, `apilado`, `normal` a `lvl` 0, 18 y 36.

**Tejados.** El nombre es la dirección hacia la que baja el faldón. Cada celda sube 12 px (~0,67 m): la fila k de un faldón va a
`lvl = 54 + 12*k`. Fondo impar: `sur`..., `cumbrera_eo`, ...`norte`. Fondo par: `sur` y `norte` se encuentran y se añade
`caballete_eo` en la primera celda norte-del-encuentro (se pinta en su borde norte, `lvl` de la última fila `sur`). Cumbrera norte-sur:
`oeste`, `cumbrera_ns` (ancho impar), `este`; con ancho par `caballete_ns` en el borde oeste de la primera celda `este`; debajo,
`hastial` (y `lleno` para las filas de relleno). `sombra_alero` (semitransparente) va en la celda del alero sur a `lvl - 5`,
antes de pintar el tejado.

**Cámara rotable.** Hay 4 orientaciones cardinales. Con la cámara girada 90·k, el juego rota los bits de máscara y la orientación
(`s`->`o`->`n`->`e`) antes de elegir fotograma. En los pasos de 45° se usa el cardinal más cercano (no hay sprites isométricos:
las juntas pueden no casar; conviene fijar la cámara a múltiplos de 90° al construir).

**Paquete.** `pixmotor-cli pack --res 48` incluye todos los bloques (`blocks/<id>.png`, lista `blocks` y `block_grid` en el manifest),
también con `--ids`. `--blocks none` los omite, `--blocks id1,id2` elige. A otras resoluciones se omiten con aviso.

## Personajes (arquetipo `persona`)

`persona` es el humano por defecto (el `humanoid` antiguo se conserva sin cambios). Cuerpo generativo con proporciones
correlacionadas (edad, constitución, altura, estilización de cabeza; 1 u = 2,13 m, `meta.real_height_m` y `meta.units_per_m`
en el asset), ropa por capas, peinados, sombreros, accesorios, objetos en mano y roles (`role`: aldeano, granjero, herrero,
minero, guardia, mercader, aventurero, mago). Los parámetros de ropa valen `auto` = derivado de rol + `outfit_seed`.
Demos en `catalog/out_demo/personajes_v2/`. Nueva primitiva `taper` (cono redondeado con `radius` y `radius2`).

### Animaciones de juego y equipamiento (paquete)

`pixmotor-cli pack` exporta cada `persona` con el juego completo de animaciones (8 direcciones): walk, idle, run, sprint,
idle_alt, jump_start, jump_air, fall, land, crouch, crouch_walk, roll, climb_ledge, hurt, death, push, pick_up, interact,
attack_slash1, attack_slash2 (combo), attack_heavy, block, block_walk, use_pickaxe, use_axe, use_tool. No incluye nado ni arco.

Archivos por personaje:

- `characters/<id>.png`: cuerpo con su equipamiento natural ya compuesto (lo que usa el sandbox actual).
- `characters/<id>/base.png`: cuerpo sin sombrero, capa, mochila ni objetos.
- `characters/<id>/<ranura>_<pieza>.png`: capas con la misma rejilla y ancla. Ranuras: `main_hand` (sword, pickaxe, axe,
  hammer, staff, torch, hoe, spear), `off_hand` (shield_round, shield_heater, shield_tower), `head` (helmet, miner, hood,
  cap, straw, wizard), `body` (leather, chain, plate), `back` (cape, backpack). El material se decide por semilla.

Campos del manifest (dentro de cada entrada de `characters`):

```json
{
  "png": "characters/persona_8_guardia.png", "base_png": "characters/persona_8_guardia/base.png",
  "frame_w": 66, "frame_h": 69, "views": 8, "anchor_px": [33, 46],
  "anims": {"roll": {"row": 40, "col": 0, "frames": 10, "fps": 18, "loop": false, "root_motion_m": [[0, 0], [0, 0.08]]},
            "use_pickaxe": {"row": 80, "col": 0, "frames": 8, "fps": 11, "loop": true, "events": [{"frame": 5, "name": "hit"}]}},
  "equipment": [{"slot": "main_hand", "id": "sword", "material": "steel", "png": "characters/persona_8_guardia/main_hand_sword.png"}],
  "loadout": {"main_hand": "spear", "head": "helmet"},
  "draw_order": {"walk": [["back", "body", "off_hand", "head", "main_hand"], "... una lista por vista (8)"]}
}
```

- Celda: fila `row + view_map[k]`, columna `col + fotograma`.
- Composición: `base_png` y encima las capas puestas, en el orden `draw_order[anim][k]` (de atrás hacia delante). El orden
  es uno por animación y vista, no por fotograma.
- `root_motion_m`: `[arriba, adelante]` en metros por fotograma; el juego desplaza el nodo (roll, climb_ledge). En el salto
  la altura la pone el juego.
- `equipment_materials` (raíz del manifest): 5 tonos y contorno de wood, iron, steel y gold para recolorear por sustitución.
- Las estelas de golpe son píxeles semitransparentes: en Godot usa mezcla alfa (no `ALPHA_CUT_DISCARD`) para verlas.

Demos en `catalog/out_demo/personajes_v2/animaciones_48/`.

## Sonido

Generador procedural de efectos y ambientes: **receta JSON + semilla → WAV** (16 bits, 44,1 kHz). La misma receta, semilla y
variante dan siempre las mismas muestras. Recetas en `catalog/sonidos/recetas/` (admite subcarpetas; un `id` único por receta).
Código en `engine/src/audio/` (API en `audio.hpp`), sin dependencias.

### Uso

```
pixmotor-cli audio render <receta.json|id> --out DIR [--seed S] [--variants N]
pixmotor-cli audio batch <dir> --out DIR [--seed S] [--variants N] [--jobs N]
pixmotor-cli audio validate [receta|dir]                 # por defecto catalog/sonidos/recetas (acepta --catalog DIR)
python3 catalog/sonidos/tools/analizar.py DIR            # PNG de onda y espectrograma, métricas y demo_mezcla.wav (tras batch)
```

Salida: `<id>_01.wav`, `<id>_02.wav`... `batch` replica las subcarpetas y escribe `sonidos.json`
(`{semilla, sonidos: [{id, categoria, loop, archivos, segundos}]}`), pensado para la integración en el juego.

### Receta

| Campo | Significado |
|---|---|
| `id`, `categoria`, `descripcion` | `id` es el nombre del archivo y parte de la semilla (renombrar cambia el sonido) |
| `duracion` | segundos (0,02 a 120). Sin bucle, el silencio final (-60 dB) se recorta |
| `variantes` | 1 a 64 (pasos: 6 a 8) |
| `canales` | 1 (por defecto) o 2 |
| `loop`, `crossfade` | bucle sin costura: la cola se funde con el inicio durante `crossfade` s |
| `pico_db` | pico final, de -60 a -1 (por defecto -1). Fija el volumen relativo entre sonidos |
| `sonoridad_db` | opcional: RMS de la ventana de 100 ms más fuerte (el pico nunca supera `pico_db`) |
| `capas` | lista de generadores que se suman |
| `fx` | efectos sobre la mezcla (en bucles, después se funde la unión) |

Niveles usados: pasos -9, interfaz -8 a -10, movimiento -6 a -9, combate y golpes -3, ambientes -6.

**Parámetros**: número, `[min,max]` (se sortea una vez por variante), `{"log":[min,max]}` o `{"elegir":[...]}`.
`freq` (de `osc`, `fm`, `anillo`), `freq2`, `ancho`, `indice` y `corte` admiten además automatización:
`{"de":500,"a":2000,"t":0.1,"curva":"exp|lin"}` o `{"puntos":[[t,v],...]}`.
Las claves desconocidas son un error; las que empiezan por `_` y `nota` se ignoran.

**Capa** (comunes): `tipo`, `t` (inicio, s), `dur`, `ganancia_db` (nivel de **pico** de la capa: cada capa se normaliza),
`pan` (-1..1, solo estéreo), `env`, `fx`, `repetir` `{"veces","cada","decae_db","semitonos"}` (`semitonos` afecta a `osc`,
`fm`, `anillo`, `modal`, `cuerda` y `clic`).

- `env`: ADSR `{"a","d","s","r"}`, percusiva `{"a","caida"}` (`caida` = segundos hasta -60 dB) o
  `{"puntos":[[t,nivel],...],"curva":"lin|exp"}`. Los tiempos son relativos al inicio de la capa.

| `tipo` | Parámetros |
|---|---|
| `osc` | `forma` (sine, tri, saw, square, tabla + `armonicos`), `freq`, `ancho`, `fase`, `vibrato` `{"hz","semitonos"}` |
| `fm` | `freq`, `ratio`, `indice`, `vibrato` |
| `anillo` | `freq`, `freq2`, `vibrato` |
| `ruido` | `color`: blanco, rosa, marron |
| `clic` | transitorio: `dur_ms`, `freq` (pasa-altos) |
| `modal` | impactos: `material` (madera, madera_hueca, piedra, metal, cristal, campana) o `modos` `[[relación,amp,t60],...]`; `freq`, `decaimiento` (multiplica t60), `brillo`, `dispersion`, `golpe_ms`, `rugosidad` |
| `cuerda` | Karplus-Strong: `freq`, `decaimiento` (s), `brillo` 0..1 |
| `granos` | texturas: `grano` (ruido, tono, burbuja), `densidad` (granos/s), `q`, `color`, `tono_mult`, `inicio` (primer grano en t=0); `freq_grano`, `dur_grano_ms`, `amp_grano` son `[min,max]` **por grano** |

**Efectos** (`fx`, en serie): `filtro` (`modo` lp|hp|bp|notch, `corte`, `q`, `lfo` `{"hz","octavas","azar"}`), `saturar`
(`drive`, `mezcla`), `tremolo` (`hz`, `prof`, `azar`, `fase`), `anillo` (`freq`, `mezcla`), `delay` (`tiempo`,
`realimentacion`, `mezcla`), `reverb` (`sala`, `amortiguacion`, `mezcla`, `predelay`), `compresor` (`umbral_db`, `ratio`,
`ataque_ms`, `relajacion_ms`, `compensacion_db`; `limitador` = `ratio` alto), `ganancia` (`db`).

Consejos: en bucles omite `dur` y `env` en las capas de fondo; para sonidos suaves, filtra el ruido (`lp` por debajo de
9 kHz); `validate` avisa de silencio, continua, chasquidos y saltos en el bucle. Las huellas de `engine/tests/test_audio.cpp`
usan las recetas fijas de `engine/tests/fixtures/audio/`, así que editar el catálogo no las rompe.

## Apicultura: panales, avisperos y colmenas (`naturaleza/colmenas`)

Recetas en `recipes/naturaleza/colmenas/` y entradas en `entries/naturaleza/colmenas/`, generadas con
`python3 catalog/tools/gen_colmenas/gen.py` (no las edites a mano). Modeladas en metros, escala real (24 px/m a `--res 48`).

**Anclaje.** Cada entrada colocable lleva `"anclaje"` y la etiqueta `anclaje:<tipo>` (la que viaja en el paquete). El
`anchor_px` del sprite es el punto que el generador de mundo pega al anfitrión:

| Tipo | Receta | Dónde va el ancla |
|---|---|---|
| `arbol_rama` | `hive.comb_branch`, `hive.wasp_paper` (`montaje=rama`) | cara inferior de la rama; el nido cuelga |
| `tronco_hueco` | `hive.comb_hollow` | centro de la boca, sobre la corteza |
| `roca` | `hive.comb_rock` | cara inferior del saliente |
| `pared` | `hive.comb_wall`, `hive.wasp_paper` (`montaje=alero`) | bajo la viga o alero |
| `suelo` | `hive.burrow`, `hive.skep`, `hive.log`, `hive.box` | base |

`soporte=false` quita la rama, tronco, roca o alero dibujados cuando el nido se pega a un objeto ya existente del mundo.
Parámetros: `size` (`pequeno`, `mediano`, `grande`), `estado` (`lleno`, `vacio`, `danado`, `abandonado`), `abejas`.
El rendimiento de miel va en la etiqueta `miel:N` (1, 3 o 6 en silvestres; 3, 4 o 6 en colmenas; 0 si no hay).
Animaciones: `idle`, `zumbido` (abejas posadas) y `golpe` (recolectar). Iconos de inventario (`catalog render <id> --icon --size 32`):
`item_abeja`, `item_miel`, `item_panal`, `item_cera`, `item_jalea_real`.

**Enjambres** (motas de 1-2 px con ala que centellea; bucle exacto y deterministas; `engine/src/fauna_abejas.*`):

```
pixmotor-abejas --out DIR --kind abejas|abejorros|avispas --pattern enjambre|flores [--count N] [--radius M]
                [--frames N] [--seed S] [--flower X,Y]...      # X,Y en metros de pantalla desde el nido (y hacia abajo)
```

Salida: tira PNG + JSON (`frame_w`, `frame_h`, `frames`, `fps`, `anchor_px`). El juego dibuja la celda con el ancla sobre
el nido. Con `flores` usa `--frames 48` o más para que el vuelo sea pausado. Aún no forma parte de `pack`.
Demo: `python3 catalog/tools/gen_colmenas/demo.py --build <build>` -> `catalog/out_demo/animales/abejas/`.

## Fauna de corral (`rabbit`, `chicken`, `duck`, `horse`) y tamaño mínimo legible

Modelos en metros (1 unidad = 1 m, sin entrada en `escala_real.json`), código en `engine/src/fauna_corral.cpp`.
Parámetros: `kind` (hembra, macho o cría), `breed`, `size`, `pattern`, `readable`. Evidencia: `out_demo/animales/corral/`.

**Regla de tamaño mínimo** (base 24 px/m): un animal se dibuja a tamaño real salvo que su alto real quede por debajo
de 8 px; entonces se amplía por `k = clamp(8 px / alto_px, 1,0, 1,5)`. Nunca más de x1,5.
Afecta a conejo adulto, gazapo, pollito y patito (x1,5); gallina, gallo, pato y caballo van a x1,0.
Además, lo diminuto lleva el contorno selectivo de 1 px, colores más claros en las crías y ojo oscuro de radio mínimo.
`readable=false` lo desactiva (tamaño estrictamente real). El factor aplicado queda en `meta.readable_scale`.

Animaciones: conejo `idle walk(salto) run alert eat groom rest`; gallina `idle walk run peck scratch flap sit`
(el nido aparece al empollar); pato `idle walk run swim dabble` (el agua y la línea de flotación van en el sprite);
caballo `idle walk run(trote) gallop graze`.
