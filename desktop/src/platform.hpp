// © 2026 Byleem Codex.
// Capa de plataforma: selectores de archivos/carpetas, abrir carpeta en el explorador, rutas del usuario, icono.
#pragma once
#include <string>
#include <utility>
#include <vector>

namespace studio {
namespace plat {
using Filters = std::vector<std::pair<std::string, std::string>>;   // {"Personajes (JSON)", "*.json"}

// `window` = puntero nativo de webview_get_window (HWND / NSWindow* / GtkWindow*). Todas devuelven "" si se cancela.
std::string pick_folder(void* window, const std::string& title, const std::string& initial);
std::string pick_open_file(void* window, const std::string& title, const std::string& initial, const Filters& filters);
std::string pick_save_file(void* window, const std::string& title, const std::string& suggested_name, const Filters& filters);
bool open_folder(const std::string& path);   // en el explorador del sistema

std::string exe_dir();        // carpeta del ejecutable (UTF-8)
std::string documents_dir();  // Documentos del usuario
std::string config_dir();     // datos de la app (ajustes)
std::string platform_name();  // "Windows" | "macOS" | "Linux"
// Icono de la ventana y menú de la app (macOS: Editar/Salir). png = icono PNG incrustado.
void init_window(void* window, const unsigned char* png, size_t png_size);
}  // namespace plat
}  // namespace studio
