// © 2026 Byleem Codex.
// Pixmotor Studio: ventana nativa (webview) que aloja la interfaz web incrustada. Sin servidor local, sin red.
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <thread>
#include <vector>
#include "bridge.hpp"
#include "platform.hpp"
#include "ui_data.hpp"
#include "util.hpp"
#include "webview/webview.h"

#if defined(_WIN32)
#include <windows.h>
#include <shellapi.h>
#endif

namespace {
using namespace studio;

const studio::EmbeddedFile* find_file(const std::string& name) {
  for (size_t i = 0; i < kEmbeddedCount; i++) if (name == kEmbedded[i].name) return &kEmbedded[i];
  return nullptr;
}
std::string file_text(const std::string& name) {
  const EmbeddedFile* f = find_file(name);
  return f ? std::string(reinterpret_cast<const char*>(f->data), f->size) : std::string();
}

// El WASM incrustado en pixmotor.js viaja como una cadena JS con bytes de control crudos (incluido NUL): una cadena C
// terminaría en el primer 0 y el HTML los alteraría. Se escriben como \xNN (equivalente dentro de un literal JS).
std::string escape_js_controls(const std::string& in) {
  std::string out;
  out.reserve(in.size() + in.size() / 8);
  static const char* hex = "0123456789abcdef";
  for (unsigned char c : in) {
    if ((c < 0x20 && c != '\t' && c != '\n') || c == 0x0d) { out += "\\x"; out += hex[c >> 4]; out += hex[c & 15]; }
    else out.push_back((char)c);
  }
  return out;
}

// Convierte index.html + archivos incrustados en una sola página (CSS y JS en línea).
std::string build_html() {
  std::string html = file_text("index.html");
  auto replace_all = [](std::string& s, const std::string& a, const std::string& b) {
    for (size_t p = 0; (p = s.find(a, p)) != std::string::npos; p += b.size()) s.replace(p, a.size(), b);
  };
  replace_all(html, "<link rel=\"stylesheet\" href=\"styles.css\">", "<style>\n" + file_text("styles.css") + "\n</style>");
  const std::string open = "<script src=\"", close = "\"></script>";
  for (size_t p = 0; (p = html.find(open, p)) != std::string::npos;) {
    const size_t e = html.find(close, p);
    if (e == std::string::npos) break;
    const std::string name = html.substr(p + open.size(), e - p - open.size());
    std::string repl;
    if (find_file(name)) {
      std::string js = file_text(name);
      js = escape_js_controls(js);
      replace_all(js, "</script", "<\\/script");
      replace_all(js, "<!--", "<\\!--");
      repl = "<script>\n" + js + "\n</script>";
    }   // los archivos no incrustados (catalog-data.js: el catálogo se lee de disco) se omiten
    html.replace(p, e + close.size() - p, repl);
    p += repl.size();
  }
  return html;
}

// Escribe la interfaz incrustada en una carpeta de datos de la app y devuelve su URL file://. Se usa en Windows (la
// carga de HTML directa de WebView2 tiene un límite de ~2 MB y la interfaz con WASM lo supera) y en Linux.
// Los archivos son idénticos a creator/dist (salvo que se quita el paquete de catálogo web, que aquí se lee de disco).
std::string percent_encode_path(const std::string& p) {
  static const char* hex = "0123456789ABCDEF";
  std::string o;
  for (unsigned char c : p) {
    if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.' || c == '~' || c == '/' || c == ':') o.push_back((char)c);
    else { o.push_back('%'); o.push_back(hex[c >> 4]); o.push_back(hex[c & 15]); }
  }
  return o;
}
bool extract_ui(std::string& url, std::string& err) {
  const fs::path dir = u8(plat::config_dir()) / ("ui-" PIXMOTOR_STUDIO_VERSION);
  std::error_code ec;
  fs::create_directories(dir, ec);
  if (ec) { err = "no se pudo crear " + to_u8(dir) + ": " + ec.message(); return false; }
  for (size_t i = 0; i < kEmbeddedCount; i++) {
    const EmbeddedFile& f = kEmbedded[i];
    if (std::string(f.name) == "icon.png") continue;
    std::string data(reinterpret_cast<const char*>(f.data), f.size);
    if (std::string(f.name) == "index.html") {
      const std::string tag = "<script src=\"catalog-data.js\"></script>\n";
      const size_t k = data.find(tag);
      if (k != std::string::npos) data.erase(k, tag.size());
    }
    std::string old;
    if (read_file(dir / u8(f.name), old) && old == data) continue;
    if (!write_text_file(dir / u8(f.name), data, &err)) return false;
  }
  std::string p = to_u8(dir / "index.html");
  for (char& c : p) if (c == '\\') c = '/';
  url = "file://" + std::string(p.size() && p[0] == '/' ? "" : "/") + percent_encode_path(p);
  return true;
}

void usage() {
  std::printf(
      "Pixmotor Studio %s - © 2026 Byleem Codex.\n"
      "Uso: pixmotor-studio [opciones]\n"
      "  --selftest        abre la interfaz, exporta 3 entradas a una carpeta temporal, verifica los archivos y sale (0 = correcto)\n"
      "  --keep            con --selftest, conserva los archivos generados\n"
      "  --log ARCHIVO     además de la consola, escribe el registro en ARCHIVO\n"
      "  --catalog CARPETA catálogo a usar por defecto (equivale a PIXMOTOR_CATALOG)\n"
      "  --version, --help\n",
      PIXMOTOR_STUDIO_VERSION);
}
}  // namespace

int studio_main(const std::vector<std::string>& args) {
  BridgeOptions opt;
  for (size_t i = 0; i < args.size(); i++) {
    const std::string& a = args[i];
    if (a == "--selftest") opt.selftest = true;
    else if (a == "--keep") opt.keep_selftest_files = true;
    else if (a == "--log" && i + 1 < args.size()) set_log_file(args[++i]);
    else if (a == "--catalog" && i + 1 < args.size()) {
#if defined(_WIN32)
      _putenv_s("PIXMOTOR_CATALOG", args[++i].c_str());
#else
      setenv("PIXMOTOR_CATALOG", args[++i].c_str(), 1);
#endif
    } else if (a == "--version") { std::printf("%s\n", PIXMOTOR_STUDIO_VERSION); return 0; }
    else if (a == "--help" || a == "-h") { usage(); return 0; }
    else { std::fprintf(stderr, "opción desconocida: %s\n", a.c_str()); usage(); return 2; }
  }

  // Modo de carga: "file" (Windows, Linux) o "html" (macOS). PIXMOTOR_UI_MODE=file|html fuerza uno (diagnóstico).
#if defined(__APPLE__)
  std::string mode = "html";
#else
  std::string mode = "file";
#endif
  if (const char* m = std::getenv("PIXMOTOR_UI_MODE")) if (std::string(m) == "file" || std::string(m) == "html") mode = m;
  std::string html, url;
  if (mode == "file") {
    std::string e;
    if (!extract_ui(url, e)) { log_line("No se pudo preparar la interfaz: " + e); return 4; }
    log_line("Pixmotor Studio " PIXMOTOR_STUDIO_VERSION " · interfaz en " + url);
  } else {
    html = build_html();
    log_line("Pixmotor Studio " PIXMOTOR_STUDIO_VERSION " · interfaz incrustada de " + std::to_string(html.size() / 1024) + " KB");
  }

  webview_t w = webview_create(std::getenv("PIXMOTOR_DEBUG") ? 1 : 0, nullptr);
  if (!w) { log_line("No se pudo crear la ventana (¿falta WebView2/WebKitGTK?)."); return 3; }
  webview_set_title(w, "Pixmotor Studio · Paradice");
  webview_set_size(w, 1440, 900, WEBVIEW_HINT_NONE);
  webview_set_size(w, 980, 640, WEBVIEW_HINT_MIN);
  const EmbeddedFile* icon = find_file("icon.png");
  plat::init_window(webview_get_window(w), icon ? icon->data : nullptr, icon ? icon->size : 0);

  void* bridge = bridge_create(w, opt);
  if (mode == "file") webview_navigate(w, url.c_str()); else webview_set_html(w, html.c_str());

  std::thread watchdog;
  if (opt.selftest) {   // si la interfaz no responde, no colgar la CI
    watchdog = std::thread([] {
      std::this_thread::sleep_for(std::chrono::seconds(150));
      log_line("AUTOPRUEBA FALLIDA: tiempo agotado (150 s)");
      std::_Exit(2);
    });
    watchdog.detach();
  }
  webview_run(w);
  const int code = opt.selftest ? bridge_exit_code(bridge) : 0;
  bridge_destroy(bridge);
  webview_destroy(w);
  return code;
}

#if defined(_WIN32)
int main() {
  // Con subsistema Windows no hay consola: engancharse a la del proceso padre (si la hay) para ver el registro.
  if (AttachConsole(ATTACH_PARENT_PROCESS)) {
    FILE* f = nullptr;
    freopen_s(&f, "CONOUT$", "w", stdout);
    freopen_s(&f, "CONOUT$", "w", stderr);
  }
  int argc = 0;
  LPWSTR* wargv = CommandLineToArgvW(GetCommandLineW(), &argc);
  std::vector<std::string> args;
  for (int i = 1; i < argc; i++) {
    const int n = WideCharToMultiByte(CP_UTF8, 0, wargv[i], -1, nullptr, 0, nullptr, nullptr);
    std::string s((size_t)std::max(n, 1) - 1, '\0');
    WideCharToMultiByte(CP_UTF8, 0, wargv[i], -1, s.data(), n, nullptr, nullptr);
    args.push_back(s);
  }
  LocalFree(wargv);
  return studio_main(args);
}
#else
int main(int argc, char** argv) {
  std::vector<std::string> args;
  for (int i = 1; i < argc; i++) args.push_back(argv[i]);
  return studio_main(args);
}
#endif
