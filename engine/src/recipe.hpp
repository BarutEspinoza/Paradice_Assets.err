// © 2026 Byleem Codex.
// Recetas (DSL JSON): familias paramétricas de objetos -> asset JSON del motor.
// Ver catalog/README.md para la guía completa del formato.
#pragma once
#include <map>
#include <string>
#include <vector>
#include "json.hpp"

namespace pm {

struct ParamDef {
  std::string id, label_es, type, group;   // type: float | int | bool | enum
  double min = 0, max = 0, step = 0, def = 0;
  std::string def_str;                     // enum: id de la opción por defecto
  std::vector<std::pair<std::string, std::string>> options;   // id, label_es
};

struct Recipe {
  std::string id, label_es, category, source;
  std::vector<std::string> tags;
  bool is_abstract = false;
  bool weathering = true;
  Json body;                       // receta fusionada (tras 'extends')
  std::vector<ParamDef> params;    // incluye los parámetros automáticos de desgaste
  std::vector<std::string> animations;   // nombres de animaciones
};

class RecipeSet {
 public:
  // Registra una receta (objeto) con su procedencia (archivo). Id duplicado = error.
  void add(const Json& recipe, const std::string& source);
  bool has(const std::string& id) const { return raw_.count(id) > 0; }
  const Recipe& get(const std::string& id) const;   // resuelve 'extends' y valida; lanza Error con la ruta
  std::vector<std::string> ids() const;
  const std::string& source_of(const std::string& id) const;

 private:
  std::map<std::string, Json> raw_;
  std::map<std::string, std::string> src_;
  mutable std::map<std::string, Recipe> resolved_;
  mutable std::vector<std::string> stack_;
};

// Esquema de parámetros en el mismo formato que pm_archetype_schema; 'defaults' (opcional) sustituye los valores por defecto.
Json recipe_schema(const Recipe& r, const Json* defaults);
// Valores completos y acotados. strict=true: ids desconocidos o enums inválidos son error; false: se ignoran/valor por defecto.
Json recipe_normalize(const Recipe& r, const Json& values, bool strict);
// Construye el asset JSON. 'values' se normaliza (no estricto). La semilla alimenta rand()/choice() y el desgaste.
// px = tamaño del frame de destino: la variable 'px' de las expresiones permite quitar detalles pequeños ("if":"px>=32").
Json recipe_build(const Recipe& r, const Json& values, bool has_seed, uint64_t seed, const std::string& asset_name, int px = 32);

}  // namespace pm
