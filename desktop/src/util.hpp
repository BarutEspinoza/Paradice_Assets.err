// © 2026 Byleem Codex.
// Utilidades comunes: rutas UTF-8, lectura/escritura de archivos, base64, nombres seguros.
#pragma once
#include <filesystem>
#include <string>
#include <vector>

namespace studio {
namespace fs = std::filesystem;

fs::path u8(const std::string& s);          // UTF-8 -> ruta (en Windows, UTF-16)
std::string to_u8(const fs::path& p);       // ruta -> UTF-8
bool read_file(const fs::path& p, std::string& out, std::string* err = nullptr);
bool write_file(const fs::path& p, const void* data, size_t n, std::string* err = nullptr);
bool write_text_file(const fs::path& p, const std::string& s, std::string* err = nullptr);
std::string base64_decode(const std::string& in);
// Segmento de ruta seguro: [A-Za-z0-9_.-], el resto -> '_' (idéntico al de la interfaz web, export.js).
std::string safe_seg(const std::string& s);
std::string safe_cat(const std::string& category);   // "a/b" -> "a/b" con cada segmento seguro
std::string now_stamp();
void log_line(const std::string& s);        // stderr (+ archivo si se pasó --log)
void set_log_file(const std::string& path);
}  // namespace studio
