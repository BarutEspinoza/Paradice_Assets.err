# Pixmotor Studio · interfaz web (creador de personajes hito 3a + catálogo y exportación hito 6a)

© 2026 Byleem Codex.

Editor web para configurar un personaje "como en un videojuego": mueves sliders (altura, grueso/delgado, manos,
cabeza...) y lo ves al instante, animado. Usa el motor `pixmotor` (C++17) compilado a WebAssembly. Todo corre en
el navegador: **sin servidor, sin CDNs, sin fuentes externas, sin analítica ni telemetría** (la prueba de interfaz
comprueba que no hay peticiones a otros orígenes).

> Desde el hito 6a esta interfaz tiene cuatro pestañas (Personajes, **Catálogo**, **Exportar**, Tiles) y también es la
> interfaz de la app de escritorio (`desktop/`, ver `desktop/README.md`). En el navegador el catálogo va incrustado
> (`dist/catalog-data.js`) y la exportación por lotes descarga un `.zip`; con el puente nativo (`bridge.js`) se escribe
> directamente en una carpeta. Archivos nuevos: `bridge.js`, `catalog.js`, `export.js`, `studio.js`, `tools/bundle_catalog.js`.

## Uso rápido

```
python3 -m http.server -d creator/dist      # y abrir http://localhost:8000
```

`creator/dist/` ya está compilado y versionado (es el entregable: archivos estáticos, publicables tal cual).
El WASM va embebido en `pixmotor.js` (`SINGLE_FILE=1`), así que no hay problemas de tipo MIME `.wasm`.

## Compilar

Requisitos: Emscripten (probado con 7.0.1; el CI usa emsdk) y Node >= 20 para las pruebas.

```
source /ruta/a/emsdk/emsdk_env.sh
creator/build.sh          # compila el motor + creator/wasm/bindings.cpp a dist/pixmotor.js y copia src/* a dist/
```

Flags: `-O3 -fexceptions -ffp-contract=off`, `MODULARIZE` (`createPixmotor()`), `SINGLE_FILE=1`,
`ALLOW_MEMORY_GROWTH`, sin hilos, sin sistema de archivos. Tamaño de `dist/`: ~0,85 MB.

## Pruebas

```
node creator/tests/node_test.js                  # WASM en Node (compila la CLI nativa en creator/.build-native si hace falta)
NODE_PATH=$(npm root -g) node creator/tests/ui_test.js    # Playwright + Chromium
```

- `node_test.js`: renderiza cada arquetipo con parámetros por defecto, en el mínimo y máximo de cada slider/entero,
  con cada opción de cada enum y con parámetros muestreados por semilla (no vacío, sin excepciones). Compara
  3 fotogramas byte a byte con la salida de `pixmotor-cli` nativo. `PIXMOTOR_CLI=/ruta/pixmotor-cli` evita compilarla.
- `ui_test.js`: sirve `dist/` con un servidor estático mínimo (`tests/serve.js`), comprueba consola limpia y cero
  peticiones externas, que los sliders salen del esquema, que mover un slider cambia los píxeles, deshacer/rehacer,
  cambio de arquetipo, guardado local, JSON descargado, `.zip` con 3 archivos (y CRC correcto), PNG de fotograma,
  `prefers-reduced-motion`, y guarda capturas en `creator/screens/` (1440x900 y 390x844, `deviceScaleFactor` 1).
  También imprime los ms por cambio de parámetro. Cubre además la pestaña Catálogo (árbol, búsqueda, miniaturas perezosas con ~1000
  entradas, selección, sliders, variantes, semilla, tamaños 16/32/64, marcar y exportar un lote en `.zip`) y guarda capturas de las
  pestañas nuevas en `desktop/screens/`.

## Arquitectura

| Archivo | Papel |
|---|---|
| `wasm/bindings.cpp` | Capa fina sobre la API C (`pixmotor.h`): dos "ranuras" modelo+renderer (0 = vista previa, 1 = exportación), clips/direcciones en JSON, un fotograma, un clip entero, hoja PNG, metadatos, `.tres`, colores de rampa. No cambia el comportamiento del motor. |
| `build.sh` | emcc/em++ -> `dist/pixmotor.js` + copia de `src/` |
| `src/index.html`, `styles.css`, `app.js` | La aplicación (sin dependencias, sin framework): pestaña Personajes y utilidades compartidas (`window.PX`) |
| `src/catalog.js`, `export.js`, `studio.js`, `bridge.js` | Pestañas Catálogo y Exportar, pestañas principales/Tiles/autoprueba, y puente con la app de escritorio |
| `tests/` | Pruebas de Node y Playwright, servidor estático |
| `screens/` | Capturas generadas por la prueba |

Flujo: `app.js` mantiene `state = {archetype, params, seed}`. Cada cambio marca "sucio"; en el siguiente
`requestAnimationFrame` se llama a `pmw_open` (modelo + renderer con los parámetros completos; el motor los acota a
su rango) y se renderizan **todos los fotogramas del clip actual en la dirección actual** (se cachean; las demás
direcciones/clips se renderizan bajo demanda). La animación recorre la caché al ritmo de los fps del clip. El giro
automático usa `pm_render_phase` con azimut libre. La vista es un `<canvas>` del tamaño del sprite, escalado con CSS
`image-rendering: pixelated` a zoom entero.

## Cómo la interfaz sale del esquema

`pm_archetype_schema(arquetipo)` devuelve la lista `{id, label_es, type, min, max, step, default, options, group}`.
`app.js` la recorre y genera:

- `group` -> sección `<details>` plegable (el nombre del grupo se muestra capitalizado).
- `float` / `int` -> `<input type=range>` + `<input type=number>` enlazados (decimales según `step`), botón ↺ por
  control (visible solo si el valor difiere del `default`).
- `enum` -> grupo de radios nativos con aspecto segmentado. Si el id de una opción es una rampa de color del motor
  (`pmw_ramp`), se muestra como muestra de color (franjas de la rampa); si no, como texto (`label_es`).
- `bool` -> interruptor (`role=switch`).

No hay ninguna lista de sliders escrita a mano: añadir un parámetro al esquema del motor lo hace aparecer solo.
La lista de arquetipos y sus nombres en español sí está en `app.js` (7 entradas).

## Funciones

- Aleatorio (semilla de 32 bits con `pm_archetype_sample_json`; la semilla se muestra y se puede teclear para
  reproducir una tirada), Restablecer, Deshacer/Rehacer (Ctrl+Z, Ctrl+Mayús+Z / Ctrl+Y; el historial agrupa cada
  gesto de slider).
- Vista previa: animación (reposo/caminar/correr/transiciones, según el arquetipo), dirección (brújula de 8),
  giro, cuadrícula de 8 direcciones (clic en una celda = elegir dirección), tamaño 32/64, vista (RPG 3/4, lateral,
  isométrica, cenital), fondo (ajedrez/hierba/oscuro), zoom 2x-8x o auto, pausa, modo icono (objetos).
- Guardar/cargar: JSON `{"archetype","params","seed"}` (descarga/subida) y "Mis personajes" en `localStorage`
  con miniatura. Todo local.
- Exportar: `.zip` (sin compresión, escritor propio de ~25 líneas) con `<nombre>_sheet.png` (hoja combinada),
  `<nombre>.json` (metadatos) y `<nombre>.tres` (SpriteFrames de Godot). Opciones: tamaño 32/64, 8 direcciones
  (preset paradice) o 4, vista, animaciones elegidas, y hojas por animación opcionales. Además "exportar fotograma PNG".

## Rendimiento medido (Chromium headless, un cambio de slider en humanoide/caminar, dirección fija)

Incluye crear modelo + renderer y renderizar los 6 fotogramas del clip. Ver la salida de `ui_test.js`.
En esta máquina: 32 px ≈ 5-6 ms, 64 px ≈ 16-18 ms por cambio (mediana), muy por debajo de un fotograma a 60 fps
para 32 px y dentro de ~1 fotograma para 64 px. Un número equivalente aparece en la barra de estado de la vista previa.

## Limitaciones

- Render en el hilo principal (sin Web Worker): a 64 px y con muchos fotogramas el arrastre puede perder algún
  fotograma en móviles lentos. La exportación completa (humanoide, 272 fotogramas a 32 px) tarda unas décimas de segundo.
- El `.zip` contiene la hoja combinada; el JSON de metadatos nombra además las hojas por animación
  (`<nombre>_<anim>.png`), que solo se incluyen si se marca la opción.
- Los parámetros dependientes (p. ej. color del sombrero con "sin sombrero") no se ocultan: el esquema no declara dependencias.
- Las transiciones se reproducen en bucle en la vista previa.
- Compatibilidad: navegadores con WebAssembly y `<canvas>` 2D (probado solo en Chromium).
- El tamaño de las miniaturas guardadas depende de `localStorage` (límite del navegador, ~5 MB).
