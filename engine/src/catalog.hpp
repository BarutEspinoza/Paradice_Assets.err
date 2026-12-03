// © 2026 Byleem Codex.
// Catálogo de objetos 100 % datos: recetas (catalog/recipes) + entradas (catalog/entries) + categorías.
#pragma once
#include <functional>
#include <memory>
#include <string>
#include <vector>
#include "asset.hpp"
#include "recipe.hpp"

namespace pm {

struct CatalogEntry {
  std::string id, recipe, label_es, category, source;
  std::vector<std::string> tags;
  Json params = Json::object();      // preset
  Json variation = Json::object();   // {param: dispersión}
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

  // Cada entrada se construye y renderiza a 16, 32 y 64 px (por defecto y con extra_seeds semillas a 32 px).
  ValidationReport validate(int extra_seeds = 3) const;

 private:
  RecipeSet recipes_;
  std::vector<CatalogEntry> entries_;
  std::vector<std::pair<std::string, std::string>> category_list_;   // path, label
  bool has_categories_ = false;
  std::vector<std::string> recipe_files_;
  std::string category_source_;
  void add_entry_obj(const Json& e, const std::string& source, const std::string& path, const std::string& default_category);
};

}  // namespace pm
