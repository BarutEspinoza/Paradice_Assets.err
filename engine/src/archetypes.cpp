// © 2026 Byleem Codex.
#include "archetypes.hpp"
#include <algorithm>
#include <cmath>
#include "mathx.hpp"
#include "palette.hpp"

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

Json J3(double x, double y, double z) { return Json::vec3(x, y, z); }
Json Jarr(std::initializer_list<Json> v) {
  Json a = Json::array();
  for (const Json& x : v) a.push(x);
  return a;
}

// ---- helpers de construcción (equivalentes a _cap, _legs de archetypes.py)
Json cap(const std::string& name, const std::string& bone, const Json& pos, const Json& size, const std::string& mat) {
  Json o = Json::object();
  o.set("name", name); o.set("bone", bone); o.set("shape", "ellipsoid");
  o.set("pos", pos); o.set("size", size); o.set("material", mat);
  return o;
}
Json bone(const Json& parent, const Json* pos) {
  Json o = Json::object();
  o.set("parent", parent);
  if (pos) o.set("pos", *pos);
  return o;
}
Json capsule(const std::string& name, const std::string& b, const Json& from, const Json& to, double radius, const std::string& mat) {
  Json o = Json::object();
  o.set("name", name); o.set("bone", b); o.set("shape", "capsule");
  o.set("from", from); o.set("to", to); o.set("radius", radius); o.set("material", mat);
  return o;
}
Json boxp(const std::string& name, const std::string& b, const Json& pos, const Json& size, const Json* round, const std::string& mat) {
  Json o = Json::object();
  o.set("name", name); o.set("bone", b); o.set("shape", "box");
  o.set("pos", pos); o.set("size", size);
  if (round) o.set("round", *round);
  o.set("material", mat);
  return o;
}

std::string pstr(const Json& p, const char* k) { return p.get(k).str(); }
double pnum(const Json& p, const char* k) { return p.get(k).num(); }

void legs_block(Json& bones, Json& parts, const std::string& s, double x, double b, double L1, double L2,
                const std::string& mat_pants, const std::string& mat_shoe) {
  const std::string t = "thigh_" + s, sh = "shin_" + s, ft = "foot_" + s;
  Json pel = Json("pelvis");
  Json p1 = J3(x, 0, 0);
  bones.set(t, bone(pel, &p1));
  Json p2 = J3(0, -L1, 0);
  bones.set(sh, bone(Json(t), &p2));
  Json p3 = J3(0, -L2, 0);
  bones.set(ft, bone(Json(sh), &p3));
  parts.push(capsule(t, t, J3(0, 0.02, 0), J3(0, -L1, 0), 0.058 * b, mat_pants));
  parts.push(capsule(sh, sh, J3(0, 0, 0), J3(0, -L2 + 0.01, 0), 0.048 * b, mat_pants));
  Json rd = Json(0.02);
  parts.push(boxp(ft, ft, J3(0, -0.012, 0.035), J3(0.05 * b, 0.032, 0.075), &rd, mat_shoe));
}

// ================================================================ humanoide
Json humanoid_defaults() {
  Json d = Json::object();
  d.set("height", 1.0); d.set("head", 1.15); d.set("build", 1.0); d.set("legs", 1.0);
  d.set("skin", "skin_1"); d.set("hair", "hair_brown"); d.set("hair_style", "short");
  d.set("shirt", "cloth_blue"); d.set("pants", "pants_brown"); d.set("shoes", "leather");
  d.set("hat", "none"); d.set("hat_color", "cloth_ochre"); d.set("backpack", false); d.set("beard", false);
  return d;
}

Json humanoid_sample(PCG32& rng) {
  const Strs hats = {"none", "none", "cap", "straw", "hood"};
  const std::string hat = rng.choice(hats);
  Json p = Json::object();
  p.set("height", r3(rng.uniform(0.9, 1.1)));
  p.set("head", r3(rng.uniform(1.0, 1.25)));
  p.set("build", r3(rng.uniform(0.85, 1.3)));
  p.set("legs", r3(rng.uniform(0.85, 1.15)));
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
  return p;
}

Json humanoid_build(const Json& p) {
  const double h = pnum(p, "height"), hd = pnum(p, "head"), b = pnum(p, "build"), lg = pnum(p, "legs");
  const double L1 = 0.14 * lg * h, L2 = 0.12 * lg * h, ah = 0.04;
  const double hipy = ah + L1 + L2;
  const double hx = 0.075 * b;
  Json bones = Json::object();
  {
    Json root = Json::object();
    root.set("parent", Json());
    bones.set("root", root);
    Json pp = J3(0, hipy, 0);
    bones.set("pelvis", bone(Json("root"), &pp));
    Json ps = J3(0, 0.02, 0);
    bones.set("spine", bone(Json("pelvis"), &ps));
    Json ph = J3(0, 0.30 * h, 0);
    bones.set("head", bone(Json("spine"), &ph));
  }
  Json parts = Json::array();
  const struct { const char* s; int sg; } sides[2] = {{"l", 1}, {"r", -1}};
  for (const auto& sd : sides) {
    const std::string s = sd.s;
    const int sg = sd.sg;
    legs_block(bones, parts, s, sg * hx, b, L1, L2, "pants", "shoes");
    const double sh = sg * (0.14 * b + 0.045);
    Json pa = J3(sh, 0.25 * h, 0);
    bones.set("arm_" + s, bone(Json("spine"), &pa));
    Json pf = J3(0, -0.13 * h, 0);
    bones.set("forearm_" + s, bone(Json("arm_" + s), &pf));
    parts.push(capsule("arm_" + s, "arm_" + s, J3(0, 0.01, 0), J3(0, -0.13 * h, 0), 0.046 * b, "shirt"));
    parts.push(capsule("forearm_" + s, "forearm_" + s, J3(0, 0, 0), J3(0, -0.10 * h, 0), 0.042 * b, "skin"));
    parts.push(cap("hand_" + s, "forearm_" + s, J3(0, -0.125 * h, 0), J3(0.043, 0.043, 0.043), "skin"));
  }
  parts.push(cap("pelvis", "pelvis", J3(0, 0.0, 0), J3(0.135 * b, 0.065, 0.095 * b), "pants"));
  parts.push(cap("torso", "spine", J3(0, 0.13 * h, 0), J3(0.145 * b, 0.155 * h, 0.105 * b), "shirt"));
  parts.push(cap("head", "head", J3(0, 0.13 * hd, 0), J3(0.15 * hd, 0.15 * hd, 0.14 * hd), "skin"));
  parts.push(cap("eye_l", "head", J3(0.055 * hd, 0.115 * hd, 0.128 * hd), J3(0.024, 0.03, 0.02), "eye"));
  parts.push(cap("eye_r", "head", J3(-0.055 * hd, 0.115 * hd, 0.128 * hd), J3(0.024, 0.03, 0.02), "eye"));
  Json mats = Json::object();
  mats.set("skin", p.get("skin")); mats.set("shirt", p.get("shirt")); mats.set("pants", p.get("pants"));
  mats.set("shoes", p.get("shoes"));
  {
    Json eye = Json::object();
    eye.set("ramp", "eye"); eye.set("keep", true);
    mats.set("eye", eye);
  }
  const std::string hs = pstr(p, "hair_style");
  if (hs != "bald") {
    mats.set("hair", p.get("hair"));
    Json hp = J3(0, 0.165 * hd, -0.03 * hd);
    parts.push(cap("hair", "head", hp, J3(0.158 * hd, 0.135 * hd, 0.15 * hd), "hair"));
    if (hs == "long")
      parts.push(cap("hair_back", "head", J3(0, 0.07 * hd, -0.07 * hd), J3(0.155 * hd, 0.17 * hd, 0.10 * hd), "hair"));
    if (hs == "tuft") parts.push(cap("tuft", "head", J3(0, 0.29 * hd, 0.02), J3(0.05, 0.05, 0.05), "hair"));
  }
  const std::string hat = pstr(p, "hat");
  if (hat != "none") {
    mats.set("hat", p.get("hat_color"));
    if (hat == "cap") {
      parts.push(cap("cap", "head", J3(0, 0.2 * hd, -0.005), J3(0.16 * hd, 0.115 * hd, 0.155 * hd), "hat"));
      Json rd = Json(0.008);
      parts.push(boxp("visor", "head", J3(0, 0.185 * hd, 0.15 * hd), J3(0.08, 0.012, 0.06), &rd, "hat"));
    } else if (hat == "straw") {
      Json o = Json::object();
      o.set("name", "brim"); o.set("bone", "head"); o.set("shape", "cylinder"); o.set("pos", J3(0, 0.235 * hd, 0));
      o.set("radius", 0.24 * hd); o.set("half", 0.012); o.set("material", "hat");
      parts.push(o);
      Json c = Json::object();
      c.set("name", "crown"); c.set("bone", "head"); c.set("shape", "cylinder"); c.set("pos", J3(0, 0.285 * hd, 0));
      c.set("radius", 0.12 * hd); c.set("half", 0.045); c.set("material", "hat");
      parts.push(c);
    } else if (hat == "hood") {
      Json c = cap("hood", "head", J3(0, 0.15 * hd, -0.03), J3(0.175 * hd, 0.17 * hd, 0.17 * hd), "hat");
      c.set("size", J3(0.17 * hd, 0.165 * hd, 0.155 * hd));
      parts.push(c);
    }
  }
  if (p.get("beard").as_bool()) {
    mats.setdefault("hair", p.get("hair"));
    parts.push(cap("beard", "head", J3(0, 0.045 * hd, 0.075 * hd), J3(0.1 * hd, 0.075 * hd, 0.075 * hd), "hair"));
  }
  if (p.get("backpack").as_bool()) {
    mats.set("pack", "leather");
    Json rd = Json(0.02);
    parts.push(boxp("pack", "spine", J3(0, 0.12 * h, -0.125 * b), J3(0.09 * b, 0.1, 0.045), &rd, "pack"));
  }
  Json out = Json::object();
  out.set("name", "humanoid");
  out.set("fit", 1.0 * std::max(h, 1.0) + 0.06);
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", 0.17); sh.set("rz", 0.14);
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
  an.set("legs", Jarr({leg("l"), leg("r")}));
  an.set("arms", Jarr({arm("l"), arm("r")}));
  an.set("build", b);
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
  double snout[2];
  const char* snout_mat;
  bool nostrils, nose;
  double tail[3];
  double fit;
};
const QuadD kPig = {"pig", 0.085, 0.075, 0.03, {0.14, 0.12, 0.26}, 0.08, 0.15, 0.11, 0.05, 0.24, 0.09, 0.048, 0.036,
                    "hoof", {0.06, 0.058}, "snoutm", true, false, {0.05, 0.05, 0.016}, 0.95};
const QuadD kDog = {"dog", 0.12, 0.11, 0.035, {0.085, 0.095, 0.2}, 0.06, 0.15, 0.085, 0.09, 0.18, 0.08, 0.038, 0.028,
                    "coat", {0.06, 0.04}, "coat", false, true, {0.1, 0.07, 0.022}, 0.95};
const QuadD kCat = {"cat", 0.1, 0.09, 0.03, {0.07, 0.08, 0.17}, 0.05, 0.12, 0.075, 0.07, 0.15, 0.07, 0.03, 0.023,
                    "coat", {0.035, 0.03}, "coat", false, true, {0.15, 0.1, 0.02}, 0.8};

Json quad_build(const Json& p, const QuadD& d) {
  const double s = pnum(p, "size");
  const double fat = pnum(p, "fat");
  const double L1 = d.L1 * s, L2 = d.L2 * s, ah = d.ah * s;
  const double hipy = ah + L1 + L2;
  const double bx = d.body[0] * s * fat, by = d.body[1] * s * fat, bz = d.body[2] * s;
  const double wx = d.wx * s * fat, zf = d.zf * s;
  const double hs = d.head * s;
  Json bones = Json::object();
  {
    Json root = Json::object();
    root.set("parent", Json());
    bones.set("root", root);
    Json pb = J3(0, hipy, 0);
    bones.set("body", bone(Json("root"), &pb));
    Json pn = J3(0, d.neck_y * s, d.neck_z * s);
    bones.set("neck", bone(Json("body"), &pn));
    Json ph = J3(0, 0.0, 0.03 * s);
    bones.set("head", bone(Json("neck"), &ph));
    Json pt = J3(0, d.tail_y * s, -bz * 0.95);
    bones.set("tail", bone(Json("body"), &pt));
  }
  Json parts = Json::array();
  parts.push(cap("body", "body", J3(0, by * 0.6, 0), J3(bx, by, bz), "coat"));
  Json legs = Json::array();
  const struct { const char* n; int x; double z; bool front; } lg[4] = {
      {"lf", 1, zf, true}, {"rf", -1, zf, true}, {"lh", 1, -zf, false}, {"rh", -1, -zf, false}};
  for (const auto& l : lg) {
    const std::string n = l.n;
    const std::string up = n + "_up", lo = n + "_lo", ft = n + "_ft";
    Json pu = J3(l.x * wx, 0, l.z);
    bones.set(up, bone(Json("body"), &pu));
    Json pl = J3(0, -L1, 0);
    bones.set(lo, bone(Json(up), &pl));
    Json pf = J3(0, -L2, 0);
    bones.set(ft, bone(Json(lo), &pf));
    parts.push(capsule(up, up, J3(0, 0.03 * s, 0), J3(0, -L1, 0), d.r1 * s * fat, "coat"));
    parts.push(capsule(lo, lo, J3(0, 0, 0), J3(0, -L2 + 0.005, 0), d.r2 * s * fat, "coat"));
    Json rd = Json(0.012 * s);
    parts.push(boxp(ft, ft, J3(0, -0.008 * s, 0.012 * s), J3(d.r2 * s * 1.05, 0.03 * s, 0.04 * s), &rd, d.foot_mat));
    Json e = Json::object();
    e.set("name", n); e.set("upper", up); e.set("lower", lo); e.set("foot", ft); e.set("front", l.front);
    legs.push(e);
  }
  parts.push(cap("head", "head", J3(0, 0, 0.04 * s), J3(hs, hs * 0.95, hs * 1.05), "coat"));
  {
    Json o = Json::object();
    o.set("name", "snout"); o.set("bone", "head"); o.set("shape", "cylinder");
    o.set("from", J3(0, -0.012 * s, 0.07 * s));
    o.set("to", J3(0, -0.012 * s, (0.07 + d.snout[0]) * s));
    o.set("radius", d.snout[1] * s); o.set("material", d.snout_mat);
    parts.push(o);
  }
  const double ex = hs * 0.52, ey = hs * 0.2, ez = hs * 0.86;
  Json mats = Json::object();
  mats.set("coat", p.get("coat"));
  {
    Json eye = Json::object();
    eye.set("ramp", "eye"); eye.set("keep", true);
    mats.set("eye", eye);
  }
  mats.set("hoof", "pig_dark");
  mats.set("snoutm", "snout");
  parts.push(cap("eye_l", "head", J3(ex, ey, ez * 0.9 + 0.04 * s), J3(0.017 * s, 0.022 * s, 0.015 * s), "eye"));
  parts.push(cap("eye_r", "head", J3(-ex, ey, ez * 0.9 + 0.04 * s), J3(0.017 * s, 0.022 * s, 0.015 * s), "eye"));
  if (d.nose)
    parts.push(cap("nose", "head", J3(0, 0.0, (0.07 + d.snout[0]) * s + 0.015 * s), J3(0.02 * s, 0.015 * s, 0.012 * s), "eye"));
  if (d.nostrils) {
    for (int sg : {1, -1})
      parts.push(cap("nostril" + std::to_string(sg), "head",
                     J3(sg * 0.02 * s, -0.012 * s, (0.07 + d.snout[0]) * s + 0.008 * s),
                     J3(0.011 * s, 0.014 * s, 0.01 * s), "eye"));
  }
  const std::string ear = pstr(p, "ears");
  for (int sg : {1, -1}) {
    const std::string en = "ear" + std::to_string(sg);
    if (ear == "pointed") {
      Json o = Json::object();
      o.set("name", en); o.set("bone", "head"); o.set("shape", "cone");
      o.set("from", J3(sg * 0.06 * s, 0.07 * s, 0.0));
      o.set("to", J3(sg * 0.075 * s, 0.17 * s, -0.01 * s));
      o.set("radius", 0.038 * s); o.set("material", "coat");
      parts.push(o);
    } else if (ear == "floppy") {
      Json o = Json::object();
      o.set("name", en); o.set("bone", "head"); o.set("shape", "ellipsoid");
      o.set("pos", J3(sg * hs * 0.9, hs * 0.35, 0.0));
      o.set("rot", J3(0, 0, sg * 18));
      o.set("size", J3(0.026 * s, 0.065 * s, 0.045 * s)); o.set("material", "ear");
      parts.push(o);
      const Json* ec = p.find("ear_color");
      mats.set("ear", ec ? *ec : p.get("coat"));
    } else {
      Json o = Json::object();
      o.set("name", en); o.set("bone", "head"); o.set("shape", "ellipsoid");
      o.set("pos", J3(sg * hs * 0.68, hs * 0.78, 0.0));
      o.set("rot", J3(25, 0, sg * -25));
      o.set("size", J3(0.05 * s, 0.014 * s, 0.05 * s)); o.set("material", "coat");
      parts.push(o);
    }
  }
  {
    Json o = Json::object();
    o.set("name", "tail"); o.set("bone", "tail"); o.set("shape", "capsule");
    o.set("from", J3(0, 0, 0));
    o.set("to", J3(0, d.tail[0] * s, -d.tail[1] * s));
    o.set("radius", d.tail[2] * s); o.set("material", "coat");
    parts.push(o);
  }
  const std::string foot_mat = d.foot_mat;
  mats.set("hoof", foot_mat == "hoof" ? Json("pig_dark") : p.get("coat"));
  if (foot_mat == "coat") mats.erase("hoof");
  Json out = Json::object();
  out.set("name", d.name);
  out.set("fit", d.fit * s);
  out.set("bones", bones); out.set("parts", parts); out.set("materials", mats);
  Json sh = Json::object();
  sh.set("rx", bx * 1.05); sh.set("rz", bz * 1.15);
  out.set("shadow", sh);
  Json an = Json::object();
  an.set("type", "quadruped"); an.set("body", "body"); an.set("head", "head"); an.set("neck", "neck");
  an.set("tail", "tail"); an.set("legs", legs); an.set("build", p.get("fat"));
  out.set("animator", an);
  return out;
}

Json pig_defaults() {
  Json d = Json::object();
  d.set("size", 1.0); d.set("fat", 1.0); d.set("coat", "pig_pink"); d.set("ears", "small");
  return d;
}
Json pig_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("size", r3(rng.uniform(0.85, 1.1)));
  p.set("fat", r3(rng.uniform(0.85, 1.3)));
  p.set("coat", rng.choice(family("pig")));
  p.set("ears", rng.choice(Strs{"small", "small", "floppy"}));
  return p;
}
Json dog_defaults() {
  Json d = Json::object();
  d.set("size", 1.0); d.set("fat", 1.0); d.set("coat", "fur_brown"); d.set("ears", "floppy");
  d.set("ear_color", "fur_black");
  return d;
}
Json dog_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("size", r3(rng.uniform(0.8, 1.15)));
  p.set("fat", r3(rng.uniform(0.85, 1.25)));
  p.set("coat", rng.choice(family("fur")));
  p.set("ears", rng.choice(Strs{"floppy", "pointed"}));
  p.set("ear_color", rng.choice(Strs{"fur_black", "fur_brown", "fur_grey"}));
  return p;
}
Json cat_defaults() {
  Json d = Json::object();
  d.set("size", 1.0); d.set("fat", 1.0); d.set("coat", "fur_orange"); d.set("ears", "pointed");
  return d;
}
Json cat_sample(PCG32& rng) {
  Json p = Json::object();
  p.set("size", r3(rng.uniform(0.85, 1.1)));
  p.set("fat", r3(rng.uniform(0.85, 1.2)));
  p.set("coat", rng.choice(family("fur")));
  p.set("ears", "pointed");
  return p;
}

// ================================================================ árbol
Json tree_defaults() {
  Json d = Json::object();
  d.set("height", 1.0); d.set("trunk", "bark"); d.set("leaves", "leaf_green"); d.set("leaves2", "leaf_dark");
  d.set("blobs", 4); d.set("width", 1.0); d.set("wind", 1.0);
  return d;
}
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
  p.set("width", r3(rng.uniform(0.85, 1.2)));
  p.set("wind", r3(rng.uniform(0.8, 1.3)));
  return p;
}
Json sway(double amp, double lag) {
  Json s = Json::object();
  s.set("amp", amp); s.set("lag", lag);
  return s;
}
Json tree_build(const Json& p) {
  const double h = pnum(p, "height"), w = pnum(p, "width"), wd = pnum(p, "wind");
  Json bones = Json::object();
  {
    Json root = Json::object();
    root.set("parent", Json());
    bones.set("root", root);
    auto add = [&](const char* name, const char* parent, Json pos, double amp, double lag) {
      Json b = bone(Json(parent), &pos);
      b.set("sway", sway(amp, lag));
      bones.set(name, b);
    };
    add("trunk", "root", J3(0, 0, 0), 0.8 * wd, 0.0);
    add("trunk2", "trunk", J3(0, 0.45 * h, 0), 1.8 * wd, 0.05);
    add("top", "trunk2", J3(0, 0.4 * h, 0), 3.0 * wd, 0.11);
    add("br_l", "trunk2", J3(0.05, 0.12 * h, 0), 3.5 * wd, 0.15);
    add("br_r", "trunk2", J3(-0.05, 0.2 * h, 0), 3.5 * wd, 0.19);
  }
  Json parts = Json::array();
  auto frustum = [&](const char* name, const char* b, Json from, Json to, double r, double r2, const char* mat) {
    Json o = Json::object();
    o.set("name", name); o.set("bone", b); o.set("shape", "frustum"); o.set("from", from); o.set("to", to);
    o.set("radius", r); o.set("radius2", r2); o.set("material", mat);
    parts.push(o);
  };
  frustum("trunk", "trunk", J3(0, 0, 0), J3(0, 0.47 * h, 0), 0.1, 0.075, "trunk");
  frustum("trunk2", "trunk2", J3(0, 0, 0), J3(0, 0.42 * h, 0), 0.075, 0.05, "trunk");
  {
    Json o = Json::object();
    o.set("name", "flare"); o.set("bone", "trunk"); o.set("shape", "cone"); o.set("from", J3(0, 0, 0));
    o.set("to", J3(0, 0.12, 0)); o.set("radius", 0.15); o.set("material", "trunk");
    parts.push(o);
  }
  parts.push(capsule("br_l", "br_l", J3(0, 0, 0), J3(0.16, 0.16, 0.0), 0.03, "trunk"));
  parts.push(capsule("br_r", "br_r", J3(0, 0, 0), J3(-0.15, 0.14, 0.02), 0.03, "trunk"));
  parts.push(cap("canopy", "top", J3(0, 0.2 * h, 0), J3(0.36 * w, 0.3 * h, 0.34 * w), "leaf"));
  parts.push(cap("canopy_l", "br_l", J3(0.2 * w, 0.2, 0.02), J3(0.24 * w, 0.2, 0.22 * w), "leaf2"));
  parts.push(cap("canopy_r", "br_r", J3(-0.2 * w, 0.18, 0.03), J3(0.23 * w, 0.19, 0.21 * w), "leaf2"));
  const double blobs = pnum(p, "blobs");
  if (blobs >= 4) parts.push(cap("canopy_t", "top", J3(0.04, 0.42 * h, 0.0), J3(0.24 * w, 0.18 * h, 0.22 * w), "leaf"));
  if (blobs >= 5) parts.push(cap("canopy_f", "top", J3(0, 0.12 * h, 0.2 * w), J3(0.2 * w, 0.17 * h, 0.14 * w), "leaf2"));
  Json mats = Json::object();
  mats.set("trunk", p.get("trunk")); mats.set("leaf", p.get("leaves")); mats.set("leaf2", p.get("leaves2"));
  Json out = Json::object();
  out.set("name", "tree"); out.set("fit", 1.55 * h + 0.2);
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
Json chair_defaults() {
  Json d = Json::object();
  d.set("wood", "wood"); d.set("cushion", "cushion"); d.set("width", 1.0); d.set("back", 1.0);
  return d;
}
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
  {
    Json r = Json(0.008);
    parts.push(boxp("seat", "root", J3(0, 0.21, 0), J3(w, 0.022, 0.15), &r, "wood"));
    Json r2 = Json(0.015);
    parts.push(boxp("cushion", "root", J3(0, 0.25, 0.005), J3(w - 0.02, 0.022, 0.13), &r2, "cushion"));
    Json r3_ = Json(0.006);
    parts.push(boxp("back", "root", J3(0, 0.21 + 0.02 + 0.17 * bk, -0.14), J3(w, 0.17 * bk, 0.018), &r3_, "wood"));
  }
  const double lp[4][2] = {{w - 0.02, 0.12}, {-w + 0.02, 0.12}, {w - 0.02, -0.12}, {-w + 0.02, -0.12}};
  for (int i = 0; i < 4; i++)
    parts.push(boxp("leg" + std::to_string(i), "root", J3(lp[i][0], 0.095, lp[i][1]), J3(0.018, 0.095, 0.018), nullptr, "wood"));
  Json bones = Json::object();
  {
    Json root = Json::object();
    root.set("parent", Json());
    bones.set("root", root);
  }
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

struct Arch {
  const char* name;
  Json (*defaults)();
  Json (*sample)(PCG32&);
  Json (*build)(const Json&);
};
Json pig_b(const Json& p) { return quad_build(p, kPig); }
Json dog_b(const Json& p) { return quad_build(p, kDog); }
Json cat_b(const Json& p) { return quad_build(p, kCat); }
const Arch kArch[] = {
    {"cat", cat_defaults, cat_sample, cat_b},
    {"chair", chair_defaults, chair_sample, chair_build},
    {"dog", dog_defaults, dog_sample, dog_b},
    {"humanoid", humanoid_defaults, humanoid_sample, humanoid_build},
    {"pig", pig_defaults, pig_sample, pig_b},
    {"tree", tree_defaults, tree_sample, tree_build},
};
const Arch& find_arch(const std::string& name) {
  for (const Arch& a : kArch) if (name == a.name) return a;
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
Json archetype_defaults(const std::string& name) { return find_arch(name).defaults(); }

Json archetype_sample(const std::string& name, uint64_t seed) {
  const Arch& a = find_arch(name);
  PCG32 rng(seed, fnv1a64(name));
  for (int i = 0; i < 8; i++) rng.next_u32();   // calentamiento: descarta 8 salidas
  return a.sample(rng);
}

Json archetype_build(const std::string& name, const Json& params) {
  const Arch& a = find_arch(name);
  Json p = a.defaults();
  if (params.is_object())
    for (const auto& m : params.members()) p.set(m.first, m.second);
  return a.build(p);
}

}  // namespace pm
