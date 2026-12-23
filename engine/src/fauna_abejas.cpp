// © 2026 Byleem Codex.
#include "fauna_abejas.hpp"
#include <algorithm>
#include <cmath>
#include "archetypes.hpp"

namespace pm {

namespace {

constexpr double kTau = 6.283185307179586;

struct Look {
  uint32_t body, stripe, wing;
  int length;    // px de cuerpo
  bool thick;    // cuerpo de 2 px de alto
};

Look look_of(const std::string& kind) {
  if (kind == "abejas") return {0xFFD830FFu, 0x261C12FFu, 0xDCECFFC8u, 2, false};
  if (kind == "abejorros") return {0xF0B400FFu, 0x140E0AFFu, 0xDCECFFC8u, 2, true};
  if (kind == "avispas") return {0xFFF060FFu, 0x140E0AFFu, 0xDCECFF96u, 3, false};
  throw Error(E_ASSET, "enjambre desconocido: " + kind);
}

struct Orbit {
  double a1, a2, b1, b2, p1, p2, q1, q2, phase;
  int m1, m2, n1, n2;
  size_t flower;
};

std::vector<Orbit> orbits(const SwarmSpec& s) {
  PCG32 rng(s.seed, fnv1a64("fauna.abejas:" + s.kind + ":" + s.pattern));
  const int n = std::min(std::max(s.count, 1), 64);
  std::vector<Orbit> v((size_t)n);
  for (int i = 0; i < n; i++) {
    Orbit& o = v[(size_t)i];
    o.a1 = rng.uniform(0.45, 0.9);
    o.a2 = rng.uniform(0.1, 0.3);
    o.b1 = rng.uniform(0.3, 0.6);
    o.b2 = rng.uniform(0.1, 0.25);
    o.p1 = rng.uniform(0, kTau);
    o.p2 = rng.uniform(0, kTau);
    o.q1 = rng.uniform(0, kTau);
    o.q2 = rng.uniform(0, kTau);
    o.phase = (i + rng.uniform(0.0, 0.6)) / n;
    o.m1 = rng.random() < 0.5 ? 1 : -1;
    o.m2 = rng.random() < 0.5 ? 2 : 3;
    o.n1 = rng.random() < 0.6 ? 1 : 2;
    o.n2 = 3;
    o.flower = s.flowers_m.empty() ? 0 : (size_t)i % s.flowers_m.size();
  }
  return v;
}

double smooth(double t) { return t * t * (3.0 - 2.0 * t); }

// Posición (metros en pantalla, y hacia abajo) de una abeja en la fase u (periodo 1).
std::array<double, 2> place(const SwarmSpec& s, const Orbit& o, double u) {
  const double r = s.radius_m;
  if (s.pattern == "enjambre") {
    return {r * (o.a1 * std::sin(kTau * o.m1 * u + o.p1) + o.a2 * std::sin(kTau * o.m2 * u + o.p2)),
            r * (o.b1 * std::sin(kTau * o.n1 * u + o.q1) + o.b2 * std::sin(kTau * o.n2 * u + o.q2))};
  }
  double v = u + o.phase;
  v -= std::floor(v);
  const std::array<double, 2> f = s.flowers_m[o.flower];
  double k, arc;
  if (v < 0.4) { k = smooth(v / 0.4); arc = -0.25 * std::sin(kTau * 0.5 * v / 0.4); }          // ida: arco por arriba
  else if (v < 0.6) { k = 1.0; arc = 0.0; }
  else { k = smooth(1.0 - (v - 0.6) / 0.4); arc = 0.12 * std::sin(kTau * 0.5 * (v - 0.6) / 0.4); }
  const double buzz = 0.07;
  return {f[0] * k + buzz * std::sin(kTau * o.m2 * 2 * u + o.p2) + (o.a2 - 0.2) * 0.4,
          f[1] * k + arc + buzz * std::sin(kTau * o.n2 * 2 * u + o.q2)};
}

void check(const SwarmSpec& s) {
  look_of(s.kind);
  if (s.pattern != "enjambre" && s.pattern != "flores") throw Error(E_ASSET, "patrón de vuelo desconocido: " + s.pattern);
  if (s.pattern == "flores" && s.flowers_m.empty()) throw Error(E_ASSET, "el patrón 'flores' necesita al menos una flor");
  if (s.frames < 4 || s.frames > 240) throw Error(E_ASSET, "frames fuera de 4..240");
  if (!(s.px_per_m > 0 && s.px_per_m <= 256) || !(s.radius_m >= 0 && s.radius_m <= 16)) throw Error(E_ASSET, "escala o radio fuera de rango");
}

}  // namespace

const std::vector<AttachType>& bee_attach_types() {
  static const std::vector<AttachType> v = {{"arbol_rama", "Rama de árbol"}, {"tronco_hueco", "Hueco de tronco"},
                                            {"roca", "Saliente de roca"}, {"pared", "Muro, cerca o alero"}, {"suelo", "Suelo"}};
  return v;
}

std::string bee_attach_of_tags(const std::vector<std::string>& tags) {
  for (const std::string& t : tags)
    if (t.rfind("anclaje:", 0) == 0)
      for (const AttachType& a : bee_attach_types())
        if (t.compare(8, std::string::npos, a.id) == 0) return a.id;
  return "";
}

std::vector<uint32_t> swarm_palette(const std::string& kind) {
  const Look l = look_of(kind);
  return {0x00000000u, l.body, l.stripe, l.wing};
}

std::vector<BeeDot> swarm_positions(const SwarmSpec& s, int frame) {
  check(s);
  const int f = ((frame % s.frames) + s.frames) % s.frames;
  const double u = (double)f / s.frames, du = 0.5 / s.frames;
  std::vector<BeeDot> out;
  int i = 0;
  for (const Orbit& o : orbits(s)) {
    const auto p = place(s, o, u);
    const auto q = place(s, o, u + du);
    BeeDot d;
    d.x = (int)std::floor(p[0] * s.px_per_m + 0.5);
    d.y = (int)std::floor(p[1] * s.px_per_m + 0.5);
    d.dir = q[0] >= p[0] ? 1 : -1;
    d.wing = ((f + i) & 1) == 0;
    out.push_back(d);
    i++;
  }
  return out;
}

SwarmSheet swarm_render(const SwarmSpec& s) {
  check(s);
  const Look l = look_of(s.kind);
  std::vector<std::vector<BeeDot>> fr;
  int x0 = 0, x1 = 0, y0 = 0, y1 = 0;
  for (int f = 0; f < s.frames; f++) {
    fr.push_back(swarm_positions(s, f));
    for (const BeeDot& d : fr.back()) {
      x0 = std::min(x0, d.x); x1 = std::max(x1, d.x);
      y0 = std::min(y0, d.y); y1 = std::max(y1, d.y);
    }
  }
  const int pad = l.length + 1;
  SwarmSheet sh;
  sh.frames = s.frames;
  sh.fps = s.fps;
  sh.anchor_x = pad - x0;
  sh.anchor_y = pad - y0;
  sh.frame_w = x1 - x0 + 2 * pad + 1;
  sh.frame_h = y1 - y0 + 2 * pad + 1;
  if ((int64_t)sh.frame_w * sh.frame_h * s.frames > (int64_t)1 << 24) throw Error(E_ASSET, "enjambre demasiado grande");
  const int W = sh.frame_w * s.frames;
  sh.rgba.assign((size_t)W * (size_t)sh.frame_h * 4, 0);
  auto put = [&](int f, int x, int y, uint32_t c) {
    if (x < 0 || y < 0 || x >= sh.frame_w || y >= sh.frame_h) return;
    uint8_t* p = &sh.rgba[((size_t)y * (size_t)W + (size_t)(f * sh.frame_w + x)) * 4];
    for (int k = 0; k < 4; k++) p[k] = (uint8_t)(c >> (24 - 8 * k));
  };
  for (int f = 0; f < s.frames; f++) {
    // primero todas las alas: el cuerpo de otra abeja siempre queda por encima
    for (const BeeDot& d : fr[(size_t)f])
      if (d.wing) {
        const int x = sh.anchor_x + d.x, y = sh.anchor_y + d.y;
        put(f, x, y - 1, l.wing);
        if (l.length > 2) put(f, x - d.dir, y - 1, l.wing);
      }
    for (const BeeDot& d : fr[(size_t)f]) {
      const int x = sh.anchor_x + d.x, y = sh.anchor_y + d.y;
      for (int k = 0; k < l.length; k++) {
        const uint32_t c = (k % 2 == 0) ? l.body : l.stripe;   // cabeza oscura delante
        put(f, x + d.dir * k, y, c);
        if (l.thick) put(f, x + d.dir * k, y + 1, c);
      }
      if (l.length > 2) put(f, x + d.dir * l.length, y, l.stripe);
    }
  }
  return sh;
}

Json swarm_meta(const SwarmSpec& s, const SwarmSheet& sh) {
  Json o = Json::object();
  o.set("kind", s.kind);
  o.set("pattern", s.pattern);
  o.set("count", std::min(std::max(s.count, 1), 64));
  o.set("seed", (int64_t)s.seed);
  o.set("frame_w", sh.frame_w);
  o.set("frame_h", sh.frame_h);
  o.set("frames", sh.frames);
  o.set("fps", sh.fps);
  o.set("loop", true);
  Json a = Json::array();
  a.push(sh.anchor_x);
  a.push(sh.anchor_y);
  o.set("anchor_px", a);
  o.set("px_per_m", s.px_per_m);
  return o;
}

}  // namespace pm
