// © 2026 Byleem Codex.
#include "fauna_peces.hpp"
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

namespace pm {
namespace {

// ---------------------------------------------------------------- especies
enum class Plan { Fish, Ray, Octopus, Squid, Crab, Lobster, Jelly, Turtle };
enum class Mark { None, Stripe, Bars, Spots, Bands, Saddle };
enum class Tail { Fork, Fan, Flow, Crescent, Shark, Square };

struct Look { const char *back, *flank, *belly, *fin, *mark; };

struct Species {
  const char* id;
  const char* label;
  const char* water;        // "dulce" | "mar"
  Plan plan;
  double lo, hi;            // largo real en metros (raya: envergadura; pulpo: entre brazos; medusa: campana + tentáculos)
  double depth, width;      // alto y ancho máximos del cuerpo como fracción del largo
  Mark mark;
  Tail tail;
  std::vector<Look> looks;
};

const std::vector<Species>& species() {
  static const std::vector<Species> s = {
    {"trucha", "Trucha", "dulce", Plan::Fish, 0.25, 0.60, 0.22, 0.13, Mark::Stripe, Tail::Square,
     {{"#5d7a3a", "#b9b48a", "#e8e2cc", "#8a8a4e", "#d9707c"}, {"#6e5a30", "#c79a4e", "#f0dca0", "#9a7030", "#c8402c"}}},
    {"carpa", "Carpa", "dulce", Plan::Fish, 0.30, 0.90, 0.32, 0.17, Mark::Spots, Tail::Fork,
     {{"#5a4a22", "#a8883a", "#e4cc80", "#8a6428", "#6e5220"}, {"#c8501c", "#f08a2c", "#fbd890", "#e06a20", "#f4f0e6"},
      {"#44482c", "#7c7c48", "#cfc48c", "#5c5830", "#3a3a22"}}},
    {"perca", "Perca", "dulce", Plan::Fish, 0.20, 0.45, 0.30, 0.15, Mark::Bars, Tail::Square,
     {{"#4c6a2a", "#b4b840", "#eee4b0", "#e0682a", "#2c3a20"}, {"#3c5c38", "#90a84a", "#e8e0a8", "#d04c24", "#1e2c1c"}}},
    {"bagre", "Bagre", "dulce", Plan::Fish, 0.30, 1.20, 0.17, 0.19, Mark::Spots, Tail::Fan,
     {{"#3a3430", "#6a5e50", "#c8bca0", "#4a4038", "#2a2624"}, {"#54442a", "#8c7444", "#dccc9c", "#64502e", "#3c3020"}}},
    {"salmon", "Salmón", "dulce", Plan::Fish, 0.50, 1.00, 0.22, 0.12, Mark::Spots, Tail::Fork,
     {{"#3c5a74", "#a8b8c4", "#eef0ec", "#5a7084", "#2c3c4c"}, {"#4a5a3a", "#d0604a", "#eeb8a0", "#8a4030", "#5a2820"}}},
    {"lucio", "Lucio", "dulce", Plan::Fish, 0.40, 1.20, 0.16, 0.10, Mark::Spots, Tail::Fork,
     {{"#35502a", "#68823a", "#d8d8a0", "#8c6a30", "#d4d090"}, {"#2c4434", "#4e7048", "#c8d4a4", "#7a5c2c", "#b8cc80"}}},
    {"pez_dorado", "Pez dorado", "dulce", Plan::Fish, 0.08, 0.30, 0.40, 0.24, Mark::None, Tail::Flow,
     {{"#d85c14", "#f8901c", "#fcd054", "#fca838", "#d85c14"}, {"#c83420", "#ee5a28", "#f8c090", "#f4845c", "#f4f0e8"},
      {"#dcdce4", "#f4f4f8", "#fcfcfc", "#f07830", "#e05c18"}}},
    {"sardina", "Sardina", "mar", Plan::Fish, 0.12, 0.25, 0.18, 0.11, Mark::Stripe, Tail::Fork,
     {{"#2c5c70", "#a8c4cc", "#eef4f4", "#6a8c98", "#6cacc4"}, {"#30506c", "#b4c0cc", "#f0f0f4", "#708090", "#8ca4c4"}}},
    {"caballa", "Caballa", "mar", Plan::Fish, 0.25, 0.45, 0.18, 0.12, Mark::Bars, Tail::Fork,
     {{"#1c6a64", "#a4c8c4", "#ecf0ee", "#4a7474", "#122c3c"}, {"#245c80", "#a8bccc", "#f0f0ec", "#506a80", "#142440"}}},
    {"atun", "Atún", "mar", Plan::Fish, 0.80, 2.50, 0.27, 0.18, Mark::Stripe, Tail::Crescent,
     {{"#182c5c", "#5a708c", "#d8dce0", "#e8b820", "#8cb0d0"}, {"#10303c", "#506c74", "#dce4e0", "#e4c030", "#a0c4c0"}}},
    {"pez_payaso", "Pez payaso", "mar", Plan::Fish, 0.07, 0.12, 0.40, 0.20, Mark::Bands, Tail::Fan,
     {{"#d8540c", "#f87414", "#fc9430", "#e0600c", "#f8f8f4"}, {"#24202c", "#38323e", "#f07c18", "#2c2834", "#f8f8f4"}}},
    {"pez_globo", "Pez globo", "mar", Plan::Fish, 0.15, 0.40, 0.62, 0.58, Mark::Spots, Tail::Fan,
     {{"#8a6a20", "#d8b448", "#f8ecc0", "#c49430", "#4a3414"}, {"#3c6a6c", "#80aca0", "#eef0d8", "#5c8880", "#24403c"}}},
    {"raya", "Raya", "mar", Plan::Ray, 0.40, 1.20, 0.10, 1.00, Mark::Spots, Tail::Fork,
     {{"#5a4c3c", "#86725a", "#d8d0c0", "#6e5c48", "#d8c890"}, {"#3c4854", "#5c6c78", "#dce0e0", "#48545c", "#e8eef0"}}},
    {"pulpo", "Pulpo", "mar", Plan::Octopus, 0.40, 1.00, 0.30, 0.30, Mark::None, Tail::Fork,
     {{"#a83c28", "#d0583c", "#f0a088", "#b84830", "#f4c4a8"}, {"#6c3468", "#944c8c", "#d4a0c8", "#7c3c74", "#e8c4e0"}}},
    {"calamar", "Calamar", "mar", Plan::Squid, 0.25, 0.60, 0.17, 0.17, Mark::Spots, Tail::Fork,
     {{"#c06a70", "#e8a4a0", "#f8dcd4", "#d88488", "#a04450"}, {"#8a78a8", "#c4b4d4", "#ece4f0", "#a492bc", "#6c4880"}}},
    {"cangrejo", "Cangrejo", "mar", Plan::Crab, 0.20, 0.45, 0.20, 0.45, Mark::None, Tail::Fork,
     {{"#a8301c", "#d8482c", "#f0c8a0", "#c43c24", "#f8e4c8"}, {"#6c5c28", "#98803c", "#dcc890", "#80682c", "#3c3418"},
      {"#2c4c80", "#4474ac", "#d8d4c4", "#386094", "#e05c30"}}},
    {"langosta", "Langosta", "mar", Plan::Lobster, 0.25, 0.50, 0.16, 0.20, Mark::None, Tail::Fan,
     {{"#842018", "#b83424", "#e8a478", "#a02a1c", "#e86040"}, {"#283458", "#3c5080", "#c8b89c", "#30406c", "#d06838"}}},
    {"medusa", "Medusa", "mar", Plan::Jelly, 0.15, 0.50, 0.30, 0.50, Mark::None, Tail::Fork,
     {{"#b458a8", "#dc88cc", "#f8d0f0", "#c870bc", "#fce8f8"}, {"#3c84c0", "#74b4e0", "#c8ecf8", "#589ccc", "#e8f8fc"},
      {"#c86c28", "#eca048", "#fcdc9c", "#dc8434", "#fcf0cc"}}},
    {"tortuga_marina", "Tortuga marina", "mar", Plan::Turtle, 0.70, 1.20, 0.28, 0.62, Mark::Spots, Tail::Fork,
     {{"#4c5c28", "#7c8c40", "#e0d49c", "#74905c", "#a07030"}, {"#5c3c20", "#946430", "#e4c88c", "#7c8468", "#3c2414"}}},
    {"tiburon", "Tiburón pequeño", "mar", Plan::Fish, 0.80, 1.50, 0.19, 0.15, Mark::None, Tail::Shark,
     {{"#4c5c6c", "#788898", "#e4e8e8", "#5c6c7c", "#2c343c"}, {"#6c6454", "#988c74", "#ece4d0", "#7c7260", "#201c18"}}},
  };
  return s;
}
const Species& find_species(const std::string& id) {
  for (const Species& s : species()) if (id == s.id) return s;
  return species()[0];
}

// ---------------------------------------------------------------- ayudas de JSON
Json V(double x, double y, double z) {
  Json a = Json::array();
  a.push(x); a.push(y); a.push(z);
  return a;
}
// Rampa de 4 tonos a partir del color base (sombra fría, luz cálida); colores propios, sin tocar la paleta global.
Json ramp(const char* hex) {
  const Rgb c = hex_color(hex);
  auto mix = [&](int r, int g, int b, double t) {
    Rgb o{{(int)std::lround(c.v[0] + (r - c.v[0]) * t), (int)std::lround(c.v[1] + (g - c.v[1]) * t),
           (int)std::lround(c.v[2] + (b - c.v[2]) * t)}};
    return hex_string(o);
  };
  Json a = Json::array();
  a.push(mix(16, 14, 56, 0.50)); a.push(mix(24, 20, 70, 0.24)); a.push(std::string(hex)); a.push(mix(255, 250, 220, 0.30));
  return a;
}

struct Model {
  Json bones = Json::object(), parts = Json::array(), details = Json::array();
  double px = 1.0 / 24.0;   // tamaño de un píxel del mundo en metros
  int n = 0;
  void bone(const std::string& name, const std::string& parent, double x, double y, double z) {
    Json b = Json::object();
    if (parent.empty()) b.set("parent", Json());
    else b.set("parent", parent);
    b.set("pos", V(x, y, z));
    bones.set(name, b);
  }
  Json base(const std::string& bone, const char* shape, const char* mat) {
    Json p = Json::object();
    p.set("name", std::string(mat) + std::to_string(n++));
    p.set("bone", bone); p.set("shape", shape); p.set("material", mat);
    return p;
  }
  void ell(const std::string& b, double x, double y, double z, double sx, double sy, double sz, const char* m,
           double rx = 0, double ry = 0, double rz = 0) {
    Json p = base(b, "ellipsoid", m);
    p.set("pos", V(x, y, z)); p.set("size", V(sx, sy, sz));
    if (rx != 0 || ry != 0 || rz != 0) p.set("rot", V(rx, ry, rz));
    parts.push(p);
  }
  void taper(const std::string& b, double ax, double ay, double az, double bx, double by, double bz, double r0, double r1,
             const char* m) {
    Json p = base(b, "taper", m);
    p.set("from", V(ax, ay, az)); p.set("to", V(bx, by, bz)); p.set("radius", r0); p.set("radius2", r1);
    parts.push(p);
  }
  // ojo de 1-2 px anclado al hueso (nítido y estable): pupila oscura y, opcionalmente, un píxel claro encima
  void eye(const std::string& bone, double x, double y, double z, double nx, double ny, double nz, bool white) {
    for (int i = 0; i < (white ? 2 : 1); i++) {
      Json d = Json::object(), px_list = Json::array(), q = Json::array();
      d.set("bone", bone); d.set("p", V(x, y, z)); d.set("n", V(nx, ny, nz));
      d.set("mat", i ? "sclera" : "eye"); d.set("face", true);
      q.push((int64_t)0); q.push((int64_t)(i ? -1 : 0)); q.push((int64_t)0);
      px_list.push(q);
      d.set("px", px_list);
      details.push(d);
    }
  }
  double thin(double v) const { return std::max(v, px * 0.55); }   // grosor mínimo para que no desaparezca
};

Json names(std::initializer_list<std::string> l) {
  Json a = Json::array();
  for (const auto& s : l) a.push(s);
  return a;
}

// ---------------------------------------------------------------- pez
void build_fish(Model& m, const Species& sp, double L, double yc, Json& an) {
  const std::string id = sp.id;
  const bool shark = id == "tiburon", puffer = id == "pez_globo", cat = id == "bagre", pike = id == "lucio",
             gold = id == "pez_dorado", tuna = id == "atun", perch = id == "perca";
  const double H = sp.depth * L / 2, W = sp.width * L / 2;
  const double zn = 0.5 * L;                               // morro
  const double tail_len = L * (gold ? 0.30 : (shark ? 0.20 : (puffer ? 0.14 : 0.18)));
  const double body = L - tail_len;                        // morro -> pedúnculo
  const double peak = pike ? 0.45 : (cat ? 0.26 : (shark ? 0.36 : 0.40));
  const double ped = puffer ? 0.24 : (tuna ? 0.16 : (shark || pike ? 0.24 : 0.28));
  const double nose = pike ? 0.30 : (shark ? 0.20 : (cat ? 0.62 : 0.30));
  auto prof = [&](double u) {
    if (u < peak) { const double t = (peak - u) / peak; return nose + (1 - nose) * std::sqrt(std::max(0.0, 1 - t * t)); }
    const double t = std::min(1.0, (u - peak) / (1 - peak));
    return ped + (1 - ped) * std::pow(0.5 + 0.5 * std::cos(kPi * t), puffer ? 0.5 : 0.8);
  };
  auto zof = [&](double u) { return zn - u * body; };

  // columna: body (rígido delante) -> t1 -> t2 -> t3 (aleta caudal)
  const double z1 = zof(0.48), z2 = zof(0.72), z3 = zof(0.96);
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.bone("head", "body", 0, 0, z1 + 0.04 * L);
  m.bone("t1", "body", 0, 0, z1);
  m.bone("t2", "t1", 0, 0, z2 - z1);
  m.bone("t3", "t2", 0, 0, z3 - z2);
  auto bone_at = [&](double z, double& base) {
    if (z >= z1 + 0.04 * L) { base = z1 + 0.04 * L; return "head"; }
    if (z >= z1) { base = 0; return "body"; }
    if (z >= z2) { base = z1; return "t1"; }
    if (z >= z3) { base = z2; return "t2"; }
    base = z3; return "t3";
  };
  const int N = 16;
  const double dz = body / N;
  for (int i = 0; i < N; i++) {
    const double u = (i + 0.5) / N, f = prof(u), z = zof(u);
    double b0;
    const std::string b = bone_at(z, b0);
    const double h = m.thin(H * f), w = m.thin(W * (cat && u < 0.3 ? std::max(f, 1.0) * 1.05 : f));
    const double hh = cat && u < 0.3 ? h * 0.82 : h;
    bool bar = false;
    if (sp.mark == Mark::Bars) bar = u > 0.22 && u < 0.9 && (i % 3) == 1;
    bool band = sp.mark == Mark::Bands && ((u > 0.19 && u < 0.33) || (u > 0.52 && u < 0.66) || u > 0.93);
    const double zl = dz * 1.15;
    m.ell(b, 0, 0, z - b0, w, hh, zl, band ? "mark" : "flank");
    m.ell(b, 0, hh * 0.46, z - b0, w * 0.86, hh * (bar && perch ? 0.66 : 0.60), zl * 0.96, band ? "mark" : (bar ? "mark" : "back"));
    m.ell(b, 0, -hh * 0.50, z - b0, w * 0.88, hh * 0.55, zl * 0.96, band ? "mark" : "belly");
    if (bar && perch) m.ell(b, 0, 0.0, z - b0, w * 1.05, hh * 0.72, dz * 0.62, "mark");
    if (sp.mark == Mark::Stripe && u > 0.12) m.ell(b, 0, hh * (tuna ? 0.12 : 0.05), z - b0, w * 1.06, hh * 0.15, zl, "mark");
  }
  // cabeza: ojos, boca, detalles
  const double eu = pike ? 0.17 : 0.12;
  const double ex = W * prof(eu), ey = H * prof(eu) * 0.30;
  for (int sg : {1, -1}) {
    double b0;
    const std::string b = bone_at(zof(eu), b0);
    m.eye(b, sg * ex, ey, zof(eu) - b0, sg * 0.8, 0.5, 0.35, L / m.px >= 24);
  }
  if (pike) m.taper("head", 0, -H * 0.12, zof(0.12) - (z1 + 0.04 * L), 0, -H * 0.20, zn + 0.035 * L - (z1 + 0.04 * L),
                    m.thin(W * 0.55), m.thin(W * 0.28), "back");
  if (shark) m.taper("head", 0, 0.0, zof(0.14) - (z1 + 0.04 * L), 0, H * 0.02, zn + 0.015 * L - (z1 + 0.04 * L),
                     m.thin(W * 0.62), m.thin(W * 0.2), "back");
  if (cat)   // bigotes
    for (int s : {1, -1}) {
      const double hz = z1 + 0.04 * L;
      m.taper("head", s * W * 0.7, -H * 0.15, zn - 0.03 * L - hz, s * W * 2.4, -H * 0.5, zn - 0.12 * L - hz, m.thin(0), m.thin(0), "mark");
      m.taper("head", s * W * 0.4, -H * 0.3, zn - 0.02 * L - hz, s * W * 1.2, -H * 1.3, zn - 0.07 * L - hz, m.thin(0), m.thin(0), "mark");
    }

  // aleta caudal
  const double zt = zof(1.0), pz = zt - z3, th = m.thin(L * 0.012);
  const double reach = tail_len;
  auto lobe = [&](double dy, double len, double r0, double r1) {
    m.taper("t3", 0, dy > 0 ? H * ped * 0.3 : -H * ped * 0.3, pz + reach * 0.18, 0, dy, pz - len, m.thin(r0), m.thin(r1), "fin");
  };
  switch (sp.tail) {
    case Tail::Fork:
      lobe(H * 0.85, reach * 0.88, H * 0.20, H * 0.05); lobe(-H * 0.85, reach * 0.88, H * 0.20, H * 0.05);
      m.ell("t3", 0, 0, pz - reach * 0.22, th, H * 0.42, reach * 0.30, "fin");
      break;
    case Tail::Crescent:
      lobe(H * 1.25, reach * 0.80, H * 0.17, H * 0.04); lobe(-H * 1.25, reach * 0.80, H * 0.17, H * 0.04);
      m.ell("t3", 0, 0, pz - reach * 0.05, th, H * 0.35, reach * 0.22, "fin");
      break;
    case Tail::Shark:
      lobe(H * 1.45, reach * 0.95, H * 0.30, H * 0.05); lobe(-H * 0.75, reach * 0.55, H * 0.22, H * 0.04);
      m.ell("t3", 0, H * 0.1, pz - reach * 0.12, th, H * 0.40, reach * 0.24, "fin");
      break;
    case Tail::Square:
      m.ell("t3", 0, 0, pz - reach * 0.35, th, H * 0.55, reach * 0.42, "fin");
      lobe(H * 0.82, reach * 0.82, H * 0.17, H * 0.10); lobe(-H * 0.82, reach * 0.82, H * 0.17, H * 0.10);
      break;
    case Tail::Fan:
      m.ell("t3", 0, 0, pz - reach * 0.45, th, H * (puffer ? 0.42 : 0.72), reach * 0.55, "fin");
      break;
    case Tail::Flow:
      for (int s : {1, -1}) {
        m.ell("t3", s * L * 0.035, H * 0.38, pz - reach * 0.45, th, H * 0.40, reach * 0.62, "fin", -28, s * 14, 0);
        m.ell("t3", s * L * 0.035, -H * 0.42, pz - reach * 0.40, th, H * 0.36, reach * 0.55, "fin", 30, s * 14, 0);
      }
      break;
  }
  // aletas dorsal, anal y pectorales
  auto on = [&](double u, double y, double x, double sx, double sy, double sz, const char* mat, double rx, double ry, double rz) {
    double b0;
    const std::string b = bone_at(zof(u), b0);
    m.ell(b, x, y, zof(u) - b0, sx, sy, sz, mat, rx, ry, rz);
  };
  if (shark) {
    double b0;
    const std::string b = bone_at(zof(0.45), b0);
    const double top = H * prof(0.45);
    m.taper(b, 0, top * 0.7, zof(0.45) - b0, 0, top + H * 1.05, zof(0.62) - b0, m.thin(H * 0.45), m.thin(H * 0.08), "fin");
    on(0.82, H * prof(0.82) * 1.05, 0, th, H * 0.30, L * 0.035, "fin", -35, 0, 0);
  } else {
    const double du = (pike || tuna) ? 0.60 : 0.42;
    const double dh = perch ? 0.62 : (gold ? 0.55 : 0.40);
    on(du, H * prof(du) * (1.0 + dh * 0.35), 0, th, m.thin(H * dh), L * (pike ? 0.07 : (id == "carpa" || gold ? 0.16 : 0.10)), "fin", -18, 0, 0);
    if (tuna)
      for (double u : {0.74, 0.83, 0.91}) on(u, H * prof(u) * 1.12, 0, th, m.thin(H * 0.14), m.thin(L * 0.014), "fin", -30, 0, 0);
  }
  if (!puffer) on(0.74, -H * prof(0.74) * 1.02, 0, th, m.thin(H * 0.30), L * 0.055, "fin", 28, 0, 0);
  for (int s : {1, -1}) {
    const std::string fb = s > 0 ? "fin_l" : "fin_r";
    const double u = 0.30, x = s * W * prof(u) * 0.92, y = -H * prof(u) * 0.32;
    m.bone(fb, "body", x, y, zof(u));
    const double fl = L * (shark ? 0.17 : (tuna ? 0.14 : 0.10));
    m.taper(fb, 0, 0, 0, s * fl * (shark ? 0.9 : 0.6), -H * (shark ? 0.25 : 0.35), -fl * 0.75, m.thin(fl * 0.26), m.thin(fl * 0.06), "fin");
  }
  if (puffer)   // púas
    for (int i = 0; i < 30; i++) {
      const double u = 0.18 + 0.62 * ((i * 0.6180339887) - std::floor(i * 0.6180339887)), a = i * 2.39996;
      const double f = prof(u), x = std::cos(a) * W * f, y = std::sin(a) * H * f;
      double b0;
      const std::string b = bone_at(zof(u), b0);
      m.taper(b, x * 0.9, y * 0.9, zof(u) - b0, x * 1.22, y * 1.22, zof(u) - b0, m.thin(0), m.thin(0) * 0.7, "mark");
    }
  an.set("spine", names({"head", "t1", "t2", "t3"}));
  an.set("fins", names({"fin_l", "fin_r"}));
}

// ---------------------------------------------------------------- raya
void build_ray(Model& m, double L, double yc, Json& an) {   // L = envergadura
  const double t = m.thin(L * 0.045);
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.ell("body", 0, 0, 0.02 * L, L * 0.17, t * 1.7, L * 0.36, "flank");
  m.ell("body", 0, t * 0.9, 0.01 * L, L * 0.07, t * 1.2, L * 0.30, "back");
  m.ell("body", 0, 0, 0.34 * L, L * 0.08, t, L * 0.08, "flank");
  for (int s : {1, -1}) {
    const std::string a = s > 0 ? "wl1" : "wr1", b = s > 0 ? "wl2" : "wr2";
    m.bone(a, "body", s * L * 0.12, 0, 0);
    m.bone(b, a, s * L * 0.18, 0, -0.02 * L);
    m.ell(a, s * L * 0.08, 0, -0.01 * L, L * 0.15, t * 1.1, L * 0.26, "flank", 0, s * 18, 0);
    m.ell(b, s * L * 0.04, 0, -0.02 * L, L * 0.13, m.thin(t * 0.7), L * 0.13, "flank", 0, s * 28, 0);
    m.ell(b, s * L * 0.15, 0, -0.07 * L, L * 0.065, m.thin(t * 0.5), L * 0.055, "fin", 0, s * 35, 0);
    m.ell("body", s * L * 0.075, t * 1.7, 0.23 * L, m.px * 0.7, m.px * 0.7, m.px * 0.7, "eye");
    m.ell(a, s * L * 0.05, t * 0.95, 0.02 * L, L * 0.035, t * 0.5, L * 0.045, "mark");
    m.ell(b, s * L * 0.02, t * 0.65, -0.04 * L, L * 0.028, t * 0.4, L * 0.03, "mark");
  }
  m.ell("body", 0, t * 1.9, -0.12 * L, L * 0.03, t * 0.6, L * 0.05, "mark");
  m.bone("t1", "body", 0, 0, -0.30 * L);
  m.bone("t2", "t1", 0, 0, -0.26 * L);
  m.bone("t3", "t2", 0, 0, -0.22 * L);
  m.taper("t1", 0, 0, 0.02 * L, 0, 0, -0.26 * L, m.thin(L * 0.04), m.thin(L * 0.022), "back");
  m.taper("t2", 0, 0, 0, 0, 0, -0.22 * L, m.thin(L * 0.022), m.thin(L * 0.012), "back");
  m.taper("t3", 0, 0, 0, 0, 0, -0.18 * L, m.thin(L * 0.012), m.thin(0) * 0.8, "back");
  an.set("spine", names({"t1", "t2", "t3"}));
  an.set("wings", names({"wl1", "wl2", "wr1", "wr2"}));
}

// ---------------------------------------------------------------- pulpo
void build_octopus(Model& m, double L, double yc, Json& an) {
  const double R = L * 0.125;
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.bone("mantle", "body", 0, R * 0.6, -R * 0.4);
  m.ell("mantle", 0, R * 0.55, -R * 0.75, R * 1.05, R * 1.05, R * 1.35, "flank", 25, 0, 0);
  m.ell("mantle", 0, R * 1.05, -R * 0.9, R * 0.72, R * 0.66, R * 0.95, "back", 25, 0, 0);
  m.ell("body", 0, R * 0.35, R * 0.15, R * 0.95, R * 0.72, R * 0.80, "flank");
  for (int s : {1, -1}) {
    m.eye("body", s * R * 0.55, R * 0.85, R * 0.80, s * 0.4, 0.4, 0.8, true);
  }
  Json arms = Json::array(), angs = Json::array();
  const double seg = L * 0.175;
  const double th[8] = {22, -22, 66, -66, 112, -112, 158, -158};
  for (int i = 0; i < 8; i++) {
    const double a = th[i] * kDegToRad, dx = std::sin(a), dz = std::cos(a);
    const double curl = (th[i] > 0 ? 1 : -1) * 34.0 * kDegToRad;
    const double a2 = a + curl, a3 = a + curl * 2.2;
    const std::string b0 = "a" + std::to_string(i) + "_0", b1 = "a" + std::to_string(i) + "_1", b2 = "a" + std::to_string(i) + "_2";
    m.bone(b0, "body", dx * R * 0.6, 0, dz * R * 0.6);
    m.bone(b1, b0, dx * seg, -yc * 0.55, dz * seg);
    m.bone(b2, b1, std::sin(a2) * seg, -yc * 0.25, std::cos(a2) * seg);
    m.taper(b0, 0, 0, 0, dx * seg, -yc * 0.55, dz * seg, m.thin(R * 0.44), m.thin(R * 0.32), "flank");
    m.taper(b1, 0, 0, 0, std::sin(a2) * seg, -yc * 0.25, std::cos(a2) * seg, m.thin(R * 0.32), m.thin(R * 0.20), i % 2 ? "back" : "flank");
    m.taper(b2, 0, 0, 0, std::sin(a3) * seg * 0.85, m.px * 0.5, std::cos(a3) * seg * 0.85, m.thin(R * 0.17), m.thin(0), "fin");
    arms.push(names({b0, b1, b2}));
    angs.push(th[i]);
  }
  an.set("arms", arms);
  an.set("angles", angs);
}

// ---------------------------------------------------------------- calamar
void build_squid(Model& m, double L, double yc, Json& an) {
  const double R = L * 0.085;
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.bone("mantle", "body", 0, 0, 0);
  m.taper("mantle", 0, 0, 0.0, 0, 0, L * 0.42, R * 1.15, m.thin(R * 0.18), "flank");
  m.taper("mantle", 0, R * 0.55, 0.01 * L, 0, R * 0.45, L * 0.36, R * 0.75, m.thin(R * 0.1), "back");
  for (int s : {1, -1}) {
    const std::string f = s > 0 ? "fin_l" : "fin_r";
    m.bone(f, "mantle", s * R * 0.4, 0, L * 0.30);
    m.ell(f, s * R * 1.05, 0, -0.005 * L, R * 1.15, m.thin(R * 0.2), R * 0.85, "fin", 0, s * 38, 0);
    m.eye("body", s * R * 0.95, R * 0.20, -0.045 * L, s * 0.8, 0.55, 0.1, true);
  }
  m.ell("body", 0, 0, -0.04 * L, R * 0.92, R * 0.85, R * 0.95, "flank");
  Json arms = Json::array(), angs = Json::array();
  for (int i = 0; i < 8; i++) {
    const bool tentacle = i >= 6;
    const double xs = tentacle ? (i == 6 ? 0.35 : -0.35) : (i - 2.5) / 2.5;
    const double ys = tentacle ? -0.5 : (i % 2 ? 0.45 : -0.45);
    const double seg = L * (tentacle ? 0.17 : 0.12);
    const std::string b0 = "a" + std::to_string(i) + "_0", b1 = "a" + std::to_string(i) + "_1", b2 = "a" + std::to_string(i) + "_2";
    m.bone(b0, "body", xs * R * 0.75, ys * R * 0.6, -0.08 * L);
    m.bone(b1, b0, xs * R * 0.9, 0, -seg);
    m.bone(b2, b1, xs * R * 0.4, 0, -seg);
    m.taper(b0, 0, 0, 0, xs * R * 0.9, 0, -seg, m.thin(R * 0.30), m.thin(R * 0.20), "flank");
    m.taper(b1, 0, 0, 0, xs * R * 0.4, 0, -seg, m.thin(R * 0.20), m.thin(R * 0.14), "flank");
    m.taper(b2, 0, 0, 0, -xs * R * 0.3, 0, -seg * 0.8, m.thin(R * 0.14), m.thin(0), "flank");
    if (tentacle) m.ell(b2, -xs * R * 0.3, 0, -seg * 0.8, m.thin(R * 0.34), m.thin(R * 0.2), R * 0.55, "mark");
    arms.push(names({b0, b1, b2}));
    angs.push(xs * 30.0);
  }
  an.set("arms", arms);
  an.set("angles", angs);
  an.set("fins", names({"fin_l", "fin_r"}));
}

// ---------------------------------------------------------------- cangrejo y langosta
void build_crab(Model& m, double L, double yc, Json& an) {   // L = ancho con patas
  const double W = L * 0.24, D = L * 0.17, Hh = L * 0.085;
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.ell("body", 0, 0, 0, W, Hh, D, "flank");
  m.ell("body", 0, Hh * 0.55, -D * 0.05, W * 0.72, Hh * 0.62, D * 0.72, "back");
  m.ell("body", 0, -Hh * 0.55, D * 0.1, W * 0.75, Hh * 0.55, D * 0.75, "belly");
  for (int s : {1, -1}) {
    m.taper("body", s * W * 0.28, Hh * 0.6, D * 0.8, s * W * 0.36, Hh * 1.9, D * 1.05, m.thin(L * 0.014), m.thin(L * 0.012), "fin");
    m.ell("body", s * W * 0.36, Hh * 2.1, D * 1.07, std::max(m.px * 0.7, L * 0.028), std::max(m.px * 0.7, L * 0.028),
          std::max(m.px * 0.7, L * 0.028), "eye");
  }
  Json legs = Json::array();
  for (int s : {1, -1}) {
    for (int i = 0; i < 3; i++) {
      const std::string b = std::string(s > 0 ? "ll" : "lr") + std::to_string(i);
      const double z = D * (0.30 - 0.55 * i), zo = D * (0.70 - 1.45 * i);
      m.bone(b, "body", s * W * 0.82, -Hh * 0.2, z);
      const double kx = s * L * 0.17, ky = Hh * 1.5, fx = s * L * 0.27, fy = -yc + m.px * 0.4;
      m.taper(b, 0, 0, 0, kx, ky, (zo - z) * 0.6, m.thin(L * 0.028), m.thin(L * 0.022), "flank");
      m.taper(b, kx, ky, (zo - z) * 0.6, fx, fy, zo - z, m.thin(L * 0.022), m.thin(0), "fin");
      legs.push(b);
    }
    const std::string c = s > 0 ? "claw_l" : "claw_r";
    const double big = s > 0 ? 1.15 : 0.92;
    m.bone(c, "body", s * W * 0.70, 0, D * 0.65);
    m.taper(c, 0, 0, 0, s * L * 0.10, Hh * 0.2, L * 0.10, m.thin(L * 0.035), m.thin(L * 0.035), "flank");
    m.ell(c, s * L * 0.085, Hh * 0.3, L * 0.175, L * 0.065 * big, L * 0.052 * big, L * 0.095 * big, "back", 0, -s * 20, 0);
    m.taper(c, s * L * 0.11, Hh * 0.3, L * 0.23, s * L * 0.07, Hh * 0.2, L * 0.33, m.thin(L * 0.028 * big), m.thin(0), "mark");
    m.taper(c, s * L * 0.045, Hh * 0.2, L * 0.23, s * L * 0.015, Hh * 0.1, L * 0.31, m.thin(L * 0.022 * big), m.thin(0), "mark");
  }
  an.set("legs", legs);
  an.set("claws", names({"claw_l", "claw_r"}));
}

void build_lobster(Model& m, double L, double yc, Json& an) {
  const double R = L * 0.085;
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.ell("body", 0, 0, L * 0.07, R, R * 0.85, L * 0.15, "flank");
  m.ell("body", 0, R * 0.45, L * 0.06, R * 0.7, R * 0.55, L * 0.12, "back");
  m.taper("body", 0, R * 0.3, L * 0.19, 0, R * 0.45, L * 0.28, m.thin(R * 0.3), m.thin(0), "back");
  std::string parent = "body";
  Json spine = Json::array();
  double zp = -L * 0.06;
  double prev = 0;
  for (int i = 0; i < 4; i++) {
    const std::string b = "t" + std::to_string(i + 1);
    const double z = zp - i * L * 0.075, r = R * (0.95 - 0.12 * i);
    m.bone(b, parent, 0, 0, z - prev);
    m.ell(b, 0, 0, -L * 0.035, r, r * 0.72, L * 0.052, i % 2 ? "flank" : "back");
    parent = b;
    prev = z;
    spine.push(b);
  }
  for (int i = -2; i <= 2; i++)
    m.ell("t4", i * R * 0.45, 0, -L * 0.115 + std::abs(i) * L * 0.012, R * 0.34, m.thin(R * 0.16), L * 0.05,
          i == 0 ? "flank" : "fin", 0, -i * 17, 0);
  Json legs = Json::array();
  for (int s : {1, -1}) {
    const double er = std::max(m.px * 0.6, L * 0.018);
    m.ell("body", s * R * 0.55, R * 0.8, L * 0.20, er, er, er, "eye");
    const std::string an_ = s > 0 ? "ant_l" : "ant_r";
    m.bone(an_, "body", s * R * 0.35, R * 0.5, L * 0.20);
    m.taper(an_, 0, 0, 0, s * L * 0.13, R * 0.9, L * 0.12, m.thin(0) * 0.8, m.thin(0) * 0.8, "mark");
    m.taper(an_, s * L * 0.13, R * 0.9, L * 0.12, s * L * 0.30, R * 0.6, -L * 0.05, m.thin(0) * 0.8, m.thin(0) * 0.7, "mark");
    for (int i = 0; i < 3; i++) {
      const std::string b = std::string(s > 0 ? "ll" : "lr") + std::to_string(i);
      const double z = L * (0.09 - 0.065 * i);
      m.bone(b, "body", s * R * 0.75, -R * 0.3, z);
      m.taper(b, 0, 0, 0, s * L * 0.11, R * 0.1, -L * 0.015 * i, m.thin(L * 0.015), m.thin(L * 0.012), "fin");
      m.taper(b, s * L * 0.11, R * 0.1, -L * 0.015 * i, s * L * 0.15, -yc + m.px * 0.4, -L * 0.03 * i, m.thin(L * 0.012), m.thin(0), "fin");
      legs.push(b);
    }
    const std::string c = s > 0 ? "claw_l" : "claw_r";
    const double big = s > 0 ? 1.15 : 0.95;
    m.bone(c, "body", s * R * 0.8, 0, L * 0.14);
    m.taper(c, 0, 0, 0, s * L * 0.11, 0, L * 0.11, m.thin(L * 0.025), m.thin(L * 0.028), "flank");
    m.ell(c, s * L * 0.115, 0, L * 0.19, L * 0.055 * big, L * 0.040 * big, L * 0.095 * big, "back", 0, s * 6, 0);
    m.taper(c, s * L * 0.135, 0, L * 0.25, s * L * 0.115, 0, L * 0.34, m.thin(L * 0.022 * big), m.thin(0), "mark");
    m.taper(c, s * L * 0.085, 0, L * 0.25, s * L * 0.075, 0, L * 0.32, m.thin(L * 0.018 * big), m.thin(0), "mark");
  }
  an.set("spine", spine);
  an.set("legs", legs);
  an.set("claws", names({"claw_l", "claw_r"}));
  an.set("antennae", names({"ant_l", "ant_r"}));
}

// ---------------------------------------------------------------- medusa
void build_jelly(Model& m, double L, double yc, Json& an) {
  const double R = L * 0.30;
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.bone("bell", "body", 0, 0, 0);
  m.ell("bell", 0, R * 0.30, 0, R, R * 0.66, R, "flank");
  m.ell("bell", 0, R * 0.66, 0, R * 0.62, R * 0.36, R * 0.62, "back");
  for (int i = 0; i < 4; i++) {   // las cuatro gónadas
    const double a = (45 + 90 * i) * kDegToRad;
    m.ell("bell", std::sin(a) * R * 0.30, R * 0.93, std::cos(a) * R * 0.30, R * 0.17, R * 0.10, R * 0.17, "mark");
  }
  for (int i = 0; i < 12; i++) {
    const double a = 30 * i * kDegToRad;
    m.ell("bell", std::sin(a) * R * 0.90, R * 0.04, std::cos(a) * R * 0.90, m.thin(R * 0.18), m.thin(R * 0.16), m.thin(R * 0.18), "belly");
  }
  Json arms = Json::array(), angs = Json::array();
  const double seg = L * 0.23;
  for (int i = 0; i < 10; i++) {
    const bool oral = i >= 7;
    const double a = (oral ? 120.0 * (i - 7) + 20 : 360.0 * i / 7.0) * kDegToRad;
    const double rr = oral ? R * 0.20 : R * 0.82;
    const std::string b0 = "a" + std::to_string(i) + "_0", b1 = "a" + std::to_string(i) + "_1", b2 = "a" + std::to_string(i) + "_2";
    const double s = seg * (oral ? 0.72 : 1.0);
    m.bone(b0, "body", std::sin(a) * rr, 0, std::cos(a) * rr);
    m.bone(b1, b0, 0, -s, 0);
    m.bone(b2, b1, 0, -s, 0);
    const double r = oral ? R * 0.16 : R * 0.06;
    const char* mat = oral ? "belly" : "fin";
    m.taper(b0, 0, 0, 0, 0, -s, 0, m.thin(r), m.thin(r * 0.8), mat);
    m.taper(b1, 0, 0, 0, 0, -s, 0, m.thin(r * 0.8), m.thin(r * 0.6), mat);
    m.taper(b2, 0, 0, 0, 0, -s * 0.8, 0, m.thin(r * 0.6), m.thin(0) * 0.8, mat);
    arms.push(names({b0, b1, b2}));
    angs.push(a / kDegToRad);
  }
  an.set("arms", arms);
  an.set("angles", angs);
}

// ---------------------------------------------------------------- tortuga marina
void build_turtle(Model& m, double L, double yc, Json& an) {
  const double W = L * 0.27, D = L * 0.34, Hh = L * 0.12;
  m.bone("root", "", 0, 0, 0);
  m.bone("body", "root", 0, yc, 0);
  m.ell("body", 0, Hh * 0.25, -0.03 * L, W, Hh, D, "flank");
  m.ell("body", 0, Hh * 0.80, -0.04 * L, W * 0.66, Hh * 0.62, D * 0.74, "back");
  m.ell("body", 0, -Hh * 0.35, -0.02 * L, W * 0.88, Hh * 0.6, D * 0.88, "belly");
  for (int i = 0; i < 3; i++) m.ell("body", 0, Hh * (1.30 - 0.05 * std::abs(i - 1)), D * (0.42 - 0.42 * i) - 0.04 * L, W * 0.24, Hh * 0.18, D * 0.17, "mark");
  for (int s : {1, -1})
    for (int i = 0; i < 2; i++) m.ell("body", s * W * 0.60, Hh * 0.86, D * (0.22 - 0.48 * i) - 0.04 * L, W * 0.18, Hh * 0.2, D * 0.17, "mark");
  m.bone("head", "body", 0, 0, D * 0.85);
  m.taper("head", 0, 0, -0.02 * L, 0, Hh * 0.2, L * 0.09, L * 0.062, L * 0.055, "fin");
  m.ell("head", 0, Hh * 0.28, L * 0.125, L * 0.078, L * 0.068, L * 0.092, "fin");
  for (int s : {1, -1}) {
    const double er = std::max(m.px * 0.6, L * 0.018);
    m.ell("head", s * L * 0.072, Hh * 0.45, L * 0.15, er, er, er, "eye");
    const std::string f = s > 0 ? "fl" : "fr", b = s > 0 ? "bl" : "br";
    m.bone(f, "body", s * W * 0.82, 0, D * 0.50);
    m.taper(f, 0, 0, 0, s * L * 0.20, 0, -L * 0.04, m.thin(L * 0.05), m.thin(L * 0.055), "fin");
    m.ell(f, s * L * 0.27, 0, -L * 0.11, L * 0.13, m.thin(L * 0.022), L * 0.062, "fin", 0, s * 38, 0);
    m.bone(b, "body", s * W * 0.62, -Hh * 0.2, -D * 0.82);
    m.ell(b, s * L * 0.07, 0, -L * 0.07, L * 0.065, m.thin(L * 0.02), L * 0.11, "fin", 0, -s * 40, 0);
  }
  m.taper("body", 0, 0, -D * 0.95, 0, 0, -D * 1.18, m.thin(L * 0.025), m.thin(0), "fin");
  an.set("flippers", names({"fl", "fr", "bl", "br"}));
}

// ---------------------------------------------------------------- animador
class FishAnim : public Animator {
 public:
  using Animator::Animator;

  std::vector<int> group(const char* key) const {
    std::vector<int> out;
    if (const Json* j = cfg_.find(key))
      for (const Json& n : j->items()) out.push_back(skel_.require(n.str()));
    return out;
  }

  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    plan_ = cfg_.get_str("plan", "fish");
    L_ = cfg_.get_num("L", 0.5);
    body_ = skel_.require("body");
    spine_ = group("spine"); fins_ = group("fins"); wings_ = group("wings"); legs_ = group("legs");
    claws_ = group("claws"); ant_ = group("antennae"); flip_ = group("flippers");
    arms_.clear(); ang_.clear();
    if (const Json* a = cfg_.find("arms")) {
      for (const Json& c : a->items()) {
        std::vector<int> v;
        for (const Json& n : c.items()) v.push_back(skel_.require(n.str()));
        arms_.push_back(v);
      }
      for (const Json& v : cfg_.get("angles").items()) ang_.push_back(v.num());
    }
    mantle_ = skel_.index("mantle"); bell_ = skel_.index("bell"); head_ = skel_.index("head");
    std::vector<Clip> out;
    auto add = [&](const char* name, int dflt, double fps, Pose (FishAnim::*fn)(double) const) {
      Clip c;
      c.name = name;
      auto it = frames.find(name);
      c.frames = it != frames.end() && it->second > 0 ? it->second : dflt;
      c.fps = fps; c.loop = true; c.kind = "idle";
      c.fn = [this, fn](double ph) { return (this->*fn)(ph); };
      out.push_back(std::move(c));
    };
    add("swim", 8, plan_ == "jelly" ? 6 : 10, &FishAnim::swim);
    add("idle", 8, 5, &FishAnim::hover);
    add("dart", 6, 16, &FishAnim::dart);
    if (plan_ == "jelly") add("pulse", 8, 7, &FishAnim::swim);
    if (plan_ == "crab") add("sidewalk", 8, 10, &FishAnim::walk_floor);
    if (plan_ == "lobster") add("walk", 8, 9, &FishAnim::walk_floor);
    if (plan_ == "octopus") {
      add("crawl", 8, 8, &FishAnim::walk_floor);
      add("jet", 8, 9, &FishAnim::dart);
    }
    return out;
  }

 private:
  static double s2(double x) { return std::sin(2 * kPi * x); }

  // onda corporal: el desfase crece hacia la cola
  void wave(Pose& p, double phi, double amp, double turns = 1.0) const {
    static const double k[4] = {-0.28, 0.55, 0.95, 1.25};
    const size_t off = spine_.size() >= 4 ? 0 : 1;
    for (size_t i = 0; i < spine_.size() && i + off < 4; i++)
      p.r(spine_[i], 0.0, amp * k[i + off] * s2(phi * turns - 0.17 * (double)(i + off)));
  }
  void pect(Pose& p, double phi, double amp, double base) const {
    for (size_t i = 0; i < fins_.size(); i++) {
      const double sg = i == 0 ? 1.0 : -1.0;
      p.r(fins_[i], 0.0, sg * (base + amp * s2(phi)), sg * amp * 0.6 * s2(phi - 0.2));
    }
  }
  void flap(Pose& p, double phi, double amp) const {
    for (size_t i = 0; i < wings_.size(); i++) {   // wl1 wl2 wr1 wr2
      const double sg = i < 2 ? 1.0 : -1.0, lag = (i % 2) ? 0.18 : 0.0;
      p.r(wings_[i], 0.0, 0.0, sg * amp * ((i % 2) ? 1.3 : 1.0) * s2(phi - lag));
    }
  }
  // brazos/tentáculos: ondulación lateral (yaw) y vertical (desplazamiento), 'close' los recoge hacia la dirección 0
  void arms(Pose& p, double phi, double yaw, double lift, double close) const {
    for (size_t a = 0; a < arms_.size(); a++) {
      const double ph = phi + 0.37 * (double)a;
      if (close != 0.0) p.r(arms_[a][0], 0.0, -ang_[a] * close);
      for (size_t i = 0; i < arms_[a].size(); i++) {
        p.r(arms_[a][i], 0.0, yaw * (0.5 + 0.4 * (double)i) * s2(ph - 0.2 * (double)i));
        if (i) p.o(arms_[a][i], 0.0, lift * L_ * (double)i * std::max(0.0, s2(ph - 0.15 * (double)i)));
      }
    }
  }
  void flippers(Pose& p, double phi, double amp) const {
    for (size_t i = 0; i < flip_.size(); i++) {
      const double sg = i % 2 ? -1.0 : 1.0;
      const bool front = i < 2;
      const double ph = front ? phi : phi - 0.3;
      p.r(flip_[i], 0.0, sg * amp * (front ? 0.55 : 0.4) * std::sin(2 * kPi * ph + 1.4), sg * amp * (front ? 1.0 : 0.45) * s2(ph));
    }
  }
  void legset(Pose& p, double phi, double amp, double lift) const {
    for (size_t i = 0; i < legs_.size(); i++) {
      const size_t half = legs_.size() / 2;
      const double sg = i < half ? 1.0 : -1.0;
      const double ph = phi + 0.5 * (double)((i % half + i / half) % 2);
      p.r(legs_[i], 0.0, 0.0, sg * amp * 0.7 * s2(ph));
      p.r(legs_[i], 0.0, amp * 0.6 * s2(ph + 0.25));
      p.o(legs_[i], 0.0, lift * L_ * std::max(0.0, s2(ph + 0.25)));
    }
  }
  void claws(Pose& p, double phi, double amp, double base) const {
    for (size_t i = 0; i < claws_.size(); i++) {
      const double sg = i == 0 ? 1.0 : -1.0;
      p.r(claws_[i], base * 0.3, sg * (base + amp * s2(phi + 0.3 * (double)i)));
    }
  }
  void ants(Pose& p, double phi) const {
    for (size_t i = 0; i < ant_.size(); i++) p.r(ant_[i], 5 * s2(phi + 0.3 * (double)i), 8 * s2(phi + 0.45 * (double)i));
  }
  void bell(Pose& p, double phi, double depth) const {
    if (bell_ < 0) return;
    const double c = std::pow(0.5 - 0.5 * std::cos(2 * kPi * phi), 1.6);   // contracción rápida, apertura lenta
    p.s(bell_, 1.0 - depth * c, 1.0 + depth * 1.1 * c, 1.0 - depth * c);
    p.o(body_, 0.0, depth * 0.55 * L_ * std::max(0.0, s2(phi - 0.1)));
    for (auto& a : arms_) {
      p.o(a[0], 0.0, 0.0, 0.0);
      for (size_t i = 0; i < a.size(); i++)
        p.r(a[i], 9.0 * s2(phi - 0.18 * (double)i - 0.2), 0.0, 9.0 * s2(phi - 0.18 * (double)i - 0.45));
    }
  }

  Pose swim(double phi) const {
    Pose p(skel_.size());
    if (plan_ == "fish") {
      wave(p, phi, 22.0); pect(p, phi, 14.0, 4.0);
      p.r(body_, 0.0, 3.0 * s2(phi + 0.25));
    } else if (plan_ == "ray") {
      flap(p, phi, 24.0); wave(p, phi, 9.0);
      p.o(body_, 0.0, 0.025 * L_ * s2(phi + 0.25));
    } else if (plan_ == "turtle") {
      flippers(p, phi, 32.0);
      p.o(body_, 0.0, 0.02 * L_ * s2(phi - 0.2));
      if (head_ >= 0) p.r(head_, 4.0 * s2(phi - 0.3));
    } else if (plan_ == "squid") {
      arms(p, phi, 6.0, 0.012, 0.0);
      for (size_t i = 0; i < fins_.size(); i++) p.r(fins_[i], 0.0, 0.0, (i ? -22.0 : 22.0) * s2(phi));
      p.o(body_, 0.0, 0.02 * L_ * s2(phi));
    } else if (plan_ == "octopus") {
      arms(p, phi, 16.0, 0.035, 0.0);
      p.o(body_, 0.0, 0.05 * L_ + 0.03 * L_ * s2(phi));
    } else if (plan_ == "jelly") {
      bell(p, phi, 0.28);
    } else if (plan_ == "crab") {   // nadando: flota y rema
      p.o(body_, 0.0, 0.22 * L_ + 0.03 * L_ * s2(phi));
      legset(p, phi, 26.0, 0.0); claws(p, phi, 7.0, 0.0);
    } else {   // langosta
      p.o(body_, 0.0, 0.10 * L_ + 0.02 * L_ * s2(phi));
      legset(p, phi, 22.0, 0.0); ants(p, phi);
      for (size_t i = 0; i < spine_.size(); i++) p.r(spine_[i], 7.0 * s2(phi - 0.12 * (double)i));
    }
    return p;
  }

  Pose hover(double phi) const {
    Pose p(skel_.size());
    const double bob = 0.018 * L_ * s2(phi);
    if (plan_ == "fish") {
      wave(p, phi, 6.0); pect(p, phi * 2, 22.0, 14.0);
      p.o(body_, 0.0, bob);
    } else if (plan_ == "ray") {
      flap(p, phi, 7.0); wave(p, phi, 4.0);
      p.o(body_, 0.0, bob * 0.5);
    } else if (plan_ == "turtle") {
      flippers(p, phi, 9.0);
      p.o(body_, 0.0, bob);
      if (head_ >= 0) p.r(head_, 0.0, 9.0 * s2(phi));
    } else if (plan_ == "squid") {
      arms(p, phi, 4.0, 0.006, 0.0);
      for (size_t i = 0; i < fins_.size(); i++) p.r(fins_[i], 0.0, 0.0, (i ? -14.0 : 14.0) * s2(phi * 2));
      p.o(body_, 0.0, bob);
    } else if (plan_ == "octopus") {
      arms(p, phi, 5.0, 0.012, 0.0);
      if (mantle_ >= 0) { const double br = 0.5 - 0.5 * std::cos(4 * kPi * phi); p.s(mantle_, 1 + 0.08 * br, 1 + 0.08 * br, 1 + 0.05 * br); }
    } else if (plan_ == "jelly") {
      bell(p, phi, 0.11);
    } else {
      claws(p, phi, 9.0, 0.0); ants(p, phi);
      p.o(body_, 0.0, bob * 0.35);
    }
    return p;
  }

  Pose dart(double phi) const {
    Pose p(skel_.size());
    if (plan_ == "fish") {
      wave(p, phi, 36.0); pect(p, phi, 4.0, 46.0);
      p.r(body_, 0.0, 6.0 * s2(phi + 0.25));
      if (std::fabs(L_) > 0) p.o(body_, 0.0, 0.0, 0.05 * L_ * s2(phi + 0.1));
    } else if (plan_ == "ray") {
      flap(p, phi, 36.0); wave(p, phi, 14.0);
    } else if (plan_ == "turtle") {
      flippers(p, phi, 50.0);
      p.o(body_, 0.0, 0.03 * L_ * s2(phi - 0.2), 0.04 * L_ * s2(phi));
    } else if (plan_ == "squid") {
      const double c = 0.5 - 0.5 * std::cos(2 * kPi * phi);
      arms(p, phi, 2.0, 0.0, 0.5 + 0.3 * c);
      if (mantle_ >= 0) p.s(mantle_, 1 - 0.22 * c, 1 - 0.22 * c, 1 + 0.08 * c);
      p.o(body_, 0.0, 0.0, 0.08 * L_ * s2(phi - 0.1));
    } else if (plan_ == "octopus") {   // chorro: avanza con el manto por delante y los brazos recogidos detrás
      const double c = 0.5 - 0.5 * std::cos(2 * kPi * phi);
      p.r(body_, 0.0, 180.0);
      p.o(body_, 0.0, 0.14 * L_ + 0.04 * L_ * s2(phi), 0.07 * L_ * s2(phi - 0.1));
      arms(p, phi, 4.0 * (1 - c) + 2.0, 0.0, 0.62 + 0.3 * c);
      if (mantle_ >= 0) p.s(mantle_, 1 - 0.2 * c, 1 - 0.16 * c, 1 + 0.14 * c);
    } else if (plan_ == "jelly") {
      bell(p, phi, 0.40);
    } else if (plan_ == "crab") {
      legset(p, phi * 2, 22.0, 0.05); claws(p, phi, 14.0, -18.0);
      p.o(body_, 0.05 * L_ * s2(phi), 0.02 * L_, 0.0);
    } else {   // langosta: coletazo, sale disparada hacia atrás
      const double c = std::pow(0.5 - 0.5 * std::cos(2 * kPi * phi), 0.7);
      for (size_t i = 0; i < spine_.size(); i++) p.r(spine_[i], -26.0 * c);
      p.o(body_, 0.0, 0.08 * L_ * c, -0.09 * L_ * s2(phi));
      claws(p, phi, 0.0, -14.0); ants(p, phi);
    }
    return p;
  }

  Pose walk_floor(double phi) const {
    Pose p(skel_.size());
    if (plan_ == "crab") {
      legset(p, phi, 17.0, 0.07); claws(p, phi, 5.0, 0.0);
      p.o(body_, 0.018 * L_ * s2(phi), 0.012 * L_ * std::fabs(s2(phi)), 0.0);
      p.r(body_, 0.0, 0.0, 3.5 * s2(phi));
    } else if (plan_ == "lobster") {
      legset(p, phi, 15.0, 0.05); claws(p, phi, 4.0, 0.0); ants(p, phi);
      p.o(body_, 0.0, 0.008 * L_ * std::fabs(s2(phi)), 0.0);
    } else {   // pulpo: los brazos tiran del cuerpo por turnos
      arms(p, phi, 20.0, 0.06, 0.0);
      p.o(body_, 0.0, 0.025 * L_ * std::fabs(s2(phi)), 0.0);
      p.r(body_, 3.0 * s2(phi), 0.0, 4.0 * s2(phi));
    }
    return p;
  }

  std::string plan_;
  double L_ = 0.5;
  int body_ = 0, mantle_ = -1, bell_ = -1, head_ = -1;
  std::vector<int> spine_, fins_, wings_, legs_, claws_, ant_, flip_;
  std::vector<std::vector<int>> arms_;
  std::vector<double> ang_;
};

Json opt(const char* id, const char* label) {
  Json o = Json::object();
  o.set("id", id); o.set("label_es", label);
  return o;
}
Json field(const char* id, const char* label, const char* type, Json mn, Json mx, Json step, Json def, Json options, const char* group) {
  Json f = Json::object();
  f.set("id", id); f.set("label_es", label); f.set("type", type); f.set("min", mn); f.set("max", mx); f.set("step", step);
  f.set("default", def); f.set("options", options); f.set("group", group);
  return f;
}

}  // namespace

const Json& fish_schema() {
  static const Json schema = [] {
    Json a = Json::array(), sp = Json::array(), lk = Json::array();
    for (const Species& s : species()) sp.push(opt(s.id, s.label));
    lk.push(opt("normal", "Normal"));
    lk.push(opt("sombra", "Sombra bajo el agua"));
    a.push(field("species", "Especie", "enum", Json(), Json(), Json(), "trucha", sp, "cuerpo"));
    a.push(field("talla", "Talla (dentro del rango real)", "float", 0.0, 1.0, 0.01, 0.5, Json::array(), "cuerpo"));
    a.push(field("variante", "Color y dibujo", "int", 0, 999, 1, 0, Json::array(), "color"));
    a.push(field("look", "Aspecto", "enum", Json(), Json(), Json(), "normal", lk, "color"));
    a.push(field("ampliar", "Ampliar especies pequeñas", "bool", Json(), Json(), Json(), true, Json::array(), "cuerpo"));
    return a;
  }();
  return schema;
}

Json fish_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("species", species()[(size_t)(rng.random() * (double)species().size())].id);
  p.set("talla", std::round(rng.random() * 100.0) / 100.0);
  p.set("variante", (int64_t)(rng.next_u32() % 1000u));
  p.set("look", "normal");
  p.set("ampliar", true);
  return p;
}

Json fish_build(const Json& p) {
  const Species& sp = find_species(p.get("species").str());
  const double talla = p.get("talla").num();
  const int var = (int)p.get("variante").as_int();
  const bool shadow_look = p.get("look").str() == "sombra";
  const double real = sp.lo + talla * (sp.hi - sp.lo);
  // largo mínimo en pantalla (mini sprite ampliado)
  // Curva continua: conserva el orden de tamaños entre especies y nunca encoge.
  const double base_px = sp.plan == Plan::Fish ? 14.0 : (sp.plan == Plan::Squid || sp.plan == Plan::Octopus ? 22.0 : 17.0);
  const double L = p.get("ampliar").as_bool() ? std::max(real, base_px / 24.0 + real * 0.4) : real;
  const Look& lk = sp.looks[(size_t)var % sp.looks.size()];

  Model m;
  Json an = Json::object();
  an.set("type", "fish");
  an.set("L", L);
  double yc = 0, shx = 0.3 * L, shz = 0.45 * L, fit = L * 1.3;
  const char* plan = "fish";
  switch (sp.plan) {
    case Plan::Fish: yc = sp.depth * L * 0.95 + 0.04; build_fish(m, sp, L, yc, an); shx = sp.width * L * 0.5; break;
    case Plan::Ray: plan = "ray"; yc = 0.18 * L; build_ray(m, L, yc, an); shx = 0.4 * L; break;
    case Plan::Octopus: plan = "octopus"; yc = 0.13 * L; build_octopus(m, L, yc, an); shx = shz = 0.38 * L; break;
    case Plan::Squid: plan = "squid"; yc = 0.20 * L; build_squid(m, L, yc, an); shx = 0.12 * L; break;
    case Plan::Crab: plan = "crab"; yc = 0.14 * L; build_crab(m, L, yc, an); shx = 0.38 * L; shz = 0.22 * L; break;
    case Plan::Lobster: plan = "lobster"; yc = 0.11 * L; build_lobster(m, L, yc, an); shx = 0.18 * L; break;
    case Plan::Jelly: plan = "jelly"; yc = 0.75 * L; build_jelly(m, L, yc, an); shx = shz = 0.22 * L; break;
    case Plan::Turtle: plan = "turtle"; yc = 0.14 * L; build_turtle(m, L, yc, an); shx = 0.32 * L; shz = 0.4 * L; break;
  }
  an.set("plan", plan);

  Json mats = Json::object();
  if (shadow_look) m.details = Json::array();
  const char* keys[7] = {"back", "flank", "belly", "fin", "mark", "eye", "sclera"};
  const char* cols[7] = {lk.back, lk.flank, lk.belly, lk.fin, lk.mark, "#141018", "#f4f0e4"};
  for (int i = 0; i < 7; i++) {
    bool used = false;
    for (const Json& pt : m.parts.items()) used |= pt.get("material").str() == keys[i];
    for (const Json& d : m.details.items()) used |= d.get("mat").str() == keys[i];
    if (!used) continue;
    Json mt = Json::object();
    if (shadow_look) {   // silueta plana: el juego la dibuja semitransparente bajo la superficie
      Json r = Json::array();
      r.push("#16384e");
      mt.set("ramp", r);
    } else if (i >= 5) {
      Json r = Json::array();
      r.push(std::string(cols[i]));
      mt.set("ramp", r);
      mt.set("keep", true);
    } else {
      mt.set("ramp", ramp(cols[i]));
    }
    if (!shadow_look && sp.mark == Mark::Spots && sp.plan != Plan::Ray && sp.plan != Plan::Turtle && (i == 0 || i == 1)) {
      Json pt = Json::object();
      pt.set("mat", "mark"); pt.set("cut", 0.60); pt.set("scale", std::max(m.px * 1.6, L * 0.075));
      pt.set("seed", (int64_t)(var + i * 31));
      mt.set("patch", pt);
    }
    mats.set(keys[i], mt);
  }
  if (!mats.has("mark")) {   // el dibujo por manchas necesita su material aunque ninguna parte lo use
    bool need = false;
    for (const auto& kv : mats.members()) need |= kv.second.find("patch") != nullptr;
    if (need) {
      Json mt = Json::object();
      mt.set("ramp", ramp(lk.mark));
      mats.set("mark", mt);
    }
  }

  Json out = Json::object();
  out.set("name", std::string(sp.id));
  out.set("fit", fit);
  out.set("bones", m.bones);
  out.set("parts", m.parts);
  out.set("materials", mats);
  if (m.details.size()) out.set("pixel_details", m.details);
  Json sh = Json::object();
  sh.set("rx", shx); sh.set("rz", shz);
  out.set("shadow", sh);
  const bool flat = sp.plan == Plan::Ray || sp.plan == Plan::Crab || sp.plan == Plan::Lobster || sp.plan == Plan::Turtle;
  out.set("icon_yaw", flat ? -35.0 : (sp.plan == Plan::Squid ? -70.0 : (sp.plan == Plan::Fish ? -78.0 : -20.0)));
  Json meta = Json::object();
  meta.set("species", sp.id);
  meta.set("label_es", sp.label);
  meta.set("water", sp.water);
  meta.set("real_length_m", std::round(real * 1000.0) / 1000.0);
  meta.set("shown_length_m", std::round(L * 1000.0) / 1000.0);
  meta.set("units_per_m", 1.0);
  out.set("meta", meta);
  out.set("animator", an);
  return out;
}

std::unique_ptr<Animator> make_fish_animator(const Asset& asset, double upp) {
  return std::unique_ptr<Animator>(new FishAnim(asset, upp));
}

}  // namespace pm
