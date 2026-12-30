// © 2026 Byleem Codex.
#pragma once
#include <cstddef>
#include <cstdint>
#include <string>
#include <vector>
#include "json.hpp"

namespace pm {

struct Rgb {
  int v[3];
  bool operator==(const Rgb& o) const { return v[0] == o.v[0] && v[1] == o.v[1] && v[2] == o.v[2]; }
  bool operator<(const Rgb& o) const {
    return v[0] != o.v[0] ? v[0] < o.v[0] : (v[1] != o.v[1] ? v[1] < o.v[1] : v[2] < o.v[2]);
  }
};
constexpr Rgb kDefaultOutline{{30, 18, 24}};

Rgb hex_color(const std::string& s);
std::string hex_string(const Rgb& c);                 // "#rrggbb" en minúsculas
bool ramp_exists(const std::string& name);
std::vector<Rgb> ramp_by_name(const std::string& name);
std::vector<std::string> family(const std::string& name);   // nombres de rampas de una familia
std::vector<Rgb> ramp_colors(const Json& spec);        // nombre | lista de "#hex" | lista de [r,g,b]
Rgb outline_of(const std::vector<Rgb>& ramp);          // contorno selectivo automático

// Paleta vívida B (elegida por el dueño): saturación +15 %; follaje +32 % y tono -8°; sombras levantadas.
Rgb vivid(const Rgb& c);
void vivid_rgba(uint8_t* rgba, size_t pixels);         // en el sitio; no toca el alfa ni los píxeles vacíos

}  // namespace pm
