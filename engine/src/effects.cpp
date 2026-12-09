// © 2026 Byleem Codex.
#include "effects.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include "archetypes.hpp"

namespace pm {

namespace {

inline double hash01(int x, int y, uint32_t s) {
  uint32_t h = s * 374761393u + (uint32_t)x * 668265263u + (uint32_t)y * 2246822519u;
  h = (h ^ (h >> 13)) * 1274126177u;
  h ^= h >> 16;
  return (double)h / 4294967295.0;
}

struct Chunk {
  double cx = 0, cy = 0;        // centroide en el origen (px, centros de píxel)
  double bottom = 0;            // y máxima de sus píxeles
  double vx = 0, vy = 0, w = 0; // velocidad (px por unidad de tiempo) y giro (rad por unidad)
  double rest_depth = 0;        // variación de la altura de reposo
  double x = 0, y = 0, th = 0;  // estado simulado
};

// Integra el movimiento balístico con un rebote hasta el instante u.
void simulate(Chunk& c, double u, double g, double ground, double bounce) {
  double x = 0, y = 0, th = 0, vx = c.vx, vy = c.vy, w = c.w;
  bool bounced = false, rest = false;
  const int steps = 240;
  const double dt = 1.0 / steps;
  double t = 0;
  while (t < u - 1e-12) {
    const double h = std::min(dt, u - t);
    if (!rest) {
      vy += g * h;
      x += vx * h;
      y += vy * h;
      th += w * h;
      if (c.bottom + y > ground + c.rest_depth && vy > 0) {
        y = ground + c.rest_depth - c.bottom;
        if (!bounced) {
          vy = -bounce * vy;
          vx *= 0.7;
          w *= 0.5;
          bounced = true;
        } else {
          rest = true;
          vx = vy = w = 0;
        }
      }
    }
    t += h;
  }
  c.x = x; c.y = y; c.th = th;
}

}  // namespace

void render_shatter(const Renderer& r, const Pose& rest, const ShatterCfg& cfg, double u, double az, double elev, Scratch& sc,
                    uint8_t* rgba) {
  const int FW = r.frame_w(), FH = r.frame_h();
  const size_t npx = (size_t)FW * (size_t)FH;
  std::vector<uint8_t> src(npx * 4);
  r.render(rest, az, sc, src.data(), elev, 0);   // objeto sin sombra
  r.render(rest, az, sc, rgba, elev, 2);         // solo sombra
  u = std::min(std::max(u, 0.0), 1.0);
  std::vector<int> opq;
  for (size_t i = 0; i < npx; i++) if (src[i * 4 + 3] > 0) opq.push_back((int)i);
  if (opq.empty()) return;
  // escala de movimiento (px): el lado del frame cuadrado; en escala real, el mayor lado de la silueta
  double S = r.config().size;
  if (r.config().real_scale) {
    int x0 = FW, x1 = 0, y0 = FH, y1 = 0;
    for (int i : opq) { x0 = std::min(x0, i % FW); x1 = std::max(x1, i % FW + 1); y0 = std::min(y0, i / FW); y1 = std::max(y1, i / FW + 1); }
    S = std::max(8, std::max(x1 - x0, y1 - y0));
  }
  PCG32 rng(cfg.seed, fnv1a64("shatter") + 17);
  // centro y semillas (muestreo de punto más lejano sobre los píxeles opacos)
  double bx = 0, by = 0;
  for (int i : opq) { bx += i % FW + 0.5; by += i / FW + 0.5; }
  bx /= (double)opq.size(); by /= (double)opq.size();
  const int K = std::max(1, std::min(cfg.chunks, 64));
  std::vector<std::pair<double, double>> seeds;
  {
    int i0 = opq[(size_t)(rng.random() * (double)opq.size())];
    seeds.push_back({i0 % FW + 0.5, i0 / FW + 0.5});
    while ((int)seeds.size() < K) {
      double bestd = -1;
      int besti = opq[0];
      for (int c = 0; c < 12; c++) {
        int i = opq[(size_t)(rng.random() * (double)opq.size())];
        double mind = 1e30;
        for (const auto& s : seeds) mind = std::min(mind, std::hypot(i % FW + 0.5 - s.first, i / FW + 0.5 - s.second));
        if (mind > bestd) { bestd = mind; besti = i; }
      }
      seeds.push_back({besti % FW + 0.5, besti / FW + 0.5});
    }
  }
  std::vector<int> label(npx, -1);
  std::vector<Chunk> ch((size_t)K);
  std::vector<double> cnt((size_t)K, 0.0);
  for (int i : opq) {
    const int px = i % FW, py = i / FW;
    double bd = 1e30;
    int bl = 0;
    for (int k = 0; k < K; k++) {
      const double d = std::hypot(px + 0.5 - seeds[(size_t)k].first, py + 0.5 - seeds[(size_t)k].second) +
                       (hash01(px, py, (uint32_t)(k * 31 + 5)) - 0.5) * 2.2;
      if (d < bd) { bd = d; bl = k; }
    }
    label[(size_t)i] = bl;
    Chunk& c = ch[(size_t)bl];
    c.cx += px + 0.5; c.cy += py + 0.5; cnt[(size_t)bl] += 1;
    c.bottom = std::max(c.bottom, py + 1.0);
  }
  const double ground = r.config().anchor[1] + 1.0;
  const double g = cfg.gravity * S * 3.2;
  for (int k = 0; k < K; k++) {
    Chunk& c = ch[(size_t)k];
    if (cnt[(size_t)k] > 0) { c.cx /= cnt[(size_t)k]; c.cy /= cnt[(size_t)k]; }
    double dx = c.cx - bx, dy = c.cy - by;
    double dn = std::hypot(dx, dy);
    if (dn < 1e-6) { const double a = rng.random() * 6.2831853; dx = std::cos(a); dy = std::sin(a); dn = 1; }
    dx /= dn; dy /= dn;
    const double sp = cfg.speed * S * (0.45 + 0.55 * rng.random());
    c.vx = dx * sp + (rng.random() - 0.5) * 0.2 * S * cfg.speed;
    c.vy = dy * sp * 0.6 - cfg.speed * S * (0.35 + 0.45 * rng.random());
    c.w = (rng.random() - 0.5) * 2.0 * 6.2831853 * cfg.spin;
    c.rest_depth = (rng.random() - 0.5) * 0.18 * S;
  }
  const double fade = smoothstep((u - 0.55) / 0.45);
  const double scale = 1.0 - cfg.shrink * smoothstep((u - 0.35) / 0.65);
  for (int k = 0; k < K; k++) {
    Chunk& c = ch[(size_t)k];
    if (u > 0) simulate(c, u, g, ground, cfg.bounce);
    const double cs = std::cos(-c.th), sn = std::sin(-c.th);
    for (int oy = 0; oy < FH; oy++)
      for (int ox = 0; ox < FW; ox++) {
        // origen = centroide + R^-1 (salida - centroide - desplazamiento) / escala
        const double rx = (ox + 0.5 - c.cx - c.x) / scale, ry = (oy + 0.5 - c.cy - c.y) / scale;
        const double sx = c.cx + cs * rx - sn * ry, sy = c.cy + sn * rx + cs * ry;
        const int ix = (int)std::floor(sx), iy = (int)std::floor(sy);
        if (ix < 0 || iy < 0 || ix >= FW || iy >= FH) continue;
        const size_t si = (size_t)iy * (size_t)FW + (size_t)ix;
        if (label[si] != k) continue;
        if (hash01(ix, iy, 777u) < fade) continue;
        std::memcpy(&rgba[((size_t)oy * (size_t)FW + (size_t)ox) * 4], &src[si * 4], 4);
      }
  }
  // escombros: píxeles sueltos con los colores del propio sprite
  if (u > 0) {
    for (int d = 0; d < cfg.debris; d++) {
      const int i = opq[(size_t)(rng.random() * (double)opq.size())];
      const double life = 0.55 + 0.45 * rng.random();
      Chunk c;
      c.cx = i % FW + 0.5; c.cy = i / FW + 0.5;
      c.bottom = c.cy;
      double dx = c.cx - bx, dy = c.cy - by;
      const double dn = std::max(std::hypot(dx, dy), 1e-6);
      const double r1 = rng.random(), r2 = rng.random();   // orden fijo (no depende del compilador)
      c.vx = dx / dn * cfg.speed * S * (0.5 + r1) + (r2 - 0.5) * 0.3 * S;
      c.vy = dy / dn * cfg.speed * S * 0.4 - cfg.speed * S * (0.5 + 0.8 * rng.random());
      c.rest_depth = (rng.random() - 0.5) * 0.15 * S;
      if (u >= life) continue;
      simulate(c, u, g, ground, 0.3);
      const int ox = (int)std::floor(c.cx + c.x), oy = (int)std::floor(c.cy + c.y);
      if (ox < 0 || oy < 0 || ox >= FW || oy >= FH) continue;
      std::memcpy(&rgba[((size_t)oy * (size_t)FW + (size_t)ox) * 4], &src[(size_t)i * 4], 4);
    }
  }
}

}  // namespace pm
