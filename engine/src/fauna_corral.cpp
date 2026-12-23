// © 2026 Byleem Codex.
// Fauna de corral. Modelos en metros (1 unidad = 1 m), +z = frente, +x = lado izquierdo del animal.
// Regla de legibilidad (ver catalog/README.md): k = clamp(8 px / alto_real_px a 24 px/m, 1, 1.5).
#include "fauna_corral.hpp"
#include <algorithm>
#include <cmath>
#include <vector>
#include "mathx.hpp"

namespace pm {
namespace {

using Strs = std::vector<std::string>;
double r3(double x) { return py_round_digits(x, 3); }
double lerp(double a, double b, double t) { return a + (b - a) * t; }
Json V(double x, double y, double z) { return Json::vec3(x, y, z); }
std::string pstr(const Json& p, const char* k) { return p.get(k).str(); }
double pnum(const Json& p, const char* k) { return p.get(k).num(); }
double readable_k(const Json& p, double real_h_m) {
  if (!p.get("readable").as_bool()) return 1.0;
  return std::fmin(1.5, std::fmax(1.0, 8.0 / (real_h_m * 24.0)));
}

// ---------------------------------------------------------------- constructor
struct Mdl {
  double k = 1.0;
  Json bones = Json::object(), parts = Json::array(), mats = Json::object(), tips = Json::array();
  Mdl() {
    Json r = Json::object();
    r.set("parent", Json());
    bones.set("root", r);
  }
  Json P(double x, double y, double z) const { return V(x * k, y * k, z * k); }
  void bone(const std::string& n, const std::string& parent, double x, double y, double z) {
    Json o = Json::object();
    o.set("parent", parent);
    o.set("pos", P(x, y, z));
    bones.set(n, o);
  }
  Json base(const std::string& n, const std::string& b, const char* shape, const std::string& m) {
    Json o = Json::object();
    o.set("name", n); o.set("bone", b); o.set("shape", shape); o.set("material", m);
    return o;
  }
  void ell(const std::string& n, const std::string& b, double x, double y, double z, double sx, double sy, double sz,
           const std::string& m, double rx = 0, double ry = 0, double rz = 0) {
    Json o = base(n, b, "ellipsoid", m);
    o.set("pos", P(x, y, z)); o.set("size", P(sx, sy, sz));
    if (rx != 0 || ry != 0 || rz != 0) o.set("rot", V(rx, ry, rz));
    parts.push(o);
  }
  void tap(const std::string& n, const std::string& b, double ax, double ay, double az, double bx, double by, double bz,
           double r0, double r1, const std::string& m) {
    Json o = base(n, b, "taper", m);
    o.set("from", P(ax, ay, az)); o.set("to", P(bx, by, bz)); o.set("radius", r0 * k); o.set("radius2", r1 * k);
    parts.push(o);
  }
  // ojo con radio mínimo de ~0,23 px: se ve como 1 px oscuro en los animales pequeños sin tapar la cabeza
  void eyeball(const std::string& n, const std::string& b, double x, double y, double z, double r) {
    const double rr = std::fmax(r, 0.0095 / k);
    ell(n, b, x, y, z, rr, rr * 1.1, rr, "eye");
  }
  // punto de apoyo para asentar el animal en el suelo
  void tip(const std::string& b, double x, double y, double z) {
    Json o = Json::object();
    o.set("bone", b); o.set("p", P(x, y, z));
    tips.push(o);
  }
  void ramp(const std::string& n, const char* a, const char* b, const char* c, const char* d) {
    Json l = Json::array();
    l.push(a); l.push(b); l.push(c); l.push(d);
    Json m = Json::object();
    m.set("ramp", l);
    mats.set(n, m);
  }
  void eye() {
    Json l = Json::array();
    l.push("#140d12");
    Json m = Json::object();
    m.set("ramp", l); m.set("keep", true);
    mats.set("eye", m);
  }
  void alias(const std::string& n, const std::string& of) { mats.set(n, mats.get(of)); }
  void patch(const std::string& n, const std::string& other, double cut, double scale, int64_t seed) {
    Json m = mats.get(n), pt = Json::object();
    pt.set("mat", other); pt.set("cut", cut); pt.set("scale", scale * k); pt.set("seed", seed);
    m.set("patch", pt);
    mats.set(n, m);
  }
  Json out(const char* name, const char* species, double fit, double rx, double rz, Json an) {
    Json o = Json::object();
    o.set("name", name);
    o.set("fit", fit * k);
    o.set("bones", bones); o.set("parts", parts); o.set("materials", mats);
    Json sh = Json::object();
    sh.set("rx", rx * k); sh.set("rz", rz * k);
    o.set("shadow", sh);
    an.set("type", "corral"); an.set("species", species); an.set("k", k); an.set("tips", tips);
    o.set("animator", an);
    Json meta = Json::object();
    meta.set("readable_scale", k);
    o.set("meta", meta);
    return o;
  }
};

const char* side(int sg) { return sg > 0 ? "l" : "r"; }

// ---------------------------------------------------------------- muestreo
Json common_sample(PCG32& rng, const Strs& kinds, const Strs& breeds) {
  Json p = Json::object();
  p.set("kind", rng.choice(kinds));
  p.set("breed", rng.choice(breeds));
  p.set("size", r3(rng.uniform(0.95, 1.05)));
  p.set("pattern", (int64_t)(rng.next_u32() % 1000u));
  p.set("readable", true);
  return p;
}

}  // namespace

Json rabbit_sample(PCG32& rng) { return common_sample(rng, {"doe", "buck", "kit"}, {"white", "brown", "grey", "lop", "wild"}); }
Json chicken_sample(PCG32& rng) { return common_sample(rng, {"hen", "hen", "rooster", "chick"}, {"white", "redbrown", "black", "speckled"}); }
Json duck_sample(PCG32& rng) { return common_sample(rng, {"hen", "drake", "duckling"}, {"mallard", "white"}); }
Json horse_sample(PCG32& rng) { return common_sample(rng, {"mare", "stallion", "foal"}, {"bay", "black", "chestnut", "grey", "palomino", "pinto"}); }

// ================================================================ conejo
// Lomo del adulto a ~0,22 m, cuerpo ~0,40 m; gazapo ~0,10 m de alto.
Json rabbit_build(const Json& p) {
  const std::string kind = pstr(p, "kind"), breed = pstr(p, "breed");
  const bool kit = kind == "kit", buck = kind == "buck", wild = breed == "wild", lop = breed == "lop";
  Mdl m;
  const double age = kit ? 0.50 : (buck ? 1.04 : 1.0);
  m.k = age * pnum(p, "size") * readable_k(p, kit ? 0.11 : 0.22);
  const double hd = kit ? 1.28 : (buck ? 1.08 : 1.0);   // cabeza grande en crías y machos
  const double lg = wild ? 1.22 : 1.0;                    // patas y orejas de liebre
  const double fat = wild ? 0.86 : (kit ? 1.08 : 1.0);
  const double el = (wild ? 0.19 : (lop ? 0.17 : 0.16)) * (kit ? 0.85 : 1.0);

  const double hy = 0.13 * lg;
  m.bone("body", "root", 0, hy, 0);
  m.bone("head", "body", 0, 0.08, 0.15);
  m.bone("nose", "head", 0, -0.01, 0.09 * hd);
  m.bone("ear_l", "head", 0.038 * hd, 0.055 * hd, -0.01);
  m.bone("ear_r", "head", -0.038 * hd, 0.055 * hd, -0.01);
  m.bone("tail", "body", 0, 0.02, -0.17);

  m.ell("rump", "body", 0, 0.015, -0.065, 0.095 * fat, 0.105 * fat, 0.12, "coat");
  m.ell("chest", "body", 0, 0.0, 0.065, 0.075 * fat, 0.083 * fat, 0.105, "coat");
  m.ell("belly", "body", 0, -0.042, 0.02, 0.07 * fat, 0.05, 0.11, "belly");
  m.ell("bib", "body", 0, -0.005, 0.135, 0.048, 0.06, 0.045, "belly");
  m.tap("neck", "body", 0, 0.02, 0.09, 0, 0.065, 0.14, 0.06, 0.05 * hd, "coat");

  m.ell("skull", "head", 0, 0.012, 0.01, 0.060 * hd, 0.062 * hd, 0.068 * hd, "face");
  m.ell("cheek_l", "head", 0.028 * hd, -0.012, 0.035 * hd, 0.038 * hd, 0.036 * hd, 0.042 * hd, "face");
  m.ell("cheek_r", "head", -0.028 * hd, -0.012, 0.035 * hd, 0.038 * hd, 0.036 * hd, 0.042 * hd, "face");
  m.ell("muzzle", "nose", 0, 0.0, -0.01, 0.03 * hd, 0.028 * hd, 0.032 * hd, "muzzle");
  m.ell("nosetip", "nose", 0, 0.006, 0.02 * hd, 0.013, 0.012, 0.011, "pink");
  for (int sg : {1, -1}) {
    const std::string s = side(sg), eb = "ear_" + s;
    m.eyeball("eye_" + s, "head", sg * 0.054 * hd, 0.022 * hd, 0.045 * hd, 0.019);
    if (lop) {   // orejas caídas a los lados
      m.ell(eb, eb, sg * 0.05, -0.065, -0.005, 0.027, el * 0.6, 0.042, "ear", 0, 0, sg * 24);
      m.ell(eb + "_root", eb, sg * 0.02, -0.004, -0.008, 0.036, 0.028, 0.036, "ear");
    } else {
      m.ell(eb, eb, sg * 0.006, el * 0.5, -0.008, 0.024, el * 0.55, 0.019, "ear", -8, 0, -sg * 12);
      m.ell(eb + "_in", eb, sg * 0.006, el * 0.48, 0.004, 0.011, el * 0.4, 0.008, "pink", -8, 0, -sg * 12);
      if (wild) m.ell(eb + "_tip", eb, sg * 0.016, el * 0.9, -0.015, 0.024, el * 0.2, 0.021, "tip", -8, 0, -sg * 12);
    }
  }
  m.ell("tailpuff", "tail", 0, 0.012, -0.012, 0.045, 0.048, 0.04, "tailm");

  for (int sg : {1, -1}) {
    const std::string s = side(sg);
    // mano: pata corta y recta
    m.bone("fore_" + s, "body", sg * 0.045 * fat, -0.035, 0.11);
    m.tap("foreleg_" + s, "fore_" + s, 0, 0.01, 0, 0, -(hy - 0.035) + 0.018, 0.005, 0.028, 0.020, "coat");
    m.ell("forepaw_" + s, "fore_" + s, 0, -(hy - 0.035) + 0.014, 0.018, 0.022, 0.016, 0.032, "feet");
    m.tip("fore_" + s, 0, -(hy - 0.035) - 0.002, 0.018);
    // pata trasera: muslo redondo y pie largo
    m.bone("hind_" + s, "body", sg * 0.07 * fat, -0.015, -0.075);
    m.ell("haunch_" + s, "hind_" + s, sg * 0.008, -0.012, 0.0, 0.045 * fat, 0.075, 0.085, "coat", 25, 0, 0);
    m.tap("shank_" + s, "hind_" + s, 0, -0.04, 0.035, 0, -(hy - 0.015) + 0.025, -0.035 * lg, 0.028, 0.02, "coat");
    m.bone("hfoot_" + s, "hind_" + s, 0, -(hy - 0.015) + 0.022, -0.035 * lg);
    m.ell("hfoot_" + s, "hfoot_" + s, 0, -0.004, 0.055 * lg, 0.024, 0.018, 0.078 * lg, "feet");
    m.tip("hfoot_" + s, 0, -0.022, 0.02);
    m.tip("hfoot_" + s, 0, -0.022, 0.11 * lg);
  }

  if (breed == "white") {
    m.ramp("coat", "#948a9c", "#c4bcc8", "#e8e3e8", "#fdfaf4"); m.alias("face", "coat"); m.alias("ear", "coat");
    m.alias("belly", "coat"); m.alias("muzzle", "coat"); m.alias("feet", "coat"); m.alias("tailm", "coat");
  } else if (breed == "brown") {
    m.ramp("coat", "#4a2a18", "#714426", "#9c6638", "#c48e54"); m.alias("face", "coat"); m.alias("ear", "coat");
    m.ramp("belly", "#8a6a48", "#b8966c", "#dcc094", "#f4e0b8"); m.alias("muzzle", "belly"); m.alias("feet", "coat"); m.alias("tailm", "belly");
  } else if (breed == "grey") {
    m.ramp("coat", "#3a3a48", "#585a6a", "#7c808e", "#a8aeb8"); m.alias("face", "coat"); m.alias("ear", "coat");
    m.ramp("belly", "#8c8a94", "#b4b2bc", "#d8d6dc", "#f4f2f4"); m.alias("muzzle", "belly"); m.alias("feet", "belly"); m.alias("tailm", "belly");
  } else if (lop) {   // belier: crema con orejas y hocico tostados
    m.ramp("coat", "#8a6840", "#b89464", "#ddbc8a", "#f6dcac"); m.alias("face", "coat");
    m.ramp("ear", "#3c2014", "#5a321e", "#7c4a2c", "#a0683e"); m.ramp("belly", "#a89880", "#d0c0a4", "#eee0c4", "#fff6e0");
    m.alias("muzzle", "belly"); m.alias("feet", "belly"); m.alias("tailm", "belly");
    if (!kit) { m.patch("face", "ear", 0.56, 0.07, p.get("pattern").as_int()); }
  } else {   // silvestre tipo liebre: agutí, vientre claro, puntas negras
    m.ramp("coat", "#3c2a1c", "#634a2e", "#8e7044", "#b89a62"); m.alias("face", "coat"); m.alias("ear", "coat");
    m.ramp("belly", "#90805e", "#bcac84", "#e0d2a8", "#f6ecc8"); m.alias("muzzle", "belly"); m.alias("feet", "coat"); m.alias("tailm", "belly");
    m.ramp("tip", "#141014", "#221a1c", "#342a28", "#4a3c36");
  }
  m.ramp("pink", "#8a4a54", "#c0727c", "#e29a9e", "#f8c4c0");
  m.eye();
  return m.out("rabbit", "rabbit", 0.5, 0.11, 0.19, Json::object());
}

// ================================================================ gallina / gallo / pollito
// Gallina: lomo ~0,32 m, cresta ~0,45 m. Gallo ~0,55 m con la cola. Pollito ~0,11 m.
Json chicken_build(const Json& p) {
  const std::string kind = pstr(p, "kind"), breed = pstr(p, "breed");
  const bool chick = kind == "chick", cock = kind == "rooster";
  Mdl m;
  const double age = chick ? 0.30 : (cock ? 1.16 : 1.0);
  m.k = age * pnum(p, "size") * readable_k(p, chick ? 0.11 : 0.40);
  const double hd = chick ? 1.55 : 1.0;
  const double hip = chick ? 0.13 : 0.17;
  m.bone("body", "root", 0, hip + 0.04, 0);
  m.bone("neck", "body", 0, 0.05, chick ? 0.07 : 0.11);
  m.bone("head", "neck", 0, chick ? 0.10 : 0.14, chick ? 0.035 : 0.045);
  m.bone("beak", "head", 0, -0.018 * hd, 0.052 * hd);
  m.bone("tail", "body", 0, 0.055, -0.14);
  m.bone("nest", "root", 0, 0.03, -0.02);

  m.ell("belly", "body", 0, -0.005, -0.01, 0.11, 0.105, chick ? 0.14 : 0.16, "coat");
  m.ell("breast", "body", 0, 0.01, 0.07, 0.095, 0.10, 0.10, "breast");
  if (!chick) {
    m.ell("saddle", "body", 0, 0.065, -0.08, 0.085, 0.065, 0.12, "saddle", -18, 0, 0);
    m.ell("fluff", "body", 0, -0.04, -0.09, 0.085, 0.075, 0.08, "coat");
  }
  m.tap("neck", "neck", 0, -0.02, -0.025, 0, (chick ? 0.09 : 0.13), 0.035, chick ? 0.075 : 0.067, chick ? 0.06 : 0.038, "hackle");
  if (cock) m.ell("cape", "neck", 0, 0.015, 0.0, 0.074, 0.075, 0.07, "hackle", 20, 0, 0);

  m.ell("skull", "head", 0, 0.008, 0.012, 0.050 * hd, 0.048 * hd, 0.056 * hd, "face");
  const double bk = chick ? 1.05 : 1.0;   // el pico no crece con la cabeza del pollito
  m.tap("beak_up", "head", 0, -0.006 * hd, 0.052 * hd, 0, -0.016 * hd - 0.004, 0.052 * hd + 0.056 * bk, 0.022 * bk, 0.006, "beak");
  m.tap("beak_lo", "beak", 0, -0.004, 0.0, 0, -0.008, 0.036 * hd, 0.013 * hd, 0.005, "beak");
  for (int sg : {1, -1}) m.eyeball(std::string("eye_") + side(sg), "head", sg * 0.047 * hd, 0.014 * hd, 0.036 * hd, 0.014 * hd);
  if (cock) {   // cresta grande de sierra y barbillas
    m.ell("comb1", "head", 0, 0.062, 0.040, 0.016, 0.040, 0.022, "comb");
    m.ell("comb2", "head", 0, 0.072, 0.008, 0.016, 0.046, 0.022, "comb");
    m.ell("comb3", "head", 0, 0.060, -0.026, 0.015, 0.036, 0.022, "comb");
    m.ell("wattle", "head", 0, -0.056, 0.050, 0.020, 0.040, 0.018, "comb");
    m.ell("lobe", "head", 0, -0.02, 0.030, 0.055, 0.022, 0.020, "comb");
  } else if (!chick) {
    m.ell("comb1", "head", 0, 0.060, 0.032, 0.020, 0.030, 0.024, "comb");
    m.ell("comb2", "head", 0, 0.062, 0.000, 0.020, 0.028, 0.024, "comb");
    m.ell("wattle", "head", 0, -0.040, 0.050, 0.012, 0.022, 0.012, "comb");
  }
  for (int sg : {1, -1}) {
    const std::string s = side(sg), w = "wing_" + s;
    m.bone(w, "body", sg * 0.097, 0.045, 0.055);
    m.ell(w, w, sg * 0.012, -0.03, -0.065, chick ? 0.028 : 0.032, chick ? 0.045 : 0.062, chick ? 0.07 : 0.125, "wing", -12, 0, 0);
    if (!chick) m.ell(w + "_tip", w, sg * 0.01, -0.04, -0.17, 0.018, 0.035, 0.07, "flight", -22, 0, 0);
  }
  if (cock) {   // hoces de la cola: arcos que suben y caen
    for (int sg : {1, -1}) {
      const std::string s = side(sg);
      const double x = sg * 0.03;
      m.tap("sickle1_" + s, "tail", x, -0.01, 0.01, x * 1.5, 0.17, -0.07, 0.045, 0.033, "tailm");
      m.tap("sickle2_" + s, "tail", x * 1.5, 0.17, -0.07, x * 2.2, 0.17, -0.18, 0.033, 0.026, "tailm");
      m.tap("sickle3_" + s, "tail", x * 2.2, 0.17, -0.18, x * 2.6, 0.04, -0.25, 0.026, 0.012, "tailm");
    }
    m.ell("tailbase", "tail", 0, 0.04, -0.03, 0.045, 0.085, 0.075, "tailm", -35, 0, 0);
  } else if (!chick) {
    m.ell("tailfan", "tail", 0, 0.055, -0.035, 0.035, 0.11, 0.06, "tailm", -38, 0, 0);
    m.ell("tailfan2", "tail", 0, 0.025, -0.06, 0.05, 0.075, 0.06, "tailm", -55, 0, 0);
  } else {
    m.ell("tailfan", "tail", 0, 0.0, 0.02, 0.045, 0.04, 0.05, "coat");
  }
  for (int sg : {1, -1}) {
    const std::string s = side(sg), th = "thigh_" + s, sh = "shank_" + s, ft = "foot_" + s;
    const double x = sg * 0.052;
    m.bone(th, "body", x, -0.055, -0.01);
    m.bone(sh, th, 0, -0.055, -0.015);
    m.bone(ft, sh, 0, -(hip + 0.04 - 0.055 - 0.055 - 0.014), 0.012);
    if (!chick) m.ell("thighm_" + s, th, 0, -0.01, -0.005, 0.04, 0.06, 0.05, "coat");
    m.tap("leg_" + s, sh, 0, 0.01, 0, 0, -(hip + 0.04 - 0.11 - 0.014), 0.012, 0.015, 0.013, "leg");
    m.tap("toe_m_" + s, ft, 0, 0, 0, 0, -0.004, 0.062, 0.013, 0.008, "leg");
    m.tap("toe_o_" + s, ft, 0, 0, 0, sg * 0.04, -0.004, 0.04, 0.011, 0.007, "leg");
    m.tap("toe_b_" + s, ft, 0, 0, 0, 0, -0.004, -0.035, 0.010, 0.007, "leg");
    m.tip(ft, 0, -0.012, 0.0);
  }
  for (int i = 0; i < 12; i++) {   // nido de paja (se hincha solo al empollar)
    const double a = i * kPi / 6.0;
    m.ell("straw" + std::to_string(i), "nest", 0.0009 * std::sin(a), 0.00012 * (i % 3), 0.0012 * std::cos(a), 0.00038, 0.0002, 0.00038,
          i % 2 ? "straw" : "straw2");
  }

  const int64_t seed = p.get("pattern").as_int();
  if (chick) {
    if (breed == "white") m.ramp("coat", "#a87c28", "#dcb040", "#f8dc68", "#fff4ac");
    else if (breed == "redbrown") m.ramp("coat", "#8a4c18", "#c07c2c", "#e8a844", "#fcd278");
    else if (breed == "black") m.ramp("coat", "#14101a", "#2a2430", "#433a48", "#665a66");
    else m.ramp("coat", "#7a5a28", "#ae8a40", "#d8b664", "#f4da94");
    if (breed == "black") m.ramp("breast", "#8a7440", "#b8a060", "#dcc884", "#f6e8b0"); else m.alias("breast", "coat");
    m.alias("wing", "coat"); m.alias("hackle", "coat"); m.alias("face", "coat");
    if (breed == "speckled") { m.ramp("stripe", "#2c1c14", "#4a3020", "#6c4a2c", "#8e6840"); m.patch("coat", "stripe", 0.52, 0.05, seed); }
  } else {
    if (breed == "white") {
      m.ramp("coat", "#948a9c", "#c6bec6", "#ebe5e2", "#fdf9f0");
      m.alias("breast", "coat"); m.alias("saddle", "coat"); m.alias("wing", "coat"); m.alias("hackle", "coat");
      m.ramp("flight", "#857c92", "#b2aab8", "#d8d2da", "#f2eee8"); m.alias("tailm", "flight");
    } else if (breed == "redbrown") {
      m.ramp("coat", "#4c1c10", "#762e16", "#a04820", "#c86c30"); m.alias("breast", "coat"); m.alias("wing", "coat");
      m.alias("saddle", "coat");
      m.ramp("hackle", "#6a3410", "#a05a1a", "#d08a2c", "#f0b850"); m.ramp("flight", "#2c120e", "#461e12", "#642c18", "#864022");
      m.alias("tailm", "flight");
      if (cock) { m.alias("saddle", "hackle"); m.ramp("tailm", "#0c1614", "#14302a", "#204c40", "#38746a"); m.ramp("breast", "#2c100c", "#461a10", "#662816", "#8a3c1e"); }
    } else if (breed == "black") {
      m.ramp("coat", "#100c16", "#1e1a28", "#302c40", "#4a4a64");
      m.alias("breast", "coat"); m.alias("saddle", "coat"); m.alias("wing", "coat"); m.alias("hackle", "coat");
      m.ramp("flight", "#0c1818", "#14282a", "#1e4040", "#346060"); m.alias("tailm", "flight");
    } else {   // pinta: motas blancas sobre gris oscuro
      m.ramp("coat", "#1c1a22", "#34323c", "#524e58", "#76707a");
      m.ramp("speck", "#8a8490", "#b8b2b8", "#dedad8", "#f8f4ec");
      for (const char* n : {"breast", "saddle", "wing", "hackle"}) m.alias(n, "coat");
      m.alias("flight", "coat"); m.alias("tailm", "coat");
      int i = 0;
      for (const char* n : {"coat", "breast", "saddle", "wing", "hackle"}) m.patch(n, "speck", 0.54, 0.035, seed + i++);
    }
    m.alias("face", "hackle");
  }
  m.ramp("comb", "#6e1418", "#a81c20", "#d8302c", "#f86050");
  m.ramp("beak", "#8a5410", "#c8861c", "#eeb434", "#fcd870");
  m.alias("leg", "beak");
  m.ramp("straw", "#6a4a18", "#96702a", "#c29c44", "#e4c46c");
  m.ramp("straw2", "#503410", "#74501c", "#9a7430", "#bc964c");
  m.eye();
  Json an = Json::object();
  an.set("male", cock); an.set("young", chick);
  return m.out("chicken", "chicken", chick ? 0.45 : 0.6, 0.12, 0.17, an);
}

// ================================================================ pato
// Adulto ~0,55-0,65 m de pico a cola, lomo ~0,30 m; patito ~0,11 m de alto.
Json duck_build(const Json& p) {
  const std::string kind = pstr(p, "kind"), breed = pstr(p, "breed");
  const bool baby = kind == "duckling", drake = kind == "drake", white = breed == "white";
  Mdl m;
  const double age = baby ? 0.34 : (drake ? 1.07 : 0.98);
  m.k = age * pnum(p, "size") * readable_k(p, baby ? 0.11 : 0.35);
  const double hd = baby ? 1.45 : 1.0;
  m.bone("body", "root", 0, 0.17, 0);
  m.bone("neck", "body", 0, 0.035, 0.14);
  m.bone("head", "neck", 0, baby ? 0.09 : 0.145, 0.045);
  m.bone("beak", "head", 0, -0.022 * hd, 0.055 * hd);
  m.bone("tail", "body", 0, 0.045, -0.20);
  m.bone("water", "root", 0, 0.0, 0.0);

  m.ell("hull", "body", 0, 0.0, -0.035, 0.12, 0.10, baby ? 0.17 : 0.21, "coat");
  m.ell("breast", "body", 0, -0.005, 0.095, 0.11, 0.10, 0.11, "breast");
  m.ell("back", "body", 0, 0.055, -0.07, 0.095, 0.06, 0.16, "back", -6, 0, 0);
  m.tap("neck", "neck", 0, -0.03, -0.035, 0, baby ? 0.085 : 0.14, 0.04, 0.068, baby ? 0.06 : 0.04, "neckm");
  if (drake && !white) m.ell("collar", "neck", 0, 0.05, 0.004, 0.056, 0.016, 0.056, "collar", 16, 0, 0);
  m.ell("skull", "head", 0, 0.008, 0.012, 0.055 * hd, 0.052 * hd, 0.066 * hd, "face");
  const double bk = baby ? 0.85 : 1.0;
  m.ell("bill", "head", 0, -0.014 * hd, 0.102 * hd - (baby ? 0.012 : 0.0), 0.031 * hd * bk, 0.013 * hd * bk, 0.052 * hd * bk, "beak");
  m.ell("bill_lo", "beak", 0, -0.002, 0.036 * hd, 0.025 * hd, 0.009 * hd, 0.040 * hd, "beak");
  for (int sg : {1, -1}) m.eyeball(std::string("eye_") + side(sg), "head", sg * 0.052 * hd, 0.018 * hd, 0.040 * hd, 0.014 * hd);
  for (int sg : {1, -1}) {
    const std::string s = side(sg), w = "wing_" + s;
    m.bone(w, "body", sg * 0.107, 0.04, 0.06);
    m.ell(w, w, sg * 0.012, -0.012, -0.09, 0.026, baby ? 0.035 : 0.055, baby ? 0.075 : 0.14, "wing", -6, 0, 0);
    if (!baby) {
      m.ell(w + "_spec", w, sg * 0.028, -0.028, -0.13, 0.014, 0.022, 0.06, "spec", -6, 0, 0);
      m.ell(w + "_tip", w, -sg * 0.01, 0.01, -0.21, 0.022, 0.022, 0.08, "flight", -14, 0, 0);
    }
  }
  m.tap("tailfeather", "tail", 0, 0, 0.02, 0, 0.045, -0.085, baby ? 0.035 : 0.055, 0.014, "tailm");
  if (drake && !white) m.tap("curl", "tail", 0, 0.035, -0.035, 0, 0.11, -0.05, 0.016, 0.011, "flight");
  for (int sg : {1, -1}) {
    const std::string s = side(sg), th = "thigh_" + s, sh = "shank_" + s, ft = "foot_" + s;
    m.bone(th, "body", sg * 0.062, -0.06, -0.035);
    m.bone(sh, th, 0, -0.035, -0.005);
    m.bone(ft, sh, 0, -0.058, 0.01);
    m.tap("leg_" + s, sh, 0, 0.01, 0, 0, -0.058, 0.01, 0.02, 0.017, "leg");
    m.tap("thighm_" + s, th, 0, 0.0, 0, 0, -0.035, -0.005, 0.03, 0.022, "leg");
    m.ell("web_" + s, ft, sg * 0.004, -0.004, 0.035, 0.038, 0.01, 0.052, "leg");
    m.tip(ft, 0, -0.014, 0.03);
  }
  // agua (lámina y espuma): diminuta en reposo, el animador la escala al nadar
  m.ell("water", "water", 0, 0, 0, 0.00072, 0.000008, 0.00092, "water");
  for (int i = 0; i < 10; i++) {
    const double a = i * kPi / 5.0;
    m.ell("foam" + std::to_string(i), "water", 0.00064 * std::sin(a), 0.000006, 0.00082 * std::cos(a),
          0.00006, 0.000012, 0.00006, i % 3 == 0 ? "water" : "foam");
  }

  if (baby) {
    if (white) {
      m.ramp("coat", "#a88424", "#dcb438", "#f8de5c", "#fff4a0");
      for (const char* n : {"breast", "back", "neckm", "face", "wing", "tailm"}) m.alias(n, "coat");
    } else {
      m.ramp("coat", "#8a6420", "#bc9030", "#e4bc48", "#fade7c");
      m.ramp("back", "#24180e", "#3c2a14", "#58401e", "#766030");
      m.alias("breast", "coat"); m.alias("neckm", "coat"); m.alias("face", "coat"); m.alias("wing", "back"); m.alias("tailm", "back");
    }
    m.ramp("beak", "#7a4a20", "#a86c2c", "#cc903c", "#e8b45c");
    if (white) m.ramp("beak", "#9a4c10", "#d07018", "#f09428", "#fcbc50");
    m.alias("leg", "beak");
  } else if (white) {
    m.ramp("coat", "#948c9e", "#c6c0c8", "#ebe7e4", "#fefaf2");
    for (const char* n : {"breast", "back", "neckm", "face", "wing", "tailm"}) m.alias(n, "coat");
    m.ramp("flight", "#888092", "#b4aebc", "#dad6dc", "#f4f2ee"); m.alias("spec", "flight"); m.alias("collar", "coat");
    m.ramp("beak", "#9a4c10", "#d07018", "#f09428", "#fcbc50"); m.alias("leg", "beak");
  } else if (drake) {   // ánade real macho: cabeza verde, collar blanco, pecho castaño, flancos grises
    m.ramp("coat", "#56525e", "#84808a", "#b0adb4", "#dcdade");
    m.ramp("breast", "#2e120e", "#4a1e16", "#6c2e20", "#8e442c");
    m.ramp("back", "#3a2c24", "#564436", "#74604c", "#968066");
    m.ramp("neckm", "#06241c", "#0c4430", "#166a48", "#30a070"); m.alias("face", "neckm");
    m.ramp("collar", "#9a94a0", "#cac6cc", "#eeeae8", "#fffcf4");
    m.alias("wing", "coat");
    m.ramp("spec", "#14145a", "#24308c", "#3c54c0", "#6c8cec");
    m.ramp("flight", "#100c12", "#201a22", "#342c36", "#4c424c"); m.alias("tailm", "collar");
    m.ramp("beak", "#8a7010", "#c4a21c", "#ecca30", "#fce468");
    m.ramp("leg", "#8a3808", "#c05810", "#ea7c18", "#fca838");
  } else {   // hembra: parda moteada
    m.ramp("coat", "#4a2e18", "#704a28", "#9a6c3c", "#c49456");
    m.alias("breast", "coat"); m.alias("back", "coat"); m.alias("wing", "coat");
    m.ramp("neckm", "#6a4a28", "#946c3e", "#bc9258", "#deb87c"); m.alias("face", "neckm");
    m.ramp("speck", "#24160c", "#3a2414", "#54361e", "#6e4a2a");
    m.ramp("spec", "#14145a", "#24308c", "#3c54c0", "#6c8cec");
    m.ramp("flight", "#24160c", "#3a2414", "#54361e", "#6e4a2a"); m.alias("tailm", "neckm");
    const int64_t seed = p.get("pattern").as_int();
    int i = 0;
    for (const char* n : {"coat", "breast", "back", "wing"}) m.patch(n, "speck", 0.55, 0.035, seed + i++);
    m.ramp("beak", "#7a4010", "#aa5e18", "#d08024", "#eca440");
    m.ramp("leg", "#8a3808", "#c05810", "#ea7c18", "#fca838");
  }
  m.ramp("water", "#1c4a6e", "#2a6c94", "#3c8cb0", "#62b0cc");
  m.ramp("foam", "#5a9cbc", "#8cc4d8", "#bce2ec", "#e8f8fa");
  m.eye();
  Json an = Json::object();
  an.set("male", drake); an.set("young", baby);
  return m.out("duck", "duck", baby ? 0.5 : 0.7, 0.13, 0.22, an);
}

// ================================================================ caballo
// Semental ~1,64 m a la cruz, yegua ~1,56, potro ~1,05 (patas largas, cuerpo corto).
Json horse_build(const Json& p) {
  const std::string kind = pstr(p, "kind"), breed = pstr(p, "breed");
  const bool foal = kind == "foal", stal = kind == "stallion";
  Mdl m;
  const double age = foal ? 0.63 : (stal ? 1.02 : 0.97);
  m.k = age * pnum(p, "size");
  const double lg = foal ? 1.17 : 1.0, bz = foal ? 0.76 : 1.0, bw = foal ? 0.80 : (stal ? 1.04 : 1.0);
  const double nk = foal ? 0.74 : (stal ? 1.15 : 1.0), nl = foal ? 0.78 : 1.0, hd = foal ? 0.93 : 1.0;
  const double L1 = 0.50 * lg, L2 = 0.46 * lg, ah = 0.09;
  const double hip = ah + L1 + L2;

  m.bone("body", "root", 0, hip, 0);
  m.bone("neck", "body", 0, 0.22, 0.56 * bz);
  m.bone("head", "neck", 0, 0.50 * nl, 0.42 * nl);
  m.bone("jaw", "head", 0, -0.12 * hd, 0.08 * hd);
  m.bone("ear_l", "head", 0.075 * hd, 0.09 * hd, -0.01);
  m.bone("ear_r", "head", -0.075 * hd, 0.09 * hd, -0.01);
  m.bone("tail", "body", 0, 0.33, -0.80 * bz);
  m.bone("tail2", "tail", 0, -0.30, -0.20);

  m.ell("barrel", "body", 0, 0.16, -0.05 * bz, 0.29 * bw, 0.315, 0.58 * bz, "coat");
  m.ell("chest", "body", 0, 0.15, 0.40 * bz, 0.26 * bw, 0.33, 0.33 * bz, "coat");
  m.ell("croup", "body", 0, 0.24, -0.55 * bz, 0.27 * bw, 0.27, 0.33 * bz, "coat");
  m.ell("withers", "body", 0, 0.40, 0.36 * bz, 0.11 * bw, 0.13, 0.24 * bz, "coat");
  m.ell("loin", "body", 0, 0.34, -0.15 * bz, 0.16 * bw, 0.12, 0.45 * bz, "coat");
  for (int sg : {1, -1}) {
    const std::string s = side(sg);
    m.ell("shoulder_" + s, "body", sg * 0.15 * bw, 0.10, 0.47 * bz, 0.13, 0.30, 0.19 * bz, "coat", -18, 0, 0);
    m.ell("buttock_" + s, "body", sg * 0.13 * bw, 0.18, -0.66 * bz, 0.14, 0.24, 0.20 * bz, "coat");
  }

  Json legs = Json::array();
  const struct { const char* n; int x; bool front; } leg[4] = {{"lf", 1, true}, {"rf", -1, true}, {"lh", 1, false}, {"rh", -1, false}};
  for (const auto& l : leg) {
    const std::string n = l.n, up = n + "_up", lo = n + "_lo", ft = n + "_ft";
    m.bone(up, "body", l.x * 0.155 * bw, 0, (l.front ? 0.50 : -0.58) * bz);
    m.bone(lo, up, 0, -L1, 0);
    m.bone(ft, lo, 0, -L2, 0);
    if (l.front) {
      m.tap(up, up, 0, 0.14, -0.01, 0, -L1, 0, 0.11 * bw, 0.055, "coat");
    } else {
      m.ell(n + "_thigh", up, -l.x * 0.01, 0.02, 0.02, 0.11 * bw, 0.29, 0.17 * bz, "coat", 8, 0, 0);
      m.tap(up, up, 0, -0.12, -0.04, 0, -L1, 0, 0.09, 0.055, "coat");
      m.ell(n + "_hock", lo, 0, 0.0, -0.035, 0.05, 0.075, 0.06, "points");
    }
    m.ell(n + "_knee", lo, 0, 0.0, l.front ? 0.008 : 0.0, 0.056, 0.065, 0.06, "points");
    m.tap(lo, lo, 0, 0, 0, 0, -L2 + 0.03, 0, 0.046, 0.040, "points");
    m.ell(n + "_fetlock", ft, 0, 0.015, -0.008, 0.052, 0.05, 0.058, "sock");
    m.tap(ft, ft, 0, 0.0, 0.0, 0, -0.06, 0.03, 0.048, 0.066, "hoof");
    Json e = Json::object();
    e.set("name", n); e.set("upper", up); e.set("lower", lo); e.set("foot", ft); e.set("front", l.front);
    legs.push(e);
  }

  // cuello arqueado, crines
  m.tap("neck", "neck", 0, -0.08, -0.06, 0, 0.47 * nl, 0.40 * nl, 0.215 * nk, 0.105 * nk, "coat");
  m.tap("crest", "neck", 0, 0.10, -0.14, 0, 0.56 * nl, 0.33 * nl, 0.115 * nk, 0.075 * nk, "coat");
  const int nm = 6;
  for (int i = 0; i < nm; i++) {
    const double u = (double)i / (nm - 1);
    const double y = 0.20 + (0.61 * nl - 0.20) * u, z = -0.19 + (0.30 * nl + 0.19) * u;
    if (foal) m.ell("mane" + std::to_string(i), "neck", 0, y, z, 0.035, 0.065, 0.06, "mane", 33, 0, 0);
    else {
      m.ell("mane" + std::to_string(i), "neck", 0, y + 0.005, z, (stal ? 0.072 : 0.052), 0.085, (stal ? 0.10 : 0.082), "mane", 40, 0, 0);
      m.ell("maneside" + std::to_string(i), "neck", 0.085 * nk, y - (stal ? 0.12 : 0.09), z + 0.035, (stal ? 0.055 : 0.04), (stal ? 0.15 : 0.11), 0.07, "mane", 32, 0, 0);
    }
  }
  // cabeza: testuz, frente recta, quijada y morro
  m.ell("poll", "head", 0, 0.0, 0.03 * hd, 0.115 * hd, 0.125 * hd, 0.12 * hd, "face");
  m.tap("skull", "head", 0, 0.01 * hd, 0.06 * hd, 0, -0.27 * hd, 0.30 * hd, 0.115 * hd, 0.072 * hd, "face");
  for (int sg : {1, -1}) m.ell(std::string("jowl_") + side(sg), "head", sg * 0.045 * hd, -0.10 * hd, 0.08 * hd, 0.075 * hd, 0.12 * hd, 0.11 * hd, "face", 40, 0, 0);
  m.ell("muzzle", "head", 0, -0.305 * hd, 0.325 * hd, 0.085 * hd, 0.078 * hd, 0.086 * hd, "muzzle");
  m.ell("chin", "jaw", 0, -0.20 * hd, 0.21 * hd, 0.05 * hd, 0.035 * hd, 0.06 * hd, "muzzle");
  if (breed != "grey") m.tap("blaze", "head", 0, 0.085 * hd, 0.13 * hd, 0, -0.20 * hd, 0.335 * hd, 0.034, 0.036, "blaze");
  for (int sg : {1, -1}) {
    const std::string s = side(sg), eb = "ear_" + s;
    m.ell("eye_" + s, "head", sg * 0.112 * hd, -0.02 * hd, 0.11 * hd, 0.026, 0.032, 0.030, "eye");
    m.ell("nostril_" + s, "head", sg * 0.062 * hd, -0.30 * hd, 0.395 * hd, 0.022, 0.028, 0.02, "eye");
    m.tap(eb, eb, 0, -0.01, 0, sg * 0.05, 0.19 * hd, -0.015, 0.058 * hd, 0.018, "face");
  }
  if (!foal) m.ell("forelock", "head", 0, 0.085, 0.10, 0.05, 0.05, 0.09, "mane", 40, 0, 0);
  // cola
  if (foal) {
    m.tap("tail", "tail", 0, 0, 0, 0, -0.26, -0.17, 0.06, 0.085, "mane");
    m.tap("tail2", "tail2", 0, 0.04, 0.03, 0, -0.14, -0.05, 0.085, 0.04, "mane");
  } else {
    m.tap("tail", "tail", 0, 0.02, 0.04, 0, -0.30, -0.20, 0.07, 0.125, "mane");
    m.tap("tail2", "tail2", 0, 0, 0, 0, -0.55, -0.07, 0.13, 0.05, "mane");
  }

  const int64_t seed = p.get("pattern").as_int();
  if (breed == "bay") {
    m.ramp("coat", "#3c160e", "#642a14", "#8e441e", "#b6662e");
    m.ramp("mane", "#0e0a0e", "#1a1418", "#2a2226", "#403438"); m.alias("points", "mane"); m.alias("face", "coat");
    m.ramp("muzzle", "#140e10", "#2a1e1e", "#44302e", "#604642");
  } else if (breed == "black") {
    m.ramp("coat", "#100c14", "#1e1a24", "#302a38", "#4c4456");
    m.ramp("mane", "#08060a", "#121018", "#201c28", "#342e40"); m.alias("points", "coat"); m.alias("face", "coat"); m.alias("muzzle", "coat");
  } else if (breed == "chestnut") {
    m.ramp("coat", "#56200c", "#863a14", "#b45a1e", "#da8234");
    m.ramp("mane", "#6a300c", "#9a4e14", "#c87424", "#eca048"); m.alias("points", "coat"); m.alias("face", "coat");
    m.ramp("muzzle", "#3c1a10", "#5c2c1a", "#7e4228", "#a05c3c");
  } else if (breed == "grey") {   // tordo rodado
    m.ramp("coat", "#6a6874", "#96949e", "#c0bec4", "#e8e6e8");
    m.ramp("dapple", "#8a8894", "#bcbac2", "#e4e2e4", "#fdfbf6");
    m.ramp("mane", "#8a8690", "#b6b2ba", "#dcd9de", "#f8f6f2");
    m.ramp("points", "#38363e", "#56545e", "#787682", "#9c9aa6"); m.alias("face", "coat"); m.alias("muzzle", "points");
    if (!foal) m.patch("coat", "dapple", 0.55, 0.11, seed);
  } else if (breed == "palomino") {
    m.ramp("coat", "#7e4e18", "#b47c28", "#dcaa44", "#f8d474");
    m.ramp("mane", "#a89470", "#d4c498", "#f0e4bc", "#fffae0"); m.alias("points", "coat"); m.alias("face", "coat");
    m.ramp("muzzle", "#6a4434", "#906250", "#b4846c", "#d4a88c");
  } else {   // pinto: manchas castañas sobre blanco
    m.ramp("coat", "#948c9c", "#c4bec4", "#e8e4e0", "#fcf8ee");
    m.ramp("spot", "#361608", "#5a2810", "#824018", "#aa6028");
    m.ramp("mane", "#24140e", "#3c2014", "#58301c", "#764428"); m.alias("points", "coat"); m.alias("face", "spot");
    m.ramp("muzzle", "#74464e", "#aa6e74", "#d09496", "#ecbab6");
    m.patch("coat", "spot", 0.51, 0.42, seed);
  }
  m.ramp("blaze", "#948c9c", "#c4bec4", "#e8e4e0", "#fcf8ee");
  if (breed == "black" || breed == "bay") m.ramp("sock", "#100c14", "#1e1a24", "#302a38", "#4c4456");
  else if (breed == "grey") m.alias("sock", "points");
  else m.alias("sock", "blaze");
  m.ramp("hoof", "#14100e", "#262020", "#3c3432", "#584c46");
  m.eye();
  Json an = Json::object();
  an.set("male", stal); an.set("young", foal); an.set("legs", legs);
  return m.out("horse", "horse", 3.0, 0.34, 0.95, an);
}

// ================================================================ animador
namespace {

// Interpolación periódica suave entre claves {fase, valor} ordenadas.
double keys(double phi, std::initializer_list<std::pair<double, double>> ks) {
  phi = py_mod1(phi);
  const auto* b = ks.begin();
  const size_t n = ks.size();
  for (size_t i = 0; i < n; i++) {
    double a0 = b[i].first, a1 = i + 1 < n ? b[i + 1].first : b[0].first + 1.0;
    double x = phi < b[0].first ? phi + 1.0 : phi;
    if (x >= a0 && x <= a1) return lerp(b[i].second, b[(i + 1) % n].second, (x - a0) / (a1 - a0));
  }
  return b[0].second;
}
double pulse(double phi, double at, double width) {
  const double d = std::fabs(py_mod1(phi - at + 0.5) - 0.5);
  return d < width ? 0.5 + 0.5 * std::cos(kPi * d / width) : 0.0;
}
double wave(double phi) { return std::sin(2 * kPi * phi); }

class Corral : public Animator {
 public:
  Corral(const Asset& a, double upp) : Animator(a, upp) {
    species_ = cfg_.get_str("species", "");
    k_ = cfg_.get_num("k", 1.0);
    male_ = cfg_.has("male") && cfg_.get("male").as_bool();
    young_ = cfg_.has("young") && cfg_.get("young").as_bool();
  }
  int b(const std::string& n) const { return skel_.require(n); }
  Pose blank() const { return Pose(skel_.size()); }
  void both(Pose& p, const std::string& n, double x, double y = 0, double z = 0) const {
    p.r(b(n + "_l"), x, y, z);
    p.r(b(n + "_r"), x, -y, -z);
  }
  // Asienta el punto de apoyo más bajo en el suelo (+ altura de vuelo `air`, en metros de adulto).
  void ground(Pose& p, double air = 0.0, double sink = 0.0) const {
    const auto fk = skel_.fk(&p);
    const Json& t = cfg_.get("tips");
    double lo = 1e30;
    for (size_t i = 0; i < t.size(); i++) {
      const int bn = b(t.at(i).get("bone").str());
      const Json& q = t.at(i).get("p");
      const V3 w = mulv(fk[(size_t)bn].R, v3(q.at(0).num(), q.at(1).num(), q.at(2).num())) + fk[(size_t)bn].t;
      lo = std::fmin(lo, w[1]);
    }
    p.o(b("body"), 0.0, -lo + air * k_ - sink * k_);
  }
  double px(double n) const { return n * upp_; }

  // ---------------------------------------------------------- conejo
  Pose rab_idle(double phi) const {
    Pose p = blank();
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * phi);
    p.o(b("nose"), 0.0, px(0.45) * (wave(phi * 4) > 0 ? 1 : 0), 0.0);
    p.r(b("head"), 3.0 * wave(phi), 6.0 * wave(phi));
    p.r(b("ear_l"), -10.0 * pulse(phi, 0.35, 0.15), 0.0, -8.0 * pulse(phi, 0.35, 0.15));
    p.r(b("ear_r"), -14.0 * pulse(phi, 0.75, 0.15), 0.0, 8.0 * pulse(phi, 0.75, 0.15));
    ground(p);
    p.o(b("body"), 0.0, px(0.3) * br);
    return p;
  }
  // Salto de lagomorfo: empujan las dos traseras a la vez, cae sobre las manos y las traseras las adelantan.
  Pose rab_hop(double phi, double amp) const {
    Pose p = blank();
    const double pitch = keys(phi, {{0.0, 4}, {0.2, -22 * amp}, {0.45, -6}, {0.65, 18 * amp}, {0.85, 10}});
    const double hind = keys(phi, {{0.0, -8}, {0.2, 35 * amp}, {0.42, 70 * amp}, {0.65, 10}, {0.85, -40 * amp}});
    const double hfoot = keys(phi, {{0.0, 8}, {0.2, 20}, {0.42, 25}, {0.65, -5}, {0.85, 30}});
    const double fore = keys(phi, {{0.0, 20}, {0.2, -25}, {0.45, -60 * amp}, {0.65, -18}, {0.85, 28}});
    p.r(b("body"), pitch);
    both(p, "hind", hind - pitch);
    both(p, "hfoot", hfoot);
    both(p, "fore", fore - pitch);
    p.r(b("head"), -pitch * 0.6);
    both(p, "ear", keys(phi, {{0.0, -12}, {0.3, -48 * amp}, {0.65, -30}, {0.85, -8}}));
    p.r(b("tail"), -20.0 * pulse(phi, 0.4, 0.3));
    ground(p, keys(phi, {{0.0, 0.0}, {0.2, 0.025}, {0.45, 0.115}, {0.65, 0.02}, {0.85, 0.0}}) * amp);
    return p;
  }
  Pose rab_alert(double phi) const {   // erguido sobre las patas traseras, orejas tiesas
    Pose p = blank();
    p.r(b("body"), -55.0);
    both(p, "hind", 55.0);
    both(p, "fore", 30.0 + 4.0 * wave(phi), 0.0, 0.0);
    p.r(b("head"), 50.0, 28.0 * wave(phi));
    p.o(b("nose"), 0.0, px(0.45) * (wave(phi * 4) > 0 ? 1 : 0));
    both(p, "ear", 6.0);
    ground(p);
    return p;
  }
  Pose rab_eat(double phi) const {
    Pose p = blank();
    const double chew = 0.5 - 0.5 * std::cos(6 * kPi * phi);
    p.r(b("body"), 12.0);
    both(p, "hind", -12.0);
    both(p, "fore", -30.0);
    p.r(b("head"), 46.0 + 9.0 * chew, 8.0 * wave(phi));
    p.o(b("head"), 0.0, -0.065 * k_, 0.008 * k_);
    p.o(b("nose"), 0.0, px(0.5) * chew);
    both(p, "ear", -30.0 - 6.0 * chew);
    ground(p);
    return p;
  }
  Pose rab_groom(double phi) const {   // sentado, se frota la cara con las manos
    Pose p = blank();
    const double rub = wave(phi * 2);
    p.r(b("body"), -34.0);
    both(p, "hind", 34.0);
    p.r(b("fore_l"), -82.0 + 22.0 * rub, 0.0, -14.0);
    p.r(b("fore_r"), -82.0 - 22.0 * rub, 0.0, 14.0);
    p.r(b("head"), 52.0 + 14.0 * rub, 0.0, 8.0 * wave(phi));
    p.r(b("ear_l"), -30.0 + 30.0 * pulse(phi, 0.25, 0.2), 0.0, 0.0);
    p.r(b("ear_r"), -30.0 + 30.0 * pulse(phi, 0.75, 0.2), 0.0, 0.0);
    ground(p);
    return p;
  }
  Pose rab_rest(double phi) const {   // hecho un ovillo, orejas pegadas al lomo
    Pose p = blank();
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * phi);
    both(p, "fore", -86.0);
    both(p, "hind", -6.0);
    p.r(b("head"), 8.0);
    p.o(b("head"), 0.0, -0.03 * k_, -0.02 * k_);
    both(p, "ear", -58.0 + 8.0 * pulse(phi, 0.6, 0.15));
    ground(p, 0.0, 0.0);
    p.o(b("body"), 0.0, -0.012 * k_ + px(0.4) * br);
    return p;
  }

  // ---------------------------------------------------------- gallina y pato
  void biped(Pose& p, double phi, double duty, double swing, double lift) const {
    for (int i = 0; i < 2; i++) {
      const std::string s = i ? "r" : "l";
      const double u = py_mod1(phi + 0.5 * i);
      double a, l;
      if (u < duty) { a = lerp(-swing, swing, u / duty); l = 0; }
      else {
        const double w = (u - duty) / (1 - duty);
        a = lerp(swing, -swing, w);
        l = std::sin(kPi * w) * lift;
      }
      p.r(b("thigh_" + s), a - l * 0.6);
      p.r(b("shank_" + s), l);
      p.r(b("foot_" + s), -a - l * 0.4);
    }
  }
  void wings(Pose& p, double open, double sweep = 0.0) const {   // open en grados: separa las alas del cuerpo
    p.r(b("wing_l"), sweep, 0.0, open);
    p.r(b("wing_r"), sweep, 0.0, -open);
  }
  void legs_counter(Pose& p, double pitch) const {
    p.r(b("thigh_l"), -pitch);
    p.r(b("thigh_r"), -pitch);
  }
  Pose chk_idle(double phi) const {
    Pose p = blank();
    p.r(b("head"), 0.0, 35.0 * keys(phi, {{0.0, 0}, {0.2, 1}, {0.45, 1}, {0.55, 0}, {0.65, -1}, {0.9, -1}}));
    p.r(b("tail"), 6.0 * wave(phi * 2));
    p.r(b("neck"), 4.0 * pulse(phi, 0.5, 0.2));
    ground(p);
    p.o(b("body"), 0.0, px(0.3) * (0.5 - 0.5 * std::cos(2 * kPi * phi)));
    return p;
  }
  Pose chk_walk(double phi, bool run) const {
    Pose p = blank();
    const double pitch = run ? 22.0 : 3.0;
    p.r(b("body"), pitch, 0.0, (run ? 2.0 : 4.0) * wave(phi));
    biped(p, phi, run ? 0.42 : 0.62, run ? 42.0 : 24.0, run ? 70.0 : 42.0);
    legs_counter(p, pitch);
    // la cabeza se queda quieta y luego se lanza hacia delante (dos veces por ciclo)
    const double u = py_mod1(phi * 2);
    const double thrust = u < 0.6 ? lerp(0.5, -0.5, u / 0.6) : lerp(-0.5, 0.5, (u - 0.6) / 0.4);
    if (!run) p.o(b("neck"), 0.0, 0.0, 0.05 * k_ * thrust);
    p.r(b("neck"), run ? 25.0 : 6.0 * thrust);
    p.r(b("head"), run ? -28.0 : 0.0);
    if (run) wings(p, 40.0 + 28.0 * wave(phi * 2), 0.0);
    p.r(b("tail"), run ? -18.0 : 5.0 * wave(phi * 2));
    ground(p, (run ? 0.05 : 0.008) * std::fabs(std::sin(2 * kPi * phi)));
    return p;
  }
  Pose chk_peck(double phi) const {
    Pose p = blank();
    const double d = keys(phi, {{0.0, 0.75}, {0.15, 1.0}, {0.27, 0.55}, {0.4, 1.0}, {0.55, 0.6}, {0.75, 0.0}, {0.9, 0.0}});
    const double pitch = 14.0 + 22.0 * d;
    p.r(b("body"), pitch);
    legs_counter(p, pitch);
    p.r(b("neck"), 12.0 + 88.0 * d);
    p.r(b("head"), -5.0 - 42.0 * d);
    p.r(b("beak"), 14.0 * pulse(phi, 0.2, 0.1) + 14.0 * pulse(phi, 0.45, 0.1));
    p.r(b("tail"), -10.0 * d);
    ground(p);
    return p;
  }
  Pose chk_scratch(double phi) const {   // escarba con una pata y luego con la otra
    Pose p = blank();
    const bool left = py_mod1(phi) < 0.5;
    const double u = py_mod1(phi * 2);
    const double rake = keys(u, {{0.0, 0}, {0.3, -48}, {0.6, 45}, {0.8, 30}});
    const double pitch = 16.0;
    p.r(b("body"), pitch);
    legs_counter(p, pitch);
    const std::string s = left ? "l" : "r", o = left ? "r" : "l";
    p.r(b("thigh_" + s), rake);
    p.r(b("shank_" + s), 35.0 * pulse(u, 0.6, 0.3));
    p.r(b("foot_" + s), -rake * 0.5);
    p.r(b("neck"), 55.0 + 10.0 * wave(phi * 2));
    p.r(b("head"), 5.0);
    p.r(b("tail"), -8.0);
    // apoya solo en la pata quieta
    const auto fk = skel_.fk(&p);
    const int ft = b("foot_" + o);
    p.o(b("body"), 0.0, -(fk[(size_t)ft].t[1] - 0.012 * k_), 0.015 * k_ * -wave(u));
    return p;
  }
  Pose chk_flap(double phi) const {
    Pose p = blank();
    const double f = 0.5 - 0.5 * std::cos(4 * kPi * phi);
    const double pitch = -16.0;
    p.r(b("body"), pitch);
    legs_counter(p, pitch);
    wings(p, 20.0 + 100.0 * f, -20.0 * f);
    p.r(b("neck"), -6.0);
    p.r(b("head"), 14.0);
    p.r(b("tail"), -14.0 * f);
    ground(p, 0.07 * (0.5 - 0.5 * std::cos(2 * kPi * phi)));
    return p;
  }
  Pose chk_sit(double phi) const {   // echada en el nido
    Pose p = blank();
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * phi);
    p.s(b("nest"), 180.0, 180.0, 180.0);
    p.o(b("body"), 0.0, -0.085 * k_ * (young_ ? 0.75 : 1.0) + px(0.35) * br);
    p.r(b("thigh_l"), -70.0);
    p.r(b("thigh_r"), -70.0);
    p.r(b("neck"), -8.0 + 3.0 * br, 25.0 * keys(phi, {{0.0, 0}, {0.3, 1}, {0.6, 1}, {0.75, 0}}));
    wings(p, 6.0 + 4.0 * br);
    p.r(b("tail"), 10.0);
    return p;
  }

  Pose dk_idle(double phi) const {
    Pose p = blank();
    p.r(b("tail"), 0.0, 25.0 * wave(phi * 3) * pulse(phi, 0.7, 0.25));
    p.r(b("head"), 4.0 * wave(phi), 22.0 * keys(phi, {{0.0, 0}, {0.25, 1}, {0.45, 1}, {0.6, 0}}));
    p.r(b("beak"), 14.0 * pulse(phi, 0.85, 0.08));
    ground(p);
    p.o(b("body"), 0.0, px(0.3) * (0.5 - 0.5 * std::cos(2 * kPi * phi)));
    return p;
  }
  Pose dk_walk(double phi, bool run) const {   // andar de pato: balanceo lateral marcado
    Pose p = blank();
    const double pitch = run ? 10.0 : -6.0;
    p.r(b("body"), pitch, 7.0 * wave(phi), (run ? 7.0 : 11.0) * wave(phi));
    biped(p, phi, run ? 0.45 : 0.62, run ? 45.0 : 28.0, run ? 75.0 : 45.0);
    legs_counter(p, pitch);
    p.r(b("neck"), (run ? 28.0 : 0.0) + 7.0 * std::sin(4 * kPi * phi));
    p.r(b("head"), run ? -22.0 : 4.0);
    p.r(b("tail"), 0.0, -18.0 * wave(phi));
    if (run) wings(p, 35.0 + 25.0 * wave(phi * 2));
    ground(p);
    p.o(b("body"), 0.014 * k_ * wave(phi));
    return p;
  }
  void water(Pose& p, double phi) const {
    const double grow = 1.0 + 0.05 * wave(phi * 2);
    p.s(b("water"), 340.0 * grow, 340.0, 340.0 * grow);
    p.o(b("water"), 0.0, 0.004 * k_, 0.0);
  }
  Pose dk_swim(double phi) const {
    Pose p = blank();
    const double bob = std::sin(4 * kPi * phi);
    p.o(b("body"), 0.0, -0.17 * k_ + 0.035 * k_ + px(0.4) * bob);
    p.r(b("body"), 1.5 * bob, 4.0 * wave(phi), 0.0);
    biped(p, phi, 0.5, 35.0, 40.0);
    p.r(b("neck"), -4.0 + 5.0 * std::sin(4 * kPi * phi - 0.8));
    p.r(b("tail"), -8.0, 10.0 * wave(phi));
    water(p, phi);
    return p;
  }
  Pose dk_dabble(double phi) const {   // de cabeza en el agua, cola arriba
    Pose p = blank();
    p.o(b("body"), 0.0, -0.17 * k_ + 0.035 * k_ + px(0.5) * std::sin(4 * kPi * phi), 0.0);
    p.r(b("body"), 72.0 + 8.0 * wave(phi * 2));
    p.r(b("neck"), 55.0);
    p.r(b("head"), 25.0);
    p.r(b("tail"), -10.0, 28.0 * wave(phi * 3));
    biped(p, phi * 2, 0.5, 40.0, 30.0);
    p.r(b("thigh_l"), -55.0);
    p.r(b("thigh_r"), -55.0);
    water(p, phi);
    return p;
  }

  // ---------------------------------------------------------- caballo
  struct HGait { double duty, stride, lift, phase[4]; };   // fases de apoyo en el orden lf, rf, lh, rh
  double horse_leg_len() const { return norm(skel_.pos[(size_t)b("lf_lo")]) + norm(skel_.pos[(size_t)b("lf_ft")]); }
  // IK de 2 huesos en el plano sagital hacia (ty, z relativo a la cadera en reposo).
  void solve(Pose& pose, const std::vector<BoneXf>& fk, int i, double ty, double dz_t, double foot_deg) const {
    static const char* n[4] = {"lf", "rf", "lh", "rh"};
    const int up = b(std::string(n[i]) + "_up"), lo = b(std::string(n[i]) + "_lo"), ft = b(std::string(n[i]) + "_ft");
    const double L1 = norm(skel_.pos[(size_t)lo]), L2 = norm(skel_.pos[(size_t)ft]);
    const BoneXf& pb = fk[(size_t)skel_.parent[(size_t)up]];
    const V3 hip = mulv(pb.R, skel_.pos[(size_t)up]) + pb.t;
    const double ap = std::atan2(pb.R.m[2][1], pb.R.m[1][1]);
    const double tz = skel_.pos[(size_t)up][2] + dz_t;
    const double dy = ty - hip[1], dz = tz - hip[2];
    const double d = std::fmin(std::fmax(py_hypot(dy, dz), std::fabs(L1 - L2) + 1e-4), (L1 + L2) * 0.9995);
    const double b0 = std::atan2(-dz, -dy);
    const double A = std::acos(std::fmin(1.0, std::fmax(-1.0, (L1 * L1 + d * d - L2 * L2) / (2 * L1 * d))));
    const double a1 = b0 - (i < 2 ? -1.0 : 1.0) * A;
    const double ky = hip[1] - L1 * std::cos(a1), kz = hip[2] - L1 * std::sin(a1);
    const double a2 = std::atan2(-(tz - kz), -(ty - ky));
    pose.r(up, (a1 - ap) * kRadToDeg);
    pose.r(lo, (a2 - a1) * kRadToDeg);
    pose.r(ft, foot_deg - a2 * kRadToDeg);
  }
  double ankle() const { return 0.09 * k_; }
  void horse_feet(Pose& p, double phi, const HGait& g) const {
    const auto fk = skel_.fk(&p);
    const double L = horse_leg_len(), S = g.stride * L;
    for (int i = 0; i < 4; i++) {
      const double u = py_mod1(phi - g.phase[i]);
      double z, y = ankle(), ang = 0;
      if (u < g.duty) z = lerp(S / 2, -S / 2, u / g.duty);
      else {
        const double w = (u - g.duty) / (1 - g.duty), s = std::sin(kPi * w);
        z = -S / 2 + S * (0.5 - 0.5 * std::cos(kPi * w));
        y += g.lift * L * s;
        ang = (i < 2 ? 75.0 : 45.0) * std::sin(kPi * std::fmin(1.0, w * 1.25)) * (g.lift > 0.15 ? 1.0 : 0.6);
      }
      solve(p, fk, i, y, z, ang);
    }
  }
  static HGait h_walk() { return {0.64, 0.52, 0.13, {0.25, 0.75, 0.0, 0.5}}; }
  static HGait h_trot() { return {0.44, 0.66, 0.24, {0.0, 0.5, 0.5, 0.0}}; }
  // galope transverso: LH, RH, LF, RF y fase de suspensión
  static HGait h_gallop() { return {0.27, 0.90, 0.33, {0.30, 0.45, 0.0, 0.14}}; }
  void horse_extras(Pose& p, double earl, double earr) const {
    p.r(b("ear_l"), -earl);
    p.r(b("ear_r"), -earr);
  }
  Pose hr_still(double phi) const {
    Pose p = blank();
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * phi), sw = wave(phi);
    p.o(b("body"), 0.0, px(0.45) * br - px(0.45));
    p.r(b("neck"), 4.0 * sw);
    p.r(b("head"), -3.0 * sw, 8.0 * std::sin(2 * kPi * (phi - 0.2)));
    p.r(b("tail"), 3.0 * sw, 0.0, 12.0 * sw);
    p.r(b("tail2"), 0.0, 0.0, 20.0 * std::sin(2 * kPi * (phi - 0.2)));
    horse_extras(p, 30 * pulse(phi, 0.3, 0.15), 30 * pulse(phi, 0.75, 0.15));
    const auto fk = skel_.fk(&p);
    for (int i = 0; i < 4; i++) solve(p, fk, i, ankle(), 0.0, 0.0);
    return p;
  }
  Pose hr_walk(double phi) const {
    Pose p = blank();
    const double c = std::cos(4 * kPi * phi);
    p.o(b("body"), 0.0, -0.035 * k_ + 0.018 * k_ * c);
    p.r(b("body"), 1.0 * std::sin(4 * kPi * phi));
    p.r(b("neck"), 6.0 * c);
    p.r(b("head"), -4.0 * c);
    p.r(b("tail"), 2.0, 0.0, 9.0 * wave(phi));
    p.r(b("tail2"), 0.0, 0.0, 16.0 * std::sin(2 * kPi * phi - 0.9));
    horse_feet(p, phi, h_walk());
    return p;
  }
  Pose hr_trot(double phi) const {
    Pose p = blank();
    const double s = std::sin(4 * kPi * (phi - 0.22));   // suspensión entre diagonales
    p.o(b("body"), 0.0, -0.07 * k_ + 0.065 * k_ * std::sin(4 * kPi * (phi - 0.345)));
    p.r(b("body"), 1.0 * s);
    p.r(b("neck"), 8.0 + 3.0 * s);
    p.r(b("head"), -4.0 - 2.0 * s);
    p.r(b("tail"), 26.0 + 6.0 * s, 0.0, 6.0 * wave(phi));
    p.r(b("tail2"), 22.0 + 8.0 * s);
    horse_extras(p, -10, -10);
    horse_feet(p, phi, h_trot());
    return p;
  }
  Pose hr_gallop(double phi) const {
    Pose p = blank();
    const double pitch = keys(phi, {{0.0, -6}, {0.2, -7}, {0.4, 3}, {0.55, 8}, {0.75, 0}, {0.9, -4}});
    p.o(b("body"), 0.0, keys(phi, {{0.0, -0.11}, {0.15, -0.09}, {0.35, -0.12}, {0.55, -0.06}, {0.8, 0.07}, {0.92, 0.0}}) * k_);
    p.r(b("body"), pitch);
    p.r(b("neck"), keys(phi, {{0.0, 14}, {0.3, 28}, {0.55, 40}, {0.8, 22}}) - pitch);
    p.r(b("head"), -20.0);
    p.r(b("tail"), 60.0 + 10.0 * wave(phi));
    p.r(b("tail2"), 32.0 + 14.0 * std::sin(2 * kPi * phi - 1.2));
    horse_extras(p, -30, -30);
    horse_feet(p, phi, h_gallop());
    return p;
  }
  Pose hr_graze(double phi) const {
    Pose p = blank();
    const double chew = 0.5 - 0.5 * std::cos(6 * kPi * phi), tug = wave(phi);
    p.r(b("body"), young_ ? 10.0 : 4.0);
    p.o(b("body"), 0.0, (young_ ? -0.14 : -0.06) * k_);
    if (young_) p.o(b("neck"), 0.0, -0.03, 0.10);   // el potro estira el cuello para alcanzar el suelo
    p.r(b("neck"), (young_ ? 128.0 : 114.0) + 3.0 * tug, 5.0 * tug);
    p.r(b("head"), -82.0 - 4.0 * chew);
    p.r(b("jaw"), 16.0 * chew, 4.0 * tug);
    p.r(b("tail"), 0.0, 0.0, 16.0 * wave(phi));
    p.r(b("tail2"), 0.0, 0.0, 24.0 * std::sin(2 * kPi * (phi - 0.2)));
    horse_extras(p, 20 * pulse(phi, 0.6, 0.16), 0.0);
    const auto fk = skel_.fk(&p);
    for (int i = 0; i < 4; i++) solve(p, fk, i, ankle(), (i == 0 ? (young_ ? 0.34 : 0.22) : (i == 1 ? (young_ ? -0.22 : -0.10) : 0.0)) * k_, 0.0);
    return p;
  }

  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    std::vector<Clip> out;
    auto add = [&](const char* name, int dflt, double fps, const char* kind, std::function<Pose(double)> fn) {
      auto it = frames.find(name);
      Clip c;
      c.name = name;
      c.frames = it == frames.end() ? dflt : it->second;
      if (c.frames < 1 || c.frames > 4096) throw Error(E_ARG, std::string("número de frames inválido para '") + name + "'");
      c.fps = fps; c.loop = true; c.kind = kind; c.fn = std::move(fn);
      out.push_back(std::move(c));
    };
    // metadatos de marcha: zancada (m), apoyo y pisadas, para que el juego mueva al animal sin patinar
    auto gait = [&](double stride, double beta, std::initializer_list<std::pair<const char*, double>> feet) {
      Clip& c = out.back();
      c.has_speed = true; c.stride = stride; c.beta = beta; c.speed = stride * c.fps / c.frames;
      for (const auto& f : feet)
        c.events.push_back({(int)py_imod(py_round_int(f.second * c.frames), c.frames), "footstep", f.first});
      std::stable_sort(c.events.begin(), c.events.end(), [](const ClipEvent& x, const ClipEvent& y) { return x.frame < y.frame; });
    };
    const double ck = young_ ? 1.6 : 1.0;   // las crías mueven las patas más deprisa
    if (species_ == "rabbit") {
      add("idle", 8, 6, "idle", [this](double t) { return rab_idle(t); });
      add("walk", 8, 9 * ck, "gait", [this](double t) { return rab_hop(t, 0.8); });
      gait(0.30 * k_, 0.4, {{"hind", 0.0}, {"fore", 0.65}});
      add("run", 8, 14 * ck, "gait", [this](double t) { return rab_hop(t, 1.25); });
      gait(0.75 * k_, 0.3, {{"hind", 0.0}, {"fore", 0.65}});
      add("alert", 8, 4, "idle", [this](double t) { return rab_alert(t); });
      add("eat", 8, 8, "idle", [this](double t) { return rab_eat(t); });
      add("groom", 8, 8, "idle", [this](double t) { return rab_groom(t); });
      add("rest", 8, 4, "idle", [this](double t) { return rab_rest(t); });
    } else if (species_ == "chicken") {
      add("idle", 8, 5, "idle", [this](double t) { return chk_idle(t); });
      add("walk", 8, 9 * ck, "gait", [this](double t) { return chk_walk(t, false); });
      gait(0.20 * k_, 0.62, {{"r", 0.5}, {"l", 0.0}});
      add("run", 8, 14 * ck, "gait", [this](double t) { return chk_walk(t, true); });
      gait(0.45 * k_, 0.42, {{"r", 0.5}, {"l", 0.0}});
      add("peck", 8, 8, "idle", [this](double t) { return chk_peck(t); });
      add("scratch", 8, 8, "idle", [this](double t) { return chk_scratch(t); });
      add("flap", 8, 12, "idle", [this](double t) { return chk_flap(t); });
      add("sit", 8, 3, "idle", [this](double t) { return chk_sit(t); });
    } else if (species_ == "duck") {
      add("idle", 8, 5, "idle", [this](double t) { return dk_idle(t); });
      add("walk", 8, 8 * ck, "gait", [this](double t) { return dk_walk(t, false); });
      gait(0.20 * k_, 0.62, {{"r", 0.5}, {"l", 0.0}});
      add("run", 8, 12 * ck, "gait", [this](double t) { return dk_walk(t, true); });
      gait(0.36 * k_, 0.45, {{"r", 0.5}, {"l", 0.0}});
      add("swim", 8, 7, "idle", [this](double t) { return dk_swim(t); });
      add("dabble", 8, 6, "idle", [this](double t) { return dk_dabble(t); });
    } else if (species_ == "horse") {
      const double L = horse_leg_len();
      add("idle", 8, 5, "idle", [this](double t) { return hr_still(t); });
      add("walk", 8, 8, "gait", [this](double t) { return hr_walk(t); });
      gait(h_walk().stride * L / h_walk().duty, h_walk().duty,
           {{"lf", h_walk().phase[0]}, {"rf", h_walk().phase[1]}, {"lh", h_walk().phase[2]}, {"rh", h_walk().phase[3]}});
      add("run", 8, 12, "gait", [this](double t) { return hr_trot(t); });   // trote
      gait(h_trot().stride * L / h_trot().duty, h_trot().duty,
           {{"lf", h_trot().phase[0]}, {"rf", h_trot().phase[1]}, {"lh", h_trot().phase[2]}, {"rh", h_trot().phase[3]}});
      add("gallop", 8, 14, "gait", [this](double t) { return hr_gallop(t); });
      gait(h_gallop().stride * L / h_gallop().duty, h_gallop().duty,
           {{"lf", h_gallop().phase[0]}, {"rf", h_gallop().phase[1]}, {"lh", h_gallop().phase[2]}, {"rh", h_gallop().phase[3]}});
      add("graze", 8, 5, "idle", [this](double t) { return hr_graze(t); });
    } else {
      throw Error(E_ASSET, "especie de corral desconocida: " + species_);
    }
    return out;
  }

 private:
  std::string species_;
  double k_ = 1.0;
  bool male_ = false, young_ = false;
};

// ---------------------------------------------------------------- esquemas de parámetros
std::string schema(const std::vector<std::pair<const char*, const char*>>& kinds,
                   const std::vector<std::pair<const char*, const char*>>& breeds) {
  auto item = [](const char* id, const char* label, const char* type, const Json& def, const char* group) {
    Json o = Json::object();
    o.set("id", id); o.set("label_es", label); o.set("type", type);
    o.set("min", Json()); o.set("max", Json()); o.set("step", Json());
    o.set("default", def); o.set("options", Json::array()); o.set("group", group);
    return o;
  };
  auto options = [](const std::vector<std::pair<const char*, const char*>>& v) {
    Json a = Json::array();
    for (const auto& e : v) {
      Json o = Json::object();
      o.set("id", e.first); o.set("label_es", e.second);
      a.push(o);
    }
    return a;
  };
  Json s = Json::array();
  Json k = item("kind", "Tipo", "enum", Json(kinds[0].first), "cuerpo");
  k.set("options", options(kinds));
  s.push(k);
  Json br = item("breed", "Raza", "enum", Json(breeds[0].first), "color");
  br.set("options", options(breeds));
  s.push(br);
  Json sz = item("size", "Tamaño", "float", Json(1.0), "forma");
  sz.set("min", 0.85); sz.set("max", 1.15); sz.set("step", 0.01);
  s.push(sz);
  Json pt = item("pattern", "Variación del pelaje", "int", Json((int64_t)7), "color");
  pt.set("min", (int64_t)0); pt.set("max", (int64_t)999); pt.set("step", (int64_t)1);
  s.push(pt);
  s.push(item("readable", "Ampliar lo diminuto (máx. x1,5)", "bool", Json(true), "forma"));
  return s.dump(1);
}

}  // namespace

const char* corral_schema_text(const std::string& name) {
  static const std::string rabbit = schema({{"doe", "Coneja"}, {"buck", "Conejo macho"}, {"kit", "Gazapo"}},
                                           {{"brown", "Marrón"}, {"white", "Blanco"}, {"grey", "Gris"}, {"lop", "Belier (orejas caídas)"}, {"wild", "Silvestre (liebre)"}});
  static const std::string chicken = schema({{"hen", "Gallina"}, {"rooster", "Gallo"}, {"chick", "Pollito"}},
                                            {{"redbrown", "Colorada"}, {"white", "Blanca"}, {"black", "Negra"}, {"speckled", "Pinta"}});
  static const std::string duck = schema({{"hen", "Pata"}, {"drake", "Pato macho"}, {"duckling", "Patito"}},
                                         {{"mallard", "Ánade real"}, {"white", "Blanco"}});
  static const std::string horse = schema({{"mare", "Yegua"}, {"stallion", "Semental"}, {"foal", "Potro"}},
                                          {{"bay", "Bayo"}, {"black", "Negro"}, {"chestnut", "Alazán"}, {"grey", "Tordo"}, {"palomino", "Palomino"}, {"pinto", "Pinto"}});
  if (name == "rabbit") return rabbit.c_str();
  if (name == "chicken") return chicken.c_str();
  if (name == "duck") return duck.c_str();
  if (name == "horse") return horse.c_str();
  return nullptr;
}

std::unique_ptr<Animator> make_corral_animator(const Asset& asset, double upp) {
  return std::unique_ptr<Animator>(new Corral(asset, upp));
}

}  // namespace pm
