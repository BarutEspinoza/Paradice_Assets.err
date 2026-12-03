// © 2026 Byleem Codex.
// Lee una carpeta de catálogo (categories.json + recipes/** + entries/**) y la devuelve como un "paquete" JSON con el
// mismo formato que creator/tools/bundle_catalog.js:
//   { format: 1, categories, recipes: [{source, category, data}], entries: [{source, category, data}] }
// Así la interfaz (WASM) y la exportación nativa cargan exactamente lo mismo, sin pasar rutas no-ASCII al motor.
#pragma once
#include <string>
#include "json.hpp"
#include "util.hpp"

namespace studio {
bool read_catalog_bundle(const fs::path& dir, pm::Json& out, std::string& err);
// Carpeta de catálogo por defecto: $PIXMOTOR_CATALOG, junto al ejecutable, Resources (macOS) o un ancestro.
fs::path default_catalog_dir();
}  // namespace studio
