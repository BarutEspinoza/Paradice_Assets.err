// © 2026 Byleem Codex.
// Catálogo de objetos 100 % datos: recetas (catalog/recipes) + entradas (catalog/entries) + categorías.
#pragma once
#include <functional>
#include <memory>
#include <string>
#include <vector>
#include <map>
#include <mutex>
#include "asset.hpp"
#include "escala.hpp"
#include "recipe.hpp"

namespace pm {

struct CatalogEntry {
  std::string id, recipe, label_es, category, source;
  std::vector<std::string> tags;
  Json params = Json::object();      // preset
  Json variation = Json::object();   // {param: dispersión}
  RealFit size_m;                    // tamaño real absoluto de esta entrada (opcional; ver escala_real.json)
};

struct ValidationIssue {
  std::string where;     // archivo:ruta o id
  std::string message;
  bool warning = false;
};
struct ValidationReport {
  int recipes = 0, entries = 0, builds = 0, renders = 0;
  double seconds = 0;
  std::vector<ValidationIssue> issues;
  int errors() const { int n = 0; for (const auto& i : issues) n += i.warning ? 0 : 1; return n; }
  int warnings() const { return (int)issues.size() - errors(); }
  Json to_json() const;
};

class Catalog {
 public:
  // Raíz del catálogo: categories.json, recipes/**.json, entries/**.json (la categoría por defecto sale de la carpeta).
  void load_dir(const std::string& root);
  void add_recipes_json(const std::string& text, const std::string& source, const std::string& default_category = "");
  void add_entries_json(const std::string& text, const std::string& source, const std::string& default_category = "");
  void set_categories_json(const std::string& text, const std::string& source);

  Json categories_json() const;                                              // árbol con 'path', 'label_es', 'count'
  Json list_entries_json(const std::string& category, bool recursive) const;   // lista plana (category vacío = todo)
  std::vector<const CatalogEntry*> entries_in(const std::string& category, bool recursive) const;
  const CatalogEntry& entry(const std::string& id) const;                   // lanza E_NOTFOUND
  bool has_entry(const std::string& id) const;
  const std::vector<CatalogEntry>& entries() const { return entries_; }
  const RecipeSet& recipes() const { return recipes_; }

  Json entry_info_json(const std::string& id) const;
  Json entry_schema(const std::string& id) const;                           // esquema con el preset como valores por defecto
  // Parámetros finales: preset + variación sembrada + overrides, normalizados.
  Json entry_params(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed) const;
  Json build_json(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed, int px = 32) const;
  std::shared_ptr<Asset> build(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed, int px = 32) const;

  // Escala real (opt-in por datos): catalog/escala_real.json. Con la tabla cargada, cada asset construido lleva 'real_scale'
  // (metros por unidad de modelo) = objetivo / medida del modelo; sin tabla queda en 1 (comportamiento anterior).
  const RealTable& real_table() const { return scale_; }
  void set_real_json(const std::string& text, const std::string& source) { scale_.load_text(text, source); }
  // Objetivo aplicable a una entrada y de dónde sale: "entrada" | "receta" | "categoría" | "" (ninguno)
  RealFit entry_target(const std::string& id, std::string* origin = nullptr) const;
  // Dimensiones reales (m) de la entrada por defecto, y rango plausible aplicable
  RealDims entry_dims(const std::string& id, bool has_seed = false, uint64_t seed = 0) const;
  RealRange entry_range(const std::string& id) const;
  // Arquetipo (personajes, 'tree', 'chair'...) con su escala real: el objetivo de la tabla se mide sobre el modelo por defecto
  // (así las variantes sembradas conservan sus proporciones relativas).
  std::shared_ptr<Asset> build_archetype(const std::string& name, bool has_seed, uint64_t seed, const Json& extra) const;

  // Cada entrada se construye y renderiza a 16, 32 y 64 px (por defecto y con extra_seeds semillas a 32 px).
  ValidationReport validate(int extra_seeds = 3) const;

 private:
  RecipeSet recipes_;
  std::vector<CatalogEntry> entries_;
  std::vector<std::pair<std::string, std::string>> category_list_;   // path, label
  bool has_categories_ = false;
  std::vector<std::string> recipe_files_;
  std::string category_source_;
  RealTable scale_;
  struct DimCache { std::mutex mu; std::map<std::string, RealDims> dims; };
  std::shared_ptr<DimCache> cache_ = std::make_shared<DimCache>();
  RealDims recipe_default_dims(const std::string& recipe_id) const;
  void apply_real_scale(Json& asset, const CatalogEntry& e, const Recipe& r) const;
  void add_entry_obj(const Json& e, const std::string& source, const std::string& path, const std::string& default_category);
};

}  // namespace pm
