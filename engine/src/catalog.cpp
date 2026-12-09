// © 2026 Byleem Codex.
#include "catalog.hpp"
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <set>
#include <sstream>
#include "archetypes.hpp"
#include "session.hpp"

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
Json parse_or_throw(const std::string& text, const std::string& source) {
  Json j;
  std::string err;
  if (!Json::parse(text.data(), text.size(), j, err)) throw Error(E_PARSE, source + ": " + err);
  return j;
}
bool under(const std::string& cat, const std::string& root) {
  return cat == root || (cat.size() > root.size() && cat.compare(0, root.size(), root) == 0 && cat[root.size()] == '/');
}
std::string slashes(std::string s) {
  std::replace(s.begin(), s.end(), '\\', '/');
  return s;
}
}  // namespace

// ---------------------------------------------------------------- carga
void Catalog::add_recipes_json(const std::string& text, const std::string& source, const std::string& default_category) {
  Json j = parse_or_throw(text, source);
  auto add = [&](Json r, const std::string& where) {
    if (!r.has("category") && !default_category.empty()) r.set("category", default_category);
    recipes_.add(r, where);
  };
  if (j.is_array()) for (size_t i = 0; i < j.size(); i++) add(j.at(i), source + "[" + std::to_string(i) + "]");
  else add(j, source);
}

void Catalog::add_entry_obj(const Json& e, const std::string& source, const std::string& path, const std::string& dc) {
  const std::string where = source + ":" + path;
  if (!e.is_object()) throw Error(E_ASSET, where + ": la entrada debe ser un objeto");
  CatalogEntry c;
  c.id = e.get_str("id", "");
  if (c.id.empty()) throw Error(E_ASSET, where + ": falta 'id'");
  c.recipe = e.get_str("recipe", "");
  if (c.recipe.empty()) throw Error(E_ASSET, where + ": falta 'recipe'");
  for (const CatalogEntry& o : entries_)
    if (o.id == c.id) throw Error(E_ASSET, where + ": entrada duplicada '" + c.id + "' (ya definida en " + o.source + ")");
  c.label_es = e.get_str("label_es", c.id);
  c.category = e.get_str("category", dc);
  c.source = where;
  if (const Json* t = e.find("tags")) for (const Json& x : t->items()) c.tags.push_back(x.str());
  if (const Json* p = e.find("params")) { if (!p->is_object()) throw Error(E_ASSET, where + ".params: debe ser un objeto"); c.params = *p; }
  if (const Json* sm = e.find("size_m")) c.size_m = scale_.fit_from_json(*sm);
  if (const Json* v = e.find("variation")) { if (!v->is_object()) throw Error(E_ASSET, where + ".variation: debe ser un objeto"); c.variation = *v; }
  entries_.push_back(std::move(c));
}

void Catalog::add_entries_json(const std::string& text, const std::string& source, const std::string& dc) {
  Json j = parse_or_throw(text, source);
  if (j.is_array()) for (size_t i = 0; i < j.size(); i++) add_entry_obj(j.at(i), source, "[" + std::to_string(i) + "]", dc);
  else add_entry_obj(j, source, "", dc);
}

void Catalog::set_categories_json(const std::string& text, const std::string& source) {
  Json j = parse_or_throw(text, source);
  category_list_.clear();
  category_source_ = source;
  std::function<void(const Json&, const std::string&)> walk = [&](const Json& arr, const std::string& prefix) {
    if (!arr.is_array()) throw Error(E_ASSET, source + ": las categorías deben ser una lista");
    for (const Json& c : arr.items()) {
      const std::string id = c.get_str("id", "");
      if (id.empty()) throw Error(E_ASSET, source + ": categoría sin 'id'");
      const std::string path = prefix.empty() ? id : prefix + "/" + id;
      category_list_.push_back({path, c.get_str("label_es", id)});
      if (const Json* ch = c.find("children")) walk(*ch, path);
    }
  };
  walk(j.is_object() && j.has("categories") ? j.get("categories") : j, "");
  has_categories_ = true;
}

void Catalog::load_dir(const std::string& root) {
  const fs::path base(root);
  if (!fs::is_directory(base)) throw Error(E_IO, "no es un directorio: " + root);
  if (fs::exists(base / "categories.json")) set_categories_json(read_text((base / "categories.json").string()), "categories.json");
  if (fs::exists(base / "escala_real.json")) set_real_json(read_text((base / "escala_real.json").string()), "escala_real.json");
  auto scan = [&](const char* sub, bool recipes) {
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
      if (recipes) add_recipes_json(read_text(f.string()), rel, cat);
      else add_entries_json(read_text(f.string()), rel, cat);
    }
  };
  scan("recipes", true);
  scan("entries", false);
}

// ---------------------------------------------------------------- consultas
bool Catalog::has_entry(const std::string& id) const {
  for (const auto& e : entries_) if (e.id == id) return true;
  return false;
}
const CatalogEntry& Catalog::entry(const std::string& id) const {
  for (const auto& e : entries_) if (e.id == id) return e;
  throw Error(E_NOTFOUND, "entrada de catálogo desconocida: " + id);
}

std::vector<const CatalogEntry*> Catalog::entries_in(const std::string& category, bool recursive) const {
  std::vector<const CatalogEntry*> v;
  for (const auto& e : entries_) {
    std::string cat = e.category;
    if (cat.empty() && recipes_.has(e.recipe)) cat = recipes_.get(e.recipe).category;
    if (category.empty() || cat == category || (recursive && under(cat, category))) v.push_back(&e);
  }
  return v;
}

Json Catalog::categories_json() const {
  // árbol a partir de la lista plana (el orden del archivo se conserva)
  Json out = Json::array();
  std::function<Json(const std::string&, const std::string&)> node = [&](const std::string& path, const std::string& label) {
    Json o = Json::object();
    o.set("path", path);
    o.set("label_es", label);
    o.set("count", (int64_t)entries_in(path, true).size());
    Json ch = Json::array();
    for (const auto& c : category_list_) {
      const size_t sl = c.first.rfind('/');
      if (sl != std::string::npos && c.first.substr(0, sl) == path) ch.push(node(c.first, c.second));
    }
    o.set("children", ch);
    return o;
  };
  for (const auto& c : category_list_)
    if (c.first.find('/') == std::string::npos) out.push(node(c.first, c.second));
  return out;
}

Json Catalog::list_entries_json(const std::string& category, bool recursive) const {
  Json out = Json::array();
  for (const CatalogEntry* e : entries_in(category, recursive)) {
    Json o = Json::object();
    o.set("id", e->id);
    o.set("label_es", e->label_es);
    o.set("recipe", e->recipe);
    std::string cat = e->category;
    if (cat.empty() && recipes_.has(e->recipe)) cat = recipes_.get(e->recipe).category;
    o.set("category", cat);
    Json t = Json::array();
    for (const auto& x : e->tags) t.push(x);
    o.set("tags", t);
    out.push(o);
  }
  return out;
}

Json Catalog::entry_schema(const std::string& id) const {
  const CatalogEntry& e = entry(id);
  const Recipe& r = recipes_.get(e.recipe);
  return recipe_schema(r, &e.params);
}

Json Catalog::entry_params(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed) const {
  const CatalogEntry& e = entry(id);
  const Recipe& r = recipes_.get(e.recipe);
  Json p = recipe_normalize(r, e.params, true);
  if (has_seed && e.variation.size() > 0) {
    PCG32 rng(seed, fnv1a64("var:" + e.id));
    for (const ParamDef& d : r.params) {
      const Json* sp = e.variation.find(d.id);
      if (!sp) continue;
      const double spread = std::fabs(sp->num());
      const double a = rng.random(), b = rng.random();
      if (d.type == "float" || d.type == "int") {
        double v = p.get(d.id).num() + (a * 2 - 1) * spread;
        v = std::min(std::max(v, d.min), d.max);
        p.set(d.id, d.type == "int" ? Json((int64_t)std::llround(v)) : Json(v));
      } else if (d.type == "bool") {
        if (a < spread) p.set(d.id, Json(!p.get(d.id).as_bool()));
      } else if (a < spread) {
        p.set(d.id, d.options[(size_t)(b * (double)d.options.size())].first);
      }
    }
  }
  if (overrides.is_object()) for (const auto& m : overrides.members()) p.set(m.first, m.second);
  return recipe_normalize(r, p, false);
}

static RealDims dims_of(const Asset& a) {
  const Bounds3 b = asset_bounds(a, nullptr);
  RealDims d;
  if (b.valid()) { d.w = (b.hi[0] - b.lo[0]); d.d = (b.hi[2] - b.lo[2]); d.h = (b.hi[1] - b.lo[1]); }
  return d;
}

RealDims Catalog::recipe_default_dims(const std::string& rid) const {
  {
    std::lock_guard<std::mutex> lk(cache_->mu);
    auto it = cache_->dims.find(rid);
    if (it != cache_->dims.end()) return it->second;
  }
  const Recipe& r = recipes_.get(rid);
  Asset a(recipe_build(r, Json::object(), false, 0, rid, 32));
  const RealDims d = dims_of(a);
  std::lock_guard<std::mutex> lk(cache_->mu);
  cache_->dims[rid] = d;
  return d;
}

RealFit Catalog::entry_target(const std::string& id, std::string* origin) const {
  const CatalogEntry& e = entry(id);
  const Recipe& r = recipes_.get(e.recipe);
  auto done = [&](const RealFit& f, const char* o) { if (origin) *origin = f.valid ? o : ""; return f; };
  if (e.size_m.valid) return done(e.size_m, "entrada");
  RealFit f = scale_.entry_fit(id);
  if (f.valid) return done(f, "entrada");
  f = scale_.recipe_fit(r.id);
  if (f.valid) return done(f, "receta");
  return done(scale_.category_fit(e.category.empty() ? r.category : e.category), "categoría");
}

RealRange Catalog::entry_range(const std::string& id) const {
  const CatalogEntry& e = entry(id);
  const Recipe& r = recipes_.get(e.recipe);
  RealRange er = scale_.entry_range(id);
  if (er.any()) return er;
  const RealRange rr = scale_.recipe_range(r.id);
  return rr.any() ? rr : scale_.category_range(e.category.empty() ? r.category : e.category);
}

void Catalog::apply_real_scale(Json& asset, const CatalogEntry& e, const Recipe& r) const {
  std::string origin;
  const RealFit f = entry_target(e.id, &origin);
  if (!f.valid) return;
  // 'entrada': medida de este mismo modelo (tamaño absoluto). 'receta'/'categoría': escala común de la receta, medida con sus
  // parámetros por defecto, para que las variantes de la receta conserven sus proporciones relativas.
  const RealDims d = origin == "entrada" ? dims_of(Asset(asset)) : recipe_default_dims(r.id);
  const double meas = d.get(f.dim);
  if (!(meas > 1e-6)) return;
  const double k = f.m / meas;
  asset.set("real_scale", k);
  if (Json* sa = asset.find("stage_assets"))
    for (const auto& m : sa->members()) {
      Json* arr = sa->find(m.first);
      for (size_t i = 0; i < arr->size(); i++) arr->at(i).set("real_scale", k);
    }
}

RealDims Catalog::entry_dims(const std::string& id, bool has_seed, uint64_t seed) const {
  const Asset a(build_json(id, Json::object(), has_seed, seed, 32));
  RealDims d = dims_of(a);
  d.w *= a.real_scale; d.d *= a.real_scale; d.h *= a.real_scale;
  return d;
}

std::shared_ptr<Asset> Catalog::build_archetype(const std::string& name, bool has_seed, uint64_t seed, const Json& extra) const {
  std::shared_ptr<Asset> a = asset_from_archetype(name, has_seed, seed, extra);
  // Persona: cada personaje declara su altura real (meta.real_height_m, meta.units_per_m); un niño sigue midiendo como niño.
  if (name == "persona") {
    const Json& meta = a->data.get("meta");
    const double upm = meta.get_num("units_per_m", 0.0);
    if (meta.get_num("real_height_m", 0.0) > 0.0 && upm > 1e-6) { a->real_scale = 1.0 / upm; return a; }
  }
  const RealFit f = scale_.archetype_fit(name);
  if (f.valid) {
    const std::string key = "@arch:" + name;
    RealDims d;
    bool hit = false;
    {
      std::lock_guard<std::mutex> lk(cache_->mu);
      auto it = cache_->dims.find(key);
      if (it != cache_->dims.end()) { d = it->second; hit = true; }
    }
    if (!hit) {
      d = dims_of(*asset_from_archetype(name, false, 0, Json::object()));
      std::lock_guard<std::mutex> lk(cache_->mu);
      cache_->dims[key] = d;
    }
    if (d.get(f.dim) > 1e-6) a->real_scale = f.m / d.get(f.dim);
  }
  return a;
}

Json Catalog::build_json(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed, int px) const {
  const CatalogEntry& e = entry(id);
  const Recipe& r = recipes_.get(e.recipe);
  if (r.is_abstract) throw Error(E_ASSET, e.source + ": la receta '" + r.id + "' es abstracta");
  try {
    Json a = recipe_build(r, entry_params(id, overrides, has_seed, seed), has_seed, seed, id, px);
    if (scale_.loaded()) apply_real_scale(a, e, r);
    return a;
  } catch (const Error& er) {
    throw Error(er.code, "entrada '" + id + "' (" + e.source + ") con receta '" + r.id + "': " + er.what());
  }
}

std::shared_ptr<Asset> Catalog::build(const std::string& id, const Json& overrides, bool has_seed, uint64_t seed, int px) const {
  return std::make_shared<Asset>(build_json(id, overrides, has_seed, seed, px));
}

Json Catalog::entry_info_json(const std::string& id) const {
  const CatalogEntry& e = entry(id);
  const Recipe& r = recipes_.get(e.recipe);
  Json o = Json::object();
  o.set("id", e.id);
  o.set("label_es", e.label_es);
  o.set("recipe", e.recipe);
  o.set("category", e.category.empty() ? r.category : e.category);
  Json t = Json::array();
  for (const auto& x : e.tags) t.push(x);
  for (const auto& x : r.tags) t.push(x);
  o.set("tags", t);
  o.set("params", recipe_normalize(r, e.params, false));
  o.set("variation", e.variation);
  o.set("animations", asset_animations(*build(id, Json::object(), false, 0)));
  return o;
}

// ---------------------------------------------------------------- validación
Json ValidationReport::to_json() const {
  Json o = Json::object();
  o.set("recipes", recipes);
  o.set("entries", entries);
  o.set("builds", builds);
  o.set("renders", renders);
  o.set("seconds", seconds);
  o.set("errors", errors());
  o.set("warnings", warnings());
  Json l = Json::array();
  for (const auto& i : issues) {
    Json x = Json::object();
    x.set("where", i.where);
    x.set("message", i.message);
    x.set("level", i.warning ? "warning" : "error");
    l.push(x);
  }
  o.set("issues", l);
  return o;
}

ValidationReport Catalog::validate(int extra_seeds) const {
  const auto t0 = std::chrono::steady_clock::now();
  ValidationReport rep;
  auto add = [&](const std::string& where, const std::string& msg, bool warn = false) {
    ValidationIssue i; i.where = where; i.message = msg; i.warning = warn;
    rep.issues.push_back(i);
  };
  std::set<std::string> cats;
  for (const auto& c : category_list_) cats.insert(c.first);
  Scratch sc;
  // comprobación de un asset: sesión, primer frame de cada clip (en el asset por defecto) y paleta cerrada
  auto check_asset = [&](const std::shared_ptr<Asset>& a, const std::string& where, bool all_clips, int px) {
    SessionOptions so;
    so.preset = "default";
    so.ndirs = 1;
    so.size = px;
    Session s(a, false, 0, so);
    const std::vector<uint32_t> allowed = s.renderer->allowed_colors();
    std::vector<uint8_t> rgba((size_t)s.width() * (size_t)s.height() * 4);
    const size_t nclips = all_clips ? s.clip_count() : std::min<size_t>(1, s.clip_count());
    if (s.clip_count() == 0) { add(where, "el asset no tiene animaciones"); return; }
    for (size_t ci = 0; ci < nclips; ci++) {
      const Clip& c = s.clip(ci);
      std::vector<int> frames = {0};
      if (all_clips && c.frames > 1) { frames.push_back(c.frames / 2); frames.push_back(c.frames - 1); }
      for (int f : frames) {
        s.render_frame(ci, f, 0, sc, rgba.data());
        rep.renders++;
        size_t opaque = 0;
        bool edge = false;
        const int SW = s.width(), SH = s.height();
        for (int y = 0; y < SH; y++)
          for (int x = 0; x < SW; x++) {
            const uint8_t* p = &rgba[((size_t)y * (size_t)SW + (size_t)x) * 4];
            const uint32_t k = (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
            if (!std::binary_search(allowed.begin(), allowed.end(), k)) {
              add(where, "color fuera de la paleta en la animación '" + c.name + "' frame " + std::to_string(f));
              return;
            }
            if (p[3] == 255) {
              opaque++;
              if (x == 0 || y == 0 || x == SW - 1 || y == SH - 1) edge = true;
            }
          }
        const bool last_of_effect = (c.shatter && f == c.frames - 1);
        if (opaque == 0 && !last_of_effect) { add(where, "render vacío en la animación '" + c.name + "' frame " + std::to_string(f)); return; }
        if (edge && ci == 0 && f == 0 && px == 32 && all_clips) add(where, "la silueta toca el borde del frame (revisa 'fit')", true);
      }
    }
  };
  for (const std::string& id : recipes_.ids()) {
    rep.recipes++;
    try {
      const Recipe& r = recipes_.get(id);
      if (r.is_abstract) continue;
      if (has_categories_ && !r.category.empty() && !cats.count(r.category))
        add(r.source, "categoría de receta inexistente '" + r.category + "'");
      Json a = recipe_build(r, Json::object(), false, 0, id);
      rep.builds++;
      check_asset(std::make_shared<Asset>(a), r.source + " (receta " + id + " por defecto)", true, 32);
    } catch (const Error& e) {
      add(recipes_.source_of(id), e.what());
    }
  }
  std::set<std::string> ids;
  for (const CatalogEntry& e : entries_) {
    rep.entries++;
    if (!ids.insert(e.id).second) add(e.source, "id duplicado '" + e.id + "'");
    if (!recipes_.has(e.recipe)) { add(e.source, "receta inexistente '" + e.recipe + "'"); continue; }
    try {
      const Recipe& r = recipes_.get(e.recipe);
      if (r.is_abstract) { add(e.source, "la receta '" + r.id + "' es abstracta"); continue; }
      const std::string cat = e.category.empty() ? r.category : e.category;
      if (has_categories_ && !cat.empty() && !cats.count(cat)) add(e.source, "categoría inexistente '" + cat + "'");
      recipe_normalize(r, e.params, true);   // estricto: ids y enums
      for (const auto& m : e.variation.members()) {
        bool found = false;
        for (const ParamDef& p : r.params) found |= p.id == m.first;
        if (!found) add(e.source + ".variation." + m.first, "parámetro desconocido");
        else if (!m.second.is_num()) add(e.source + ".variation." + m.first, "la dispersión debe ser un número");
      }
    } catch (const Error& er) {
      add(e.source, er.what());
      continue;
    }
    for (int k = 0; k <= extra_seeds + 2; k++) {
      // k=0: por defecto a 32 px (todos los clips); k=1,2: por defecto a 16 y 64 px; k>=3: semillas 1.. a 32 px
      const int px = k == 1 ? 16 : (k == 2 ? 64 : 32);
      const int sd = k >= 3 ? k - 2 : 0;
      try {
        std::shared_ptr<Asset> a = build(e.id, Json::object(), sd > 0, (uint64_t)sd, px);
        rep.builds++;
        check_asset(a, e.source + " (" + e.id + (sd ? ", semilla " + std::to_string(sd) : ", por defecto") + ", " + std::to_string(px) + "px)", k <= 2, px);
      } catch (const Error& er) {
        add(e.source, er.what());
        break;
      }
    }
  }
  rep.seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
  return rep;
}

}  // namespace pm
