// © 2026 Byleem Codex.
// Exportación por lotes (multihilo): hojas PNG + metadatos JSON + .tres de Godot + index.json.
#pragma once
#include <atomic>
#include <functional>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>
#include "json.hpp"

namespace studio {

struct ExportItem {
  std::string id;
  bool has_seed = false;
  uint64_t seed = 0;
  std::string overrides = "{}";   // JSON de cambios manuales sobre el preset (solo para la versión base)
};
struct ExportRequest {
  std::string out_dir;
  std::shared_ptr<const pm::Json> bundle;   // paquete de catálogo (ver catalog_bundle.hpp)
  std::vector<ExportItem> items;
  std::vector<int> sizes;
  int dirs = 8;
  std::string view = "rpg34";
  int variants = 0;                 // 0 = solo la base; N añade las semillas 1..N
  std::string res_prefix = "res://";
  bool icon = false;
};
struct ExportResult {
  int count = 0;                    // objetos escritos
  int files = 0;                    // archivos escritos (incluye index.json)
  double seconds = 0;
  bool canceled = false;
  std::vector<std::string> errors;
  std::string out_dir;
};

class Exporter {
 public:
  using Progress = std::function<void(int done, int total, const std::string& current)>;
  using Done = std::function<void(const ExportResult&)>;
  ~Exporter();
  // Devuelve "" si arrancó (total = nº de objetos) o el mensaje de error.
  std::string start(ExportRequest req, Progress progress, Done done, int* total);
  void cancel() { cancel_ = true; }
  bool running() const { return running_; }
  void join();

 private:
  void run(ExportRequest req, int total, Progress progress, Done done);
  std::atomic<bool> cancel_{false}, running_{false};
  std::thread sup_;
};

// Normaliza un prefijo res:// (siempre empieza por res:// y acaba en '/').
std::string normalize_res_prefix(const std::string& p);
}  // namespace studio
