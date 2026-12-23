// © 2026 Byleem Codex.
// Generadores de texturas de tile. Todos son funciones periódicas del dominio (u,v) en tiles: mismas semillas,
// mismos píxeles en cualquier compilador; el detalle se diseña en unidades de mundo y se adapta a 16/32/64 px.
#include <algorithm>
#include <cmath>
#include "tiles_int.hpp"

namespace pm {

// ---------------------------------------------------------------- contexto
double GenCtx::num(const char* k, double d) {
  used.insert(k);
  const Json* j = g->find(k);
  if (!j) return d;
  if (j->is_bool()) return j->as_bool() ? 1.0 : 0.0;
  if (j->is_num()) return j->num();
  if (j->is_string()) {
    try {
      return cache->get(j->str()).eval_num(*env, rng);
    } catch (const Error& e) {
      throw Error(e.code, where + "." + k + ": " + e.what());
    }
  }
  throw Error(E_ASSET, where + "." + k + ": se esperaba número, booleano o expresión");
}
std::string GenCtx::str(const char* k, const std::string& d) {
  used.insert(k);
  const Json* j = g->find(k);
  if (!j) return d;
  if (!j->is_string()) throw Error(E_ASSET, where + "." + k + ": se esperaba texto");
  const std::string& s = j->str();
  if (!s.empty() && s[0] == '$') {
    const Value* v = env->find(s.substr(1));
    if (!v || !v->s) throw Error(E_ASSET, where + "." + k + ": parámetro de texto desconocido '" + s + "'");
    return *v->s;
  }
  return s;
}
int GenCtx::ramp(const char* k, const char* dflt) {
  used.insert(k);
  const Json* j = g->find(k);
  if (!j) return rs->add(dflt);
  if (j->is_array()) {
    std::vector<Rgb> cols;
    std::string name = "custom";
    for (const Json& e : j->items()) {
      if (!e.is_string()) throw Error(E_ASSET, where + "." + k + ": la lista de colores debe ser de \"#rrggbb\"");
      cols.push_back(hex_color(e.str()));
      name += e.str();
    }
    if (cols.empty()) throw Error(E_ASSET, where + "." + k + ": lista de colores vacía");
    return rs->add_colors(name, cols);
  }
  const std::string n = str(k, dflt);
  try {
    return rs->add(n);
  } catch (const Error& e) {
    throw Error(e.code, where + "." + k + ": " + e.what());
  }
}

namespace {

template <class F>
void each_px(GenCtx& c, Field& f, F fn) {
  for (int y = 0; y < f.h; y++)
    for (int x = 0; x < f.w; x++) {
      const double u = (c.wx(x) + 0.5) / c.px, v = (c.wy(y) + 0.5) / c.px;
      fn(x, y, u, v, f.at(x, y));
    }
}
inline double tri(double x) { x -= std::floor(x); return x < 0.5 ? x * 2 : 2 - x * 2; }
inline double frac(double x) { return x - std::floor(x); }
const double kTau = 6.283185307179586;

// Tonos en franjas de la rampa (colores planos): la textura se lee como píxel art limpio, no como ruido.
inline int nramp(GenCtx& c, int r) { return (int)c.rs->ramps[(size_t)r].size(); }
inline double snap(GenCtx& c, int r, double t) {
  const int n = nramp(c, r);
  const int i = std::max(0, std::min(n - 1, (int)std::floor(clamp01(t) * n)));
  return (i + 0.5) / n;
}
// Tono de piedra: base de la pieza (franja), manchas de +-1 franja con ruido de baja frecuencia y algún grano suelto.
double stone_tone(GenCtx& c, int r, double base, double u, double v, int x, int y, double amount, uint32_t salt) {
  const double step = 1.0 / nramp(c, r);
  double t = snap(c, r, base);
  const double nz = c.N.fbm(u, v, 4, 4, 2, salt) - 0.5;
  const double thr = std::max(0.07, 0.34 - 1.4 * amount);
  if (nz > thr) t += step;
  else if (nz < -thr) t -= step;
  const double g = c.rnd(x + c.ox, y + c.oy, salt + 5);
  if (g < amount * 0.30) t -= step;
  else if (g > 1.0 - amount * 0.30) t += step;
  return clamp01(t);
}
// Junta: línea plana y oscura (con un píxel más claro de vez en cuando).
inline double joint_tone(GenCtx& c, int r, int x, int y, double lo) {
  const double step = 1.0 / nramp(c, r);
  return clamp01(snap(c, r, lo) + (c.rnd(x + c.ox, y + c.oy, 3) > 0.9 ? step : 0.0));
}

// ---------------------------------------------------------------- césped
void gen_grass(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "grass");
  const double tufts = c.num("tufts", 16), mottle = c.num("mottle", 0.30), flowers = c.num("flowers", 0);
  const int rf = c.ramp("flower_ramp", "cloth_ochre");
  const double s = c.s();
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    double t = 0.52 + (c.N.fbm(u, v, 2, 2, 3, 11) - 0.5) * mottle * 2.0 + (c.rnd(x + c.ox, y + c.oy, 3) - 0.5) * 0.10;
    if (c.N.value(u, v, 4, 4, 17) > 0.72) t -= 0.12 * mottle * 3;
    put(f, i, r, clamp01(t), 0, 1, 0);
  });
  const int total = (int)std::lround(tufts * c.N.W * c.N.H);
  const int blade = std::max(1, (int)std::lround(s * 1.4));
  for (int k = 0; k < total; k++) {
    const int X = (int)(c.N.rnd((uint32_t)k, 1, 0, 41) * c.dw()), Y = (int)(c.N.rnd((uint32_t)k, 2, 0, 41) * c.dh());
    const bool light = c.N.rnd((uint32_t)k, 3, 0, 41) > 0.45;
    const double tb = light ? 0.9 : 0.1;
    for (int b = 0; b < blade; b++) {
      stamp(c, f, X, Y - b, r, b == blade - 1 ? tb : (light ? 0.7 : 0.25));
      if (blade > 1 && b < blade - 1) stamp(c, f, X + 1, Y - b - 1 + (b == 0 ? 0 : 0), r, light ? 0.78 : 0.3);
    }
  }
  const int nfl = (int)std::lround(flowers * c.N.W * c.N.H);
  for (int k = 0; k < nfl; k++) {
    const int X = (int)(c.N.rnd((uint32_t)k, 5, 0, 43) * c.dw()), Y = (int)(c.N.rnd((uint32_t)k, 6, 0, 43) * c.dh());
    const int sz = std::max(1, (int)std::lround(s));
    for (int dy = 0; dy < sz; dy++)
      for (int dx = 0; dx < sz; dx++) stamp(c, f, X + dx, Y + dy, rf, 0.85);
    if (s >= 1.9) stamp(c, f, X + sz / 2, Y + sz / 2, rf, 0.3);
  }
}

// ---------------------------------------------------------------- tierra / barro / camino de tierra
void gen_dirt(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "earth");
  const double mottle = c.num("mottle", 0.3), pebbles = c.num("pebbles", 5), wet = c.num("wet", 0), litter = c.num("litter", 0);
  const double ruts = c.num("ruts", 0);
  const int rl = c.ramp("litter_ramp", "leaf_autumn"), rp = c.ramp("pebble_ramp", "gravel");
  const double s = c.s();
  auto puddle = [&](double u, double v) { return wet > 0 && c.N.fbm(u, v, 2, 2, 3, 71) > 1.0 - wet * 0.42; };
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    double t = 0.5 + (c.N.fbm(u, v, 3, 3, 3, 21) - 0.5) * mottle * 2.2;
    const double g = c.rnd(x + c.ox, y + c.oy, 7);
    if (g < 0.07) t -= 0.18;
    else if (g > 0.95) t += 0.16;
    if (ruts > 0) {
      const double d = std::min(std::fabs(frac(v + 0.25 + (c.N.value(u, v, 3, 2, 29) - 0.5) * 0.06) - 0.5) * 2, 1.0);
      const double rut = std::fabs(frac(v * 2 + (c.N.value(u, v, 3, 2, 29) - 0.5) * 0.08) - 0.5);   // 0 en el centro de la rodada
      (void)d;
      if (rut < 0.16 * ruts + 0.02) t -= 0.30 * ruts;
      else if (rut < 0.24 * ruts + 0.02) t += 0.10;
    }
    if (puddle(u, v)) {
      t = 0.18 + 0.15 * c.N.value(u, v, 6, 6, 33);
      if (!puddle(u, v - 1.0 / c.px)) t = 0.85;
    }
    put(f, i, r, clamp01(t), 0, 1, 0);
  });
  const int np = (int)std::lround(pebbles * c.N.W * c.N.H);
  const int ps = std::max(1, (int)std::lround(s));
  for (int k = 0; k < np; k++) {
    const int X = (int)(c.N.rnd((uint32_t)k, 1, 0, 51) * c.dw()), Y = (int)(c.N.rnd((uint32_t)k, 2, 0, 51) * c.dh());
    const double tt = 0.45 + 0.4 * c.N.rnd((uint32_t)k, 3, 0, 51);
    for (int dy = 0; dy < ps; dy++)
      for (int dx = 0; dx < ps + (k & 1); dx++) stamp(c, f, X + dx, Y + dy, rp, dy == 0 ? tt + 0.15 : tt - 0.25);
  }
  const int nl = (int)std::lround(litter * c.N.W * c.N.H);
  for (int k = 0; k < nl; k++) {
    const int X = (int)(c.N.rnd((uint32_t)k, 1, 0, 53) * c.dw()), Y = (int)(c.N.rnd((uint32_t)k, 2, 0, 53) * c.dh());
    const double tt = 0.25 + 0.6 * c.N.rnd((uint32_t)k, 3, 0, 53);
    for (int d = 0; d < ps * 2; d++) stamp(c, f, X + d, Y + (d * (k & 1 ? 1 : -1)) / 2, rl, tt);
  }
}

// ---------------------------------------------------------------- arena (rizos de duna)
void gen_sand(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "sand");
  const int ripples = std::max(1, c.inum("ripples", 3)), slope = c.inum("slope", 1);
  const double speck = c.num("speckle", 0.12), contrast = c.num("contrast", 0.28);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double warp = (c.N.fbm(u, v, 2, 2, 3, 61) - 0.5) * 0.55;
    const double ph = tri(slope * u + ripples * v + warp);
    double t = 0.55 + (ph - 0.5) * contrast * 2 + (c.N.fbm(u, v, 4, 4, 2, 63) - 0.5) * 0.25;
    const double g = c.rnd(x + c.ox, y + c.oy, 9);
    if (g < speck * 0.6) t -= 0.2;
    else if (g > 1.0 - speck * 0.4) t += 0.2;
    put(f, i, r, clamp01(t), 0, 1, 0);
  });
}

// ---------------------------------------------------------------- nieve
void gen_snow(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "snow");
  const double drifts = c.num("drifts", 0.5), sparkle = c.num("sparkle", 0.5);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double st = 1.0 / nramp(c, r);
    double t = snap(c, r, 0.62 + (c.N.fbm(u, v, 2, 2, 3, 81) - 0.5) * 0.6 * drifts);
    if (c.N.value(u, v, 3, 3, 83) < 0.30 * drifts) t -= st;
    const double g = c.rnd(x + c.ox, y + c.oy, 13);
    if (g > 1.0 - 0.02 * sparkle) t = 1.0;
    else if (g < 0.02) t -= st;
    put(f, i, r, clamp01(t), 0, 1, 0);
  });
}

// ---------------------------------------------------------------- losas irregulares (Voronoi) y adoquines
void voronoi_pieces(GenCtx& c, Field& f, bool round_stones) {
  const int cells = std::max(2, c.inum("cells", round_stones ? 7 : 5));
  const double jitter = c.num("jitter", round_stones ? 0.85 : 0.7), mortar = c.num("mortar", round_stones ? 0.045 : 0.05);
  const double var = c.num("tone_var", 0.2), surface = c.num("surface", 0.10), bev = c.num("bevel", 0.2), dome = c.num("dome", round_stones ? 0.5 : 0.0);
  const int r = c.ramp("ramp", round_stones ? "cobble" : "flag"), rg = c.ramp("gap_ramp", "mortar");
  const double base = c.num("tone", 0.5);
  const double mw = std::max(mortar, 1.0 / c.px) * 0.5;
  const double step = 1.0 / nramp(c, r);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const Noise::Cell w = c.N.worley(u, v, cells, cells, jitter, 5);
    const double line = (w.f2 - w.f1) * 0.5;
    if (line < mw) {
      put(f, i, rg, joint_tone(c, rg, x, y, 0.1), 1, 0, 0);
      return;
    }
    double t = stone_tone(c, r, base + (hrand(w.id) - 0.5) * var * 2, u, v, x, y, surface, 7);
    if (dome > 0) {
      const double rad = 0.5 / cells;
      const double sh = (w.dx + w.dy) / rad;   // >0: el píxel está arriba-izquierda del centro de la piedra
      if (sh > 0.6) t += step * (dome > 0.3 ? 1 : 0.5);
      else if (sh < -0.7) t -= step;
    }
    put(f, i, r, clamp01(t), 0, line, w.id | 1u);
  });
  bevel(f, bev, bev * 0.8, c.rs);
}
void gen_slabs(GenCtx& c, Field& f) { voronoi_pieces(c, f, false); }
void gen_cobble(GenCtx& c, Field& f) { voronoi_pieces(c, f, true); }

// ---------------------------------------------------------------- ladrillos
void gen_bricks(GenCtx& c, Field& f) {
  int rows = std::max(2, c.inum("rows", 4));
  const int cols = std::max(1, c.inum("cols", 2));
  const std::string bond = c.str("bond", "running");
  const double mortar = c.num("mortar", 0.07), var = c.num("tone_var", 0.2), surface = c.num("surface", 0.12), bev = c.num("bevel", 0.22);
  const double chip = c.num("chip", 0.0);
  const int r = c.ramp("ramp", "brick"), rg = c.ramp("gap_ramp", "mortar");
  const double base = c.num("tone", 0.5);
  if (bond != "running" && bond != "stack" && bond != "flemish") throw Error(E_ASSET, c.where + ".bond: debe ser running, stack o flemish");
  if ((rows & 1) && bond != "stack") rows++;
  const double mw = std::max(mortar, 1.0 / c.px) * 0.5;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double rv = v * rows;
    const int ri = (int)std::floor(rv);
    const double ry = rv - ri;
    const double off = (bond == "stack") ? 0.0 : (pmod(ri, 2) ? 0.5 : 0.0);
    const double q = u * cols + off;
    const int j = (int)std::floor(q);
    double fx = q - j, a = 0, b = 1;
    int part = 0;
    if (bond == "flemish") {
      if (fx < 0.62) { a = 0; b = 0.62; } else { a = 0.62; b = 1; part = 1; }
    }
    const double ex = std::min(fx - a, b - fx) / cols, ey = std::min(ry, 1 - ry) / rows;
    const double e = std::min(ex, ey);
    // junta de un píxel: se mide desde el borde de arriba/izquierda de cada ladrillo
    if (std::min((fx - a) / cols, ry / rows) < mw * 2) {
      put(f, i, rg, joint_tone(c, rg, x, y, 0.1), 1, 0, 0);
      return;
    }
    const uint32_t id = thash((uint32_t)pmod(ri, rows), (uint32_t)pmod(j, cols), (uint32_t)part, c.N.seed + 9u);
    double t = stone_tone(c, r, base + (hrand(id) - 0.5) * var * 2, u, v, x, y, surface, 7);
    if (chip > 0 && hrand(id ^ 0x55u) < chip && ex < 0.05 && ey < 0.07) t -= 1.0 / nramp(c, r);
    put(f, i, r, clamp01(t), 0, e, id | 1u);
  });
  bevel(f, bev, bev * 0.8, c.rs);
}

// ---------------------------------------------------------------- tablones
void gen_planks(GenCtx& c, Field& f) {
  const int boards = std::max(2, c.inum("boards", 4)), segs = std::max(1, c.inum("segments", 2));
  const std::string dir = c.str("dir", "h");
  const double mortar = c.num("mortar", 0.035), var = c.num("tone_var", 0.18), grain = c.num("grain", 0.12), bev = c.num("bevel", 0.14);
  const bool nails = c.flag("nails", true);
  const double base = c.num("tone", 0.5);
  const int r = c.ramp("ramp", "wood_light"), rg = c.ramp("gap_ramp", "wood");
  if (dir != "h" && dir != "v") throw Error(E_ASSET, c.where + ".dir: debe ser h o v");
  const double mw = std::max(mortar, 1.0 / c.px) * 0.5, px1 = 1.0 / c.px;
  const double step = 1.0 / nramp(c, r);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = dir == "h" ? u : v, b = dir == "h" ? v : u;
    const double bv = b * boards;
    const int bi = (int)std::floor(bv);
    const double ry = bv - bi;
    const double off = c.N.rnd((uint32_t)pmod(bi, boards), 3, 0, 31);
    const double q = a * segs + off;
    const int j = (int)std::floor(q);
    const double fq = q - j;
    const double ea = std::min(fq, 1 - fq) / segs, eb = std::min(ry, 1 - ry) / boards;
    if (ry / boards < mw * 2 || fq / segs < mw * 1.4) {
      put(f, i, rg, joint_tone(c, rg, x, y, 0.1), 1, 0, 0);
      return;
    }
    const uint32_t id = thash((uint32_t)pmod(bi, boards), (uint32_t)pmod(j, segs), 5u, c.N.seed + 3u);
    // veta: franjas finas a lo largo del tablón
    const double st = dir == "h" ? c.N.value(u, v, 2, boards * 5, 37) : c.N.value(u, v, boards * 5, 2, 37);
    double t = snap(c, r, base + (hrand(id) - 0.5) * var * 2);
    if (st > 0.5 + 0.5 * (1.0 - grain * 3.0) && grain > 0) t += step;
    else if (st < 0.5 - 0.5 * (1.0 - grain * 3.0) && grain > 0) t -= step;
    if (nails && ((std::fabs(fq - 0.1) / segs < px1 * 0.5 || std::fabs(fq - 0.9) / segs < px1 * 0.5) && std::fabs(ry - 0.5) / boards < px1 * 0.5))
      t = 0.02;
    put(f, i, r, clamp01(t), 0, std::min(ea, eb), id | 1u);
  });
  // bisel solo en la dirección transversal a la veta
  bevel(f, bev, bev, c.rs, dir == "h" ? 1 : 2);
}

// ---------------------------------------------------------------- baldosas / ajedrez / interior
void gen_tiles(GenCtx& c, Field& f) {
  int n = std::max(1, c.inum("n", 2));
  const std::string pat = c.str("pattern", "checker");
  const double grout = c.num("grout", 0.04), var = c.num("tone_var", 0.08), speck = c.num("speckle", 0.08), bev = c.num("bevel", 0.2);
  const int ra = c.ramp("ramp", "flag"), rb = c.ramp("ramp2", "flag"), rg = c.ramp("gap_ramp", "mortar");
  const double tb = c.num("tone2", 0.5);
  if (pat != "checker" && pat != "plain" && pat != "offset" && pat != "diamond") throw Error(E_ASSET, c.where + ".pattern: checker, plain, offset o diamond");
  if ((pat == "checker" || pat == "offset" || pat == "diamond") && (n & 1)) n++;
  if (pat == "diamond" && (n & 3)) n += 4 - (n & 3);
  const double gw = std::max(grout, 1.0 / c.px) * 0.5;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    int ci, cj;
    double ex, ey, lx = 1, ly = 1;
    if (pat == "diamond") {
      const double p = (u + v) * n * 0.5 * 2 / 2.0, q = (u - v) * n * 0.5 * 2 / 2.0;
      ci = (int)std::floor(p); cj = (int)std::floor(q);
      ex = std::min(frac(p), 1 - frac(p)) / n * 0.7071; ey = std::min(frac(q), 1 - frac(q)) / n * 0.7071;
    } else {
      const double sx = (pat == "offset" && pmod((int)std::floor(v * n), 2)) ? 0.5 : 0.0;
      const double p = u * n + sx, q = v * n;
      ci = (int)std::floor(p); cj = (int)std::floor(q);
      ex = std::min(frac(p), 1 - frac(p)) / n; ey = std::min(frac(q), 1 - frac(q)) / n;
      lx = frac(p) / n; ly = frac(q) / n;   // junta de un píxel desde el borde de arriba/izquierda
    }
    const double e = std::min(ex, ey);
    if (pat == "diamond" ? e < gw : std::min(lx, ly) < gw * 2) {
      put(f, i, rg, joint_tone(c, rg, x, y, 0.1), 1, 0, 0);
      return;
    }
    const bool alt = pat == "plain" ? false : ((pmod(ci, 2) + pmod(cj, 2)) & 1) != 0;
    const uint32_t id = thash((uint32_t)pmod(ci, n), (uint32_t)pmod(cj, n), 3u, c.N.seed);
    const int rr = alt ? rb : ra;
    double t = snap(c, rr, (alt ? tb : 0.55) + (hrand(id) - 0.5) * var * 2);
    const double g = c.rnd(x + c.ox, y + c.oy, 5);
    const double st = 1.0 / nramp(c, rr);
    if (g < speck * 0.5) t -= st;
    else if (g > 1 - speck * 0.5) t += st;
    put(f, i, rr, clamp01(t), 0, e, id | 1u);
  });
  bevel(f, bev, bev * 0.7, c.rs);
}

// ---------------------------------------------------------------- mármol
void gen_marble(GenCtx& c, Field& f) {
  const int k1 = std::max(1, c.inum("veins", 2)), n = c.inum("n", 0);
  const double grout = c.num("grout", 0.03), vw = c.num("vein_width", 0.05), warp = c.num("warp", 3.0), bev = c.num("bevel", 0.16);
  const int r = c.ramp("ramp", "marble"), rg = c.ramp("gap_ramp", "marble");
  const double gw = std::max(grout, 1.0 / c.px) * 0.5;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    uint32_t id = 0;
    double ph = 0;
    if (n > 0) {
      const double p = u * n, q = v * n;
      id = thash((uint32_t)pmod((int)std::floor(p), n), (uint32_t)pmod((int)std::floor(q), n), 8u, c.N.seed);
      if (std::min(frac(p) / n, frac(q) / n) < gw * 2) {
        put(f, i, rg, joint_tone(c, rg, x, y, 0.3), 1, 0, 0);
        return;
      }
      ph = hrand(id);
    }
    const double w = (c.N.fbm(u, v, 2, 2, 4, 91 + (uint32_t)(ph * 3.0)) - 0.5) * warp;
    const double s1 = std::fabs(std::sin(kTau * (k1 * u + (k1 + 1) * v + w + ph) * 0.5));
    const double s2 = std::fabs(std::sin(kTau * ((k1 + 1) * u - k1 * v + w * 1.3 + ph) * 0.5));
    const double st = 1.0 / nramp(c, r);
    double t = snap(c, r, 0.66 + (c.N.fbm(u, v, 3, 3, 3, 93) - 0.5) * 0.9);
    if (c.rnd(x + c.ox, y + c.oy, 5) > 0.97) t += st;
    if (s1 < vw) t = 0.5 * st;
    else if (s1 < vw * 2.2) t -= st;
    if (s2 < vw * 0.6) t = std::min(t, 1.5 * st);
    put(f, i, r, clamp01(t), 0, n > 0 ? 0.1 : 1.0, id | (n > 0 ? 1u : 0u));
  });
  if (n > 0) bevel(f, bev, bev * 0.7, c.rs);
}

// ---------------------------------------------------------------- alfombra
void gen_carpet(GenCtx& c, Field& f) {
  const std::string pat = c.str("pattern", "border");
  const int n = std::max(1, c.inum("n", 2));
  const double weave = c.num("weave", 0.06);
  const int r = c.ramp("ramp", "carpet_red"), r2 = c.ramp("ramp2", "gold");
  if (pat != "plain" && pat != "stripes" && pat != "diamond" && pat != "runner" && pat != "checker" && pat != "border")
    throw Error(E_ASSET, c.where + ".pattern: plain, stripes, diamond, runner, checker o border");
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double wv = (pmod(x + c.ox + y + c.oy, 2) ? weave : -weave);
    bool acc = false;
    double t = 0.55;
    if (pat == "stripes") acc = frac(v * n) < 0.22;
    else if (pat == "diamond") {
      const double d = std::fabs(frac(u * n) - 0.5) + std::fabs(frac(v * n) - 0.5);
      acc = (d > 0.3 && d < 0.4);
      if (d <= 0.18) { t = 0.8; }
    } else if (pat == "runner") {
      const double eu = std::min(frac(u), 1 - frac(u));
      acc = eu < 0.11 || (eu > 0.17 && eu < 0.2);
      const double d = std::fabs(frac(v * n) - 0.5) + std::fabs(u - 0.5);
      if (!acc && d < 0.3 && eu > 0.22) { acc = d > 0.2; t = 0.7; }
    } else if (pat == "checker") acc = ((int)std::floor(u * n * 2) + (int)std::floor(v * n * 2)) & 1;
    else if (pat == "border") {
      const double eu = std::min(frac(u * n), 1 - frac(u * n)), ev = std::min(frac(v * n), 1 - frac(v * n));
      const double e = std::min(eu, ev);
      acc = (e < 0.12) || (e > 0.2 && e < 0.26);
    }
    if (acc) put(f, i, r2, clamp01(0.55 + wv * 2 + (c.N.value(u, v, 5, 5, 3) - 0.5) * 0.2), 0, 1, 0);
    else put(f, i, r, clamp01(t + wv + (c.N.fbm(u, v, 3, 3, 2, 5) - 0.5) * 0.25), 0, 1, 0);
  });
}

// ---------------------------------------------------------------- grava
void gen_gravel(GenCtx& c, Field& f) {
  const int cells = std::max(4, c.inum("cells", 10));
  const double var = c.num("tone_var", 0.3), mortar = c.num("mortar", 0.02);
  const int r = c.ramp("ramp", "gravel"), rg = c.ramp("gap_ramp", "gravel");
  const double mw = std::max(mortar, 0.0) * 0.5;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const Noise::Cell w = c.N.worley(u, v, cells, cells, 1.0, 5);
    const double line = (w.f2 - w.f1) * 0.5;
    if (line < mw + 0.2 / c.px) {
      put(f, i, rg, 0.04 + 0.14 * c.rnd(x + c.ox, y + c.oy, 3), 1, 0, 0);
      return;
    }
    double t = 0.5 + (hrand(w.id) - 0.5) * var * 2 + (w.dx + w.dy) * cells * 0.12;
    t += (c.rnd(x + c.ox, y + c.oy, 5) - 0.5) * 0.12;
    put(f, i, r, clamp01(t), 0, line, w.id | 1u);
  });
}

// ---------------------------------------------------------------- agua (animada, bucle perfecto)
// Agua tranquila: bandas anchas de 3 tonos medios que se desplazan despacio y unos pocos destellos pequeños.
void gen_water(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "water"), rfoam = c.ramp("foam_ramp", "foam");
  const double sparkle = c.num("sparkle", 0.5), ripple = c.num("ripple", 0.5), flow = std::max(1.0, std::round(c.num("flow", 1.0)));
  const double ph = c.t;
  const double ca = std::cos(kTau * ph), sa = std::sin(kTau * ph);
  const int nr = nramp(c, r);
  each_px(c, f, [&](int, int, double u, double v, size_t i) {
    const double w1 = c.N.fbm(u + 0.05 * ca, v + 0.05 * sa, 2, 2, 2, 101);
    const double a = std::sin(kTau * (u * 1 + v * 2 + ph * flow + w1 * 0.6));
    const double b = std::sin(kTau * (u * 2 - v * 1 - ph * flow + w1 * 0.5));
    const double h = 0.5 + 0.11 * a + 0.08 * ripple * b + (w1 - 0.5) * 0.32;
    // tres franjas (la rampa de 5: se evitan el más oscuro y el más claro)
    const int band = h < 0.38 ? 1 : (h > 0.62 ? 3 : 2);
    put(f, i, r, (std::min(band, nr - 2) + 0.5) / nr, 0, 1, 0);
  });
  // destellos: rayitas horizontales cortas que aparecen y se apagan en el bucle
  const int count = (int)std::lround(sparkle * 4.0 * c.N.W * c.N.H);
  const int len = std::max(2, c.px / 8);
  for (int k = 0; k < count; k++) {
    const int X = (int)(c.N.rnd((uint32_t)k, 1, 0, 17) * c.dw()), Y = (int)(c.N.rnd((uint32_t)k, 2, 0, 17) * c.dh());
    const double fr = frac(ph + c.N.rnd((uint32_t)k, 3, 0, 17));
    if (fr >= 0.34) continue;
    const int dx = fr < 0.12 || fr > 0.22 ? 1 : 0;   // aparece más corto y crece
    for (int d = 0; d < len - dx; d++) stamp(c, f, X + d, Y, rfoam, 0.45);
  }
}

// ---------------------------------------------------------------- lava (animada)
// Costra oscura en placas anchas con lava naranja entre ellas; el brillo amarillo solo en unos pocos puntos.
void gen_lava(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "lava"), rc = c.ramp("crust_ramp", "lava_crust");
  const double crust = c.num("crust", 0.50), glow = c.num("glow", 0.5);
  const double ca = std::cos(kTau * c.t), sa = std::sin(kTau * c.t);
  each_px(c, f, [&](int, int, double u, double v, size_t i) {
    const double n1 = c.N.fbm(u + 0.08 * ca, v + 0.08 * sa, 2, 2, 3, 111);
    const double n2 = c.N.fbm(u - 0.05 * sa, v + 0.05 * ca, 3, 3, 2, 113);
    const double m = n1 * 0.8 + n2 * 0.2;
    if (m < crust) {
      put(f, i, rc, m < crust - 0.07 ? 0.30 : 0.55, 0, 1, 0);   // costra: dos tonos (más clara junto al borde)
    } else {
      const double k = (m - crust) / (1.0 - crust) * glow * 4.0;
      const int band = k < 0.35 ? 1 : (k < 0.9 ? 2 : 3);
      put(f, i, r, (band + 0.5) / 5.0, 0, 1, 0);
      if (k > 1.5) put(f, i, r, 0.9, 0, 1, 0);
    }
  });
}

// ---------------------------------------------------------------- hielo
void gen_ice(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "ice");
  const double cracksd = c.num("fissures", 0.6), sheen = c.num("sheen", 0.5);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double st = 1.0 / nramp(c, r);
    double t = snap(c, r, 0.5 + (c.N.fbm(u, v, 2, 2, 3, 121) - 0.5) * 0.5);
    const double band = frac((u + v) * 2);
    if (band < 0.08 * sheen) t += st;
    const Noise::Cell w = c.N.worley(u + (c.N.value(u, v, 6, 6, 3) - 0.5) * 0.05, v, 3, 3, 0.9, 123);
    const double line = (w.f2 - w.f1) * 0.5;
    if (line < std::max(0.025, 0.7 / c.px) && c.N.value(u, v, 4, 4, 125) < cracksd) t = 0.97;
    else if (line < std::max(0.05, 1.5 / c.px) && c.N.value(u, v, 4, 4, 125) < cracksd) t -= st;
    if (c.rnd(x + c.ox, y + c.oy, 9) > 0.985) t = 1.0;
    put(f, i, r, clamp01(t), 0, 1, 0);
  });
}

// ---------------------------------------------------------------- roca de cueva
void gen_cave_rock(GenCtx& c, Field& f) {
  const int cells = std::max(2, c.inum("cells", 3));
  const double jitter = c.num("jitter", 0.9), mortar = c.num("mortar", 0.05), var = c.num("tone_var", 0.22), surface = c.num("surface", 0.30);
  (void)c.num("bevel", 0.0);   // aceptado por herencia de recetas de muro; la roca usa su propio bisel
  const int r = c.ramp("ramp", "cave_rock"), rg = c.ramp("gap_ramp", "cave_rock");
  const double base = c.num("tone", 0.42);
  const double mw = std::max(mortar, 1.0 / c.px) * 0.5;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const Noise::Cell w = c.N.worley(u, v, cells, cells, jitter, 5);
    const double line = (w.f2 - w.f1) * 0.5;
    if (line < mw) {
      put(f, i, rg, joint_tone(c, rg, x, y, 0.02), 1, 0, 0);
      return;
    }
    double t = stone_tone(c, r, base + (hrand(w.id) - 0.5) * var * 2, u, v, x, y, surface * 0.6, 7);
    if (c.rnd(x + c.ox, y + c.oy, 11) > 0.985) t += 1.0 / nramp(c, r);
    put(f, i, r, clamp01(t), 0, line, w.id | 1u);
  });
  bevel(f, 0.16, 0.14, c.rs);
}

// ---------------------------------------------------------------- asfalto con marcas viales
void gen_road(GenCtx& c, Field& f) {
  const std::string dir = c.str("dir", "h"), marks = c.str("marks", "none");
  const double lane = c.num("lane_width", 0.09), wear = c.num("wear", 0.3);
  const int r = c.ramp("ramp", "asphalt"), rw = c.ramp("mark_ramp", "paint_white"), ry = c.ramp("mark2_ramp", "paint_yellow");
  if (dir != "h" && dir != "v") throw Error(E_ASSET, c.where + ".dir: debe ser h o v");
  if (marks != "none" && marks != "center" && marks != "double" && marks != "dashed" && marks != "edges" && marks != "crosswalk" &&
      marks != "stopline" && marks != "parking")
    throw Error(E_ASSET, c.where + ".marks: none, center, double, dashed, edges, crosswalk, stopline o parking");
  const double lw = std::max(lane, 2.0 / c.px);
  each_px(c, f, [&](int x, int y, double u0, double v0, size_t i) {
    const double a = frac(dir == "h" ? u0 : v0), b = frac(dir == "h" ? v0 : u0);   // a: a lo largo, b: a lo ancho
    double t = 0.5 + (c.N.fbm(u0, v0, 3, 3, 3, 131) - 0.5) * 0.35 + (c.rnd(x + c.ox, y + c.oy, 3) - 0.5) * 0.18;
    if (c.rnd(x + c.ox, y + c.oy, 5) > 0.96) t += 0.2;
    put(f, i, r, clamp01(t), 0, 1, 0);
    int mark = 0;
    if (marks == "center") mark = std::fabs(b - 0.5) < lw * 0.5 ? 2 : 0;
    else if (marks == "dashed") mark = (std::fabs(b - 0.5) < lw * 0.5 && frac(a * 2) < 0.5) ? 1 : 0;
    else if (marks == "double") mark = (std::fabs(b - 0.5 - lw * 0.9) < lw * 0.4 || std::fabs(b - 0.5 + lw * 0.9) < lw * 0.4) ? 2 : 0;
    else if (marks == "edges") mark = (std::fabs(b - 0.1) < lw * 0.45 || std::fabs(b - 0.9) < lw * 0.45) ? 1 : 0;
    else if (marks == "crosswalk") mark = (b > 0.08 && b < 0.92 && frac(a * 4) < 0.5) ? 1 : 0;
    else if (marks == "stopline") mark = (b > 0.06 && b < 0.94 && std::fabs(a - 0.5) < lw * 0.8) ? 1 : 0;
    else if (marks == "parking") mark = ((std::fabs(b - 0.06) < lw * 0.4) || (b < 0.5 && b > 0.06 && (frac(a * 2) < lw * 0.7 || frac(a * 2) > 1 - lw * 0.7))) ? 1 : 0;
    if (mark) {
      const double wt = 0.7 + (c.rnd(x + c.ox, y + c.oy, 7) - 0.5) * 0.3 - wear * c.N.value(u0, v0, 6, 6, 9) * 0.5;
      put(f, i, mark == 2 ? ry : rw, clamp01(wt), 0, 1, 0);
    }
  });
}

// ---------------------------------------------------------------- color plano con grano
void gen_flat(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "cave_rock");
  const double tone = c.num("tone", 0.3), speck = c.num("speckle", 0.1);
  const double st = 1.0 / nramp(c, r);
  each_px(c, f, [&](int x, int y, double, double, size_t i) {
    double t = snap(c, r, tone);
    const double g = c.rnd(x + c.ox, y + c.oy, 3);
    if (g < speck * 0.5) t -= st;
    else if (g > 1.0 - speck * 0.5) t += st;
    put(f, i, r, clamp01(t), 0, 1, 0);
  });
}

// ---------------------------------------------------------------- escombros (superpuesto, con alfa)
void gen_rubble(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "wall_stone"), rs_ = c.ramp("shadow_ramp", "shadow");
  const int count = std::max(1, c.inum("count", 7));
  const double size = c.num("size", 0.15);
  for (size_t i = 0; i < f.rid.size(); i++) { f.rid[i] = 255; f.alpha[i] = 0; f.tone[i] = 0.5f; }
  struct St { double cx, cy, rx, ry, t; };
  std::vector<St> sts;
  for (int k = 0; k < count; k++) {
    const double big = k < 2 ? 1.0 : 0.5 + 0.35 * c.N.rnd((uint32_t)k, 4, 0, 61);
    const double cx = 0.16 + 0.68 * c.N.rnd((uint32_t)k, 1, 0, 61), cy = 0.3 + 0.55 * c.N.rnd((uint32_t)k, 2, 0, 61);
    sts.push_back({cx, cy, size * big * (0.85 + 0.45 * c.N.rnd((uint32_t)k, 5, 0, 61)), size * big * 0.72, 0.4 + 0.3 * c.N.rnd((uint32_t)k, 3, 0, 61)});
  }
  std::sort(sts.begin(), sts.end(), [](const St& a, const St& b) { return a.cy < b.cy; });
  const double step = 1.0 / nramp(c, r);
  // sombra primero
  for (const St& s : sts)
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const double u = (x + 0.5) / c.px - (s.cx + 0.025), v = (y + 0.5) / c.px - (s.cy + 0.05);
        if ((u * u) / (s.rx * s.rx) + (v * v) / (s.ry * s.ry) < 1.0) {
          const size_t i = f.at(x, y);
          if (f.rid[i] == 255) { f.rid[i] = (uint8_t)rs_; f.alpha[i] = 90; }
        }
      }
  for (const St& s : sts) {
    const bool big = s.rx * c.px >= 3.0;
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const double u = ((x + 0.5) / c.px - s.cx) / s.rx, v = ((y + 0.5) / c.px - s.cy) / s.ry;
        const double d = u * u + v * v;
        if (d >= 1.0) continue;
        const size_t i = f.at(x, y);
        double t = snap(c, r, s.t);
        if (-(u + v) > 0.35) t += step;            // cara iluminada (arriba-izquierda)
        else if (-(u + v) < -0.55) t -= step;      // cara en sombra
        if (d > 0.62 && (big || -(u + v) < 0.0)) t = std::min(t, snap(c, r, 0.1));   // contorno oscuro
        put(f, i, r, clamp01(t), 0, 1.0 - d, 0);
      }
  }
}

// ---------------------------------------------------------------- roca / peñasco (superpuesto, con alfa)
void gen_rock(GenCtx& c, Field& f) {
  const int r = c.ramp("ramp", "stone"), rs_ = c.ramp("shadow_ramp", "shadow");
  const double size = c.num("size", 0.78), rough = c.num("rough", 0.18);
  const int lumps = std::max(1, std::min(3, c.inum("lumps", 1)));
  for (size_t i = 0; i < f.rid.size(); i++) { f.rid[i] = 255; f.alpha[i] = 0; f.tone[i] = 0.5f; }
  struct L { double cx, cy, rx, ry; };
  std::vector<L> ls;
  if (lumps == 1) ls.push_back({0.5, 0.58, size * 0.5, size * 0.40});
  else {
    ls.push_back({0.40, 0.55, size * 0.38, size * 0.32});
    ls.push_back({0.64, 0.62, size * 0.30, size * 0.26});
    if (lumps == 3) ls.push_back({0.52, 0.4, size * 0.24, size * 0.2});
  }
  // sombra
  for (const L& l : ls)
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const double u = ((x + 0.5) / c.px - l.cx - 0.02) / (l.rx * 1.12), v = ((y + 0.5) / c.px - l.cy - 0.07) / (l.ry * 1.0);
        if (u * u + v * v < 1.0 && f.rid[f.at(x, y)] == 255) { f.rid[f.at(x, y)] = (uint8_t)rs_; f.alpha[f.at(x, y)] = 90; }
      }
  for (size_t li = 0; li < ls.size(); li++) {
    const L& l = ls[li];
    for (int y = 0; y < f.h; y++)
      for (int x = 0; x < f.w; x++) {
        const double u0 = (x + 0.5) / c.px, v0 = (y + 0.5) / c.px;
        double nx = (u0 - l.cx) / l.rx, ny = (v0 - l.cy) / l.ry;
        const double ang = std::atan2(ny, nx);
        const double rr = 1.0 + (c.N.value((ang + 3.141592653589793) / kTau, 0.5, 6, 1, 71 + (uint32_t)li) - 0.5) * rough * 2;
        const double d = std::sqrt(nx * nx + ny * ny) / rr;
        if (d >= 1.0) continue;
        const double nz = std::sqrt(std::max(0.0, 1 - d * d));
        const double lit = clamp01(-0.55 * nx / rr - 0.65 * ny / rr + 0.6 * nz);
        double t = 0.22 + 0.62 * lit + (c.N.value(u0, v0, 5, 5, 73) - 0.5) * 0.25;
        t = std::floor(t * 5) / 5.0 + 0.1;   // facetas
        if (d > 1.0 - std::max(0.07, 1.2 / c.px)) t = 0.0;
        put(f, f.at(x, y), r, clamp01(t), 0, 1.0 - d, 0);
      }
  }
}


}  // namespace

// ---------------------------------------------------------------- registro
static const GenDef kGens[] = {
  {"grass", gen_grass, false, false}, {"dirt", gen_dirt, false, false}, {"sand", gen_sand, false, false},
  {"snow", gen_snow, false, false}, {"slabs", gen_slabs, false, false}, {"cobble", gen_cobble, false, false},
  {"bricks", gen_bricks, false, false}, {"planks", gen_planks, false, false}, {"tiles", gen_tiles, false, false},
  {"marble", gen_marble, false, false}, {"carpet", gen_carpet, false, false}, {"gravel", gen_gravel, false, false},
  {"water", gen_water, false, true}, {"lava", gen_lava, false, true}, {"ice", gen_ice, false, false},
  {"cave_rock", gen_cave_rock, false, false}, {"road", gen_road, false, false}, {"flat", gen_flat, false, false},
  {"rubble", gen_rubble, true, false}, {"rock", gen_rock, true, false},
};
const GenDef* find_gen(const std::string& name) {
  for (const GenDef& g : kGens) if (name == g.name) return &g;
  return find_gen2(name);
}
std::vector<std::string> gen_names() {
  std::vector<std::string> v;
  for (const GenDef& g : kGens) v.push_back(g.name);
  for (const auto& n : gen_names2()) v.push_back(n);
  return v;
}

Field make_field(const Json& gen, Env& env, ExprCache& cache, PCG32& rng, RampSet& rs, int px, int W, int H, uint32_t seed, double t,
                 int frame, int nframes, int ox, int oy, const TileWeather& wx, const Json& weather_ramps, const std::string& where, int wall_rows, bool tile_units) {
  if (!gen.is_object() || !gen.has("type") || !gen.get("type").is_string()) throw Error(E_ASSET, where + ": 'gen' debe ser un objeto con 'type'");
  const std::string type = gen.get("type").str();
  const GenDef* gd = find_gen(type);
  if (!gd) {
    std::string all;
    for (const auto& n : gen_names()) all += (all.empty() ? "" : ", ") + n;
    throw Error(E_ASSET, where + ".type: generador desconocido '" + type + "' (disponibles: " + all + ")");
  }
  Field f;
  f.init(px * W, px * H);
  GenCtx c;
  c.g = &gen; c.env = &env; c.cache = &cache; c.rng = &rng; c.rs = &rs;
  c.N.W = W; c.N.H = H; c.N.seed = seed; c.N.tile_units = tile_units;
  c.px = px; c.ox = ox; c.oy = oy; c.t = t; c.frame = frame; c.nframes = nframes; c.where = where;
  c.used.insert("type");
  gd->fn(c, f);   // en estilo pixel también se ejecuta: valida las claves antes de repintar
  if (tile_style_pixel()) pixel_repaint(c, f, type);
  for (const auto& m : gen.members())
    if (!c.used.count(m.first)) {
      std::string ok;
      for (const auto& k : c.used) ok += (ok.empty() ? "" : ", ") + k;
      throw Error(E_ASSET, where + "." + m.first + ": clave desconocida para el generador '" + type + "' (válidas: " + ok + ")");
    }
  if (wx.any()) {
    auto rname = [&](const char* k, const char* d) { return weather_ramps.is_object() ? weather_ramps.get_str(k, d) : std::string(d); };
    const int mr = rs.add(rname("moss", "moss")), dr = rs.add(rname("dirt", "dirt")), hr = rs.add(rname("hole", "mortar"));
    apply_weather(f, rs, c.N, wx, px, ox, oy, mr, dr, hr, gd->overlay, wall_rows);
    if (tile_style_pixel() && !gd->overlay) pixel_cleanup(f, rs);
  }
  return f;
}

}  // namespace pm
