// © 2026 Byleem Codex.
// Entradas de tile: presets con nombre (catalog/tile_entries/<categoría>/*.json) de recetas de tile, muros, ornamentos de muro y
// parejas de autotile, con variación sembrada; hojas de contacto etiquetadas y validación paralela de todo el catálogo.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>
#include <mutex>
#include "tiles_int.hpp"

namespace pm {

namespace {

const char* kEntryKeys[] = {"id", "label_es", "recipe", "params", "variation", "tags", "kind", "category", "gen", "wall", "animation",
                            "height", "feature", "pair", "style", "spec", "trim_ramp", "trim2_ramp", "mode", "seed", "note", "description"};
const char* kKinds[] = {"floor", "liquid", "wall", "feature", "pair", "rock", "roof", "cliff", "stairs", "bridge", "fence",
                        "hedge", "farmland", "rail", "decal", "road", "tile"};

bool valid_id(const std::string& s) {
  if (s.empty() || s.size() > 96) return false;
  bool prev_dot = true;
  for (char c : s) {
    const bool ok = (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_';
    if (c == '.') {
      if (prev_dot) return false;
      prev_dot = true;
      continue;
    }
    if (!ok) return false;
    prev_dot = false;
  }
  return !prev_dot;
}

std::string join_list(const char* const* v, size_t n) {
  std::string o;
  for (size_t i = 0; i < n; i++) o += (i ? ", " : "") + std::string(v[i]);
  return o;
}

TileEntry parse_entry(const Json& j, const std::string& source, size_t index, const std::string& default_category) {
  TileEntry e;
  e.source = source;
  const std::string id0 = j.is_object() ? j.get_str("id", "") : "";
  const std::string where = source + ":" + (id0.empty() ? "[" + std::to_string(index) + "]" : id0);
  if (!j.is_object()) throw Error(E_ASSET, where + ": cada entrada debe ser un objeto");
  for (const auto& m : j.members()) {
    bool ok = false;
    for (const char* k : kEntryKeys) ok = ok || m.first == k;
    if (!ok) throw Error(E_ASSET, where + "." + m.first + ": clave desconocida (válidas: " + join_list(kEntryKeys, sizeof kEntryKeys / sizeof *kEntryKeys) + ")");
  }
  e.id = id0;
  if (!valid_id(e.id)) throw Error(E_ASSET, where + ".id: obligatorio, solo a-z 0-9 _ y puntos (p. ej. suelo.empedrado_viejo_musgo)");
  e.label_es = j.get_str("label_es", "");
  if (e.label_es.empty()) throw Error(E_ASSET, where + ".label_es: obligatorio (nombre en español)");
  e.category = j.get_str("category", default_category);
  e.recipe = j.get_str("recipe", "");
  e.note = j.get_str("note", j.get_str("description", ""));
  if (j.has("tags")) {
    if (!j.get("tags").is_array()) throw Error(E_ASSET, where + ".tags: debe ser una lista de textos");
    for (const Json& t : j.get("tags").items()) {
      if (!t.is_string()) throw Error(E_ASSET, where + ".tags: debe ser una lista de textos");
      e.tags.push_back(t.str());
    }
  }
  if (j.has("params")) {
    if (!j.get("params").is_object()) throw Error(E_ASSET, where + ".params: debe ser un objeto {parámetro: valor}");
    e.params = j.get("params");
  }
  if (j.has("variation")) {
    if (!j.get("variation").is_object()) throw Error(E_ASSET, where + ".variation: debe ser un objeto {parámetro: [min,max] | [opciones]}");
    e.variation = j.get("variation");
  }
  for (const char* k : {"gen", "wall", "animation"})
    if (j.has(k)) {
      if (!j.get(k).is_object()) throw Error(E_ASSET, where + "." + k + ": debe ser un objeto");
      e.overrides.set(k, j.get(k));
    }
  e.height = (int)j.get_num("height", 0);
  if (e.height < 0 || e.height > 3) throw Error(E_ASSET, where + ".height: debe estar entre 1 y 3");
  e.feature = j.get_str("feature", "");
  e.style = j.get_str("style", "");
  if (j.has("spec")) {
    if (!j.get("spec").is_object()) throw Error(E_ASSET, where + ".spec: debe ser un objeto");
    e.spec = j.get("spec");
  }
  for (const char* k : {"trim_ramp", "trim2_ramp", "mode"})
    if (j.has(k)) e.spec.set(k, j.get(k));
  if (j.has("pair")) {
    const Json& p = j.get("pair");
    if (!p.is_array() || p.size() != 2 || !p.at(0).is_string() || !p.at(1).is_string())
      throw Error(E_ASSET, where + ".pair: debe ser [entradaA, entradaB] (B puede ser \"none\")");
    e.pair = {p.at(0).str(), p.at(1).str()};
    if (!e.recipe.empty()) throw Error(E_ASSET, where + ": una pareja no lleva 'recipe'");
  } else if (e.recipe.empty()) {
    throw Error(E_ASSET, where + ".recipe: obligatorio (id de una receta de tile, o 'pair' para una pareja de autotile)");
  }
  if (!e.pair.empty() && (j.has("params") || j.has("variation") || j.has("gen") || j.has("wall") || j.has("animation") || j.has("feature") || j.has("height")))
    throw Error(E_ASSET, where + ": una pareja solo admite pair, style, spec, trim_ramp, trim2_ramp y mode");
  if (e.pair.empty() && (j.has("style") || j.has("spec") || j.has("trim_ramp") || j.has("trim2_ramp") || j.has("mode")))
    throw Error(E_ASSET, where + ": style/spec/trim_ramp/mode solo valen en parejas ('pair')");
  if (j.has("seed")) {
    if (!j.get("seed").is_num()) throw Error(E_ASSET, where + ".seed: debe ser un entero");
    e.has_seed = true;
    e.seed = (uint64_t)j.get("seed").as_int();
  }
  e.kind = j.get_str("kind", "");
  if (!e.kind.empty()) {
    bool ok = false;
    for (const char* k : kKinds) ok = ok || e.kind == k;
    if (!ok) throw Error(E_ASSET, where + ".kind: tipo desconocido '" + e.kind + "' (válidos: " + join_list(kKinds, sizeof kKinds / sizeof *kKinds) + ")");
  }
  return e;
}

uint64_t entry_gen_seed(const TileEntry& e, uint64_t seed) {
  return seed * 7919ULL + (e.has_seed ? e.seed : fnv1a64("tile-entry:" + e.id) % 1000003ULL);
}

bool is_num_param(const TileParam& p) { return p.type == "float" || p.type == "int"; }

// Aplica la variación sembrada de la entrada sobre 'ov'.
void apply_variation(const TileEntry& e, const TileRecipe& R, uint64_t seed, Json& ov) {
  if (e.variation.size() == 0) return;
  PCG32 rng(seed, fnv1a64("tile-entry-variation:" + e.id) + (e.has_seed ? e.seed : 0));
  for (const auto& m : e.variation.members()) {
    const TileParam* P = nullptr;
    for (const TileParam& p : R.params) if (p.id == m.first) P = &p;
    const std::string where = e.source + ":" + e.id + ".variation." + m.first;
    if (!P) throw Error(E_ASSET, where + ": parámetro desconocido en la receta '" + e.recipe + "'");
    const Json& v = m.second;
    if (!v.is_array() || v.size() < 2) throw Error(E_ASSET, where + ": debe ser [min,max] o una lista de opciones");
    if (is_num_param(*P)) {
      for (const Json& x : v.items()) if (!x.is_num()) throw Error(E_ASSET, where + ": el parámetro es numérico, los valores deben ser números");
      double val;
      if (v.size() == 2) {
        const double a = v.at(0).num(), b = v.at(1).num();
        if (b < a) throw Error(E_ASSET, where + ": [min,max] con max < min");
        val = a + (b - a) * rng.random();
      } else {
        val = v.at((size_t)(rng.random() * (double)v.size())).num();
      }
      if (P->type == "int") ov.set(m.first, Json((int64_t)std::llround(val)));
      else ov.set(m.first, Json(val));
    } else if (P->type == "enum") {
      for (const Json& x : v.items()) {
        if (!x.is_string()) throw Error(E_ASSET, where + ": el parámetro es de opciones, los valores deben ser textos");
        bool ok = false;
        for (const auto& o : P->options) ok = ok || o.first == x.str();
        if (!ok) throw Error(E_ASSET, where + ": opción desconocida '" + x.str() + "'");
      }
      ov.set(m.first, v.at((size_t)(rng.random() * (double)v.size())));
    } else {
      for (const Json& x : v.items()) if (!x.is_bool()) throw Error(E_ASSET, where + ": el parámetro es booleano, los valores deben ser true/false");
      ov.set(m.first, v.at((size_t)(rng.random() * (double)v.size())));
    }
  }
}

}  // namespace

// ---------------------------------------------------------------- carga
void TileCatalog::add_entries_json(const std::string& text, const std::string& source, const std::string& default_category, bool collect) {
  Json j;
  std::string err;
  if (!Json::parse(text.data(), text.size(), j, err)) {
    if (!collect) throw Error(E_PARSE, source + ": " + err);
    load_issues.emplace_back(source, err);
    return;
  }
  std::vector<Json> list;
  if (j.is_array()) list = j.items();
  else list.push_back(j);
  entries_ready = false;
  for (size_t i = 0; i < list.size(); i++) {
    try {
      TileEntry e = parse_entry(list[i], source, i, default_category);
      auto it = entries.find(e.id);
      if (it != entries.end()) throw Error(E_ASSET, source + ":" + e.id + ": id de entrada duplicado (ya definido en " + it->second.source + ")");
      entries[e.id] = e;
      entry_order.push_back(e.id);
    } catch (const Error& er) {
      if (!collect) throw;
      const std::string m = er.what();
      const size_t p = m.find(": ");
      load_issues.emplace_back(p == std::string::npos ? source : m.substr(0, p), p == std::string::npos ? m : m.substr(p + 2));
    }
  }
}

const TileEntry& TileCatalog::entry(const std::string& id) const {
  auto it = entries.find(id);
  if (it == entries.end()) throw Error(E_NOTFOUND, "entrada de tile desconocida: " + id);
  return it->second;
}

// ---------------------------------------------------------------- preparación: recetas ocultas, tipos y referencias
void TileCatalog::entries_prepare() const {
  if (entries_ready) return;
  entry_errors.clear();
  for (const std::string& id : entry_order) {
    TileEntry& e = entries.at(id);
    const std::string where = e.source + ":" + e.id;
    try {
      e.eff_recipe.clear();
      e.type.clear();
      if (!e.pair.empty()) {
        e.type = "pair";
        for (size_t k = 0; k < 2; k++) {
          const std::string& r = e.pair[k];
          if (r == "none" && k == 1) continue;
          if (r == e.id) throw Error(E_ASSET, where + ".pair: una pareja no puede referirse a sí misma");
          if (entries.count(r)) {
            const std::string t = entries.at(r).type;
            if (!t.empty() && t != "tile") throw Error(E_ASSET, where + ".pair[" + std::to_string(k) + "]: '" + r + "' no es una entrada de tile (es " + t + ")");
          } else if (recipes.count(r)) {
            const TileRecipe& R = recipe(r);
            if (R.kind != "tile" && R.kind != "rock") throw Error(E_ASSET, where + ".pair[" + std::to_string(k) + "]: la receta '" + r + "' no es una textura");
          } else {
            throw Error(E_ASSET, where + ".pair[" + std::to_string(k) + "]: no existe la entrada ni la receta '" + r + "'");
          }
        }
        Json sp = e.spec;
        if (!e.style.empty()) sp.set("style", e.style);
        try { autospec_from_json(sp); } catch (const Error& er) { throw Error(E_ASSET, where + ".spec: " + er.what()); }
        if (e.kind.empty()) e.kind = "pair";
        e.eff_recipe.clear();
        continue;
      }
      if (!recipes.count(e.recipe)) throw Error(E_ASSET, where + ".recipe: receta de tile desconocida '" + e.recipe + "'");
      std::string eff = e.recipe;
      if (e.overrides.size() > 0) {
        Json body = Json::object();
        body.set("id", "~" + e.id);
        body.set("extends", e.recipe);
        for (const auto& m : e.overrides.members()) body.set(m.first, m.second);
        recipes["~" + e.id] = TileRecipe();
        TileRecipe& hr = recipes["~" + e.id];
        hr.id = "~" + e.id;
        hr.source = e.source;
        hr.body = body;
        eff = "~" + e.id;
      }
      e.eff_recipe = eff;
      const TileRecipe* R = nullptr;
      try { R = &recipe(eff); } catch (const Error& er) { throw Error(er.code, where + ": " + er.what()); }
      const Json* g = R->body.find("gen");
      const std::string gt = g ? g->get_str("type", "") : "";
      if (R->kind == "wall") e.type = e.feature.empty() ? "wall" : "feature";
      else if (R->kind == "feature") throw Error(E_ASSET, where + ".recipe: las recetas 'feature' no son texturas");
      else if (R->kind == "rails") e.type = "rails";
      else e.type = "tile";
      if (!e.feature.empty()) {
        if (R->kind != "wall") throw Error(E_ASSET, where + ".feature: solo las recetas de muro admiten 'feature'");
        if (!wall_feature_exists(e.feature)) {
          std::string all;
          for (const auto& n : wall_feature_names()) all += (all.empty() ? "" : ", ") + n;
          throw Error(E_ASSET, where + ".feature: ornamento desconocido '" + e.feature + "' (válidos: " + all + ")");
        }
      }
      if (e.height > 0 && R->kind != "wall") throw Error(E_ASSET, where + ".height: solo las recetas de muro la admiten");
      if (e.kind.empty()) {
        if (e.type == "wall") e.kind = "wall";
        else if (e.type == "feature") e.kind = "feature";
        else if (e.type == "rails") e.kind = "rail";
        else if (gt == "water" || gt == "lava" || gt == "ice") e.kind = "liquid";
        else if (R->kind == "rock") e.kind = "rock";
        else if (gt == "decal") e.kind = "decal";
        else e.kind = "floor";
      }
      // los parámetros y la variación deben existir en la receta
      try { normalize(eff, e.params); } catch (const Error& er) { throw Error(er.code, where + ".params: " + er.what()); }
      Json tmp = e.params;
      apply_variation(e, *R, 1, tmp);
      try { normalize(eff, tmp); } catch (const Error& er) { throw Error(er.code, where + ".variation: " + er.what()); }
    } catch (const Error& er) {
      entry_errors[e.id] = er.what();
    }
  }
  // tipo de las parejas que dependen de entradas declaradas después: se repite la comprobación
  for (const std::string& id : entry_order) {
    const TileEntry& e = entries.at(id);
    if (e.type != "pair" || entry_errors.count(id)) continue;
    for (size_t k = 0; k < 2; k++) {
      auto it = entries.find(e.pair[k]);
      if (it != entries.end() && it->second.type != "tile" && !entry_errors.count(it->first))
        entry_errors[id] = e.source + ":" + e.id + ".pair[" + std::to_string(k) + "]: '" + e.pair[k] + "' no es una entrada de tile (es " + it->second.type + ")";
    }
  }
  // Resuelve todas las recetas (incluidas las ocultas): después el catálogo es de solo lectura y se puede usar desde varios hilos
  for (const auto& kv : recipes) {
    try { recipe(kv.first); } catch (const Error&) {}
  }
  entries_ready = true;
}

// ---------------------------------------------------------------- consultas
namespace {
bool in_category(const std::string& cat, const std::string& want, bool recursive) {
  if (want.empty()) return true;
  if (cat == want) return true;
  return recursive && cat.size() > want.size() && cat.compare(0, want.size(), want) == 0 && cat[want.size()] == '/';
}
Json tags_json(const std::vector<std::string>& v) {
  Json t = Json::array();
  for (const auto& s : v) t.push(s);
  return t;
}
}  // namespace

Json TileCatalog::entries_list_json(const std::string& category, bool recursive) const {
  entries_prepare();
  Json out = Json::array();
  for (const std::string& id : entry_order) {
    const TileEntry& e = entries.at(id);
    if (!in_category(e.category, category, recursive)) continue;
    Json o = Json::object();
    o.set("id", e.id); o.set("label_es", e.label_es); o.set("recipe", e.recipe); o.set("kind", e.kind); o.set("type", e.type);
    o.set("category", e.category); o.set("tags", tags_json(e.tags));
    if (e.type == "pair") { Json p = Json::array(); for (const auto& s : e.pair) p.push(s); o.set("pair", p); o.set("style", e.style); }
    if (!e.feature.empty()) o.set("feature", e.feature);
    if (entry_errors.count(id)) o.set("error", entry_errors.at(id));
    out.push(o);
  }
  return out;
}

Json TileCatalog::entries_categories_json() const {
  std::map<std::string, int> count;
  for (const std::string& id : entry_order) count[entries.at(id).category]++;
  Json out = Json::array();
  for (const auto& kv : count) {
    Json o = Json::object();
    o.set("path", kv.first); o.set("count", kv.second);
    out.push(o);
  }
  return out;
}

Json TileCatalog::entry_info(const std::string& id) const {
  entries_prepare();
  const TileEntry& e = entry(id);
  Json o = Json::object();
  o.set("id", e.id); o.set("label_es", e.label_es); o.set("recipe", e.recipe); o.set("kind", e.kind); o.set("type", e.type);
  o.set("category", e.category); o.set("source", e.source); o.set("tags", tags_json(e.tags));
  o.set("params", e.params); o.set("variation", e.variation);
  if (!e.feature.empty()) o.set("feature", e.feature);
  if (e.height) o.set("height", e.height);
  if (e.type == "pair") {
    Json p = Json::array();
    for (const auto& s : e.pair) p.push(s);
    o.set("pair", p); o.set("style", e.style); o.set("spec", e.spec);
  } else if (!e.eff_recipe.empty() && recipes.count(e.eff_recipe)) {
    const TileRecipe& R = recipe(e.eff_recipe);
    o.set("frames", R.frames); o.set("fps", R.fps); o.set("overlay", R.overlay);
  }
  if (!e.note.empty()) o.set("note", e.note);
  if (e.has_seed) o.set("seed", Json::uint(e.seed));
  if (entry_errors.count(id)) o.set("error", entry_errors.at(id));
  return o;
}

Json TileCatalog::entry_schema(const std::string& id) const {
  entries_prepare();
  const TileEntry& e = entry(id);
  if (entry_errors.count(id)) throw Error(E_ASSET, entry_errors.at(id));
  if (e.type == "pair") {
    Json arr = Json::array();
    for (size_t k = 0; k < 2; k++) {
      if (e.pair[k] == "none") continue;
      Json o = Json::object();
      o.set("id", k == 0 ? "a" : "b"); o.set("label_es", k == 0 ? "Tile A" : "Tile B"); o.set("type", "entry"); o.set("default", e.pair[k]);
      arr.push(o);
    }
    return arr;
  }
  Json schema = Json::array();
  const Json base = this->schema(e.eff_recipe);
  const TileRecipe& R = recipe(e.eff_recipe);
  for (const Json& p : base.items()) {
    Json q = p;
    const std::string pid = p.get_str("id", "");
    const Json* v = e.params.find(pid);
    if (v) q.set("default", *v);
    if (const Json* var = e.variation.find(pid)) q.set("variation", *var);
    schema.push(q);
  }
  (void)R;
  return schema;
}

Json TileCatalog::entry_raw_params(const std::string& id, uint64_t seed) const {
  entries_prepare();
  const TileEntry& e = entry(id);
  if (entry_errors.count(id)) throw Error(E_ASSET, entry_errors.at(id));
  if (e.type == "pair") return Json::object();
  Json ov = e.params;
  apply_variation(e, recipe(e.eff_recipe), seed, ov);
  return ov;
}

Json TileCatalog::entry_params(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed) const {
  entries_prepare();
  const TileEntry& e = entry(id);
  if (entry_errors.count(id)) throw Error(E_ASSET, entry_errors.at(id));
  if (e.type == "pair") {
    Json o = Json::object();
    o.set("a", e.pair[0]); o.set("b", e.pair[1]); o.set("style", e.style); o.set("spec", e.spec);
    return o;
  }
  const TileRecipe& R = recipe(e.eff_recipe);
  Json ov = e.params;
  if (has_seed) apply_variation(e, R, seed, ov);
  if (overrides.is_object()) for (const auto& m : overrides.members()) ov.set(m.first, m.second);
  return normalize(e.eff_recipe, ov);
}

// ---------------------------------------------------------------- construcción
EntryBuild TileCatalog::entry_build(const std::string& id, const Json& overrides, uint64_t seed, int px, int ox, int oy, double t_offset) const {
  if (px != 16 && px != 32 && px != 64) throw Error(E_ARG, "el tamaño de tile debe ser 16, 32 o 64");
  entries_prepare();
  const TileStyleScope style(pixel);
  const TileEntry& e = entry(id);
  if (entry_errors.count(id)) throw Error(E_ASSET, entry_errors.at(id));
  EntryBuild b;
  b.type = e.type;
  const uint64_t gs = entry_gen_seed(e, seed);
  if (e.type == "pair") {
    auto side = [&](const std::string& ref, uint64_t sd) -> TileOut {
      if (entries.count(ref)) return entry_build(ref, Json::object(), sd, px).tile;
      return render(ref, Json::object(), sd, px);
    };
    TileOut a = side(e.pair[0], seed);
    TileOut bb;
    Json sp = e.spec;
    if (!e.style.empty()) sp.set("style", e.style);
    AutoSpec spec = autospec_from_json(sp);
    if (e.pair[1] == "none") spec.b_transparent = true;
    else bb = side(e.pair[1], seed + 17);
    b.autoset = build_autoset(spec, a.frames, bb.frames, px, gs, std::max(a.fps, bb.frames.empty() ? 0.0 : bb.fps));
    std::set<Rgb> pal(b.autoset.palette.begin(), b.autoset.palette.end());
    for (const Rgb& c : a.palette) pal.insert(c);
    for (const Rgb& c : bb.palette) pal.insert(c);
    b.autoset.palette.assign(pal.begin(), pal.end());
    b.palette = b.autoset.palette;
    b.tile = a;
    return b;
  }
  b.params = entry_params(id, overrides, true, seed);
  const TileRecipe& R = recipe(e.eff_recipe);
  b.overlay = R.overlay;
  if (e.type == "tile") {
    b.tile = render(e.eff_recipe, b.params, gs, px, ox, oy, t_offset);
    b.palette = b.tile.palette;
  } else if (e.type == "wall" || e.type == "feature") {
    int h = e.height;
    if (h == 0) h = (int)R.body.get("wall").get_num("height", 2);
    h = std::max(1, std::min(3, h));
    b.wall = build_wall(*this, e.eff_recipe, b.params, gs, px, h);
    b.height = h;
    b.feature = e.feature;
    b.palette = b.wall.palette;
  } else if (e.type == "rails") {
    b.rails = build_rails(*this, e.eff_recipe, b.params, gs, px);
    b.palette = b.rails.palette;
    b.overlay = true;
  } else {
    throw Error(E_ASSET, e.source + ":" + e.id + ": tipo de entrada desconocido '" + e.type + "'");
  }
  return b;
}

// ---------------------------------------------------------------- muestra de una entrada
Image TileCatalog::entry_swatch(const EntryBuild& b, int frame) const {
  auto blank = [](int w, int h) { Image im; im.w = w; im.h = h; im.rgba.assign((size_t)w * (size_t)h * 4, 0); return im; };
  if (b.type == "tile") {
    const int px = b.tile.px;
    Image m = blank(px * 2, px * 2);
    const Image& f = b.tile.frames[(size_t)frame % b.tile.frames.size()];
    for (int y = 0; y < 2; y++) for (int x = 0; x < 2; x++) blit_over(m, f, x * px, y * px);
    return m;
  }
  if (b.type == "wall" || b.type == "feature") {
    const int px = b.wall.px, H = b.height;
    Image m = blank(px * 3, px * (H + 1));
    const Image& cap = b.wall.caps.cells.back().frames[0];
    for (int x = 0; x < 3; x++) blit_over(m, cap, x * px, 0);
    static const char* ends[3] = {"L1R0", "L0R0", "L0R1"};
    for (int x = 0; x < 3; x++)
      for (int k = 0; k < H; k++) {
        const bool feat = b.type == "feature" && x == 1 && b.wall.features.count(b.feature);
        const Image& im = feat ? b.wall.features.at(b.feature)[(size_t)k] : b.wall.face.at("r" + std::to_string(k) + "_" + ends[x]);
        blit_over(m, im, x * px, (k + 1) * px);
      }
    return m;
  }
  if (b.type == "pair") {
    const AutoSet& as = b.autoset;
    static const char* map[5] = {"00000", "01110", "01111", "01100", "00000"};
    std::vector<uint8_t> g(25, 0);
    for (int y = 0; y < 5; y++) for (int x = 0; x < 5; x++) g[(size_t)y * 5 + (size_t)x] = map[y][x] == '1';
    const int px = as.px;
    Image m = blank(px * 5, px * 5);
    for (int y = 0; y < 5; y++)
      for (int x = 0; x < 5; x++) {
        if (!g[(size_t)y * 5 + (size_t)x]) { blit_over(m, as.b_frames[(size_t)frame % as.b_frames.size()], x * px, y * px); continue; }
        const int i = as.cell_for(g, 5, 5, x, y, 0);
        if (i >= 0) blit_over(m, as.cells[(size_t)i].frames[(size_t)frame % as.cells[(size_t)i].frames.size()], x * px, y * px);
      }
    return m;
  }
  if (b.type == "rails") return b.rails.atlas;
  return blank(1, 1);
}

// ---------------------------------------------------------------- hoja de contacto etiquetada
Image TileCatalog::entries_sheet(const std::string& category, int px, uint64_t seed, int scale, int cols) const {
  entries_prepare();
  struct Cell { std::string label; Image im; bool alpha; };
  std::vector<Cell> cells;
  for (const std::string& id : entry_order) {
    const TileEntry& e = entries.at(id);
    if (!in_category(e.category, category, true)) continue;
    Cell c;
    std::string tail = id;
    const size_t dot = tail.find('.');
    if (dot != std::string::npos) tail = tail.substr(dot + 1);
    c.label = text_fold(tail);
    c.alpha = true;
    if (entry_errors.count(id)) {
      c.im.w = c.im.h = px * 2;
      c.im.rgba.assign((size_t)c.im.w * (size_t)c.im.h * 4, 0);
      c.label = "ERROR " + c.label;
    } else {
      try { c.im = entry_swatch(entry_build(id, Json::object(), seed, px)); }
      catch (const Error&) { c.im.w = c.im.h = px * 2; c.im.rgba.assign((size_t)c.im.w * (size_t)c.im.h * 4, 0); c.label = "ERROR " + c.label; }
    }
    cells.push_back(std::move(c));
  }
  if (cells.empty()) throw Error(E_NOTFOUND, "no hay entradas de tile en la categoría '" + category + "'");
  scale = std::max(1, scale);
  const int tscale = 2, lh = 5 * tscale + 3, line_h = lh;
  int cw = 0, ch = 0;
  for (const Cell& c : cells) { cw = std::max(cw, c.im.w * scale); ch = std::max(ch, c.im.h * scale); }
  cw = std::max(cw, 150);   // 3x5 a escala 2: 8 px por carácter, ~18 por línea
  const int pad = 8;
  const int per_line = std::max(6, cw / (4 * tscale));
  if (cols <= 0) cols = std::max(1, 1500 / (cw + pad));
  cols = std::min(cols, (int)cells.size());
  const int rows = ((int)cells.size() + cols - 1) / cols;
  const int cell_h = ch + 2 * line_h + 6;
  Image sheet;
  sheet.w = cols * (cw + pad) + pad;
  sheet.h = rows * (cell_h + pad) + pad;
  sheet.rgba.assign((size_t)sheet.w * (size_t)sheet.h * 4, 255);
  for (size_t i = 0; i < sheet.rgba.size(); i += 4) { sheet.rgba[i] = 30; sheet.rgba[i + 1] = 30; sheet.rgba[i + 2] = 36; }
  for (size_t k = 0; k < cells.size(); k++) {
    const int gx = pad + ((int)k % cols) * (cw + pad), gy = pad + ((int)k / cols) * (cell_h + pad);
    Image up = upscale(cells[k].im, scale);
    Image back = checker_bg(up.w, up.h, std::max(4, scale * 2));
    blit_over(back, up, 0, 0);
    blit_over(sheet, back, gx + (cw - back.w) / 2, gy);
    std::string lab = cells[k].label;
    for (int ln = 0; ln < 2 && !lab.empty(); ln++) {
      const std::string part = lab.substr(0, (size_t)per_line);
      lab = lab.size() > (size_t)per_line ? lab.substr((size_t)per_line) : std::string();
      draw_text(sheet, gx, gy + ch + 4 + ln * line_h, part, tscale, Rgb{{225, 225, 235}});
    }
  }
  return sheet;
}

// ---------------------------------------------------------------- validación de entradas
namespace {
struct EntryIssue { std::string where, msg; bool warn = false; };

bool any_alpha(const Image& im) {
  for (size_t i = 3; i < im.rgba.size(); i += 4) if (im.rgba[i]) return true;
  return false;
}
}  // namespace

void TileCatalog::validate_entries(Json& issues, int& errors, int& warnings, int& builds) const {
  entries_prepare();
  auto add = [&](const std::string& where, const std::string& msg, bool warn) {
    Json j = Json::object();
    j.set("where", where); j.set("message", msg); j.set("severity", warn ? "warning" : "error");
    issues.push(j);
    if (warn) warnings++; else errors++;
  };
  for (const auto& li : load_issues) add(li.first, li.second, false);
  // identificadores repetidos entre entradas y recetas
  for (const std::string& id : entry_order)
    if (recipes.count(id)) add(entries.at(id).source + ":" + id, "el id de la entrada coincide con el de una receta de tile", false);

  const size_t n = entry_order.size();
  std::vector<std::vector<EntryIssue>> res(n);
  std::vector<int> nb(n, 0);
  static const int sizes[3] = {16, 32, 64};
  auto check = [&](size_t idx) {
    const std::string& id = entry_order[idx];
    const TileEntry& e = entries.at(id);
    std::vector<EntryIssue>& out = res[idx];
    const std::string base = e.source + ":" + id;
    if (entry_errors.count(id)) { out.push_back({base, entry_errors.at(id), false}); return; }
    if (e.tags.empty()) out.push_back({base + ".tags", "la entrada no tiene etiquetas (ayudan a buscarla)", true});
    for (int px : sizes)
      for (uint64_t sd = 1; sd <= 2; sd++) {
        const std::string w = base + "@" + std::to_string(px) + "/s" + std::to_string(sd);
        try {
          const EntryBuild a = entry_build(id, Json::object(), sd, px);
          nb[idx]++;
          if (a.type == "tile") {
            if (a.tile.frames.empty()) { out.push_back({w, "sin frames", false}); continue; }
            std::string er = check_palette(a.tile.frames, a.tile.palette);
            if (!er.empty()) out.push_back({w, er, false});
            if (!any_alpha(a.tile.frames[0])) out.push_back({w, "tile vacío", false});
            if (!a.overlay) {
              const int dx = px / 2 + 1, dy = px / 3;
              const EntryBuild s = entry_build(id, Json::object(), sd, px, dx, dy);
              nb[idx]++;
              bool seam = false;
              for (size_t f = 0; f < a.tile.frames.size() && !seam; f++)
                for (int y = 0; y < px && !seam; y++)
                  for (int x = 0; x < px; x++) {
                    const uint8_t* q = &s.tile.frames[f].rgba[((size_t)y * (size_t)px + (size_t)x) * 4];
                    const uint8_t* o = &a.tile.frames[f].rgba[((size_t)((y + dy) % px) * (size_t)px + (size_t)((x + dx) % px)) * 4];
                    if (std::memcmp(q, o, 4) != 0) { seam = true; break; }
                  }
              if (seam) out.push_back({w, "no es continuo (costura al desplazar)", false});
            }
            if (a.tile.frames.size() > 1) {
              const EntryBuild lp = entry_build(id, Json::object(), sd, px, 0, 0, 1.0);
              nb[idx]++;
              for (size_t f = 0; f < a.tile.frames.size(); f++)
                if (lp.tile.frames[f].rgba != a.tile.frames[f].rgba) { out.push_back({w, "la animación no cierra el bucle en el tiempo", false}); break; }
            }
          } else if (a.type == "wall" || a.type == "feature") {
            if (a.wall.caps.cells.size() != 47) out.push_back({w, "la tapa no tiene 47 piezas", false});
            if ((int)a.wall.face.size() != 9 * a.height) out.push_back({w, "frentes incompletos", false});
            if (a.wall.features.size() != wall_feature_names().size()) out.push_back({w, "faltan ornamentos", false});
            if (a.type == "feature" && !a.wall.features.count(a.feature)) out.push_back({w, "el ornamento '" + a.feature + "' no se generó", false});
            std::vector<Image> all;
            for (const auto& kv : a.wall.face) all.push_back(kv.second);
            for (const auto& kv : a.wall.features) for (const Image& im : kv.second) all.push_back(im);
            all.push_back(a.wall.shadow);
            for (const AutoCell& c : a.wall.caps.cells) all.push_back(c.frames[0]);
            std::string er = check_palette(all, a.wall.palette);
            if (!er.empty()) out.push_back({w, er, false});
            er = check_autoset_edges(a.wall.caps);
            if (!er.empty()) out.push_back({w + ".tapa", er, false});
            if (!any_alpha(a.wall.face.at("r0_L0R0"))) out.push_back({w, "frente vacío", false});
          } else if (a.type == "pair") {
            const size_t want = a.autoset.spec.mode == "corners16" ? 16 : 47;
            if (a.autoset.cells.size() != want) out.push_back({w, "el autotile no tiene " + std::to_string(want) + " piezas", false});
            std::vector<Image> all;
            for (const AutoCell& c : a.autoset.cells) for (const Image& im : c.frames) all.push_back(im);
            std::string er = check_palette(all, a.autoset.palette);
            if (!er.empty()) out.push_back({w, er, false});
            er = check_autoset_edges(a.autoset);
            if (!er.empty()) out.push_back({w, er, false});
          } else if (a.type == "rails") {
            if (a.rails.pieces.size() != 16) out.push_back({w, "la vía no tiene 16 piezas", false});
            std::string er = check_palette(a.rails.pieces, a.rails.palette);
            if (!er.empty()) out.push_back({w, er, false});
            er = check_rails_edges(a.rails);
            if (!er.empty()) out.push_back({w, er, false});
          }
        } catch (const Error& er) {
          out.push_back({w, er.what(), false});
        }
      }
  };
  parallel_for(n, jobs, [&](size_t i) {
    try { check(i); } catch (const std::exception& ex) { res[i].push_back({entry_order[i], std::string("error interno: ") + ex.what(), false}); }
  });
  for (size_t i = 0; i < n; i++) {
    builds += nb[i];
    for (const EntryIssue& is : res[i]) add(is.where, is.msg, is.warn);
  }
}

}  // namespace pm
