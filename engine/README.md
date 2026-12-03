# pixmotor — motor de sprites pixel-art en C++17

© 2026 Byleem Codex.

Port portable a C++17 del generador procedural de `generator/` (referencia en Python). Mismo pipeline
(esqueleto → ray casting analítico con supersampling → bandas toon → submuestreo por mayoría → limpieza →
contorno → sombra) y mismo PRNG (PCG32 + FNV-1a), con salida **idéntica píxel a píxel** a los golden.
Sin dependencias externas (solo `stb_image`/`stb_image_write` incluidos en `third_party/stb`, con su licencia),
sin red, sin telemetría, sin hilos obligatorios.

## Arquitectura

| Módulo (`src/`) | Contenido |
|---|---|
| `mathx` | Vectores/matrices 3x3, emulación de `round`, `hypot`, `pow`, `%` de Python |
| `json` | JSON mínimo con orden de claves, distinción entero/real, volcado compatible con Python |
| `palette`, `archetypes` | Paletas y arquetipos (humanoid, pig, dog, cat, tree, item, chair), esquema de parámetros (`schema_data.hpp` generado), PCG32, FNV-1a |
| `asset`, `primitives` | Esqueleto/poses, partes/materiales, intersección rayo-primitiva |
| `renderer` | Un frame a RGBA para una pose y un azimut |
| `anim` | Clips (biped, quadruped, sway, static), IK de piernas, marchas (`GaitSpec`, datos), transiciones |
| `session` | Presets, direcciones, render por frame/fase/sheet, hilos opcionales |
| `export`, `png`, `options` | Sheets, metadatos JSON, `.tres` de Godot, contactos, PNG, opciones JSON |
| `capi.cpp` | API C estable (`include/pixmotor.h`) |

`cli/main.cpp` es la CLI `pixmotor-cli`. Las marchas (`animator.gaits`) pueden sobrescribirse desde el JSON
del asset sin recompilar; el resto de la definición de clips sigue el código de referencia.

## API C (ejemplo)

```c
#include "pixmotor.h"
pm_model* m = NULL; pm_renderer* r = NULL;
if (pm_model_from_archetype("humanoid", 1, 42, NULL, &m) != PM_OK) { /* pm_last_error() */ }
pm_renderer_create(m, "{\"preset\":\"paradice\",\"dirs\":8,\"size\":32}", &r);
int32_t w, h; pm_renderer_frame_size(r, &w, &h);
uint8_t* rgba = malloc((size_t)w * h * 4);
int32_t walk = pm_renderer_find_clip(r, "walk");
pm_render_frame(r, walk, 0, 0, rgba, (size_t)w * h * 4);           /* frame 0, dirección 0 */
pm_render_phase(r, walk, 0.37, 123.0, NAN, rgba, (size_t)w * h * 4); /* fase y azimut libres */
pm_buffer png = {0}; pm_encode_png(rgba, w, h, &png); /* ... */ pm_buffer_free(&png);
pm_renderer_free(r); pm_model_free(m);
```

Reglas: ninguna función lanza excepciones; los errores son `pm_status` + `pm_last_error()` (por hilo); los
buffers de imagen son del llamador (con capacidad explícita) y los de texto/PNG son `pm_buffer` del motor,
liberados con `pm_buffer_free`. Un `pm_renderer` no admite llamadas concurrentes sobre el mismo manejador
(usar uno por hilo); un `pm_model` es de solo lectura y compartible. Carga de assets/arquetipos desde cadenas
JSON, metadatos con `pm_export_metadata_json` y Godot con `pm_export_godot_tres`. Opciones del renderer en
JSON (ver cabecera): `preset`, `view`, `dirs`, `size`, `fill`, `ppu`, `anchor`, `ss`, `outline`, `shadow`,
`yaw_offset`, `roll`, `light`, `anims`, `frames`, `transition_frames`, `mirror`, `jobs`.
Catálogo: `pm_catalog_*` (ver `catalog/README.md`); `pm_catalog_entry_params` devuelve los parámetros resueltos de una entrada (preset + semilla + cambios).
Esquema de parámetros: `pm_archetype_schema("humanoid", &buf)` devuelve el JSON de sliders (idéntico al de
`python -m generator schema humanoid`); los parámetros se pasan como JSON a `pm_model_from_archetype` y se recortan al
rango. Preset `icon` (`"preset":"icon"`, o `--icon` en la CLI): objeto al ~85 % del frame, sin sombra, 1 dirección;
opción `roll`. Arquetipos: humanoid, pig, dog, cat, tree, item, chair (7).
Rendimiento: ~0,4 ms por frame de 32 px (1 hilo), muy por encima de 60 fps incluso con varios personajes.

## CLI

```
pixmotor-cli render humanoid --preset paradice --dirs 8 --anim all --out out/
pixmotor-cli variants dog --count 8 --seed 1 --sheets --out out/
pixmotor-cli preview cat --view iso --out out/
pixmotor-cli export-asset pig --seed 5 --out pig.json
pixmotor-cli schema humanoid                       # esquema de parámetros (JSON)
pixmotor-cli render item --icon --param kind=sword --seed 3 --out out/
pixmotor-cli bench humanoid --count 20
```

No hay GIF (la `preview` genera hoja de contacto PNG sin etiquetas de texto).

## Compilación

Requisitos: CMake >= 3.20 y compilador C++17.

- **Linux / macOS**: `cmake -S engine -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build -j && ctest --test-dir build`
- **Windows (MSVC)**: `cmake -S engine -B build && cmake --build build --config Release && ctest --test-dir build -C Release`
  (en CI `PIXMOTOR_WERROR=OFF` con MSVC).
- **WebAssembly**: `emcmake cmake -S engine -B build-wasm -DPIXMOTOR_BUILD_CLI=OFF -DPIXMOTOR_BUILD_TESTS=OFF -DPIXMOTOR_BUILD_WASM_SMOKE=ON && cmake --build build-wasm && node build-wasm/wasm_smoke.js`.
  Se compila con `-fexceptions` (las excepciones internas se capturan en la frontera C); sin hilos.
- **Android NDK**: `cmake -S engine -B build-android -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK/build/cmake/android.toolchain.cmake -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-24 -DPIXMOTOR_BUILD_CLI=OFF -DPIXMOTOR_BUILD_TESTS=OFF`.
  Se enlaza `libpixmotor.a` en una librería JNI propia que envuelva la API C (Kotlin: `external fun` sobre
  `pm_*` con `ByteArray`/`Bitmap.copyPixelsFromBuffer`). Aún no hay wrapper incluido.
- **GDExtension (Godot)**: previsto, no implementado; la API C con manejadores opacos está pensada para
  envolverse en una clase `RefCounted` que devuelva `Image` (formato RGBA8) por frame.

Opciones CMake: `PIXMOTOR_BUILD_CLI`, `PIXMOTOR_BUILD_TESTS`, `PIXMOTOR_WERROR`, `PIXMOTOR_SHARED`,
`PIXMOTOR_NUMPY_FMA`, `PIXMOTOR_THREADS` (hilos opcionales en `pm_render_sheet`, desactivado en WASM),
`PIXMOTOR_BUILD_WASM_SMOKE`.

## Pruebas (`ctest`)

Vectores PRNG (`generator/tests/golden/prng.json` + extendidos), arquetipos, comparación con golden
(píxeles, metadatos JSON, `.tres`), determinismo, paleta cerrada, cada clip x 8 direcciones no vacío, JSON y
API C. `tests/tools/parity_sweep.py` compara Python y C++ sobre configuraciones aleatorias.

## Catálogo de recetas (DSL JSON)

Además de los arquetipos fijos, el motor carga **recetas** y **entradas** en JSON (`catalog/`): objetos paramétricos
con expresiones, `repeat`/`if`/`mirror`/`extends`, animadores (`sway`, `flicker`, `hinge`, `stages`, `crack`, `shatter`,
`drive`…), desgaste en el renderizador y soporte 16/32/64 px. Fuentes: `expr`, `recipe`, `animators`, `effects`, `catalog`.
Guía completa en [`catalog/README.md`](../catalog/README.md); CLI `pixmotor-cli catalog ...`; API C `pm_catalog_*`.

El **sistema de tiles** (suelos, agua animada, autotiles blob 47/corners 16, muros 3/4, rocas rompibles y biomas con estados de
conservación) vive en `src/tile_*.cpp`: CLI `pixmotor-cli tiles ...`, API C `pm_tiles_*` y `pm_tile_pack_*`, exporta atlas PNG y
TileSet de Godot 4 (`.tres`, terrain_set 0). Entradas de tile (`catalog/tile_entries`) validadas por `tiles validate` y API `pm_tiles_entries_*`. Guía de autoría en [`catalog/README.md`](../catalog/README.md#tiles-y-biomas).
Los goldens de regresión de las recetas están en `tests/golden_cpp/` (`PM_UPDATE_GOLDEN=1 ./test_golden_cpp` los regenera).
La referencia Python (`generator/`) está congelada y no cubre el catálogo.

## Estado de paridad

- Golden: 16 casos (incluye 7 iconos, parámetros extremos y esquemas), **0 píxeles distintos**; JSON y `.tres` idénticos byte a byte; `prng.json` exacto.
- Barrido aleatorio Python vs C++ (60 y 120 configuraciones con parámetros del esquema, extremos y valores fuera de rango, objetos e iconos; 17.375.488 y 38.865.152 píxeles): 0 diferencias.
- Esquemas JSON de los 7 arquetipos: idénticos byte a byte entre Python y C++ (test de golden).
- PNG: los bytes del archivo difieren (Pillow usa zlib-ng, `stb` otro compresor); se comparan los píxeles
  decodificados. No se porta deflate.
- Compilado con g++ y clang++ con `-Wall -Wextra -Werror`. MSVC, macOS, Emscripten y Android: solo en CI,
  no verificados localmente.

## Determinismo numérico

Nunca `-ffast-math`; se fuerza `-ffp-contract=off` (`/fp:precise` en MSVC) para evitar FMA no pedidos.
`round`, `hypot`, `pow` con exponente 2 y el módulo se reproducen con el comportamiento de CPython. El
paso por `libm` (`sin`, `cos`, `atan2`, `sqrt`...) puede variar en el último bit entre plataformas; en la
práctica los umbrales de color no lo amplifican (el barrido da 0 diferencias). `PIXMOTOR_NUMPY_FMA` emula
la acumulación con FMA de numpy/OpenBLAS; no hace falta para la paridad.

## Particularidades de la referencia replicadas

La velocidad `speed_px_per_s` de los metadatos usa los fps por defecto (10/14), no los del preset; la
limpieza (huecos, huérfanos, ruido) replica el orden y los casos límite del código Python.

## Limitaciones

Sin GIF; sin etiquetas de texto en hojas de contacto; PNG no idéntico a nivel de bytes; clips solo
parcialmente dirigidos por datos; renderer no reentrante por manejador.

## Licencias de terceros

`third_party/stb` (stb_image, stb_image_write): dominio público / MIT, ver `third_party/stb/LICENSE`.
