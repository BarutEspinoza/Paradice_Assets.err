// © 2026 Byleem Codex.
// Núcleo de tiles: rampas propias, ruido periódico, campo de píxeles, desgaste y resolución a color.
#include <algorithm>
#include <cmath>
#include "pixelart.hpp"
#include "tiles_int.hpp"

namespace pm {

namespace { thread_local bool g_tile_pixel = false; }
bool tile_style_pixel() { return g_tile_pixel; }
TileStyleScope::TileStyleScope(bool on) : prev(g_tile_pixel) { g_tile_pixel = prev || on; }
TileStyleScope::~TileStyleScope() { g_tile_pixel = prev; }

// ---------------------------------------------------------------- hash
uint32_t tmix(uint32_t h) {
  h ^= h >> 16; h *= 0x7feb352dU; h ^= h >> 15; h *= 0x846ca68bU; h ^= h >> 16;
  return h;
}
uint32_t thash(uint32_t a, uint32_t b, uint32_t c, uint32_t d) {
  uint32_t h = tmix(a * 0x9E3779B1U + 0x1234567U);
  h = tmix(h ^ (b * 0x85ebca6bU + 0x7f4a7c15U));
  h = tmix(h ^ (c * 0xc2b2ae35U + 0x165667b1U));
  h = tmix(h ^ (d * 0x27d4eb2fU + 0x94d049bbU));
  return h;
}

// ---------------------------------------------------------------- rampas propias (oscuro -> claro)
namespace {
struct TR { const char* name; std::vector<const char*> c; };
const std::vector<TR>& tile_ramp_defs() {
  static const std::vector<TR> d = {
    // suelos naturales
    {"grass", {"#275f3e", "#3a7b40", "#568c4d", "#7aad55", "#96c55f"}},
    {"grass_dark", {"#1b4332", "#275f3e", "#3a7b40", "#568c4d"}},
    {"grass_dry", {"#5a5a2c", "#7a7a38", "#98963f", "#bab556", "#d4cf78"}},
    {"grass_swamp", {"#1d3a2c", "#2b4f35", "#3d6b3e", "#587f45"}},
    {"earth", {"#3e2e24", "#5d4637", "#7a5f48", "#967a5d", "#b09878"}},
    {"mud", {"#33261d", "#4a382a", "#625038", "#7c6648"}},
    {"bog", {"#2a3626", "#3c4a30", "#526038", "#6c7c4a"}},
    {"sand", {"#a98a54", "#c4a56c", "#d8bf86", "#e8d4a0", "#f4e6bc"}},
    {"sandstone", {"#7a5630", "#9a7040", "#b78d56", "#d0a86f", "#e6c48c"}},
    {"snow", {"#7a93b0", "#9bb3cc", "#bdd0e2", "#dbe8f3", "#f3f9fd"}},
    {"ice", {"#4a7399", "#6a98bc", "#8fbad6", "#b5d8ea", "#dcf0fa"}},
    {"gravel", {"#3f3b3a", "#5a5552", "#78726d", "#98918a", "#b8b0a6"}},
    // piedra y construcción
    {"flag", {"#4f4339", "#665653", "#8a7a62", "#a89678", "#c4b392"}},
    {"wall_stone", {"#2f2929", "#4f525d", "#565a65", "#646e79", "#6c7a86"}},
    {"wall_dark", {"#241f22", "#363842", "#454854", "#565a65"}},
    {"cream", {"#8e8074", "#b4a58f", "#c7b39b", "#e2d5b9", "#fff5d8"}},
    {"mortar", {"#2f2929", "#3d3434", "#4d4240", "#625650"}},
    {"cobble", {"#58504e", "#766a66", "#968a82", "#b5a89b", "#d0c4b2"}},
    {"brick", {"#4a2424", "#6d1924", "#8a2a2a", "#9e3931", "#c0584a"}},
    {"brick_brown", {"#3a2420", "#5a3328", "#7a4636", "#98604a", "#b57c5e"}},
    {"cave_rock", {"#22202a", "#33313d", "#464452", "#5b5868", "#737082"}},
    {"slate", {"#2a2d38", "#3c4150", "#515869", "#69728a"}},
    {"marble", {"#6e6a80", "#8f8ba3", "#b2aebf", "#d0cdd9", "#ebe8f0"}},
    {"marble_dark", {"#24222e", "#38364a", "#524f68", "#73708f"}},
    {"concrete", {"#66666d", "#787880", "#8a8a92", "#9c9ca4", "#aeaeb6"}},
    {"asphalt", {"#3a3b43", "#4a4c55", "#5c5e68", "#70727c"}},
    {"paint_white", {"#b8b8b2", "#d8d8d0", "#eeeee6", "#fffff6"}},
    {"paint_yellow", {"#a67f18", "#cca22a", "#e8c040", "#fcdc6c"}},
    {"carpet_red", {"#4c141c", "#6e1f28", "#8c2c34", "#aa3c44", "#c4585c"}},
    {"carpet_blue", {"#1a2448", "#283766", "#374c88", "#4c64aa"}},
    {"carpet_green", {"#1a3326", "#264a34", "#356445", "#4a7f58"}},
    {"hay", {"#8a6a22", "#aa8630", "#c8a43e", "#e0c258", "#f2da80"}},
    {"rail", {"#2c2a2e", "#46434a", "#625f68", "#827f8a"}},
    // líquidos
    {"water", {"#1d3f6e", "#2a5a96", "#3a7ac0", "#62a2dc", "#a6d6f2"}},
    {"water_deep", {"#112848", "#1a3c6a", "#265690", "#366fae"}},
    {"water_swamp", {"#1c3430", "#27493f", "#385f4e", "#547a5e", "#7a9a74"}},
    {"lava", {"#4a0e0e", "#8a1c10", "#d4421a", "#f5a02a", "#fff0a0"}},
    {"lava_crust", {"#1a1214", "#2e1e22", "#46303a", "#664846"}},
    {"shadow", {"#16121a"}},
    {"foam", {"#a6d6f2", "#d8f0fa", "#ffffff"}},
  };
  return d;
}
}  // namespace

bool tile_ramp_exists(const std::string& name) {
  for (const auto& r : tile_ramp_defs()) if (name == r.name) return true;
  return ramp_exists(name);
}
std::vector<Rgb> tile_ramp(const std::string& name) {
  for (const auto& r : tile_ramp_defs()) {
    if (name == r.name) {
      std::vector<Rgb> o;
      for (const char* c : r.c) o.push_back(hex_color(c));
      return o;
    }
  }
  if (ramp_exists(name)) return ramp_by_name(name);
  std::string all;
  for (const auto& r : tile_ramp_defs()) all += (all.empty() ? "" : ", ") + std::string(r.name);
  throw Error(E_ASSET, "rampa desconocida: '" + name + "' (rampas de tiles: " + all + "; también valen las del motor)");
}
std::vector<std::string> tile_ramp_names() {
  std::vector<std::string> v;
  for (const auto& r : tile_ramp_defs()) v.push_back(r.name);
  return v;
}

// ---------------------------------------------------------------- RampSet
int RampSet::add(const std::string& name) {
  for (size_t i = 0; i < names.size(); i++) if (names[i] == name) return (int)i;
  return add_colors(name, tile_ramp(name));
}
int RampSet::add_colors(const std::string& name, const std::vector<Rgb>& c) {
  for (size_t i = 0; i < names.size(); i++) if (names[i] == name) return (int)i;
  if (ramps.size() >= 200) throw Error(E_ASSET, "demasiadas rampas en un tile");
  names.push_back(name);
  ramps.push_back(tile_style_pixel() && names.back().find("~aged") == std::string::npos ? pixel_tile_ramp(c) : c);
  return (int)ramps.size() - 1;
}
int RampSet::aged(int id) {
  auto it = aged_.find(id);
  if (it != aged_.end()) return it->second;
  std::vector<Rgb> o;
  for (const Rgb& c : ramps[(size_t)id]) {
    const double L = 0.3 * c.v[0] + 0.59 * c.v[1] + 0.11 * c.v[2];
    const double wr = L * 1.03 + 6, wg = L * 0.98 + 4, wb = L * 0.88 + 2;
    Rgb r;
    const double k = 0.55;
    r.v[0] = (int)std::lround(std::min(255.0, c.v[0] + (wr - c.v[0]) * k));
    r.v[1] = (int)std::lround(std::min(255.0, c.v[1] + (wg - c.v[1]) * k));
    r.v[2] = (int)std::lround(std::min(255.0, c.v[2] + (wb - c.v[2]) * k));
    o.push_back(r);
  }
  const int nid = add_colors(names[(size_t)id] + "~aged", o);
  aged_[id] = nid;
  return nid;
}
std::vector<Rgb> RampSet::palette() const {
  std::vector<Rgb> all;
  for (const auto& r : ramps) for (const Rgb& c : r) all.push_back(c);
  std::sort(all.begin(), all.end());
  all.erase(std::unique(all.begin(), all.end()), all.end());
  return all;
}

void Field::init(int W, int H) {
  w = W; h = H;
  const size_t n = (size_t)W * (size_t)H;
  rid.assign(n, 0); tone.assign(n, 0.5f); gap.assign(n, 0.f); edge.assign(n, 1.f); pid.assign(n, 0); alpha.assign(n, 255); keep.assign(n, 0);
}

// ---------------------------------------------------------------- ruido periódico
double Noise::rnd(uint32_t a, uint32_t b, uint32_t c, uint32_t salt) const { return hrand(thash(a ^ seed, b, c, salt * 7919u + 13u)); }

static inline double fade(double t) { return t * t * t * (t * (t * 6 - 15) + 10); }

double Noise::value(double u, double v, int fx, int fy, uint32_t salt) const {
  const int NX = std::max(1, fx * W), NY = std::max(1, fy * H);
  const double x = (tile_units ? u / W : u) * NX, y = (tile_units ? v / H : v) * NY;
  const double fxl = std::floor(x), fyl = std::floor(y);
  const int ix = (int)fxl, iy = (int)fyl;
  const double tx = fade(x - fxl), ty = fade(y - fyl);
  auto g = [&](int i, int j) { return rnd((uint32_t)pmod(i, NX), (uint32_t)pmod(j, NY), 0, salt + 101u); };
  const double a = g(ix, iy), b = g(ix + 1, iy), c = g(ix, iy + 1), d = g(ix + 1, iy + 1);
  return lerpd(lerpd(a, b, tx), lerpd(c, d, tx), ty);
}
double Noise::fbm(double u, double v, int fx, int fy, int oct, uint32_t salt) const {
  double sum = 0, amp = 1, tot = 0;
  for (int o = 0; o < oct; o++) {
    sum += amp * value(u, v, fx << o, fy << o, salt + (uint32_t)o * 31u);
    tot += amp;
    amp *= 0.5;
  }
  return sum / tot;
}
Noise::Cell Noise::worley(double u, double v, int cx, int cy, double jitter, uint32_t salt) const {
  const int NX = std::max(1, cx * W), NY = std::max(1, cy * H);
  const double x = (tile_units ? u / W : u) * NX, y = (tile_units ? v / H : v) * NY;
  const int ix = (int)std::floor(x), iy = (int)std::floor(y);
  Cell best;
  best.f1 = best.f2 = 1e9;
  for (int dj = -1; dj <= 1; dj++)
    for (int di = -1; di <= 1; di++) {
      const int i = ix + di, j = iy + dj;
      const uint32_t wi = (uint32_t)pmod(i, NX), wj = (uint32_t)pmod(j, NY);
      const double fxp = i + 0.5 + (rnd(wi, wj, 1, salt + 211u) - 0.5) * jitter;
      const double fyp = j + 0.5 + (rnd(wi, wj, 2, salt + 211u) - 0.5) * jitter;
      const double dx = (fxp - x) / NX * W, dy = (fyp - y) / NY * H;   // en tiles
      const double d = std::sqrt(dx * dx + dy * dy);
      const uint32_t id = thash(wi, wj, 77u, salt + seed);
      if (d < best.f1) {
        best.f2 = best.f1; best.id2 = best.id;
        best.f1 = d; best.id = id; best.dx = dx; best.dy = dy;
      } else if (d < best.f2) {
        best.f2 = d; best.id2 = id;
      }
    }
  return best;
}

// ---------------------------------------------------------------- utilidades de campo
void stamp(GenCtx& c, Field& f, int X, int Y, int rid, double tone) {
  const int x = pmod(X - c.ox, f.w), y = pmod(Y - c.oy, f.h);
  const size_t i = f.at(x, y);
  f.rid[i] = (uint8_t)rid; f.tone[i] = (float)tone; f.alpha[i] = 255;
}

// Bisel: el borde claro (arriba/izquierda de la junta) sube una franja de la rampa y el oscuro (abajo/derecha) baja una; así
// el relieve queda en colores planos y no en ruido de píxeles. axis: 0 ambos ejes, 1 solo filas (juntas horizontales), 2 solo columnas.
void bevel(Field& f, double hl, double sh, const RampSet* rs, int axis) {
  std::vector<float> nt = f.tone;
  for (int y = 0; y < f.h; y++)
    for (int x = 0; x < f.w; x++) {
      const size_t i = f.at(x, y);
      if (f.gap[i] > 0.5f || f.rid[i] == 255) continue;
      const bool gl = axis != 1 && f.gap[f.wrap(x - 1, y)] > 0.5f, gt = axis != 2 && f.gap[f.wrap(x, y - 1)] > 0.5f;
      const bool gr = axis != 1 && f.gap[f.wrap(x + 1, y)] > 0.5f, gb = axis != 2 && f.gap[f.wrap(x, y + 1)] > 0.5f;
      const bool lit = gl || gt, dark = gr || gb;
      const double step = rs ? 1.0 / (double)rs->ramps[f.rid[i]].size() : 0.0;
      if (lit && !dark) nt[i] = (float)clamp01(f.tone[i] + (rs ? (hl > 0 ? step : 0.0) : hl));
      else if (dark && !lit) nt[i] = (float)clamp01(f.tone[i] - (rs ? (sh > 0 ? step : 0.0) : sh));
    }
  f.tone.swap(nt);
}

// ---------------------------------------------------------------- desgaste
void apply_weather(Field& f, RampSet& rs, const Noise& N, const TileWeather& w, int px, int ox, int oy, int moss_r, int dirt_r, int hole_r,
                   bool keep_alpha, int wall_rows) {
  if (!w.any()) return;
  const size_t n = f.rid.size();
  const double dpx = 1.0 / px;
  auto UV = [&](int x, int y, double& u, double& v) { u = (x + ox + 0.5) / px; v = (y + oy + 0.5) / px; };
  (void)keep_alpha;
  // estilo pixel: el azar por píxel se toma en coordenadas envueltas del dominio (continuidad exacta)
  const bool wrap_rnd = tile_style_pixel();
  auto RX = [&](int x) { return (uint32_t)(wrap_rnd ? pmod(x + ox, f.w) : x + ox); };
  auto RY = [&](int y) { return (uint32_t)(wrap_rnd ? pmod(y + oy, f.h) : y + oy); };
  // edad: manchas desaturadas
  if (w.age > 0) {
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (f.rid[i] == 255) continue;
        double u, v; UV(x, y, u, v);
        const double m = N.fbm(u, v, 3, 3, 3, 901);
        if (m < w.age * 0.85 + 0.02 * w.age) {
          f.rid[i] = (uint8_t)rs.aged(f.rid[i]);
          f.tone[i] = (float)clamp01(f.tone[i] - 0.06 * w.age * N.rnd(RX(x), RY(y), 5, 3));
        }
      }
  }
  // suciedad
  if (w.dirt > 0) {
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (f.rid[i] == 255 || f.gap[i] > 0.5f) continue;
        double u, v; UV(x, y, u, v);
        const double near = clamp01(1.0 - f.edge[i] / 0.16);
        const double m = 0.62 * N.fbm(u, v, 5, 5, 3, 931) + 0.38 * near;
        if (m > 1.02 - w.dirt * 0.62) {
          f.rid[i] = (uint8_t)dirt_r;
          f.tone[i] = (float)clamp01(f.tone[i] * 0.85 + 0.1);
        }
      }
  }
  // grietas: líneas de un Voronoi poco denso, con trazo irregular y que aparecen progresivamente
  if (w.cracks > 0) {
    const double cw = std::max(0.030, 0.8 * dpx);
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (f.rid[i] == 255) continue;
        double u, v; UV(x, y, u, v);
        const double wu = u + (N.value(u, v, 7, 7, 991) - 0.5) * 0.06, wv = v + (N.value(u, v, 7, 7, 993) - 0.5) * 0.06;
        const Noise::Cell c = N.worley(wu, wv, 3, 3, 0.95, 1001);
        const double line = (c.f2 - c.f1) * 0.5;
        if (line < cw && N.value(u, v, 5, 5, 1009) < w.cracks * 0.7 + 0.05 * (w.cracks > 0)) {
          f.tone[i] = (float)(line < cw * 0.55 ? 0.0 : std::min<double>(f.tone[i], 0.25));
          f.gap[i] = std::max(f.gap[i], 0.6f);
        }
      }
  }
  // musgo: en juntas, grietas, base del muro y zonas sombreadas, como manchas con ruido. La afinidad (0..~1.3) dice dónde
  // prefiere crecer; el umbral baja con 'moss' (0,5 ~ juntas + base; 1 = abundante pero la piedra se sigue leyendo).
  if (w.moss > 0) {
    const double ned = std::max(0.05, 1.1 * dpx);   // ancho de la franja "junto a la junta" en tiles
    std::vector<uint8_t> mm(n, 0);
    std::vector<float> mp(n, 0.f);
    const double theta = 1.05 - w.moss * 0.75;
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (f.rid[i] == 255) continue;
        double u, v; UV(x, y, u, v);
        double aff = 0;
        if (f.gap[i] >= 0.9f) aff = 1.0;
        else if (f.gap[i] > 0.5f) aff = 0.5;   // grietas: menos que las juntas
        else aff = 0.55 * clamp01(1.0 - f.edge[i] / ned);
        if (wall_rows > 0) {
          const double db = (f.h - 1 - y + 0.5) * dpx;          // distancia al pie del muro (tiles)
          aff += 0.65 * clamp01(1.0 - std::max(0.0, db - 0.25) / 0.6);
        }
        aff += 0.20 * clamp01((0.42 - f.tone[i]) / 0.42);       // zonas sombreadas
        const double p = 0.65 * N.fbm(u, v, 3, 3, 3, 961) + 0.35 * N.fbm(u, v, 8, 8, 2, 967);
        const double s = aff * 0.85 + 0.15 * w.moss * w.moss + (p - 0.5) * 0.95 + (N.rnd(RX(x), RY(y), 9, 4) - 0.5) * 0.12;
        if (s > theta && (aff > 0.12 || w.moss > 0.7)) { mm[i] = 1; mp[i] = (float)p; }
      }
    // limpieza de píxeles sueltos de musgo en la cara de la piedra (no en juntas) y relieve: borde superior claro, inferior oscuro
    auto is_m = [&](int x, int y) { return mm[f.wrap(x, y)] != 0; };
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (!mm[i]) continue;
        const bool lone = !is_m(x - 1, y) && !is_m(x + 1, y) && !is_m(x, y - 1) && !is_m(x, y + 1);
        if (lone && f.gap[i] <= 0.5f && px >= 16) { mm[i] = 2; }
      }
    std::vector<float> nt = f.tone;
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (mm[i] == 2) { mm[i] = 0; continue; }
        if (!mm[i]) continue;
        const bool up = is_m(x, y - 1), dn = is_m(x, y + 1);
        double t = 0.26 + 0.38 * mp[i] + 0.20 * (N.fbm((x + ox + 0.5) / px, (y + oy + 0.5) / px, 11, 11, 2, 977) - 0.5);
        if (!up) t += 0.14;
        else if (!dn) t -= 0.12;
        if (f.gap[i] > 0.5f) t = 0.10 + 0.30 * N.rnd(RX(x), RY(y), 9, 4) + (up ? 0 : 0.1);
        f.rid[i] = (uint8_t)moss_r;
        nt[i] = (float)clamp01(t);
        f.gap[i] = 0;
      }
    f.tone.swap(nt);
  }
  // daño: trozos que faltan (de la pieza entera o manchas) con borde astillado
  if (w.damage > 0) {
    std::vector<uint8_t> hole(n, 0);
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (f.rid[i] == 255) continue;
        double u, v; UV(x, y, u, v);
        const bool chunk = N.fbm(u, v, 3, 3, 3, 1021) > 1.0 - w.damage * 0.55;
        const bool piece = f.pid[i] != 0 && hrand(thash(f.pid[i], 4242u, N.seed)) < w.damage * 0.22;
        if (chunk || piece) hole[i] = 1;
      }
    std::vector<float> nt = f.tone;
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        if (hole[i]) {
          f.rid[i] = (uint8_t)hole_r;
          nt[i] = (float)(0.1 + 0.25 * N.rnd(RX(x), RY(y), 11, 6));
          f.gap[i] = 1;
        } else if (f.rid[i] != 255) {
          const bool nb = hole[f.wrap(x - 1, y)] || hole[f.wrap(x + 1, y)] || hole[f.wrap(x, y - 1)] || hole[f.wrap(x, y + 1)];
          if (nb) nt[i] = (float)clamp01(f.tone[i] + 0.3);
        }
      }
    f.tone.swap(nt);
  }
}

// ---------------------------------------------------------------- resolución a color
Image resolve_field(const Field& f, const RampSet& rs, int ox, int oy, double dither) {
  static const int bayer[4][4] = {{0, 8, 2, 10}, {12, 4, 14, 6}, {3, 11, 1, 9}, {15, 7, 13, 5}};
  Image im;
  im.w = f.w; im.h = f.h;
  im.rgba.assign((size_t)f.w * (size_t)f.h * 4, 0);
  for (int y = 0; y < f.h; y++)
    for (int x = 0; x < f.w; x++) {
      const size_t i = f.at(x, y);
      if (f.rid[i] == 255 || f.alpha[i] == 0) continue;
      const auto& r = rs.ramps[f.rid[i]];
      const int nr = (int)r.size();
      double t = f.tone[i];
      if (dither > 0) t += ((bayer[pmod(y + oy, 4)][pmod(x + ox, 4)] + 0.5) / 16.0 - 0.5) * dither / nr;
      int idx = (int)std::floor(t * nr);
      idx = std::max(0, std::min(nr - 1, idx));
      uint8_t* p = &im.rgba[i * 4];
      p[0] = (uint8_t)r[(size_t)idx].v[0]; p[1] = (uint8_t)r[(size_t)idx].v[1]; p[2] = (uint8_t)r[(size_t)idx].v[2];
      p[3] = f.alpha[i];
    }
  return im;
}

}  // namespace pm
