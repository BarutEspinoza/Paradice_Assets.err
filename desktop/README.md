# Pixmotor Studio (app de escritorio, hito 6a)

© 2026 Byleem Codex.

Aplicación de escritorio para **Windows 11** (también macOS y Linux) que reúne el creador de personajes, un
**navegador del catálogo** de objetos y la **exportación por lotes directa a tu proyecto de Godot** (sprites a 16, 32 y
64 px). Funciona **sin conexión**: sin telemetría, sin red en ejecución, sin servidor local y sin actualizaciones
automáticas.

## Descargar (GitHub Actions)

1. En GitHub, abre la pestaña **Actions** del repositorio y elige la ejecución más reciente del flujo **studio**
   (o lánzalo a mano con *Run workflow*).
2. Al final de la página, en **Artifacts**, descarga:
   - `PixmotorStudio-windows-x64` → `PixmotorStudio-windows-x64.zip`
   - `PixmotorStudio-macos` → `PixmotorStudio-macos.zip` (`Pixmotor Studio.app`, sin firmar)
   - `PixmotorStudio-linux-x64` → `PixmotorStudio-linux-x64.tar.gz`
3. Los artefactos de Actions caducan (90 días por defecto) y GitHub exige iniciar sesión para descargarlos.

## Ejecutar en Windows 11

1. Descomprime **todo** el `.zip` en una carpeta (no lo ejecutes desde dentro del zip). Contiene
   `Pixmotor Studio.exe`, la carpeta `catalog\` y `README_es.txt`. No hacen falta DLL ni el redistribuible de Visual C++
   (CRT estático).
2. Doble clic en `Pixmotor Studio.exe`. Como el programa **no está firmado**, SmartScreen mostrará *«Windows protegió su
   PC»*: pulsa **Más información → Ejecutar de todas formas**.
3. Necesita el *WebView2 Runtime* de Microsoft, que ya viene con Windows 11 (y con Edge).

macOS: descomprime y mueve `Pixmotor Studio.app` donde quieras; la primera vez, clic derecho → **Abrir** (o
`xattr -dr com.apple.quarantine "Pixmotor Studio.app"`). Linux: `sudo apt install libwebkit2gtk-4.1-0 libgtk-3-0` y
`./pixmotor-studio`.

## Qué hay dentro

| Pestaña | Para qué sirve |
|---|---|
| **Personajes** | El creador de siempre (sliders generados del esquema, deshacer/rehacer, semilla, vista previa animada, exportar `.zip`). En escritorio, «Mis personajes» se guarda como archivos `.json` en `Documentos\Pixmotor Studio\Personajes` y los guardados usan el diálogo nativo «Guardar como». |
| **Catálogo** | Árbol de categorías (`categories.json`), búsqueda, cuadrícula de miniaturas (perezosas y en caché; sirve para ~1000 entradas), detalle con sliders (incluido el grupo *desgaste*), semilla, 12 variantes por semilla, animación, brújula de 8 direcciones y tamaño 16/32/64. Marca entradas (casilla) para exportarlas. En escritorio puedes elegir otra carpeta de catálogo. |
| **Exportar** | Elegir carpeta de salida, qué exportar (entrada actual / marcadas / categoría / todo), tamaños 16/32/64, direcciones 1/4/8, vista, variantes por entrada, icono opcional y prefijo `res://`. Barra de progreso, cancelar y resumen final. |
| **Tiles** | Estado vacío «Próximamente». Gancho para el motor de tiles: `PX.registerTiles(host => { … })` (ver `creator/src/studio.js`). |

Atajos: `Alt+1…4` cambia de pestaña, `/` enfoca la búsqueda del catálogo, `Ctrl+Z` / `Ctrl+Mayús+Z` deshace/rehace en
Personajes, flechas para moverse por el árbol de categorías y la cuadrícula. Todo es accesible por teclado y respeta
`prefers-reduced-motion`.

## Cómo encaja la exportación por lotes con Godot

Elige como salida una carpeta **dentro de tu proyecto**, p. ej. `C:\Juegos\MiJuego\sprites\generado`. Si encima hay un
`project.godot`, el prefijo se rellena solo (`res://sprites/generado/`); si no, escríbelo tú. Se genera:

```
<salida>/
  index.json                                   ← manifiesto de todo lo exportado
  32px/<categoría>/<id>/<id>_sheet.png         ← hoja: filas = animación × dirección, columnas = fotogramas
  32px/<categoría>/<id>/<id>.json              ← metadatos (clips, direcciones, fps, paleta…)
  32px/<categoría>/<id>/<id>.tres              ← SpriteFrames de Godot (AtlasTexture sobre la hoja)
  32px/<categoría>/<id>/<id>_icon.png          ← opcional (1 dirección, sin sombra)
  16px/…  64px/…                               ← un árbol por tamaño elegido
```

- Las variantes (N > 0) usan las semillas 1…N y se llaman `<id>_v1`, `<id>_v2`…
- El `.tres` referencia la hoja con `res://<prefijo>/<N>px/<categoría>/<id>/<id>_sheet.png` y define animaciones
  `<clip>_<dirección>` (p. ej. `idle_down`, `walk_up_left`) para un `AnimatedSprite2D`.
- `index.json`: `{generator, version, res_prefix, sizes, dirs, view, variants, count, items:[{id, entry, label_es,
  category, seed, size, dirs, dir, sheet, json, tres, res_tres, res_sheet, icon?}]}` (`seed` es `null` en la versión
  base).
- En Godot: deja que reimporte; para pixel art usa *Project Settings → Rendering → Textures → Default Texture Filter =
  Nearest*. Arrastra el `.tres` a la propiedad *Sprite Frames* de un `AnimatedSprite2D`.
- La salida es **idéntica byte a byte** a la de `pixmotor-cli catalog render` con las mismas opciones (la app usa el mismo
  motor C++).
- La exportación usa todos los núcleos (un catálogo propio por hilo) y se puede cancelar; si una entrada falla, el
  resto continúa y los errores se listan al final.
- **En el navegador** (la página web sin la app) el mismo botón genera un único `.zip` con ese árbol (usa el motor
  WebAssembly en un solo hilo).

## Arquitectura

```
┌──────────────────────── Pixmotor Studio (C++17) ────────────────────────┐
│ webview/webview 0.12.0 (WebView2 · WKWebView · WebKitGTK)               │
│   └─ UI web (creator/src → creator/dist), incrustada en el ejecutable   │
│        · vista previa y miniaturas: motor WASM (igual que en el navegador)│
│        · puente nativo `px_*` (webview.bind) solo si existe (`PXBridge`) │
│ Motor nativo pixmotor (API C): exportación por lotes multihilo          │
│ Plataforma: diálogos de carpeta/archivo, abrir carpeta, rutas de usuario│
└──────────────────────────────────────────────────────────────────────────┘
```

- **Carga de la interfaz.** El ejecutable lleva incrustados los archivos de `creator/dist` (herramienta `px_embed`). En
  Windows y Linux se vuelcan a `…/Pixmotor Studio/ui-<versión>/` (datos de la app) y se abren con `file://` porque la
  carga directa de HTML de WebView2 tiene un límite de ~2 MB y la interfaz con el WASM lo supera; en macOS se pasa el
  HTML completo con `set_html`. Sin servidor local ni sockets.
- **Catálogo.** La app nativa lee la carpeta `catalog/` (junto al ejecutable o la que elijas), la empaqueta como JSON
  (mismo formato que `creator/tools/bundle_catalog.js` usa en la web) y la interfaz la carga en el WASM
  (`pmw_cat_*`). La exportación nativa carga el mismo paquete en `pm_catalog` (uno por hilo).
- **Detección de entorno.** `creator/src/bridge.js` expone `PXBridge.native`; sin puente (navegador) la interfaz usa
  descargas, `localStorage` y el catálogo incrustado en `catalog-data.js`. `creator/dist` sigue siendo publicable como
  página web.
- **Funciones nativas** (`desktop/src/bridge.cpp`): `px_info`, `px_settings_get/set`, `px_catalog_load`,
  `px_pick_folder`, `px_open_text`, `px_save_file`, `px_chars_list/save/delete`, `px_open_folder`, `px_godot_hint`,
  `px_export_start/cancel` (progreso y fin llegan como eventos `window.__pxEvent`), `px_selftest_done`, `px_log`.
  Ninguna ejecuta comandos ni abre rutas arbitrarias: `open_folder` solo abre directorios existentes y los nombres de
  salida se sanean (`[A-Za-z0-9_.-]`).

## Compilar desde el código

Requisitos: CMake ≥ 3.20, compilador C++17 y la interfaz ya compilada (`creator/dist`, versionada en el repositorio).
CMake descarga **webview 0.12.0** (etiqueta fijada, MIT) con `FetchContent`; en Windows la propia librería baja las
cabeceras de WebView2 de NuGet.

```
# Linux (Debian/Ubuntu):  sudo apt install libwebkit2gtk-4.1-dev libgtk-3-dev
cmake -S desktop -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build -j
xvfb-run -a ./build/pixmotor-studio --selftest          # sin pantalla; con pantalla basta ./build/pixmotor-studio

# Windows (MSVC):  cmake -S desktop -B build -A x64 && cmake --build build --config Release
# macOS:           cmake -S desktop -B build && cmake --build build -j   → build/Pixmotor Studio.app
```

Para regenerar la interfaz: `source emsdk_env.sh && creator/build.sh` (compila el WASM, empaqueta el catálogo y copia
`creator/src` a `creator/dist`). El icono (`desktop/res/icon.*`) se generó con el propio motor:
`python3 desktop/tools/make_icon.py <pixmotor-cli> catalog desktop/res`.

### Autoprueba

`pixmotor-studio --selftest [--keep] [--log archivo]` abre la interfaz, comprueba pestañas, motor WASM, catálogo y
miniaturas, prueba los puentes (personajes como archivos, ajustes, detección de `project.godot`) en una carpeta temporal,
**exporta 3 entradas** (16 y 32 px, 4 direcciones, con icono) a otra carpeta temporal por el puente nativo, verifica en C++
los PNG, los `.json`, los `.tres` y `index.json`, y sale con código 0 (1 si falla, 2 si se agota el tiempo: 150 s).

## Datos del usuario

| Qué | Dónde |
|---|---|
| Personajes guardados | `Documentos\Pixmotor Studio\Personajes\*.json` |
| Ajustes (carpeta de salida, opciones de exportación, carpeta de catálogo) | Windows `%APPDATA%\Pixmotor Studio\ajustes.json` · macOS `~/Library/Application Support/Pixmotor Studio` · Linux `~/.config/pixmotor-studio` |
| Copia de la interfaz | `…\ui-<versión>\` en la carpeta de ajustes (Windows/Linux) |
| Caché del motor web | WebView2: `%APPDATA%\Pixmotor Studio.exe\` (lo gestiona Windows/Edge) |

## Limitaciones

- **Sin firmar**: SmartScreen (Windows) y Gatekeeper (macOS) avisan la primera vez. No hay instalador ni
  actualizaciones automáticas (por diseño).
- Probado aquí en **Linux (WebKitGTK bajo Xvfb)**; las compilaciones de Windows (MSVC/WebView2) y macOS
  (WKWebView, `.mm`) y sus diálogos nativos solo se comprueban en la CI (`studio`). En macOS/Windows la autoprueba de la CI
  no bloquea la subida de artefactos; revisa su registro si algo falla.
- Los diálogos nativos de carpeta/archivo y «abrir en el explorador» no se pueden ejercitar en la autoprueba (requieren una
  persona).
- Un `.zip`/PNG/JSON desde Personajes en escritorio se guarda con «Guardar como» (no hay descargas del navegador).
- La exportación del navegador es de un solo hilo y se arma en memoria (lotes muy grandes: usa la app).
- Tiles: pestaña vacía hasta que exista el motor de tiles.
- Terceros: webview (MIT, `LICENCIA-webview.txt` en los paquetes), WebView2 (Microsoft), `stb_image*` del motor.
