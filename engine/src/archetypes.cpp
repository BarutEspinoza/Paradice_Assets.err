// © 2026 Byleem Codex.
#include "fauna_corral.hpp"
#include "archetypes.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include <map>
#include "fauna_granja.hpp"
#include "mathx.hpp"
#include "palette.hpp"
#include "fauna_peces.hpp"
#include "persona.hpp"
#include "schema_data.hpp"

namespace pm {

// ---------------------------------------------------------------- PRNG
PCG32::PCG32(uint64_t seed, uint64_t stream) {
  state_ = 0;
  inc_ = (stream << 1) | 1ULL;
  next_u32();
  state_ += seed;
  next_u32();
}
uint32_t PCG32::next_u32() {
  uint64_t old = state_;
  state_ = old * 6364136223846793005ULL + inc_;
  uint32_t xs = (uint32_t)(((old >> 18) ^ old) >> 27);
  uint32_t rot = (uint32_t)(old >> 59);
  return (xs >> rot) | (xs << ((32 - rot) & 31));
}
uint64_t fnv1a64(const std::string& text) {
  uint64_t h = 0xCBF29CE484222325ULL;
  for (unsigned char b : text) h = (h ^ b) * 0x100000001B3ULL;
  return h;
}

namespace {

using Strs = std::vector<std::string>;
double r3(double x) { return py_round_digits(x, 3); }   // round(x, 3) de Python

Json V(double x, double y, double z) { return Json::vec3(x, y, z); }

// ---- helpers de construcción (equivalentes 1:1 a los de generator/archetypes.py)
Json ell(const std::string& name, const std::string& bone, const Json& pos, const Json& size, const std::string& mat,
         const Json* rot = nullptr) {
  Json o = Json::object();
  o.set("name", name); o.set("bone", bone); o.set("shape", "ellipsoid"); o.set("pos", pos); o.set("size", size);
  if (rot) o.set("rot", *rot);
  o.set("material", mat);
  return o;
}
Json box(const std::string& name, const std::string& bone, const Json& pos, const Json& size, double rnd, const std::string& mat) {
  Json o = Json::object();
  o.set("name", name); o.set("bone", bone); o.set("shape", "box"); o.set("pos", pos); o.set("size", size);
  if (rnd > 0) o.set("round", rnd);
  o.set("material", mat);
  return o;
}
Json caps(const std::string& name, const std::string& bone, const Json& a, const Json& b, double r, const std::string& mat) {
  Json o = Json::object();
  o.set("name", name); o.set("bone", bone); o.set("shape", "capsule"); o.set("from", a); o.set("to", b);
  o.set("radius", r); o.set("material", mat);
  return o;
}
Json cyl(const std::string& name, const std::string& bone, const Json& a, const Json& b, double r, const std::string& mat,
         const char* shape = "cylinder", const double* r2 = nullptr, const double* scale = nullptr) {
  Json o = Json::object();
  o.set("name", name); o.set("bone", bone); o.set("shape", shape); o.set("from", a); o.set("to", b); o.set("radius", r);
  if (r2) o.set("radius2", *r2);
  if (scale) { Json sc = Json::array(); sc.push(scale[0]); sc.push(scale[1]); o.set("scale", sc); }
  o.set("material", mat);
  return o;
}
Json disc(const std::string& name, const std::string& bone, const Json& pos, double r, double half, const std::string& mat) {
  return cyl(name, bone, V(pos.at(0).num(), pos.at(1).num(), pos.at(2).num() - half),
             V(pos.at(0).num(), pos.at(1).num(), pos.at(2).num() + half), r, mat);
}
Json bone_(const Json& parent, const Json* pos = nullptr, const Json* rot = nullptr) {
  Json o = Json::object();
  o.set("parent", parent);
  if (pos) o.set("pos", *pos);
  if (rot) o.set("rot", *rot);
  return o;
}
Json bone_p(const std::string& parent, const Json& pos) { return bone_(Json(parent), &pos); }
Json root_bone() {
  Json r = Json::object();
  r.set("parent", Json());
  return r;
}
Json eye_mat() {
  Json eye = Json::object();
  eye.set("ramp", "eye"); eye.set("keep", true);
  return eye;
}

double pnum(const Json& p, const char* k) { return p.get(k).num(); }
std::string pstr(const Json& p, const char* k) { return p.get(k).str(); }

// ================================================================ humanoide
void legs_block(Json& bones, Json& parts, const std::string& s, double x, double lw, double L1, double L2, double ft,
                const std::string& mat_pants, const std::string& mat_shoe) {
  const std::string t = "thigh_" + s, sh = "shin_" + s, fo = "foot_" + s;
  bones.set(t, bone_p("pelvis", V(x, 0, 0)));
  bones.set(sh, bone_p(t, V(0, -L1, 0)));
  bones.set(fo, bone_p(sh, V(0, -L2, 0)));
  parts.push(caps(t, t, V(0, 0.02, 0), V(0, -L1, 0), 0.052 * lw, mat_pants));
  parts.push(caps(sh, sh, V(0, 0, 0), V(0, -L2 + 0.01, 0), 0.044 * lw, mat_pants));
  parts.push(box(fo, fo, V(0, -0.012, 0.032 * ft), V(0.044 * lw, 0.03, 0.07 * ft), 0.02, mat_shoe));
}

Json humanoid_sample(PCG32& rng) {
  const Strs hats = {"none", "none", "cap", "straw", "hood"};
  const std::string hat = rng.choice(hats);
  Json p = Json::object();
  p.set("height", r3(rng.uniform(0.92, 1.1)));
  p.set("head", r3(rng.uniform(0.9, 1.15)));
  p.set("build", r3(rng.uniform(0.85, 1.3)));
  p.set("legs", r3(rng.uniform(0.88, 1.15)));
  p.set("skin", rng.choice(family("skin")));
  p.set("hair", rng.choice(family("hair")));
  p.set("hair_style", rng.choice(Strs{"short", "short", "long", "bald", "tuft"}));
  p.set("shirt", rng.choice(family("cloth")));
  p.set("pants", rng.choice(family("pants")));
  p.set("shoes", rng.choice(Strs{"leather", "pants_grey"}));
  p.set("hat", hat);
  p.set("hat_color", rng.choice(family("cloth")));
  p.set("backpack", rng.random() < 0.3);
  p.set("beard", rng.random() < 0.2);
  p.set("muscle", r3(rng.uniform(0.0, 0.6)));
  if (rng.random() < 0.4) p.set("belly", r3(rng.uniform(0.0, 0.5)));
  else p.set("belly", 0.0);
  p.set("shoulders", r3(rng.uniform(0.9, 1.2)));
  p.set("torso_len", r3(rng.uniform(0.9, 1.15)));
  p.set("arm_len", r3(rng.uniform(0.9, 1.15)));
  p.set("hand", r3(rng.uniform(0.85, 1.25)));
  p.set("foot", r3(rng.uniform(0.85, 1.25)));
  p.set("neck", r3(rng.uniform(0.0, 0.6)));
  return p;
}

Json humanoid_build(const Json& p) {
  const double H = pnum(p, "height"), hd = pnum(p, "head"), b = pnum(p, "build"), lg = pnum(p, "legs");
  const double mu = pnum(p, "muscle"), bel = pnum(p, "belly"), sw = pnum(p, "shoulders"), tl = pnum(p, "torso_len");
  const double al = pnum(p, "arm_len"), hn = pnum(p, "hand"), ft = pnum(p, "foot"), nk = pnum(p, "neck");
  const double bw = std::sqrt(b);
  const double mw = 1.0 + 0.35 * mu;
  const double lw = bw * mw;
  const double L1 = 0.13 * lg * H, L2 = 0.12 * lg * H, ah = 0.035;
  const double hipy = ah + L1 + L2;
  const double hx = 0.07 * bw;
  const double TL = tl * H;
  const double hdx = 1.02 * hd * (0.85 + 0.15 * H);
  const double neck_h = 0.05 * nk * H;
  const double head_y = 0.235 * TL + neck_h;
  const double tx = 0.135 * bw * (1.0 + 0.1 * mu) * (0.55 + 0.45 * sw);
  const double UA = 0.10 * al * H, FA = 0.085 * al * H;
  Json bones = Json::object();
  bones.set("root", root_bone());
  bones.set("pelvis", bone_p("root", V(0, hipy, 0)));
  bones.set("spine", bone_p("pelvis", V(0, 0.02, 0)));
  bones.set("head", bone_p("spine", V(0, head_y, 0)));
  Json parts = Json::array();
  const struct { const char* s; int sg; } sides[2] = {{"l", 1}, {"r", -1}};
  for (const auto& sd : sides) {
    const std::string s = sd.s;
    const int sg = sd.sg;
    legs_block(bones, parts, s, sg * hx, lw, L1, L2, ft, "pants", "shoes");
    const double shx = sg * (0.135 * bw * sw * (1.0 + 0.1 * mu) + 0.035 * mw);
    bones.set("arm_" + s, bone_p("spine", V(shx, 0.205 * TL, 0)));
    bones.set("forearm_" + s, bone_p("arm_" + s, V(0, -UA, 0)));
    parts.push(caps("arm_" + s, "arm_" + s, V(0, 0.01, 0), V(0, -UA, 0), 0.04 * lw, "shirt"));
    parts.push(caps("forearm_" + s, "forearm_" + s, V(0, 0, 0), V(0, -FA + 0.005, 0), 0.036 * lw, "skin"));
    parts.push(ell("hand_" + s, "forearm_" + s, V(0, -FA, 0), V(0.04 * hn, 0.04 * hn, 0.04 * hn), "skin"));
  }
  parts.push(ell("pelvis", "pelvis", V(0, 0.0, 0), V(0.12 * bw, 0.06, 0.09 * bw), "pants"));
  parts.push(ell("torso", "spine", V(0, 0.115 * TL, 0), V(tx, 0.135 * TL, 0.1 * bw), "shirt"));
  if (bel > 0.02)
    parts.push(ell("belly", "spine", V(0, 0.07 * TL, 0.05 + 0.03 * bel),
                   V((0.1 + 0.03 * bel) * bw, 0.08 + 0.04 * bel, 0.06 + 0.07 * bel), "shirt"));
  if (nk > 0.05) parts.push(cyl("neck", "spine", V(0, 0.2 * TL, 0), V(0, head_y + 0.02, 0), 0.045 * bw, "skin"));
  parts.push(ell("head", "head", V(0, 0.13 * hdx, 0), V(0.15 * hdx, 0.15 * hdx, 0.14 * hdx), "skin"));
  parts.push(ell("eye_l", "head", V(0.055 * hdx, 0.115 * hdx, 0.128 * hdx), V(0.02 * hdx, 0.026 * hdx, 0.017 * hdx), "eye"));
  parts.push(ell("eye_r", "head", V(-0.055 * hdx, 0.115 * hdx, 0.128 * hdx), V(0.02 * hdx, 0.026 * hdx, 0.017 * hdx), "eye"));
  Json mats = Json::object();
  mats.set("skin", p.get("skin")); mats.set("shirt", p.get("shirt")); mats.set("pants", p.get("pants"));
  mats.set("shoes", p.get("shoes"));
  mats.set("eye", eye_mat());
  const std::string hs = pstr(p, "hair_style");
  if (hs != "bald") {
    mats.set("hair", p.get("hair"));
    parts.push(ell("hair", "head", V(0, 0.165 * hdx, -0.03 * hdx), V(0.158 * hdx, 0.135 * hdx, 0.15 * hdx), "hair"));
    if (hs == "long")
      parts.push(ell("hair_back", "head", V(0, 0.07 * hdx, -0.07 * hdx), V(0.155 * hdx, 0.17 * hdx, 0.10 * hdx), "hair"));
    if (hs == "tuft") parts.push(ell("tuft", "head", V(0, 0.29 * hdx, 0.02), V(0.05, 0.05, 0.05), "hair"));
  }
  const std::string hat = pstr(p, "hat");
  if (hat != "none") {
    mats.set("hat", p.get("hat_color"));
    if (hat == "cap") {
      parts.push(ell("cap", "head", V(0, 0.2 * hdx, -0.005), V(0.16 * hdx, 0.115 * hdx, 0.155 * hdx), "hat"));
      parts.push(box("visor", "head", V(0, 0.185 * hdx, 0.15 * hdx), V(0.08, 0.012, 0.06), 0.008, "hat"));
    } else if (hat == "straw") {
      Json o = Json::object();
      o.set("name", "brim"); o.set("bone", "head"); o.set("shape", "cylinder"); o.set("pos", V(0, 0.235 * hdx, 0));
      o.set("radius", 0.24 * hdx); o.set("half", 0.012); o.set("material", "hat");
      parts.push(o);
      Json c = Json::object();
      c.set("name", "crown"); c.set("bone", "head"); c.set("shape", "cylinder"); c.set("pos", V(0, 0.285 * hdx, 0));
      c.set("radius", 0.12 * hdx); c.set("half", 0.045); c.set("material", "hat");
      parts.push(c);
    } else if (hat == "hood") {
      parts.push(ell("hood", "head", V(0, 0.15 * hdx, -0.03), V(0.17 * hdx, 0.165 * hdx, 0.155 * hdx), "hat"));
    }
  }
  if (p.get("beard").as_bool()) {
    mats.setdefault("hair", p.get("hair"));
    parts.push(ell("beard", "head", V(0, 0.045 * hdx, 0.075 * hdx), V(0.1 * hdx, 0.075 * hdx, 0.075 * hdx), "hair"));
  }
  if (p.get("backpack").as_bool()) {
    mats.set("pack", "leather");
    parts.push(box("pack", "spine", V(0, 0.12 * TL, -0.12 * bw), V(0.09 * bw, 0.1, 0.045), 0.02, "pack"));
  }
  const double top = hipy + 0.02 + head_y + 0.28 * hdx;
  Json out = Json::object();
  out.set("name", "humanoid");
  out.set("fit", top + 0.07);
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", 0.15 * bw + 0.02); sh.set("rz", 0.13);
  out.set("shadow", sh);
  Json an = Json::object();
  an.set("type", "biped"); an.set("pelvis", "pelvis"); an.set("chest", "spine"); an.set("head", "head");
  auto leg = [](const char* s) {
    Json l = Json::object();
    l.set("upper", std::string("thigh_") + s); l.set("lower", std::string("shin_") + s);
    l.set("foot", std::string("foot_") + s); l.set("side", s);
    return l;
  };
  auto arm = [](const char* s) {
    Json l = Json::object();
    l.set("upper", std::string("arm_") + s); l.set("lower", std::string("forearm_") + s); l.set("side", s);
    return l;
  };
  Json legs = Json::array(); legs.push(leg("l")); legs.push(leg("r"));
  Json arms = Json::array(); arms.push(arm("l")); arms.push(arm("r"));
  an.set("legs", legs);
  an.set("arms", arms);
  an.set("build", b * (1.0 + 0.25 * bel + 0.1 * mu));
  an.set("arm_len", al * H);
  an.set("foot", ft);
  out.set("animator", an);
  return out;
}

// ================================================================ cuadrúpedos
struct QuadD {
  const char* name;
  double L1, L2, ah;
  double body[3];
  double wx, zf, head, neck_y, neck_z, tail_y, r1, r2;
  const char* foot_mat;
  double snout[4];
  bool nostrils, nose;
  double ear[2];
  double tail[5];
  double fit;
};
const QuadD kPig = {"pig", 0.05, 0.04, 0.02, {0.14, 0.14, 0.21}, 0.07, 0.12, 0.135, 0.07, 0.2, 0.11, 0.046, 0.04,
                    "hoof", {0.14, 0.07, 0.07, 0.07}, true, false, {0.07, 0.05}, {0.03, -0.035, 0.04, 0.015, 0.014}, 0.78};
const QuadD kDog = {"dog", 0.115, 0.105, 0.03, {0.075, 0.085, 0.2}, 0.055, 0.15, 0.08, 0.09, 0.18, 0.09, 0.036, 0.026,
                    "coat", {0.06, 0.1, 0.036, 0.03}, false, true, {0.1, 0.04}, {0.07, -0.08, 0.085, -0.03, 0.022}, 0.95};
const QuadD kCat = {"cat", 0.095, 0.085, 0.03, {0.062, 0.072, 0.17}, 0.045, 0.12, 0.075, 0.075, 0.15, 0.07, 0.028, 0.021,
                    "coat", {0.05, 0.03, 0.03, 0.028}, false, true, {0.105, 0.045}, {0.06, -0.1, 0.15, -0.03, 0.02}, 0.8};

Json quad_build(const Json& p, const QuadD& d) {
  const double s = pnum(p, "size"), fat = pnum(p, "fat"), bl = pnum(p, "body_len"), ll = pnum(p, "leg_len");
  const double hdp = pnum(p, "head"), sn = pnum(p, "snout_len"), es = pnum(p, "ear_size"), tl = pnum(p, "tail_len");
  const double fw = std::sqrt(fat);
  const double L1 = d.L1 * s * ll, L2 = d.L2 * s * ll, ah = d.ah * s;
  const double hipy = ah + L1 + L2;
  const double bx = d.body[0] * s * fw, by = d.body[1] * s * fw, bz = d.body[2] * s * bl;
  const double wx = d.wx * s * fw, zf = d.zf * s * bl;
  const double hs = d.head * s * hdp;
  const double* t = d.tail;
  const std::string dname = d.name;
  Json bones = Json::object();
  bones.set("root", root_bone());
  bones.set("body", bone_p("root", V(0, hipy, 0)));
  bones.set("neck", bone_p("body", V(0, d.neck_y * s, d.neck_z * s)));
  bones.set("head", bone_p("neck", V(0, 0.0, 0.03 * s)));
  bones.set("tail", bone_p("body", V(0, d.tail_y * s, -bz * 0.95)));
  bones.set("tail2", bone_p("tail", V(0, t[0] * s * tl, t[1] * s * tl)));
  Json parts = Json::array();
  parts.push(ell("body", "body", V(0, by * 0.6, 0), V(bx, by, bz), "coat"));
  Json legs = Json::array();
  const struct { const char* n; int x; double z; bool front; } lg[4] = {
      {"lf", 1, zf, true}, {"rf", -1, zf, true}, {"lh", 1, -zf, false}, {"rh", -1, -zf, false}};
  for (const auto& l : lg) {
    const std::string n = l.n;
    const std::string up = n + "_up", lo = n + "_lo", ft = n + "_ft";
    bones.set(up, bone_p("body", V(l.x * wx, 0, l.z)));
    bones.set(lo, bone_p(up, V(0, -L1, 0)));
    bones.set(ft, bone_p(lo, V(0, -L2, 0)));
    parts.push(caps(up, up, V(0, 0.03 * s, 0), V(0, -L1, 0), d.r1 * s * fw, "coat"));
    parts.push(caps(lo, lo, V(0, 0, 0), V(0, -L2 + 0.005, 0), d.r2 * s * fw, "coat"));
    parts.push(box(ft, ft, V(0, -0.008 * s, 0.012 * s), V(d.r2 * s * 1.05, 0.03 * s, 0.04 * s), 0.012 * s, d.foot_mat));
    Json e = Json::object();
    e.set("name", n); e.set("upper", up); e.set("lower", lo); e.set("foot", ft); e.set("front", l.front);
    legs.push(e);
  }
  parts.push(ell("head", "head", V(0, 0, 0.04 * s), V(hs, hs * 0.95, hs * 1.05), "coat"));
  const double sa = d.snout[0] * s, sl = d.snout[1] * s * sn;
  {
    const double r2 = d.snout[3] * s;
    parts.push(cyl("snout", "head", V(0, -0.012 * s, sa), V(0, -0.012 * s, sa + sl), d.snout[2] * s,
                   dname == "pig" ? "snoutm" : "coat", "cylinder", &r2));
  }
  Json mats = Json::object();
  mats.set("coat", p.get("coat"));
  mats.set("eye", eye_mat());
  if (dname == "pig") mats.set("snoutm", "snout");
  if (std::string(d.foot_mat) == "hoof") mats.set("hoof", "pig_dark");
  const double ex = hs * 0.52, ey = hs * 0.2, ez = hs * 0.86;
  const double ers = 0.017 * s;
  parts.push(ell("eye_l", "head", V(ex, ey, ez * 0.9 + 0.04 * s), V(ers, ers * 1.3, ers * 0.9), "eye"));
  parts.push(ell("eye_r", "head", V(-ex, ey, ez * 0.9 + 0.04 * s), V(ers, ers * 1.3, ers * 0.9), "eye"));
  if (d.nose) parts.push(ell("nose", "head", V(0, 0.0, sa + sl + 0.008 * s), V(0.02 * s, 0.015 * s, 0.012 * s), "eye"));
  if (d.nostrils) {
    for (int sg : {1, -1})
      parts.push(ell("nostril" + std::to_string(sg), "head", V(sg * 0.024 * s, -0.012 * s, sa + sl + 0.004 * s),
                     V(0.012 * s, 0.016 * s, 0.01 * s), "eye"));
  }
  const std::string ear = pstr(p, "ears");
  const double el = d.ear[0] * s * es, er = d.ear[1] * s * es;
  const std::string ecol = pstr(p, "ear_color") == "coat" ? pstr(p, "coat") : pstr(p, "ear_color");
  for (int sg : {1, -1}) {
    const std::string en = "ear" + std::to_string(sg);
    if (ear == "pointed") {
      parts.push(cyl(en, "head", V(sg * 0.5 * hs, 0.75 * hs, 0.0), V(sg * (0.5 * hs + 0.2 * el), 0.75 * hs + el, -0.01 * s), er,
                     "coat", "cone"));
    } else if (ear == "floppy" && dname == "pig") {
      parts.push(cyl(en, "head", V(sg * 0.5 * hs, 0.8 * hs, 0.0), V(sg * (0.5 * hs + 0.9 * el), 0.8 * hs - 0.45 * el, 0.7 * el),
                     er * 1.1, "ear", "cone"));
    } else if (ear == "floppy") {
      Json rot = V(0, 0, sg * 18);
      parts.push(ell(en, "head", V(sg * hs * 0.9, hs * 0.35, 0.0), V(0.026 * s * es, 0.065 * s * es, 0.045 * s * es), "ear", &rot));
    } else {
      Json rot = V(25, 0, sg * -25);
      parts.push(ell(en, "head", V(sg * hs * 0.68, hs * 0.78, 0.0), V(0.05 * s * es, 0.014 * s * es, 0.05 * s * es), "ear", &rot));
    }
  }
  if (ear != "pointed") mats.set("ear", ecol);
  parts.push(caps("tail", "tail", V(0, 0, 0), V(0, t[0] * s * tl, t[1] * s * tl), t[4] * s, "coat"));
  parts.push(caps("tail2", "tail2", V(0, 0, 0), V(0, t[2] * s * tl, t[3] * s * tl), t[4] * s * 0.85, "coat"));
  Json out = Json::object();
  out.set("name", d.name);
  out.set("fit", d.fit * s * (0.65 + 0.35 * bl));
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", bx * 1.05); sh.set("rz", bz * 1.15);
  out.set("shadow", sh);
  Json an = Json::object();
  an.set("type", "quadruped"); an.set("body", "body"); an.set("head", "head"); an.set("neck", "neck");
  an.set("tail", "tail"); an.set("tail2", "tail2"); an.set("legs", legs); an.set("build", fat);
  out.set("animator", an);
  return out;
}

void extra_quad(PCG32& rng, Json& p) {
  p.set("body_len", r3(rng.uniform(0.9, 1.15)));
  p.set("leg_len", r3(rng.uniform(0.85, 1.2)));
  p.set("head", r3(rng.uniform(0.9, 1.15)));
  p.set("snout_len", r3(rng.uniform(0.8, 1.3)));
  p.set("ear_size", r3(rng.uniform(0.8, 1.3)));
  p.set("tail_len", r3(rng.uniform(0.7, 1.4)));
}
Json pig_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("size", r3(rng.uniform(0.85, 1.1)));
  p.set("fat", r3(rng.uniform(0.85, 1.3)));
  p.set("coat", rng.choice(family("pig")));
  p.set("ears", rng.choice(Strs{"small", "floppy", "floppy"}));
  extra_quad(rng, p);
  return p;
}
Json dog_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("size", r3(rng.uniform(0.8, 1.15)));
  p.set("fat", r3(rng.uniform(0.85, 1.25)));
  p.set("coat", rng.choice(family("fur")));
  p.set("ears", rng.choice(Strs{"floppy", "pointed"}));
  p.set("ear_color", rng.choice(Strs{"fur_black", "fur_brown", "fur_grey"}));
  extra_quad(rng, p);
  return p;
}
Json cat_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("size", r3(rng.uniform(0.85, 1.1)));
  p.set("fat", r3(rng.uniform(0.85, 1.2)));
  p.set("coat", rng.choice(family("fur")));
  p.set("ears", "pointed");
  extra_quad(rng, p);
  return p;
}

// ================================================================ ganado (modelo en metros, escala real)
// Vaca de 1,40 m a la cruz y ~2,4 m del morro al nacimiento de la cola; el buey/toro escala ~1,11.
Json cow_build(const Json& p) {
  const std::string kind = pstr(p, "kind"), breed = pstr(p, "breed");
  const bool ox = kind == "ox", bull = kind == "bull", cow = kind == "cow";
  const double k = (cow ? 1.0 : (ox ? 1.10 : 1.08)) * pnum(p, "size");
  const double fat = pnum(p, "fat"), fw = std::sqrt(fat);
  const double nk = cow ? 1.0 : (bull ? 1.45 : 1.25);   // grosor del cuello
  std::string horns = pstr(p, "horns");
  if (horns == "auto") horns = breed == "angus" ? "none" : (ox ? "long" : "short");

  auto W = [&](double x, double y, double z) { return V(x * k, y * k, z * k); };
  const double hk = 1.16;   // la cabeza es grande: ~0,5 m del testuz al morro
  auto H = [&](const std::string& b) { return b == "head" || b == "jaw" || b.compare(0, 3, "ear") == 0 ? hk * k : k; };
  auto P = [&](const std::string& b, double x, double y, double z) { const double f = H(b); return V(x * f, y * f, z * f); };
  Json bones = Json::object(), parts = Json::array();
  bones.set("root", root_bone());
  const double L1 = 0.42, L2 = 0.40, ah = 0.08;
  bones.set("body", bone_p("root", W(0, ah + L1 + L2, 0)));
  bones.set("neck", bone_p("body", W(0, 0.12, 0.56)));
  bones.set("head", bone_p("neck", W(0, 0.27, 0.56)));
  bones.set("jaw", bone_p("head", P("head", 0, -0.10, 0.10)));
  bones.set("ear_l", bone_p("head", P("head", 0.13, 0.015, 0.035)));
  bones.set("ear_r", bone_p("head", P("head", -0.13, 0.015, 0.035)));
  bones.set("tail", bone_p("body", W(0, 0.38, -0.86)));
  bones.set("tail2", bone_p("tail", W(0, -0.44, -0.09)));

  auto E = [&](const char* n, const char* b, double x, double y, double z, double sx, double sy, double sz, const char* m) {
    parts.push(ell(n, b, P(b, x, y, z), P(b, sx, sy, sz), m));
  };
  auto B = [&](const char* n, const char* b, double x, double y, double z, double sx, double sy, double sz, double rnd,
               const char* m) { parts.push(box(n, b, P(b, x, y, z), P(b, sx, sy, sz), rnd * H(b), m)); };
  auto T = [&](const std::string& n, const std::string& b, double ax, double ay, double az, double bx, double by, double bz,
               double r0, double r1, const char* m) {
    const double rr = r1 * H(b);
    parts.push(cyl(n, b, P(b, ax, ay, az), P(b, bx, by, bz), r0 * H(b), m, "taper", &rr));
  };

  // tronco: barril profundo, línea del lomo recta, cruz, caderas marcadas
  E("barrel", "body", 0, 0.075, -0.08, 0.33 * fw, 0.37 * fw, 0.68, "coat");
  E("chest", "body", 0, 0.07, 0.45, 0.27 * fw, 0.39, 0.38, "coat");
  B("rump", "body", 0, 0.25, -0.60, 0.235 * fw, 0.22, 0.27, 0.09, "coat");
  B("topline", "body", 0, 0.37, -0.12, 0.13, 0.10, 0.60, 0.07, "coat");
  E("withers", "body", 0, 0.37, 0.43, 0.15 * nk, cow ? 0.13 : (bull ? 0.21 : 0.17), 0.24, "coat");
  for (int sg : {1, -1}) {
    const std::string s = sg > 0 ? "l" : "r";
    E(("hip_" + s).c_str(), "body", sg * 0.21 * fw, 0.36, -0.52, 0.095, 0.10, 0.14, "coat");
    E(("pin_" + s).c_str(), "body", sg * 0.11, 0.35, -0.82, 0.075, 0.08, 0.09, "coat");
    E(("shoulder_" + s).c_str(), "body", sg * 0.17 * fw, 0.07, 0.52, 0.13, 0.30, 0.20, "coat");
  }
  E("brisket", "body", 0, -0.19, 0.66, 0.13, 0.20, 0.20, breed == "hereford" ? "marking" : "coat");
  if (breed == "hereford") E("belly", "body", 0, -0.27, 0.05, 0.22, 0.09, 0.55, "marking");
  if (cow) {   // ubre entre las patas traseras, con cuatro pezones
    E("udder", "body", 0, -0.31, -0.36, 0.21, 0.17, 0.25, "udder");
    for (int i = 0; i < 4; i++) {
      const double x = i % 2 ? 0.10 : -0.10, z = i / 2 ? -0.25 : -0.47;
      T("teat" + std::to_string(i), "body", x, -0.40, z, x * 1.1, -0.50, z, 0.035, 0.026, "udder");
    }
  } else {
    E("sheath", "body", 0, -0.33, 0.08, 0.05, 0.06, 0.11, "coat");
  }

  // patas finas con rodilla/corvejón y pezuñas
  Json legs = Json::array();
  const struct { const char* n; int x; bool front; } lg[4] = {{"lf", 1, true}, {"rf", -1, true}, {"lh", 1, false}, {"rh", -1, false}};
  for (const auto& l : lg) {
    const std::string n = l.n, up = n + "_up", lo = n + "_lo", ft = n + "_ft";
    bones.set(up, bone_p("body", W(l.x * (l.front ? 0.19 : 0.20) * fw, 0, l.front ? 0.54 : -0.60)));
    bones.set(lo, bone_p(up, W(0, -L1, 0)));
    bones.set(ft, bone_p(lo, W(0, -L2, 0)));
    const char* lm = breed == "hereford" ? "marking" : "leg";
    if (l.front) {
      T(up, up, 0, 0.10, 0, 0, -L1, 0.0, 0.125, 0.062, "coat");
    } else {
      E((n + "_thigh").c_str(), up.c_str(), 0, -0.02, 0.02, 0.11, 0.27, 0.19, "coat");
      T(up, up, 0, -0.05, -0.04, 0, -L1, 0.0, 0.11, 0.062, "coat");
      E((n + "_hock").c_str(), lo.c_str(), 0, 0.0, -0.035, 0.055, 0.08, 0.065, "coat");
    }
    E((n + "_knee").c_str(), lo.c_str(), 0, 0.0, l.front ? 0.012 : 0.0, 0.066, 0.075, 0.07, "coat");
    T(lo, lo, 0, 0, 0, 0, -L2 + 0.04, 0, 0.055, 0.046, lm);
    E((n + "_fetlock").c_str(), ft.c_str(), 0, 0.02, 0.0, 0.058, 0.055, 0.062, lm);
    B(ft.c_str(), ft.c_str(), 0, -0.035, 0.03, 0.068, 0.045, 0.085, 0.02, "hoof");
    Json e = Json::object();
    e.set("name", n); e.set("upper", up); e.set("lower", lo); e.set("foot", ft); e.set("front", l.front);
    legs.push(e);
  }

  // cuello y papada
  T("neck", "neck", 0, -0.02, -0.08, 0, 0.23, 0.50, 0.23 * nk * fw, 0.135 * nk, "neckm");
  T("neck_top", "neck", 0, 0.16, -0.08, 0, 0.32, 0.46, 0.13 * nk, 0.10 * nk, "neckm");
  E("dewlap", "neck", 0, -0.17, 0.17, 0.055, cow ? 0.16 : 0.22, 0.26, breed == "hereford" ? "marking" : "neckm");

  // cabeza larga y cajuda, morro ancho
  E("poll", "head", 0, 0.0, 0.06, 0.16, 0.12, 0.13, "face");
  T("skull", "head", 0, -0.015, 0.09, 0, -0.17, 0.31, 0.135, 0.092, "face");
  for (int sg : {1, -1}) E(sg > 0 ? "jowl_l" : "jowl_r", "head", sg * 0.07, -0.09, 0.11, 0.07, 0.10, 0.11, "face");
  B("muzzle", "head", 0, -0.205, 0.355, 0.128, 0.086, 0.082, 0.055, "muzzle");
  B("chin", "jaw", 0, -0.145, 0.22, 0.075, 0.033, 0.085, 0.03, "muzzle");
  T("jawbone", "jaw", 0, -0.03, 0.02, 0, -0.14, 0.19, 0.075, 0.055, "face");
  if (breed == "holstein" || breed == "jersey")
    E("blaze", "head", 0, -0.005, 0.19, 0.050, 0.11, 0.10, breed == "holstein" ? "marking" : "face");
  for (int sg : {1, -1}) {
    const std::string s = sg > 0 ? "l" : "r";
    E(("eye_" + s).c_str(), "head", sg * 0.137, -0.02, 0.15, 0.028, 0.034, 0.030, "eye");
    E(("nostril_" + s).c_str(), "head", sg * 0.062, -0.185, 0.432, 0.028, 0.026, 0.018, "eye");
    const std::string eb = "ear_" + s;
    Json rot = V(0, sg * -12, sg * -14);
    parts.push(ell(eb, eb, P(eb, sg * 0.14, -0.01, 0.0), P(eb, 0.145, 0.058, 0.078), "ear", &rot));
    parts.push(ell(eb + "_in", eb, P(eb, sg * 0.16, -0.012, 0.05), P(eb, 0.095, 0.032, 0.040), "muzzle", &rot));
    if (horns == "short") {
      T("horn_" + s, "head", sg * 0.09, 0.08, 0.03, sg * 0.21, 0.14, 0.04, 0.040, 0.030, "horn");
      T("horn2_" + s, "head", sg * 0.20, 0.13, 0.04, sg * 0.23, 0.25, 0.09, 0.030, 0.015, "horn");
    } else if (horns == "long") {
      T("horn_" + s, "head", sg * 0.09, 0.08, 0.02, sg * 0.34, 0.12, 0.02, 0.050, 0.036, "horn");
      T("horn2_" + s, "head", sg * 0.34, 0.12, 0.02, sg * 0.43, 0.30, 0.10, 0.036, 0.014, "horn");
    }
  }
  if (cow || horns == "none") E("forelock", "head", 0, 0.095, 0.05, 0.08, 0.04, 0.07, "face");

  // cola larga con borla
  T("tail", "tail", 0, 0, 0, 0, -0.44, -0.09, 0.050, 0.034, "coat");
  T("tail2", "tail2", 0, 0, 0, 0, -0.34, -0.01, 0.034, 0.024, "coat");
  E("tuft", "tail2", 0, -0.43, -0.01, 0.065, 0.14, 0.065, "tuft");

  if (p.get("yoke").as_bool()) {   // yugo sobre el cuello, colleras, varales y balancín (capa de equipo)
    T("yoke_bar", "neck", -0.42, 0.32, 0.14, 0.42, 0.32, 0.14, 0.065, 0.065, "yoke");
    for (int sg : {1, -1}) {
      const std::string s = sg > 0 ? "l" : "r";
      T("bow_" + s, "neck", sg * 0.27 * nk, 0.32, 0.14, sg * 0.23 * nk, -0.20, 0.20, 0.030, 0.030, "strap");
      T("shaft_" + s, "body", sg * 0.39, 0.12, 0.66, sg * 0.39, -0.10, -1.30, 0.035, 0.035, "yoke");
    }
    T("bow_under", "neck", -0.23 * nk, -0.20, 0.20, 0.23 * nk, -0.20, 0.20, 0.030, 0.030, "strap");
    T("swingle", "body", -0.48, -0.10, -1.30, 0.48, -0.10, -1.30, 0.048, 0.048, "yoke");
    B("girth", "body", 0, 0.06, 0.18, 0.345 * fw, 0.40 * fw, 0.035, 0.30, "strap");
  }

  Json mats = Json::object();
  auto patched = [&](const char* ramp, const char* other, double cut, double scale) {
    Json m = Json::object(), pt = Json::object();
    m.set("ramp", ramp);
    pt.set("mat", other); pt.set("cut", cut); pt.set("scale", scale * k); pt.set("seed", p.get("pattern"));
    m.set("patch", pt);
    return Json(m);
  };
  std::string coat, face, neckm, leg, marking = "cow_white", muzzle = "cow_muzzle", tuft, ear;
  if (breed == "holstein") { coat = "cow_white"; face = "cow_black"; neckm = "cow_black"; leg = "cow_white"; tuft = "cow_white"; ear = "cow_black"; }
  else if (breed == "jersey") { coat = "cow_tan"; face = "cow_brown"; neckm = "cow_tan"; leg = "cow_brown"; marking = "cow_tan"; tuft = "cow_black"; ear = "cow_brown"; }
  else if (breed == "hereford") { coat = "cow_red"; face = "cow_white"; neckm = "cow_red"; leg = "cow_white"; tuft = "cow_white"; ear = "cow_red"; }
  else if (breed == "angus") { coat = "cow_black"; face = "cow_black"; neckm = "cow_black"; leg = "cow_black"; marking = "cow_black"; muzzle = "fur_grey"; tuft = "cow_black"; ear = "cow_black"; }
  else { coat = "cow_brown"; face = "cow_brown"; neckm = "cow_brown"; leg = "cow_brown"; marking = "cow_tan"; muzzle = "cow_muzzle"; tuft = "cow_black"; ear = "cow_brown"; }
  if (breed == "holstein") {
    mats.set("coat", patched("cow_white", "patch", 0.500, 0.40));
    mats.set("patch", "cow_black");
  } else {
    mats.set("coat", coat);
  }
  mats.set("face", face); mats.set("neckm", neckm); mats.set("leg", leg); mats.set("marking", marking);
  mats.set("muzzle", muzzle); mats.set("tuft", tuft); mats.set("ear", ear);
  mats.set("udder", "pig_pale"); mats.set("horn", "horn"); mats.set("hoof", "hoof_dark");
  mats.set("eye", eye_mat());
  mats.set("yoke", "wood_light"); mats.set("strap", "leather");

  Json out = Json::object();
  out.set("name", "cow");
  out.set("fit", 2.9 * k);
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", 0.40 * k); sh.set("rz", 1.0 * k);
  out.set("shadow", sh);
  Json an = Json::object();
  an.set("type", "cattle"); an.set("body", "body"); an.set("head", "head"); an.set("neck", "neck");
  an.set("tail", "tail"); an.set("tail2", "tail2"); an.set("jaw", "jaw"); an.set("ear_l", "ear_l"); an.set("ear_r", "ear_r");
  an.set("legs", legs); an.set("build", fat);
  Json gaits = Json::object(), walk = Json::object();
  walk.set("beta", 0.68); walk.set("stride_k", 1.0); walk.set("lift_k", 0.11); walk.set("yref_k", 0.95);
  walk.set("amp_k", 0.02); walk.set("amp_max_k", 0.04);
  gaits.set("walk", walk);
  an.set("gaits", gaits);
  out.set("animator", an);
  return out;
}

Json cow_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("kind", "cow");
  p.set("breed", rng.choice(Strs{"holstein", "holstein", "jersey", "hereford", "angus", "brown"}));
  p.set("size", r3(rng.uniform(0.96, 1.04)));
  p.set("fat", r3(rng.uniform(0.92, 1.1)));
  p.set("horns", "auto");
  p.set("pattern", (int64_t)(rng.next_u32() % 1000u));
  p.set("yoke", false);
  return p;
}

// ================================================================ árbol
Json tree_sample(PCG32& rng) {
  const Strs leaf = family("leaf");
  const std::string lf = rng.choice(leaf);
  Json p = Json::object();
  p.set("height", r3(rng.uniform(0.8, 1.2)));
  p.set("trunk", rng.choice(Strs{"bark", "wood"}));
  p.set("leaves", lf);
  Strs others;
  for (const auto& x : leaf) if (x != lf) others.push_back(x);
  p.set("leaves2", rng.choice(others));
  p.set("blobs", rng.choice(std::vector<int>{3, 4, 5}));
  p.set("canopy", r3(rng.uniform(0.85, 1.2)));
  p.set("wind", r3(rng.uniform(0.8, 1.3)));
  p.set("trunk_width", r3(rng.uniform(0.8, 1.3)));
  p.set("lean", r3(rng.uniform(-0.4, 0.4)));
  p.set("canopy_shape", rng.choice(Strs{"round", "round", "oval", "wide", "cone"}));
  return p;
}
Json sway(double amp, double lag) {
  Json s = Json::object();
  s.set("amp", amp); s.set("lag", lag);
  return s;
}
Json tree_build(const Json& p) {
  const double h = pnum(p, "height"), cs = pnum(p, "canopy"), wd = pnum(p, "wind"), tw = pnum(p, "trunk_width"),
               lean = pnum(p, "lean");
  const std::string shape = pstr(p, "canopy_shape");
  const double sx = shape == "oval" ? 0.8 : (shape == "wide" ? 1.25 : 1.0);
  const double sy = shape == "oval" ? 1.3 : (shape == "wide" ? 0.78 : 1.0);
  const double w = cs * sx;
  const double hv = h * (0.7 + 0.3 * cs) * sy;
  Json bones = Json::object();
  bones.set("root", root_bone());
  auto add = [&](const char* name, const char* parent, Json pos, const Json* rot, double amp, double lag) {
    Json b = Json::object();
    b.set("parent", parent);
    b.set("pos", pos);
    if (rot) b.set("rot", *rot);
    b.set("sway", sway(amp, lag));
    bones.set(name, b);
  };
  Json r1 = V(0, 0, -4.0 * lean), r2 = V(0, 0, -8.0 * lean);
  add("trunk", "root", V(0, 0, 0), &r1, 0.8 * wd, 0.0);
  add("trunk2", "trunk", V(0, 0.45 * h, 0), &r2, 1.8 * wd, 0.05);
  add("top", "trunk2", V(0, 0.4 * h, 0), nullptr, 3.0 * wd, 0.11);
  add("br_l", "trunk2", V(0.05, 0.12 * h, 0), nullptr, 3.5 * wd, 0.15);
  add("br_r", "trunk2", V(-0.05, 0.2 * h, 0), nullptr, 3.5 * wd, 0.19);
  Json parts = Json::array();
  {
    const double a = 0.075 * tw, b2 = 0.05 * tw;
    parts.push(cyl("trunk", "trunk", V(0, 0, 0), V(0, 0.47 * h, 0), 0.1 * tw, "trunk", "frustum", &a));
    parts.push(cyl("trunk2", "trunk2", V(0, 0, 0), V(0, 0.42 * h, 0), 0.075 * tw, "trunk", "frustum", &b2));
  }
  parts.push(cyl("flare", "trunk", V(0, 0, 0), V(0, 0.12, 0), 0.15 * tw, "trunk", "cone"));
  parts.push(caps("br_l", "br_l", V(0, 0, 0), V(0.16, 0.16, 0.0), 0.03 * tw, "trunk"));
  parts.push(caps("br_r", "br_r", V(0, 0, 0), V(-0.15, 0.14, 0.02), 0.03 * tw, "trunk"));
  if (shape == "cone") {
    parts.push(cyl("cone_a", "top", V(0, -0.12 * h, 0), V(0, 0.26 * h, 0), 0.36 * cs, "leaf2", "cone"));
    parts.push(cyl("cone_b", "top", V(0, 0.06 * h, 0), V(0, 0.46 * h, 0), 0.28 * cs, "leaf", "cone"));
    parts.push(cyl("cone_c", "top", V(0, 0.24 * h, 0), V(0, 0.66 * h, 0), 0.19 * cs, "leaf2", "cone"));
  } else {
    parts.push(ell("canopy", "top", V(0, 0.2 * h, 0), V(0.36 * w, 0.3 * hv, 0.34 * w), "leaf"));
    parts.push(ell("canopy_l", "br_l", V(0.2 * w, 0.2, 0.02), V(0.24 * w, 0.2 * (0.7 + 0.3 * sy), 0.22 * w), "leaf2"));
    parts.push(ell("canopy_r", "br_r", V(-0.2 * w, 0.18, 0.03), V(0.23 * w, 0.19 * (0.7 + 0.3 * sy), 0.21 * w), "leaf2"));
    const double blobs = pnum(p, "blobs");
    if (blobs >= 4) parts.push(ell("canopy_t", "top", V(0.04, 0.42 * h * sy, 0.0), V(0.24 * w, 0.18 * hv, 0.22 * w), "leaf"));
    if (blobs >= 5) parts.push(ell("canopy_f", "top", V(0, 0.12 * h, 0.2 * w), V(0.2 * w, 0.17 * hv, 0.14 * w), "leaf2"));
  }
  Json mats = Json::object();
  mats.set("trunk", p.get("trunk")); mats.set("leaf", p.get("leaves")); mats.set("leaf2", p.get("leaves2"));
  Json out = Json::object();
  out.set("name", "tree"); out.set("fit", 1.55 * h + 0.2 + 0.25 * (std::max(cs, 1.0) - 1.0));
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", 0.34 * w); sh.set("rz", 0.3 * w);
  out.set("shadow", sh);
  Json an = Json::object();
  an.set("type", "sway"); an.set("fps", 6);
  out.set("animator", an);
  return out;
}

// ================================================================ silla
Json chair_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("wood", rng.choice(Strs{"wood", "wood_light", "bark"}));
  p.set("cushion", rng.choice(family("cloth")));
  p.set("width", r3(rng.uniform(0.85, 1.2)));
  p.set("back", r3(rng.uniform(0.8, 1.3)));
  return p;
}
Json chair_build(const Json& p) {
  const double w = 0.15 * pnum(p, "width"), bk = pnum(p, "back");
  Json parts = Json::array();
  parts.push(box("seat", "root", V(0, 0.21, 0), V(w, 0.022, 0.15), 0.008, "wood"));
  parts.push(box("cushion", "root", V(0, 0.25, 0.005), V(w - 0.02, 0.022, 0.13), 0.015, "cushion"));
  parts.push(box("back", "root", V(0, 0.21 + 0.02 + 0.17 * bk, -0.14), V(w, 0.17 * bk, 0.018), 0.006, "wood"));
  const double lp[4][2] = {{w - 0.02, 0.12}, {-w + 0.02, 0.12}, {w - 0.02, -0.12}, {-w + 0.02, -0.12}};
  for (int i = 0; i < 4; i++)
    parts.push(box("leg" + std::to_string(i), "root", V(lp[i][0], 0.095, lp[i][1]), V(0.018, 0.095, 0.018), 0.0, "wood"));
  Json bones = Json::object();
  bones.set("root", root_bone());
  Json mats = Json::object();
  mats.set("wood", p.get("wood")); mats.set("cushion", p.get("cushion"));
  Json out = Json::object();
  out.set("name", "chair"); out.set("fit", 0.62);
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", 0.17 * pnum(p, "width")); sh.set("rz", 0.17);
  out.set("shadow", sh);
  Json an = Json::object();
  an.set("type", "static");
  out.set("animator", an);
  return out;
}

// ================================================================ objetos
const Strs kItemKinds = {"sword", "axe", "potion", "chest", "coin", "shield", "bow"};
double item_roll(const std::string& k) {
  if (k == "sword") return 45.0;
  if (k == "axe") return 40.0;
  if (k == "bow") return 40.0;
  return 0.0;
}

void item_sword(Json& parts, double s, double ln, double wd, int st) {
  const double bl = 0.26 * ln;
  const double gw = (0.07 + 0.02 * (st == 1 ? 1 : 0)) * wd * (st == 2 ? 1.2 : 1.0);
  const double bw = 0.028 * wd * (st == 2 ? 1.3 : 1.0);
  parts.push(ell("pommel", "root", V(0, 0.022 * s, 0), V(0.022 * s, 0.022 * s, 0.022 * s), "trim"));
  parts.push(cyl("grip", "root", V(0, 0.03 * s, 0), V(0, 0.115 * s, 0), 0.015 * s, "accent"));
  parts.push(box("guard", "root", V(0, 0.125 * s, 0), V(gw * s, 0.013 * s, 0.02 * s), 0.006 * s, "trim"));
  parts.push(box("blade", "root", V(0, (0.138 + 0.5 * bl) * s, 0), V(bw * s, 0.5 * bl * s, 0.009 * s), 0.002 * s, "metal"));
  const double sc[2] = {1.0, 0.32};
  parts.push(cyl("tip", "root", V(0, (0.138 + bl) * s, 0), V(0, (0.138 + bl + 0.06 * wd) * s, 0), bw * s, "metal", "cone", nullptr, sc));
  if (st == 1) parts.push(ell("gem", "root", V(0, 0.125 * s, 0.02 * s), V(0.014 * s, 0.014 * s, 0.01 * s), "accent"));
  if (st == 2)
    parts.push(box("fuller", "root", V(0, (0.138 + 0.45 * bl) * s, 0.008 * s), V(0.007 * s, 0.4 * bl * s, 0.003 * s), 0.001 * s, "trim"));
}

void item_axe(Json& parts, double s, double ln, double wd, int st) {
  const double hl = 0.3 * ln;
  parts.push(cyl("handle", "root", V(0, 0.0, 0), V(0, hl * s, 0), 0.016 * s, "wood"));
  parts.push(ell("knob", "root", V(0, 0.004 * s, 0), V(0.02 * s, 0.014 * s, 0.02 * s), "wood"));
  parts.push(box("socket", "root", V(0, (hl - 0.045) * s, 0), V(0.026 * s, 0.05 * s, 0.026 * s), 0.008 * s, "trim"));
  parts.push(box("head", "root", V(0.06 * wd * s, (hl - 0.045) * s, 0), V(0.055 * wd * s, 0.065 * s, 0.012 * s), 0.004 * s, "metal"));
  parts.push(ell("edge", "root", V(0.115 * wd * s, (hl - 0.045) * s, 0), V(0.03 * wd * s, 0.085 * s, 0.012 * s), "metal"));
  if (st == 1) {
    parts.push(box("head2", "root", V(-0.06 * wd * s, (hl - 0.045) * s, 0), V(0.055 * wd * s, 0.065 * s, 0.012 * s), 0.004 * s, "metal"));
    parts.push(ell("edge2", "root", V(-0.115 * wd * s, (hl - 0.045) * s, 0), V(0.03 * wd * s, 0.085 * s, 0.012 * s), "metal"));
  }
  if (st == 2) parts.push(cyl("spike", "root", V(0, hl * s, 0), V(0, (hl + 0.06) * s, 0), 0.014 * s, "metal", "cone"));
}

void item_potion(Json& parts, double s, double ln, double wd, int st) {
  double top;
  if (st == 0) {
    parts.push(ell("bottle", "root", V(0, 0.07 * s * ln, 0), V(0.07 * wd * s, 0.07 * ln * s, 0.07 * wd * s), "accent"));
    top = 0.14 * ln;
  } else if (st == 1) {
    parts.push(ell("bottle", "root", V(0, 0.085 * s * ln, 0), V(0.05 * wd * s, 0.085 * ln * s, 0.05 * wd * s), "accent"));
    top = 0.17 * ln;
  } else {
    parts.push(box("bottle", "root", V(0, 0.065 * s * ln, 0), V(0.06 * wd * s, 0.065 * ln * s, 0.045 * wd * s), 0.02 * s, "accent"));
    top = 0.13 * ln;
  }
  parts.push(cyl("neck", "root", V(0, (top - 0.015) * s, 0), V(0, (top + 0.04) * s, 0), 0.022 * s, "glass"));
  parts.push(cyl("cork", "root", V(0, (top + 0.04) * s, 0), V(0, (top + 0.065) * s, 0), 0.02 * s, "wood"));
  parts.push(ell("shine", "root", V(-0.03 * wd * s, (top - 0.06) * s, 0.04 * wd * s), V(0.012 * s, 0.025 * s, 0.01 * s), "glass"));
}

void item_chest(Json& parts, double s, double ln, double wd, int st) {
  const double w = 0.13 * ln * s, d_ = 0.09 * wd * s;
  parts.push(box("base", "root", V(0, 0.055 * s, 0), V(w, 0.055 * s, d_), 0.008 * s, "wood"));
  parts.push(cyl("lid", "root", V(-w, 0.11 * s, 0), V(w, 0.11 * s, 0), d_ * 0.92, "wood"));
  parts.push(box("band_l", "root", V(-0.65 * w, 0.055 * s, 0), V(0.014 * s, 0.058 * s, d_ + 0.004 * s), 0.003 * s, "trim"));
  parts.push(box("band_r", "root", V(0.65 * w, 0.055 * s, 0), V(0.014 * s, 0.058 * s, d_ + 0.004 * s), 0.003 * s, "trim"));
  parts.push(box("lock", "root", V(0, 0.1 * s, d_ + 0.004 * s), V(0.02 * s, 0.025 * s, 0.01 * s), 0.003 * s, "metal"));
  if (st >= 1) parts.push(cyl("hoop", "root", V(-0.02 * s, 0.11 * s, 0), V(0.02 * s, 0.11 * s, 0), d_ * 0.96, "trim"));
  if (st == 2) {
    parts.push(box("corner_a", "root", V(w, 0.01 * s, d_), V(0.012 * s, 0.012 * s, 0.012 * s), 0.003 * s, "trim"));
    parts.push(box("corner_b", "root", V(-w, 0.01 * s, d_), V(0.012 * s, 0.012 * s, 0.012 * s), 0.003 * s, "trim"));
  }
}

void item_coin(Json& parts, double s, double ln, double, int st) {
  const double r = 0.075 * s * ln;
  parts.push(disc("rim", "root", V(0, r, 0), r, 0.009 * s, "trim"));
  parts.push(disc("face", "root", V(0, r, 0.003 * s), r * 0.78, 0.009 * s, "trim"));
  if (st == 0) {
    parts.push(disc("emblem", "root", V(0, r, 0.008 * s), r * 0.35, 0.007 * s, "trim"));
  } else if (st == 1) {
    parts.push(box("emblem", "root", V(0, r, 0.011 * s), V(r * 0.12, r * 0.45, 0.005 * s), 0.002 * s, "trim"));
    parts.push(box("emblem2", "root", V(0, r, 0.011 * s), V(r * 0.45, r * 0.12, 0.005 * s), 0.002 * s, "trim"));
  } else {
    parts.push(ell("emblem", "root", V(0, r, 0.011 * s), V(r * 0.3, r * 0.4, 0.006 * s), "trim"));
  }
}

void item_shield(Json& parts, double s, double ln, double wd, int st) {
  if (st == 0) {
    const double r = 0.13 * s * ln;
    parts.push(disc("rim", "root", V(0, r, 0), r, 0.012 * s, "metal"));
    parts.push(disc("face", "root", V(0, r, 0.004 * s), r * 0.85, 0.012 * s, "wood"));
    parts.push(disc("stripe", "root", V(0, r, 0.01 * s), r * 0.55, 0.01 * s, "accent"));
    parts.push(ell("boss", "root", V(0, r, 0.02 * s), V(0.035 * s, 0.035 * s, 0.025 * s), "metal"));
    return;
  }
  const double hw = 0.1 * wd * s, hh = 0.075 * ln * s;
  parts.push(box("top", "root", V(0, 0.17 * s * ln, 0), V(hw, hh, 0.012 * s), 0.006 * s, "wood"));
  const double sc[2] = {1.0, 0.12 / wd};
  parts.push(cyl("point", "root", V(0, 0.1 * s * ln, 0), V(0, 0.0, 0), hw, "wood", "cone", nullptr, sc));
  parts.push(box("band", "root", V(0, 0.17 * s * ln, 0.012 * s), V(0.025 * wd * s, hh, 0.006 * s), 0.002 * s, "accent"));
  parts.push(ell("boss", "root", V(0, 0.17 * s * ln, 0.018 * s), V(0.03 * s, 0.03 * s, 0.02 * s), "metal"));
  if (st == 2) parts.push(box("bar", "root", V(0, 0.2 * s * ln, 0.013 * s), V(hw * 0.9, 0.015 * s, 0.005 * s), 0.002 * s, "trim"));
}

void item_bow(Json& parts, double s, double ln, double wd, int st) {
  const double L = 0.11 * ln * s;
  const double cx = 0.045 * wd * s;
  double px[5] = {0.0, cx * 0.8, cx, cx * 0.8, 0.0};
  double py[5] = {0.0, L * 0.5, L, L * 1.5, L * 2.0};
  for (int i = 0; i < 5; i++) py[i] = py[i] + 0.02 * s;
  for (int i = 0; i < 4; i++)
    parts.push(caps("limb" + std::to_string(i), "root", V(px[i], py[i], 0), V(px[i + 1], py[i + 1], 0), 0.012 * s, "wood"));
  parts.push(caps("string", "root", V(px[0], py[0], 0), V(px[4], py[4], 0), 0.004 * s, "string"));
  parts.push(cyl("grip", "root", V(cx * 0.95, L * 0.8 + 0.02 * s, 0), V(cx * 0.95, L * 1.2 + 0.02 * s, 0), 0.016 * s, "accent"));
  if (st >= 1) {
    parts.push(ell("tip_a", "root", V(px[0], py[0], 0), V(0.014 * s, 0.014 * s, 0.014 * s), "trim"));
    parts.push(ell("tip_b", "root", V(px[4], py[4], 0), V(0.014 * s, 0.014 * s, 0.014 * s), "trim"));
  }
}

Json item_sample(PCG32& rng) {
  const std::string kind = rng.choice(kItemKinds);
  Json p = Json::object();
  p.set("kind", kind);
  p.set("size", r3(rng.uniform(0.9, 1.15)));
  p.set("length", r3(rng.uniform(0.85, 1.25)));
  p.set("width", r3(rng.uniform(0.85, 1.25)));
  p.set("style", rng.choice(std::vector<int>{0, 1, 2}));
  p.set("metal", rng.choice(Strs{"metal", "iron"}));
  p.set("trim", rng.choice(Strs{"gold", "bronze", "metal", "iron"}));
  p.set("wood", rng.choice(Strs{"wood", "wood_light", "bark"}));
  p.set("accent", rng.choice(family("cloth")));
  return p;
}

Json item_build(const Json& p) {
  const std::string kind = pstr(p, "kind");
  const double s = pnum(p, "size"), ln = pnum(p, "length"), wd = pnum(p, "width");
  const int st = (int)p.get("style").as_int();
  Json parts = Json::array();
  if (kind == "sword") item_sword(parts, s, ln, wd, st);
  else if (kind == "axe") item_axe(parts, s, ln, wd, st);
  else if (kind == "potion") item_potion(parts, s, ln, wd, st);
  else if (kind == "chest") item_chest(parts, s, ln, wd, st);
  else if (kind == "coin") item_coin(parts, s, ln, wd, st);
  else if (kind == "shield") item_shield(parts, s, ln, wd, st);
  else item_bow(parts, s, ln, wd, st);
  std::vector<std::pair<std::string, Json>> all = {{"metal", p.get("metal")}, {"trim", p.get("trim")},
                                                   {"wood", p.get("wood")}, {"accent", p.get("accent")},
                                                   {"glass", Json("glass")}};
  if (kind == "bow") all.push_back({"string", Json("white")});
  Json mats = Json::object();
  for (const auto& kv : all) {
    bool used = false;
    for (const Json& pt : parts.items()) used |= pt.get("material").str() == kv.first;
    if (used) mats.set(kv.first, kv.second);
  }
  Json bones = Json::object();
  bones.set("root", root_bone());
  Json out = Json::object();
  out.set("name", "item"); out.set("fit", 0.95);
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", 0.1 * s); sh.set("rz", 0.08 * s);
  out.set("shadow", sh);
  out.set("icon_roll", item_roll(kind));
  Json an = Json::object();
  an.set("type", "static");
  out.set("animator", an);
  return out;
}

Json pig_b(const Json& p) { return quad_build(p, kPig); }
Json dog_b(const Json& p) { return quad_build(p, kDog); }
Json cat_b(const Json& p) { return quad_build(p, kCat); }

struct Arch {
  const char* name;
  Json (*sample)(PCG32&);
  Json (*build)(const Json&);
};
const Arch kArch[] = {
    {"cat", cat_sample, cat_b},
    {"chair", chair_sample, chair_build},
    {"dog", dog_sample, dog_b},
    {"humanoid", humanoid_sample, humanoid_build},
    {"item", item_sample, item_build},
    {"persona", persona_sample, persona_build},
    {"pig", pig_sample, pig_b},
    {"tree", tree_sample, tree_build},
    {"cow", cow_sample, cow_build},   // al final: los índices anteriores de la API C no cambian
    {"calf", granja_calf_sample, granja_calf_build},
    {"swine", granja_swine_sample, granja_swine_build},
    {"sheep", granja_sheep_sample, granja_sheep_build},
    {"goat", granja_goat_sample, granja_goat_build},
    {"rabbit", rabbit_sample, rabbit_build},
    {"chicken", chicken_sample, chicken_build},
    {"duck", duck_sample, duck_build},
    {"horse", horse_sample, horse_build},
    {"fish", fish_sample, fish_build},
};
const Arch& find_arch(const std::string& name) {
  for (const Arch& a : kArch) if (name == a.name) return a;
  throw Error(E_ARCH, "arquetipo desconocido: " + name);
}

// ---------------------------------------------------------------- esquema (JSON incrustado)
const Json& schema_of(const std::string& name) {
  if (name == "persona") return persona_schema();
  if (name == "fish") return fish_schema();
  static std::map<std::string, Json> cache;
  auto it = cache.find(name);
  if (it != cache.end()) return it->second;
  const char* granja = granja_schema_text(name);
  if (!granja) granja = corral_schema_text(name);
  if (granja) {
    Json j;
    std::string err;
    if (!Json::parse(granja, std::strlen(granja), j, err)) throw Error(E_INTERNAL, "esquema incrustado inválido: " + err);
    return cache.emplace(name, std::move(j)).first->second;
  }
  for (const SchemaText& t : kSchemaTexts) {
    if (name == t.name) {
      Json j;
      std::string err;
      if (!Json::parse(t.json, std::strlen(t.json), j, err)) throw Error(E_INTERNAL, "esquema incrustado inválido: " + err);
      return cache.emplace(name, std::move(j)).first->second;
    }
  }
  throw Error(E_ARCH, "arquetipo desconocido: " + name);
}

}  // namespace

std::vector<std::string> archetype_names() {
  std::vector<std::string> v;
  for (const Arch& a : kArch) v.push_back(a.name);
  return v;
}
bool archetype_exists(const std::string& name) {
  for (const Arch& a : kArch) if (name == a.name) return true;
  return false;
}
Json archetype_defaults(const std::string& name) {
  Json d = Json::object();
  for (const Json& s : schema_of(name).items()) d.set(s.get("id").str(), s.get("default"));
  return d;
}

Json archetype_sample(const std::string& name, uint64_t seed) {
  const Arch& a = find_arch(name);
  PCG32 rng(seed, fnv1a64(name));
  for (int i = 0; i < 8; i++) rng.next_u32();   // calentamiento: descarta 8 salidas
  return a.sample(rng);
}

std::string archetype_schema_text(const std::string& name) {
  find_arch(name);
  if (name == "persona") { static const std::string txt = persona_schema().dump(1); return txt; }
  if (const char* g = granja_schema_text(name)) return g;
  if (const char* txt = corral_schema_text(name)) return txt;
  if (name == "fish") { static const std::string txt = fish_schema().dump(1); return txt; }
  for (const SchemaText& t : kSchemaTexts) if (name == t.name) return t.json;
  throw Error(E_ARCH, "arquetipo desconocido: " + name);
}

Json archetype_normalize(const std::string& name, const Json& params) {
  Json out = Json::object();
  for (const Json& s : schema_of(name).items()) {
    const std::string id = s.get("id").str();
    const std::string type = s.get("type").str();
    const Json* g = params.is_object() ? params.find(id) : nullptr;
    const bool numeric = g && g->is_num();
    if (type == "float") {
      double v = numeric ? g->num() : s.get("default").num();
      v = std::fmin(std::fmax(v, s.get("min").num()), s.get("max").num());
      out.set(id, v);
    } else if (type == "int") {
      double v = numeric ? g->num() : s.get("default").num();
      long r = py_round_int(v);
      long lo = (long)s.get("min").as_int(), hi = (long)s.get("max").as_int();
      out.set(id, (int64_t)std::min(std::max(r, lo), hi));
    } else if (type == "bool") {
      out.set(id, g ? g->as_bool() : s.get("default").as_bool());
    } else {
      std::string v = (g && g->is_string()) ? g->str() : s.get("default").str();
      bool ok = false;
      for (const Json& o : s.get("options").items()) ok |= o.get("id").str() == v;
      out.set(id, ok ? v : s.get("default").str());
    }
  }
  return out;
}

Json archetype_build(const std::string& name, const Json& params) {
  const Arch& a = find_arch(name);
  return a.build(archetype_normalize(name, params));
}

}  // namespace pm
