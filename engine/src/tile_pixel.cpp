// © 2026 Byleem Codex.
// Estilo "pixel" para tiles (opt-in): repinta el campo de cada generador con detalle dibujado píxel a píxel (matas,
// guijarros, biseles, grietas con labio, vetas, estratos, olas) y limpia el ruido de píxeles sueltos.
// Todo se calcula en coordenadas del dominio con envoltura: los tiles siguen sin costuras.
#include <algorithm>
#include <cmath>
#include <map>
#include "tiles_int.hpp"

namespace pm {

namespace {

constexpr double kTau = 6.283185307179586;
inline double frac(double x) { return x - std::floor(x); }
// fase del bucle redondeada: t y t+1 dan exactamente los mismos píxeles
inline double loop_phase(double t) { const double q = std::floor(t * 1e6 + 0.5); return (q - std::floor(q / 1e6) * 1e6) / 1e6; }

struct Px {
  GenCtx& c;
  Field& f;
  int W, H;
  Px(GenCtx& C, Field& F) : c(C), f(F), W(F.w), H(F.h) {}

  int n(int r) const { return (int)c.rs->ramps[(size_t)r].size(); }
  int level(size_t i) const { return std::max(0, std::min(n(f.rid[i]) - 1, (int)std::floor(f.tone[i] * n(f.rid[i])))); }
  double tone(int r, int lv) const { return (std::max(0, std::min(n(r) - 1, lv)) + 0.5) / n(r); }
  // coordenadas del dominio (periódicas) -> índice del campo
  size_t at(int X, int Y) const { return f.wrap(X - c.ox, Y - c.oy); }
  int DX(int x) const { return pmod(x + c.ox, W); }
  int DY(int y) const { return pmod(y + c.oy, H); }
  double U(int X) const { return (X + 0.5) / c.px; }
  double h(int a, int b, uint32_t salt) const { return c.N.rnd((uint32_t)a, (uint32_t)b, 2, salt + 500u); }

  void set(size_t i, int r, int lv, bool keep = false) {
    f.rid[i] = (uint8_t)r; f.tone[i] = (float)tone(r, lv); f.gap[i] = 0; f.alpha[i] = 255; f.keep[i] = keep ? 1 : 0;
  }
  void put(int X, int Y, int r, int lv, bool keep = false) { set(at(X, Y), r, lv, keep); }
  // suma niveles sin cambiar de rampa
  void add(int X, int Y, int d) {
    const size_t i = at(X, Y);
    if (f.rid[i] != 255) f.tone[i] = (float)tone(f.rid[i], level(i) + d);
  }
  void fill(int r, int lv) {
    for (size_t i = 0; i < f.rid.size(); i++) { set(i, r, lv); f.pid[i] = 0; f.edge[i] = 1; }
  }
  // manchas grandes de un nivel arriba/abajo (formas, no grano)
  void patches(int r, int base, double lo, double hi, int freq, uint32_t salt) {
    for (int y = 0; y < H; y++)
      for (int x = 0; x < W; x++) {
        const double v = c.N.fbm(U(DX(x)), U(DY(y)), freq, freq, 2, salt);
        set(f.at(x, y), r, v < lo ? base - 1 : (v > hi ? base + 1 : base));
      }
  }
  // dibujo en texto: 'H' +2, 'l' +1, 'm' 0, 'd' -1, 'D' -2, '.' vacío; (X,Y) = esquina superior izquierda
  void art(int X, int Y, int r, int base, const std::vector<const char*>& rows, bool mirror = false, bool keep = true) {
    for (int j = 0; j < (int)rows.size(); j++) {
      const int len = (int)std::string(rows[(size_t)j]).size();
      for (int i = 0; i < len; i++) {
        const char ch = rows[(size_t)j][mirror ? len - 1 - i : i];
        if (ch == '.') continue;
        const int d = ch == 'H' ? 2 : ch == 'l' ? 1 : ch == 'd' ? -1 : ch == 'D' ? -2 : 0;
        put(X + i, Y + j, r, base + d, keep);
      }
    }
  }
  // posiciones repartidas: rejilla con temblor, 'count' de ellas elegidas por hash
  template <class F>
  void scatter(int count, int step, uint32_t salt, F fn) {
    const int nx = std::max(1, W / step), ny = std::max(1, H / step);
    std::vector<std::pair<double, int>> cells;
    for (int k = 0; k < nx * ny; k++) cells.push_back({h(k % nx, k / nx, salt), k});
    std::sort(cells.begin(), cells.end());
    for (int q = 0; q < count && q < (int)cells.size(); q++) {
      const int k = cells[(size_t)q].second, i = k % nx, j = k / nx;
      const int X = i * W / nx + (int)(h(i, j, salt + 1) * (double)(W / nx));
      const int Y = j * H / ny + (int)(h(i, j, salt + 2) * (double)(H / ny));
      fn(X, Y, (uint32_t)(h(i, j, salt + 3) * 65535.0));
    }
  }
  int per_tile(double k) const { return (int)std::lround(k * c.N.W * c.N.H * c.s() * c.s()); }
};

// ---------------------------------------------------------------- suelos naturales
void grass(Px& p) {
  GenCtx& c = p.c;
  const int r = c.ramp("ramp", "grass"), rf = c.ramp("flower_ramp", "cloth_ochre");
  const double tufts = c.num("tufts", 16), mottle = c.num("mottle", 0.30), flowers = c.num("flowers", 0);
  const int base = std::max(1, std::min(2, p.n(r) - 2));
  p.patches(r, base, 0.36 + 0.2 * (mottle - 0.3), 2.0, 3, 11);
  // briznas cortas: pares luz/sombra repartidos entre las matas
  p.scatter(p.per_tile(3 + tufts * 0.15), 4, 601, [&](int X, int Y, uint32_t v) {
    if (v % 3 == 0) p.art(X, Y, r, p.level(p.at(X, Y)), {"d", "d"});
    else p.art(X, Y, r, p.level(p.at(X, Y)), {"l", "d"});
  });
  // matas: punta clara arriba-izquierda, base oscura abajo-derecha
  static const std::vector<const char*> tuft[3] = {
      {"H..l", "ll.l", ".dld", "..d."}, {".H.", "lll", ".d."}, {"H.", "ll", ".d"}};
  p.scatter(p.per_tile(std::min(7.0, tufts * 0.32)), 5, 41, [&](int X, int Y, uint32_t v) {
    p.art(X, Y, r, base, tuft[v % 3], (v & 8) != 0);
  });
  p.scatter((int)std::lround(flowers * c.N.W * c.N.H * 0.6), 5, 43, [&](int X, int Y, uint32_t v) {
    const int fb = std::min(3, p.n(rf) - 2);
    p.put(X, Y + 2, r, base - 1);
    if (v & 1) p.art(X - 1, Y - 1, rf, fb, {".l.", "lHm", ".d."}, false, true);
    else p.art(X, Y, rf, fb, {"Hl", "md"}, false, true);
  });
}

void pebble(Px& p, int X, int Y, int rp, int ground, uint32_t v) {
  const int b = p.n(rp) / 2;
  const int gl = p.level(p.at(X, Y + 2));
  if (v % 3 == 0) {
    p.art(X, Y, rp, b, {".Hl.", "llmd", ".dd."}, false, true);
    p.art(X, Y + 3, ground, gl, {".dd."});
  } else if (v % 3 == 1) {
    p.art(X, Y, rp, b, {"Hl.", "mmd"}, false, true);
    p.art(X, Y + 2, ground, gl, {".dd"});
  } else {
    p.art(X, Y, rp, b, {"lm"}, false, true);
    p.art(X, Y + 1, ground, gl, {"dd"});
  }
}

void dirt(Px& p) {
  GenCtx& c = p.c;
  const int r = c.ramp("ramp", "earth"), rl = c.ramp("litter_ramp", "leaf_autumn"), rp = c.ramp("pebble_ramp", "gravel");
  const double pebbles = c.num("pebbles", 5), litter = c.num("litter", 0), wet = c.num("wet", 0), ruts = c.num("ruts", 0);
  const int base = std::max(1, std::min(2, p.n(r) - 2));
  p.patches(r, base, 0.37, 0.66, 4, 21);
  // terrones: labio claro con sombra debajo
  p.scatter(p.per_tile(9), 4, 603, [&](int X, int Y, uint32_t v) {
    const int b = p.level(p.at(X, Y));
    if (v % 3 == 0) p.art(X, Y, r, b, {"ll.", ".dd"});
    else if (v % 3 == 1) p.art(X, Y, r, b, {"l.", "d."});
    else p.art(X, Y, r, b, {"dd"});
  });
  if (ruts > 0)
    for (int y = 0; y < p.H; y++)
      for (int x = 0; x < p.W; x++) {
        const double u = p.U(p.DX(x)), v = p.U(p.DY(y));
        const double d = frac(v * 2 + (c.N.value(u, v, 3, 2, 29) - 0.5) * 0.12) - 0.5;
        const double wdt = 0.14 * ruts + 0.03;
        const size_t i = p.f.at(x, y);
        if (std::fabs(d) < wdt) p.set(i, r, d < -wdt * 0.45 ? base - 2 : base - 1);
        else if (d >= wdt && d < wdt + 0.09) p.set(i, r, base + 1);
      }
  p.scatter(p.per_tile(std::min(6.0, pebbles * 0.55)), 5, 51, [&](int X, int Y, uint32_t v) { pebble(p, X, Y, rp, r, v); });
  if (wet > 0)
    for (int y = 0; y < p.H; y++)
      for (int x = 0; x < p.W; x++) {
        auto pud = [&](int Y) { return c.N.fbm(p.U(p.DX(x)), p.U(pmod(Y, p.H)), 2, 2, 3, 71) > 1.0 - wet * 0.42; };
        const int Y = p.DY(y);
        const size_t i = p.f.at(x, y);
        if (pud(Y)) p.set(i, r, !pud(Y - 1) ? 0 : (!pud(Y + 1) ? p.n(r) - 1 : 1));
        else if (pud(Y - 1)) p.set(i, r, base + 1);
      }
  if (wet > 0)
    p.scatter(p.per_tile(3), 6, 605, [&](int X, int Y, uint32_t) {
      if (p.level(p.at(X, Y)) == 1 && p.level(p.at(X + 1, Y)) == 1) { p.put(X, Y, r, 3, true); p.put(X + 1, Y, r, 2, true); }
    });
  static const std::vector<const char*> leaf[3] = {{".Hl", "ld."}, {"Hl.", ".md"}, {".l.", "Hmd", ".d."}};
  p.scatter(p.per_tile(std::min(9.0, litter * 0.6)), 4, 53, [&](int X, int Y, uint32_t v) {
    const int lv = 1 + (int)(v % (uint32_t)std::max(1, p.n(rl) - 2));
    p.put(X + 1, Y + 2, r, base - 1);
    p.art(X, Y, rl, lv, leaf[(v >> 3) % 3], (v & 64) != 0, true);
  });
}

void sand(Px& p) {
  GenCtx& c = p.c;
  const int r = c.ramp("ramp", "sand");
  const int ripples = std::max(1, c.inum("ripples", 3)), slope = c.inum("slope", 1);
  const double speck = c.num("speckle", 0.12), contrast = c.num("contrast", 0.28);
  const int base = std::max(1, std::min(2, p.n(r) - 2));
  auto phase = [&](int X, int Y) {
    const double u = p.U(pmod(X, p.W)), v = p.U(pmod(Y, p.H));
    return frac(slope * u + ripples * v + (c.N.fbm(u, v, 2, 2, 3, 61) - 0.5) * 0.55);
  };
  for (int y = 0; y < p.H; y++)
    for (int x = 0; x < p.W; x++) {
      const int X = p.DX(x), Y = p.DY(y);
      const double ph = phase(X, Y), up = phase(X, Y - 1);
      // cresta clara de 1 px y su sombra debajo; se interrumpe a trozos
      const bool cut = c.N.value(p.U(X), p.U(Y), 4, 4, 63) < 0.56 - contrast;
      int lv = base;
      if (!cut && ph < up) lv = base + 1;
      else if (!cut && phase(X, Y - 2) < up) lv = base - 1;
      p.set(p.f.at(x, y), r, lv);
    }
  p.scatter(p.per_tile(speck * 30), 4, 607, [&](int X, int Y, uint32_t v) {
    const int b = p.level(p.at(X, Y));
    if (v % 4 == 0) p.art(X, Y, r, b, {"Hl", "dd"}, false, true);
    else p.art(X, Y, r, b, {"l", "d"});
  });
}

void snow(Px& p) {
  GenCtx& c = p.c;
  const int r = c.ramp("ramp", "snow");
  const double drifts = c.num("drifts", 0.5), sparkle = c.num("sparkle", 0.5);
  const int base = p.n(r) - 2;
  auto drift = [&](int X, int Y) {
    return c.N.fbm(p.U(pmod(X, p.W)), p.U(pmod(Y, p.H)), 2, 2, 2, 81) < 0.30 + 0.28 * drifts;
  };
  for (int y = 0; y < p.H; y++)
    for (int x = 0; x < p.W; x++) {
      const int X = p.DX(x), Y = p.DY(y);
      int lv = base;
      if (drift(X, Y)) lv = !drift(X, Y + 1) ? base - 2 : (!drift(X, Y + 2) ? base - 1 : base);
      else if (drift(X, Y + 1) || drift(X - 1, Y)) lv = base + 1;
      p.set(p.f.at(x, y), r, lv);
    }
  p.scatter(p.per_tile(5), 5, 609, [&](int X, int Y, uint32_t v) {
    p.art(X, Y, r, p.level(p.at(X, Y)), (v & 1) ? std::vector<const char*>{"ll", ".d"} : std::vector<const char*>{"dd"});
  });
  p.scatter(p.per_tile(sparkle * 3), 6, 611, [&](int X, int Y, uint32_t) { p.put(X, Y, r, p.n(r) - 1, true); });
}

// ---------------------------------------------------------------- piezas (piedra, ladrillo, tabla, baldosa...)
// Aplana cada pieza a su franja y le da relieve: canto superior/izquierdo iluminado, inferior/derecho en sombra.
struct PieceOpt {
  bool round = false;     // redondea las esquinas (adoquines)
  bool flat = true;       // quita el grano interior
  double pits = 0.05;     // grietas cortas con labio claro
  bool side = true;       // bisel también a izquierda/derecha
};
void pieces(Px& p, const PieceOpt& o) {
  Field& f = p.f;
  std::map<std::pair<uint32_t, int>, std::map<int, int>> hist;
  std::vector<int> lv(f.rid.size(), 0);
  for (size_t i = 0; i < f.rid.size(); i++) {
    if (f.rid[i] == 255) continue;
    lv[i] = p.level(i);
    if (f.gap[i] <= 0.5f && f.pid[i]) hist[{f.pid[i], f.rid[i]}][lv[i]]++;
  }
  std::map<std::pair<uint32_t, int>, std::pair<int, int>> base;   // nivel dominante y tamaño
  for (const auto& kv : hist) {
    int best = 0, cnt = -1, total = 0;
    for (const auto& l : kv.second) { total += l.second; if (l.second > cnt) { cnt = l.second; best = l.first; } }
    base[kv.first] = {best, total};
  }
  const std::vector<float> gap = f.gap;
  const std::vector<uint32_t> pid = f.pid;
  auto joint = [&](int x, int y, size_t i) {
    const size_t j = f.wrap(x, y);
    return gap[j] > 0.5f || pid[j] != pid[i] || f.rid[j] == 255;
  };
  std::vector<uint8_t> clip(f.rid.size(), 0);
  for (int y = 0; y < p.H; y++)
    for (int x = 0; x < p.W; x++) {
      const size_t i = f.at(x, y);
      if (f.rid[i] == 255 || gap[i] > 0.5f || !pid[i]) continue;
      const int n = p.n(f.rid[i]);
      const auto& bt = base[{pid[i], f.rid[i]}];
      if (lv[i] == 0 && o.flat) { f.keep[i] = 1; continue; }   // clavos
      int b = o.flat ? std::max(n > 3 ? 2 : 1, std::min(n - 2, bt.first)) : lv[i];
      const bool t = joint(x, y - 1, i), d = joint(x, y + 1, i), l = o.side && joint(x - 1, y, i), r = o.side && joint(x + 1, y, i);
      if (o.round && bt.second >= 14 && ((t && (l || r)) || (d && (l || r)))) { clip[i] = 1; continue; }
      int out = b;
      if (t && !d) out = b + 1;
      else if (d && !t) out = b - 1;
      if (l && !d) out = t ? std::min(n - 1, b + 2) : b + 1;
      else if (r && !t) out = d ? b - 2 : b - 1;
      f.tone[i] = (float)p.tone(f.rid[i], out);
    }
  for (size_t i = 0; i < f.rid.size(); i++)
    if (clip[i]) {
      for (size_t j : {f.wrap((int)(i % (size_t)p.W), (int)(i / (size_t)p.W) - 1), f.wrap((int)(i % (size_t)p.W) - 1, (int)(i / (size_t)p.W)),
                       f.wrap((int)(i % (size_t)p.W) + 1, (int)(i / (size_t)p.W)), f.wrap((int)(i % (size_t)p.W), (int)(i / (size_t)p.W) + 1)})
        if (gap[j] > 0.5f) { f.rid[i] = f.rid[j]; f.tone[i] = f.tone[j]; f.gap[i] = 1; break; }   // gap: copia original
    }
  if (o.pits <= 0) return;
  // grietas/picaduras dentro de la cara de la pieza, con labio claro debajo
  auto inner = [&](int X, int Y, uint32_t id) {
    for (int dy = -1; dy <= 1; dy++)
      for (int dx = -1; dx <= 1; dx++) {
        const size_t j = p.at(X + dx, Y + dy);
        if (f.pid[j] != id || f.gap[j] > 0.5f) return false;
      }
    return true;
  };
  p.scatter((int)std::lround(o.pits * p.W * p.H / 4.0), 4, 613, [&](int X, int Y, uint32_t v) {
    const size_t i = p.at(X, Y);
    const uint32_t id = f.pid[i];
    if (!id || !inner(X, Y, id) || !inner(X + 1, Y + (int)(v & 1), id)) return;
    p.add(X, Y, -1);
    p.add(X + 1, Y + (int)(v & 1), -1);
    if (inner(X, Y + 1, id)) p.add(X, Y + 1, 1);
  });
}

// Adoquines, losas y grava dibujados en hileras: piedras redondeadas de tamaño legible a 16 px, separadas por 1 px de junta,
// canto superior claro y base oscura.
void stones(Px& p, int r, int rg, int base, int rowh, int wmin, int wvar, bool speck) {
  GenCtx& c = p.c;
  const int rows = std::max(1, p.H / rowh), gb = std::min(1, p.n(rg) - 1);
  p.fill(rg, gb);
  for (size_t i = 0; i < p.f.gap.size(); i++) p.f.gap[i] = 1;
  for (int j = 0; j < rows; j++) {
    const int y0 = j * p.H / rows, h = (j + 1) * p.H / rows - y0;
    int x = (int)(p.h(j, 0, 641) * wmin), used = 0;
    for (int k = 0; used < p.W; k++) {
      int w = wmin + (int)(p.h(j, k, 643) * (wvar + 1));
      if (p.W - used - w < wmin) w = p.W - used;
      const uint32_t id = thash((uint32_t)j, (uint32_t)k, 9u, c.N.seed + 51u) | 1u;
      const int t = hrand(id) > 0.72 ? 1 : (hrand(id) < 0.2 ? -1 : 0);
      const int sw = w - 1, sh = h - 1;   // la última fila y columna son junta
      for (int dy = 0; dy < sh; dy++)
        for (int dx = 0; dx < sw; dx++) {
          const bool top = dy == 0, bot = dy == sh - 1, l = dx == 0, rt = dx == sw - 1;
          if (sw > 2 && sh > 2 && (top || bot) && (l || rt) && !(top && l && (id & 2))) continue;
          int lv = base + t;
          if (top) lv += 1;
          else if (bot) lv -= 1;
          if (l && !bot) lv += 1;
          else if (rt && !top) lv -= 1;
          const size_t i = p.at(x + dx, y0 + dy);
          p.set(i, r, std::max(1, lv));
          p.f.pid[i] = id;
          p.f.edge[i] = (float)std::min(std::min(dx, sw - 1 - dx), std::min(dy, sh - 1 - dy)) / (float)c.px;
        }
      if (speck && sw >= 4 && sh >= 3 && (id >> 9) % 3 == 0) {
        p.add(x + 1 + (int)((id >> 4) % (uint32_t)(sw - 3)), y0 + sh / 2, -1);
        p.add(x + 2 + (int)((id >> 4) % (uint32_t)(sw - 3)), y0 + sh / 2, -1);
      }
      x += w; used += w;
    }
  }
}

void cobble(Px& p, const std::string& type) {
  GenCtx& c = p.c;
  if (type == "cobble") {
    const int r = c.ramp("ramp", "cobble"), rg = c.ramp("gap_ramp", "mortar");
    stones(p, r, rg, std::min(p.n(r) - 3, 2), c.px / 3, 5, 1, false);
  } else if (type == "slabs") {
    const int r = c.ramp("ramp", "flag"), rg = c.ramp("gap_ramp", "mortar");
    stones(p, r, rg, std::min(p.n(r) - 3, 2), c.px / 2 - 2 * (c.px / 16), 5, 5, true);
  } else {
    // grava: guijarros sueltos de 2 px con canto claro y sombra sobre un fondo medio
    const int r = c.ramp("ramp", "gravel");
    const int base = std::max(1, p.n(r) / 2 - 1);
    p.fill(r, base);
    static const std::vector<const char*> peb[4] = {{"Hl.", "lmD", ".D."}, {"Hl", "DD"}, {"lm", "D."}, {"l.", "D."}};
    p.scatter(p.per_tile(18), 3, 645, [&](int X, int Y, uint32_t v) { p.art(X, Y, r, base + 1, peb[v % 4]); });
  }
}

// vetas de madera: trazos largos oscuros con su borde claro, a lo largo de la tabla
void grain_lines(Px& p, bool horiz, double amount) {
  GenCtx& c = p.c;
  Field& f = p.f;
  p.scatter(p.per_tile(3.0 + amount * 30), 4, 615, [&](int X, int Y, uint32_t v) {
    const int len = 2 + (int)(v % 4);
    const uint32_t id = f.pid[p.at(X, Y)];
    if (!id) return;
    for (int k = 0; k < len; k++) {
      const int x = X + (horiz ? k : 0), y = Y + (horiz ? 0 : k);
      const int lx = x + (horiz ? 0 : 1), ly = y + (horiz ? 1 : 0);
      const size_t i = p.at(x, y), j = p.at(lx, ly);
      if (f.pid[i] != id || f.gap[i] > 0.5f || f.keep[i]) break;
      p.add(x, y, -1);
      if ((v & 16) && k < len - 1 && f.pid[j] == id && f.gap[j] <= 0.5f) p.add(lx, ly, 1);
    }
  });
  (void)c;
}

// ---------------------------------------------------------------- líquidos
void water(Px& p) {
  GenCtx& c = p.c;
  const int r = c.ramp("ramp", "water"), rf = c.ramp("foam_ramp", "foam");
  const double sparkle = c.num("sparkle", 0.5), ripple = c.num("ripple", 0.5), flow = std::max(1.0, std::round(c.num("flow", 1.0)));
  const double ph = loop_phase(c.t), ca = std::cos(kTau * ph), sa = std::sin(kTau * ph);
  const int base = std::min(2, p.n(r) - 2);
  for (int y = 0; y < p.H; y++)
    for (int x = 0; x < p.W; x++) {
      const double u = p.U(p.DX(x)), v = p.U(p.DY(y));
      const double w = c.N.fbm(u + 0.06 * ca, v + 0.06 * sa, 2, 3, 2, 101);
      p.set(p.f.at(x, y), r, w < 0.30 ? base - 1 : base);
    }
  // olas: media luna clara con sombra debajo, meciéndose
  p.scatter(p.per_tile(1.5 + ripple * 2), 6, 617, [&](int X, int Y, uint32_t v) {
    const double a = kTau * ((double)(((uint32_t)std::lround(ph * flow * 1000.0) + v * 10u) % 1000u) / 1000.0);
    const int sx = (int)std::lround(std::sin(a) * 1.4);
    const bool big = std::cos(a) > -0.2;
    const int b = base;
    if (big) {
      p.art(X + sx, Y, r, b, {".ll.", "l..l"});
      p.art(X + sx + 1, Y + 1, r, b, {"dd"});
    } else p.art(X + sx + 1, Y, r, b, {"lll"});
  });
  // destellos de espuma que aparecen y se apagan
  p.scatter(p.per_tile(sparkle * 4), 5, 17, [&](int X, int Y, uint32_t v) {
    const double fr = (double)(((uint32_t)std::lround(ph * 1000.0) + v) % 1000u) / 1000.0;
    if (fr >= 0.4) return;
    if (fr < 0.14 || fr > 0.27) p.put(X + 1, Y, rf, 0, true);
    else p.art(X, Y, rf, 0, {"mll"}, false, true);
  });
}

void lava(Px& p) {
  GenCtx& c = p.c;
  const int r = c.ramp("ramp", "lava"), rc = c.ramp("crust_ramp", "lava_crust");
  const double crust = c.num("crust", 0.50), glow = c.num("glow", 0.5);
  const double ph = loop_phase(c.t), ca = std::cos(kTau * ph), sa = std::sin(kTau * ph);
  auto m = [&](int X, int Y) {
    const double u = p.U(pmod(X, p.W)), v = p.U(pmod(Y, p.H));
    return c.N.fbm(u + 0.08 * ca, v + 0.08 * sa, 3, 3, 2, 111) * 0.8 + c.N.fbm(u - 0.05 * sa, v + 0.05 * ca, 4, 4, 2, 113) * 0.2;
  };
  for (int y = 0; y < p.H; y++)
    for (int x = 0; x < p.W; x++) {
      const int X = p.DX(x), Y = p.DY(y);
      const double q = m(X, Y);
      const size_t i = p.f.at(x, y);
      if (q < crust) {
        // placa: canto superior iluminado por el magma, inferior al rojo
        if (m(X, Y + 1) >= crust) p.set(i, r, 1);
        else if (m(X, Y - 1) >= crust || m(X - 1, Y) >= crust) p.set(i, rc, p.n(rc) - 1);
        else p.set(i, rc, q < crust - 0.09 ? 1 : 2);
      } else {
        const double k = (q - crust) / (1.0 - crust) * glow * 5.0;
        p.set(i, r, k < 0.3 ? 2 : (k < 0.95 ? 3 : 4));
      }
    }
  p.scatter(p.per_tile(3), 6, 619, [&](int X, int Y, uint32_t v) {
    if ((((uint32_t)std::lround(ph * 100.0) + v) % 100u) < 50u && p.f.rid[p.at(X, Y)] == r) p.art(X, Y, r, 3, {"lH", ".m"}, false, true);
    else if (p.f.rid[p.at(X, Y)] == rc) p.art(X, Y, rc, 2, {"dd", ".l"});
  });
}

// ---------------------------------------------------------------- acantilado: hileras de bloques irregulares con cornisas
void cliff(Px& p) {
  GenCtx& c = p.c;
  const int layers = std::max(2, c.inum("layers", 3) - 1), blocks = std::max(1, c.inum("blocks", 3) - 1);
  const double drip = c.num("drip", 0.4);
  const int r = c.ramp("ramp", "earth");
  const int n = p.n(r), base = std::max(1, std::min(n - 2, (int)std::floor(c.num("tone", 0.5) * n)));
  auto edgeY = [&](int k, int X) {   // línea ondulada de cada cornisa (en píxeles)
    const double u = p.U(pmod(X, p.W));
    return (int)std::lround((double)k * p.H / c.N.H / layers + (c.N.value(u, 0.5, 4, 1, 41 + (uint32_t)pmod(k, layers * c.N.H)) - 0.5) * 2.4 * c.s());
  };
  for (int x = 0; x < p.W; x++) {
    const int X = p.DX(x);
    for (int y = 0; y < p.H; y++) {
      const int Y = p.DY(y);
      int k = -1;
      while (k + 1 <= layers * c.N.H && edgeY(k + 1, X) <= Y) k++;
      const int top = Y - edgeY(k, X), bot = edgeY(k + 1, X) - 1 - Y;
      const int kk = pmod(k, layers * c.N.H);
      const double q = (double)X / p.W * c.N.W * blocks + p.h(kk, 0, 43) + (c.N.value(p.U(X), p.U(Y), 5, 5, 45) - 0.5) * 0.2;
      const int j = pmod((int)std::floor(q), blocks * c.N.W);
      const int left = (int)std::floor((q - std::floor(q)) * p.W / (c.N.W * blocks));
      const uint32_t id = thash((uint32_t)kk, (uint32_t)j, 6u, c.N.seed + 29u) | 1u;
      int lv = base + (hrand(id) > 0.7 ? 1 : 0);
      if (top == 0) lv = base + 2;                        // labio de la cornisa
      else if (top == 1) lv = base + 1;
      else if (bot == 0) lv = 0;                          // grieta bajo el estrato
      else if (bot <= 1) lv -= 1;
      if (left == 0 && top > 0) lv = 0;                   // junta vertical
      else if (left == 1 && top > 1 && bot > 0) lv += 1;
      const size_t i = p.f.at(x, y);
      p.set(i, r, lv);
      p.f.pid[i] = id;
      p.f.edge[i] = (float)std::min(top, bot) / (float)c.px;
    }
  }
  // fisuras diagonales con labio claro y algún saliente
  p.scatter(p.per_tile(1.0 + drip * 3), 6, 621, [&](int X, int Y, uint32_t v) {
    if (v % 3 == 0) p.art(X, Y, r, p.level(p.at(X, Y)), {"ll.", "mdd", ".DD"});
    else if (v % 3 == 1) p.art(X, Y, r, p.level(p.at(X, Y)), {"Dl..", ".Dl.", "..d."});
    else p.art(X, Y, r, p.level(p.at(X, Y)), {"Dl", "Dl", ".d"});
  });
}

// ---------------------------------------------------------------- tejados
void roof(Px& p) {
  GenCtx& c = p.c;
  const std::string mat = c.str("material", "clay"), piece = c.str("piece", "surface");
  const int nrows = std::max(2, std::min(c.inum("rows", 4), mat == "clay" ? 3 : 4) * (c.px / 16));
  c.used.insert("rows");
  const int ncols = std::max(1, std::min(c.inum("cols", 2), mat == "clay" ? 3 : 2) * (c.px / 16));
  Field& f = p.f;
  // la superficie usa la rampa del material; los remates (rampa de madera) se conservan como están
  const int rt = c.ramp("trim_ramp", "wood");
  int r = -1;
  for (size_t i = 0; i < f.rid.size() && r < 0; i++)
    if (f.rid[i] != rt) r = f.rid[i];
  if (r < 0) return;
  const int n = p.n(r), base = n / 2;
  const std::vector<uint8_t> rid = f.rid;
  for (int y = 0; y < p.H; y++)
    for (int x = 0; x < p.W; x++) {
      const size_t i = f.at(x, y);
      const double a = frac((x + c.ox + 0.5) / c.px), b = frac((y + c.oy + 0.5) / c.px);
      if (rid[i] == rt) continue;
      if (piece == "ridge" && std::fabs(b - 0.5) < 0.24) continue;
      const int X = p.DX(x), Y = p.DY(y);
      const double rowh = (double)c.px / nrows;
      int lv = base;
      if (mat == "thatch") {
        // haces de paja: mechones verticales de 2-3 px con puntas desiguales que sombrean la hilera de abajo
        const int ri = (int)std::floor((Y + 0.5) / rowh), rr = pmod(ri, nrows);
        const int top = (int)std::ceil(ri * rowh - 0.5), end = (int)std::ceil((ri + 1) * rowh - 0.5) - 1;
        const int strand = (int)(p.h(X, rr, 71) * 4.0);
        const int jag = p.h(X, rr, 73) > 0.55 ? 1 : 0;
        const int t = Y - top, e = end - jag - Y;
        lv = strand == 0 ? base - 1 : (strand == 3 ? base + 1 : base);
        if (t == 0) lv = base - 2;
        else if (e < 0) lv = base - 2;
        else if (e == 0) lv = std::min(n - 1, lv + 1);
      } else {
        const int cw = std::max(2, c.px / ncols);
        const int ri = (int)std::floor((Y + 0.5) / rowh);
        const int shift = pmod(ri, 2) ? cw / 2 : 0;
        const int fx = pmod(X + shift, cw);
        const int top = (int)std::ceil(ri * rowh - 0.5), end = (int)std::ceil((ri + 1) * rowh - 0.5) - 1;
        const uint32_t id = thash((uint32_t)pmod(ri, nrows), (uint32_t)pmod((X + shift) / cw, std::max(1, p.W / cw)), 6u, c.N.seed + 13u);
        const int tint = hrand(id) > 0.9 ? 1 : (hrand(id) < 0.1 ? -1 : 0);
        const int t = Y - top, e = end - Y;
        const bool corner = fx == 0 || fx == cw - 1;
        lv = base + tint;
        if (t == 0) lv = base - 2;                                     // sombra de la hilera de arriba
        else if (mat == "clay") {                                      // media caña redondeada
          if (fx == 0) lv = base - 2;
          else if (fx <= 2) lv += 1;
          else if (fx >= cw - 2) lv -= 1;
          if (e == 0) lv = corner || fx == 1 ? base - 2 : std::min(n - 1, base + 1 + tint);
        } else {
          if (fx == 0) lv = base - 2;
          else if (e == 0) lv = base + 1 + tint;                       // filo claro del canto
          if (mat == "slate" && e == 0 && (fx == 1 || fx == cw - 1)) lv = base - 2;   // canto redondeado
          if (mat == "shingle" && fx == cw / 2 && t == 2) lv -= 1;      // veta
        }
        f.pid[i] = id | 1u;
      }
      if (piece == "ridge" && b >= 0.74 && b < 0.86) lv -= 2;
      if (piece == "ridge" && b < 0.5) lv += 1;
      (void)a;
      p.set(i, r, lv);
    }
}

// ---------------------------------------------------------------- seto: hojas en racimos
void hedge(Px& p) {
  GenCtx& c = p.c;
  const double berries = c.num("berries", 0);
  Field& f = p.f;
  int r = -1;
  for (size_t i = 0; i < f.rid.size() && r < 0; i++)
    if (f.gap[i] > 0.5f) r = f.rid[i];
  if (r < 0) r = f.rid[0];
  p.patches(r, 1, 0.40, 0.66, 3, 7);
  static const std::vector<const char*> leaf[3] = {{".Hl.", "Hllm", ".md."}, {"lH.", "mld", ".d."}, {".l", "ld", "d."}};
  p.scatter(p.per_tile(22), 3, 623, [&](int X, int Y, uint32_t v) {
    const int b = std::min(2, p.level(p.at(X + 1, Y + 1)) + 1);
    p.art(X, Y + 2, r, b - 1, {".D"});
    p.art(X, Y, r, b, leaf[v % 3], (v & 8) != 0);
  });
  if (berries > 0) {
    const int rb = c.ramp("berry_ramp", "cloth_red");
    p.scatter(p.per_tile(berries * 14), 4, 625, [&](int X, int Y, uint32_t) {
      p.art(X, Y, rb, std::min(3, p.n(rb) - 2), {"Hl", "md"}, false, true);
    });
  }
}

// ---------------------------------------------------------------- rocas y escombros (con alfa)
struct Stone { double cx, cy, rx, ry; };
void boulder(Px& p, const Stone& s, int r, double rough, uint32_t salt) {
  GenCtx& c = p.c;
  Field& f = p.f;
  const int n = p.n(r);
  const double px = c.px;
  auto inside = [&](int x, int y) {
    const double nx = ((x + 0.5) / px - s.cx) / s.rx, ny = ((y + 0.5) / px - s.cy) / s.ry;
    const double ang = std::atan2(ny, nx);
    const double rr = 1.0 + (c.N.value((ang + 3.141592653589793) / kTau, 0.5, 7, 1, salt) - 0.5) * rough * 2.4;
    return std::sqrt(nx * nx + ny * ny) < rr && !(ny > 0.78);   // base plana
  };
  for (int y = 0; y < p.H; y++)
    for (int x = 0; x < p.W; x++) {
      if (!inside(x, y)) continue;
      const double nx = ((x + 0.5) / px - s.cx) / s.rx, ny = ((y + 0.5) / px - s.cy) / s.ry;
      // tres caras planas: arriba, frente izquierdo y frente derecho, con la arista quebrada
      const double j = (c.N.value((x + 0.5) / px, (y + 0.5) / px, 6, 6, salt + 3) - 0.5) * 0.45;
      int lv;
      if (ny + nx * 0.35 + j < -0.18) lv = n - 2;
      else if (nx - ny * 0.25 + j < 0.12) lv = n - 3;
      else lv = std::max(1, n - 4);
      const bool t = !inside(x, y - 1), l = !inside(x - 1, y), d = !inside(x, y + 1), rt = !inside(x + 1, y);
      if (t || l) lv += 1;
      if (d || rt) lv = 0;
      const size_t i = f.at(x, y);
      p.set(i, r, lv);
      f.edge[i] = (float)std::max(0.0, 1.0 - (nx * nx + ny * ny));
    }
  // grietas con labio
  const int cx = (int)(s.cx * px), cy = (int)(s.cy * px);
  if (s.rx * px >= 4) {
    const int k = (int)(p.h(cx, cy, salt) * 3) - 1;
    for (int q = 0; q < (int)(s.ry * px * 0.9); q++) {
      const int x = cx + k + (q + 1) / 2, y = cy - 1 + q;
      if (!inside(x + 1, y + 1) || !inside(x - 1, y - 1)) break;
      p.put(x, y, r, 1);
      p.put(x + 1, y, r, n - 2);
    }
  }
}

void rock(Px& p, bool rubble) {
  GenCtx& c = p.c;
  Field& f = p.f;
  const int r = c.ramp("ramp", rubble ? "wall_stone" : "stone"), rs = c.ramp("shadow_ramp", "shadow");
  std::vector<Stone> st;
  if (rubble) {
    const int count = std::max(1, c.inum("count", 7));
    const double size = c.num("size", 0.15);
    for (int k = 0; k < count; k++) {
      const double big = k < 2 ? 1.0 : 0.5 + 0.35 * c.N.rnd((uint32_t)k, 4, 0, 61);
      const double cx = 0.16 + 0.68 * c.N.rnd((uint32_t)k, 1, 0, 61), cy = 0.3 + 0.55 * c.N.rnd((uint32_t)k, 2, 0, 61);
      const double rx = size * big * (0.85 + 0.45 * c.N.rnd((uint32_t)k, 5, 0, 61));
      st.push_back({cx, cy, rx, rx * 0.75});
    }
    std::sort(st.begin(), st.end(), [](const Stone& a, const Stone& b) { return a.cy < b.cy; });
  } else {
    const double size = c.num("size", 0.78);
    const int lumps = std::max(1, std::min(3, c.inum("lumps", 1)));
    if (lumps == 1) st.push_back({0.5, 0.56, size * 0.5, size * 0.42});
    else {
      if (lumps == 3) st.push_back({0.52, 0.40, size * 0.25, size * 0.22});
      st.push_back({0.39, 0.55, size * 0.39, size * 0.34});
      st.push_back({0.66, 0.64, size * 0.31, size * 0.28});
    }
  }
  const double rough = rubble ? 0.2 : c.num("rough", 0.18);
  for (size_t i = 0; i < f.rid.size(); i++) { f.rid[i] = 255; f.alpha[i] = 0; f.tone[i] = 0.5f; f.gap[i] = 0; f.keep[i] = 0; }
  for (const Stone& s : st)
    for (int y = 0; y < p.H; y++)
      for (int x = 0; x < p.W; x++) {
        const double u = ((x + 0.5) / c.px - s.cx - 0.04) / (s.rx * 1.1), v = ((y + 0.5) / c.px - s.cy - s.ry * 0.55) / (s.ry * 0.6);
        const size_t i = f.at(x, y);
        if (u * u + v * v < 1.0 && f.rid[i] == 255) { f.rid[i] = (uint8_t)rs; f.alpha[i] = 100; }
      }
  for (size_t k = 0; k < st.size(); k++) boulder(p, st[k], r, rough, 71u + (uint32_t)k);
}

}  // namespace

void pixel_repaint(GenCtx& c, Field& f, const std::string& type) {
  Px p(c, f);
  if (type == "grass") grass(p);
  else if (type == "dirt") dirt(p);
  else if (type == "sand") sand(p);
  else if (type == "snow") snow(p);
  else if (type == "water") water(p);
  else if (type == "lava") lava(p);
  else if (type == "cliff") cliff(p);
  else if (type == "roof") roof(p);
  else if (type == "hedge") hedge(p);
  else if (type == "rock") rock(p, false);
  else if (type == "rubble") rock(p, true);
  else if (type == "cobble" || type == "slabs" || type == "gravel") cobble(p, type);
  else if (type == "cave_rock") pieces(p, {false, true, 0.09, true});
  else if (type == "bricks") pieces(p, {false, true, 0.05, true});
  else if (type == "tiles") pieces(p, {false, true, 0.025, true});
  else if (type == "sidewalk") pieces(p, {false, true, 0.03, true});
  else if (type == "stairs" || type == "bridge" || type == "fence" || type == "parquet") {
    pieces(p, {false, false, type == "stairs" || type == "bridge" ? 0.04 : 0.0, false});
    const std::string dir = type == "bridge" ? c.str("dir", "h") : "";
    if (type == "fence") grain_lines(p, c.str("style", "logs") == "rails", c.num("grain", 0.5) * 0.3);
    else if (type == "parquet") grain_lines(p, true, 0.1);
    else if (type == "bridge" && c.str("material", "wood") == "wood") grain_lines(p, dir == "v", 0.15);
  } else if (type == "planks") {
    const bool horiz = c.str("dir", "h") == "h";
    pieces(p, {false, true, 0.0, false});
    grain_lines(p, horiz, c.num("grain", 0.12));
  } else if (type == "flat") {
    // tapas de muro y colores planos: sillares grandes apenas marcados con picaduras
    const int r = c.ramp("ramp", "cave_rock");
    const int base = std::max(1, std::min(p.n(r) - 2, (int)std::floor(c.num("tone", 0.3) * p.n(r))));
    p.fill(r, base);
    for (int y = 0; y < p.H; y++)
      for (int x = 0; x < p.W; x++) {
        const int X = p.DX(x), Y = p.DY(y), half = c.px / 2;
        const int sx = pmod(X + ((Y / half) & 1) * half / 2, half), sy = Y % half;
        if (sy == half - 1 || sx == half - 1) p.set(p.f.at(x, y), r, base - 1);
        else if (sy == 0 || sx == 0) p.set(p.f.at(x, y), r, base + 1);
      }
    p.scatter(p.per_tile(c.num("speckle", 0.1) * 30), 5, 627, [&](int X, int Y, uint32_t) { p.art(X, Y, r, base, {"d.", ".l"}); });
  } else if (type == "farmland") {
    const int r = c.ramp("ramp", "earth");
    const bool horiz = c.str("dir", "h") == "h";
    p.scatter(p.per_tile(12), 4, 629, [&](int X, int Y, uint32_t v) {
      const size_t i = p.at(X, Y), j = p.at(X + (horiz ? 1 : 0), Y + (horiz ? 0 : 1));
      if (p.f.rid[i] != r || p.f.rid[j] != r) return;
      const int b = p.level(i);
      if (v & 1) p.art(X, Y, r, b, {"ll", "dd"});
      else p.art(X, Y, r, b, {"Hl", "DD"});
    });
  } else if (type == "road") {
    const int r = c.ramp("ramp", "asphalt");
    p.scatter(p.per_tile(8), 4, 631, [&](int X, int Y, uint32_t v) {
      if (p.f.rid[p.at(X, Y)] == r && p.f.rid[p.at(X + 1, Y + 1)] == r)
        p.art(X, Y, r, p.level(p.at(X, Y)), (v % 3) ? std::vector<const char*>{"l.", ".d"} : std::vector<const char*>{"Dl", ".D"});
    });
  }
  if (type != "carpet" && type != "rails" && type != "decal") pixel_cleanup(f, *c.rs);
}

// Un píxel sin ningún vecino (8, con envoltura) de su mismo color se funde con el color más repetido a su alrededor.
void pixel_cleanup(Field& f, const RampSet& rs) {
  const size_t n = f.rid.size();
  std::vector<int> code(n, -1);
  for (size_t i = 0; i < n; i++) {
    if (f.rid[i] == 255 || f.alpha[i] != 255) continue;
    const int m = (int)rs.ramps[f.rid[i]].size();
    code[i] = f.rid[i] * 16 + std::max(0, std::min(m - 1, (int)std::floor(f.tone[i] * m)));
  }
  const std::vector<uint8_t> rid = f.rid;
  const std::vector<float> tone = f.tone;
  for (int y = 0; y < f.h; y++)
    for (int x = 0; x < f.w; x++) {
      const size_t i = f.at(x, y);
      if (code[i] < 0 || f.keep[i] || f.gap[i] > 0.5f) continue;
      bool lone = true;
      for (int dy = -1; dy <= 1 && lone; dy++)
        for (int dx = -1; dx <= 1; dx++)
          if ((dx || dy) && code[f.wrap(x + dx, y + dy)] == code[i]) { lone = false; break; }
      if (!lone) continue;
      const size_t nb[4] = {f.wrap(x - 1, y), f.wrap(x + 1, y), f.wrap(x, y - 1), f.wrap(x, y + 1)};
      int best = -1, score = 0;
      size_t from = i;
      for (size_t j : nb) {
        if (code[j] < 0 || f.gap[j] > 0.5f) continue;
        int s = 0;
        for (size_t k : nb) s += code[k] == code[j] ? 1 : 0;
        if (s > score || (s == score && code[j] < best)) { score = s; best = code[j]; from = j; }
      }
      if (from != i) { f.rid[i] = rid[from]; f.tone[i] = tone[from]; }
    }
}

}  // namespace pm
