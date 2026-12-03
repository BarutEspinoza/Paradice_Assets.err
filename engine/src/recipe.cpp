// © 2026 Byleem Codex.
#include "recipe.hpp"
#include <algorithm>
#include <cmath>
#include <set>
#include "animators.hpp"
#include "archetypes.hpp"
#include "asset.hpp"
#include "expr.hpp"
#include "palette.hpp"
#include "renderer.hpp"

namespace pm {

namespace {

[[noreturn]] void fail(const std::string& path, const std::string& msg) { throw Error(E_ASSET, path + ": " + msg); }

const char* const kWeatherIds[5] = {"age", "moss", "dirt", "cracks", "damage"};
const char* const kWeatherLabels[5] = {"Antigüedad", "Musgo", "Suciedad", "Grietas", "Daños"};

// ---------------------------------------------------------------- fusión de 'extends'
Json merge_by_key(const Json& base, const Json& child, const char* key) {   // arrays con "id"/"name": fusiona por clave
  Json out = Json::array();
  for (const Json& b : base.items()) out.push(b);
  for (const Json& c : child.items()) {
    const Json* k = c.find(key);
    bool done = false;
    if (k && k->is_string())
      for (size_t i = 0; i < out.size(); i++) {
        const Json* ok = out.at(i).find(key);
        if (ok && ok->is_string() && ok->str() == k->str()) {
          if (c.has("remove") && c.get("remove").as_bool()) {
            Json n2 = Json::array();
            for (size_t q = 0; q < out.size(); q++) if (q != i) n2.push(out.at(q));
            out = n2;
          } else {
            Json m = out.at(i);
            for (const auto& mm : c.members()) m.set(mm.first, mm.second);   // el hijo sobrescribe campo a campo
            out.at(i) = m;
          }
          done = true;
          break;
        }
      }
    if (!done && !(c.has("remove") && c.get("remove").as_bool())) out.push(c);
  }
  return out;
}
Json merge_obj(const Json& base, const Json& child) {
  Json out = base.is_object() ? base : Json::object();
  if (child.is_object()) for (const auto& m : child.members()) out.set(m.first, m.second);
  return out;
}

Json merge_recipe(const Json& base, const Json& child) {
  Json out = base;
  for (const auto& m : child.members()) {
    const std::string& k = m.first;
    const Json& v = m.second;
    if (k == "params") out.set(k, merge_by_key(out.has(k) ? out.get(k) : Json::array(), v, "id"));
    else if (k == "animations") out.set(k, merge_by_key(out.has(k) ? out.get(k) : Json::array(), v, "name"));
    else if (k == "parts") {
      Json bp = out.has(k) ? out.get(k) : Json::array();
      if (child.has("parts_replace") && child.get("parts_replace").as_bool()) bp = Json::array();
      out.set(k, merge_by_key(bp, v, "id"));
    }
    else if (k == "vars" || k == "bones" || k == "materials" || k == "shadow" || k == "icon" || k == "weather")
      out.set(k, merge_obj(out.has(k) ? out.get(k) : Json::object(), v));
    else if (k == "tags") {
      Json t = out.has(k) ? out.get(k) : Json::array();
      for (const Json& x : v.items()) {
        bool has = false;
        for (const Json& y : t.items()) has |= (y.is_string() && x.is_string() && y.str() == x.str());
        if (!has) t.push(x);
      }
      out.set(k, t);
    } else if (k == "parts_replace") {
    } else out.set(k, v);
  }
  return out;
}

// ---------------------------------------------------------------- parámetros
ParamDef parse_param(const Json& j, const std::string& path) {
  if (!j.is_object()) fail(path, "el parámetro debe ser un objeto");
  ParamDef p;
  p.id = j.get_str("id", "");
  if (p.id.empty()) fail(path, "falta 'id'");
  p.label_es = j.get_str("label_es", p.id);
  p.type = j.get_str("type", "float");
  p.group = j.get_str("group", "general");
  if (p.type == "float" || p.type == "int") {
    p.min = j.get_num("min", 0.0);
    p.max = j.get_num("max", 1.0);
    p.step = j.get_num("step", p.type == "int" ? 1.0 : 0.01);
    if (!(p.max >= p.min)) fail(path, "max debe ser >= min");
    if (!j.has("default")) fail(path, "falta 'default'");
    p.def = std::min(std::max(j.get("default").num(), p.min), p.max);
    if (p.type == "int") p.def = std::nearbyint(p.def);
  } else if (p.type == "bool") {
    if (!j.has("default")) fail(path, "falta 'default'");
    p.def = j.get("default").as_bool() ? 1.0 : 0.0;
  } else if (p.type == "enum") {
    if (const Json* fam = j.find("options_family")) {
      for (const std::string& r : family(fam->str())) p.options.push_back({r, r});
    }
    if (const Json* o = j.find("options")) {
      for (const Json& x : o->items()) {
        if (x.is_string()) p.options.push_back({x.str(), x.str()});
        else p.options.push_back({x.get("id").str(), x.get_str("label_es", x.get("id").str())});
      }
    }
    if (p.options.empty()) fail(path, "el enum necesita 'options' (o 'options_family')");
    p.def_str = j.has("default") ? j.get("default").str() : p.options[0].first;
    bool ok = false;
    for (auto& o : p.options) ok |= o.first == p.def_str;
    if (!ok) fail(path + ".default", "'" + p.def_str + "' no está entre las opciones");
  } else {
    fail(path + ".type", "tipo desconocido '" + p.type + "' (float, int, bool, enum)");
  }
  return p;
}

Json num_json(double v, bool as_int) { return as_int ? Json((int64_t)std::llround(v)) : Json(v); }

// ---------------------------------------------------------------- constructor
struct Builder {
  const Recipe& R;
  const Json& body;
  uint64_t seed;
  bool has_seed;
  bool no_anim;
  ExprCache cache;
  Env env;
  PCG32 ctl;
  size_t counter = 0;
  std::set<std::string> bone_names;

  Builder(const Recipe& r, uint64_t sd, bool hs, bool na)
      : R(r), body(r.body), seed(sd), has_seed(hs), no_anim(na), ctl(sd, fnv1a64("ctl:" + r.id)) {}

  std::string where;   // contexto de repeat actual
  [[noreturn]] void err(const std::string& path, const std::string& m) const {
    fail(R.source.empty() ? path : R.source + ":" + path, m + (where.empty() ? "" : " [" + where + "]"));
  }

  double num(const Json& j, const std::string& path, PCG32* rng) {
    if (j.is_num()) return j.num();
    if (j.is_bool()) return j.as_bool() ? 1.0 : 0.0;
    if (!j.is_string()) err(path, "se esperaba un número o una expresión");
    try {
      return cache.get(j.str()).eval(env, rng).n;
    } catch (const Error& e) {
      err(path, e.what());
    }
  }
  bool truthy(const Json& j, const std::string& path, PCG32* rng) { return num(j, path, rng) != 0.0; }
  std::string str(const Json& j, const std::string& path, PCG32* rng) {   // texto con {expr} y $param
    if (!j.is_string()) err(path, "se esperaba un texto");
    try {
      std::string s = interpolate(j.str(), cache, env, rng);
      if (!s.empty() && s[0] == '$') {
        const Value* v = env.find(s.substr(1));
        if (!v) err(path, "variable desconocida '" + s + "' (disponibles: " + env.names() + ")");
        if (!v->s) err(path, "'" + s + "' no es un parámetro de texto (enum)");
        return *v->s;
      }
      return s;
    } catch (const Error& e) {
      err(path, e.what());
    }
  }
  V3 vec(const Json& j, const std::string& path, PCG32* rng, size_t n = 3) {
    if (!j.is_array() || j.size() != n) err(path, "se esperaba una lista de " + std::to_string(n) + " valores");
    V3 v{{0, 0, 0}};
    for (size_t i = 0; i < n; i++) v[(int)i] = num(j.at(i), path + "[" + std::to_string(i) + "]", rng);
    return v;
  }

  void set_let(const Json& el, const std::string& path, PCG32* rng) {
    if (const Json* l = el.find("let")) {
      if (!l->is_object()) err(path + ".let", "debe ser un objeto");
      for (const auto& m : l->members()) env.set_num(m.first, num(m.second, path + ".let." + m.first, rng));
    }
  }

  // ---- bones
  Json bones_out = Json::object();
  void add_bone(const std::string& key, const Json& b, const std::string& path, PCG32* rng) {
    const std::string name = str(Json(key), path, rng);
    if (bone_names.count(name)) err(path, "hueso duplicado '" + name + "'");
    Json o = Json::object();
    if (const Json* p = b.find("parent")) {
      if (!p->is_null()) {
        const std::string pn = str(*p, path + ".parent", rng);
        if (!bone_names.count(pn)) err(path + ".parent", "el padre '" + pn + "' debe declararse antes que '" + name + "'");
        o.set("parent", pn);
      }
    }
    if (const Json* p = b.find("pos")) { V3 v = vec(*p, path + ".pos", rng); o.set("pos", Json::vec3(v[0], v[1], v[2])); }
    if (const Json* p = b.find("rot")) { V3 v = vec(*p, path + ".rot", rng); o.set("rot", Json::vec3(v[0], v[1], v[2])); }
    bones_out.set(name, o);
    bone_names.insert(name);
  }
  void emit_bone(const std::string& key, const Json& b, const std::string& path) {
    PCG32* rng = &ctl;
    if (!b.is_object()) err(path, "el hueso debe ser un objeto");
    const size_t mk = env.mark();
    if (const Json* c = b.find("if")) if (!truthy(*c, path + ".if", rng)) return;
    set_let(b, path, rng);
    if (const Json* rp = b.find("repeat")) {
      double n = num(*rp, path + ".repeat", rng);
      n = std::min(512.0, std::max(0.0, std::floor(n)));
      const std::string as = b.get_str("as", "i");
      for (int i = 0; i < (int)n; i++) {
        const size_t m2 = env.mark();
        env.set_num(as, i);
        const std::string old = where;
        where = as + "=" + std::to_string(i);
        add_bone(key, b, path, rng);
        where = old;
        env.release(m2);
      }
    } else {
      add_bone(key, b, path, rng);
    }
    env.release(mk);
  }

  // ---- parts
  Json parts_out = Json::array();
  void emit_parts(const Json& list, const std::string& path) {
    if (!list.is_array()) err(path, "'parts' debe ser una lista");
    for (size_t i = 0; i < list.size(); i++) emit_element(list.at(i), path + "[" + std::to_string(i) + "]");
  }
  void emit_element(const Json& el, const std::string& path) {
    if (!el.is_object()) err(path, "cada parte debe ser un objeto");
    PCG32* rng = &ctl;
    const size_t mk = env.mark();
    if (const Json* c = el.find("if")) if (!truthy(*c, path + ".if", rng)) { env.release(mk); return; }
    if (const Json* rp = el.find("repeat")) {
      double n = num(*rp, path + ".repeat", rng);
      n = std::min(512.0, std::max(0.0, std::floor(n)));
      const std::string as = el.get_str("as", "i");
      for (int i = 0; i < (int)n; i++) {
        const size_t m2 = env.mark();
        env.set_num(as, i);
        const std::string old = where;
        where = as + "=" + std::to_string(i);
        set_let(el, path, rng);
        if (const Json* g = el.find("parts")) emit_parts(*g, path + ".parts");
        else make_part(el, path);
        where = old;
        env.release(m2);
      }
    } else {
      set_let(el, path, rng);
      if (const Json* g = el.find("parts")) emit_parts(*g, path + ".parts");
      else make_part(el, path);
    }
    env.release(mk);
  }

  static void mirror_vec(V3& v, char axis) {
    v[axis == 'x' ? 0 : (axis == 'y' ? 1 : 2)] *= -1;
  }
  static void mirror_rot(V3& r, char axis) {
    if (axis == 'x') { r[1] *= -1; r[2] *= -1; }
    else if (axis == 'y') { r[0] *= -1; r[2] *= -1; }
    else { r[0] *= -1; r[1] *= -1; }
  }

  void make_part(const Json& el, const std::string& path) {
    if (parts_out.size() >= 3000) err(path, "demasiadas partes (máx. 3000)");
    PCG32 rng(seed, fnv1a64(R.id) + (uint64_t)(counter++) * 2 + 1);
    PCG32* r = &rng;
    const std::string shape = el.has("shape") ? str(el.get("shape"), path + ".shape", r) : "";
    if (shape.empty()) err(path, "falta 'shape' (ellipsoid, box, capsule, cylinder, cone, frustum)");
    const std::string bone = el.has("bone") ? str(el.get("bone"), path + ".bone", r) : "root";
    if (!bone_names.count(bone)) {
      std::string all;
      for (const auto& b : bone_names) all += (all.empty() ? "" : ", ") + b;
      err(path + ".bone", "hueso inexistente '" + bone + "' (huesos: " + all + ")");
    }
    if (!el.has("material")) err(path, "falta 'material'");
    const std::string mat = str(el.get("material"), path + ".material", r);
    std::string name = el.has("name") ? str(el.get("name"), path + ".name", r) : (el.has("id") ? el.get("id").str() : "p" + std::to_string(parts_out.size()));
    V3 pos{{0, 0, 0}}, rot{{0, 0, 0}}, size{{0, 0, 0}}, from{{0, 0, 0}}, to{{0, 0, 0}};
    const bool seg = el.has("from") || el.has("to");
    if (const Json* j = el.find("pos")) pos = vec(*j, path + ".pos", r);
    if (const Json* j = el.find("rot")) rot = vec(*j, path + ".rot", r);
    if (seg) {
      if (!el.has("from") || !el.has("to")) err(path, "'from' y 'to' van juntos");
      from = vec(el.get("from"), path + ".from", r);
      to = vec(el.get("to"), path + ".to", r);
    }
    double radius = 0, radius2 = 0, half = 0, round_ = 0, sx = 1, sz = 1;
    const bool has_r2 = el.has("radius2"), has_half = el.has("half"), has_round = el.has("round"), has_scale = el.has("scale");
    if (const Json* j = el.find("size")) size = vec(*j, path + ".size", r);
    if (const Json* j = el.find("radius")) radius = num(*j, path + ".radius", r);
    if (has_r2) radius2 = num(el.get("radius2"), path + ".radius2", r);
    if (has_half) half = num(el.get("half"), path + ".half", r);
    if (has_round) round_ = num(el.get("round"), path + ".round", r);
    if (has_scale) {
      V3 s2 = vec(el.get("scale"), path + ".scale", r, 2);
      sx = s2[0]; sz = s2[1];
    }
    // jitter sembrado (se evalúa antes del espejo: las copias son simétricas)
    if (const Json* jt = el.find("jitter")) {
      if (!jt->is_object()) err(path + ".jitter", "debe ser un objeto");
      auto amount3 = [&](const Json& j, const std::string& p) {
        V3 a{{0, 0, 0}};
        if (j.is_array()) a = vec(j, p, r);
        else { double v = num(j, p, r); a = v3(v, v, v); }
        return a;
      };
      for (const auto& m : jt->members()) {
        const std::string pp = path + ".jitter." + m.first;
        if (m.first == "pos") {
          V3 a = amount3(m.second, pp);
          const double jx = r->uniform(-1, 1), jy = r->uniform(-1, 1), jz = r->uniform(-1, 1);   // orden fijo (no depende del compilador)
          V3 d = v3(jx * a[0], jy * a[1], jz * a[2]);
          pos = pos + d; from = from + d; to = to + d;
        } else if (m.first == "rot") {
          V3 a = amount3(m.second, pp);
          const double jx = r->uniform(-1, 1), jy = r->uniform(-1, 1), jz = r->uniform(-1, 1);
          rot = rot + v3(jx * a[0], jy * a[1], jz * a[2]);
        } else if (m.first == "size") {
          const double f = 1.0 + r->uniform(-1, 1) * num(m.second, pp, r);
          for (int k = 0; k < 3; k++) size[k] *= f;
          radius *= f; radius2 *= f; half *= f;
          from = from * 1.0; to = to * 1.0;
        } else {
          err(pp, "clave de jitter desconocida (pos, rot, size)");
        }
      }
    }
    std::string mir = el.has("mirror") ? str(el.get("mirror"), path + ".mirror", r) : "";
    for (char c : mir) if (c != 'x' && c != 'y' && c != 'z') err(path + ".mirror", "debe contener solo x, y, z");
    std::string mirror_bone = el.has("mirror_bone") ? str(el.get("mirror_bone"), path + ".mirror_bone", r) : "";
    if (!mirror_bone.empty() && !bone_names.count(mirror_bone)) err(path + ".mirror_bone", "hueso inexistente '" + mirror_bone + "'");
    std::vector<char> axes;
    for (char c : mir) if (std::find(axes.begin(), axes.end(), c) == axes.end()) axes.push_back(c);
    const int ncopies = 1 << (int)axes.size();
    for (int mask = 0; mask < ncopies; mask++) {
      V3 p2 = pos, r2 = rot, f2 = from, t2 = to;
      std::string suffix;
      for (size_t a = 0; a < axes.size(); a++)
        if (mask & (1 << a)) {
          mirror_vec(p2, axes[a]); mirror_vec(f2, axes[a]); mirror_vec(t2, axes[a]); mirror_rot(r2, axes[a]);
          suffix += axes[a];
        }
      Json o = Json::object();
      o.set("name", suffix.empty() ? name : name + "_m" + suffix);
      o.set("bone", (mask && !mirror_bone.empty()) ? mirror_bone : bone);
      o.set("material", mat);
      o.set("shape", shape);
      if (seg) { o.set("from", Json::vec3(f2[0], f2[1], f2[2])); o.set("to", Json::vec3(t2[0], t2[1], t2[2])); }
      else { o.set("pos", Json::vec3(p2[0], p2[1], p2[2])); o.set("rot", Json::vec3(r2[0], r2[1], r2[2])); }
      if (shape == "ellipsoid" || shape == "box") {
        o.set("size", Json::vec3(size[0], size[1], size[2]));
        if (has_round) o.set("round", round_);
      } else {
        o.set("radius", radius);
        if (shape == "frustum") o.set("radius2", has_r2 ? radius2 : radius);
        if (!seg && (has_half || shape != "capsule")) o.set("half", has_half ? half : 0.1);
        if (shape == "capsule" && !seg) o.set("half", has_half ? half : 0.1);
        if (has_scale) { Json s = Json::array(); s.push(sx); s.push(sz); o.set("scale", s); }
      }
      parts_out.push(o);
    }
  }

  // ---- materiales
  Json materials_out() {
    Json out = Json::object();
    const Json* m = body.find("materials");
    if (!m || !m->is_object() || m->size() == 0) err("materials", "la receta necesita 'materials'");
    PCG32* r = &ctl;
    for (const auto& kv : m->members()) {
      const std::string p = "materials." + kv.first;
      auto ramp_of = [&](const Json& j, const std::string& pp) -> Json {
        if (j.is_string()) return Json(str(j, pp, r));
        if (j.is_array()) return j;
        err(pp, "la rampa debe ser un nombre, un $parámetro o una lista de colores #hex");
      };
      if (kv.second.is_object()) {
        Json o = Json::object();
        for (const auto& f : kv.second.members()) {
          if (f.first == "ramp") o.set("ramp", ramp_of(f.second, p + ".ramp"));
          else o.set(f.first, f.second);
        }
        out.set(kv.first, o);
      } else {
        out.set(kv.first, ramp_of(kv.second, p));
      }
    }
    return out;
  }
};

// Encuadre automático: extensión del asset en reposo vista desde cualquier azimut a 40 grados de elevación. Devuelve el
// 'fit' (unidades que ocupan fill*size píxeles) y la fracción vertical del frame donde cae el origen (centra el objeto).
struct AutoFit { double fit, anchor_y, xspan, zspan; };
AutoFit auto_fit(const Asset& a) {
  std::vector<BoneXf> fk = a.skeleton->fk(nullptr);
  double lo[3] = {1e30, 1e30, 1e30}, hi[3] = {-1e30, -1e30, -1e30};
  for (const Part& p : a.parts) {
    const BoneXf& b = fk[(size_t)p.bone];
    M3 Rw = mul(b.R, p.R);
    V3 c = mulv(b.R, p.t) + b.t;
    for (int ax = 0; ax < 3; ax++) {
      V3 d = v3(ax == 0, ax == 1, ax == 2);
      const double e = part_extent(p, Rw, d);
      lo[ax] = std::min(lo[ax], c[ax] - e);
      hi[ax] = std::max(hi[ax], c[ax] + e);
    }
  }
  AutoFit r{1.0, 0.84, 0.3, 0.3};
  if (lo[0] > hi[0]) return r;
  r.xspan = hi[0] - lo[0];
  r.zspan = hi[2] - lo[2];
  const double R = std::hypot(std::max(std::fabs(lo[0]), std::fabs(hi[0])), std::max(std::fabs(lo[2]), std::fabs(hi[2])));
  const double ce = std::cos(40.0 * kDegToRad), se = std::sin(40.0 * kDegToRad);
  const double top = std::max(hi[1], 0.0) * ce + R * se * 0.85, bot = -std::min(lo[1], 0.0) * ce + R * se * 0.85;
  const double total = top + bot;
  r.fit = std::max(std::max(total, 2.0 * R * 0.9), 0.1);
  // el objeto ocupa total/fit del 78 % del frame; se centra verticalmente
  const double fill = 0.78;
  const double total_frac = fill * total / r.fit;
  r.anchor_y = (1.0 - total_frac) / 2.0 + fill * top / r.fit;
  return r;
}

Json build_json(const Recipe& R, const Json& values, bool has_seed, uint64_t seed, const std::string& asset_name, bool no_anim,
                int px);

}  // namespace

// ---------------------------------------------------------------- RecipeSet
void RecipeSet::add(const Json& recipe, const std::string& source) {
  if (!recipe.is_object()) throw Error(E_ASSET, source + ": la receta debe ser un objeto JSON");
  const std::string id = recipe.get_str("id", "");
  if (id.empty()) throw Error(E_ASSET, source + ": la receta no tiene 'id'");
  if (raw_.count(id)) throw Error(E_ASSET, source + ": receta duplicada '" + id + "' (ya definida en " + src_[id] + ")");
  raw_[id] = recipe;
  src_[id] = source;
  resolved_.clear();
}
std::vector<std::string> RecipeSet::ids() const {
  std::vector<std::string> v;
  for (const auto& kv : raw_) v.push_back(kv.first);
  return v;
}
const std::string& RecipeSet::source_of(const std::string& id) const { return src_.at(id); }

const Recipe& RecipeSet::get(const std::string& id) const {
  auto it = resolved_.find(id);
  if (it != resolved_.end()) return it->second;
  auto rt = raw_.find(id);
  if (rt == raw_.end()) throw Error(E_NOTFOUND, "receta desconocida: " + id);
  if (std::find(stack_.begin(), stack_.end(), id) != stack_.end()) {
    std::string c;
    for (const auto& s : stack_) c += s + " -> ";
    throw Error(E_ASSET, src_.at(id) + ": 'extends' circular: " + c + id);
  }
  stack_.push_back(id);
  struct Pop { std::vector<std::string>& s; ~Pop() { s.pop_back(); } } pop{stack_};
  Json body = rt->second;
  if (const Json* ex = body.find("extends")) {
    if (!ex->is_string()) throw Error(E_ASSET, src_.at(id) + ":extends: debe ser un texto");
    if (!raw_.count(ex->str())) throw Error(E_ASSET, src_.at(id) + ":extends: receta base desconocida '" + ex->str() + "'");
    const Recipe& base = get(ex->str());
    Json merged = merge_recipe(base.body, body);
    merged.set("id", id);
    merged.erase("extends");
    if (!body.has("abstract")) merged.erase("abstract");   // 'abstract' no se hereda
    body = merged;
  }
  Recipe r;
  r.id = id;
  r.source = src_.at(id);
  r.label_es = body.get_str("label_es", id);
  r.category = body.get_str("category", "");
  r.is_abstract = body.has("abstract") && body.get("abstract").as_bool();
  r.weathering = !(body.has("weathering") && !body.get("weathering").as_bool());
  if (const Json* t = body.find("tags")) for (const Json& x : t->items()) r.tags.push_back(x.str());
  std::set<std::string> seen;
  if (const Json* ps = body.find("params")) {
    if (!ps->is_array()) throw Error(E_ASSET, r.source + ":params: debe ser una lista");
    for (size_t i = 0; i < ps->size(); i++) {
      ParamDef p = parse_param(ps->at(i), r.source + ":params[" + std::to_string(i) + "]");
      if (!seen.insert(p.id).second) throw Error(E_ASSET, r.source + ":params[" + std::to_string(i) + "]: parámetro duplicado '" + p.id + "'");
      r.params.push_back(p);
    }
  }
  if (r.weathering)
    for (int i = 0; i < 5; i++)
      if (!seen.count(kWeatherIds[i])) {
        ParamDef p;
        p.id = kWeatherIds[i]; p.label_es = kWeatherLabels[i]; p.type = "float"; p.group = "desgaste";
        p.min = 0; p.max = 1; p.step = 0.01; p.def = 0;
        r.params.push_back(p);
      }
  if (const Json* an = body.find("animations"))
    for (const Json& a : an->items()) r.animations.push_back(a.get_str("name", a.get_str("animator", "")));
  r.body = body;
  return resolved_[id] = r;
}

// ---------------------------------------------------------------- esquema y normalización
Json recipe_schema(const Recipe& r, const Json* defaults) {
  Json out = Json::array();
  for (const ParamDef& p : r.params) {
    Json o = Json::object();
    o.set("id", p.id);
    o.set("label_es", p.label_es);
    o.set("type", p.type);
    const bool isnum = p.type == "float" || p.type == "int";
    const bool as_int = p.type == "int";
    o.set("min", isnum ? num_json(p.min, as_int) : Json());
    o.set("max", isnum ? num_json(p.max, as_int) : Json());
    o.set("step", isnum ? num_json(p.step, as_int) : Json());
    Json d;
    if (p.type == "enum") d = Json(p.def_str);
    else if (p.type == "bool") d = Json(p.def != 0.0);
    else d = num_json(p.def, as_int);
    if (defaults && defaults->is_object() && defaults->has(p.id)) {
      Json n = recipe_normalize(r, *defaults, false);
      d = n.get(p.id);
    }
    o.set("default", d);
    Json opts = Json::array();
    for (const auto& op : p.options) {
      Json x = Json::object();
      x.set("id", op.first);
      x.set("label_es", op.second);
      opts.push(x);
    }
    o.set("options", opts);
    o.set("group", p.group);
    out.push(o);
  }
  return out;
}

Json recipe_normalize(const Recipe& r, const Json& values, bool strict) {
  if (!values.is_null() && !values.is_object()) throw Error(E_ASSET, "los parámetros deben ser un objeto");
  if (strict && values.is_object())
    for (const auto& m : values.members()) {
      bool found = false;
      for (const ParamDef& p : r.params) found |= p.id == m.first;
      if (!found) {
        std::string all;
        for (const ParamDef& p : r.params) all += (all.empty() ? "" : ", ") + p.id;
        throw Error(E_ASSET, "parámetro desconocido '" + m.first + "' en la receta " + r.id + " (hay: " + all + ")");
      }
    }
  Json out = Json::object();
  for (const ParamDef& p : r.params) {
    const Json* v = values.is_object() ? values.find(p.id) : nullptr;
    if (p.type == "enum") {
      std::string s = p.def_str;
      if (v && v->is_string()) {
        bool ok = false;
        for (auto& o : p.options) ok |= o.first == v->str();
        if (ok) s = v->str();
        else if (strict) throw Error(E_ASSET, "parámetro '" + p.id + "': opción inválida '" + v->str() + "'");
      } else if (v && strict) throw Error(E_ASSET, "parámetro '" + p.id + "': se esperaba un texto");
      out.set(p.id, s);
    } else if (p.type == "bool") {
      out.set(p.id, v ? Json(v->as_bool()) : Json(p.def != 0.0));
    } else {
      double x = p.def;
      if (v) {
        if (!v->is_num()) { if (strict) throw Error(E_ASSET, "parámetro '" + p.id + "': se esperaba un número"); }
        else x = v->num();
      }
      if (!std::isfinite(x)) x = p.def;
      x = std::min(std::max(x, p.min), p.max);
      if (p.type == "int") x = std::nearbyint(x);
      out.set(p.id, num_json(x, p.type == "int"));
    }
  }
  return out;
}

// ---------------------------------------------------------------- construcción
namespace {

struct CrackSpec { std::string name; int frames; double max, damage; };

Json eval_animations(Builder& B, const Json& list, Json& stage_assets, const Recipe& R, const Json& values, bool has_seed,
                     uint64_t seed, std::vector<CrackSpec>& cracks, int px_) {
  Json clips = Json::array();
  if (!list.is_array()) B.err("animations", "debe ser una lista");
  std::set<std::string> names;
  for (size_t i = 0; i < list.size(); i++) {
    const Json& a = list.at(i);
    const std::string path = "animations[" + std::to_string(i) + "]";
    if (!a.is_object()) B.err(path, "la animación debe ser un objeto");
    PCG32* r = &B.ctl;
    if (const Json* c = a.find("if")) if (!B.truthy(*c, path + ".if", r)) continue;
    const std::string kind = a.get_str("animator", "");
    const AnimDef* def = find_anim_def(kind);
    if (!def) {
      std::string all;
      for (const AnimDef& d : anim_defs()) all += (all.empty() ? "" : ", ") + std::string(d.name);
      B.err(path + ".animator", "animador desconocido '" + kind + "' (hay: " + all + ")");
    }
    const std::string name = a.get_str("name", kind);
    if (!names.insert(name).second && !def->free_form) B.err(path + ".name", "animación duplicada '" + name + "'");
    Json c = Json::object();
    c.set("name", name);
    c.set("animator", kind);
    const double frames = a.has("frames") ? B.num(a.get("frames"), path + ".frames", r) : def->frames;
    const int N = (int)std::min(64.0, std::max(1.0, std::nearbyint(frames)));
    c.set("frames", N);
    if (a.has("fps")) c.set("fps", B.num(a.get("fps"), path + ".fps", r)); else c.set("fps", def->fps);
    if (a.has("loop")) c.set("loop", B.truthy(a.get("loop"), path + ".loop", r));
    c.set("seed", Json::uint(seed * 2654435761ULL + fnv1a64(name) % 100000));
    Json params = Json::object();
    const Json* pj = a.find("params");
    if (pj && !pj->is_object()) B.err(path + ".params", "debe ser un objeto");
    if (def->free_form) {
      std::function<Json(const Json&, const std::string&)> conv = [&](const Json& j, const std::string& p) -> Json {
        if (j.is_string()) return Json(B.str(j, p, r));
        if (j.is_array()) { Json o = Json::array(); for (size_t k = 0; k < j.size(); k++) o.push(conv(j.at(k), p + "[" + std::to_string(k) + "]")); return o; }
        if (j.is_object()) { Json o = Json::object(); for (const auto& m : j.members()) o.set(m.first, conv(m.second, p + "." + m.first)); return o; }
        return j;
      };
      if (pj) params = conv(*pj, path + ".params");
    } else if (pj) {
      for (const auto& m : pj->members()) {
        const AnimParamDef* pd = nullptr;
        for (const AnimParamDef& d : def->params) if (m.first == d.key) pd = &d;
        const std::string pp = path + ".params." + m.first;
        if (!pd) {
          std::string all;
          for (const AnimParamDef& d : def->params) all += (all.empty() ? "" : ", ") + std::string(d.key);
          B.err(pp, "parámetro desconocido para '" + kind + "' (hay: " + (all.empty() ? "ninguno" : all) + ")");
        }
        if (pd->kind == 'n') params.set(m.first, B.num(m.second, pp, r));
        else if (pd->kind == 'b') params.set(m.first, B.truthy(m.second, pp, r));
        else if (pd->kind == 's') params.set(m.first, B.str(m.second, pp, r));
        else {
          Json l = Json::array();
          if (m.second.is_string()) l.push(B.str(m.second, pp, r));
          else for (size_t k = 0; k < m.second.size(); k++) l.push(B.str(m.second.at(k), pp + "[" + std::to_string(k) + "]", r));
          params.set(m.first, l);
        }
      }
    }
    c.set("params", params);
    clips.push(c);
    // etapas: assets alternativos por frame
    if (kind == "stages") {
      const Json* pn = params.find("param");
      if (!pn) B.err(path + ".params.param", "stages necesita 'param' (id de un parámetro de la receta)");
      bool found = false;
      for (const ParamDef& p : R.params) found |= p.id == pn->str() && (p.type == "float" || p.type == "int");
      if (!found) B.err(path + ".params.param", "'" + pn->str() + "' no es un parámetro numérico de la receta");
      const double from = params.get_num("from", 0.0), to = params.get_num("to", 1.0);
      Json v = values;
      Json arr = Json::array();
      for (int k = 0; k < N; k++) {
        v.set(pn->str(), from + (to - from) * (N > 1 ? (double)k / (N - 1) : 1.0));
        arr.push(build_json(R, v, has_seed, seed, "stage", true, px_));
      }
      stage_assets.set(name, arr);
    } else if (kind == "crack") {
      cracks.push_back({name, N, params.get_num("max", 1.0), params.has("damage") ? params.get_num("damage", 0.0) : -1.0});
    }
  }
  return clips;
}

Json build_json(const Recipe& R, const Json& values_in, bool has_seed, uint64_t seed, const std::string& asset_name, bool no_anim,
                int px) {
  const Json values = recipe_normalize(R, values_in, false);
  Builder B(R, has_seed ? seed : 0, has_seed, no_anim);
  const Json& body = R.body;
  // parámetros -> entorno
  for (const ParamDef& p : R.params) {
    const Json& v = values.get(p.id);
    if (p.type == "enum") {
      double idx = 0;
      for (size_t i = 0; i < p.options.size(); i++) if (p.options[i].first == v.str()) idx = (double)i;
      B.env.set_str(p.id, v.str(), idx);
    } else if (p.type == "bool") {
      B.env.set_num(p.id, v.as_bool() ? 1.0 : 0.0);
    } else {
      B.env.set_num(p.id, v.num());
    }
  }
  B.env.set_num("px", px);
  B.env.set_num("seed", (double)(has_seed ? seed % 100000 : 0));
  // vars
  if (const Json* vs = body.find("vars")) {
    if (!vs->is_object()) B.err("vars", "debe ser un objeto");
    PCG32 vr(B.seed, fnv1a64("vars:" + R.id));
    for (const auto& m : vs->members()) B.env.set_num(m.first, B.num(m.second, "vars." + m.first, &vr));
  }
  // huesos
  const Json* bj = body.find("bones");
  if (!bj || !bj->is_object() || bj->size() == 0) B.err("bones", "la receta necesita 'bones' (al menos 'root')");
  for (const auto& m : bj->members()) B.emit_bone(m.first, m.second, "bones." + m.first);
  // partes
  if (!body.has("parts")) B.err("parts", "la receta necesita 'parts'");
  B.emit_parts(body.get("parts"), "parts");
  if (B.parts_out.size() == 0) B.err("parts", "la receta no genera ninguna parte");
  Json asset = Json::object();
  asset.set("name", asset_name.empty() ? R.id : asset_name);
  asset.set("fit", 1.0);
  asset.set("bones", B.bones_out);
  asset.set("parts", B.parts_out);
  asset.set("materials", B.materials_out());
  PCG32* cr = &B.ctl;
  // desgaste
  {
    Json w = Json::object();
    if (const Json* wj = body.find("weather"))
      for (const auto& m : wj->members()) {
        if (m.first == "moss_ramp" || m.first == "dirt_ramp") w.set(m.first, B.str(m.second, "weather." + m.first, cr));
        else w.set(m.first, B.num(m.second, "weather." + m.first, cr));
      }
    bool any = false;
    for (int i = 0; i < 5; i++)
      if (values.has(kWeatherIds[i])) {
        const double v = values.get(kWeatherIds[i]).num();
        w.set(kWeatherIds[i], v);
        any |= v > 0;
      }
    for (int i = 0; i < 5; i++) any |= w.get_num(kWeatherIds[i], 0.0) > 0;
    w.set("seed", Json::uint((has_seed ? seed : 0) * 2654435761ULL % 4294967296ULL));
    if (any || !no_anim) asset.set("weather", w);
  }
  // icono
  if (const Json* ic = body.find("icon")) {
    if (ic->has("roll")) asset.set("icon_roll", B.num(ic->get("roll"), "icon.roll", cr));
    if (ic->has("yaw")) asset.set("icon_yaw", B.num(ic->get("yaw"), "icon.yaw", cr));
  }
  // sombra / encuadre
  bool auto_shadow = true;
  if (const Json* sj = body.find("shadow")) {
    Json s = Json::object();
    for (const auto& m : sj->members()) {
      if (m.first == "off") {
        V3 o = B.vec(m.second, "shadow.off", cr, 2);
        Json a = Json::array(); a.push(o[0]); a.push(o[1]);
        s.set("off", a);
      } else s.set(m.first, B.num(m.second, "shadow." + m.first, cr));
    }
    asset.set("shadow", s);
    auto_shadow = false;
  }
  bool auto_f = true;
  if (const Json* fj = body.find("fit")) {
    if (!(fj->is_string() && fj->str() == "auto")) { asset.set("fit", B.num(*fj, "fit", cr)); auto_f = false; }
  }
  // animaciones
  Json stage_assets = Json::object();
  Json animator = Json::object();
  std::vector<CrackSpec> cracks;
  if (!no_anim && body.has("animations") && body.get("animations").size() > 0) {
    animator.set("type", "recipe");
    animator.set("clips", eval_animations(B, body.get("animations"), stage_assets, R, values, has_seed, B.seed, cracks, px));
  } else {
    animator.set("type", "static");
  }
  // encuadre y sombra automáticos
  {
    Asset tmp(asset);
    const AutoFit af = auto_fit(tmp);
    const double xs = af.xspan, zs = af.zspan;
    if (auto_f) { asset.set("fit", af.fit); asset.set("anchor_y", af.anchor_y); }
    if (auto_shadow) {
      Json s = Json::object();
      s.set("rx", std::max(0.06, 0.4 * xs));
      s.set("rz", std::max(0.06, 0.4 * zs));
      asset.set("shadow", s);
    }
  }
  asset.set("animator", animator);
  for (const CrackSpec& cs : cracks) {   // etapas de grietas: el asset final con 'cracks' creciente
    Json arr = Json::array();
    const Json w0 = asset.has("weather") ? asset.get("weather") : Json::object();
    const double c0 = w0.get_num("cracks", 0.0), d0 = w0.get_num("damage", 0.0);
    const double dm = cs.damage < 0 ? d0 : cs.damage;
    for (int k = 0; k < cs.frames; k++) {
      const double t = cs.frames > 1 ? (double)k / (cs.frames - 1) : 1.0;
      Json st = asset;
      Json w = w0;
      w.set("cracks", std::max(c0, c0 + (cs.max - c0) * t));
      w.set("damage", std::max(d0, d0 + (dm - d0) * t));
      st.set("weather", w);
      Json an = Json::object();
      an.set("type", "static");
      st.set("animator", an);
      arr.push(st);
    }
    stage_assets.set(cs.name, arr);
  }
  if (stage_assets.size() > 0) {
    // las etapas heredan el encuadre y la sombra finales (mismo ppu para todos los frames)
    Json sa = Json::object();
    double maxfit = asset.get_num("fit", 1.0);
    if (auto_f)
      for (const auto& m : stage_assets.members())
        for (const Json& st : m.second.items()) maxfit = std::max(maxfit, st.get_num("fit", 1.0));
    asset.set("fit", maxfit);
    for (const auto& m : stage_assets.members()) {
      Json arr = Json::array();
      for (const Json& st : m.second.items()) {
        Json s2 = st;
        s2.erase("stage_assets");
        s2.set("fit", maxfit);
        if (asset.has("anchor_y")) s2.set("anchor_y", asset.get("anchor_y"));
        if (asset.has("shadow")) s2.set("shadow", asset.get("shadow"));
        if (asset.has("icon_roll")) s2.set("icon_roll", asset.get("icon_roll"));
        if (asset.has("icon_yaw")) s2.set("icon_yaw", asset.get("icon_yaw"));
        Json an = Json::object();
        an.set("type", "static");
        s2.set("animator", an);
        arr.push(s2);
      }
      sa.set(m.first, arr);
    }
    asset.set("stage_assets", sa);
  }
  return asset;
}

}  // namespace

Json recipe_build(const Recipe& r, const Json& values, bool has_seed, uint64_t seed, const std::string& asset_name, int px) {
  return build_json(r, values, has_seed, seed, asset_name, false, px);
}

}  // namespace pm
