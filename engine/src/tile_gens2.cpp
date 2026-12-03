// © 2026 Byleem Codex.
// Generadores adicionales (hito 5b): vallas, setos, acantilados, escaleras, puentes, campos de cultivo, tejados,
// tatami, parqué, aceras, calcomanías y vías de tren. Igual que el resto: funciones periódicas de (u,v) en tiles
// (salvo las que llevan alfa, marcadas como superpuestas) y tonos en franjas de la rampa para un píxel art limpio.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstring>
#include <set>
#include "tiles_int.hpp"

namespace pm {
namespace {

const double kPi = 3.14159265358979323846;
inline double frac(double x) { return x - std::floor(x); }
inline int nramp(GenCtx& c, int r) { return (int)c.rs->ramps[(size_t)r].size(); }
// tono del centro de la franja i (acotada) de la rampa r
inline double band(GenCtx& c, int r, int i) {
  const int n = nramp(c, r);
  i = std::max(0, std::min(n - 1, i));
  return (i + 0.5) / n;
}
// rampa por clave; si falta usa los colores por defecto (rampas locales de la receta)
int rampd(GenCtx& c, const char* k, const char* name, std::initializer_list<const char*> cols) {
  if (c.has(k)) return c.ramp(k, name);
  c.used.insert(k);
  std::vector<Rgb> v;
  const std::string n = std::string("g2.") + name;
  for (const char* s : cols) v.push_back(hex_color(s));
  return c.rs->add_colors(n, v);
}
template <class F>
void each_px(GenCtx& c, Field& f, F fn) {
  for (int y = 0; y < f.h; y++)
    for (int x = 0; x < f.w; x++) fn(x, y, (x + c.ox + 0.5) / c.px, (y + c.oy + 0.5) / c.px, f.at(x, y));
}
void clear_field(Field& f) {
  for (size_t i = 0; i < f.rid.size(); i++) { f.rid[i] = 255; f.alpha[i] = 0; f.tone[i] = 0.5f; f.gap[i] = 0; f.edge[i] = 1; f.pid[i] = 0; }
}
inline void put2(Field& f, size_t i, int rid, double tone, uint32_t pid = 0, double edge = 1.0, int alpha = 255) {
  f.rid[i] = (uint8_t)rid; f.tone[i] = (float)clamp01(tone); f.gap[i] = 0; f.edge[i] = (float)edge; f.pid[i] = pid; f.alpha[i] = (uint8_t)alpha;
}
void dot(GenCtx& c, Field& f, int x, int y, int rid, int lv, int alpha = 255) {
  if (x < 0 || y < 0 || x >= f.w || y >= f.h) return;
  put2(f, f.at(x, y), rid, band(c, rid, lv), 0, 1.0, alpha);
}
double rn(GenCtx& c, uint32_t a, uint32_t b, uint32_t salt = 91) { return c.N.rnd(a, b, 0, salt); }
inline void gapx(Field& f, size_t i) { f.gap[i] = 1; }

// ---------------------------------------------------------------- vallas, empalizadas
void gen_fence(GenCtx& c, Field& f) {
  const std::string style = c.str("style", "logs");
  if (style != "logs" && style != "pickets" && style != "rails") throw Error(E_ASSET, c.where + ".style: debe ser logs, pickets o rails");
  const int n = std::max(2, c.inum("n", style == "rails" ? 2 : 4));
  const double var = c.num("tone_var", 0.3), grain = c.num("grain", 0.5);
  const int r = c.ramp("ramp", "wood"), rg = c.ramp("gap_ramp", "bark");
  const int nr = nramp(c, r), base = std::max(1, (int)std::floor(c.num("tone", 0.5) * nr));
  const double p1 = 1.0 / c.px;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(u), b = frac(v);
    const double q = a * n;
    const int li = (int)std::floor(q);
    const double fx = q - li, lx = fx / n, rx = (1 - fx) / n;
    const uint32_t id = thash((uint32_t)pmod(li, n), 4u, 9u, c.N.seed + 17u);
    int lv = base + (hrand(id) > 0.7 ? 1 : (hrand(id) < 0.2 ? -1 : 0));
    if (var <= 0) lv = base;
    if (style == "logs") {
      if (lx < p1) { put2(f, i, rg, band(c, rg, 0), id | 1u, 0); gapx(f, i); return; }
      if (lx < 2 * p1) lv += 1;
      else if (rx < p1) lv -= 1;
      if (c.N.value(u, v, n * 3, 2, 37) > 1.0 - 0.28 * grain) lv -= 1;
      if (c.rnd(x + c.ox, y + c.oy, 5) > 0.95) lv += 1;
      if (b > 0.58 && b < 0.58 + 1.6 * p1) lv -= 2;          // cuerda de atado
      put2(f, i, r, band(c, r, lv), id | 1u, std::min(lx, rx));
    } else if (style == "pickets") {
      const double gapw = std::max(p1, 0.2 / n);
      const bool rail = std::fabs(b - 0.28) < 0.075 || std::fabs(b - 0.74) < 0.075;
      if (lx < gapw) {
        if (rail) put2(f, i, r, band(c, r, base - 2), 0, 0); else put2(f, i, rg, band(c, rg, 0), 0, 0);
        gapx(f, i);
        return;
      }
      if (lx < gapw + p1) lv += 1;
      else if (rx < p1) lv -= 1;
      if (c.N.value(u, v, n * 3, 2, 37) > 1.0 - 0.3 * grain) lv -= 1;
      if ((std::fabs(b - 0.28) < p1 * 0.6 || std::fabs(b - 0.74) < p1 * 0.6) && std::fabs(fx - 0.5) < 0.2) lv = 0;   // clavo
      put2(f, i, r, band(c, r, lv), id | 1u, std::min(lx, rx));
    } else {
      // valla de largueros: dos vigas horizontales y postes
      const int pn = std::max(1, n / 2);
      const double pfx = frac(a * pn), pw = std::max(0.14 / pn, 2.0 * p1);
      const bool post = pfx / pn < pw;
      const double beams[2][2] = {{0.12, 0.40}, {0.56, 0.84}};
      int hit = -1;
      for (int k = 0; k < 2; k++) if (b >= beams[k][0] && b < beams[k][1]) hit = k;
      if (post) {
        int pl = base - 1;
        if (pfx / pn < p1) pl += 1;
        put2(f, i, r, band(c, r, pl), id | 1u, 0.5);
      } else if (hit >= 0) {
        int bl = base + (hrand(thash((uint32_t)hit, (uint32_t)std::floor(a * 2), 3u, c.N.seed)) > 0.5 ? 1 : 0);
        const double span = beams[hit][1] - beams[hit][0], y0 = (b - beams[hit][0]);
        if (y0 < p1) bl += 1;
        else if (span - y0 < p1) bl -= 2;
        put2(f, i, r, band(c, r, bl), id | 1u, 0.5);
      } else {
        put2(f, i, rg, band(c, rg, 0), 0, 0);
        gapx(f, i);
      }
    }
  });
}

// ---------------------------------------------------------------- seto
void gen_hedge(GenCtx& c, Field& f) {
  const int cells = std::max(3, c.inum("cells", 5));
  const double jitter = c.num("jitter", 0.8), berries = c.num("berries", 0), glint = c.num("glint", 0.1);
  const int r = rampd(c, "ramp", "hedge", {"#1b3318", "#2a4a22", "#3b6430", "#51803d", "#76a455"});
  int rb = 0;
  if (berries > 0) rb = c.ramp("berry_ramp", "cloth_red"); else c.used.insert("berry_ramp");
  const int nr = nramp(c, r), base = std::max(1, nr / 2);
  const double p1 = 1.0 / c.px, rad = 0.5 / cells;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const Noise::Cell w = c.N.worley(u, v, cells, cells, jitter, 7);
    const double line = (w.f2 - w.f1) * 0.5;
    if (line < p1 * 0.7) { put2(f, i, r, band(c, r, 0), w.id | 1u, 0); gapx(f, i); return; }
    int lv = base + (int)(hrand(w.id) * 3.0) - 1;
    const double sh = (w.dx + w.dy) / rad;
    if (sh > 0.55) lv += 1;
    else if (sh < -0.7) lv -= 1;
    if (c.rnd(x + c.ox, y + c.oy, 3) > 1.0 - glint) lv += 1;
    if (berries > 0 && hrand(w.id ^ 0x77u) < berries && w.f1 < p1 * 0.9) { put2(f, i, rb, band(c, rb, 3), w.id | 1u, line); return; }
    put2(f, i, r, band(c, r, lv), w.id | 1u, line);
  });
}

// ---------------------------------------------------------------- acantilado (frente de roca en estratos)
void gen_cliff(GenCtx& c, Field& f) {
  const int layers = std::max(1, c.inum("layers", 3)), blocks = std::max(1, c.inum("blocks", 3));
  const double var = c.num("tone_var", 0.25), drip = c.num("drip", 0.4);
  const int r = c.ramp("ramp", "earth");
  const int nr = nramp(c, r), base = std::max(1, (int)std::floor(c.num("tone", 0.5) * nr));
  const double p1 = 1.0 / c.px;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(u), b = frac(v);
    const double lq = b * layers;
    const int li = (int)std::floor(lq);
    const double ly = (lq - li) / layers, lyb = (1 - (lq - li)) / layers;
    const uint32_t lid = thash((uint32_t)pmod(li, layers), 5u, 11u, c.N.seed + 23u);
    const double q = a * blocks + hrand(lid) * blocks;
    const int j = (int)std::floor(q);
    const double fx = (q - j) / blocks;
    const uint32_t id = thash((uint32_t)pmod(li, layers), (uint32_t)pmod(j, blocks), 6u, c.N.seed + 29u);
    int lv = base + (hrand(id) > 0.65 ? 1 : (hrand(id) < 0.25 ? -1 : 0));
    if (var <= 0) lv = base;
    bool joint = false;
    if (ly < p1) lv += 1;                                   // labio claro del estrato
    else if (lyb < p1 * 1.4) { lv -= 2; joint = true; }     // grieta oscura bajo el estrato
    else if (fx < p1 && hrand(id ^ 0x5Au) > 0.35) { lv -= 2; joint = true; }   // junta vertical (no en todas)
    else if (fx < 2 * p1 && hrand(id ^ 0x5Au) > 0.35) lv += 1;
    if (!joint && c.N.value(u, v, blocks * 2, layers * 3, 41) > 1.0 - 0.3 * drip) lv -= 1;
    if (!joint && c.rnd(x + c.ox, y + c.oy, 5) > 0.94) lv += 1;
    put2(f, i, r, band(c, r, lv), id | 1u, std::min(ly, fx));
    if (joint) gapx(f, i);
  });
}

// ---------------------------------------------------------------- escaleras (superpuesta: no es continua)
void gen_stairs(GenCtx& c, Field& f) {
  const std::string dir = c.str("dir", "up"), face = c.str("face", "n");
  if (dir != "up" && dir != "down") throw Error(E_ASSET, c.where + ".dir: debe ser up o down");
  if (face != "n" && face != "s" && face != "e" && face != "w") throw Error(E_ASSET, c.where + ".face: debe ser n, s, e o w");
  const int steps = std::max(2, std::min(8, c.inum("steps", 4)));
  const int r = c.ramp("ramp", "flag"), rs_ = c.ramp("side_ramp", "wall_stone");
  const int nr = nramp(c, r);
  const double p1 = 1.0 / c.px;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    (void)x; (void)y;
    const double a = frac(u), b = frac(v);
    // t: avance hacia el lado alto (0 = extremo bajo); l: transversal
    double t, l;
    if (face == "n") { t = 1 - b; l = a; }
    else if (face == "s") { t = b; l = a; }
    else if (face == "e") { t = a; l = b; }
    else { t = 1 - a; l = b; }
    const double q = t * steps;
    const int si = std::min(steps - 1, (int)std::floor(q));
    const double sp = q - si, sl = 1.0 / steps;
    const double lo = sp * sl, hi = (1 - sp) * sl;     // distancia (en tiles) a los bordes bajo y alto del escalón
    const uint32_t id = thash((uint32_t)si, 3u, 8u, c.N.seed + 5u);
    const double lat = std::min(l, 1 - l);
    if (lat < p1) { put2(f, i, rs_, band(c, rs_, 1), id | 1u, 0); return; }     // zanca lateral
    int lv = nr / 2 + (hrand(id) > 0.6 ? 1 : 0);
    if (dir == "up") {
      lv += (si * 2 >= steps) ? 1 : 0;
      if (face == "n" && lo < sl * 0.3) lv = lo < p1 ? 0 : 1;    // contrahuella en sombra, mira al espectador
      else if (face != "n" && lo < p1) lv = 0;                     // línea de unión entre escalones
      else if (hi < p1) lv += 1;                                    // labio iluminado
    } else {
      lv -= si * (nr - 2) / std::max(1, steps - 1);              // cada escalón más hondo, más oscuro
      if (hi < p1) lv += 1;
      else if (lo < p1 * 1.2) lv = 0;
    }
    if (lat < 2 * p1) lv -= 1;
    put2(f, i, r, band(c, r, lv), id | 1u, std::min(lat, lo));
  });
}

// ---------------------------------------------------------------- puente (superpuesto, con alfa)
void gen_bridge(GenCtx& c, Field& f) {
  const std::string mat = c.str("material", "wood"), dir = c.str("dir", "h");
  if (mat != "wood" && mat != "stone") throw Error(E_ASSET, c.where + ".material: debe ser wood o stone");
  if (dir != "h" && dir != "v") throw Error(E_ASSET, c.where + ".dir: debe ser h o v");
  const double wdt = c.num("width", 0.72);
  const int planks = std::max(2, c.inum("planks", 4));
  const bool wood = mat == "wood";
  const int r = wood ? c.ramp("ramp", "wood_light") : c.ramp("ramp", "flag");
  const int rr = wood ? c.ramp("rail_ramp", "wood") : c.ramp("rail_ramp", "wall_stone");
  const int rs_ = c.ramp("shadow_ramp", "shadow");
  const double p1 = 1.0 / c.px, rt = std::max(0.1, 2.5 * p1);
  clear_field(f);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(dir == "h" ? u : v), b = frac(dir == "h" ? v : u);
    const double d = b - 0.5, hw = wdt * 0.5, ad = std::fabs(d);
    if (ad > hw) {
      if (d > 0 && d < hw + 0.07) put2(f, i, rs_, 0.5, 0, 1.0, 90);     // sombra sobre el agua
      return;
    }
    const double ed = hw - ad;                 // distancia al borde del tablero
    const int pi_ = (int)std::floor(a * planks);
    const double pfx = (a * planks - pi_) / planks;
    const uint32_t id = thash((uint32_t)pi_, 12u, 4u, c.N.seed + 41u);
    if (ed < rt) {
      // barandilla: larguero con postes
      int lv = nramp(c, rr) / 2;
      const bool post = frac(a * 2) / 2 < std::max(0.1, 2.0 * p1) * 0.5;
      if (ed < p1) lv = (d < 0 ? 3 : 0);       // borde superior claro, inferior oscuro
      else if (post) lv = 1;
      if (!wood && !post && ed >= p1 && c.rnd(x + c.ox, y + c.oy, 3) > 0.85) lv += 1;
      put2(f, i, rr, band(c, rr, lv), id | 1u, ed);
      return;
    }
    int lv = nramp(c, r) / 2 + (hrand(id) > 0.65 ? 1 : (hrand(id) < 0.25 ? -1 : 0));
    if (wood) {
      if (pfx < p1) { put2(f, i, r, band(c, r, 0), id | 1u, 0); gapx(f, i); return; }
      if (pfx < 2 * p1) lv += 1;
      if (c.N.value(u, v, 3, 6, 37) > 0.86) lv -= 1;
    } else {
      const double q = a * 2 + (std::floor(b * 4) * 0.5);
      const double fq = (q - std::floor(q)) / 2, fy = frac(b * 4) / 4;
      if (fq < p1 || fy < p1) { put2(f, i, r, band(c, r, 0), id | 1u, 0); gapx(f, i); return; }
      if (fq < 2 * p1 || fy < 2 * p1) lv += 1;
      if (c.rnd(x + c.ox, y + c.oy, 3) > 0.9) lv -= 1;
    }
    put2(f, i, r, band(c, r, lv), id | 1u, ed);
  });
}

// ---------------------------------------------------------------- campo de cultivo (tierra arada)
void gen_farmland(GenCtx& c, Field& f) {
  const std::string dir = c.str("dir", "h"), crop = c.str("crop", "none");
  if (dir != "h" && dir != "v") throw Error(E_ASSET, c.where + ".dir: debe ser h o v");
  if (crop != "none" && crop != "sprouts" && crop != "wheat" && crop != "cabbage") throw Error(E_ASSET, c.where + ".crop: none, sprouts, wheat o cabbage");
  const int rows = std::max(2, c.inum("rows", 4));
  const double wet = c.num("wet", 0.0), clods = c.num("clods", 0.3);
  const int plants = std::max(2, c.inum("plants", 4));
  const int r = c.ramp("ramp", "earth");
  const int rc = crop == "wheat" ? rampd(c, "crop_ramp", "wheat", {"#8a6a22", "#aa8630", "#c8a43e", "#e0c258", "#f2da80"})
                                  : rampd(c, "crop_ramp", "crop", {"#1f4a22", "#2f6a30", "#4a8a3c", "#72b050", "#a2d46c"});
  const int nr = nramp(c, r);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(dir == "h" ? u : v), b = frac(dir == "h" ? v : u);
    const double p = frac(b * rows);
    int lv;
    if (p < 0.2) lv = 0;                       // surco hondo
    else if (p < 0.38) lv = 1;
    else if (p < 0.6) lv = nr - 2;              // cresta iluminada
    else if (p < 0.8) lv = nr - 3;
    else lv = 1;
    if (p >= 0.38 && p < 0.6 && c.N.value(u, v, 5, 5, 53) > 0.6) lv -= 1;
    if (wet > 0 && c.N.value(u, v, 3, 3, 59) < wet * 0.7) lv -= 1;
    if (c.rnd(x + c.ox, y + c.oy, 3) < clods * 0.3) lv += (p > 0.38 && p < 0.8) ? 1 : 0;
    else if (c.rnd(x + c.ox, y + c.oy, 4) < clods * 0.15) lv -= 1;
    put2(f, i, r, band(c, r, std::max(0, lv)), 0, 1.0);
    if (crop != "none" && p > 0.34 && p < 0.66) {
      const double pa = frac(a * plants), p1 = 1.0 / c.px;
      const double wcrop = (crop == "sprouts" ? 0.9 : 1.2) * p1 * (crop == "cabbage" ? 1.6 : 1.0);
      if (std::fabs(pa - 0.5) / plants < wcrop) {
        const bool top = p < 0.5;
        const uint32_t id = thash((uint32_t)std::floor(a * plants), (uint32_t)std::floor(b * rows), 4u, c.N.seed);
        int cl = top ? 3 : 2;
        if (crop == "wheat") cl = top ? 4 : 2;
        if (crop == "cabbage") cl = (std::fabs(pa - 0.5) / plants < wcrop * 0.5) ? 4 : (top ? 3 : 2);
        if (hrand(id) > 0.85) cl -= 1;
        put2(f, i, rc, band(c, rc, cl), id | 1u, 1.0);
      }
    }
  });
}

// ---------------------------------------------------------------- tejados
void gen_roof(GenCtx& c, Field& f) {
  const std::string mat = c.str("material", "clay"), piece = c.str("piece", "surface");
  if (mat != "thatch" && mat != "clay" && mat != "slate" && mat != "shingle") throw Error(E_ASSET, c.where + ".material: debe ser thatch, clay, slate o shingle");
  if (piece != "surface" && piece != "ridge" && piece != "eave" && piece != "edge_l" && piece != "edge_r")
    throw Error(E_ASSET, c.where + ".piece: debe ser surface, ridge, eave, edge_l o edge_r");
  int r;
  if (mat == "clay") r = rampd(c, "ramp", "roof_clay", {"#5a2418", "#7e3524", "#a24a30", "#c4663e", "#e08a5a"});
  else if (mat == "slate") r = rampd(c, "ramp", "roof_slate", {"#242a32", "#363e4a", "#4b5564", "#627082", "#7f8ea2"});
  else if (mat == "shingle") r = rampd(c, "ramp", "roof_shingle", {"#3a281c", "#523a28", "#6f4e36", "#8e6848", "#ae8860"});
  else r = rampd(c, "ramp", "roof_thatch", {"#5c4619", "#7c6024", "#9e8236", "#bea652", "#dcc67c"});
  const int rt = c.ramp("trim_ramp", "wood");
  const int nr = nramp(c, r), ntr = nramp(c, rt), nrows = std::max(2, c.inum("rows", mat == "slate" ? 5 : 4));
  const int ncols = std::max(1, c.inum("cols", mat == "clay" ? 2 : (mat == "shingle" ? 3 : 2)));
  const double var = c.num("tone_var", 0.5);
  const double p1 = 1.0 / c.px, rowpx = (double)c.px / nrows;
  auto surface = [&](int x, int y, double a, double b, uint32_t& id_out, double& edge_out) -> int {
    (void)y;
    const double rv = b * nrows;
    const int ri = (int)std::floor(rv);
    const double ry = rv - ri, py = ry * rowpx;
    const int base = nr / 2;
    if (mat == "thatch") {
      const double col = c.rnd(x + c.ox, 0, 71), jag = c.rnd(x + c.ox, ri, 73);
      int lv = base + (col > 0.72 ? 1 : (col < 0.28 ? -1 : 0));
      if (py < 1.0) lv += 1;
      if (py >= rowpx - 1.0 - (jag > 0.55 ? 1.0 : 0.0)) lv = std::max(0, lv - 2);
      id_out = thash((uint32_t)ri, 1u, 2u, c.N.seed);
      edge_out = ry / nrows;
      return lv;
    }
    const double off = (ri & 1) ? 0.5 : 0.0;
    const double q = a * ncols + off;
    const int j = (int)std::floor(q);
    const double fx = q - j;
    const uint32_t id = thash((uint32_t)pmod(ri, nrows), (uint32_t)pmod(j, ncols), 6u, c.N.seed + 13u);
    id_out = id | 1u;
    int lv = base + (hrand(id) > 0.75 ? 1 : (hrand(id) < 0.25 ? -1 : 0));
    if (var <= 0) lv = base;
    double bottom = rowpx - 1.0;
    const double fxp = fx / ncols;     // en tiles desde el borde izquierdo de la pieza
    if (mat == "clay") {
      const double cur = 4.0 * (fx - 0.5) * (fx - 0.5);          // el borde inferior es una teja redondeada
      bottom = rowpx - 1.0 - 1.4 * cur * std::max(1.0, rowpx / 4.0) + 0.5;
      if (fxp < p1) lv = std::max(0, lv - 2);                      // surco entre tejas
      else if (fxp < 2 * p1) lv += 1;
    } else if (mat == "shingle") {
      if (fxp < p1) lv = std::max(0, lv - 2);
    } else {
      if (fxp < p1) lv = std::max(0, lv - 1);
    }
    if (py < 1.0) lv += 1;
    if (py >= bottom) lv = std::max(0, lv - 2);
    edge_out = std::min(ry / nrows, fxp);
    return lv;
  };
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(u), b = frac(v);
    uint32_t id = 0;
    double ed = 1;
    int lv = surface(x, y, a, b, id, ed);
    if (piece == "ridge") {
      const double d = b - 0.5;
      if (std::fabs(d) < 0.22) {
        // cumbrera: tira redondeada con piezas de remate
        int cl = nr - 2;
        if (d < -0.22 + 2.4 * p1) cl = nr - 1;
        else if (d > 0.22 - 2.8 * p1) cl = 1;
        else if (d > 0.06) cl = nr - 3;
        if (frac(a * 2) / 2 < p1) cl = std::max(0, cl - 2);
        put2(f, i, r, band(c, r, cl), id | 1u, 0.22 - std::fabs(d));
        return;
      }
      if (d >= 0.22 && d < 0.22 + 1.6 * p1) lv = std::max(0, lv - 2);   // sombra bajo la cumbrera
      if (d < 0) lv += 1;                                                  // vertiente trasera iluminada
    } else if (piece == "eave") {
      if (b > 0.72) {
        const double e = b - 0.72;
        int tl;
        if (e < p1 * 1.2) tl = 0;
        else if (e < p1 * 3.0) tl = ntr - 2;
        else if (e < 0.28 - 1.5 * p1) tl = ntr / 2;
        else tl = 0;
        put2(f, i, rt, band(c, rt, tl), id | 1u, 0.1);
        return;
      }
    } else if (piece == "edge_l" || piece == "edge_r") {
      const double e = piece == "edge_l" ? a : 1 - a;
      if (e < 0.2) {
        int tl;
        if (e < p1 || e > 0.2 - p1 * 1.4) tl = 0;
        else if (e > 0.2 - p1 * 2.6) tl = ntr - 2;
        else tl = ntr / 2 + (c.rnd(x + c.ox, y + c.oy, 3) > 0.9 ? 1 : 0);
        put2(f, i, rt, band(c, rt, tl), id | 1u, e);
        return;
      }
    }
    put2(f, i, r, band(c, r, lv), id, ed);
  });
}

// ---------------------------------------------------------------- tatami
void gen_tatami(GenCtx& c, Field& f) {
  const int r = rampd(c, "ramp", "tatami", {"#5c6a32", "#7a8a44", "#9aa85a", "#b8c476", "#d4dc98"});
  const int rb = rampd(c, "border_ramp", "tatami_border", {"#1c241a", "#2a3a26", "#3c5236", "#55704a"});
  const int mats = std::max(1, c.inum("mats", 2));
  const double p1 = 1.0 / c.px;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(u), b = frac(v);
    const double qv = b * mats;
    const int mi = (int)std::floor(qv);
    const double qa = a + ((mi & 1) ? 0.5 : 0.0);
    const int mj = (int)std::floor(qa);
    const double mx = frac(qa);
    const uint32_t id = thash((uint32_t)pmod(mi, mats), (uint32_t)pmod(mj, 2), 8u, c.N.seed + 3u);
    const double top = (qv - mi) / mats, bot = (1.0 - (qv - mi)) / mats;
    if (top < p1 || mx < p1) { put2(f, i, rb, band(c, rb, 0), id | 1u, 0); gapx(f, i); return; }   // junta entre esteras
    if (top < 3.0 * p1 && top < 0.4 / mats) { put2(f, i, rb, band(c, rb, top < 2.0 * p1 ? 2 : 1), id | 1u, 0.1); return; }   // ribete de tela
    if (bot < 2.0 * p1 && bot < 0.4 / mats) { put2(f, i, rb, band(c, rb, 1), id | 1u, 0.1); return; }
    int lv = nramp(c, r) / 2 + (hrand(id) > 0.6 ? 1 : 0);
    if ((((int)std::floor(v * c.px)) & 1) == 0 && c.N.value(u, v, 8, 8, 61) > 0.35) lv -= 1;   // trama de junco
    if (c.rnd(x + c.ox, y + c.oy, 3) > 0.9) lv += 1;
    put2(f, i, r, band(c, r, lv), id | 1u, std::min(top, mx));
  });
}

// ---------------------------------------------------------------- parqué
void gen_parquet(GenCtx& c, Field& f) {
  const std::string pat = c.str("pattern", "herringbone");
  if (pat != "herringbone" && pat != "basket") throw Error(E_ASSET, c.where + ".pattern: debe ser herringbone o basket");
  const int n = std::max(2, c.inum("n", pat == "basket" ? 2 : 4));
  const int r = c.ramp("ramp", "wood_light"), rg = c.ramp("gap_ramp", "wood");
  const double var = c.num("tone_var", 0.45);
  const double p1 = 1.0 / c.px;
  const int nr = nramp(c, r);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(u), b = frac(v);
    int lv = nr / 2;
    uint32_t id;
    double e;
    bool gap, hl;
    if (pat == "basket") {
      const int bi = (int)std::floor(a * n), bj = (int)std::floor(b * n);
      const double fx = a * n - bi, fy = b * n - bj;
      const bool horiz = ((bi + bj) & 1) == 0;
      const int slats = 3;
      const double s = (horiz ? fy : fx) * slats;
      const int si = (int)std::floor(s);
      const double sf = (s - si) / slats / n;
      id = thash((uint32_t)bi, (uint32_t)bj, (uint32_t)si, c.N.seed + 19u);
      gap = sf < p1 || (horiz ? fx : fy) / n < p1;
      hl = !gap && (sf < 2 * p1);
      e = sf;
    } else {
      // espiga: tablillas en zigzag
      const double zz = std::fabs(frac(a * n) * 2 - 1);
      const double s = b * n + zz;
      const int si = (int)std::floor(s);
      const double sf = (s - si) / (double)n;
      id = thash((uint32_t)pmod(si, n), (uint32_t)std::floor(a * n), 2u, c.N.seed + 19u);
      gap = sf < p1 * 1.1 || frac(a * n) / n < p1 * 0.3;
      hl = !gap && sf < 2.2 * p1;
      e = sf;
    }
    if (gap) { put2(f, i, rg, band(c, rg, 0), id | 1u, 0); gapx(f, i); return; }
    lv += (hrand(id) > 0.5 ? 1 : -1) * (hrand(id ^ 0x3Bu) < var ? 1 : 0);
    if (hl) lv += 1;
    if (c.rnd(x + c.ox, y + c.oy, 3) > 0.93) lv -= 1;
    put2(f, i, r, band(c, r, lv), id | 1u, e);
  });
}

// ---------------------------------------------------------------- acera con bordillo opcional
void gen_sidewalk(GenCtx& c, Field& f) {
  const std::string kerb = c.str("kerb", "none");
  if (kerb != "none" && kerb != "n" && kerb != "s" && kerb != "e" && kerb != "w") throw Error(E_ASSET, c.where + ".kerb: debe ser none, n, s, e o w");
  const int n = std::max(1, c.inum("slabs", 2));
  const double var = c.num("tone_var", 0.3), cracks = c.num("cracks", 0.15);
  const int r = c.ramp("ramp", "concrete"), rg = c.ramp("gap_ramp", "slate");
  const int rd = c.ramp("road_ramp", "asphalt");
  const int nr = nramp(c, r);
  const double p1 = 1.0 / c.px, kw = std::max(0.2, 3.5 * p1);
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double a = frac(u), b = frac(v);
    double kd = 9;    // distancia al borde de la calzada
    if (kerb == "n") kd = b; else if (kerb == "s") kd = 1 - b; else if (kerb == "w") kd = a; else if (kerb == "e") kd = 1 - a;
    if (kerb != "none") {
      if (kd < p1 * 2.0) { put2(f, i, rd, band(c, rd, 1 + (c.rnd(x + c.ox, y + c.oy, 3) > 0.7 ? 1 : 0)), 0, 1.0); return; }   // calzada
      if (kd < p1 * 3.0) { put2(f, i, rg, band(c, rg, 0), 0, 0); gapx(f, i); return; }                                        // cuneta oscura
      if (kd < kw) { put2(f, i, r, band(c, r, nr - 1 - (kd > kw - p1 ? 1 : 0)), 0x51u, 0.1); return; }                          // cara del bordillo
    }
    const double qa = a * n, qb = b * n;
    const int ia = (int)std::floor(qa), ib = (int)std::floor(qb);
    const double fx = (qa - ia) / n, fy = (qb - ib) / n;
    const uint32_t id = thash((uint32_t)pmod(ia, n), (uint32_t)pmod(ib, n), 9u, c.N.seed + 7u);
    if (fx < p1 || fy < p1) { put2(f, i, rg, band(c, rg, 1), id | 1u, 0); gapx(f, i); return; }
    int lv = nr / 2 + (hrand(id) > 0.5 ? 1 : -1) * (hrand(id ^ 0x9u) < var ? 1 : 0);
    if (fx < 2 * p1 && fy >= p1) lv += 1;
    if (c.rnd(x + c.ox, y + c.oy, 3) > 0.93) lv -= 1;
    else if (c.rnd(x + c.ox, y + c.oy, 4) > 1.0 - cracks * 0.1) lv -= 2;
    put2(f, i, r, band(c, r, lv), id | 1u, std::min(fx, fy));
  });
}

// ---------------------------------------------------------------- calcomanías (superpuestas, con alfa)
void gen_decal(GenCtx& c, Field& f) {
  const std::string kind = c.str("kind", "cracks");
  if (kind != "cracks" && kind != "puddle" && kind != "leaves" && kind != "stain" && kind != "footprints")
    throw Error(E_ASSET, c.where + ".kind: debe ser cracks, puddle, leaves, stain o footprints");
  const int count = std::max(1, c.inum("count", kind == "leaves" ? 7 : (kind == "footprints" ? 2 : 2)));
  const double size = c.num("size", 1.0), alpha_k = c.num("alpha", 1.0);
  int r;
  if (kind == "cracks") r = rampd(c, "ramp", "decal_crack", {"#161215", "#2a2428", "#4a4248", "#6a6068"});
  else if (kind == "puddle") r = rampd(c, "ramp", "decal_puddle", {"#1f3f6a", "#2e5f98", "#4a82bc", "#86b8e0", "#cfe8f6"});
  else if (kind == "leaves") r = rampd(c, "ramp", "decal_leaves", {"#5a2a16", "#8a4a1e", "#b8701f", "#d89a34", "#7a8a2e"});
  else if (kind == "stain") r = rampd(c, "ramp", "decal_stain", {"#1a140f", "#2b2118", "#3d3024", "#52432f"});
  else r = rampd(c, "ramp", "decal_prints", {"#1c150f", "#2d2318", "#44362a", "#5c4a38"});
  const int px = c.px;
  const double s = c.s();
  clear_field(f);
  auto A = [&](int a) { return std::max(1, std::min(255, (int)std::lround(a * alpha_k))); };
  if (kind == "cracks") {
    for (int k = 0; k < count; k++) {
      double x = rn(c, (uint32_t)k, 1) * px, y = rn(c, (uint32_t)k, 2) * px;
      double ang = rn(c, (uint32_t)k, 3) * 2 * kPi;
      const int len = (int)(px * (0.55 + 0.5 * rn(c, (uint32_t)k, 4)) * size);
      const int thick = std::max(1, px / 32);
      std::vector<std::array<double, 3>> branches;
      for (int st = 0; st < len; st++) {
        ang += (rn(c, (uint32_t)(k * 1000 + st), 5) - 0.5) * 0.9;
        x += std::cos(ang); y += std::sin(ang);
        for (int t = 0; t < thick; t++) {
          dot(c, f, (int)x + t, (int)y, r, 0, A(255));
          const int hx = (int)x + t + 1, hy = (int)y + 1;
          if (hx >= 0 && hy >= 0 && hx < f.w && hy < f.h && f.rid[f.at(hx, hy)] == 255) dot(c, f, hx, hy, r, 2, A(150));
        }
        if (st > len / 4 && rn(c, (uint32_t)(k * 1000 + st), 6) > 0.93) branches.push_back({x, y, ang + (rn(c, (uint32_t)(k * 1000 + st), 7) > 0.5 ? 0.9 : -0.9)});
      }
      for (size_t bi = 0; bi < branches.size() && bi < 3; bi++) {
        double bx = branches[bi][0], by = branches[bi][1], ba = branches[bi][2];
        const int bl = (int)(px * 0.22 * size);
        for (int st = 0; st < bl; st++) {
          ba += (rn(c, (uint32_t)(bi * 77 + (size_t)st), 8) - 0.5) * 0.8;
          bx += std::cos(ba); by += std::sin(ba);
          dot(c, f, (int)bx, (int)by, r, 1, A(255));
        }
      }
    }
  } else if (kind == "puddle") {
    for (int k = 0; k < count; k++) {
      const double cx = (0.25 + 0.5 * rn(c, (uint32_t)k, 1)) * px, cy = (0.3 + 0.45 * rn(c, (uint32_t)k, 2)) * px;
      const double rx = (0.16 + 0.14 * rn(c, (uint32_t)k, 3)) * px * size, ry = rx * (0.55 + 0.15 * rn(c, (uint32_t)k, 4));
      for (int y = 0; y < f.h; y++)
        for (int x = 0; x < f.w; x++) {
          const double dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry;
          const double ang = std::atan2(dy, dx);
          const double wob = 1.0 + (c.N.value((ang + kPi) / (2 * kPi), 0.5, 5, 1, 83 + (uint32_t)k) - 0.5) * 0.45;
          const double d = std::sqrt(dx * dx + dy * dy) / wob;
          if (d >= 1.0) continue;
          int lv = 2;
          if (d > 1.0 - std::max(0.12, 1.0 / std::max(2.0, rx))) lv = (dy < 0 ? 1 : 0);     // orilla
          else if (dx + dy < -0.7 && d < 0.65) lv = 3;                                      // reflejo
          if (dx < -0.25 && dy < -0.35 && d < 0.4 && s >= 1.0) lv = 4;
          put2(f, f.at(x, y), r, band(c, r, lv), 0, 1.0 - d, A(lv == 0 ? 230 : 255));
        }
    }
  } else if (kind == "leaves") {
    for (int k = 0; k < count; k++) {
      const double cx = (0.1 + 0.8 * rn(c, (uint32_t)k, 1)) * px, cy = (0.1 + 0.8 * rn(c, (uint32_t)k, 2)) * px;
      const double ang = rn(c, (uint32_t)k, 3) * kPi, lr = (1.25 + 0.5 * rn(c, (uint32_t)k, 4)) * s * size, lw = 0.75 * s * size;
      const int lv = (int)(rn(c, (uint32_t)k, 5) * 5.0);
      for (int y = 0; y < f.h; y++)
        for (int x = 0; x < f.w; x++) {
          const double dx = x + 0.5 - cx, dy = y + 0.5 - cy;
          const double along = dx * std::cos(ang) + dy * std::sin(ang), across = -dx * std::sin(ang) + dy * std::cos(ang);
          const double d = (along * along) / (lr * lr) + (across * across) / (lw * lw);
          if (d >= 1.0) continue;
          int l = lv;
          if (std::fabs(across) < 0.35 * s && std::fabs(along) < lr * 0.9) l = std::max(0, lv - 1);   // nervio
          if (d > 0.7 && across > 0) l = std::max(0, l - 1);
          put2(f, f.at(x, y), r, band(c, r, l), 0, 1.0 - d, A(255));
        }
    }
  } else if (kind == "stain") {
    for (int k = 0; k < count; k++) {
      const double cx = (0.3 + 0.4 * rn(c, (uint32_t)k, 1)) * px, cy = (0.3 + 0.4 * rn(c, (uint32_t)k, 2)) * px;
      const double rad = (0.22 + 0.12 * rn(c, (uint32_t)k, 3)) * px * size;
      for (int y = 0; y < f.h; y++)
        for (int x = 0; x < f.w; x++) {
          const double dx = x + 0.5 - cx, dy = y + 0.5 - cy;
          const double nz = c.N.fbm((x + 0.5) / px, (y + 0.5) / px, 4, 4, 2, 89 + (uint32_t)k) - 0.5;
          const double d = std::sqrt(dx * dx + dy * dy) / rad + nz * 1.1;
          if (d >= 1.0) continue;
          const int lv = d > 0.7 ? 0 : (d > 0.35 ? 1 : 2);
          put2(f, f.at(x, y), r, band(c, r, lv), 0, 1.0 - d, A(d > 0.7 ? 90 : 130));
        }
    }
  } else {
    // huellas: pares alternados a lo largo de un camino casi vertical
    const double x0 = 0.5, dxs = 0.13;
    const int steps = count * 2;
    for (int k = 0; k < steps; k++) {
      const double cy = (0.12 + 0.8 * (k + 0.5) / steps) * px;
      const double cx = (x0 + ((k & 1) ? dxs : -dxs) + (rn(c, (uint32_t)k, 1) - 0.5) * 0.04) * px;
      const double rx = 0.055 * px * size + 0.4, ry = 0.095 * px * size + 0.4;
      for (int y = 0; y < f.h; y++)
        for (int x = 0; x < f.w; x++) {
          const double dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry;
          const bool sole = dx * dx + dy * dy < 1.0 && dy > -0.2;
          const bool toe = dx * dx + (dy + 0.75) * (dy + 0.75) * 2.2 < 0.5;
          const bool heel = (dx * dx) * 1.2 + (dy - 0.95) * (dy - 0.95) * 4.0 < 0.45;
          if (sole || toe || heel) put2(f, f.at(x, y), r, band(c, r, (sole && dy > 0.2) ? 0 : 1), 0, 1.0, A(165));
        }
    }
  }
}

// ---------------------------------------------------------------- vías de tren: una pieza según la máscara (N=1, E=2, S=4, O=8)
// type 0: recta completa (arg 0 = N-S, 1 = E-O); 1: tramo de un lado al centro (arg = bit); 2: arco (arg = esquina 0 NE, 1 SE, 2 SO, 3 NO); 3: tramo corto central
struct RailPath { int type; int arg; };
void gen_rails(GenCtx& c, Field& f) {
  const int mask = std::max(0, std::min(15, c.inum("mask", 10)));
  const double gauge = c.num("gauge", 0.17);
  const int ns = std::max(2, c.inum("sleepers", 4));
  const bool bed = c.flag("bed", false);
  const int rr = c.ramp("ramp", "rail"), rw = c.ramp("sleeper_ramp", "wood"), rb = c.ramp("bed_ramp", "gravel");
  std::vector<RailPath> paths;
  const int arms = (mask & 1) + ((mask >> 1) & 1) + ((mask >> 2) & 1) + ((mask >> 3) & 1);
  const bool ns_ = (mask & 5) == 5, ew = (mask & 10) == 10;
  auto cw_corner = [](int bit) { return bit == 1 ? 0 : (bit == 2 ? 1 : (bit == 4 ? 2 : 3)); };   // brazo -> esquina con su vecino horario
  if (arms == 0) paths.push_back({3, 0});
  else if (arms == 1) paths.push_back({1, mask});
  else if (arms == 2) {
    if (ns_) paths.push_back({0, 0});
    else if (ew) paths.push_back({0, 1});
    else paths.push_back({2, mask == 3 ? 0 : (mask == 6 ? 1 : (mask == 12 ? 2 : 3))});
  } else if (arms == 3) {
    if (ns_) { paths.push_back({0, 0}); paths.push_back({2, cw_corner((mask & 2) ? 2 : 8)}); }
    else { paths.push_back({0, 1}); paths.push_back({2, cw_corner((mask & 1) ? 1 : 4)}); }
  } else { paths.push_back({0, 0}); paths.push_back({0, 1}); }
  clear_field(f);
  const double p1 = 1.0 / c.px, zone = 2.0 * p1;
  const double rw_ = std::max(0.045, 0.55 / c.px), sw = std::max(0.035, 0.5 * p1), bedw = 0.30, slw = 0.26;
  each_px(c, f, [&](int x, int y, double u, double v, size_t i) {
    const double px_ = frac(u), py_ = frac(v);
    double bd = 9, bs = 0;
    for (const RailPath& p : paths) {
      double d = 9, s = 0;
      if (p.type == 0) {
        if (p.arg == 0) { d = px_ - 0.5; s = py_; } else { d = py_ - 0.5; s = px_; }
      } else if (p.type == 1) {
        if (p.arg == 1) { if (py_ <= 0.5 + p1) { d = px_ - 0.5; s = py_; } }
        else if (p.arg == 4) { if (py_ >= 0.5 - p1) { d = px_ - 0.5; s = 1 - py_; } }
        else if (p.arg == 2) { if (px_ >= 0.5 - p1) { d = py_ - 0.5; s = 1 - px_; } }
        else { if (px_ <= 0.5 + p1) { d = py_ - 0.5; s = px_; } }
      } else if (p.type == 3) {
        if (px_ > 0.25 && px_ < 0.75) { d = py_ - 0.5; s = px_; }
      } else {
        // arco centrado en la esquina: se refleja al caso NE (esquina en (1,0))
        const double X = (p.arg == 0 || p.arg == 1) ? px_ : 1 - px_;
        const double Y = (p.arg == 0 || p.arg == 3) ? py_ : 1 - py_;
        const double dx = X - 1.0, dy = Y;
        const double rad = std::sqrt(dx * dx + dy * dy);
        const double tN = Y, tE = 1.0 - X;
        if (tN < zone && tN <= tE) { d = X - 0.5; s = Y; }
        else if (tE < zone) { d = Y - 0.5; s = 1.0 - X; }
        else { d = rad - 0.5; s = std::max(0.0, (kPi - std::atan2(dy, dx)) * 0.5); }
      }
      if (std::fabs(d) < std::fabs(bd)) { bd = d; bs = s; }
    }
    const double ad = std::fabs(bd);
    if (ad > bedw) return;
    const uint32_t pid = 0x77u;
    const double fq = frac(bs * ns);
    const bool sleeper = ad < slw && std::fabs(fq - 0.5) / ns < sw;
    if (std::fabs(ad - gauge) < rw_ * 0.5) {
      put2(f, i, rr, band(c, rr, ad < gauge ? 2 : 1), pid, 0.5);
      return;
    }
    if (sleeper) {
      int lv = nramp(c, rw) / 2 + (c.rnd(x + c.ox, y + c.oy, 3) > 0.7 ? 1 : 0);
      if (std::fabs(fq - 0.5) / ns >= sw * 0.5) lv -= 1;
      put2(f, i, rw, band(c, rw, lv), pid, 0.5);
      return;
    }
    if (bed) {
      const int lv = (int)(c.rnd(x + c.ox, y + c.oy, 9) * nramp(c, rb) * 0.7);
      put2(f, i, rb, band(c, rb, lv), pid, 0.5);
    }
  });
}

const GenDef kGens2[] = {
  {"fence", gen_fence, false, false},   {"hedge", gen_hedge, false, false},   {"cliff", gen_cliff, false, false},
  {"stairs", gen_stairs, true, false},  {"bridge", gen_bridge, true, false},  {"farmland", gen_farmland, false, false},
  {"roof", gen_roof, false, false},     {"tatami", gen_tatami, false, false}, {"parquet", gen_parquet, false, false},
  {"sidewalk", gen_sidewalk, false, false}, {"decal", gen_decal, true, false}, {"rails", gen_rails, true, false},
};

}  // namespace

const GenDef* find_gen2(const std::string& name) {
  for (const GenDef& g : kGens2) if (name == g.name) return &g;
  return nullptr;
}
std::vector<std::string> gen_names2() {
  std::vector<std::string> v;
  for (const GenDef& g : kGens2) v.push_back(g.name);
  return v;
}

// ---------------------------------------------------------------- conjunto de vías
RailSet build_rails(const TileCatalog& cat, const std::string& recipe_id, const Json& overrides, uint64_t seed, int px) {
  RailSet rs;
  rs.px = px;
  std::set<Rgb> pal;
  for (int m = 0; m < 16; m++) {
    Json ov = overrides.is_object() ? overrides : Json::object();
    ov.set("mask", m);
    const TileOut t = cat.render(recipe_id, ov, seed, px);
    rs.pieces.push_back(t.frames.at(0));
    for (const Rgb& c : t.palette) pal.insert(c);
  }
  rs.palette.assign(pal.begin(), pal.end());
  rs.atlas.w = px * 4; rs.atlas.h = px * 4;
  rs.atlas.rgba.assign((size_t)rs.atlas.w * (size_t)rs.atlas.h * 4, 0);
  for (int m = 0; m < 16; m++) blit_over(rs.atlas, rs.pieces[(size_t)m], (m % 4) * px, (m / 4) * px);
  return rs;
}

// Los bordes de cada lado deben depender solo de si ese lado tiene vía: así las piezas empalman con cualquier vecina.
std::string check_rails_edges(const RailSet& r) {
  if (r.pieces.size() != 16) return "la vía no tiene 16 piezas";
  const int px = r.px;
  static const char* names[4] = {"N", "E", "S", "O"};
  auto at = [&](const Image& im, int side, int k) {
    const int x = (side == 0 || side == 2) ? k : (side == 1 ? px - 1 : 0);
    const int y = (side == 1 || side == 3) ? k : (side == 0 ? 0 : px - 1);
    return &im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4];
  };
  for (int side = 0; side < 4; side++) {
    const int bit = 1 << side;
    int ref = -1;
    for (int m = 0; m < 16; m++) {
      const Image& im = r.pieces[(size_t)m];
      if (!(m & bit)) {
        for (int k = 0; k < px; k++)
          if (at(im, side, k)[3] != 0) return std::string("la pieza ") + std::to_string(m) + " pinta el lado " + names[side] + " sin tener vía en él";
      } else if (ref < 0) {
        ref = m;
      } else {
        const Image& im0 = r.pieces[(size_t)ref];
        for (int k = 0; k < px; k++)
          if (std::memcmp(at(im, side, k), at(im0, side, k), 4) != 0)
            return std::string("las piezas ") + std::to_string(ref) + " y " + std::to_string(m) + " no empalman en el lado " + names[side];
      }
    }
  }
  return "";
}
}  // namespace pm
