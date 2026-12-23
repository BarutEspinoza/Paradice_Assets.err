// © 2026 Byleem Codex.
#include "blocks.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <set>
#include "json.hpp"
#include "palette.hpp"
#include "pixelart.hpp"
#include "tiles.hpp"

namespace pm {

namespace {

constexpr int W = kBlockW, D = kBlockD, H = kBlockH, R = kRoofRise;
// grosor del muro: 0,5 m centrado en la celda
constexpr int CX0 = 6, CX1 = 18, CD0 = 4, CD1 = 12;
constexpr int N = 1, E = 2, S = 4, We = 8;   // bits de máscara

enum Key { MAIN = 0, JOINT, TRIM, GLASS, DOOR, IRON, NKEY };
struct Px { int8_t key = -1, tone = 2; };    // tono 0..4; 5 = línea de contorno
struct Ramp { Rgb c[5]; Rgb line; };

uint32_t hsh(int a, int b = 0, int c = 0) {
  uint32_t h = 2166136261u;
  for (int v : {a, b, c}) { h ^= (uint32_t)v + 0x9e3779b9u; h *= 16777619u; h ^= h >> 13; }
  return h;
}
int md(int a, int m) { return ((a % m) + m) % m; }

enum class Mat { Madera, Troncos, Piedra, Ladrillo, Adobe };
Mat mat_of(const std::string& m) {
  if (m == "madera") return Mat::Madera;
  if (m == "troncos") return Mat::Troncos;
  if (m == "piedra") return Mat::Piedra;
  if (m == "ladrillo") return Mat::Ladrillo;
  if (m == "adobe") return Mat::Adobe;
  throw Error(E_ASSET, "material de bloque desconocido: " + m);
}

// ---------------------------------------------------------------- texturas de muro
// Cara frontal: u = x (periodo 24), v = altura desde la base del nivel (periodo 18).
Px front_tex(Mat m, int u, int v) {
  u = md(u, W); v = md(v, H);
  switch (m) {
    case Mat::Madera: {
      const int b = v / 6, r = v % 6, jx = (b * 8 + 5) % W;
      if (r == 0) return {MAIN, 0};
      if (u == jx) return {MAIN, 0};
      if (u == (jx + 1) % W) return {MAIN, 3};
      if (r == 1 && (u == md(jx - 2, W) || u == (jx + 3) % W)) return {MAIN, 0};   // clavos
      if (r == 5) return {MAIN, 3};
      if (hsh(u / 3, v, 7) % 9 == 0) return {MAIN, 1};
      return {MAIN, 2};
    }
    case Mat::Troncos: {
      const int r = v % 6;
      static const int t[6] = {0, 1, 2, 3, 3, 2};
      if (r == 0) return {JOINT, 0};
      int tone = t[r];
      if ((r == 2 || r == 3) && hsh(u / 3, v, 3) % 6 == 0) tone -= 1;
      return {MAIN, (int8_t)tone};
    }
    case Mat::Piedra: {
      const int k = v / 9, r = v % 9, o = md(u + k * 6, 12);
      if (r == 0 || o == 0) return {JOINT, 1};
      int tone = 2;
      if (r == 8 || o == 1) tone += 1;
      else if (r == 1 || o == 11) tone -= 1;
      else if (hsh(u, v, 5) % 13 == 0) tone += (hsh(u, v, 6) & 1) ? 1 : -1;
      return {MAIN, (int8_t)std::max(0, std::min(4, tone))};
    }
    case Mat::Ladrillo: {
      const int k = v / 6, r = v % 6, o = md(u + k * 4, 12), id = md(u + k * 4, W) / 12;
      if (r == 0 || o == 0) return {JOINT, 2};
      int tone = 2 - (md(k + id * 2, 3) == 0 ? 1 : 0);
      if (r == 5) tone += 1;
      else if (r == 1) tone -= 1;
      return {MAIN, (int8_t)std::max(0, tone)};
    }
    case Mat::Adobe: {
      const int k = v / 9, r = v % 9, o = md(u + k * 7, 12);
      const bool corner = (r == 1 || r == 8) && (o == 1 || o == 11);
      if (r == 0 || o == 0 || corner) return {MAIN, 1};
      int tone = 2;
      if (r == 8) tone = 3;
      else if (hsh(u, v, 9) % 9 == 0) tone = (hsh(u, v, 10) & 1) ? 3 : 1;
      return {MAIN, (int8_t)tone};
    }
  }
  return {MAIN, 2};
}

// Cara superior (coronación): u a lo largo del muro (periodo 24 o 16), v a lo ancho (0 = borde norte/oeste, w-1 = sur/este).
Px top_tex(Mat m, int u, int v, int w, int period) {
  u = md(u, period);
  switch (m) {
    case Mat::Madera: {
      if (v == w / 2) return {MAIN, 2};
      if (u == 2) return {MAIN, 2};
      return {MAIN, (int8_t)(hsh(u / 4, v, 1) % 6 == 0 ? 2 : 3)};
    }
    case Mat::Troncos: {
      const int q = v * 6 / std::max(1, w);
      static const int t[6] = {2, 3, 4, 3, 3, 2};
      int tone = t[std::min(5, q)];
      if (hsh(u / 3, v, 4) % 7 == 0) tone -= 1;
      return {MAIN, (int8_t)tone};
    }
    case Mat::Piedra:
    case Mat::Ladrillo: {
      const int L = period == W ? 12 : 8;
      if (u % L == 0) return {TRIM, 2};
      return {TRIM, (int8_t)(hsh(u, v, 8) % 9 == 0 ? 2 : 3)};
    }
    case Mat::Adobe:
      return {MAIN, (int8_t)(hsh(u, v, 12) % 8 == 0 ? (hsh(u, v, 13) & 1 ? 4 : 2) : 3)};
  }
  return {MAIN, 3};
}

// ---------------------------------------------------------------- lienzo con z-buffer
struct Box { int x0, x1, d0, d1, y0, y1; };
struct Canvas {
  static constexpr int M = 2;   // margen lateral para detectar contornos
  int fh;
  std::vector<Px> px;
  std::vector<float> z;
  std::vector<uint8_t> face;    // 0 nada, 1 superior, 2 frontal, 3 pendiente
  std::vector<uint8_t> solid;   // silueta de la pieza y sus vecinos
  explicit Canvas(int h) : fh(h) {
    const size_t n = (size_t)(W + 2 * M) * (size_t)(h + 2 * M);
    px.assign(n, Px{}); z.assign(n, -1e9f); face.assign(n, 0); solid.assign(n, 0);
  }
  size_t idx(int sx, int sy) const { return (size_t)(sy + M) * (W + 2 * M) + (size_t)(sx + M); }
  bool in(int sx, int sy) const { return sx >= -M && sx < W + M && sy >= -M && sy < fh + M; }
  int row_of(double d, double y) const { return (int)std::floor(fh - D + d - y); }
  void plot(int sx, int sy, float depth, Px p, uint8_t f) {
    if (sx < 0 || sx >= W || sy < 0 || sy >= fh) return;
    const size_t i = idx(sx, sy);
    if (depth >= z[i]) { z[i] = depth; px[i] = p; face[i] = f; solid[i] = 1; }
  }
  void mark(int sx, int sy) { if (in(sx, sy)) solid[idx(sx, sy)] = 1; }
};

struct Scene {
  std::vector<Box> own, ghost;
  bool solid_at(double x, double d, double y) const {
    for (const auto* v : {&own, &ghost})
      for (const Box& b : *v)
        if (x >= b.x0 && x < b.x1 && d >= b.d0 && d < b.d1 && y >= b.y0 && y < b.y1) return true;
    return false;
  }
  void silhouettes(Canvas& c) const {
    for (const auto* v : {&own, &ghost})
      for (const Box& b : *v)
        for (int x = b.x0; x < b.x1; x++) {
          for (int d = b.d0; d < b.d1; d++) c.mark(x, c.row_of(d, b.y1));
          for (int y = b.y0; y < b.y1; y++) c.mark(x, c.row_of(b.d1, y + 1));
        }
  }
  // top(x, d, y1) y front(x, y, d1) devuelven el píxel de cada cara visible (culling exacto por vóxel)
  template <class FT, class FF>
  void draw(Canvas& c, FT top, FF front) const {
    silhouettes(c);
    for (const Box& b : own)
      for (int x = b.x0; x < b.x1; x++) {
        for (int d = b.d0; d < b.d1; d++) {
          if (solid_at(x + 0.5, d + 0.5, b.y1 + 0.5)) continue;
          const Px p = top(x, d, b.y1);
          if (p.key >= 0) c.plot(x, c.row_of(d, b.y1), (float)(d + 0.5 + b.y1), p, 1);
        }
        for (int y = b.y0; y < b.y1; y++) {
          if (solid_at(x + 0.5, b.d1 + 0.5, y + 0.5)) continue;
          const Px p = front(x, y, b.d1);
          if (p.key >= 0) c.plot(x, c.row_of(b.d1, y + 1), (float)(b.d1 + y + 0.5), p, 2);
        }
      }
  }
};

// Labio iluminado entre cara superior y frontal, sombra bajo él y contorno exterior; luego recorta a la celda.
void finish(const Canvas& c, const std::vector<Ramp>& rp, Image& out, int ox, int oy, bool outline) {
  for (int sy = 0; sy < c.fh; sy++)
    for (int sx = 0; sx < W; sx++) {
      const size_t i = c.idx(sx, sy);
      if (!c.face[i]) continue;
      Px p = c.px[i];
      if (p.key >= 0 && p.tone < 5) {
        if (c.face[i] == 1 && sy + 1 < c.fh && c.face[c.idx(sx, sy + 1)] == 2) p.tone = 4;
        else if (c.face[i] == 2 && sy > 0 && c.face[c.idx(sx, sy - 1)] == 1) p.tone = (int8_t)std::max(0, p.tone - 2);
      }
      bool edge = false;
      if (outline) {
        const int nb[4][2] = {{-1, 0}, {1, 0}, {0, -1}, {0, 1}};
        for (const auto& n : nb) {
          const int qx = sx + n[0], qy = sy + n[1];
          if (c.in(qx, qy) && !c.solid[c.idx(qx, qy)]) edge = true;
        }
      }
      const Ramp& r = rp[(size_t)p.key];
      const Rgb col = edge || p.tone >= 5 ? r.line : r.c[p.tone];
      uint8_t* q = &out.rgba[((size_t)(oy + sy) * (size_t)out.w + (size_t)(ox + sx)) * 4];
      q[0] = (uint8_t)col.v[0]; q[1] = (uint8_t)col.v[1]; q[2] = (uint8_t)col.v[2]; q[3] = 255;
    }
}

// ---------------------------------------------------------------- piezas por máscara (muro, murete, cerca, poste)
void arms(std::vector<Box>& v, int mask, int x0, int x1, int d0, int d1, int y0, int y1) {
  v.push_back({x0, x1, d0, d1, y0, y1});
  if (mask & We) v.push_back({0, x0, d0, d1, y0, y1});
  if (mask & E) v.push_back({x1, W, d0, d1, y0, y1});
  if (mask & N) v.push_back({x0, x1, 0, d0, y0, y1});
  if (mask & S) v.push_back({x0, x1, d1, D, y0, y1});
}
void neighbours(std::vector<Box>& g, int mask, int x0, int x1, int d0, int d1, int y0, int y1) {
  if (mask & We) g.push_back({-W, 0, d0, d1, y0, y1});
  if (mask & E) g.push_back({W, 2 * W, d0, d1, y0, y1});
  if (mask & N) g.push_back({x0, x1, -D, 0, y0, y1});
  if (mask & S) g.push_back({x0, x1, D, 2 * D, y0, y1});
}

void wall_frame(Canvas& c, Mat m, int mask, int height, bool above) {
  Scene s;
  arms(s.own, mask, CX0, CX1, CD0, CD1, 0, height);
  neighbours(s.ghost, mask, CX0, CX1, CD0, CD1, 0, height);
  if (height == H) {   // muro apilable: siempre hay algo debajo (suelo o bloque); encima solo en "apilado"
    arms(s.ghost, mask, CX0, CX1, CD0, CD1, -H, 0);
    if (above) { arms(s.ghost, mask, CX0, CX1, CD0, CD1, H, 2 * H); neighbours(s.ghost, mask, CX0, CX1, CD0, CD1, H, 2 * H); }
  }
  s.draw(c,
    [&](int x, int d, int) {
      const bool ns = (d < CD0 || d >= CD1) || ((mask & (N | S)) && !(mask & (E | We)));
      if (ns && x >= CX0 && x < CX1) return top_tex(m, d, x - CX0, CX1 - CX0, D);
      return top_tex(m, x, d - CD0, CD1 - CD0, W);
    },
    [&](int x, int y, int) {
      // testa de troncos en los extremos de tramos norte-sur
      if (m == Mat::Troncos && !(mask & (E | We | S)) && height == H) {
        const int r = y % 6;
        const double q = std::hypot((x - 11.5) / 2.0, r - 3.0);
        if (r == 0 || q > 3.0) return Px{JOINT, 0};
        return Px{MAIN, (int8_t)(q < 0.8 ? 1 : (q < 1.8 ? 4 : (q < 2.4 ? 3 : 1)))};
      }
      return front_tex(m, x, y + (height == H ? 0 : H - height));
    });
}

void fence_frame(Canvas& c, Mat m, int mask) {
  Scene s;
  const int ph = m == Mat::Madera || m == Mat::Troncos ? 14 : 13;
  s.own.push_back({9, 15, 6, 10, 0, ph});
  for (int y0 : {4, 10}) {
    if (mask & We) { s.own.push_back({0, 9, 7, 9, y0, y0 + 3}); s.ghost.push_back({-W, 0, 7, 9, y0, y0 + 3}); }
    if (mask & E) { s.own.push_back({15, W, 7, 9, y0, y0 + 3}); s.ghost.push_back({W, 2 * W, 7, 9, y0, y0 + 3}); }
  }
  // tramos norte-sur: un solo riel alto (los dos se solaparían en 3/4)
  if (mask & N) { s.own.push_back({11, 14, 0, 6, 9, 12}); s.ghost.push_back({11, 14, -D, 0, 9, 12}); }
  if (mask & S) { s.own.push_back({11, 14, 10, D, 9, 12}); s.ghost.push_back({11, 14, D, 2 * D, 9, 12}); }
  s.draw(c, [&](int x, int d, int y1) { return Px{MAIN, (int8_t)(y1 == ph && (x == 9 || d == 6) ? 4 : 3)}; },
         [&](int x, int y, int d1) {
           if (d1 == 10 && x >= 9 && x < 15 && y < ph) return Px{MAIN, (int8_t)(x < 11 ? 3 : (x > 12 ? 1 : 2))};
           if (m == Mat::Piedra || m == Mat::Ladrillo) return Px{TRIM, (int8_t)((y % 3 == 0) ? 1 : 2)};
           return Px{MAIN, (int8_t)((y == 4 || y == 10) ? 1 : (y == 6 || y == 12 ? 3 : 2))};
         });
}

void post_frame(Canvas& c, Mat m, bool above) {
  Scene s;
  s.own.push_back({8, 16, 5, 11, 0, H});
  s.ghost.push_back({8, 16, 5, 11, -H, 0});
  if (above) s.ghost.push_back({8, 16, 5, 11, H, 2 * H});
  s.draw(c, [&](int x, int d, int) { return top_tex(m, x, d - 5, 6, W); },
         [&](int x, int y, int) {
           Px p = front_tex(m, x + 4, y);
           if (m == Mat::Madera || m == Mat::Troncos) p = {MAIN, (int8_t)(x < 10 ? 3 : (x > 13 ? 1 : 2))};
           else if (x > 13 && p.tone > 0) p.tone--;
           if ((m == Mat::Madera || m == Mat::Troncos) && hsh(x, y / 4, 21) % 7 == 0) p.tone = 1;
           return p;
         });
}

// ---------------------------------------------------------------- puerta y ventana
Px trim_px(int tone) { return Px{TRIM, (int8_t)tone}; }

// orient: 0 S (de frente), 1 N, 2 E, 3 O. Las puertas ocupan 3 niveles (54 px); el hueco con marco mide 38 px (~2,1 m).
void door_frame(Canvas& c, Mat m, int orient, bool open) {
  constexpr int TOTAL = 3 * H, LINTEL = 38;
  Scene s;
  if (orient < 2) {
    s.own.push_back({0, W, CD0, CD1, LINTEL, TOTAL});
    s.own.push_back({0, 2, CD0, CD1, 0, LINTEL});
    s.own.push_back({W - 2, W, CD0, CD1, 0, LINTEL});
    if (!open) s.own.push_back({2, W - 2, CD0, CD1 - 2, 0, LINTEL});
    neighbours(s.ghost, E | We, CX0, CX1, CD0, CD1, -H, TOTAL);
    s.ghost.push_back({0, W, CD0, CD1, -H, 0});
    s.draw(c, [&](int x, int d, int y1) { return y1 == TOTAL ? top_tex(m, x, d - CD0, CD1 - CD0, W) : Px{DOOR, 2}; },
           [&](int x, int y, int d1) {
             if (d1 == CD1 - 2) {   // hoja cerrada
               const bool front = orient == 0;
               if (x == 2 || x == 21 || y == 35) return Px{DOOR, 0};
               if (y >= 35) return Px{DOOR, 1};
               if (front && (y == 7 || y == 8 || y == 27 || y == 28) && x < 20) return Px{IRON, (int8_t)(y == 8 || y == 28 ? 3 : 1)};
               if (!front && (y == 7 || y == 8 || y == 27 || y == 28)) return Px{DOOR, (int8_t)(y == 8 || y == 28 ? 3 : 0)};
               const int hx = front ? 18 : 5;
               if (x >= hx && x <= hx + 1 && y >= 17 && y <= 19) return Px{IRON, (int8_t)(y == 19 ? 4 : 1)};
               if ((x - 2) % 5 == 0) return Px{DOOR, 0};
               if ((x - 2) % 5 == 1) return Px{DOOR, 3};
               return Px{DOOR, (int8_t)(hsh(x, y / 5, 31) % 8 == 0 ? 1 : 2)};
             }
             if (y >= LINTEL) {
               if (y < LINTEL + 4) return trim_px(y == LINTEL ? 1 : (y == LINTEL + 3 ? 4 : 3));
               return front_tex(m, x, y);
             }
             return trim_px(x == 0 || x == W - 2 ? 3 : 2);   // jambas
           });
    if (open) {   // hoja abatida hacia el interior, pegada a la jamba izquierda (vista en escorzo)
      const int hinge = orient == 0 ? 2 : 17;
      for (int k = 0; k < 5; k++) {
        const int x = hinge + k, lift = orient == 0 ? k : 4 - k;
        for (int y = lift; y < 36 - (4 - lift) / 2; y++) {
          Px p{DOOR, (int8_t)(k == 0 ? 1 : 2)};
          if (y == lift || y >= 35 - (4 - lift) / 2 || k == (orient == 0 ? 4 : 0)) p = {DOOR, 0};
          else if (y - lift == 7 || y - lift == 27) p = {IRON, 1};
          c.plot(x, c.row_of(CD1 - 2, y + 1), 500.f, p, 3);
          c.mark(x, c.row_of(CD1 - 2, y + 1));
        }
      }
    }
  } else {   // muro norte-sur: se ve por arriba; la hoja abierta queda de frente
    const bool east = orient == 2;
    const int lx0 = east ? CX1 : CX0 - 2;
    s.own.push_back({CX0, CX1, 0, D, LINTEL, TOTAL});
    s.own.push_back({CX0, CX1, 0, 2, 0, LINTEL});
    s.own.push_back({CX0, CX1, D - 2, D, 0, LINTEL});
    if (!open) s.own.push_back({east ? CX1 - 3 : CX0 + 1, east ? CX1 - 1 : CX0 + 3, 2, D - 2, 0, LINTEL});
    s.own.push_back({lx0, lx0 + 2, 1, D - 1, LINTEL, LINTEL + 3});   // dintel saliente hacia fuera
    neighbours(s.ghost, N | S, CX0, CX1, CD0, CD1, -H, TOTAL);
    s.draw(c,
           [&](int x, int d, int y1) {
             if (y1 == TOTAL) return (d >= 1 && d < D - 1) ? trim_px(x == CX0 || x == CX1 - 1 ? 2 : 3) : top_tex(m, d, x - CX0, CX1 - CX0, D);
             return trim_px(3);
           },
           [&](int x, int y, int) { return y >= LINTEL ? (y < LINTEL + 4 ? trim_px(2) : front_tex(m, x, y)) : Px{DOOR, (int8_t)(x % 3 == 0 ? 1 : 2)}; });
    if (open) {
      const int x0 = east ? CX1 - 2 : 0, x1 = east ? W : CX0 + 2;
      for (int x = x0; x < x1; x++)
        for (int y = 0; y < 36; y++) {
          Px p{DOOR, (int8_t)((x - x0) % 4 == 0 ? 1 : 2)};
          if (x == x0 || x == x1 - 1 || y == 35 || y == 0) p = {DOOR, 0};
          else if (y == 7 || y == 27) p = {IRON, 1};
          else if (y >= 17 && y <= 19 && (east ? x == x1 - 3 : x == x0 + 2)) p = {IRON, 4};
          c.plot(x, c.row_of(4, y + 1), 400.f, p, 3);
          c.mark(x, c.row_of(4, y + 1));
        }
    }
  }
}

void window_frame(Canvas& c, Mat m, int orient, bool above) {
  Scene s;
  const int mask = orient < 2 ? (E | We) : (N | S);
  arms(s.own, mask, CX0, CX1, CD0, CD1, 0, H);
  neighbours(s.ghost, mask, CX0, CX1, CD0, CD1, 0, H);
  arms(s.ghost, mask, CX0, CX1, CD0, CD1, -H, 0);
  if (above) { arms(s.ghost, mask, CX0, CX1, CD0, CD1, H, 2 * H); neighbours(s.ghost, mask, CX0, CX1, CD0, CD1, H, 2 * H); }
  const int side = orient == 2 ? CX1 : CX0 - 2;
  if (orient >= 2) s.own.push_back({side, side + 2, 2, D - 2, 2, 5});   // alféizar visible por fuera
  s.draw(c,
         [&](int x, int d, int y1) {
           if (y1 == 5) return trim_px(3);
           return mask == (N | S) ? top_tex(m, d, x - CX0, CX1 - CX0, D) : top_tex(m, x, d - CD0, CD1 - CD0, W);
         },
         [&](int x, int y, int) {
           if (orient >= 2) return (x < CX0 || x >= CX1) ? trim_px(1) : front_tex(m, x, y);
           if (x >= 4 && x < 20 && y >= 3 && y < 17) {
             if (x == 4 || x == 19 || y == 16 || y == 3) return trim_px(y == 16 ? 3 : (y == 3 ? 4 : 2));
             if (x == 5 || y == 15) return Px{GLASS, 0};
             if (x == 11 || x == 12 || y == 9) return trim_px(x == 11 ? 3 : 1);
             const int g = x + y;
             if (orient == 0 && (g == 20 || g == 21 || g == 28)) return Px{GLASS, 4};
             return Px{GLASS, (int8_t)(y > 9 ? 1 : 2)};
           }
           if (x >= 3 && x < 21 && y >= 1 && y < 3) return trim_px(y == 2 ? 4 : 1);
           return front_tex(m, x, y);
         });
}

// ---------------------------------------------------------------- escaleras (la dirección es hacia donde suben)
void stair_frame(Canvas& c, Mat m, int orient) {   // 0 N, 1 E, 2 S, 3 O
  Scene s;
  static const int ys[4] = {4, 9, 13, 18};
  for (int i = 0; i < 4; i++) {
    if (orient == 0) s.own.push_back({2, W - 2, D - 4 * (i + 1), D - 4 * i, 0, ys[i]});
    else if (orient == 2) s.own.push_back({2, W - 2, 4 * i, 4 * (i + 1), 0, ys[i]});
    else if (orient == 1) s.own.push_back({6 * i, 6 * (i + 1), 1, D - 1, 0, ys[i]});
    else s.own.push_back({W - 6 * (i + 1), W - 6 * i, 1, D - 1, 0, ys[i]});
  }
  const bool wood = m == Mat::Madera || m == Mat::Troncos;
  s.draw(c,
         [&](int x, int d, int y1) {
           // borde del peldaño iluminado, huella y sombra al fondo
           bool nose = false, back = false;
           if (orient == 0) { nose = d % 4 == 3; back = d % 4 == 0 && y1 < H; }
           else if (orient == 2) { nose = d % 4 == 3; back = d % 4 == 0; }
           else if (orient == 1) { nose = x % 6 == 0; back = x % 6 == 5 && y1 < H; }
           else { nose = x % 6 == 5; back = x % 6 == 0 && y1 < H; }
           if (nose) return Px{MAIN, 4};
           if (back) return Px{MAIN, 1};
           if (wood) return Px{MAIN, (int8_t)(hsh(x / 4, d, 41) % 6 == 0 ? 2 : 3)};
           return Px{(int8_t)(m == Mat::Adobe ? MAIN : TRIM), (int8_t)(hsh(x, d, 42) % 8 == 0 ? 2 : 3)};
         },
         [&](int x, int y, int) {
           Px p = front_tex(m, x, y);
           if (orient == 0 && (y == 0 || y == 4 || y == 9 || y == 13)) p = {MAIN, 0};
           return p;
         });
}

// Triángulo de fachada bajo un tejado este/oeste. kind: 0 oeste (sube al este), 1 este, 2 centro, 3 lleno.
void gable_frame(Canvas& c, Mat m, int kind) {
  Scene s;
  for (int x = 0; x < W; x++) {
    int h = R;
    if (kind == 0) h = (x * R + R) / W;
    else if (kind == 1) h = ((W - 1 - x) * R + R) / W;
    else if (kind == 2) h = ((x < W / 2 ? x : W - 1 - x) * R + R) / W;
    if (h > 0) s.own.push_back({x, x + 1, CD0, CD1, 0, h});
  }
  if (kind != 1) neighbours(s.ghost, E, CX0, CX1, CD0, CD1, 0, R);
  if (kind != 0) neighbours(s.ghost, We, CX0, CX1, CD0, CD1, 0, R);
  s.ghost.push_back({0, W, CD0, CD1, -H, 0});
  s.draw(c, [&](int, int, int) { return Px{}; }, [&](int x, int y, int) { return front_tex(m, x, y); });
}

// ---------------------------------------------------------------- tejados
enum class Roof { Paja, Teja, Tablilla, Pizarra };
Roof roof_of(const std::string& m) {
  if (m == "paja") return Roof::Paja;
  if (m == "teja") return Roof::Teja;
  if (m == "tablilla") return Roof::Tablilla;
  if (m == "pizarra") return Roof::Pizarra;
  throw Error(E_ASSET, "material de tejado desconocido: " + m);
}
// a = a lo largo del alero, b = bajando por la pendiente (0 = arriba). course = alto de hilada.
Px roof_tex(Roof m, int a, int b, int period, int course, int light) {
  a = md(a, period);
  const int k = (b / course) & 1, r = b % course;
  int tone = 2 + light;
  switch (m) {
    case Roof::Paja: {
      const uint32_t h = hsh(a, b / course, 51);
      if (r == course - 1) return {MAIN, (int8_t)std::max(0, tone - ((h % 3) ? 2 : 1))};
      if (r == course - 2 && h % 3 == 0) tone -= 1;
      else if (hsh(a, b / 3, 52) % 4 == 0) tone += 1;
      else if (hsh(a, b / 3, 53) % 5 == 0) tone -= 1;
      break;
    }
    case Roof::Teja: {
      const int L = period == W ? 6 : 4, q = a % L;
      if (r == course - 1) { tone = (q == 0 || q == L - 1) ? 0 : tone - 1; break; }
      if (q == 0) tone -= 2;
      else if (q == 1) tone += 1;
      else if (q == L - 1) tone -= 1;
      if (r == course - 2 && q > 0 && q < L - 1) tone += 1;
      break;
    }
    case Roof::Tablilla:
    case Roof::Pizarra: {
      const int L = m == Roof::Pizarra ? 8 : (period == W ? 6 : 4), o = md(a + k * (L / 2), period);
      if (r == course - 1) tone -= 2;
      else if (o % L == 0) tone -= 2;
      else if (r == 0) tone -= 1;
      else if (r == course - 2) tone += 1;
      else if (hsh(o / L, b / course, 54) % 4 == 0) tone -= 1;
      break;
    }
  }
  return {MAIN, (int8_t)std::max(0, std::min(4, tone))};
}

// Tabla de remate en el borde oeste (end=1) o este (end=2) de un faldón: se pinta sobre lo ya dibujado.
void verge(Canvas& c, int end) {
  for (int k = 0; k < 3; k++) {
    const int x = end == 1 ? k : W - 1 - k;
    for (int y = 0; y < c.fh; y++)
      if (c.face[c.idx(x, y)]) c.px[c.idx(x, y)] = Px{TRIM, (int8_t)(k == 0 ? 0 : (k == 1 ? 3 : 2))};
  }
}

// frames: 0 sur, 1 norte, 2 este, 3 oeste, 4 cumbrera_eo, 5 cumbrera_ns, 6 caballete_eo, 7 caballete_ns, 8 plano
void roof_frame(Canvas& c, Roof m, int kind) {
  constexpr int T = 3;   // canto del alero
  auto height = [&](double x, double d) -> double {
    switch (kind) {
      case 0: return T + R * (D - d) / D;
      case 1: return T + R * d / D;
      case 2: return T + R * (W - x) / W;
      case 3: return T + R * x / W;
      case 4: return T + (d < D / 2 ? R * d / D : R * (D - d) / D);
      case 5: return T + (x < W / 2 ? R * x / W : R * (W - x) / W);
      default: return T;
    }
  };
  auto cap = [&](int sx, int sy, float depth, int across) {
    Px p{MAIN, (int8_t)(across <= 0 ? 4 : (across == 1 ? 3 : (across == 2 ? 2 : 0)))};
    c.plot(sx, sy, depth, p, 3);
  };
  if (kind == 6) {   // remate sobre la junta sur/norte (borde norte de la celda sur, a altura R)
    for (int x = 0; x < W; x++)
      for (int i = 0; i < 4; i++) { const int sy = c.row_of(0, T + R + 1) + i; cap(x, sy, 100.f, (x % 6 == 0 && i < 3) ? 2 : i); }
    return;
  }
  if (kind == 7) {   // remate vertical sobre la junta oeste/este (borde oeste de la celda este)
    for (int x = 0; x < 3; x++)
      for (int d = 0; d < D; d++) { const int sy = c.row_of(d, T + R + 1); c.plot(x, sy, 100.f + (float)d, Px{MAIN, (int8_t)(d % 4 == 0 ? 1 : (x == 0 ? 4 : (x == 1 ? 3 : 0)))}, 3); }
    return;
  }
  for (int sx = 0; sx < W; sx++) {
    const double x = sx + 0.5;
    for (int i = 0; i < D * 10; i++) {
      const double d = (i + 0.5) / 10.0, h = height(x, d);
      const int sy = c.row_of(d, h);
      Px p;
      const int di = (int)d;
      switch (kind) {
        case 0: p = roof_tex(m, sx, di, W, 4, 0); break;
        case 1: p = roof_tex(m, sx, D - 1 - di, W, 4, -2); break;
        case 2: p = roof_tex(m, di, sx, D, 6, -1); break;
        case 3: p = roof_tex(m, di, W - 1 - sx, D, 6, 0); break;
        case 4: p = d < D / 2 ? roof_tex(m, sx, D / 2 - 1 - di, W, 4, -1) : roof_tex(m, sx, di - D / 2, W, 4, 0); break;
        case 5: p = roof_tex(m, di, sx < W / 2 ? W / 2 - 1 - sx : sx - W / 2, D, 6, sx < W / 2 ? 0 : -1); break;
        default: {
          p = roof_tex(m, sx, di, W, 8, 0);
          if (sx < 1 || sx >= W - 1) p = {MAIN, 3};
        }
      }
      c.plot(sx, sy, (float)(d + h), p, 3);
    }
    // canto del alero (cara frontal)
    const double h = height(x, D);
    for (int t = 1; t <= T; t++) c.plot(sx, c.row_of(D, h - t + 1), (float)(D + h - t), Px{MAIN, (int8_t)(t == T ? 0 : (t == 1 ? 3 : 1))}, 2);
  }
  if (kind == 4) for (int x = 0; x < W; x++) for (int i = 0; i < 4; i++) cap(x, c.row_of(D / 2, T + R / 2) - 2 + i, 100.f, (x % 6 == 0 && i < 3) ? 2 : i);
  if (kind == 5) for (int d = 0; d < D; d++) for (int i = 0; i < 4; i++)
    c.plot(W / 2 - 2 + i, c.row_of(d, T + R / 2), 100.f + (float)d, Px{MAIN, (int8_t)(d % 4 == 0 ? 1 : (i == 0 ? 3 : (i == 1 ? 4 : (i == 2 ? 2 : 0))))}, 3);
}

// ---------------------------------------------------------------- suelos
// u, v en el tile de 24x24 (vista cenital). Las juntas del borde son iguales en todas las variantes: se combinan sin costura.
Px floor_tex(const std::string& m, int u, int v, int var) {
  u = md(u, 24); v = md(v, 24);
  const bool inner = u > 1 && u < 22 && v > 1 && v < 22;
  if (m == "madera") {
    const int b = v / 6, r = v % 6, jx = (b * 7 + var * (b & 1 ? 5 : 0) + 3) % 24;
    if (r == 0) return {MAIN, 1};
    if (u == jx) return {MAIN, 1};
    if (hsh(u / 4, v, 61 + (inner ? var : 0)) % 8 == 0) return {MAIN, 2};
    return {MAIN, (int8_t)(r == 1 ? 4 : 3)};
  }
  if (m == "piedra") {
    const int k = v / 8, o = md(u + k * 5, 12);
    if (v % 8 == 0 || o == 0) return {JOINT, 1};
    int tone = 2 + (hsh(k, md(u + k * 5, 24) / 12, 62) % 3 == 0 ? 1 : 0);
    if (inner && hsh(u, v, 63 + var) % 17 == 0) tone += (hsh(u, v, 70) & 1) ? 1 : -1;
    if (v % 8 == 1) tone += 1;
    return {MAIN, (int8_t)std::min(4, tone)};
  }
  if (m == "ladrillo") {   // trenzado de 12x12
    const bool hz = ((u / 12) + (v / 12)) % 2 == 0;
    const int a = hz ? v % 12 : u % 12, b = hz ? u % 12 : v % 12;
    if (a % 6 == 0 || b == 0) return {JOINT, 2};
    int tone = 2 + (hsh(u / 12 * 2 + a / 6, v / 12, 64 + (inner ? var : 0)) % 3 == 0 ? -1 : 0);
    if (a % 6 == 1) tone += 1;
    return {MAIN, (int8_t)tone};
  }
  if (m == "adobe") {   // tierra apisonada
    int tone = 2;
    const uint32_t h = hsh(u, v, 65 + (inner ? var : 0));
    if (h % 11 == 0) tone = 3; else if (h % 17 == 0) tone = 1;
    if (inner && var > 0) {
      const int cx = 5 + var * 4, cy = 4 + ((var * 7) % 14);
      if (std::abs(u - cx - (v - cy) / 2) == 0 && v >= cy && v < cy + 6) tone = 1;
    }
    return {MAIN, (int8_t)tone};
  }
  if (m == "alfombra") {
    int tone = ((u + v) % 2 == 0) ? 2 : 1;
    const int dx = std::abs(u % 12 - 6), dy = std::abs(v % 12 - 6);
    if (dx + dy == 4) return {TRIM, 2};
    if (var > 0 && dx + dy < var) return {TRIM, (int8_t)(2 + (var == 3 ? 1 : 0))};
    return {MAIN, (int8_t)tone};
  }
  throw Error(E_ASSET, "material de suelo desconocido: " + m);
}

std::vector<Ramp> ramps_of(const BlockDef& d) {
  auto get = [&](const char* k, const char* def) {
    const auto it = d.ramps.find(k);
    Ramp r;
    pixel_ramp(tile_ramp(it == d.ramps.end() ? def : it->second), r.c, r.line);
    return r;
  };
  const Ramp main = get("main", "wood");
  const auto main_name = d.ramps.count("main") ? d.ramps.at("main") : std::string("wood");
  return {main, get("joint", main_name.c_str()), get("trim", main_name.c_str()), get("glass", "glass"), get("door", "wood"), get("iron", "iron")};
}

}  // namespace

BlockSheet build_block(const BlockDef& def) {
  BlockSheet b;
  const std::string& p = def.piece;
  const std::vector<Ramp> rp = ramps_of(def);
  auto setup = [&](int fh, int cols, int rows) {
    b.fh = fh; b.cols = cols; b.rows = rows;
    b.img.w = W * cols; b.img.h = fh * rows;
    b.img.rgba.assign((size_t)b.img.w * (size_t)b.img.h * 4, 0);
  };
  auto one = [&](int col, int row, bool outline, auto&& paint) {
    Canvas c(b.fh);
    paint(c);
    finish(c, rp, b.img, col * W, row * b.fh, outline);
  };
  if (p == "suelo") {
    // fila 0: textura cenital 24x24; fila 1: la misma ya en la proyección 3/4 (24x16, pegada abajo)
    setup(24, 4, 2);
    for (int row = 0; row < 2; row++)
      for (int v = 0; v < 4; v++) {
        b.frames.push_back(std::string(row ? "plano_" : "textura_") + std::to_string(v));
        const int rows = row ? D : 24;
        for (int y = 0; y < rows; y++)
          for (int x = 0; x < W; x++) {
            const Px t = floor_tex(def.material, x, row ? (y * 24 + 12) / D : y, v);
            const Rgb col = rp[(size_t)t.key].c[t.tone];
            uint8_t* q = &b.img.rgba[((size_t)(row * 24 + (24 - rows) + y) * (size_t)b.img.w + (size_t)(v * W + x)) * 4];
            q[0] = (uint8_t)col.v[0]; q[1] = (uint8_t)col.v[1]; q[2] = (uint8_t)col.v[2]; q[3] = 255;
          }
      }
    b.row_names = {"textura", "plano"};
    return b;
  }
  if (p == "tejado") {
    const Roof m = roof_of(def.material);
    static const char* nm[9] = {"sur", "norte", "este", "oeste", "cumbrera_eo", "cumbrera_ns", "caballete_eo", "caballete_ns", "plano"};
    setup(D + R + 6, 16, 1);
    for (int k = 0; k < 9; k++) { b.frames.push_back(nm[k]); one(k, 0, false, [&](Canvas& c) { roof_frame(c, m, k); }); }
    // extremos de un tejado con cumbrera este-oeste
    static const int base[3] = {0, 1, 4};
    for (int i = 0; i < 6; i++) {
      const int k = base[i / 2], end = i % 2 + 1;
      b.frames.push_back(std::string(nm[k]) + (end == 1 ? "_o" : "_e"));
      one(9 + i, 0, false, [&](Canvas& c) { roof_frame(c, m, k); verge(c, end); });
    }
    // sombra del alero sobre la fachada: 5 px al pie del fotograma, semitransparente (mismo tono que las sombras de personajes)
    b.frames.push_back("sombra_alero");
    for (int y = b.fh - 5; y < b.fh; y++)
      for (int x = 0; x < W; x++) {
        uint8_t* q = &b.img.rgba[((size_t)y * (size_t)b.img.w + (size_t)(15 * W + x)) * 4];
        q[0] = 34; q[1] = 28; q[2] = 62; q[3] = y < b.fh - 2 ? 112 : 56;
      }
    return b;
  }
  const Mat m = mat_of(def.material);
  if (p == "muro" || p == "murete" || p == "cerca") {
    const bool wall = p == "muro";
    const int h = wall ? H : (p == "murete" ? H / 2 : H);
    setup(h + D, 16, wall ? 2 : 1);
    b.row_names = {"normal"};
    if (wall) b.row_names.push_back("apilado");
    for (int row = 0; row < b.rows; row++)
      for (int mask = 0; mask < 16; mask++) {
        b.frames.push_back(b.row_names[(size_t)row] + "_" + std::to_string(mask));
        one(mask, row, true, [&](Canvas& c) { if (p == "cerca") fence_frame(c, m, mask); else wall_frame(c, m, mask, h, row == 1); });
      }
  } else if (p == "poste") {
    setup(H + D, 2, 1);
    b.frames = {"normal", "apilado"};
    for (int k = 0; k < 2; k++) one(k, 0, true, [&](Canvas& c) { post_frame(c, m, k == 1); });
  } else if (p == "puerta") {
    static const char* o[4] = {"s", "n", "e", "o"};
    setup(3 * H + D, 4, 2);
    for (int row = 0; row < 2; row++)
      for (int k = 0; k < 4; k++) {
        b.frames.push_back(std::string(row ? "abierta_" : "cerrada_") + o[k]);
        one(k, row, true, [&](Canvas& c) { door_frame(c, m, k, row == 1); });
      }
  } else if (p == "ventana") {
    static const char* o[4] = {"s", "n", "e", "o"};
    setup(H + D, 4, 2);
    for (int row = 0; row < 2; row++)
      for (int k = 0; k < 4; k++) {
        b.frames.push_back(std::string(row ? "apilado_" : "normal_") + o[k]);
        one(k, row, true, [&](Canvas& c) { window_frame(c, m, k, row == 1); });
      }
  } else if (p == "escalera") {
    static const char* o[4] = {"n", "e", "s", "o"};
    setup(H + D, 4, 1);
    for (int k = 0; k < 4; k++) { b.frames.push_back(std::string("sube_") + o[k]); one(k, 0, true, [&](Canvas& c) { stair_frame(c, m, k); }); }
  } else if (p == "hastial") {
    setup(R + D, 4, 1);
    b.frames = {"oeste", "este", "centro", "lleno"};
    for (int k = 0; k < 4; k++) one(k, 0, true, [&](Canvas& c) { gable_frame(c, m, k); });
  } else {
    throw Error(E_ASSET, def.id + ": pieza de bloque desconocida '" + p + "'");
  }
  return b;
}

std::vector<BlockDef> load_blocks(const std::string& catalog_dir) {
  std::vector<BlockDef> out;
  const std::filesystem::path dir = std::filesystem::path(catalog_dir) / "blocks";
  if (!std::filesystem::is_directory(dir)) return out;
  std::vector<std::string> files;
  for (const auto& f : std::filesystem::directory_iterator(dir))
    if (f.path().extension() == ".json") files.push_back(f.path().string());
  std::sort(files.begin(), files.end());
  std::set<std::string> seen;
  for (const std::string& file : files) {
    std::ifstream f(file, std::ios::binary);
    const std::string text((std::istreambuf_iterator<char>(f)), std::istreambuf_iterator<char>());
    Json j;
    std::string err;
    if (!Json::parse(text.data(), text.size(), j, err)) throw Error(E_PARSE, file + ": " + err);
    if (!j.is_array()) throw Error(E_PARSE, file + ": se esperaba una lista de bloques");
    for (const Json& e : j.items()) {
      for (const char* k : {"id", "label_es", "piece", "material"})
        if (!e.has(k)) throw Error(E_ASSET, file + ": falta '" + k + "'");
      BlockDef d;
      d.id = e.get("id").str(); d.label_es = e.get("label_es").str(); d.piece = e.get("piece").str(); d.material = e.get("material").str();
      if (e.has("tags")) for (const Json& t : e.get("tags").items()) d.tags.push_back(t.str());
      if (e.has("ramps")) for (const auto& m : e.get("ramps").members()) d.ramps[m.first] = m.second.str();
      if (d.id != "bloque_" + d.piece + "_" + d.material) throw Error(E_ASSET, file + ": el id '" + d.id + "' debe ser bloque_<pieza>_<material>");
      if (!seen.insert(d.id).second) throw Error(E_ASSET, file + ": id repetido " + d.id);
      out.push_back(std::move(d));
    }
  }
  return out;
}

}  // namespace pm
