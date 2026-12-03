#!/usr/bin/env bash
# © 2026 Byleem Codex.
# Compila el motor + enlaces a WebAssembly (un solo archivo JS con el wasm embebido) y copia la app a dist/.
# Requiere Emscripten en el PATH (source emsdk_env.sh).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ENG="$HERE/../engine"
DIST="$HERE/dist"
command -v em++ >/dev/null || { echo "em++ no está en el PATH (source emsdk_env.sh)" >&2; exit 1; }
mkdir -p "$DIST"
EXPORTS='["_pmw_version","_pmw_error","_pmw_schema","_pmw_sample","_pmw_ramp","_pmw_open","_pmw_frame_w","_pmw_frame_h","_pmw_info","_pmw_frame","_pmw_phase","_pmw_clip_dir","_pmw_out_size","_pmw_out_data","_pmw_sheet_png","_pmw_encode_png","_pmw_metadata","_pmw_tres","_pmw_cat_reset","_pmw_cat_load","_pmw_cat_categories","_pmw_cat_list","_pmw_cat_info","_pmw_cat_schema","_pmw_cat_params","_pmw_cat_validate","_pmw_cat_open","_malloc","_free"]'
em++ -O3 -std=c++17 -fexceptions -ffp-contract=off \
  -I "$ENG/include" -I "$ENG/src" -I "$ENG/third_party/stb" \
  "$ENG"/src/{mathx,json,palette,archetypes,asset,primitives,renderer,anim,session,options,export,png,expr,recipe,animators,effects,catalog,capi}.cpp \
  "$HERE/wasm/bindings.cpp" \
  -sMODULARIZE=1 -sEXPORT_NAME=createPixmotor -sSINGLE_FILE=1 -sALLOW_MEMORY_GROWTH=1 \
  -sENVIRONMENT=web,node -sNO_EXIT_RUNTIME=1 -sFILESYSTEM=0 \
  -sEXPORTED_FUNCTIONS="$EXPORTS" -sEXPORTED_RUNTIME_METHODS='["HEAPU8","cwrap","ccall","UTF8ToString","stringToUTF8","lengthBytesUTF8"]' \
  -o "$DIST/pixmotor.js"
command -v node >/dev/null || { echo "node no está en el PATH (hace falta para empaquetar el catálogo)" >&2; exit 1; }
node "$HERE/tools/bundle_catalog.js" "$HERE/../catalog" "$DIST/catalog-data.js"
cp "$HERE"/src/*.html "$HERE"/src/*.js "$HERE"/src/*.css "$DIST"/
echo "dist/: $(du -sk "$DIST" | cut -f1) KB"
