// © 2026 Byleem Codex.
// Rampas de color (sombra -> base -> luz -> brillo) y familias. Datos idénticos a generator/palette.py.
#include <algorithm>
#include <cmath>
#include "palette.hpp"
#include <cstdlib>

namespace pm {

namespace {
struct RampDef { const char* name; std::vector<const char*> colors; };
struct FamDef { const char* name; std::vector<const char*> ramps; };

const std::vector<RampDef>& ramp_defs() {
  static const std::vector<RampDef> d = {
    {"skin_1", {"#a85d4a", "#d98e6a", "#efb58c", "#fbd9b3"}},
    {"skin_2", {"#8e4a35", "#c0764f", "#dc9a6a", "#f0bc8c"}},
    {"skin_3", {"#5c3226", "#8a5238", "#ac6f4c", "#c98c63"}},
    {"skin_4", {"#b87b73", "#e0a592", "#f3c7ae", "#fde6cf"}},
    {"hair_black", {"#1c1620", "#2f2631", "#463a48", "#6b5a66"}},
    {"hair_brown", {"#3a2218", "#5a3822", "#7d5230", "#a0723f"}},
    {"hair_blond", {"#a8782e", "#d0a24a", "#ecc968", "#f8e39a"}},
    {"hair_red", {"#6e2418", "#a03a20", "#c9582a", "#e88438"}},
    {"hair_grey", {"#59525c", "#847c86", "#aaa3aa", "#d2ccd0"}},
    {"cloth_red", {"#6a1f2a", "#9b3240", "#c4505a", "#e07c80"}},
    {"cloth_blue", {"#1f2f5a", "#32508a", "#4f78b8", "#83a6dc"}},
    {"cloth_green", {"#233f2a", "#3a6838", "#5b9248", "#8cbf68"}},
    {"cloth_ochre", {"#7a4a14", "#b0762a", "#d6a043", "#f0cc74"}},
    {"cloth_purple", {"#3a2450", "#5e3b80", "#8559a8", "#ad86d0"}},
    {"cloth_teal", {"#1d4144", "#2f6b6a", "#4a9890", "#7cc4b4"}},
    {"cloth_linen", {"#8a7560", "#b9a285", "#d9c8a6", "#efe4c8"}},
    {"leather", {"#3b2518", "#5e3b25", "#835638", "#a77a52"}},
    {"pants_brown", {"#33221a", "#503a2a", "#6e5238", "#8d6d4c"}},
    {"pants_blue", {"#1c2540", "#2d3d6a", "#44588e", "#6a80b4"}},
    {"pants_grey", {"#2b2830", "#46434c", "#656169", "#88838a"}},
    {"pig_pink", {"#9a5f63", "#d68981", "#f09a8c", "#ffc3b4"}},
    {"pig_pale", {"#b27a78", "#e8a898", "#f6c8b8", "#ffe8dc"}},
    {"pig_dark", {"#4a2c32", "#7a4a4c", "#9b6660", "#be8a80"}},
    {"snout", {"#8a4252", "#c8687a", "#e892a0", "#fcc4c8"}},
    {"fur_brown", {"#4a2c1a", "#7a4c2c", "#a56f42", "#cf9b66"}},
    {"fur_black", {"#1a1620", "#2c2733", "#433c4a", "#665e6c"}},
    {"fur_grey", {"#494650", "#716e78", "#98959e", "#c0bdc4"}},
    {"fur_cream", {"#a2825a", "#cfae80", "#e8cfa2", "#f8e8c6"}},
    {"fur_orange", {"#8a3c18", "#c0642a", "#e08a3e", "#f4b468"}},
    {"fur_white", {"#8f8a9a", "#bdb8c6", "#dcd8e2", "#f6f4fa"}},
    {"feather_red", {"#6a1f1a", "#a03528", "#cc5638", "#ea8a50"}},
    {"feather_blue", {"#1c3050", "#2e5a8c", "#4a86bc", "#82b4dc"}},
    {"beak", {"#9a5a14", "#d08a22", "#eeae3a", "#fcd470"}},
    {"cow_white", {"#948a98", "#c6bdc0", "#e6dfd8", "#faf6ee"}},
    {"cow_black", {"#131016", "#201b26", "#302a38", "#4a4254"}},
    {"cow_tan", {"#6a4024", "#9c683a", "#c28e56", "#deb47a"}},
    {"cow_red", {"#4a1c14", "#762e1e", "#9c4428", "#be6438"}},
    {"cow_brown", {"#392216", "#5c3822", "#805232", "#a6764a"}},
    {"cow_muzzle", {"#74464e", "#aa6e74", "#d09496", "#ecbab6"}},
    {"horn", {"#76644e", "#b0a07c", "#dacaa2", "#f4eac8"}},
    {"hoof_dark", {"#1a1414", "#2e2624", "#463a34", "#645448"}},
    {"wood", {"#3d2514", "#5f3b20", "#85572e", "#aa7a46"}},
    {"wood_light", {"#5a3c20", "#8a6234", "#b88a4e", "#dcb272"}},
    {"bark", {"#2e1c12", "#4a2e1c", "#6a4428", "#8a6038"}},
    {"leaf_green", {"#1f3d26", "#2f6030", "#478a3c", "#78b858"}},
    {"leaf_dark", {"#17301e", "#245028", "#367a34", "#5ea84c"}},
    {"leaf_autumn", {"#6e2410", "#a8481c", "#d27a2a", "#eeae48"}},
    {"stone", {"#3c3a44", "#5e5c68", "#827f8c", "#aaa7b2"}},
    {"metal", {"#4a4e60", "#7e849a", "#b8c0d4", "#f2f6ff"}},
    {"iron", {"#34343e", "#5c5e6c", "#8c90a0", "#c4c8d4"}},
    {"bronze", {"#5a3418", "#9a5e2a", "#cf8a3e", "#f0b866"}},
    {"gold", {"#8a5a10", "#d09a1c", "#f2c93a", "#fff0a0"}},
    {"glass", {"#6a88a0", "#9cc0d6", "#c8e4f0", "#f4fcff"}},
    {"cushion", {"#5a1f24", "#8a3238", "#b4505a", "#d87a80"}},
    {"moss", {"#22381c", "#3a5c28", "#5a8a36", "#8cb450"}},
    {"dirt", {"#241a14", "#3a2a1e", "#52402c", "#6e5a40"}},
    {"eye", {"#1a1218"}},
    {"white", {"#e8e2dc"}},
    {"ink", {"#2a1e24"}},
  };
  return d;
}
const std::vector<FamDef>& fam_defs() {
  static const std::vector<FamDef> d = {
    {"skin", {"skin_1", "skin_2", "skin_3", "skin_4"}},
    {"hair", {"hair_black", "hair_brown", "hair_blond", "hair_red", "hair_grey"}},
    {"cloth", {"cloth_red", "cloth_blue", "cloth_green", "cloth_ochre", "cloth_purple", "cloth_teal", "cloth_linen"}},
    {"pants", {"pants_brown", "pants_blue", "pants_grey", "leather"}},
    {"pig", {"pig_pink", "pig_pale", "pig_dark"}},
    {"fur", {"fur_brown", "fur_black", "fur_grey", "fur_cream", "fur_orange", "fur_white"}},
    {"leaf", {"leaf_green", "leaf_dark", "leaf_autumn"}},
    {"feather", {"feather_red", "feather_blue", "fur_orange"}},
    {"metal", {"metal", "iron", "bronze", "gold"}},
  };
  return d;
}
}  // namespace

Rgb hex_color(const std::string& s0) {
  std::string s = s0;
  if (!s.empty() && s[0] == '#') s.erase(0, 1);
  if (s.size() != 6) throw Error(E_ASSET, "color hexadecimal inválido: " + s0);
  char* end = nullptr;
  long v = std::strtol(s.c_str(), &end, 16);
  if (*end != 0 || v < 0) throw Error(E_ASSET, "color hexadecimal inválido: " + s0);
  return Rgb{{(int)((v >> 16) & 255), (int)((v >> 8) & 255), (int)(v & 255)}};
}

std::string hex_string(const Rgb& c) {
  static const char* H = "0123456789abcdef";
  std::string o = "#";
  for (int i = 0; i < 3; i++) { o += H[(c.v[i] >> 4) & 15]; o += H[c.v[i] & 15]; }
  return o;
}

bool ramp_exists(const std::string& name) {
  for (const auto& r : ramp_defs()) if (name == r.name) return true;
  return false;
}

std::vector<Rgb> ramp_by_name(const std::string& name) {
  for (const auto& r : ramp_defs()) {
    if (name == r.name) {
      std::vector<Rgb> out;
      for (const char* c : r.colors) out.push_back(hex_color(c));
      return out;
    }
  }
  throw Error(E_ASSET, "rampa desconocida: " + name);
}

std::vector<std::string> family(const std::string& name) {
  for (const auto& f : fam_defs()) {
    if (name == f.name) {
      std::vector<std::string> out;
      for (const char* r : f.ramps) out.push_back(r);
      return out;
    }
  }
  throw Error(E_ARCH, "familia desconocida: " + name);
}

std::vector<Rgb> ramp_colors(const Json& spec) {
  if (spec.is_string()) return ramp_by_name(spec.str());
  if (!spec.is_array() || spec.size() == 0) throw Error(E_ASSET, "rampa inválida");
  std::vector<Rgb> out;
  for (const Json& c : spec.items()) {
    if (c.is_string()) {
      out.push_back(hex_color(c.str()));
    } else if (c.is_array() && c.size() == 3) {
      Rgb r;
      for (int i = 0; i < 3; i++) {
        int64_t x = c.at((size_t)i).as_int();
        if (x < 0 || x > 255) throw Error(E_ASSET, "componente de color fuera de 0..255");
        r.v[i] = (int)x;
      }
      out.push_back(r);
    } else {
      throw Error(E_ASSET, "color de rampa inválido");
    }
  }
  return out;
}

Rgb outline_of(const std::vector<Rgb>& ramp) {
  const Rgb& r = ramp[0];
  const Rgb& l = ramp[std::min((size_t)2, ramp.size() - 1)];
  const double lum = (0.299 * l.v[0] + 0.587 * l.v[1] + 0.114 * l.v[2]) / 255.0;
  const double k = 0.62 - 0.30 * lum;
  return Rgb{{(int)(r.v[0] * (1 - k) + kDefaultOutline.v[0] * k),
              (int)(r.v[1] * (1 - k) + kDefaultOutline.v[1] * k),
              (int)(r.v[2] * (1 - k) + kDefaultOutline.v[2] * k)}};
}

Rgb vivid(const Rgb& c) {
  const double r = c.v[0] / 255.0, g = c.v[1] / 255.0, b = c.v[2] / 255.0;
  double v = std::max({r, g, b});
  const double d = v - std::min({r, g, b});
  double s = v > 0 ? d / v : 0, h = 0;
  if (d > 0) {
    if (v == r) h = 60.0 * std::fmod((g - b) / d + 6.0, 6.0);
    else if (v == g) h = 60.0 * ((b - r) / d + 2.0);
    else h = 60.0 * ((r - g) / d + 4.0);
  }
  // cuánto es follaje: 1 entre 75° y 155° de tono, con 10° de transición a cada lado
  const double leaf = std::clamp(std::min((h - 65.0) / 10.0, (165.0 - h) / 10.0), 0.0, 1.0);
  s = std::min(1.0, s * (1.15 + (1.32 - 1.15) * leaf));
  h = std::fmod(h - 8.0 * leaf + 360.0, 360.0);
  v += 0.10 * (1 - v) * (1 - v) * (1 - v);   // sombras levantadas; las luces casi no cambian
  const double m = v * (1 - s), k = v * s;
  auto ch = [&](double n) {
    const double t = std::fmod(n + h / 60.0, 6.0);
    return (int)std::lround((m + k - k * std::clamp(std::min(t, 4.0 - t), 0.0, 1.0)) * 255.0);
  };
  return Rgb{{ch(5), ch(3), ch(1)}};
}

void vivid_rgba(uint8_t* rgba, size_t pixels) {
  for (size_t i = 0; i < pixels; i++) {
    uint8_t* p = rgba + i * 4;
    if (p[3] == 0) continue;
    const Rgb c = vivid(Rgb{{p[0], p[1], p[2]}});
    for (int j = 0; j < 3; j++) p[j] = (uint8_t)c.v[j];
  }
}

}  // namespace pm
