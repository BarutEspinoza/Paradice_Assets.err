// © 2026 Byleem Codex.
#include "asset.hpp"
#include <algorithm>
#include <cmath>
#include <set>
#include "archetypes.hpp"

namespace pm {

Pose blend(const Pose& a, const Pose& b, double w) {
  Pose out(a.rot.size());
  out.mshift.assign(std::max(a.mshift.size(), b.mshift.size()), 0);
  for (size_t k = 0; k < out.mshift.size(); k++) {
    double x = k < a.mshift.size() ? a.mshift[k] : 0, y = k < b.mshift.size() ? b.mshift[k] : 0;
    out.mshift[k] = (signed char)std::lround(x * (1 - w) + y * w);
  }
  for (size_t k = 0; k < a.rot.size(); k++) {
    if (a.has_sc[k] || b.has_sc[k]) {
      out.has_sc[k] = 1;
      out.scaled = true;
      for (int c = 0; c < 3; c++) out.sc[k][c] = a.sc[k][c] * (1 - w) + b.sc[k][c] * w;
    }
    if (a.has_rot[k] || b.has_rot[k]) {
      out.has_rot[k] = 1;
      for (int c = 0; c < 3; c++) out.rot[k][c] = a.rot[k][c] * (1 - w) + b.rot[k][c] * w;
    }
    if (a.has_off[k] || b.has_off[k]) {
      out.has_off[k] = 1;
      for (int c = 0; c < 3; c++) out.off[k][c] = a.off[k][c] * (1 - w) + b.off[k][c] * w;
    }
  }
  return out;
}

static V3 read_v3(const Json& j, const char* what) {
  if (!j.is_array() || j.size() != 3) throw Error(E_ASSET, std::string("se esperaba [x,y,z] en ") + what);
  return v3(j.at(0).num(), j.at(1).num(), j.at(2).num());
}
static V3 read_v3_or(const Json& o, const char* key, V3 dflt) {
  const Json* j = o.find(key);
  return j ? read_v3(*j, key) : dflt;
}

Skeleton::Skeleton(const Json& bones) {
  if (!bones.is_object() || bones.size() == 0) throw Error(E_ASSET, "'bones' debe ser un objeto no vacío");
  for (const auto& m : bones.members()) {
    const std::string& n = m.first;
    const Json& b = m.second;
    int p = -1;
    const Json* pj = b.find("parent");
    if (pj && !pj->is_null()) {
      auto it = idx_.find(pj->str());
      if (it == idx_.end()) throw Error(E_ASSET, "hueso '" + n + "': el padre '" + pj->str() + "' debe declararse antes");
      p = it->second;
    }
    int i = (int)names.size();
    idx_[n] = i;
    names.push_back(n);
    parent.push_back(p);
    pos.push_back(read_v3_or(b, "pos", v3(0, 0, 0)));
    rest_R.push_back(euler_deg(read_v3_or(b, "rot", v3(0, 0, 0))));
    if (const Json* s = b.find("sway")) sway.push_back({i, s->get_num("amp", 2.0), s->get_num("lag", 0.0)});
  }
}

int Skeleton::index(const std::string& n) const {
  auto it = idx_.find(n);
  return it == idx_.end() ? -1 : it->second;
}
int Skeleton::require(const std::string& n) const {
  int i = index(n);
  if (i < 0) throw Error(E_ASSET, "hueso inexistente: " + n);
  return i;
}

void Skeleton::fk(const Pose* pose, std::vector<BoneXf>& out) const {
  out.resize(names.size());
  for (size_t n = 0; n < names.size(); n++) {
    V3 local_t = pos[n];
    if (pose && pose->has_off[n]) local_t = local_t + pose->off[n];
    M3 R = (pose && pose->has_rot[n]) ? mul(rest_R[n], euler_deg(pose->rot[n])) : rest_R[n];
    if (pose && n < pose->has_sc.size() && pose->has_sc[n])
      for (int i = 0; i < 3; i++)
        for (int j = 0; j < 3; j++) R.m[i][j] *= pose->sc[n][j];
    int p = parent[n];
    if (p < 0) {
      out[n] = BoneXf{R, local_t};
    } else {
      const BoneXf& pb = out[(size_t)p];
      out[n] = BoneXf{mul(pb.R, R), mulv(pb.R, local_t) + pb.t};
    }
  }
}

// ---------------------------------------------------------------- partes
static Part make_part(const Json& d, size_t idx, const Skeleton& sk, const std::map<std::string, int>& mid) {
  Part p;
  p.name = d.get_str("name", "part" + std::to_string(idx));
  const std::string bone = d.get("bone").str();
  p.bone = sk.index(bone);
  if (p.bone < 0) throw Error(E_ASSET, "parte '" + p.name + "': hueso inexistente " + bone);
  const std::string material = d.get("material").str();
  auto mi = mid.find(material);
  if (mi == mid.end()) throw Error(E_ASSET, "parte '" + p.name + "': material inexistente " + material);
  p.mat = mi->second;
  const std::string shape = d.get("shape").str();
  V3 pos = read_v3_or(d, "pos", v3(0, 0, 0));
  M3 R = euler_deg(read_v3_or(d, "rot", v3(0, 0, 0)));
  double half;
  if (d.has("from")) {
    V3 a = read_v3(d.get("from"), "from"), b = read_v3(d.get("to"), "to");
    pos = v3((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2);
    V3 ba = b - a;
    R = align_y(ba);
    half = norm(ba) / 2;
  } else {
    half = d.get_num("half", 0.1);
  }
  if (shape == "ellipsoid") {
    p.kind = Shape::Ellipsoid;
    p.size = read_v3(d.get("size"), "size");
    p.bound = std::max(p.size[0], std::max(p.size[1], p.size[2]));
  } else if (shape == "box") {
    p.kind = Shape::Box;
    p.size = read_v3(d.get("size"), "size");
    p.round = d.get_num("round", 0.0);
    p.bound = norm(p.size);
  } else if (shape == "capsule") {
    p.kind = Shape::Capsule;
    p.radius = d.get("radius").num();
    p.half = std::max(half, 1e-4);
    p.bound = half + p.radius;
  } else if (shape == "taper") {
    p.kind = Shape::Taper;
    p.r0 = d.get_num("radius", 0.05);
    p.r1 = d.get_num("radius2", p.r0);
    p.half = std::max(half, 1e-4);
    p.bound = p.half + std::max(p.r0, p.r1);
  } else if (shape == "cylinder" || shape == "cone" || shape == "frustum") {
    double r0 = d.get_num("radius", 0.1);
    double r1 = d.get_num("radius2", shape != "cone" ? r0 : 0.0);
    if (shape == "cone") r1 = 0.0;
    double sx = 1.0, sz = 1.0;
    if (const Json* sc = d.find("scale")) {
      if (!sc->is_array() || sc->size() < 2) throw Error(E_ASSET, "'scale' debe ser [sx,sz]");
      sx = sc->at(0).num();
      sz = sc->at(1).num();
    }
    p.kind = Shape::Frustum;
    p.r0 = r0; p.r1 = r1; p.half = std::max(half, 1e-4); p.sx = sx; p.sz = sz;
    p.bound = py_hypot(half, std::max(r0, r1) * std::max(sx, sz));
  } else {
    throw Error(E_ASSET, "forma desconocida: " + shape);
  }
  p.R = R;
  p.t = pos;
  return p;
}

int body_group(const std::string& b) {
  if (b == "head" || b == "hairtail") return 1;
  if (b == "arm_l" || b == "forearm_l") return 2;
  if (b == "arm_r" || b == "forearm_r") return 3;
  if (b == "thigh_l" || b == "shin_l" || b == "foot_l") return 4;
  if (b == "thigh_r" || b == "shin_r" || b == "foot_r") return 5;
  if (b == "cape") return 6;
  return 0;
}

Asset::Asset(const Json& d) : data(d) {
  if (!d.is_object()) throw Error(E_ASSET, "el asset debe ser un objeto JSON");
  name = d.get_str("name", "asset");
  skeleton.reset(new Skeleton(d.get("bones")));
  const Json& mats = d.get("materials");
  if (!mats.is_object() || mats.size() == 0) throw Error(E_ASSET, "'materials' debe ser un objeto no vacío");
  std::map<std::string, int> mid;
  Json wj = Json::object();
  if (const Json* w = d.find("weather")) {
    if (!w->is_object()) throw Error(E_ASSET, "'weather' debe ser un objeto");
    wj = *w;
    weather.age = std::fmin(1.0, std::fmax(0.0, wj.get_num("age", 0.0)));
    weather.moss = std::fmin(1.0, std::fmax(0.0, wj.get_num("moss", 0.0)));
    weather.dirt = std::fmin(1.0, std::fmax(0.0, wj.get_num("dirt", 0.0)));
    weather.cracks = std::fmin(1.0, std::fmax(0.0, wj.get_num("cracks", 0.0)));
    weather.damage = std::fmin(1.0, std::fmax(0.0, wj.get_num("damage", 0.0)));
    weather.seed = (uint32_t)(uint64_t)wj.get_num("seed", 0.0);
    weather.on = weather.moss > 0 || weather.dirt > 0 || weather.cracks > 0 || weather.damage > 0 || weather.age > 0;
  }
  for (const auto& m : mats.members()) {
    Material mt;
    mt.name = m.first;
    const Json& spec = m.second;
    const Json* ramp = &spec;
    if (spec.is_object()) ramp = &spec.get("ramp");
    mt.ramp = ramp_colors(*ramp);
    if (ramp->is_string()) mt.ramp_name = ramp->str();
    if (weather.age > 0) {   // envejecido: desaturación hacia un neutro cálido (los escalones de la rampa se conservan)
      const double k = 0.6 * weather.age;
      for (Rgb& c : mt.ramp) {
        const double lum = 0.299 * c.v[0] + 0.587 * c.v[1] + 0.114 * c.v[2];
        const double tgt[3] = {0.55 * lum + 0.45 * 150, 0.55 * lum + 0.45 * 142, 0.55 * lum + 0.45 * 130};
        for (int i = 0; i < 3; i++) c.v[i] = (int)std::lround(c.v[i] * (1 - k) + tgt[i] * k);
      }
    }
    if (mt.ramp.size() > 4) throw Error(E_ASSET, "material '" + m.first + "': rampas de más de 4 colores no soportadas");
    if (spec.is_object()) {
      if (const Json* k = spec.find("keep")) mt.keep = k->as_bool();
      const Json* o = spec.find("outline");
      if (!o || o->is_null() || (o->is_string() && o->str() == "auto")) {
        mt.has_outline = true;
        mt.outline = outline_of(mt.ramp);
      } else if (o->is_bool() && !o->as_bool()) {
        mt.has_outline = false;
      } else if (o->is_string()) {
        mt.has_outline = true;
        mt.outline = hex_color(o->str());
      } else {
        throw Error(E_ASSET, "material '" + m.first + "': 'outline' inválido");
      }
    } else {
      mt.has_outline = true;
      mt.outline = outline_of(mt.ramp);
    }
    mid[m.first] = (int)materials.size();
    materials.push_back(std::move(mt));
  }
  for (const auto& m : mats.members()) {
    if (!m.second.is_object()) continue;
    const Json* pt = m.second.find("patch");
    if (!pt) continue;
    auto it = mid.find(pt->get("mat").str());
    if (it == mid.end()) throw Error(E_ASSET, "material '" + m.first + "': 'patch.mat' inexistente");
    Material& mt = materials[(size_t)mid[m.first]];
    mt.patch_mat = it->second;
    mt.patch_scale = std::fmax(0.01, pt->get_num("scale", 0.4));
    mt.patch_cut = pt->get_num("cut", 0.55);
    mt.patch_seed = (uint32_t)(uint64_t)pt->get_num("seed", 0.0);
  }
  if (weather.on) {
    auto add_ramp = [&](const char* key, const char* dflt, const char* nm) {
      Material mt;
      mt.name = nm;
      mt.ramp = ramp_colors(Json(wj.get_str(key, dflt)));
      if (mt.ramp.size() > 4) throw Error(E_ASSET, "rampa de desgaste de más de 4 colores");
      mt.has_outline = true;
      mt.outline = outline_of(mt.ramp);
      materials.push_back(std::move(mt));
      return (int)materials.size() - 1;
    };
    if (weather.moss > 0) weather.moss_mat = add_ramp("moss_ramp", "moss", "__moss");
    if (weather.dirt > 0) weather.dirt_mat = add_ramp("dirt_ramp", "dirt", "__dirt");
  }
  const Json& pj = d.get("parts");
  if (!pj.is_array()) throw Error(E_ASSET, "'parts' debe ser una lista");
  if (pj.size() > 30000 || materials.size() > 30000) throw Error(E_ASSET, "demasiadas partes o materiales");
  for (size_t i = 0; i < pj.size(); i++) parts.push_back(make_part(pj.at(i), i, *skeleton, mid));
  if (const Json* dj = d.find("pixel_details")) {
    if (!dj->is_array() || dj->size() > 4000) throw Error(E_ASSET, "'pixel_details' inválido");
    auto mat_index = [&](const std::string& nm) {
      auto it = mid.find(nm);
      return it == mid.end() ? -1 : it->second;
    };
    for (const Json& x : dj->items()) {
      PixelDetail t;
      const std::string bone = x.get("bone").str();
      t.bone = skeleton->index(bone);
      if (t.bone < 0) throw Error(E_ASSET, "pixel_details: hueso inexistente " + bone);
      t.group = body_group(bone);
      t.p = read_v3_or(x, "p", v3(0, 0, 0));
      t.n = read_v3_or(x, "n", v3(0, 0, 0));
      if (const Json* on = x.find("on"))
        for (const Json& m : on->items()) {
          const int i = mat_index(m.str());
          if (i >= 0 && i < 32) t.on |= 1u << i;
        }
      if (x.has("mat")) {
        t.paint = mat_index(x.get("mat").str());
        if (t.paint < 0) continue;
      }
      t.face = x.has("face");
      for (const Json& q : x.get("px").items())
        t.px.push_back({(int)q.at(0).as_int(), (int)q.at(1).as_int(), (int)q.at(2).as_int()});
      pixel_details.push_back(std::move(t));
    }
    for (size_t i = 0; i < pj.size(); i++) part_group.push_back(body_group(pj.at(i).get("bone").str()));
  }
  fit = d.get_num("fit", 1.0);
  if (!(fit > 0)) throw Error(E_ASSET, "'fit' debe ser > 0");
  real_scale = d.get_num("real_scale", 1.0);
  if (!(real_scale > 0)) throw Error(E_ASSET, "'real_scale' debe ser > 0");
  weather.scale = fit;
  if (d.has("anchor_y")) { has_anchor_y = true; anchor_y = d.get_num("anchor_y", 0.84); }
  if (d.has("icon_yaw")) { has_icon_yaw = true; icon_yaw = d.get_num("icon_yaw", 0.0); }
  if (const Json* sa = d.find("stage_assets")) {
    if (!sa->is_object()) throw Error(E_ASSET, "'stage_assets' debe ser un objeto");
    for (const auto& m : sa->members()) {
      std::vector<std::shared_ptr<Asset>> v;
      for (const Json& a : m.second.items()) v.push_back(std::make_shared<Asset>(a));
      stage_assets[m.first] = std::move(v);
    }
  }
  icon_roll = d.get_num("icon_roll", 0.0);
  if (const Json* s = d.find("shadow")) {
    shadow.rx = s->get_num("rx", 0.2);
    shadow.rz = s->get_num("rz", 0.2);
    if (const Json* off = s->find("off")) {
      if (!off->is_array() || off->size() < 2) throw Error(E_ASSET, "'shadow.off' debe ser [x,y]");
      shadow.off[0] = off->at(0).num();
      shadow.off[1] = off->at(1).num();
    }
  }
  if (const Json* a = d.find("animator")) animator = *a;
  else { animator = Json::object(); animator.set("type", "static"); }
}

std::vector<Rgb> Asset::palette() const {
  std::set<Rgb> s;
  for (const Material& m : materials) {
    for (const Rgb& c : m.ramp) s.insert(c);
    if (m.has_outline) s.insert(m.outline);
  }
  return std::vector<Rgb>(s.begin(), s.end());
}

std::shared_ptr<Asset> build_asset(const Json& src) {
  if (!src.is_object()) throw Error(E_ASSET, "el asset debe ser un objeto JSON");
  if (const Json* a = src.find("archetype")) {
    const Json* params = src.find("params");
    Json built = archetype_build(a->str(), params ? *params : Json::object());
    return std::make_shared<Asset>(built);
  }
  return std::make_shared<Asset>(src);
}

}  // namespace pm
