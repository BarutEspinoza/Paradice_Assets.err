// © 2026 Byleem Codex.
// Animadores de recetas: definiciones (parámetros permitidos) y generación de clips.
#pragma once
#include <string>
#include <vector>
#include "anim.hpp"

namespace pm {

// Tipos de parámetro: 'n' número/expresión, 's' texto, 'b' booleano, 'l' lista de textos.
struct AnimParamDef { const char* key; char kind; const char* doc; };
struct AnimDef {
  const char* name;
  const char* doc;
  int frames;          // frames por defecto
  double fps;          // fps por defecto
  bool loop;           // bucle por defecto
  bool free_form;      // biped/quadruped: parámetros libres (nombres de huesos y números)
  std::vector<AnimParamDef> params;
};
const std::vector<AnimDef>& anim_defs();
const AnimDef* find_anim_def(const std::string& name);

}  // namespace pm
