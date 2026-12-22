// © 2026 Byleem Codex.
// Muros en vista 3/4: tapa clara (blob de 47 sobre la huella) con cornisa, frente de piedra de 1-3 tiles con zócalo y sombra,
// extremos (abierto / pegado a otro muro) y ornamentos (ventanas, puertas, columnas, antorchero, estandarte).
// También etapas de rotura (grietas 0..3), escombros y tira de "shatter" para tiles rompibles.
#include <algorithm>
#include <cmath>
#include <cstring>
#include "tiles_int.hpp"

namespace pm {

namespace {
const char* kFeatureNames[] = {"window_square", "window_arched", "window_barred", "window_stained", "window_broken", "door_wood",
                               "door_iron", "arch_open", "gate", "door_wood_broken", "pillar", "torch", "torch_lit", "banner"};

inline double frac1(double x) { return x - std::floor(x); }

struct Painter {
  Field& f;
  RampSet& rs;
  const Field* base;   // para restaurar píxeles (daños)
  int px, H;
  int outline_r;
  double outline_t = 0.0;
  Painter(Field& F, RampSet& R, const Field* B, int PX, int HH, int orid) : f(F), rs(R), base(B), px(PX), H(HH), outline_r(orid) {}

  template <class In, class Fill>
  void shape(In in, Fill fill, bool outline = true) {
    const double d = 1.0 / px;
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const double u = (x + 0.5) / px, v = (y + 0.5) / px;
        if (!in(u, v)) continue;
        const size_t i = f.at(x, y);
        const bool edge = outline && (!in(u - d, v) || !in(u + d, v) || !in(u, v - d) || !in(u, v + d));
        if (edge) { f.rid[i] = (uint8_t)outline_r; f.tone[i] = (float)outline_t; }
        else { const std::pair<int, double> p = fill(u, v, x, y); f.rid[i] = (uint8_t)p.first; f.tone[i] = (float)clamp01(p.second); }
        f.alpha[i] = 255; f.gap[i] = 0;
      }
  }
};
inline bool in_rect(double u, double v, double u0, double v0, double u1, double v1) { return u >= u0 && u <= u1 && v >= v0 && v <= v1; }
inline bool in_arch(double u, double v, double cx, double hw, double vt) {
  if (v < vt) return false;
  if (v >= vt + hw) return std::fabs(u - cx) <= hw;
  return std::hypot(u - cx, v - (vt + hw)) <= hw;
}
inline uint32_t cellhash(int a, int b, uint32_t salt) { return thash((uint32_t)a + 1000u, (uint32_t)b + 1000u, salt); }

struct FeatureCtx {
  Painter* P;
  int H;
  int rf, rg, rd, rm, rc, rcl, rdark, rl, rfl, rgold;   // marco, vidrio, puerta, metal, piedra clara, tela, interior oscuro, piedra, llama, oro
  int stain[3];
};
}  // namespace

std::vector<std::string> wall_feature_names() {
  std::vector<std::string> v;
  for (const char* n : kFeatureNames) v.push_back(n);
  return v;
}
bool wall_feature_exists(const std::string& n) {
  for (const char* k : kFeatureNames) if (n == k) return true;
  return false;
}

namespace {

// ---- ventanas ----
void win_geom(int H, double& vc, double& hh) {
  if (H == 1) { vc = 0.36; hh = 0.21; }
  else if (H == 2) { vc = 0.5; hh = 0.30; }
  else { vc = 1.5; hh = 0.34; }
}

void window_square(FeatureCtx& c, bool broken) {
  Painter& P = *c.P;
  double vc, hh;
  win_geom(P.H, vc, hh);
  const double fw = std::max(0.085, 1.4 / P.px), mw = std::max(0.04, 0.8 / P.px);
  auto outer = [&](double u, double v) { return in_rect(u, v, 0.2, vc - hh, 0.8, vc + hh); };
  auto inner = [&](double u, double v) { return in_rect(u, v, 0.2 + fw, vc - hh + fw, 0.8 - fw, vc + hh - fw); };
  P.shape([&](double u, double v) { return in_rect(u, v, 0.14, vc + hh - 0.01, 0.86, vc + hh + 0.075); },
          [&](double, double, int, int) { return std::make_pair(c.rc, 0.78); });
  P.shape(outer, [&](double u, double v, int x, int y) -> std::pair<int, double> {
    if (inner(u, v)) {
      if (std::fabs(u - 0.5) < mw || std::fabs(v - vc) < mw) return {c.rf, 0.45};
      if (broken) {
        const uint32_t h = cellhash((int)std::floor((u - 0.2) * 5), (int)std::floor((v - (vc - hh)) * 5), 77u);
        if (hrand(h) < 0.55) return {c.rdark, 0.12 + 0.2 * hrand(h >> 3)};
      }
      const double dg = (u + v) * 3.0;
      const bool streak = std::fabs(frac1(dg) - 0.5) < 0.09 && u + v > 0.3;
      return {c.rg, streak ? 0.95 : 0.50 + 0.28 * (1.0 - (v - (vc - hh)) / (2 * hh)) * (u < 0.5 ? 1 : 0.7)};
    }
    if (broken && hrand(cellhash(x, y, 91u)) < 0.16) {
      return {P.base ? P.base->rid[P.f.at(x, y)] : c.rf, P.base ? P.base->tone[P.f.at(x, y)] : 0.5};
    }
    const double t = (u - 0.2 < fw || v - (vc - hh) < fw) ? 0.75 : ((0.8 - u < fw || (vc + hh) - v < fw) ? 0.30 : 0.5);
    return {c.rf, t};
  });
}

void window_arched(FeatureCtx& c, int kind) {   // 0 normal, 1 con barrotes, 2 vitral
  Painter& P = *c.P;
  double vc, hh;
  win_geom(P.H, vc, hh);
  const double hw = 0.27, fw = std::max(0.08, 1.4 / P.px);
  const double vt = vc - hh;
  auto outer = [&](double u, double v) { return in_arch(u, v, 0.5, hw, vt) && v <= vc + hh; };
  auto inner = [&](double u, double v) { return in_arch(u, v, 0.5, hw - fw, vt + fw) && v <= vc + hh - fw; };
  P.shape([&](double u, double v) { return in_rect(u, v, 0.18, vc + hh - 0.01, 0.82, vc + hh + 0.075); },
          [&](double, double, int, int) { return std::make_pair(c.rc, 0.78); });
  P.shape(outer, [&](double u, double v, int, int) -> std::pair<int, double> {
    if (inner(u, v)) {
      if (kind == 1) {
        const double s = frac1((u - (0.5 - hw)) / ((2 * hw) / 4.0));
        if (s < 0.22 || std::fabs(v - (vc + 0.04)) < 0.03) return {c.rm, 0.55};
        return {c.rdark, 0.10 + 0.2 * (v - vt) / (2 * hh)};
      }
      if (kind == 2) {
        const int ci = (int)std::floor((u - (0.5 - hw)) / (2 * hw) * 3), cj = (int)std::floor((v - vt) / (2 * hh) * 4);
        const double lu = frac1((u - (0.5 - hw)) / (2 * hw) * 3), lv = frac1((v - vt) / (2 * hh) * 4);
        if (lu < 0.14 || lv < 0.1) return {c.rm, 0.2};
        const uint32_t h = cellhash(ci, cj, 5u);
        const int pick = (int)(hrand(h) * 4);
        const int rr = pick == 3 ? c.rg : c.stain[pick];
        return {rr, 0.55 + 0.35 * hrand(h >> 5)};
      }
      if (std::fabs(u - 0.5) < std::max(0.035, 0.7 / P.px)) return {c.rf, 0.45};
      return {c.rg, 0.5 + 0.28 * (1.0 - (v - vt) / (2 * hh)) + ((u + v) * 3.0 - std::floor((u + v) * 3.0) < 0.12 ? 0.3 : 0.0)};
    }
    // marco de piedra clara (arco)
    const double t = (u < 0.5) ? 0.8 : 0.5;
    return {kind == 0 ? c.rf : c.rc, kind == 0 ? t * 0.8 : t};
  });
}

// ---- puertas y arcos ----
void door_geom(int H, double& hw, double& vt) {
  hw = 0.40;
  const double dh = H == 1 ? 0.92 : (H == 2 ? 1.58 : 1.9);
  vt = H - dh;
}

void door_generic(FeatureCtx& c, int kind) {   // 0 madera, 1 hierro, 2 arco abierto, 3 reja, 4 madera rota
  Painter& P = *c.P;
  double hw, vt;
  door_geom(P.H, hw, vt);
  const double ring = std::max(0.075, 1.3 / P.px);
  const double hwi = hw - ring;
  const double vbot = (double)P.H;
  auto outer = [&](double u, double v) { return in_arch(u, v, 0.5, hw, vt) && v <= vbot; };
  auto inner = [&](double u, double v) { return in_arch(u, v, 0.5, hwi, vt + ring) && v <= vbot; };
  const double arc_c = vt + hw;
  P.shape(outer, [&](double u, double v, int x, int y) -> std::pair<int, double> {
    if (!inner(u, v)) {
      // dovelas del arco
      double t;
      if (v < arc_c) { const double a = std::atan2(arc_c - v, u - 0.5); t = (int)std::floor(a / (3.14159265 / 7)) % 2 ? 0.55 : 0.78; }
      else t = ((int)std::floor((v - arc_c) / 0.2) % 2) ? 0.55 : 0.78;
      (void)x; (void)y;
      return {c.rc, t};
    }
    const double lu = (u - (0.5 - hwi)) / (2 * hwi);   // 0..1 a lo ancho del hueco
    const double lv = v - (vt + ring);
    if (kind == 0 || kind == 4) {
      const int plank = std::min(3, (int)std::floor(lu * 4));
      const double pl = frac1(lu * 4);
      if (kind == 4) {
        const uint32_t h = cellhash(plank, 0, 33u);
        const double cut = vt + ring + hrand(h) * 0.9;
        if (v < cut && hrand(h >> 4) < 0.6) return {c.rdark, 0.08 + 0.15 * hrand(h >> 9)};
      }
      if (pl < 0.08) return {c.rd, 0.05};
      double t = 0.45 + 0.10 * (plank & 1) + (pl < 0.3 ? 0.15 : 0.0) + (hrand(cellhash(plank, (int)(lv * 8), 4u)) - 0.5) * 0.1;
      const double bandy = (vbot - v);
      if ((std::fabs(bandy - 0.38) < 0.045 || std::fabs(bandy - 0.98) < 0.045) && !(kind == 4 && hrand(cellhash(plank, 9, 3u)) < 0.4)) return {c.rm, 0.50};
      if (std::fabs(lu - 0.8) < 0.045 && std::fabs(bandy - 0.66) < 0.07) return {c.rm, 0.85};   // aldaba
      return {c.rd, t};
    }
    if (kind == 1) {
      const int pj = (int)std::floor(lu * 2), pk = (int)std::floor((vbot - v) / 0.55);
      const double lx = frac1(lu * 2), ly = frac1((vbot - v) / 0.55);
      if (lx < 0.07 || ly < 0.07) return {c.rm, 0.12};
      if (((lx > 0.18 && lx < 0.3) || (lx > 0.7 && lx < 0.82)) && ((ly > 0.15 && ly < 0.27) || (ly > 0.73 && ly < 0.85))) return {c.rm, 0.92};   // remaches
      return {c.rm, 0.45 + 0.1 * ((pj + pk) & 1) + (lx < 0.4 ? 0.1 : 0.0)};
    }
    if (kind == 2) {
      return {c.rdark, 0.08 + 0.18 * (1.0 - clamp01((vbot - v) / 1.2))};
    }
    // reja
    const double s = frac1(lu * 6);
    if (s < 0.30) return {c.rm, 0.35 + 0.35 * (s < 0.15 ? 1 : 0)};
    for (double hb : {0.35, 0.95, 1.45})
      if (std::fabs((vbot - v) - hb) < 0.04) return {c.rm, 0.6};
    return {c.rdark, 0.10 + 0.1 * (1.0 - clamp01((vbot - v) / 1.2))};
  });
  if (kind == 2) {   // el suelo se ve a través del arco (parte baja transparente)
    for (int y = 0; y < P.f.h; y++)
      for (int x = 0; x < P.f.w; x++) {
        const double u = (x + 0.5) / P.px, v = (y + 0.5) / P.px;
        if (inner(u, v) && v > vbot - 0.34 && v < vbot - 1.0 / P.px) { const size_t i = P.f.at(x, y); P.f.alpha[i] = 0; P.f.rid[i] = 255; }
      }
  }
}

void pillar(FeatureCtx& c, Field& f) {
  Painter& P = *c.P;
  for (size_t i = 0; i < f.rid.size(); i++) { f.rid[i] = 255; f.alpha[i] = 0; f.gap[i] = 0; }
  const double H = P.H, sw = 0.27;
  P.shape([&](double u, double v) { return in_rect(u, v, 0.5 - sw, 0.20, 0.5 + sw, H - 0.12); },
          [&](double u, double, int, int) {
            const double k = (u - (0.5 - sw)) / (2 * sw);
            return std::make_pair(c.rl, 0.25 + 0.65 * (1.0 - std::fabs(k - 0.3) * 1.4));
          });
  P.shape([&](double u, double v) { return in_rect(u, v, 0.5 - sw - 0.1, 0.02, 0.5 + sw + 0.1, 0.22); },
          [&](double u, double v, int, int) { return std::make_pair(c.rc, v < 0.08 ? 0.95 : (u < 0.5 ? 0.8 : 0.6)); });
  P.shape([&](double u, double v) { return in_rect(u, v, 0.5 - sw - 0.08, H - 0.16, 0.5 + sw + 0.08, H - 0.01); },
          [&](double u, double v, int, int) { return std::make_pair(c.rc, v < H - 0.12 ? 0.9 : (u < 0.5 ? 0.7 : 0.5)); });
}

void torch(FeatureCtx& c, bool lit) {
  Painter& P = *c.P;
  const double r0 = P.H == 1 ? 0.2 : 0.48;
  P.shape([&](double u, double v) { return in_rect(u, v, 0.42, r0 - 0.04, 0.58, r0 + 0.14); },
          [&](double, double v, int, int) { return std::make_pair(c.rm, v < r0 + 0.02 ? 0.8 : 0.45); });
  P.shape([&](double u, double v) { return in_rect(u, v, 0.45, r0 - 0.12, 0.55, r0 - 0.03); },
          [&](double u, double, int, int) { return std::make_pair(c.rd, u < 0.5 ? 0.6 : 0.35); }, true);
  P.shape([&](double u, double v) { return std::fabs(u - 0.5) <= 0.045 && v >= r0 - 0.25 && v <= r0 - 0.11; },
          [&](double, double, int, int) { return std::make_pair(c.rd, 0.2); });
  if (lit) {
    P.shape([&](double u, double v) { return std::hypot((u - 0.5) / 0.10, (v - (r0 - 0.34)) / 0.15) <= 1.0; },
            [&](double u, double v, int, int) {
              const double k = clamp01(((r0 - 0.20) - v) / 0.30 * 1.0);
              return std::make_pair(c.rfl, 0.35 + 0.6 * (1 - k) + (std::fabs(u - 0.5) < 0.03 ? 0.15 : 0.0));
            }, false);
  }
}

void banner(FeatureCtx& c) {
  Painter& P = *c.P;
  const double vend = std::min((double)P.H - 0.16, 1.55);
  P.shape([&](double u, double v) { return in_rect(u, v, 0.12, 0.14, 0.88, 0.2); },
          [&](double, double v, int, int) { return std::make_pair(c.rgold, v < 0.17 ? 0.9 : 0.6); }, true);
  P.shape([&](double u, double v) {
    if (v < 0.2 || u < 0.28 || u > 0.72) return false;
    const double notch = 0.16 * (1.0 - std::fabs(u - 0.5) / 0.22);
    return v <= vend - 0.16 + notch * 1.0 + 0.0 && v <= vend;
  }, [&](double u, double v, int, int) {
    const double fold = frac1((u - 0.28) / 0.44 * 3.0);
    double t = 0.55 + (fold < 0.34 ? 0.12 : (fold > 0.7 ? -0.14 : 0.0));
    const double d = std::fabs(u - 0.5) + std::fabs(v - (0.2 + (vend - 0.2) * 0.45)) * 1.1;
    if (d < 0.17 && d > 0.09) return std::make_pair(c.rgold, 0.8);
    if (v < 0.3) return std::make_pair(c.rgold, 0.7);
    return std::make_pair(c.rcl, t);
  });
}

}  // namespace

// ---------------------------------------------------------------- construcción de un muro
namespace {
int ramp_of(const Json& v, const std::string& dflt, RampSet& rs, EnvHolder& H, const std::string& where) {
  std::string n = dflt;
  if (v.is_string()) {
    n = v.str();
    if (!n.empty() && n[0] == '$') {
      const Value* val = H.env.find(n.substr(1));
      if (!val || !val->s) throw Error(E_ASSET, where + ": parámetro de rampa desconocido '" + n + "'");
      n = *val->s;
    }
  }
  try { return rs.add(n); } catch (const Error& e) { throw Error(e.code, where + ": " + e.what()); }
}
}  // namespace

WallPieces build_wall(const TileCatalog& cat, const std::string& recipe_id, const Json& overrides, uint64_t seed, int px, int height) {
  if (px != 16 && px != 32 && px != 64) throw Error(E_ARG, "el tamaño de tile debe ser 16, 32 o 64");
  if (height < 1 || height > 3) throw Error(E_ARG, "la altura del frente debe estar entre 1 y 3 tiles");
  const TileStyleScope style(cat.pixel);
  const TileRecipe& R = cat.recipe(recipe_id);
  if (R.kind != "wall") throw Error(E_ASSET, recipe_id + ": no es una receta de muro (falta el objeto 'wall')");
  const std::string where = R.source + ":" + recipe_id;
  const Json values = cat.normalize(recipe_id, overrides);
  const Json& W = R.body.get("wall");
  static const char* wkeys[] = {"height", "cap", "outline", "cornice", "trim", "frame", "glass", "door", "metal", "cloth", "stone", "pillar"};
  for (const auto& m : W.members()) {
    bool ok = false;
    for (const char* k : wkeys) ok = ok || m.first == k;
    if (!ok) throw Error(E_ASSET, where + ".wall." + m.first + ": clave desconocida (válidas: height, cap, outline, cornice, trim, frame, glass, door, metal, cloth, stone, pillar)");
  }
  EnvHolder H(seed, recipe_id);
  tile_build_env(R, values, seed, px, H);
  const uint32_t ns = tile_noise_seed(recipe_id, seed);
  const TileWeather wx = weather_from(values);
  const Json* wr = R.body.find("weather_ramps");
  WallPieces out;
  out.px = px;
  out.height = height;

  RampSet rs;
  // ---- frente
  Field base = make_field(R.body.get("gen"), H.env, H.cache, H.rng, rs, px, 1, height, ns, 0, 0, 1, 0, 0, wx, wr ? *wr : Json(), where + ".gen", height);
  const int r_out = ramp_of(W.has("outline") ? W.get("outline") : Json(), "mortar", rs, H, where + ".wall.outline");
  const Json trimj = W.has("trim") ? W.get("trim") : Json::object();
  const bool trim_on = !(trimj.is_bool() && !trimj.as_bool());
  const int r_trim = ramp_of(trim_on && trimj.is_object() && trimj.has("ramp") ? trimj.get("ramp") : Json(), "cream", rs, H, where + ".wall.trim.ramp");
  const double trim_h = trim_on && trimj.is_object() ? trimj.get_num("height", 0.30) : 0.30;
  const int trim_blocks = trim_on && trimj.is_object() ? (int)trimj.get_num("blocks", 3) : 3;
  const double th = std::max(trim_h, 3.0 / px);
  // sombra bajo la cornisa
  for (int y = 0; y < base.h; y++)
    for (int x = 0; x < base.w; x++) {
      const size_t i = base.at(x, y);
      const double v = (y + 0.5) / px;
      if (y == 0) { base.rid[i] = (uint8_t)r_out; base.tone[i] = 0.1f; continue; }
      if (v < 0.17) base.tone[i] = (float)clamp01(base.tone[i] - 0.30 * (1.0 - v / 0.17));
    }
  // zócalo
  if (trim_on) {
    for (int y = 0; y < base.h; y++)
      for (int x = 0; x < base.w; x++) {
        const size_t i = base.at(x, y);
        const double v = (y + 0.5) / px, u = (x + 0.5) / px;
        const double vb = height - v;   // distancia al pie
        if (vb > th + 1.2 / px) continue;
        if (vb > th) { base.rid[i] = (uint8_t)r_out; base.tone[i] = 0.1f; continue; }
        if (y == base.h - 1) { base.rid[i] = (uint8_t)r_out; base.tone[i] = 0.0f; continue; }
        const double bj = frac1(u * trim_blocks);
        const bool gapc = bj < 1.0 / (px * 1.0) * trim_blocks * 0.9;
        if (gapc) { base.rid[i] = (uint8_t)r_out; base.tone[i] = 0.2f; base.gap[i] = 1; continue; }
        base.rid[i] = (uint8_t)r_trim;
        base.tone[i] = (float)(vb > th - 1.4 / px ? 0.95 : (vb < 2.2 / px ? 0.42 : 0.72) + 0.06 * (hrand(cellhash((int)std::floor(u * trim_blocks), 3, ns)) - 0.5));
        base.gap[i] = 0;
      }
  }
  // variantes de extremos: 0 continúa, 1 abierto (suelo), 2 pegado a otro muro
  auto with_ends = [&](int L, int Rr) {
    Field f = base;
    const int post = std::max(2, (int)std::lround(0.15 * px));
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const size_t i = f.at(x, y);
        for (int side = 0; side < 2; side++) {
          const int kind = side == 0 ? L : Rr;
          const int d = side == 0 ? x : f.w - 1 - x;
          if (kind == 1) {
            if (d == 0) { f.rid[i] = (uint8_t)r_out; f.tone[i] = 0.0f; f.alpha[i] = 255; }
            else if (d <= post) { f.rid[i] = (uint8_t)r_trim; f.tone[i] = (float)(d == 1 ? 0.92 : (side == 0 ? 0.7 : 0.55)); }
          } else if (kind == 2 && d < 3 && f.rid[i] != 255) {
            f.tone[i] = (float)clamp01(f.tone[i] - (d == 0 ? 0.40 : (d == 1 ? 0.26 : 0.12)));
          }
        }
      }
    return f;
  };
  RampSet& frs = rs;
  const double dither = R.body.has("dither") && !tile_style_pixel() ? R.body.get_num("dither", 0) : 0;
  auto slice = [&](const Field& f, int ox_unused, std::vector<Image>& rows) {
    (void)ox_unused;
    Image full = resolve_field(f, frs, 0, 0, dither);
    for (int k = 0; k < height; k++) {
      Image t;
      t.w = t.h = px;
      t.rgba = std::vector<uint8_t>((size_t)px * (size_t)px * 4, 0);
      for (int y = 0; y < px; y++)
        std::memcpy(&t.rgba[(size_t)y * (size_t)px * 4], &full.rgba[((size_t)(k * px + y) * (size_t)px) * 4], (size_t)px * 4);
      rows.push_back(std::move(t));
    }
  };
  // Los colores de características se añaden antes de resolver (los índices de rampa deben existir)
  FeatureCtx fc;
  fc.rf = ramp_of(W.has("frame") ? W.get("frame") : Json(), "wood", rs, H, where + ".wall.frame");
  fc.rg = ramp_of(W.has("glass") ? W.get("glass") : Json(), "glass", rs, H, where + ".wall.glass");
  fc.rd = ramp_of(W.has("door") ? W.get("door") : Json(), "wood_light", rs, H, where + ".wall.door");
  fc.rm = ramp_of(W.has("metal") ? W.get("metal") : Json(), "iron", rs, H, where + ".wall.metal");
  fc.rc = r_trim;
  fc.stain[0] = rs.add("cloth_red"); fc.stain[1] = rs.add("cloth_blue"); fc.stain[2] = rs.add("cloth_ochre");
  fc.rcl = ramp_of(W.has("cloth") ? W.get("cloth") : Json(), "cloth_red", rs, H, where + ".wall.cloth");
  fc.rdark = rs.add("wall_dark");
  fc.rl = ramp_of(W.has("stone") ? W.get("stone") : Json(), "wall_stone", rs, H, where + ".wall.stone");
  fc.rfl = rs.add("lava");
  fc.H = height;
  fc.rgold = rs.add("gold");

  for (int L = 0; L < 3; L++)
    for (int Rr = 0; Rr < 3; Rr++) {
      Field f = with_ends(L, Rr);
      std::vector<Image> rows;
      slice(f, 0, rows);
      for (int k = 0; k < height; k++) out.face["r" + std::to_string(k) + "_L" + std::to_string(L) + "R" + std::to_string(Rr)] = rows[(size_t)k];
    }
  // ornamentos
  Field plain = base;
  auto feature = [&](const char* name, const char* label, auto fn, bool from_transparent = false) {
    Field f = plain;
    Painter P(f, rs, &plain, px, height, r_out);
    FeatureCtx c = fc;
    c.P = &P;
    if (from_transparent) {
      for (size_t i = 0; i < f.rid.size(); i++) { f.rid[i] = 255; f.alpha[i] = 0; }
    }
    fn(c, P, f);
    std::vector<Image> rows;
    slice(f, 0, rows);
    out.features[name] = rows;
    out.feature_label[name] = label;
  };
  feature("window_square", "Ventana cuadrada", [&](FeatureCtx& c, Painter&, Field&) { window_square(c, false); });
  feature("window_arched", "Ventana en arco", [&](FeatureCtx& c, Painter&, Field&) { window_arched(c, 0); });
  feature("window_barred", "Ventana con barrotes", [&](FeatureCtx& c, Painter&, Field&) { window_arched(c, 1); });
  feature("window_stained", "Vitral", [&](FeatureCtx& c, Painter&, Field&) { window_arched(c, 2); });
  feature("window_broken", "Ventana rota", [&](FeatureCtx& c, Painter&, Field&) { window_square(c, true); });
  feature("door_wood", "Puerta de madera", [&](FeatureCtx& c, Painter&, Field&) { door_generic(c, 0); });
  feature("door_iron", "Puerta de hierro", [&](FeatureCtx& c, Painter&, Field&) { door_generic(c, 1); });
  feature("arch_open", "Arco abierto", [&](FeatureCtx& c, Painter&, Field&) { door_generic(c, 2); });
  feature("gate", "Reja", [&](FeatureCtx& c, Painter&, Field&) { door_generic(c, 3); });
  feature("door_wood_broken", "Puerta rota", [&](FeatureCtx& c, Painter&, Field&) { door_generic(c, 4); });
  feature("pillar", "Columna", [&](FeatureCtx& c, Painter&, Field& f) { pillar(c, f); }, true);
  feature("torch", "Antorchero", [&](FeatureCtx& c, Painter&, Field&) { torch(c, false); });
  feature("torch_lit", "Antorcha encendida", [&](FeatureCtx& c, Painter&, Field&) { torch(c, true); });
  feature("banner", "Estandarte", [&](FeatureCtx& c, Painter&, Field&) { banner(c); });

  // ---- sombra sobre el suelo
  {
    const int rsh = rs.add("shadow");
    Field f;
    f.init(px, px);
    for (int y = 0; y < px; y++)
      for (int x = 0; x < px; x++) {
        const size_t i = f.at(x, y);
        const double v = (y + 0.5) / px;
        f.rid[i] = (uint8_t)rsh;
        f.alpha[i] = (uint8_t)(v < 0.14 ? 110 : (v < 0.28 ? ((x + y) & 1 ? 70 : 0) : 0));
      }
    out.shadow = resolve_field(f, rs, 0, 0, 0);
  }

  // ---- tapa (blob de 47 con alfa)
  {
    RampSet crs;
    const Json* cj = W.find("cap");
    Json capgen = Json::object();
    if (cj && cj->is_object()) capgen = *cj;
    else {
      capgen.set("type", "flat");
      capgen.set("ramp", "cream");
      capgen.set("tone", 0.62);
      capgen.set("speckle", 0.10);
    }
    Field cf = make_field(capgen, H.env, H.cache, H.rng, crs, px, 1, 1, ns + 7u, 0, 0, 1, 0, 0, wx, wr ? *wr : Json(), where + ".wall.cap");
    const Image cap_img = resolve_field(cf, crs, 0, 0, 0);
    AutoSpec sp;
    sp.mode = "blob47";
    sp.inset = 1.0 / px;
    sp.noise = 0.0;
    sp.round = 2.2 / px;
    sp.b_transparent = true;
    const std::string outline_name = rs.names[(size_t)r_out];
    AutoTrim t1;
    t1.side = "b"; t1.ramp = outline_name; t1.width = 1.0 / px; t1.tone = 0.0;
    sp.trims.push_back(t1);
    AutoTrim t2;   // brillo de borde en N, E y W
    t2.side = "a"; t2.dirs = "NEW"; t2.ramp = "cream"; t2.width = 1.0 / px; t2.tone = 0.98;
    sp.trims.push_back(t2);
    const Json cornj = W.has("cornice") ? W.get("cornice") : Json::object();
    const bool corn_on = !(cornj.is_bool() && !cornj.as_bool());
    if (corn_on) {
      const std::string cr = cornj.is_object() ? cornj.get_str("ramp", "wood") : "wood";
      const double ch = std::max(cornj.is_object() ? cornj.get_num("height", 0.27) : 0.27, 3.0 / px);
      AutoTrim c1;
      c1.side = "a"; c1.dirs = "=S"; c1.ramp = cr; c1.width = ch; c1.tone = 0.5;
      sp.trims.push_back(c1);
      AutoTrim c2;
      c2.side = "a"; c2.dirs = "=S"; c2.ramp = cr; c2.width = 1.0 / px; c2.offset = ch - 1.0 / px; c2.tone = 0.9;
      sp.trims.push_back(c2);
      AutoTrim c3;
      c3.side = "a"; c3.dirs = "=S"; c3.ramp = cr; c3.width = 1.0 / px; c3.tone = 0.1;
      sp.trims.push_back(c3);
    }
    out.caps = build_autoset(sp, {cap_img}, {}, px, seed, 6);
    std::set<Rgb> pal(out.caps.palette.begin(), out.caps.palette.end());
    for (const Rgb& c : crs.palette()) pal.insert(c);
    out.caps.palette.assign(pal.begin(), pal.end());
  }
  std::set<Rgb> pal;
  for (const Rgb& c : rs.palette()) pal.insert(c);
  for (const Rgb& c : out.caps.palette) pal.insert(c);
  out.palette.assign(pal.begin(), pal.end());
  for (int k = 0; k < height; k++) out.row_kinds.push_back(height == 1 ? "only" : (k == 0 ? "top" : (k == height - 1 ? "bottom" : "mid")));
  return out;
}

// ---------------------------------------------------------------- hoja de piezas de muro
Image wall_sheet(const WallPieces& w) {
  const int px = w.px;
  std::vector<Image> tiles;
  // tapas
  std::vector<Image> caps;
  for (const AutoCell& c : w.caps.cells) caps.push_back(c.frames[0]);
  Image sheet_caps = tile_sheet(caps, 8, 3, 2);
  // frentes: filas = (altura), columnas = 9 combinaciones
  std::vector<Image> faces;
  for (int k = 0; k < w.height; k++)
    for (int L = 0; L < 3; L++)
      for (int R = 0; R < 3; R++) faces.push_back(w.face.at("r" + std::to_string(k) + "_L" + std::to_string(L) + "R" + std::to_string(R)));
  // reorganiza para que cada combinación sea una columna con sus filas apiladas
  std::vector<Image> stacks;
  for (int comb = 0; comb < 9; comb++) {
    Image st;
    st.w = px; st.h = px * w.height;
    st.rgba = std::vector<uint8_t>((size_t)st.w * (size_t)st.h * 4, 0);
    for (int k = 0; k < w.height; k++) blit_over(st, faces[(size_t)(k * 9 + comb)], 0, k * px);
    stacks.push_back(st);
  }
  for (const auto& kv : w.features) {
    Image st;
    st.w = px; st.h = px * w.height;
    st.rgba = std::vector<uint8_t>((size_t)st.w * (size_t)st.h * 4, 0);
    for (int k = 0; k < w.height; k++) blit_over(st, kv.second[(size_t)k], 0, k * px);
    stacks.push_back(st);
  }
  stacks.push_back(w.shadow);
  Image sheet_faces = tile_sheet(stacks, 9, 3, 2);
  Image all = checker_bg(std::max(sheet_caps.w, sheet_faces.w), sheet_caps.h + sheet_faces.h, 6);
  blit_over(all, sheet_caps, 0, 0);
  blit_over(all, sheet_faces, 0, sheet_caps.h);
  return all;
}


// ---------------------------------------------------------------- tiles rompibles
std::vector<Image> shatter_strip(const Image& tile, int frames, uint32_t seed) {
  const int px = tile.w;
  Noise N;
  N.seed = seed ^ 0x5A5Au;
  const int cells = 3;
  std::vector<Image> out;
  for (int f = 0; f < frames; f++) {
    const double u = frames <= 1 ? 0.0 : (double)f / (frames - 1);
    Image im;
    im.w = im.h = px;
    im.rgba = std::vector<uint8_t>((size_t)px * (size_t)px * 4, 0);
    for (int y = 0; y < px; y++)
      for (int x = 0; x < px; x++) {
        const uint8_t* s = &tile.rgba[((size_t)y * (size_t)px + (size_t)x) * 4];
        if (s[3] == 0) continue;
        const double pu = (x + 0.5) / px, pv = (y + 0.5) / px;
        const Noise::Cell c = N.worley(pu + (N.value(pu, pv, 5, 5, 3) - 0.5) * 0.08, pv, cells, cells, 0.9, 9);
        // centro del trozo y dirección de salida
        const double cx = pu + c.dx, cy = pv + c.dy;
        double dx = cx - 0.5, dy = cy - 0.5;
        const double dl = std::max(0.2, std::hypot(dx, dy));
        dx /= dl; dy /= dl;
        const double sp = 0.18 + 0.22 * hrand(c.id), spin = (hrand(c.id >> 7) - 0.5) * 2.0;
        const double shrink = 1.0 - 0.55 * u;
        // posición destino: encoge hacia el centro del trozo, se desplaza, cae y gira un poco
        double rx = pu - cx, ry = pv - cy;
        const double ang = spin * u * 1.2, ca = std::cos(ang), sa = std::sin(ang);
        const double rx2 = (rx * ca - ry * sa) * shrink, ry2 = (rx * sa + ry * ca) * shrink;
        const double nx = cx + rx2 + dx * sp * u * 1.2, ny = cy + ry2 + dy * sp * u * 0.6 + 0.55 * u * u * (0.6 + 0.4 * hrand(c.id >> 3));
        const int X = (int)std::floor(nx * px), Y = (int)std::floor(ny * px);
        if (X < 0 || Y < 0 || X >= px || Y >= px) continue;
        // desvanecimiento por tramado: el chip se pierde con la probabilidad de u^1.6
        if (N.rnd((uint32_t)x, (uint32_t)y, 5, 21) < std::pow(u, 1.6) * 0.98) continue;
        uint8_t* d = &im.rgba[((size_t)Y * (size_t)px + (size_t)X) * 4];
        std::memcpy(d, s, 4);
      }
    out.push_back(std::move(im));
  }
  return out;
}

Breakable TileCatalog::breakable(const std::string& id, const Json& overrides, const std::string& rubble_id, uint64_t seed, int px,
                                 int shatter_frames) const {
  Breakable b;
  static const double kC[4] = {0.0, 0.38, 0.72, 1.0}, kD[4] = {0.0, 0.0, 0.10, 0.28};
  std::set<Rgb> pal;
  for (int s = 0; s < 4; s++) {
    Json ov = overrides.is_object() ? overrides : Json::object();
    const double c0 = ov.has("cracks") ? ov.get_num("cracks", 0) : 0, d0 = ov.has("damage") ? ov.get_num("damage", 0) : 0;
    ov.set("cracks", std::max(c0, kC[s]));
    ov.set("damage", std::max(d0, kD[s]));
    TileOut o = render(id, ov, seed, px);
    b.stages.push_back(o.frames[0]);
    for (const Rgb& c : o.palette) pal.insert(c);
  }
  if (!rubble_id.empty()) {
    TileOut o = render(rubble_id, Json::object(), seed + 5, px);
    b.rubble = o.frames[0];
    for (const Rgb& c : o.palette) pal.insert(c);
  }
  b.shatter = shatter_strip(b.stages[0], shatter_frames, (uint32_t)seed);
  b.palette.assign(pal.begin(), pal.end());
  return b;
}

}  // namespace pm
