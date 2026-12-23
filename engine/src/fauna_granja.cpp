// © 2026 Byleem Codex.
// Fauna de granja. Unidades = metros; +z al frente, +y arriba, +x izquierda. Mismo estilo que la vaca (archetypes.cpp).
#include "fauna_granja.hpp"
#include <algorithm>
#include <cmath>
#include <map>
#include "mathx.hpp"

namespace pm {
namespace {

using Strs = std::vector<std::string>;
double r3(double x) { return py_round_digits(x, 3); }
Json V(double x, double y, double z) { return Json::vec3(x, y, z); }
std::string pstr(const Json& p, const char* k) { return p.get(k).str(); }
double pnum(const Json& p, const char* k) { return p.get(k).num(); }

// ---------------------------------------------------------------- constructor de cuadrúpedos
struct Mk {
  Json bones = Json::object(), parts = Json::array(), mats = Json::object(), legs = Json::array();

  void bone(const std::string& n, const std::string& parent, double x, double y, double z) {
    Json o = Json::object();
    o.set("parent", parent); o.set("pos", V(x, y, z));
    bones.set(n, o);
  }
  void E(const std::string& n, const std::string& b, double x, double y, double z, double sx, double sy, double sz,
         const std::string& m, double rx = 0, double ry = 0, double rz = 0) {
    Json o = Json::object();
    o.set("name", n); o.set("bone", b); o.set("shape", "ellipsoid"); o.set("pos", V(x, y, z)); o.set("size", V(sx, sy, sz));
    if (rx != 0 || ry != 0 || rz != 0) o.set("rot", V(rx, ry, rz));
    o.set("material", m);
    parts.push(o);
  }
  void B(const std::string& n, const std::string& b, double x, double y, double z, double sx, double sy, double sz, double rnd,
         const std::string& m) {
    Json o = Json::object();
    o.set("name", n); o.set("bone", b); o.set("shape", "box"); o.set("pos", V(x, y, z)); o.set("size", V(sx, sy, sz));
    o.set("round", rnd); o.set("material", m);
    parts.push(o);
  }
  void T(const std::string& n, const std::string& b, double ax, double ay, double az, double bx, double by, double bz, double r0,
         double r1, const std::string& m) {
    Json o = Json::object();
    o.set("name", n); o.set("bone", b); o.set("shape", "taper"); o.set("from", V(ax, ay, az)); o.set("to", V(bx, by, bz));
    o.set("radius", r0); o.set("radius2", r1); o.set("material", m);
    parts.push(o);
  }
  // Esqueleto común. hip = altura de la cadera; las patas salen del hueso 'body'.
  struct Frame {
    double ah, L1, L2, wx, zf, zh;
    double neck_y, neck_z, head_y, head_z, jaw_y, jaw_z, ear_x, ear_y, ear_z, tail_y, tail_z, tail2_y, tail2_z;
  };
  double hip = 0;
  void skeleton(const Frame& f) {
    hip = f.ah + f.L1 + f.L2;
    Json r = Json::object();
    r.set("parent", Json());
    bones.set("root", r);
    bone("body", "root", 0, hip, 0);
    bone("neck", "body", 0, f.neck_y, f.neck_z);
    bone("head", "neck", 0, f.head_y, f.head_z);
    bone("jaw", "head", 0, f.jaw_y, f.jaw_z);
    bone("ear_l", "head", f.ear_x, f.ear_y, f.ear_z);
    bone("ear_r", "head", -f.ear_x, f.ear_y, f.ear_z);
    bone("tail", "body", 0, f.tail_y, f.tail_z);
    bone("tail2", "tail", 0, f.tail2_y, f.tail2_z);
  }
  // Pata con articulaciones marcadas y pezuña hendida. r = {hombro/muslo, rodilla, caña, pezuña}
  void add_legs(const Frame& f, double top, double knee, double shin, double hoof, const std::string& up_mat,
                const std::string& lo_mat, const std::string& hoof_mat) {
    const struct { const char* n; int x; bool front; } lg[4] = {{"lf", 1, true}, {"rf", -1, true}, {"lh", 1, false}, {"rh", -1, false}};
    for (const auto& l : lg) {
      const std::string n = l.n, up = n + "_up", lo = n + "_lo", ft = n + "_ft";
      bone(up, "body", l.x * f.wx, 0, l.front ? f.zf : f.zh);
      bone(lo, up, 0, -f.L1, 0);
      bone(ft, lo, 0, -f.L2, 0);
      if (l.front) {
        T(up, up, 0, top * 0.6, 0, 0, -f.L1, 0, top, knee, up_mat);
      } else {
        E(n + "_thigh", up, 0, -0.1 * f.L1, 0.1 * top, top * 0.95, f.L1 * 0.65, top * 1.55, up_mat);
        T(up, up, 0, -0.1 * f.L1, -0.3 * top, 0, -f.L1, 0, top * 0.85, knee, up_mat);
      }
      E(n + "_knee", lo, 0, 0, l.front ? 0.1 * knee : -0.25 * knee, knee * 1.05, knee * 1.2, knee * 1.1, up_mat);
      T(lo, lo, 0, 0, 0, 0, -f.L2 + 0.3 * f.ah, 0, shin * 1.1, shin, lo_mat);
      E(n + "_fetlock", ft, 0, 0.1 * f.ah, 0, shin * 1.15, shin * 1.1, shin * 1.2, lo_mat);
      const double hh = f.ah * 0.55;
      B(ft, ft, 0, -(f.ah - hh), hoof * 0.35, hoof, hh, hoof * 1.2, hoof * 0.3, hoof_mat);
      Json e = Json::object();
      e.set("name", n); e.set("upper", up); e.set("lower", lo); e.set("foot", ft); e.set("front", l.front);
      legs.push(e);
    }
  }
  void eyes(double x, double y, double z, double r) {
    E("eye_l", "head", x, y, z, r, r * 1.2, r * 1.05, "eye");
    E("eye_r", "head", -x, y, z, r, r * 1.2, r * 1.05, "eye");
  }
  Json finish(const char* name, double fit, double rx, double rz) {
    Json eye = Json::object();
    eye.set("ramp", "eye"); eye.set("keep", true);
    mats.set("eye", eye);
    // solo los materiales usados
    Json used = Json::object();
    for (const auto& m : mats.members()) {
      bool u = false;
      for (const Json& pt : parts.items()) u |= pt.get("material").str() == m.first;
      for (const auto& o : mats.members())
        if (o.second.is_object())
          if (const Json* pc = o.second.find("patch")) u |= pc->get("mat").str() == m.first;
      if (u) used.set(m.first, m.second);
    }
    Json out = Json::object();
    out.set("name", name);
    out.set("fit", fit);
    out.set("bones", bones); out.set("parts", parts); out.set("materials", used);
    Json sh = Json::object();
    sh.set("rx", rx); sh.set("rz", rz);
    out.set("shadow", sh);
    return out;
  }
};

Json patched(const std::string& ramp, const std::string& other, double cut, double scale, const Json& seed) {
  Json m = Json::object(), pt = Json::object();
  m.set("ramp", ramp);
  pt.set("mat", other); pt.set("cut", cut); pt.set("scale", scale); pt.set("seed", seed);
  m.set("patch", pt);
  return m;
}

// ---------------------------------------------------------------- edades: deforma un adulto en joven o cría
struct Grow {
  double body_x, body_y, body_z, leg_l, leg_r, head, neck;
};
Grow grow_of(const std::string& age) {
  if (age == "cria") return {0.52, 0.52, 0.48, 0.67, 0.58, 0.69, 0.54};
  if (age == "joven") return {0.78, 0.80, 0.79, 0.89, 0.80, 0.86, 0.79};
  return {1, 1, 1, 1, 1, 1, 1};
}
enum Group { G_ROOT, G_BODY, G_NECK, G_HEAD, G_LEG };
Group group_of(const std::string& b) {
  if (b == "root") return G_ROOT;
  if (b == "neck") return G_NECK;
  if (b == "head" || b == "jaw" || b.compare(0, 3, "ear") == 0) return G_HEAD;
  if (b.size() > 3 && b[b.size() - 3] == '_') return G_LEG;
  return G_BODY;
}
V3 factor(const Grow& g, Group gr) {
  switch (gr) {
    case G_NECK: return V3{{g.neck, g.neck, g.neck}};
    case G_HEAD: return V3{{g.head, g.head, g.head}};
    case G_LEG: return V3{{g.leg_r, g.leg_l, g.leg_r}};
    default: return V3{{g.body_x, g.body_y, g.body_z}};
  }
}
Json scale_v(const Json& v, const V3& f) { return V(v.at(0).num() * f[0], v.at(1).num() * f[1], v.at(2).num() * f[2]); }

// Aplica la edad a un asset adulto en metros (huesos y partes). 'k' además escala todo uniformemente.
Json grow_asset(const Json& a, const Grow& g, double k) {
  Json out = a;
  const Json& bones = a.get("bones");
  Json nb = Json::object();
  for (const auto& m : bones.members()) {
    Json b = m.second;
    if (const Json* pos = m.second.find("pos")) {
      const std::string parent = m.second.get("parent").str();
      V3 f = factor(g, group_of(parent));
      if (m.first == "body") f = V3{{1, g.leg_l, 1}};
      else if (group_of(m.first) == G_LEG && parent != "body") f = V3{{g.leg_r, g.leg_l, g.leg_r}};
      b.set("pos", scale_v(*pos, V3{{f[0] * k, f[1] * k, f[2] * k}}));
    }
    nb.set(m.first, b);
  }
  Json np = Json::array();
  for (const Json& p : a.get("parts").items()) {
    Json q = p;
    const Group gr = group_of(p.get("bone").str());
    V3 f = factor(g, gr);
    f = V3{{f[0] * k, f[1] * k, f[2] * k}};
    for (const char* key : {"pos", "size", "from", "to"})
      if (const Json* v = p.find(key)) q.set(key, scale_v(*v, f));
    const double rf = gr == G_LEG ? f[0] : (f[0] + f[1]) / 2;
    for (const char* key : {"radius", "radius2", "round"})
      if (const Json* v = p.find(key)) q.set(key, v->num() * rf);
    np.push(q);
  }
  Json mats = Json::object();
  for (const auto& m : a.get("materials").members()) {
    Json v = m.second;
    if (v.is_object())
      if (const Json* pt = v.find("patch")) {
        Json q = *pt;
        q.set("scale", pt->get("scale").num() * g.body_x * k);
        v.set("patch", q);
      }
    mats.set(m.first, v);
  }
  out.set("bones", nb); out.set("parts", np); out.set("materials", mats);
  out.set("fit", a.get("fit").num() * std::max(g.body_y, g.leg_l) * k);
  Json sh = Json::object();
  sh.set("rx", a.get("shadow").get("rx").num() * g.body_x * k);
  sh.set("rz", a.get("shadow").get("rz").num() * g.body_z * k);
  out.set("shadow", sh);
  return out;
}

// Datos del animador (calculados sobre el adulto y reescalados a la edad).
struct AnimSpec {
  double muzzle_y, muzzle_z;   // punta baja del morro en el hueso 'head'
  double belly;                // punto más bajo del vientre respecto al hueso 'body'
  double stride_k, walk_fps;   // zancada (en longitudes de pata) y velocidad del adulto
  double run_fps;
  double graze_bend;           // cuánto puede agacharse el cuerpo al comer
};
Json animator_json(const Json& legs, const AnimSpec& s, const Grow& g, double k, const std::string& age, double leg_len) {
  Json an = Json::object();
  an.set("type", "farm"); an.set("body", "body"); an.set("head", "head"); an.set("neck", "neck"); an.set("jaw", "jaw");
  an.set("tail", "tail"); an.set("tail2", "tail2"); an.set("ear_l", "ear_l"); an.set("ear_r", "ear_r");
  an.set("legs", legs);
  an.set("muzzle_y", s.muzzle_y * g.head * k); an.set("muzzle_z", s.muzzle_z * g.head * k);
  an.set("belly", s.belly * g.body_y * k);
  an.set("stride_k", s.stride_k); an.set("walk_fps", s.walk_fps); an.set("run_fps", s.run_fps);
  an.set("graze_bend", s.graze_bend);
  an.set("young", age == "cria");
  an.set("mother_speed", s.stride_k * leg_len * k * s.walk_fps / 8.0);   // paso de la madre
  return an;
}

Json aged(Mk& m, const char* name, const AnimSpec& s, const std::string& age, double k, double leg_len, double fit, double rx,
          double rz) {
  const Grow g = grow_of(age);
  Json a = m.finish(name, fit, rx, rz);
  a = grow_asset(a, g, k);
  a.set("animator", animator_json(m.legs, s, g, k, age, leg_len));
  return a;
}

// ---------------------------------------------------------------- cerdo
Json swine_build_impl(const Json& p) {
  const std::string breed = pstr(p, "breed"), age = pstr(p, "age");
  const bool boar = pstr(p, "sex") == "macho" && age != "cria";
  const bool wild = breed == "jabalino";
  const bool mud = p.get("mud").as_bool();
  const double fat = pnum(p, "fat") * (age == "cria" ? 1.1 : 1.0), fw = std::sqrt(fat);
  const double k = pnum(p, "size") * (boar && age == "adulto" ? 1.07 : 1.0);
  Mk m;
  const Mk::Frame f{0.055, 0.19, 0.17, 0.15 * fw, 0.31, -0.36, 0.17, 0.40, 0.03, 0.17, -0.09, 0.08,
                    0.12, 0.12, 0.0, 0.26, -0.58, -0.02, -0.07};
  m.skeleton(f);
  const std::string legm = breed == "manchado" ? "leg" : "coat";
  // tronco: barril largo y redondo, jamones y paletas
  m.E("barrel", "body", 0, 0.15, -0.05, 0.245 * fw, 0.255 * fw, 0.50, "coat");
  m.E("ham", "body", 0, 0.18, -0.38, 0.235 * fw, 0.245, 0.24, "coat");
  m.E("chest", "body", 0, 0.16, 0.27, 0.23 * fw, 0.255 * (boar ? 1.08 : 1.0), 0.26, "coat");
  m.E("back", "body", 0, 0.29, -0.08, 0.15, 0.12, 0.46, "coat");
  if (boar) m.E("shield", "body", 0, 0.29, 0.22, 0.19, 0.16, 0.24, "coat");
  if (!wild && breed != "negro") m.E("belly", "body", 0, 0.01, -0.03, 0.18 * fw, 0.10 * fw, 0.38, "belly");
  else m.E("belly", "body", 0, 0.01, -0.03, 0.18 * fw, 0.10 * fw, 0.38, "coat");
  if (!boar && age == "adulto")
    for (int i = 0; i < 4; i++)
      for (int sg : {1, -1})
        m.T("teat" + std::to_string(i) + (sg > 0 ? "l" : "r"), "body", sg * 0.09, -0.07, -0.26 + 0.13 * i, sg * 0.10, -0.135,
            -0.26 + 0.13 * i, 0.026, 0.017, "snout");
  if (boar) m.E("sheath", "body", 0, -0.085, 0.02, 0.035, 0.04, 0.08, "coat");
  m.add_legs(f, 0.095, 0.052, 0.043, 0.047, "coat", legm, "hoof");
  // cuello grueso, sin cintura
  m.T("neck", "neck", 0, -0.02, -0.12, 0, 0.0, 0.15, 0.22 * fw, 0.165, "coat");
  m.E("throat", "neck", 0, -0.11, 0.06, 0.12, 0.10, 0.14, "coat");
  // cabeza cónica con el disco del hocico
  m.E("skull", "head", 0, 0.01, 0.05, 0.155, 0.15, 0.14, "face");
  for (int sg : {1, -1}) m.E(sg > 0 ? "jowl_l" : "jowl_r", "head", sg * 0.08, -0.06, 0.05, 0.085, 0.095, 0.11, "face");
  m.T("face", "head", 0, 0.01, 0.07, 0, -0.055, 0.29, 0.115, 0.066, "face");
  m.T("snout", "head", 0, -0.055, 0.28, 0, -0.062, 0.355, 0.068, 0.074, "snout");
  for (int sg : {1, -1}) m.E(sg > 0 ? "nostril_l" : "nostril_r", "head", sg * 0.028, -0.06, 0.425, 0.016, 0.026, 0.014, "eye");
  m.T("lip", "jaw", 0, -0.02, -0.02, 0, -0.035, 0.18, 0.068, 0.04, "face");
  m.eyes(0.105, 0.055, 0.155, 0.027);
  const bool pricked = wild || breed == "negro";
  for (int sg : {1, -1}) {
    const std::string eb = sg > 0 ? "ear_l" : "ear_r";
    if (pricked) {
      m.T(eb, eb, 0, -0.01, 0, sg * 0.075, 0.14, -0.01, 0.065, 0.014, "ear");
    } else {   // orejas grandes caídas hacia delante
      m.T(eb, eb, 0, 0, -0.01, sg * 0.085, 0.085, 0.05, 0.062, 0.050, "ear");
      m.T(eb + "_tip", eb, sg * 0.085, 0.085, 0.05, sg * 0.105, 0.035, 0.16, 0.050, 0.014, "ear");
    }
    if (boar) {   // colmillos que suben por fuera del hocico
      const double t = age == "adulto" ? 1.0 : 0.6;
      m.T(sg > 0 ? "tusk_l" : "tusk_r", "head", sg * 0.065, -0.095, 0.29, sg * (0.07 + 0.09 * t), -0.095 + 0.14 * t, 0.31,
          0.034, 0.018, "horn");
    }
  }
  // cerdas: cresta en cruz y lomo (verraco y jabalino)
  if (boar || wild) {
    for (int i = 0; i < 9; i++) {
      const double z = 0.40 - 0.085 * i, y = 0.40 + (i < 4 && boar ? 0.04 : 0.0);
      const double h = (boar ? 0.13 : 0.06) * (i < 5 ? 1.0 : 0.7);
      m.T("bristle" + std::to_string(i), "body", 0, y - 0.03, z, 0, y + h, z - 0.06, 0.04, 0.016, "bristle");
    }
    m.T("mane", "neck", 0, 0.14, -0.08, 0, 0.14, 0.10, 0.045, 0.035, "bristle");
    m.E("crest", "head", 0, 0.14, 0.02, 0.05, 0.05, 0.09, "bristle");
  }
  // cola rizada (o recta con mechón en el jabalino)
  if (wild) {
    m.T("tail", "tail", 0, 0, 0.02, 0, -0.08, -0.07, 0.028, 0.018, "coat");
    m.E("tuft", "tail2", 0, -0.06, -0.02, 0.03, 0.06, 0.03, "bristle");
    m.T("tail2", "tail2", 0, 0, 0, 0, -0.05, -0.02, 0.018, 0.015, "coat");
  } else {
    m.T("tail", "tail", 0, 0, 0.02, 0, 0.02, -0.07, 0.030, 0.026, "snout");
    m.T("tail2", "tail2", 0, 0.035, 0.0, 0, 0.09, -0.04, 0.025, 0.023, "snout");
    m.T("curl1", "tail2", 0, 0.09, -0.04, 0.03, 0.07, 0.03, 0.023, 0.020, "snout");
    m.T("curl2", "tail2", 0.03, 0.07, 0.03, 0.03, 0.02, 0.0, 0.020, 0.016, "snout");
  }
  if (wild && age == "cria")   // rayón: franjas claras a lo largo
    for (int sg : {1, -1}) {
      const std::string s = sg > 0 ? "l" : "r";
      m.T("stripe_hi_" + s, "body", sg * 0.14 * fw, 0.375, -0.42, sg * 0.14 * fw, 0.375, 0.30, 0.032, 0.032, "stripe");
      m.T("stripe_lo_" + s, "body", sg * 0.238 * fw, 0.22, -0.42, sg * 0.232 * fw, 0.22, 0.30, 0.032, 0.032, "stripe");
    }
  if (mud) {   // costras de barro: vientre, patas, flancos y hocico
    m.E("mud_belly", "body", 0, -0.005, -0.04, 0.195 * fw, 0.10 * fw, 0.36, "mud");
    for (int sg : {1, -1}) {
      const std::string s = sg > 0 ? "l" : "r";
      m.E("mud_a_" + s, "body", sg * 0.21 * fw, 0.08, -0.24, 0.06, 0.12, 0.15, "mud");
      m.E("mud_b_" + s, "body", sg * 0.205 * fw, 0.05, 0.14, 0.055, 0.10, 0.11, "mud");
      m.E("mud_c_" + s, "body", sg * 0.19 * fw, 0.22, -0.02 * sg - 0.06, 0.06, 0.06, 0.07, "mud");
    }
    for (const char* n : {"lf", "rf", "lh", "rh"}) m.T(std::string("mud_") + n, std::string(n) + "_lo", 0, -0.05, 0, 0, -0.15, 0, 0.05, 0.052, "mud");
    m.E("mud_snout", "head", 0, -0.11, 0.33, 0.05, 0.03, 0.05, "mud");
  }

  std::string coat = "pig_pink", face = "pig_pink", ear = "pig_pink", snout = "snout", bristle = "pig_dark", belly = "pig_pale";
  if (breed == "negro") { coat = "cow_black"; face = "cow_black"; ear = "cow_black"; snout = "pig_dark"; bristle = "fur_black"; }
  if (wild) { coat = "cow_brown"; face = "cow_brown"; ear = "fur_brown"; snout = "pig_dark"; bristle = "hair_black"; }
  if (breed == "manchado") {
    m.mats.set("coat", patched(coat, "patch", 0.52, 0.22, p.get("pattern")));
    m.mats.set("patch", "cow_black");
    m.mats.set("leg", coat);
    ear = "cow_black";
  } else {
    m.mats.set("coat", coat);
  }
  m.mats.set("face", face); m.mats.set("ear", ear); m.mats.set("snout", snout); m.mats.set("bristle", bristle);
  m.mats.set("belly", belly); m.mats.set("horn", "horn"); m.mats.set("hoof", "pig_dark"); m.mats.set("mud", "dirt");
  m.mats.set("stripe", "fur_cream");
  if (breed != "rosa" && breed != "manchado") m.mats.set("hoof", "hoof_dark");

  const AnimSpec an{-0.135, 0.36, -0.09, 0.95, 10, 14, 0.10};
  const double grow_k = k * (age == "cria" ? 0.90 : 1.0);
  return aged(m, "swine", an, age, grow_k, f.L1 + f.L2, 1.9, 0.26, 0.66);
}

// ---------------------------------------------------------------- oveja
Json sheep_build_impl(const Json& p) {
  const std::string breed = pstr(p, "breed"), age = pstr(p, "age");
  const bool ram = pstr(p, "sex") == "macho" && age != "cria";
  const bool shorn = p.get("shorn").as_bool() && age != "cria";
  const double fat = pnum(p, "fat"), fw = std::sqrt(fat);
  const double k = pnum(p, "size") * (ram && age == "adulto" ? 1.09 : 1.0);
  Mk m;
  const Mk::Frame f{0.05, 0.20, 0.19, 0.11 * fw, 0.22, -0.25, 0.20, 0.29, 0.14, 0.13, -0.06, 0.05,
                    0.085, 0.03, -0.01, 0.20, -0.40, -0.09, -0.02};
  m.skeleton(f);
  const double rx = (shorn ? 0.155 : 0.215) * fw, ry = (shorn ? 0.165 : 0.20), rz = shorn ? 0.36 : 0.39, cy = 0.09;
  m.E("barrel", "body", 0, cy, -0.02, rx, ry, rz, "wool");
  if (shorn) {   // recién esquilada: se le notan las caderas y la paleta
    for (int sg : {1, -1}) {
      const std::string s = sg > 0 ? "l" : "r";
      m.E("hip_" + s, "body", sg * 0.09, 0.19, -0.27, 0.075, 0.09, 0.11, "wool");
      m.E("shoulder_" + s, "body", sg * 0.09, 0.12, 0.22, 0.08, 0.14, 0.12, "wool");
    }
    m.E("chest", "body", 0, 0.06, 0.27, 0.13, 0.15, 0.13, "wool");
  } else {   // vellón: mechones redondos sobre el barril
    const double br = age == "cria" ? 0.078 : 0.087;
    int n = 0;
    for (int i = 0; i < 6; i++) {
      const double z = -0.33 + 0.125 * i, e = std::sqrt(std::max(0.35, 1.0 - (z / 0.45) * (z / 0.45)));
      for (int j = 0; j < 7; j++) {
        const double a = (-105.0 + 35.0 * j + (i % 2 ? 14.0 : -4.0)) * kDegToRad;
        m.E("curl" + std::to_string(n++), "body", std::sin(a) * rx * 0.76 * e, cy + std::cos(a) * ry * 0.76 * e, z, br, br, br,
            "wool");
      }
    }
    m.E("wool_rear", "body", 0, cy + 0.03, -0.34, 0.15 * fw, 0.16, 0.12, "wool");
    m.E("wool_front", "body", 0, cy - 0.01, 0.30, 0.15 * fw, 0.17, 0.12, "wool");
  }
  if (ram) m.E("sheath", "body", 0, -0.08, -0.02, 0.03, 0.035, 0.06, "leg");
  else if (age == "adulto") m.E("udder", "body", 0, -0.065, -0.22, 0.08, 0.065, 0.09, "udder");
  m.add_legs(f, 0.058, 0.036, 0.029, 0.034, shorn ? "wool" : "leg", "leg", "hoof");
  if (!shorn)
    for (const char* n : {"lf", "rf", "lh", "rh"}) m.E(std::string("cuff_") + n, std::string(n) + "_up", 0, -0.04, 0, 0.068, 0.09, 0.075, "wool");
  // cuello corto y erguido
  const double nk = ram ? 1.3 : 1.0;
  m.T("neck", "neck", 0, -0.04, -0.07, 0, 0.12, 0.11, (shorn ? 0.095 : 0.145) * nk, (shorn ? 0.065 : 0.095) * nk, "wool");
  // cabeza alargada de cara lisa
  m.E("skull", "head", 0, 0.015, 0.025, 0.085, 0.085, 0.09, "face");
  m.T("nose", "head", 0, 0.005, 0.05, 0, -0.085, 0.175, 0.074, 0.046, "face");
  m.E("muzzle", "head", 0, -0.095, 0.19, 0.046, 0.034, 0.032, "muzzle");
  m.T("chin", "jaw", 0, -0.01, 0.0, 0, -0.055, 0.09, 0.038, 0.025, "face");
  m.eyes(0.074, 0.02, 0.085, 0.022);
  for (int sg : {1, -1}) m.E(sg > 0 ? "nostril_l" : "nostril_r", "head", sg * 0.022, -0.088, 0.22, 0.012, 0.012, 0.01, "eye");
  if (!shorn) {
    m.E("topknot", "head", 0, 0.095, 0.0, 0.078, 0.055, 0.075, "wool");
    m.E("topknot2", "head", 0, 0.085, 0.055, 0.052, 0.040, 0.045, "wool");
  }
  for (int sg : {1, -1}) {
    const std::string eb = sg > 0 ? "ear_l" : "ear_r";
    m.T(eb, eb, 0, 0, 0, sg * 0.115, ram ? -0.055 : -0.02, 0.015, 0.036, 0.026, "ear");
  }
  if (ram) {   // cuernos en espiral: suben, van atrás, bajan y vuelven al frente
    const int n = age == "adulto" ? 11 : 6;
    for (int sg : {1, -1}) {
      double px = sg * 0.055, py = 0.085, pz = 0.02;
      for (int i = 0; i < n; i++) {
        const double a = (-20.0 + 31.0 * (i + 1)) * kDegToRad, R = 0.155 - 0.0065 * i;
        const double x = sg * (0.11 + 0.012 * i), y = 0.0 + R * std::cos(a), z = -0.015 - R * std::sin(a);
        m.T((sg > 0 ? "horn_l" : "horn_r") + std::to_string(i), "head", px, py, pz, x, y, z, 0.056 - 0.0032 * i, 0.053 - 0.0032 * i,
            "ramhorn");
        px = x; py = y; pz = z;
      }
    }
  }
  // cola corta y lanuda que cuelga
  m.T("tail", "tail", 0, 0, 0.01, 0, -0.09, -0.02, shorn ? 0.028 : 0.055, shorn ? 0.022 : 0.048, "wool");
  m.T("tail2", "tail2", 0, 0, 0, 0, -0.08, 0.0, shorn ? 0.022 : 0.045, shorn ? 0.016 : 0.03, "wool");

  std::string wool = "cow_white", face = "fur_cream", leg = "fur_cream", ear = "fur_cream", muzzle = "cow_muzzle";
  if (breed == "negra") { wool = "fur_black"; face = "cow_black"; leg = "cow_black"; ear = "cow_black"; muzzle = "fur_grey"; }
  if (breed == "cara_cafe") { face = "cow_brown"; leg = "cow_brown"; ear = "cow_brown"; muzzle = "cow_muzzle"; }
  if (breed == "blanca") { face = "fur_cream"; leg = "fur_cream"; ear = "fur_cream"; muzzle = "pig_pale"; }
  if (shorn) {   // trasquilones: tono desigual donde pasó la tijera
    m.mats.set("wool", patched(wool, "stubble", 0.50, 0.10, p.get("pattern")));
    m.mats.set("stubble", breed == "negra" ? "cow_black" : "fur_cream");
  } else {
    m.mats.set("wool", wool);
  }
  m.mats.set("face", face); m.mats.set("leg", leg); m.mats.set("ear", ear); m.mats.set("muzzle", muzzle);
  m.mats.set("udder", "pig_pale"); m.mats.set("ramhorn", "wood_light"); m.mats.set("hoof", "hoof_dark");

  const AnimSpec an{-0.125, 0.19, -0.10, 1.0, 10, 14, 0.14};
  return aged(m, "sheep", an, age, k * (age == "cria" ? 1.05 : 1.0), f.L1 + f.L2, 1.5, 0.24, 0.52);
}

// ---------------------------------------------------------------- cabra
Json goat_build_impl(const Json& p) {
  const std::string breed = pstr(p, "breed"), age = pstr(p, "age");
  const bool billy = pstr(p, "sex") == "macho" && age != "cria";
  const double fat = pnum(p, "fat"), fw = std::sqrt(fat);
  const double k = pnum(p, "size") * (billy && age == "adulto" ? 1.09 : 1.0);
  Mk m;
  const Mk::Frame f{0.05, 0.215, 0.20, 0.095 * fw, 0.22, -0.25, 0.17, 0.28, 0.21, 0.13, -0.06, 0.05,
                    0.07, 0.045, -0.01, 0.20, -0.37, 0.06, -0.035};
  m.skeleton(f);
  m.E("barrel", "body", 0, 0.085, -0.04, 0.145 * fw, 0.165 * fw, 0.33, "coat");
  m.E("chest", "body", 0, 0.085, 0.20, 0.12 * fw, 0.175, 0.17, "coat");
  m.E("rump", "body", 0, 0.14, -0.27, 0.12 * fw, 0.115, 0.13, "coat");
  m.E("spine", "body", 0, 0.20, -0.04, 0.06, 0.06, 0.32, "back");
  for (int sg : {1, -1}) m.E(sg > 0 ? "hip_l" : "hip_r", "body", sg * 0.08 * fw, 0.18, -0.26, 0.055, 0.07, 0.08, "coat");
  if (billy) m.E("sheath", "body", 0, -0.075, -0.02, 0.028, 0.035, 0.06, "coat");
  else if (age == "adulto") {
    m.E("udder", "body", 0, -0.085, -0.21, 0.08, 0.085, 0.09, "udder");
    for (int sg : {1, -1}) m.T(sg > 0 ? "teat_l" : "teat_r", "body", sg * 0.05, -0.12, -0.20, sg * 0.055, -0.19, -0.19, 0.022, 0.015, "udder");
  }
  m.add_legs(f, 0.052, 0.035, 0.027, 0.033, "coat", "leg", "hoof");
  const double nk = billy ? 1.35 : 1.0;
  m.T("neck", "neck", 0, -0.05, -0.07, 0, 0.20, 0.17, 0.095 * nk, 0.052 * nk, "neckm");
  m.E("skull", "head", 0, 0.02, 0.02, 0.078, 0.078, 0.085, "face");
  m.T("nose", "head", 0, 0.01, 0.05, 0, -0.085, 0.165, 0.066, 0.038, "face");
  m.E("muzzle", "head", 0, -0.09, 0.175, 0.040, 0.032, 0.030, "muzzle");
  m.T("chin", "jaw", 0, -0.01, 0.0, 0, -0.055, 0.085, 0.033, 0.022, "face");
  m.eyes(0.068, 0.025, 0.075, 0.022);
  for (int sg : {1, -1}) m.E(sg > 0 ? "nostril_l" : "nostril_r", "head", sg * 0.02, -0.085, 0.203, 0.011, 0.011, 0.009, "eye");
  if (age != "cria") {   // barba
    const double L = billy ? (age == "adulto" ? 0.17 : 0.10) : 0.065;
    m.T("beard", "jaw", 0, -0.04, 0.06, 0, -0.04 - L, 0.04, billy ? 0.034 : 0.022, 0.008, "beard");
  }
  for (int sg : {1, -1}) {
    const std::string s = sg > 0 ? "l" : "r", eb = "ear_" + s;
    if (breed == "cafe") m.T(eb, eb, 0, 0, 0, sg * 0.085, -0.075, 0.02, 0.028, 0.024, "ear");
    else m.T(eb, eb, 0, 0, 0, sg * 0.125, 0.025, -0.01, 0.031, 0.012, "ear");
    if (age == "cria") {
      m.T("bud_" + s, "head", sg * 0.035, 0.08, 0.02, sg * 0.04, 0.115, 0.0, 0.018, 0.010, "horn");
    } else {   // cuernos en sable hacia atrás (más largos y abiertos en el macho)
      const double L = (billy ? 1.0 : 0.62) * (age == "adulto" ? 1.0 : 0.6), w = billy ? 1.0 : 0.45;
      const double x0 = sg * 0.038, r = billy ? 0.038 : 0.024;
      m.T("horn_" + s, "head", x0, 0.07, 0.01, sg * (0.038 + 0.05 * w * L), 0.07 + 0.19 * L, -0.05 * L, r, r * 0.8, "horn");
      m.T("horn2_" + s, "head", sg * (0.038 + 0.05 * w * L), 0.07 + 0.19 * L, -0.05 * L, sg * (0.038 + 0.13 * w * L),
          0.07 + 0.27 * L, -0.18 * L, r * 0.8, r * 0.55, "horn");
      m.T("horn3_" + s, "head", sg * (0.038 + 0.13 * w * L), 0.07 + 0.27 * L, -0.18 * L, sg * (0.038 + 0.23 * w * L),
          0.07 + 0.22 * L, -0.29 * L, r * 0.55, r * 0.25, "horn");
    }
  }
  // cola corta y erguida
  m.T("tail", "tail", 0, -0.01, 0.01, 0, 0.065, -0.04, 0.035, 0.030, "coat");
  m.T("tail2", "tail2", 0, 0, 0, 0, 0.05, -0.02, 0.030, 0.012, "beard");

  std::string coat = "cow_white", face = "cow_white", leg = "cow_white", neckm = "cow_white", back = "cow_white",
              ear = "cow_white", beard = "fur_cream";
  if (breed == "cafe") { coat = "cow_tan"; face = "cow_brown"; leg = "cow_brown"; neckm = "cow_tan"; back = "cow_brown"; ear = "cow_brown"; beard = "cow_brown"; }
  if (breed == "negra") { coat = "fur_black"; face = "cow_black"; leg = "cow_black"; neckm = "fur_black"; back = "cow_black"; ear = "cow_black"; beard = "cow_black"; }
  if (breed == "pinta") {
    m.mats.set("coat", patched("cow_white", "patch", 0.49, 0.28, p.get("pattern")));
    m.mats.set("patch", "cow_brown");
    face = "cow_brown"; neckm = "cow_brown"; ear = "cow_brown"; back = "cow_white";
  } else {
    m.mats.set("coat", coat);
  }
  m.mats.set("face", face); m.mats.set("leg", leg); m.mats.set("neckm", neckm); m.mats.set("back", back);
  m.mats.set("ear", ear); m.mats.set("beard", beard); m.mats.set("muzzle", breed == "negra" ? "fur_grey" : "cow_muzzle");
  m.mats.set("udder", "pig_pale"); m.mats.set("horn", "horn"); m.mats.set("hoof", "hoof_dark");

  const AnimSpec an{-0.12, 0.175, -0.08, 1.05, 10, 15, 0.14};
  return aged(m, "goat", an, age, k, f.L1 + f.L2, 1.45, 0.18, 0.48);
}

// ---------------------------------------------------------------- vacuno joven (reutiliza el arquetipo cow)
Json calf_build_impl(const Json& p) {
  const std::string age = pstr(p, "age"), sex = pstr(p, "sex");
  const bool male = sex == "macho";
  Json q = Json::object();
  q.set("kind", male && age != "cria" ? "bull" : "cow");
  q.set("breed", p.get("breed"));
  q.set("size", male && age == "joven" ? 0.95 : 1.0);
  q.set("fat", p.get("fat"));
  q.set("pattern", p.get("pattern"));
  q.set("horns", age == "cria" ? "none" : "short");
  if (age == "adulto") {
    q.set("size", p.get("size"));
    q.set("horns", "auto");
    Json c = archetype_build("cow", q);
    c.set("name", "calf");
    return c;
  }
  Json a = archetype_build("cow", q);
  Json parts = Json::array();
  for (const Json& pt : a.get("parts").items()) {
    const std::string n = pt.get("name").str();
    if (n == "udder" || n.compare(0, 4, "teat") == 0) continue;   // ubre aún sin desarrollar
    if (age == "cria" && n == "sheath") continue;
    if (n.compare(0, 5, "horn2") == 0) continue;                // novillo: solo los pitones
    parts.push(pt);
  }
  a.set("parts", parts);
  Grow g = grow_of(age);
  if (age == "cria") g = {0.50, 0.50, 0.47, 0.66, 0.55, 0.69, 0.53};
  const double k = pnum(p, "size");
  const Json legs = a.get("animator").get("legs");
  Json out = grow_asset(a, g, k);
  out.set("name", "calf");
  const AnimSpec an{-0.34, 0.45, -0.31, 1.0, 8, 11, 0.16};
  out.set("animator", animator_json(legs, an, g, k, age, 0.82));
  return out;
}

// ---------------------------------------------------------------- esquemas
struct Opt { const char* id; const char* label; };
Json param(const char* id, const char* label, const char* type, const char* group) {
  Json j = Json::object();
  j.set("id", id); j.set("label_es", label); j.set("type", type);
  j.set("min", Json()); j.set("max", Json()); j.set("step", Json()); j.set("default", Json());
  j.set("options", Json::array()); j.set("group", group);
  return j;
}
Json p_enum(const char* id, const char* label, std::initializer_list<Opt> opts, const char* def, const char* group) {
  Json j = param(id, label, "enum", group), a = Json::array();
  for (const Opt& o : opts) {
    Json e = Json::object();
    e.set("id", o.id); e.set("label_es", o.label);
    a.push(e);
  }
  j.set("default", def); j.set("options", a);
  return j;
}
Json p_float(const char* id, const char* label, double lo, double hi, double def) {
  Json j = param(id, label, "float", "forma");
  j.set("min", lo); j.set("max", hi); j.set("step", 0.01); j.set("default", def);
  return j;
}
Json p_bool(const char* id, const char* label) {
  Json j = param(id, label, "bool", "estado");
  j.set("default", false);
  return j;
}
std::string schema_dump(const char* sex_f, const char* sex_m, const char* cria, const char* joven, const char* adulto,
                        const Json& breed, const Json* state, const char* def_age = "adulto") {
  Json a = Json::array();
  a.push(p_enum("sex", "Sexo", {{"hembra", sex_f}, {"macho", sex_m}}, "hembra", "cuerpo"));
  a.push(p_enum("age", "Edad", {{"cria", cria}, {"joven", joven}, {"adulto", adulto}}, def_age, "cuerpo"));
  a.push(breed);
  a.push(p_float("size", "Tamaño", 0.9, 1.1, 1.0));
  a.push(p_float("fat", "Gordura", 0.85, 1.25, 1.0));
  Json pat = param("pattern", "Patrón de manchas", "int", "color");
  pat.set("min", (int64_t)0); pat.set("max", (int64_t)999); pat.set("step", (int64_t)1); pat.set("default", (int64_t)7);
  a.push(pat);
  if (state) a.push(*state);
  return a.dump(1);
}

Json common_sample(PCG32& rng, const Strs& breeds) {
  Json p = Json::object();
  p.set("sex", rng.choice(Strs{"hembra", "hembra", "macho"}));
  p.set("age", rng.choice(Strs{"adulto", "adulto", "joven", "cria"}));
  p.set("breed", rng.choice(breeds));
  p.set("size", r3(rng.uniform(0.96, 1.04)));
  p.set("fat", r3(rng.uniform(0.93, 1.1)));
  p.set("pattern", (int64_t)(rng.next_u32() % 1000u));
  return p;
}

}  // namespace

Json granja_calf_sample(PCG32& rng) {
  Json p = common_sample(rng, {"holstein", "holstein", "jersey", "hereford", "angus", "brown"});
  p.set("age", rng.choice(Strs{"cria", "cria", "joven"}));
  return p;
}
Json granja_swine_sample(PCG32& rng) {
  Json p = common_sample(rng, {"rosa", "rosa", "manchado", "negro", "jabalino"});
  p.set("mud", rng.random() < 0.3);
  return p;
}
Json granja_sheep_sample(PCG32& rng) {
  Json p = common_sample(rng, {"blanca", "blanca", "negra", "cara_cafe"});
  p.set("shorn", rng.random() < 0.25);
  return p;
}
Json granja_goat_sample(PCG32& rng) { return common_sample(rng, {"blanca", "cafe", "negra", "pinta"}); }
Json granja_calf_build(const Json& p) { return calf_build_impl(p); }
Json granja_swine_build(const Json& p) { return swine_build_impl(p); }
Json granja_sheep_build(const Json& p) { return sheep_build_impl(p); }
Json granja_goat_build(const Json& p) { return goat_build_impl(p); }

const char* granja_schema_text(const std::string& name) {
  static const std::map<std::string, std::string> t = [] {
    std::map<std::string, std::string> m;
    m["calf"] = schema_dump("Hembra (ternera, vaquilla, vaca)", "Macho (becerro, novillo, toro)", "Cría (becerro/ternera)",
                            "Joven (novillo/vaquilla)", "Adulto (vaca/toro)",
                            p_enum("breed", "Raza", {{"holstein", "Holstein"}, {"jersey", "Jersey"}, {"hereford", "Hereford"},
                                                     {"angus", "Angus"}, {"brown", "Parda"}}, "holstein", "color"), nullptr, "cria");
    const Json mud = p_bool("mud", "Con barro");
    m["swine"] = schema_dump("Cerda", "Verraco", "Lechón", "Cerdo joven (primal)", "Adulto",
                             p_enum("breed", "Raza", {{"rosa", "Rosa"}, {"manchado", "Manchado"}, {"negro", "Negro"},
                                                      {"jabalino", "Pardo tipo jabalí"}}, "rosa", "color"), &mud);
    const Json shorn = p_bool("shorn", "Esquilada");
    m["sheep"] = schema_dump("Oveja (borrega)", "Carnero (borrego)", "Cordero (borreguito)", "Joven (borrego/borrega)", "Adulto",
                             p_enum("breed", "Raza", {{"blanca", "Blanca"}, {"negra", "Negra"}, {"cara_cafe", "Cara café"}},
                                    "blanca", "color"), &shorn);
    m["goat"] = schema_dump("Cabra", "Macho cabrío (chivo)", "Cabrito", "Joven (chiva/chivo)", "Adulto",
                            p_enum("breed", "Raza", {{"blanca", "Blanca"}, {"cafe", "Café"}, {"negra", "Negra"}, {"pinta", "Pinta"}},
                                   "blanca", "color"), nullptr);
    return m;
  }();
  auto it = t.find(name);
  return it == t.end() ? nullptr : it->second.c_str();
}

// ================================================================ animador
namespace {

struct FLeg {
  int up, lo, ft;
  double walk, run, bend, L1, L2, z0;
  std::string name;
};

class Farm : public Animator {
 public:
  Farm(const Asset& a, double upp) : Animator(a, upp) {
    auto req = [&](const char* k) { return skel_.require(cfg_.get(k).str()); };
    body_ = req("body"); neck_ = req("neck"); head_ = req("head"); jaw_ = req("jaw");
    tail_ = req("tail"); tail2_ = req("tail2"); earl_ = req("ear_l"); earr_ = req("ear_r");
    const auto fk = skel_.fk(nullptr);
    for (const Json& j : cfg_.get("legs").items()) {
      FLeg l;
      l.name = j.get("name").str();
      l.up = skel_.require(j.get("upper").str()); l.lo = skel_.require(j.get("lower").str()); l.ft = skel_.require(j.get("foot").str());
      l.walk = l.name == "lh" ? 0.0 : (l.name == "lf" ? 0.75 : (l.name == "rh" ? 0.5 : 0.25));   // paso lateral
      l.run = (l.name == "lf" || l.name == "rh") ? 0.0 : 0.5;                                    // trote en diagonal
      l.bend = j.get("front").as_bool() ? -1.0 : 1.0;
      l.L1 = norm(skel_.pos[(size_t)l.lo]); l.L2 = norm(skel_.pos[(size_t)l.ft]);
      l.z0 = fk[(size_t)l.up].t[2];
      legs_.push_back(l);
    }
    ah_ = fk[(size_t)legs_[0].ft].t[1];
    L_ = legs_[0].L1 + legs_[0].L2;
    hip_ = fk[(size_t)body_].t[1];
    young_ = cfg_.get("young").as_bool();
    const double sk = cfg_.get_num("stride_k", 1.0);
    walk_ = gait(0.68, sk, 0.13, 0.95, 0.02, -1);
    run_ = gait(0.45, sk * 1.9, 0.30, 0.86, 0.07, 1);
  }

  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    std::vector<Clip> out;
    const double wfps = cfg_.get_num("walk_fps", 9), rfps = cfg_.get_num("run_fps", 14);
    auto add = [&](const char* name, double fps, const char* kind, std::function<Pose(double)> fn) {
      Clip c;
      c.name = name;
      auto it = frames.find(name);
      c.frames = it == frames.end() ? 8 : it->second;
      if (c.frames < 1 || c.frames > 4096) throw Error(E_ARG, std::string("número de frames inválido para '") + name + "'");
      c.fps = fps; c.loop = true; c.kind = kind; c.fn = std::move(fn);
      out.push_back(std::move(c));
      return &out.back();
    };
    auto steps = [&](Clip* c, const Gait& g, bool run) {
      for (const FLeg& l : legs_)
        c->events.push_back({(int)py_imod(py_round_int(py_mod1(-(run ? l.run : l.walk)) * c->frames), c->frames), "footstep", l.name});
      std::stable_sort(c->events.begin(), c->events.end(), [](const ClipEvent& a, const ClipEvent& b) { return a.frame < b.frame; });
      c->has_speed = true;
      c->stride = g.stride; c->beta = g.beta;
      c->speed = g.stride * c->fps / c->frames;
    };
    add("idle", 5, "idle", [this](double t) { return idle_pose(t); });
    steps(add("walk", wfps, "gait", [this](double t) { return gait_pose(t, false); }), walk_, false);
    steps(add("run", rfps, "gait", [this](double t) { return gait_pose(t, true); }), run_, true);
    add("graze", 5, "idle", [this](double t) { return graze_pose(t); });
    add("rest", 4, "idle", [this](double t) { return rest_pose(t); });
    if (young_) {
      add("hop", 11, "idle", [this](double t) { return hop_pose(t); });
      // seguir a la madre: su velocidad con pasos cortos y rápidos
      const double f = std::fmin(20.0, std::fmax(wfps, cfg_.get_num("mother_speed", 1.0) * 8.0 / walk_.stride));
      steps(add("follow", std::round(f), "gait", [this](double t) {
              Pose p = gait_pose(t, false);
              p.r(neck_, -10.0);
              p.r(tail_, 14.0, 0.0, 20.0 * std::sin(4 * kPi * t));
              return p;
            }), walk_, false);
      add("nurse", 7, "idle", [this](double t) { return nurse_pose(t); });
    }
    return out;
  }

 private:
  Gait gait(double beta, double stride_k, double lift_k, double yref_k, double amp_k, int bounce) const {
    Gait g;
    g.beta = beta;
    g.stride = stride_k * L_;
    g.lift = std::fmax(lift_k * L_, 1.4 * upp_);
    g.y_ref = ah_ + yref_k * L_;
    g.y_amp = std::fmax(amp_k * L_, 0.5 * upp_);
    g.bounce = bounce; g.heel = 0; g.toe = 25; g.ht = 0;
    for (int it = 0; it < 80; it++) {   // acorta la zancada hasta que la pata alcance
      bool ok = true;
      for (int i = 0; i <= 40 && ok; i++) {
        double z, y, a;
        const double phi = g.beta * i / 40;
        g.foot(phi, ah_, z, y, a);
        ok = py_hypot(z, g.hip_y(phi) - y) <= 0.985 * L_;
      }
      if (ok) break;
      g.stride *= 0.97;
    }
    return g;
  }
  // IK de 2 huesos: coloca el tobillo en altura ty y desplazamiento tz respecto a su apoyo en reposo.
  void solve(const FLeg& l, Pose& pose, const std::vector<BoneXf>& fk, double ty, double tz, double foot_deg) const {
    const BoneXf& pb = fk[(size_t)body_];
    const V3 hip = mulv(pb.R, skel_.pos[(size_t)l.up]) + pb.t;
    const double ap = std::atan2(pb.R.m[2][1], pb.R.m[1][1]);
    tz += l.z0;
    const double dy = ty - hip[1], dz = tz - hip[2];
    const double d = std::fmin(std::fmax(py_hypot(dy, dz), std::fabs(l.L1 - l.L2) + 1e-4), (l.L1 + l.L2) * 0.9995);
    const double A = std::acos(std::fmin(1.0, std::fmax(-1.0, (l.L1 * l.L1 + d * d - l.L2 * l.L2) / (2 * l.L1 * d))));
    const double a1 = std::atan2(-dz, -dy) - l.bend * A;
    const double ky = hip[1] - l.L1 * std::cos(a1), kz = hip[2] - l.L1 * std::sin(a1);
    const double a2 = std::atan2(-(tz - kz), -(ty - ky));
    pose.r(l.up, (a1 - ap) * kRadToDeg);
    pose.r(l.lo, (a2 - a1) * kRadToDeg);
    pose.r(l.ft, foot_deg - a2 * kRadToDeg);
  }
  void stand(Pose& p, double front_z = 0.0) const {
    const auto fk = skel_.fk(&p);
    for (const FLeg& l : legs_) solve(l, p, fk, ah_, l.name == "lf" ? front_z : 0.0, 0.0);
  }
  static double pulse(double t, double at, double w) {
    const double d = std::fabs(py_mod1(t - at + 0.5) - 0.5);
    return d < w ? 0.5 + 0.5 * std::cos(kPi * d / w) : 0.0;
  }
  void ears(Pose& p, double l, double r) const {
    p.r(earl_, 0.0, l * 0.6, l);
    p.r(earr_, 0.0, -r * 0.6, -r);
  }

  Pose idle_pose(double t) const {
    Pose p(skel_.size());
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * t), sw = std::sin(2 * kPi * t);
    p.o(body_, 0.0, 0.6 * upp_ * br - 0.5 * upp_);
    p.r(neck_, 4.0 * sw);
    p.r(head_, -2.0 * sw, 12.0 * std::sin(2 * kPi * (t - 0.2)));
    p.r(tail_, 0.0, 0.0, 26 * std::sin(4 * kPi * t));
    p.r(tail2_, 0.0, 0.0, 28 * std::sin(4 * kPi * (t - 0.1)));
    ears(p, 30 * pulse(t, 0.3, 0.14), 30 * pulse(t, 0.75, 0.14));
    stand(p);
    return p;
  }
  Pose gait_pose(double t, bool run) const {
    const Gait& g = run ? run_ : walk_;
    Pose p(skel_.size());
    const double a2 = 4 * kPi * (t - g.beta / 2);
    p.o(body_, 0.0, g.hip_y(t) - hip_);
    p.r(body_, (run ? 4.0 : 1.5) * std::sin(a2));
    p.r(neck_, (run ? 8.0 : 5.0) * std::sin(a2 + 1.0));
    p.r(head_, -(run ? 6.0 : 3.5) * std::sin(a2 + 1.0));
    p.r(tail_, run ? 18 : 3, 0.0, 14 * std::sin(2 * kPi * t));
    p.r(tail2_, run ? 8 : 0, 0.0, 22 * std::sin(2 * kPi * t - 0.9));
    ears(p, run ? -16.0 : 6 * std::sin(a2), run ? -16.0 : 6 * std::sin(a2));
    const auto fk = skel_.fk(&p);
    for (const FLeg& l : legs_) {
      double z, y, ang;
      g.foot(py_mod1(t + (run ? l.run : l.walk)), ah_, z, y, ang);
      solve(l, p, fk, y, z, ang * 0.6);
    }
    return p;
  }
  double muzzle_height(const Pose& p) const {
    const auto fk = skel_.fk(&p);
    const V3 q = mulv(fk[(size_t)head_].R, v3(0, cfg_.get_num("muzzle_y", -0.1), cfg_.get_num("muzzle_z", 0.2))) + fk[(size_t)head_].t;
    return q[1];
  }
  // Comer: baja el cuello (el hocico queda mirando al suelo, sin meterse bajo el pecho) y, si no llega, baja la base del
  // cuello, inclina el pecho y flexiona las patas hasta que el morro toca el suelo.
  Pose graze_pose(double t) const {
    const double bend = cfg_.get_num("graze_bend", 0.12);
    const double face = 42.0;   // inclinación final de la cara
    double neck = 40, low = 0, drop = 0, pitch = 2;
    for (int i = 0; i < 100; i++) {
      Pose q(skel_.size());
      q.o(body_, 0.0, -drop); q.r(body_, pitch); q.o(neck_, 0.0, -low, 0.35 * low); q.r(neck_, neck);
      q.r(head_, face - neck - pitch);
      if (muzzle_height(q) <= 0.02) break;
      if (neck < 72) neck += 2;
      else if (low < 0.30 * L_) low += 0.02 * L_;
      else if (pitch < 2 + 90 * bend) pitch += 1;
      else if (drop < bend * L_ * 1.8) drop += 0.02 * L_;
      else break;
    }
    Pose p(skel_.size());
    const double chew = 0.5 - 0.5 * std::cos(6 * kPi * t), tug = std::sin(2 * kPi * t);
    p.o(body_, 0.0, -drop);
    p.r(body_, pitch);
    p.o(neck_, 0.0, -low, 0.35 * low);
    p.r(neck_, neck + 2.0 * tug, 12.0 * tug);
    p.r(head_, face - neck - pitch - 8.0 * chew);
    p.r(jaw_, 18.0 * chew, 5.0 * tug);
    p.r(tail_, 0.0, 0.0, 18 * tug);
    ears(p, 20 * pulse(t, 0.6, 0.16), 0.0);
    stand(p, 0.22 * L_);
    return p;
  }

  Pose rest_pose(double t) const {
    Pose p(skel_.size());
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * t);
    const double drop = hip_ + cfg_.get_num("belly", -0.1) - 0.015;   // el vientre toca el suelo
    p.o(body_, 0.0, -drop + 0.6 * upp_ * br);
    p.r(neck_, 2.0 * br);
    p.r(head_, 6.0, 10.0);
    p.r(jaw_, 12.0 * (0.5 - 0.5 * std::cos(6 * kPi * t)));
    p.r(tail_, young_ ? 0.0 : 20.0, 0.0, 18.0 + 10.0 * std::sin(2 * kPi * t));
    ears(p, 24 * pulse(t, 0.4, 0.15), 0.0);
    for (const FLeg& l : legs_) {   // patas dobladas bajo el cuerpo, asomando al frente y a un lado
      const bool front = l.bend < 0;
      const double side = l.name[0] == 'l' ? 1.0 : -1.0;
      p.r(l.up, front ? -74.0 : -80.0, 0.0, side * 16.0);
      p.r(l.lo, front ? 160.0 : 148.0);
      p.r(l.ft, front ? -86.0 : -68.0);
    }
    return p;
  }
  // Brinco de juego: se agazapa, salta con las patas recogidas y aterriza.
  Pose hop_pose(double t) const {
    Pose p(skel_.size());
    const bool air = t > 0.2 && t < 0.8;
    const double u = air ? (t - 0.2) / 0.6 : 0.0;
    const double h = air ? std::sin(kPi * u) * 0.75 * L_ : 0.0;
    const double crouch = air ? 0.0 : std::sin(kPi * py_mod1(t + 0.2) / 0.4) * 0.22 * L_;
    p.o(body_, 0.0, h - crouch);
    p.r(body_, air ? -16.0 * std::cos(kPi * u) : 0.0, 0.0, air ? 9.0 * std::sin(kPi * u) : 0.0);
    p.r(neck_, air ? -14.0 : 10.0);
    p.r(head_, 0.0, air ? 14.0 * std::sin(kPi * u) : 0.0);
    p.r(tail_, 20.0, 0.0, 30.0 * std::sin(6 * kPi * t));
    ears(p, air ? 26.0 * std::sin(2 * kPi * u) : 0.0, air ? 26.0 * std::sin(2 * kPi * u) : 0.0);
    const auto fk = skel_.fk(&p);
    for (const FLeg& l : legs_) {
      const bool front = l.bend < 0;
      const double tuck = air ? std::sin(kPi * u) : 0.0;
      solve(l, p, fk, ah_ + h + 0.34 * L_ * tuck, (front ? 0.16 : -0.20) * L_ * tuck, (front ? 30.0 : -20.0) * tuck);
    }
    return p;
  }
  // Mamar: cuello estirado al frente y arriba, empujones y cola que no para.
  Pose nurse_pose(double t) const {
    Pose p(skel_.size());
    const double push = std::sin(4 * kPi * t);
    p.o(body_, 0.0, -0.16 * L_, 0.035 * L_ * push);
    p.r(body_, 7.0);
    p.r(neck_, -20.0 - 6.0 * push);
    p.r(head_, -32.0 + 5.0 * push);
    p.r(jaw_, 14.0 * (0.5 - 0.5 * std::cos(8 * kPi * t)));
    p.r(tail_, 34.0, 0.0, 36.0 * std::sin(8 * kPi * t));
    p.r(tail2_, 12.0, 0.0, 30.0 * std::sin(8 * kPi * t - 0.8));
    ears(p, -18.0, -18.0);
    stand(p);
    return p;
  }

  int body_, neck_, head_, jaw_, tail_, tail2_, earl_, earr_;
  double ah_, L_, hip_;
  bool young_ = false;
  std::vector<FLeg> legs_;
  Gait walk_, run_;
};

}  // namespace

std::unique_ptr<Animator> make_farm_animator(const Asset& asset, double upp) {
  return std::unique_ptr<Animator>(new Farm(asset, upp));
}

}  // namespace pm
