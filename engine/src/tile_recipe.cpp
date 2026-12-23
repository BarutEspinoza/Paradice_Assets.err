// © 2026 Byleem Codex.
// Recetas de tile: carga desde JSON (con extends), parámetros, expresiones y render de texturas.
#include <algorithm>
#include <cmath>
#include <filesystem>
#include <fstream>
#include <sstream>
#include "tiles_int.hpp"

namespace pm {

namespace fs = std::filesystem;

namespace {
std::string read_text(const std::string& p) {
  std::ifstream f(p, std::ios::binary);
  if (!f) throw Error(E_IO, "no se pudo leer " + p);
  std::stringstream ss;
  ss << f.rdbuf();
  return ss.str();
}
std::string slashes(std::string s) {
  std::replace(s.begin(), s.end(), '\\', '/');
  return s;
}
Json parse_or_throw(const std::string& text, const std::string& source) {
  Json j;
  std::string err;
  if (!Json::parse(text.data(), text.size(), j, err)) throw Error(E_PARSE, source + ": " + err);
  return j;
}

Json merge_params(const Json& base, const Json& child) {
  Json out = base;
  for (const Json& p : child.items()) {
    const std::string id = p.get_str("id", "");
    bool done = false;
    for (size_t i = 0; i < out.size(); i++)
      if (out.at(i).get_str("id", "") == id) { out.at(i) = p; done = true; break; }
    if (!done) out.push(p);
  }
  return out;
}
Json merge_obj(const Json& base, const Json& child, int depth) {
  Json out = base;
  for (const auto& m : child.members()) {
    const Json* b = out.find(m.first);
    if (m.first == "params" && b && b->is_array() && m.second.is_array()) out.set(m.first, merge_params(*b, m.second));
    else if (b && b->is_object() && m.second.is_object() && depth < 3 && m.first != "options") out.set(m.first, merge_obj(*b, m.second, depth + 1));
    else out.set(m.first, m.second);
  }
  return out;
}

TileParam parse_param(const Json& j, const std::string& where) {
  TileParam p;
  p.id = j.get_str("id", "");
  if (p.id.empty()) throw Error(E_ASSET, where + ": parámetro sin 'id'");
  p.label_es = j.get_str("label_es", p.id);
  p.type = j.get_str("type", "float");
  p.group = j.get_str("group", "");
  if (p.type == "float" || p.type == "int") {
    p.min = j.get_num("min", 0); p.max = j.get_num("max", 1); p.step = j.get_num("step", p.type == "int" ? 1 : 0.01);
    p.def = j.get_num("default", p.min);
    if (p.max < p.min) throw Error(E_ASSET, where + ": max < min");
  } else if (p.type == "bool") {
    p.def = j.has("default") && j.get("default").as_bool() ? 1 : 0;
  } else if (p.type == "enum") {
    if (j.has("options_ramps")) {
      for (const Json& r : j.get("options_ramps").items()) p.options.emplace_back(r.str(), r.str());
    } else if (j.has("options")) {
      for (const Json& o : j.get("options").items()) {
        if (o.is_string()) p.options.emplace_back(o.str(), o.str());
        else p.options.emplace_back(o.get_str("id", ""), o.get_str("label_es", o.get_str("id", "")));
      }
    }
    if (p.options.empty()) throw Error(E_ASSET, where + "." + p.id + ": enum sin opciones");
    p.def_str = j.get_str("default", p.options[0].first);
    bool ok = false;
    for (const auto& o : p.options) ok = ok || o.first == p.def_str;
    if (!ok) throw Error(E_ASSET, where + "." + p.id + ": el valor por defecto no está en las opciones");
  } else {
    throw Error(E_ASSET, where + "." + p.id + ": tipo desconocido '" + p.type + "' (float, int, bool, enum)");
  }
  return p;
}
const char* kWeatherIds[5] = {"age", "moss", "dirt", "cracks", "damage"};
const char* kWeatherLabels[5] = {"Edad", "Musgo", "Suciedad", "Grietas", "Daño"};
}  // namespace

// ---------------------------------------------------------------- carga
void TileCatalog::add_recipes_json(const std::string& text, const std::string& source, const std::string& default_category) {
  Json j = parse_or_throw(text, source);
  std::vector<Json> list;
  if (j.is_array()) list = j.items();
  else list.push_back(j);
  // 'extends' puede apuntar a recetas del mismo archivo declaradas después: se resuelve tras registrar todo
  for (Json& r : list) {
    if (!r.is_object()) throw Error(E_ASSET, source + ": cada receta debe ser un objeto");
    const std::string id = r.get_str("id", "");
    if (id.empty()) throw Error(E_ASSET, source + ": receta sin 'id'");
    if (recipes.count(id)) throw Error(E_ASSET, source + ": id de receta duplicado '" + id + "' (ya definido en " + recipes[id].source + ")");
    TileRecipe tr;
    tr.id = id;
    tr.source = source;
    tr.category = r.get_str("category", default_category);
    tr.body = r;
    recipes[id] = tr;
    recipe_order.push_back(id);
    entries_ready = false;
  }
}

void TileCatalog::load_dir(const std::string& root) {
  const fs::path base(root);
  if (!fs::is_directory(base)) throw Error(E_IO, "no es un directorio: " + root);
  auto scan = [&](const char* sub, int what) {   // 0 biomas, 1 recetas, 2 entradas de tile
    const fs::path dir = base / sub;
    if (!fs::is_directory(dir)) return;
    std::vector<fs::path> files;
    for (const auto& it : fs::recursive_directory_iterator(dir))
      if (it.is_regular_file() && it.path().extension() == ".json") files.push_back(it.path());
    std::sort(files.begin(), files.end());
    for (const fs::path& f : files) {
      const std::string rel = slashes(fs::relative(f, base).string());
      std::string cat = slashes(fs::relative(f.parent_path(), dir).string());
      if (cat == ".") cat = "";
      if (what == 1) add_recipes_json(read_text(f.string()), rel, cat);
      else if (what == 2) add_entries_json(read_text(f.string()), rel, cat, true);
      else add_biomes_json(read_text(f.string()), rel);
    }
  };
  scan("tiles", 1);
  scan("tile_entries", 2);
  scan("biomes", 0);
}

const TileRecipe& TileCatalog::recipe(const std::string& id) const {
  auto it = recipes.find(id);
  if (it == recipes.end()) throw Error(E_NOTFOUND, "receta de tile desconocida: " + id);
  const TileRecipe& r0 = it->second;
  if (r0.resolved) return r0;
  // resolución de extends
  std::vector<std::string> chain;
  std::function<Json(const std::string&)> resolve = [&](const std::string& rid) -> Json {
    for (const auto& c : chain) if (c == rid) throw Error(E_ASSET, recipes.at(id).source + ": ciclo en 'extends' (" + rid + ")");
    chain.push_back(rid);
    auto jt = recipes.find(rid);
    if (jt == recipes.end()) throw Error(E_ASSET, recipes.at(id).source + ": 'extends' apunta a una receta inexistente: " + rid);
    Json body = jt->second.body;
    if (body.has("extends")) {
      Json base = resolve(body.get("extends").str());
      body.erase("extends");
      body = merge_obj(base, body, 0);
    }
    chain.pop_back();
    return body;
  };
  Json body = resolve(id);
  TileRecipe& R = recipes[id];
  R.body = body;
  R.label_es = body.get_str("label_es", id);
  R.kind = body.has("wall") ? "wall" : body.get_str("kind", "tile");
  if (!body.has("wall") && !body.has("kind") && body.has("gen") && body.get("gen").is_object() && body.get("gen").get_str("type", "") == "rails") R.kind = "rails";
  R.tags.clear();
  if (body.has("tags")) for (const Json& t : body.get("tags").items()) R.tags.push_back(t.str());
  if (body.has("category")) R.category = body.get("category").str();
  R.params.clear();
  if (body.has("params")) for (const Json& p : body.get("params").items()) R.params.push_back(parse_param(p, R.source + ":" + id + ".params"));
  const Json* wj = body.find("weather");
  for (int i = 0; i < 5; i++) {
    bool have = false;
    for (const auto& p : R.params) have = have || p.id == kWeatherIds[i];
    if (have) continue;
    TileParam p;
    p.id = kWeatherIds[i]; p.label_es = kWeatherLabels[i]; p.type = "float"; p.group = "desgaste"; p.min = 0; p.max = 1; p.step = 0.01;
    p.def = wj && wj->is_object() ? wj->get_num(kWeatherIds[i], 0) : 0;
    R.params.push_back(p);
  }
  R.frames = 1;
  R.fps = 6;
  if (body.has("animation")) {
    R.frames = std::max(1, std::min(16, (int)body.get("animation").get_num("frames", 6)));
    R.fps = body.get("animation").get_num("fps", 6);
  }
  const Json* g = body.find("gen");
  if (R.kind != "feature") {
    if (!g || !g->is_object()) throw Error(E_ASSET, R.source + ":" + id + ": falta el objeto 'gen'");
    const GenDef* gd = find_gen(g->get_str("type", ""));
    R.overlay = gd && gd->overlay;
    if (gd && gd->animated && R.frames == 1 && !body.has("animation")) R.frames = 6;
  }
  R.resolved = true;
  return R;
}

// ---------------------------------------------------------------- parámetros
Json TileCatalog::schema(const std::string& id) const {
  const TileRecipe& R = recipe(id);
  Json out = Json::array();
  for (const TileParam& p : R.params) {
    Json o = Json::object();
    o.set("id", p.id); o.set("label_es", p.label_es); o.set("type", p.type);
    if (p.type == "float" || p.type == "int") {
      if (p.type == "int") { o.set("min", (int64_t)p.min); o.set("max", (int64_t)p.max); o.set("step", (int64_t)p.step); o.set("default", (int64_t)std::llround(p.def)); }
      else { o.set("min", p.min); o.set("max", p.max); o.set("step", p.step); o.set("default", p.def); }
    } else if (p.type == "bool") {
      o.set("default", p.def != 0);
    } else {
      Json opts = Json::array();
      for (const auto& op : p.options) { Json oo = Json::object(); oo.set("id", op.first); oo.set("label_es", op.second); opts.push(oo); }
      o.set("options", opts);
      o.set("default", p.def_str);
    }
    if (!p.group.empty()) o.set("group", p.group);
    out.push(o);
  }
  return out;
}

Json TileCatalog::normalize(const std::string& id, const Json& values) const {
  const TileRecipe& R = recipe(id);
  Json out = Json::object();
  if (!values.is_null() && !values.is_object()) throw Error(E_ASSET, id + ": los parámetros deben ser un objeto JSON");
  for (const TileParam& p : R.params) {
    const Json* v = values.is_object() ? values.find(p.id) : nullptr;
    if (p.type == "float" || p.type == "int") {
      double x = p.def;
      if (v) {
        if (!v->is_num()) throw Error(E_ASSET, id + "." + p.id + ": se esperaba un número");
        x = v->num();
      }
      x = std::max(p.min, std::min(p.max, x));
      if (p.type == "int") out.set(p.id, Json((int64_t)std::llround(x)));
      else out.set(p.id, Json(x));
    } else if (p.type == "bool") {
      out.set(p.id, Json(v ? v->as_bool() : p.def != 0));
    } else {
      std::string s = p.def_str;
      if (v) {
        if (!v->is_string()) throw Error(E_ASSET, id + "." + p.id + ": se esperaba texto");
        bool ok = false;
        for (const auto& o : p.options) ok = ok || o.first == v->str();
        if (!ok) throw Error(E_ASSET, id + "." + p.id + ": opción desconocida '" + v->str() + "'");
        s = v->str();
      }
      out.set(p.id, Json(s));
    }
  }
  if (values.is_object())
    for (const auto& m : values.members()) {
      bool known = false;
      for (const TileParam& p : R.params) known = known || p.id == m.first;
      if (!known) throw Error(E_ASSET, id + ": parámetro desconocido '" + m.first + "'");
    }
  return out;
}

Json TileCatalog::list_json(const std::string& category) const {
  Json out = Json::array();
  for (const std::string& id : recipe_order) {
    const TileRecipe& R = recipe(id);
    if (!category.empty() && R.category != category && R.category.compare(0, category.size() + 1, category + "/") != 0) continue;
    Json o = Json::object();
    o.set("id", id); o.set("label_es", R.label_es); o.set("category", R.category); o.set("kind", R.kind);
    Json tg = Json::array();
    for (const auto& t : R.tags) tg.push(t);
    o.set("tags", tg);
    o.set("frames", R.frames);
    out.push(o);
  }
  return out;
}

// ---------------------------------------------------------------- entorno de expresiones
void tile_build_env(const TileRecipe& R, const Json& values, uint64_t seed, int px, EnvHolder& H) {
  H.env.set_num("px", px);
  H.env.set_num("seed", (double)(seed % 1000003ULL));
  for (const TileParam& p : R.params) {
    const Json& v = values.get(p.id);
    if (p.type == "enum") {
      double idx = 0;
      for (size_t k = 0; k < p.options.size(); k++) if (p.options[k].first == v.str()) idx = (double)k;
      H.env.set_str(p.id, v.str(), idx);
    } else {
      H.env.set_num(p.id, v.is_bool() ? (v.as_bool() ? 1.0 : 0.0) : v.num());
    }
  }
  if (R.body.has("vars")) {
    for (const auto& m : R.body.get("vars").members()) {
      double val = 0;
      if (m.second.is_num()) val = m.second.num();
      else if (m.second.is_bool()) val = m.second.as_bool() ? 1 : 0;
      else if (m.second.is_string()) {
        try { val = H.cache.get(m.second.str()).eval_num(H.env, &H.rng); }
        catch (const Error& e) { throw Error(e.code, R.source + ":" + R.id + ".vars." + m.first + ": " + e.what()); }
      } else throw Error(E_ASSET, R.source + ":" + R.id + ".vars." + m.first + ": valor no válido");
      H.env.set_num(m.first, val);
    }
  }
}

TileWeather weather_from(const Json& values) {
  TileWeather w;
  w.age = values.get_num("age", 0); w.moss = values.get_num("moss", 0); w.dirt = values.get_num("dirt", 0);
  w.cracks = values.get_num("cracks", 0); w.damage = values.get_num("damage", 0);
  return w;
}

TileOut TileCatalog::render(const std::string& id, const Json& overrides, uint64_t seed, int px, int ox, int oy, double t_offset) const {
  if (!tile_px_ok(px)) throw Error(E_ARG, "el tamaño de tile debe ser 16, 24, 32 o 64");
  const TileStyleScope style(pixel);
  const TileRecipe& R = recipe(id);
  if (R.kind == "feature") throw Error(E_ASSET, id + ": las recetas 'feature' no son texturas");
  const Json values = normalize(id, overrides);
  TileOut out;
  out.px = px;
  out.fps = R.fps;
  const uint32_t ns = (uint32_t)(fnv1a64(id) ^ ((seed * 0x9E3779B97F4A7C15ULL) >> 32));
  const Json* wr = R.body.find("weather_ramps");
  std::set<Rgb> pal;
  for (int fr = 0; fr < R.frames; fr++) {
    EnvHolder H(seed, id);
    tile_build_env(R, values, seed, px, H);
    RampSet rs;
    const double t = (double)fr / R.frames + t_offset;
    Field f = make_field(R.body.get("gen"), H.env, H.cache, H.rng, rs, px, 1, 1, ns, t, fr, R.frames, ox, oy, weather_from(values),
                         wr ? *wr : Json(), R.source + ":" + id + ".gen");
    double dither = 0;
    if (R.body.has("dither") && !tile_style_pixel()) dither = R.body.get_num("dither", 0);
    out.frames.push_back(resolve_field(f, rs, ox, oy, dither));
    for (const Rgb& c : rs.palette()) pal.insert(c);
  }
  out.palette.assign(pal.begin(), pal.end());
  return out;
}

TileOut TileCatalog::render_super(const std::string& id, const Json& overrides, uint64_t seed, int px, int period) const {
  const TileStyleScope style(pixel);
  const TileRecipe& R = recipe(id);
  if (R.kind == "feature") throw Error(E_ASSET, id + ": las recetas 'feature' no son texturas");
  const Json values = normalize(id, overrides);
  TileOut out;
  out.px = px;
  out.fps = R.fps;
  const uint32_t ns = tile_noise_seed(id, seed);
  const Json* wr = R.body.find("weather_ramps");
  std::set<Rgb> pal;
  for (int fr = 0; fr < R.frames; fr++) {
    EnvHolder H(seed, id);
    tile_build_env(R, values, seed, px, H);
    RampSet rs;
    Field f = make_field(R.body.get("gen"), H.env, H.cache, H.rng, rs, px, period, period, ns, (double)fr / R.frames, fr, R.frames, 0, 0,
                         weather_from(values), wr ? *wr : Json(), R.source + ":" + id + ".gen", 0, true);
    double dither = 0;
    if (R.body.has("dither") && !tile_style_pixel()) dither = R.body.get_num("dither", 0);
    out.frames.push_back(resolve_field(f, rs, 0, 0, dither));
    for (const Rgb& c : rs.palette()) pal.insert(c);
  }
  out.palette.assign(pal.begin(), pal.end());
  return out;
}

}  // namespace pm
