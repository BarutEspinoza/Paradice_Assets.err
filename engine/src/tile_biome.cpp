// © 2026 Byleem Codex.
// Biomas: plantillas JSON (roles de tile, estados de conservación), paquetes de tiles y mapa de ejemplo.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include "tiles_int.hpp"

namespace pm {

namespace {
Json parse_or_throw(const std::string& text, const std::string& source) {
  Json j;
  std::string err;
  if (!Json::parse(text.data(), text.size(), j, err)) throw Error(E_PARSE, source + ": " + err);
  return j;
}
}  // namespace

void TileCatalog::add_biomes_json(const std::string& text, const std::string& source) {
  Json j = parse_or_throw(text, source);
  std::vector<Json> list;
  if (j.is_array()) list = j.items();
  else list.push_back(j);
  for (const Json& b : list) {
    if (!b.is_object()) throw Error(E_ASSET, source + ": cada bioma debe ser un objeto");
    Biome bi;
    bi.id = b.get_str("id", "");
    if (bi.id.empty()) throw Error(E_ASSET, source + ": bioma sin 'id'");
    if (biomes.count(bi.id)) throw Error(E_ASSET, source + ": id de bioma duplicado '" + bi.id + "'");
    bi.label_es = b.get_str("label_es", bi.id);
    bi.source = source;
    bi.body = b;
    if (b.has("tags")) for (const Json& t : b.get("tags").items()) bi.tags.push_back(t.str());
    biomes[bi.id] = bi;
    biome_order.push_back(bi.id);
  }
}

Json TileCatalog::biomes_json() const {
  Json arr = Json::array();
  for (const std::string& id : biome_order) {
    const Biome& b = biomes.at(id);
    Json o = Json::object();
    o.set("id", b.id); o.set("label_es", b.label_es);
    o.set("description", b.body.get_str("description", ""));
    Json tg = Json::array();
    for (const std::string& t : b.tags) tg.push(t);
    o.set("tags", tg);
    Json roles = Json::array();
    if (b.body.has("tiles")) for (const auto& m : b.body.get("tiles").members()) roles.push(m.first);
    o.set("roles", roles);
    Json st = Json::array();
    for (const char* sid : {"nuevo", "gastado", "musgoso", "ruinas"}) st.push(sid);
    o.set("states", st);
    if (const Json* pr = b.body.find("props")) o.set("props", *pr);
    arr.push(o);
  }
  return arr;
}

const Biome& TileCatalog::biome(const std::string& id) const {
  auto it = biomes.find(id);
  if (it == biomes.end()) throw Error(E_NOTFOUND, "bioma desconocido: " + id);
  return it->second;
}


// ---------------------------------------------------------------- estados de conservación
namespace {

BiomeState default_state(const std::string& id) {
  BiomeState s;
  s.id = id;
  auto W = [&](double age, double moss, double dirt, double cracks, double damage) {
    s.weathering.set("age", age); s.weathering.set("moss", moss); s.weathering.set("dirt", dirt); s.weathering.set("cracks", cracks); s.weathering.set("damage", damage);
  };
  if (id == "nuevo") { s.label_es = "Nuevo"; W(0, 0, 0, 0, 0); }
  else if (id == "gastado") { s.label_es = "Gastado"; W(0.45, 0.05, 0.40, 0.22, 0.05); }
  else if (id == "musgoso") { s.label_es = "Musgoso"; W(0.30, 0.75, 0.25, 0.12, 0.02); }
  else if (id == "ruinas") {
    s.label_es = "Ruinas"; W(0.65, 0.50, 0.45, 0.75, 0.45);
    s.rubble = 0.40; s.broken = 0.80;
    s.swaps.set("window_square", "window_broken");
    s.swaps.set("window_arched", "window_broken");
    s.swaps.set("window_stained", "window_broken");
    s.swaps.set("door_wood", "door_wood_broken");
    s.swaps.set("torch_lit", "torch");
  }
  else throw Error(E_ARG, "estado desconocido: '" + id + "' (nuevo, gastado, musgoso, ruinas)");
  return s;
}

BiomeState resolve_state(const Biome& b, const std::string& id) {
  BiomeState s = default_state(id);
  const Json* st = b.body.find("states");
  if (st && st->is_object() && st->has(id)) {
    const Json& o = st->get(id);
    if (!o.is_object()) throw Error(E_ASSET, b.source + ":" + b.id + ".states." + id + ": debe ser un objeto");
    for (const auto& m : o.members()) {
      if (m.first == "weathering") { for (const auto& w : m.second.members()) s.weathering.set(w.first, w.second); }
      else if (m.first == "swaps") { for (const auto& w : m.second.members()) s.swaps.set(w.first, w.second); }
      else if (m.first == "rubble") s.rubble = m.second.num();
      else if (m.first == "broken") s.broken = m.second.num();
      else if (m.first == "label_es") s.label_es = m.second.str();
      else throw Error(E_ASSET, b.source + ":" + b.id + ".states." + id + "." + m.first + ": clave desconocida (weathering, swaps, rubble, broken, label_es)");
    }
  }
  return s;
}

// multiplicadores de desgaste por tipo de generador (age, moss, dirt, cracks, damage)
void default_wx(const std::string& gen, double out[5]) {
  const double stone[5] = {1, 1, 1, 1, 1};
  const double* d = stone;
  static const double grass[5] = {0.4, 0, 0.7, 0, 0}, dirt[5] = {0.3, 0.4, 0.2, 0, 0}, liquid[5] = {0, 0, 0, 0, 0}, snow[5] = {0, 0, 0.5, 0, 0},
                      ice[5] = {0, 0, 0.2, 1, 0}, sand[5] = {0.3, 0, 0.4, 0, 0}, carpet[5] = {1, 0.3, 1, 0, 0.6}, rubble[5] = {0.5, 0.5, 0.5, 0, 0},
                      planks[5] = {1, 0.8, 1, 0.8, 0.6}, cave[5] = {1, 0.30, 1, 1, 1};
  if (gen == "grass") d = grass;
  else if (gen == "dirt") d = dirt;
  else if (gen == "water" || gen == "lava") d = liquid;
  else if (gen == "snow") d = snow;
  else if (gen == "ice") d = ice;
  else if (gen == "sand") d = sand;
  else if (gen == "carpet") d = carpet;
  else if (gen == "rubble" || gen == "rock") d = rubble;
  else if (gen == "planks") d = planks;
  else if (gen == "cave_rock" || gen == "gravel") d = cave;
  for (int i = 0; i < 5; i++) out[i] = d[i];
}

}  // namespace
BiomeState biome_default_state(const std::string& id) { return default_state(id); }
namespace {

const char* kRoleOrder[] = {"floor", "floor_alt", "floor_in", "path", "water", "edge", "wall", "rock"};

struct PackBuilder {
  const TileCatalog& cat;
  const Biome& bio;
  BiomeState st;
  int px;
  uint64_t seed;
  std::map<std::string, TileOut> cache;

  const Json& tiles() const { return bio.body.get("tiles"); }
  std::string where(const std::string& role) const { return bio.source + ":" + bio.id + ".tiles." + role; }
  bool has_role(const std::string& r) const { return bio.body.has("tiles") && tiles().has(r); }

  // Origen de un rol: receta + parámetros (de una entrada de tile 'entry' con su variación sembrada, o de 'recipe')
  struct Src { std::string recipe; Json params = Json::object(), explicit_params = Json::object(); };
  Src source(const std::string& role) const {
    const Json& e = tiles().get(role);
    Src s;
    if (e.has("entry")) {
      if (e.has("recipe")) throw Error(E_ASSET, where(role) + ": use 'entry' o 'recipe', no ambos");
      const std::string eid = e.get("entry").str();
      cat.entries_prepare();
      if (!cat.has_entry(eid)) throw Error(E_ASSET, where(role) + ".entry: entrada de tile desconocida '" + eid + "'");
      const TileEntry& en = cat.entry(eid);
      if (cat.entry_errors.count(eid)) throw Error(E_ASSET, where(role) + ".entry: " + cat.entry_errors.at(eid));
      if (en.type != "tile" && en.type != "wall") throw Error(E_ASSET, where(role) + ".entry: '" + eid + "' es de tipo " + en.type + " (se esperaba una textura o un muro)");
      s.recipe = en.eff_recipe;
      s.params = cat.entry_raw_params(eid, role_seed(role));
    } else {
      s.recipe = e.get_str("recipe", "");
    }
    if (e.has("params"))
      for (const auto& m : e.get("params").members()) { s.params.set(m.first, m.second); s.explicit_params.set(m.first, m.second); }
    return s;
  }

  Json overrides(const std::string& role) const {
    const Json& e = tiles().get(role);
    const Src src = source(role);
    Json ov = src.params;
    const TileRecipe& R = cat.recipe(src.recipe);
    double m[5];
    const Json* g = R.body.find("gen");
    default_wx(g ? g->get_str("type", "") : "", m);
    static const char* ch[5] = {"age", "moss", "dirt", "cracks", "damage"};
    const Json* wx = e.find("wx");
    for (int i = 0; i < 5; i++) {
      if (wx && wx->has(ch[i])) m[i] = wx->get_num(ch[i], m[i]);
      if (st.weathering.has(ch[i]) && m[i] > 0 && !src.explicit_params.has(ch[i])) {
        const double base = ov.has(ch[i]) ? ov.get_num(ch[i], 0) : 0;   // el desgaste propio de la entrada se suma al del estado
        ov.set(ch[i], std::min(1.0, base + st.weathering.get_num(ch[i], 0) * m[i]));
      }
    }
    return ov;
  }
  uint64_t role_seed(const std::string& role) const { return seed + (fnv1a64("role:" + role) % 100000ULL); }
  const TileOut& tile(const std::string& role) {
    auto it = cache.find(role);
    if (it != cache.end()) return it->second;
    const std::string rid = source(role).recipe;
    if (rid.empty()) throw Error(E_ASSET, where(role) + ": falta 'recipe' (o 'entry')");
    if (!cat.has_recipe(rid)) throw Error(E_ASSET, where(role) + ".recipe: receta de tile desconocida '" + rid + "'");
    TileOut o;
    try { o = cat.render(rid, overrides(role), role_seed(role), px); }
    catch (const Error& er) { throw Error(er.code, where(role) + ": " + er.what()); }
    return cache[role] = o;
  }
};

// Empaquetado en cuadrícula
struct Item { std::string name; std::vector<Image> frames; bool solid = false; int terrain = -1; };
void pack_grid(PackSource& ps, std::vector<TsTile>& tstiles, const std::vector<Item>& items, int px, int cols, bool solid_default) {
  int maxf = 1;
  for (const Item& it : items) maxf = std::max(maxf, (int)it.frames.size());
  int x = 0, y = 0, rowsn = 1;
  std::vector<std::pair<int, int>> pos;
  for (const Item& it : items) {
    const int nf = (int)it.frames.size();
    if (x + nf > cols) { x = 0; y++; }
    pos.push_back({x, y});
    x += nf;
    rowsn = std::max(rowsn, y + 1);
  }
  ps.atlas.w = cols * px;
  ps.atlas.h = rowsn * px;
  ps.atlas.rgba = std::vector<uint8_t>((size_t)ps.atlas.w * (size_t)ps.atlas.h * 4, 0);
  for (size_t i = 0; i < items.size(); i++) {
    const Item& it = items[i];
    for (size_t f = 0; f < it.frames.size(); f++) blit_over(ps.atlas, it.frames[f], (pos[i].first + (int)f) * px, pos[i].second * px);
    PackTile pt;
    pt.name = it.name; pt.source = 0; pt.ax = pos[i].first; pt.ay = pos[i].second;
    ps.tiles.push_back(pt);
    TsTile t;
    t.ax = pos[i].first; t.ay = pos[i].second; t.frames = (int)it.frames.size(); t.solid = it.solid || solid_default; t.terrain = it.terrain;
    if (it.terrain >= 0) t.bits.assign(8, it.terrain);
    t.note = it.name;
    tstiles.push_back(t);
  }
  (void)maxf;
}

Rgb avg_color(const Image& im) {
  long r = 0, g = 0, b = 0, n = 0;
  for (size_t i = 0; i < (size_t)im.w * (size_t)im.h; i++)
    if (im.rgba[i * 4 + 3]) { r += im.rgba[i * 4]; g += im.rgba[i * 4 + 1]; b += im.rgba[i * 4 + 2]; n++; }
  if (!n) return Rgb{{128, 128, 128}};
  return Rgb{{(int)(r / n), (int)(g / n), (int)(b / n)}};
}
}  // namespace

TilePack TileCatalog::build_pack(const std::string& biome_id, const std::string& state_id, int px, uint64_t seed) const {
  if (!tile_px_ok(px)) throw Error(E_ARG, "el tamaño de tile debe ser 16, 24, 32 o 64");
  const auto t0 = std::chrono::steady_clock::now();
  const Biome& bio = biome(biome_id);
  if (!bio.body.has("tiles") || !bio.body.get("tiles").is_object()) throw Error(E_ASSET, bio.source + ":" + bio.id + ": falta el objeto 'tiles'");
  static const char* bkeys[] = {"id", "label_es", "tags", "tiles", "props", "states", "terrain_names", "description", "style", "transitions", "scatter"};
  for (const auto& m : bio.body.members()) {
    bool ok = false;
    for (const char* k : bkeys) ok = ok || m.first == k;
    if (!ok) throw Error(E_ASSET, bio.source + ":" + bio.id + "." + m.first + ": clave desconocida (válidas: id, label_es, tags, tiles, props, states, terrain_names, description, style)");
  }
  const std::string art = bio.body.get_str("style", "toon");
  if (art != "toon" && art != "pixel") throw Error(E_ASSET, bio.source + ":" + bio.id + ".style: debe ser toon o pixel");
  const TileStyleScope style(pixel || art == "pixel");
  PackBuilder B{*this, bio, resolve_state(bio, state_id), px, seed, {}};
  TilePack P;
  P.biome = biome_id; P.state = state_id; P.px = px;
  P.st_rubble = B.st.rubble; P.st_broken = B.st.broken; P.st_cracks = B.st.weathering.get_num("cracks", 0); P.st_swaps = B.st.swaps;
  std::set<Rgb> pal;
  auto addpal = [&](const std::vector<Rgb>& v) { for (const Rgb& c : v) pal.insert(c); };
  const Json& T = bio.body.get("tiles");
  for (const auto& m : T.members()) {
    bool known = false;
    for (const char* r : kRoleOrder) known = known || m.first == r;
    if (!known && m.first.rfind("decor", 0) != 0)
      throw Error(E_ASSET, B.where(m.first) + ": rol desconocido (roles: floor, floor_alt, floor_in, path, water, edge, wall, rock, decor*)");
  }
  if (!B.has_role("floor")) throw Error(E_ASSET, bio.source + ":" + bio.id + ".tiles: falta el rol obligatorio 'floor'");
  const Json* tn = bio.body.find("terrain_names");
  auto terrain_name = [&](const std::string& role, const std::string& dflt) { return tn && tn->has(role) ? tn->get(role).str() : dflt; };

  // ---- terrenos
  std::map<std::string, int> terr;
  auto add_terrain = [&](const std::string& role, const std::string& dflt_name, const Image& sample) {
    terr[role] = (int)P.terrains.size();
    P.terrains.push_back({terrain_name(role, dflt_name), avg_color(sample)});
    P.terrain_roles.push_back(role);
  };
  static const char* dflt_names[] = {"Suelo", "Suelo alterno", "Interior", "Camino", "Agua", "Borde", "Muro", "Roca"};
  auto dname = [&](const std::string& r) { for (size_t i = 0; i < 8; i++) if (r == kRoleOrder[i]) return std::string(dflt_names[i]); return r; };
  add_terrain("floor", dname("floor"), B.tile("floor").frames[0]);
  for (const char* r : {"floor_alt", "path", "water", "edge"})
    if (B.has_role(r) && T.get(r).has("autotile")) add_terrain(r, dname(r), B.tile(r).frames[0]);

  // ---- suelos y tiles sueltos
  std::vector<Item> singles;
  singles.push_back({"floor", B.tile("floor").frames, false, terr["floor"]});
  addpal(B.tile("floor").palette);
  if (B.has_role("floor_in")) { singles.push_back({"floor_in", B.tile("floor_in").frames, false, -1}); addpal(B.tile("floor_in").palette); }
  for (const auto& m : T.members()) {
    const std::string& role = m.first;
    if (role == "floor" || role == "floor_in" || role == "wall") continue;
    if (role.rfind("decor", 0) == 0 || (role != "rock" && !m.second.has("autotile"))) {
      const TileOut& o = B.tile(role);
      P.decor_density[role] = m.second.get_num("density", 0.08);
      singles.push_back({role, o.frames, false, -1});
      addpal(o.palette);
      P.singles[role] = o.frames[0];
      if (o.frames.size() > 1) P.anims[role] = o.frames;
    }
  }
  for (const auto& kv : std::map<std::string, int>{{"floor", 0}, {"floor_in", 0}}) {
    (void)kv;
  }
  P.singles["floor"] = B.tile("floor").frames[0];
  if (B.tile("floor").frames.size() > 1) P.anims["floor"] = B.tile("floor").frames;
  if (B.has_role("floor_in")) { P.singles["floor_in"] = B.tile("floor_in").frames[0]; if (B.tile("floor_in").frames.size() > 1) P.anims["floor_in"] = B.tile("floor_in").frames; }

  // ---- rocas rompibles
  if (B.has_role("rock")) {
    const Json& e = T.get("rock");
    const std::string rid = B.source("rock").recipe;
    if (!has_recipe(rid)) throw Error(E_ASSET, B.where("rock") + ".recipe: receta desconocida '" + rid + "'");
    std::string rub = e.get_str("rubble", "");
    if (!rub.empty() && !has_recipe(rub)) throw Error(E_ASSET, B.where("rock") + ".rubble: receta desconocida '" + rub + "'");
    Breakable br;
    try { br = breakable(rid, B.overrides("rock"), rub, B.role_seed("rock"), px, 6); }
    catch (const Error& er) { throw Error(er.code, B.where("rock") + ": " + er.what()); }
    for (size_t i = 0; i < br.stages.size(); i++) singles.push_back({"rock_stage" + std::to_string(i), {br.stages[i]}, true, -1});
    if (!br.rubble.rgba.empty()) singles.push_back({"rubble", {br.rubble}, false, -1});
    singles.push_back({"rock_shatter", br.shatter, false, -1});
    for (size_t i = 0; i < br.stages.size(); i++) P.singles["rock_stage" + std::to_string(i)] = br.stages[i];
    if (!br.rubble.rgba.empty()) P.singles["rubble"] = br.rubble;
    P.strips["rock_shatter"] = br.shatter;
    addpal(br.palette);
  }
  if (B.st.rubble > 0 && !P.singles.count("rubble")) {
    // escombros de reserva para las ruinas: usa la receta del muro si hay 'rubble' declarado en wall
    if (B.has_role("wall") && T.get("wall").has("rubble")) {
      const std::string rid = T.get("wall").get_str("rubble", "");
      if (!has_recipe(rid)) throw Error(E_ASSET, B.where("wall") + ".rubble: receta desconocida '" + rid + "'");
      Json ov = Json::object();
      TileOut o = render(rid, ov, B.role_seed("wallrubble"), px);
      singles.push_back({"rubble", o.frames, false, -1});
      P.singles["rubble"] = o.frames[0];
      addpal(o.palette);
    }
  }

  // ---- autotiles
  int src_i = 0;
  PackSource ground;
  ground.name = "ground";
  std::vector<TsTile> ground_ts;
  pack_grid(ground, ground_ts, singles, px, 8, false);
  for (size_t i = 0; i < ground.tiles.size(); i++) ground.tiles[i].source = src_i;
  {
    TsSource ts;
    ts.png = bio.id + "_" + state_id + "_" + std::to_string(px) + "_ground.png";
    ts.px = px; ts.w = ground.atlas.w; ts.h = ground.atlas.h; ts.tiles = ground_ts; ts.mode = "blob47";
    P.ts_sources.push_back(ts);
    P.sources.push_back(ground);
    src_i++;
  }
  for (const char* role : {"floor_alt", "path", "water", "edge"}) {
    if (!B.has_role(role)) continue;
    const Json& e = T.get(role);
    if (!e.has("autotile")) {
      // sin autotile: tile suelto adicional
      continue;
    }
    AutoSpec spec;
    try { spec = autospec_from_json(e.get("autotile")); } catch (const Error& er) { throw Error(er.code, B.where(role) + ".autotile: " + er.what()); }
    const std::string over = e.get_str("over", "floor");
    const TileOut& a = B.tile(role);
    TileOut bt;
    int b_terrain = -1;
    if (!over.empty() && over != "none") {
      if (!B.has_role(over)) throw Error(E_ASSET, B.where(role) + ".over: el rol '" + over + "' no existe en el bioma");
      bt = B.tile(over);
      b_terrain = terr.count(over) ? terr[over] : -1;
    } else {
      spec.b_transparent = true;
    }
    AutoSet as = build_autoset(spec, a.frames, bt.frames, px, B.role_seed(role), a.fps);
    addpal(as.palette); addpal(a.palette); addpal(bt.palette);
    {
      std::set<Rgb> ps(as.palette.begin(), as.palette.end());
      for (const Rgb& c : a.palette) ps.insert(c);
      for (const Rgb& c : bt.palette) ps.insert(c);
      as.palette.assign(ps.begin(), ps.end());
    }
    PackSource ps;
    ps.name = std::string("autotile_") + role;
    ps.atlas = as.atlas;
    ps.frames = as.frames;
    ps.fps = a.fps;
    for (const AutoCell& c : as.cells) {
      PackTile pt;
      pt.name = std::string(role) + "_" + std::to_string(c.mask);
      pt.source = src_i; pt.ax = c.ax; pt.ay = c.ay;
      ps.tiles.push_back(pt);
    }
    TsSource ts;
    ts.png = bio.id + "_" + state_id + "_" + std::to_string(px) + "_" + role + ".png";
    ts.px = px; ts.w = as.atlas.w; ts.h = as.atlas.h; ts.mode = spec.mode; ts.fps = a.fps > 0 ? a.fps : 6;
    for (const AutoCell& c : as.cells) {
      TsTile t;
      t.ax = c.ax; t.ay = c.ay; t.frames = as.frames; t.terrain = terr[role];
      if (spec.mode == "blob47") {
        for (int b = 0; b < 8; b++) t.bits.push_back((c.mask & (1 << b)) ? terr[role] : b_terrain);
      } else {
        for (int b = 0; b < 4; b++) t.bits.push_back((c.mask & (1 << b)) ? terr[role] : b_terrain);
      }
      ts.tiles.push_back(t);
    }
    P.ts_sources.push_back(ts);
    P.sources.push_back(ps);
    P.autos[role] = as;
    src_i++;
  }

  // ---- muro
  if (B.has_role("wall")) {
    const Json& e = T.get("wall");
    const std::string rid = B.source("wall").recipe;
    if (!has_recipe(rid)) throw Error(E_ASSET, B.where("wall") + ".recipe: receta de muro desconocida '" + rid + "'");
    const TileRecipe& R = recipe(rid);
    double dh = R.body.has("wall") ? R.body.get("wall").get_num("height", 2) : 2;
    if (e.has("entry") && entry(e.get("entry").str()).height > 0) dh = entry(e.get("entry").str()).height;
    int H = (int)e.get_num("height", dh);
    try { P.wall = build_wall(*this, rid, B.overrides("wall"), B.role_seed("wall"), px, H); }
    catch (const Error& er) { throw Error(er.code, B.where("wall") + ": " + er.what()); }
    P.has_wall = true;
    addpal(P.wall.palette);
    if (e.has("features"))
      for (const auto& m : e.get("features").members()) {
        if (!wall_feature_exists(m.second.str())) throw Error(E_ASSET, B.where("wall") + ".features." + m.first + ": ornamento desconocido '" + m.second.str() + "'");
        P.feature_roles[m.first] = m.second.str();
      }
    // tapa (terreno "Muro")
    const AutoSet& caps = P.wall.caps;
    terr["wall"] = (int)P.terrains.size();
    P.terrains.push_back({terrain_name("wall", "Muro"), avg_color(caps.cells.back().frames[0])});
    P.terrain_roles.push_back("wall");
    PackSource ps;
    ps.name = "wall_cap";
    ps.atlas = caps.atlas;
    TsSource ts;
    ts.png = bio.id + "_" + state_id + "_" + std::to_string(px) + "_wall_cap.png";
    ts.px = px; ts.w = caps.atlas.w; ts.h = caps.atlas.h; ts.mode = "blob47";
    for (const AutoCell& c : caps.cells) {
      PackTile pt;
      pt.name = "cap_" + std::to_string(c.mask); pt.source = src_i; pt.ax = c.ax; pt.ay = c.ay;
      ps.tiles.push_back(pt);
      TsTile t;
      t.ax = c.ax; t.ay = c.ay; t.terrain = terr["wall"]; t.solid = true;
      for (int b = 0; b < 8; b++) t.bits.push_back((c.mask & (1 << b)) ? terr["wall"] : -1);
      ts.tiles.push_back(t);
    }
    P.ts_sources.push_back(ts);
    P.sources.push_back(ps);
    src_i++;
    // frentes y ornamentos
    std::vector<Item> items;
    for (int k = 0; k < H; k++)
      for (int l = 0; l < 3; l++)
        for (int r = 0; r < 3; r++) {
          const std::string key = "r" + std::to_string(k) + "_L" + std::to_string(l) + "R" + std::to_string(r);
          items.push_back({"face_" + key, {P.wall.face.at(key)}, true, -1});
        }
    for (const auto& kv : P.wall.features)
      for (int k = 0; k < H; k++) items.push_back({kv.first + "_r" + std::to_string(k), {kv.second[(size_t)k]}, kv.first != "arch_open", -1});
    items.push_back({"wall_shadow", {P.wall.shadow}, false, -1});
    PackSource fs;
    fs.name = "wall_face";
    std::vector<TsTile> fts;
    pack_grid(fs, fts, items, px, 9, false);
    for (auto& t : fs.tiles) t.source = src_i;
    TsSource ts2;
    ts2.png = bio.id + "_" + state_id + "_" + std::to_string(px) + "_wall_face.png";
    ts2.px = px; ts2.w = fs.atlas.w; ts2.h = fs.atlas.h; ts2.tiles = fts;
    P.ts_sources.push_back(ts2);
    P.sources.push_back(fs);
    src_i++;
  }
  // props
  if (const Json* pr = bio.body.find("props")) {
    if (pr->has("categories")) for (const Json& c : pr->get("categories").items()) P.prop_categories.push_back(c.str());
    if (pr->has("tags")) for (const Json& c : pr->get("tags").items()) P.prop_tags.push_back(c.str());
  }
  P.palette.assign(pal.begin(), pal.end());

  // ---- metadatos
  Json meta = Json::object();
  meta.set("biome", biome_id); meta.set("label_es", bio.label_es); meta.set("state", state_id); meta.set("state_label_es", B.st.label_es);
  meta.set("tile_size", px); meta.set("seed", Json::uint(seed));
  Json terrs = Json::array();
  for (size_t i = 0; i < P.terrains.size(); i++) {
    Json t = Json::object();
    t.set("id", (int)i); t.set("name", P.terrains[i].name); t.set("role", P.terrain_roles[i]); t.set("color", hex_string(P.terrains[i].color));
    terrs.push(t);
  }
  meta.set("terrain_set", Json::object());
  meta.get("terrain_set");
  meta.set("terrains", terrs);
  Json srcs = Json::array();
  for (size_t i = 0; i < P.sources.size(); i++) {
    Json s = Json::object();
    s.set("name", P.sources[i].name); s.set("png", P.ts_sources[i].png); s.set("width", P.ts_sources[i].w); s.set("height", P.ts_sources[i].h);
    s.set("mode", P.ts_sources[i].mode);
    Json ts = Json::array();
    for (size_t k = 0; k < P.ts_sources[i].tiles.size(); k++) {
      const TsTile& t = P.ts_sources[i].tiles[k];
      Json o = Json::object();
      o.set("name", k < P.sources[i].tiles.size() ? P.sources[i].tiles[k].name : std::string("?"));
      o.set("atlas", Json::vec3(t.ax, t.ay, 0));
      if (t.frames > 1) o.set("frames", t.frames);
      if (t.terrain >= 0) {
        o.set("terrain", t.terrain);
        Json bits = Json::array();
        for (int b : t.bits) bits.push(b);
        o.set("peering", bits);
      }
      if (t.solid) o.set("solid", true);
      ts.push(o);
    }
    s.set("tiles", ts);
    srcs.push(s);
  }
  meta.set("sources", srcs);
  Json pj = Json::object();
  Json pc = Json::array(), ptg = Json::array();
  for (const auto& c : P.prop_categories) pc.push(c);
  for (const auto& c : P.prop_tags) ptg.push(c);
  pj.set("categories", pc); pj.set("tags", ptg);
  if (const Json* pr = bio.body.find("props")) pj.set("density", pr->get_num("density", 0.1));
  meta.set("props", pj);
  if (P.has_wall) {
    Json w = Json::object();
    w.set("height", P.wall.height);
    Json fe = Json::array();
    for (const auto& kv : P.wall.features) fe.push(kv.first);
    w.set("features", fe);
    w.set("face_variants", "r<fila>_L<izq>R<der>: 0 continúa, 1 abierto, 2 pegado a otro muro");
    meta.set("wall", w);
  }
  Json pal_j = Json::array();
  for (const Rgb& c : P.palette) pal_j.push(hex_string(c));
  meta.set("palette", pal_j);
  if (organic) {
    std::vector<std::string> roles, recs;
    std::vector<Json> pars;
    std::vector<uint64_t> seeds;
    for (const char* r : {"floor", "floor_alt", "path", "water", "edge", "floor_in"}) {
      if (!B.has_role(r)) continue;
      if (std::string(r) != "floor" && std::string(r) != "floor_in" && !T.get(r).has("autotile")) continue;
      roles.push_back(r); recs.push_back(B.source(r).recipe); pars.push_back(B.overrides(r)); seeds.push_back(B.role_seed(r));
      // ajustes solo para el modo orgánico (p. ej. menos hojarasca horneada: ya la pone la capa de detalles)
      const Json* tr = bio.body.find("transitions");
      if (tr && tr->has("params") && tr->get("params").has(r))
        for (const auto& m : tr->get("params").get(r).members()) pars.back().set(m.first, m.second);
    }
    build_organic(*this, bio, P, seed, roles, recs, pars, seeds);
  }
  P.meta = meta;
  P.seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
  return P;
}

}  // namespace pm
