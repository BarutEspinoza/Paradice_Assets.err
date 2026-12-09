// © 2026 Byleem Codex.
// Escala real: tabla de tamaños reales (catalog/escala_real.json) y utilidades de medición.
// Las recetas se modelan normalizadas (~1 unidad); la tabla fija cuántos metros mide cada tipo de objeto. El motor escala el
// modelo de forma uniforme en el render (asset.real_scale = metros por unidad de modelo), sin tocar la geometría.
#pragma once
#include <map>
#include <string>
#include "json.hpp"

namespace pm {

// Objetivo de tamaño: dim 'h' = alto (eje y), 'l' = lado horizontal mayor, 'x' = dimensión mayor de las tres.
struct RealFit {
  bool valid = false;
  char dim = 'h';
  double m = 0.0;
};

// Rango plausible de una dimensión en metros (para la auditoría).
struct RealRange {
  bool has_h = false, has_l = false, has_x = false;
  double h[2] = {0, 0}, l[2] = {0, 0}, x[2] = {0, 0};
  bool any() const { return has_h || has_l || has_x; }
};

struct RealDims {
  double w = 0, d = 0, h = 0;   // ancho (x), fondo (z), alto (y)
  double l() const { return w > d ? w : d; }
  double x() const { double m = l(); return h > m ? h : m; }
  double get(char dim) const { return dim == 'h' ? h : (dim == 'l' ? l() : x()); }
};

class RealTable {
 public:
  void load_text(const std::string& text, const std::string& source);
  bool loaded() const { return loaded_; }
  // Objetivos: de entrada (absoluto), de receta (para su modelo por defecto), de categoría (receta sin objetivo propio, sube por
  // la ruta de la categoría) y de arquetipo.
  RealFit entry_fit(const std::string& id) const;
  RealFit recipe_fit(const std::string& id) const;
  RealFit category_fit(const std::string& category) const;
  RealFit archetype_fit(const std::string& name) const;
  // Rangos plausibles (receta > categoría y sus padres).
  RealRange entry_range(const std::string& id) const;
  RealRange recipe_range(const std::string& id) const;
  RealRange category_range(const std::string& category) const;
  RealRange archetype_range(const std::string& name) const;
  RealFit fit_from_json(const Json& j) const;   // {"h":x} | {"l":x} | {"max":x} | número (= alto)
  double camera_pitch_deg() const { return pitch_; }

 private:
  struct Node { RealFit fit; RealRange range; };
  std::map<std::string, Node> entries_, recipes_, categories_, archetypes_;
  bool loaded_ = false;
  double pitch_ = 40.0;
  static Node parse_node(const Json& j, const std::string& where);
  static RealFit parse_fit(const Json& j, const std::string& where);
};

}  // namespace pm
