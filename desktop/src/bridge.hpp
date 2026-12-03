// © 2026 Byleem Codex.
// Puente nativo <-> interfaz web: funciones `px_*` (webview.bind) para catálogo en disco, selectores de carpeta/archivo,
// exportación por lotes, personajes como archivos, ajustes y autoprueba.
#pragma once
#include <string>
#include "webview/webview.h"

namespace studio {
struct BridgeOptions {
  bool selftest = false;
  bool keep_selftest_files = false;
};
// Registra todas las funciones en `w`. El objeto devuelto vive hasta `bridge_destroy`.
void* bridge_create(webview_t w, const BridgeOptions& opt);
void bridge_destroy(void* ctx);
int bridge_exit_code(void* ctx);   // código de salida (autoprueba: 0 = correcto)
}  // namespace studio
