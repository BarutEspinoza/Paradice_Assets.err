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
       [--mirror] [--outline selective|global|none] [--no-shadow] [--contact] [--res-path res://sprites/]
python -m generator variants <arquetipo> --count 16 --seed 1 --out out/ [--sheets]
python -m generator preview <asset|arquetipo> --preset paradice --out out/     # GIFs 4x + hoja de contacto
python -m generator export-asset <arquetipo> --seed 3 --out mi_asset.json
python -m unittest discover generator/tests                                  # pruebas
python -m generator.make_demo                                                # regenera out_demo/
python -m generator.tests.make_golden                                        # regenera tests/golden/
```
Ejecutar desde la raíz del repositorio (el paquete es `generator`). `--seed` solo afecta a arquetipos.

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

## Limitaciones (hito 1)
- Sin pelos/telas blandas; capas de ropa son primitivas simples. No hay pájaros todavía (el animador bípedo admite
  `bend` negativo en las piernas para ello).
- Las transiciones mezclan poses (no mantienen el pie plantado durante los 2-4 frames de mezcla).
- Un solo foco de luz fijo respecto a la cámara; sin oclusión ambiental ni sombras propias.
- Cuadrúpedos: IK de piernas en el plano sagital, sin balanceo lateral de cadera; el cerdo se lee mejor en vista 3/4 que en lateral.
- Contorno exterior crece 1 px: deja margen en el frame (el preset ya lo hace). El `.tres` usa rutas `res://` configurables.
- Los eventos de transición no incluyen `footstep`.
