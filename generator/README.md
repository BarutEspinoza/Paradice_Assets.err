<!-- © 2026 Byleem Codex. -->
# Motor procedural de sprites pixel-art

Un solo motor que renderiza **cualquier objeto** (humanoides, cuadrúpedos, árboles, props) desde **cualquier vista**
(lateral, 3/4 RPG, isométrica, cenital) y con **cualquier número de direcciones** (1, 4, 8, N), con animación procedural.
La vista es un parámetro, no forma parte del asset. Python 3.13 + numpy + Pillow; sin GPU, sin red, sin telemetría.
Esta implementación es la **referencia y oráculo de pruebas** del futuro port a C++ (ver `docs/FORMATOS.md`).

## Arquitectura (pipeline)
1. **Modelo** (`asset.py`, `skeleton.py`): esqueleto de huesos (padre, offset, rotación) + partes de primitivas analíticas
   (elipsoide, caja/caja redondeada, cápsula, cilindro, cono/tronco) ancladas a huesos, cada una con un material.
   Los assets son datos (JSON/dict), sin código.
2. **Render** (`camera.py`, `raster.py`, `primitives.py`): cámara ortográfica, ray casting analítico vectorizado con numpy
   a resolución supersampleada (4x): buffers de profundidad, material, parte y luz.
3. **Shading** (`pixelart.py`): bandas *toon* por rampas de 3-4 colores (sombra, base, luz, brillo). La luz es fija
   **relativa a la cámara**, así todas las direcciones se iluminan igual que un sprite dibujado a mano.
4. **Reducción y limpieza**: voto mayoritario de material y banda por bloque (nunca se promedian colores: la paleta
   permanece cerrada), relleno de agujeros de 1 px, eliminación de píxeles huérfanos y ruido de bandas, contorno de 1 px
   (selectivo: tono oscuro de la rampa vecina; o global; o ninguno) 4-conectado (sin esquinas dobles), contorno interior
   por salto de profundidad para separar miembros, y sombra elíptica suave bajo el objeto.
5. **Animación** (`anim/`): clips paramétricos de la fase t en [0,1):
   - Bípedo: idle (respiración), walk (contacto/abajo/paso/arriba, rebote 2x por ciclo, brazos en contrafase con retardo
     hombro->codo, torsión de torso), run (más inclinación, zancada larga, fase aérea).
   - Cuadrúpedo: idle, walk (paso diagonal LF+RH / RF+LH con retardo entre pares), run (trote con suspensión), cola/cabeza.
   - Árbol/viento (`sway`): huesos con `sway: {amp, lag}`; más amplitud y retardo de fase con la altura.
   - Prop estático: 1 frame.
   - **Apoyo de pies**: IK analítica de 2 huesos; durante el contacto el pie retrocede exactamente a la velocidad del
     cuerpo, por lo que no desliza (test: < 1 px a 32 px; en la práctica 0). Zancada, rebote e inclinación escalan con las
     proporciones (piernas cortas / cuerpo robusto => zancada más corta y más rebote). La zancada se reduce sola si la
     pierna no alcanzaría.
6. **Máquina de estados** (`anim/machine.py`): idle/walk/run con clips de transición de 2-4 frames (`idle_to_walk`,
   `walk_to_idle`, `walk_to_run`, `run_to_walk`, `idle_to_run`, `run_to_idle`) **sincronizados en fase**: en marcha, fase 0 =
   contacto del pie izquierdo y 0.5 el derecho, tanto en walk como en run, así `walk_to_run` conserva la pierna adelantada.
   Los metadatos dan `from_frame` (frame del clip origen tras el cual insertar la transición) y `to_frame`.
7. **Variación estadística** (`archetypes.py`): cada arquetipo (`humanoid`, `pig`, `dog`, `cat`, `tree`, `chair`) define
   distribuciones de parámetros (proporciones, familias de color, accesorios). La semilla se expande con un PCG32 propio,
   reproducible en C++ (ver `docs/FORMATOS.md`). Misma semilla => PNG idénticos byte a byte.
8. **Exportación** (`export.py`): sheet por animación (filas = direcciones, columnas = frames), sheet combinado
   (filas = animación x dirección), JSON de metadatos (frame, fps, pivote, direcciones, animaciones, eventos `footstep`,
   transiciones, velocidad en px/s), `SpriteFrames` `.tres` de Godot 4 (`<anim>_<dir>`, p. ej. `walk_down_right`), GIF
   ampliado 4x y hoja de contacto.

## Vistas y direcciones
- Vista = elevación (pitch): `side` 0°, `rpg34` 40°, `iso` 35.264°, `top` 90°, o cualquier número de grados.
- Un objeto mira a +z; las direcciones son el **azimut de cámara** alrededor del objeto. `down` = de frente al espectador.
- `--dirs 8` (por defecto en el preset `paradice`): filas `down, down_right, right, up_right, up, up_left, left, down_left`.
  `--dirs 4` (legado): `down, up, left, right`. `--dirs 1`: `down`. Otro N: `dir0..dirN-1` repartidas uniformemente.
- **Todas** las animaciones (idle, walk, run y cada transición) se renderizan y exportan en **todas** las direcciones;
  ningún clip es específico de una dirección (hay un test que recorre clips x 8 direcciones).
- Izquierda/derecha **no son espejos** por defecto (la luz fija en la cámara se invertiría). `--mirror` espeja a cambio de
  velocidad (el render ya es muy rápido, normalmente no hace falta).
- Pivote: los pies (origen del objeto) caen siempre en el mismo píxel (`anchor` del JSON); en vista cenital se centra.
- Preset `paradice`: 32x32, 3/4 RPG, 8 direcciones, walk 6 frames, idle 4, run 6, contorno oscuro de 1 px, sombra gris
  suave, filtrado nearest. Sheet combinado ordenado walk, idle, run y transiciones (como el cerdito: 6 columnas).

## Uso (CLI)
```
python -m generator render <asset.json|arquetipo> --view rpg34|side|iso|top|<pitch> --dirs 4|8|N --size 32 \
       --anim walk[,idle,...|all] --seed 7 --out out/ [--preset paradice] [--frames walk=8] [--param height=1.1] \
       [--mirror] [--icon] [--roll 0] [--outline selective|global|none] [--no-shadow] [--contact] [--res-path res://sprites/]
python -m generator variants <arquetipo> --count 16 --seed 1 --out out/ [--sheets]
python -m generator preview <asset|arquetipo> --preset paradice --out out/     # GIFs 4x + hoja de contacto
python -m generator export-asset <arquetipo> --seed 3 [--param k=v] --out mi_asset.json
python -m generator schema <arquetipo>                                      # esquema JSON de sliders
python -m unittest discover generator/tests                                  # pruebas
python -m generator.make_demo                                                # regenera out_demo/ (cerdo vs lechón, 8 dir, lineup, iconos, extremos)
python -m generator.tests.make_golden                                        # regenera tests/golden/
```
Ejecutar desde la raíz del repositorio (el paquete es `generator`). `--seed` solo afecta a arquetipos.

## Esquema de parámetros (sliders)
Cada arquetipo (`humanoid`, `pig`, `dog`, `cat`, `tree`, `item`, `chair`) expone un esquema en `schema.py` (fuente única;
la copia C++ se genera con `python -m generator.tools.gen_schema_header` -> `engine/src/schema_data.hpp`, y un test
comprueba que está al día). `python -m generator schema <arquetipo>` imprime la lista JSON
`{id, label_es, type float|int|bool|enum, min, max, step, default, options:[{id,label_es}], group}`.
Los parámetros se pasan por `--param k=v` (repetible) o en el JSON del asset (`"params"`); los valores fuera de rango
se recortan, un enum inválido vuelve al valor por defecto y las claves desconocidas se ignoran.
Los valores normalizados modifican tanto la geometría como las animaciones: más grasa/gordura = zancada más corta y más
rebote; piernas largas = zancada más larga; el cuadrúpedo ajusta paso y cabeceo al tamaño y la longitud de patas.
Parámetros humanoide: `height build muscle belly shoulders torso_len legs arm_len hand foot head neck` (continuos),
`skin hair_style hair beard shirt pants shoes hat hat_color backpack`. Cuadrúpedos: `size fat body_len leg_len head
snout_len ear_size tail_len` + `coat ears ear_color`. Árbol: `height trunk_width lean canopy blobs wind canopy_shape`.

## Modo icono y objetos
`--icon` (preset `icon`): 1 dirección, sin sombra, el objeto ocupa ~85 % del frame (ajuste `fit: bounds` por caja
proyectada del reposo, sin depender de `fit` del asset) y una ligera inclinación 3/4 (`icon_roll` del asset gira la
cámara en su eje de visión). El arquetipo `item` genera `sword axe potion chest coin shield bow` con variación por
semilla (`--param kind=sword --seed 3`); sus materiales son rampas de metal, madera y tela del `palette.py`.

## Movimiento
Marcha con talón-punta (pivote del pie desplazado por fase), poses de contacto/paso, rebote de pelvis, oscilación de
cadera, brazos con balanceo visible, respiración en reposo y carrera con inclinación y fase aérea. Cuadrúpedos:
marcha diagonal, cabeceo, cola con retardo (seguimiento) y transiciones suavizadas (`smooth01`). El test de
deslizamiento exige <= 1 px en todos los extremos del esquema.

## Cómo añadir un asset
1. Copia `assets/chair.json` (estático) o `assets/humanoid.json` (animado) y edítalo: huesos (`bones`), partes (`parts`),
   materiales (`materials`: nombre de rampa de `palette.py` o lista de `#hex`), `fit` (unidades que ocupan ~78 % del frame).
2. Para animarlo con los animadores existentes, rellena `animator` (nombres de hueso; ver `docs/FORMATOS.md`). Árboles u
   objetos con viento: añade `"sway": {"amp": 3, "lag": 0.1}` a los huesos y `"animator": {"type": "sway"}`.
3. `python -m generator render mi_asset.json --view rpg34 --dirs 8 --out out/`.
4. Para variación estadística, añade una clase con `defaults`, `sample(rng)` y `build(params)` en `archetypes.py`.

## Rendimiento (CPU, 4 núcleos)
Humanoide 4 dir x (idle+walk+run) a 32 px: ~0.9 s con un proceso. Humanoide paradice 8 dir con idle, walk, run y las 6
transiciones (272 frames): ~0.9 s con 4 procesos (~3.5 s con uno).

## Limitaciones
- Sin pelos/telas blandas; capas de ropa son primitivas simples. No hay pájaros todavía (el animador bípedo admite
  `bend` negativo en las piernas para ello).
- Las transiciones mezclan poses (no mantienen el pie plantado durante los 2-4 frames de mezcla).
- Un solo foco de luz fijo respecto a la cámara; sin oclusión ambiental ni sombras propias.
- Cerdo: de frente/espalda se lee más estrecho que el lechón del juego (cuerpo largo visto en escorzo); mejor en 3/4 y lateral.
- Moneda: la cara muestra un emblema mínimo (1 px) por la resolución de 32 px.
- Cuadrúpedos: IK de piernas en el plano sagital, sin balanceo lateral de cadera; el cerdo se lee mejor en vista 3/4 que en lateral.
- Contorno exterior crece 1 px: deja margen en el frame (el preset ya lo hace). El `.tres` usa rutas `res://` configurables.
- Los eventos de transición no incluyen `footstep`.
