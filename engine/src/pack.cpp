// © 2026 Byleem Codex.
#include "pack.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <set>
#include "archetypes.hpp"
#include "export.hpp"
#include "session.hpp"

namespace pm {

namespace {

void write_bytes(const std::string& path, const void* data, size_t n) {
  std::filesystem::create_directories(std::filesystem::path(path).parent_path());
  std::ofstream f(path, std::ios::binary);
  if (!f) throw Error(E_IO, "no se pudo escribir " + path);
  f.write((const char*)data, (std::streamsize)n);
}

size_t write_png_file(const std::string& path, const Image& im) {
  const std::vector<uint8_t> png = encode_png(im.rgba.data(), im.w, im.h);
  write_bytes(path, png.data(), png.size());
  return png.size();
}

Image hstrip(const std::vector<Image>& fr) {
  Image o;
  if (fr.empty()) return o;
  o.w = 0; o.h = fr[0].h;
  for (const Image& f : fr) o.w += f.w;
  o.rgba.assign((size_t)o.w * (size_t)o.h * 4, 0);
  int x0 = 0;
  for (const Image& f : fr) {
    for (int y = 0; y < f.h && y < o.h; y++) std::memcpy(&o.rgba[((size_t)y * (size_t)o.w + (size_t)x0) * 4], &f.rgba[(size_t)y * (size_t)f.w * 4], (size_t)f.w * 4);
    x0 += f.w;
  }
  return o;
}

bool is_break_anim(const std::string& name, const std::string& effect) {
  static const std::set<std::string> names = {"break", "crack", "cracking", "shatter", "fall", "destroy", "burn", "hit"};
  return !effect.empty() || names.count(name) > 0;
}
bool is_destruction_anim(const std::string& name, const std::string& effect) {
  static const std::set<std::string> names = {"break", "crack", "cracking", "shatter", "fall", "destroy"};
  return !effect.empty() ? effect == "shatter" || name == "cracking" || name == "crack" : names.count(name) > 0;
}

std::string safe_id(std::string s) {
  for (char& c : s) if (c == '/' || c == '\\' || c == ':' || c == ' ') c = '_';
  return s;
}

struct SpriteSheet {
  Image img;
  int fw = 0, fh = 0, views = 8;
  std::vector<int> view_map;      // vista lógica k (0..7) -> fila almacenada
  Json anims = Json::object();
  Json info;                      // size_m, anchor, ...
  bool breakable = false;
  std::vector<std::string> break_anims;
};

bool frames_equal(const FrameSet& fs, size_t ci, size_t a, size_t b) {
  for (size_t f = 0; f < fs.data[ci][a].size(); f++)
    if (fs.data[ci][a][f] != fs.data[ci][b][f]) return false;
  return true;
}

// Vistas únicas: 1 si las 8 vistas son idénticas en todos los clips; 4 si la vista k+4 repite la k (simetría de 180 grados).
int unique_views(const FrameSet& fs, size_t nclips, size_t ndirs) {
  if (ndirs != 8) return (int)ndirs;
  bool all_same = true, half = true;
  for (size_t ci = 0; ci < nclips; ci++) {
    for (size_t k = 1; k < 8 && all_same; k++) if (!frames_equal(fs, ci, 0, k)) all_same = false;
    for (size_t k = 0; k < 4 && half; k++) if (!frames_equal(fs, ci, k, k + 4)) half = false;
  }
  return all_same ? 1 : (half ? 4 : 8);
}

SpriteSheet make_sheet(const std::shared_ptr<Asset>& asset, const SessionOptions& so0, int forced_views, const std::vector<std::string>& keep = {}) {
  SessionOptions so = so0;
  so.real_scale = true;
  so.ndirs = 8;
  // solo las animaciones propias del asset (sin las transiciones generadas)
  so.anims.clear();
  const Json anl = asset_animations(*asset);
  Json effects = Json::object();
  for (const Json& a : anl.items()) {
    const std::string nm = a.get("name").str();
    if (!keep.empty() && std::find(keep.begin(), keep.end(), nm) == keep.end()) continue;
    so.anims.push_back(nm); effects.set(nm, a.get("effect"));
  }
  if (so.anims.empty())   // la lista blanca no coincide con ninguna animación: se conservan todas
    for (const Json& a : anl.items()) { so.anims.push_back(a.get("name").str()); effects.set(a.get("name").str(), a.get("effect")); }
  Session s(asset, false, 0, so);
  FrameSet fs = s.render_all(so.jobs);
  SpriteSheet sh;
  sh.fw = s.width(); sh.fh = s.height();
  const size_t nc = s.clip_count(), nd = s.dirs.size();
  int uv = unique_views(fs, nc, nd);
  if (forced_views == 1 || forced_views == 4) uv = std::min(uv == 8 ? forced_views : uv, forced_views);
  sh.views = uv;
  for (int k = 0; k < 8; k++) sh.view_map.push_back(uv == 1 ? 0 : (uv == 4 ? k % 4 : k));
  int cols = 0;
  for (size_t ci = 0; ci < nc; ci++) cols = std::max(cols, s.clip(ci).frames);
  sh.img.w = sh.fw * cols;
  sh.img.h = sh.fh * (int)nc * uv;
  sh.img.rgba.assign((size_t)sh.img.w * (size_t)sh.img.h * 4, 0);
  for (size_t ci = 0; ci < nc; ci++) {
    const Clip& c = s.clip(ci);
    for (int v = 0; v < uv; v++)
      for (int f = 0; f < c.frames; f++) {
        const std::vector<uint8_t>& src = fs.data[ci][(size_t)v][(size_t)f];
        const int row = (int)ci * uv + v;
        for (int y = 0; y < sh.fh; y++)
          std::memcpy(&sh.img.rgba[((size_t)(row * sh.fh + y) * (size_t)sh.img.w + (size_t)f * (size_t)sh.fw) * 4], &src[(size_t)y * (size_t)sh.fw * 4], (size_t)sh.fw * 4);
      }
    const std::string eff = effects.has(c.name) ? effects.get(c.name).str() : "";
    Json e = Json::object();
    e.set("row", (int)ci * uv);
    e.set("frames", c.frames);
    e.set("fps", c.fps_int ? Json((int64_t)c.fps) : Json(c.fps));
    e.set("loop", c.loop);
    if (!eff.empty()) e.set("effect", eff);
    const bool brk = is_break_anim(c.name, eff);
    if (brk) e.set("break", true);
    if (is_destruction_anim(c.name, eff)) { sh.breakable = true; sh.break_anims.push_back(c.name); }
    sh.anims.set(c.name, e);
  }
  Json sm = Json::array();
  for (int i = 0; i < 3; i++) sm.push(py_round_digits(s.size_m[i], 3));
  sh.info = Json::object();
  sh.info.set("size_m", sm);
  const RenderConfig& cfg = s.renderer->config();
  sh.info.set("anchor_px", Json::vec3(cfg.anchor[0], cfg.anchor[1], 0));
  Json ap = Json::array(); ap.push(cfg.anchor[0]); ap.push(cfg.anchor[1]);
  sh.info.set("anchor_px", ap);
  return sh;
}

Json sprite_json(const std::string& id, const std::string& label, const std::string& category, const std::string& png, const SpriteSheet& sh,
                 const std::vector<std::string>& tags) {
  Json o = Json::object();
  o.set("id", id);
  o.set("label_es", label);
  o.set("category", category);
  o.set("png", png);
  o.set("frame_w", sh.fw);
  o.set("frame_h", sh.fh);
  o.set("views", sh.views);
  Json vm = Json::array();
  for (int v : sh.view_map) vm.push(v);
  o.set("view_map", vm);
  o.set("anims", sh.anims);
  o.set("size_m", sh.info.get("size_m"));
  o.set("anchor_px", sh.info.get("anchor_px"));
  o.set("breakable", sh.breakable);
  if (!sh.break_anims.empty()) { Json b = Json::array(); for (const auto& n : sh.break_anims) b.push(n); o.set("break_anims", b); }
  Json t = Json::array();
  std::set<std::string> seen;
  for (const auto& x : tags) if (seen.insert(x).second) t.push(x);
  o.set("tags", t);
  return o;
}

std::string role_kind(const std::string& role) {
  if (role == "water") return "liquid";
  if (role == "edge" || role.rfind("decor", 0) == 0) return "decal";
  if (role == "rock") return "rock";
  if (role == "wall") return "wall";
  return "floor";
}

// Atlas orgánicos y detalles de un bioma en tiles/<bioma>.*; devuelve la tabla de reglas con rutas relativas al paquete.
Json organic_json(const TilePack& p, const std::string& out, const std::string& base, size_t& bytes) {
  const std::string dir = out + "/tiles";
  std::filesystem::create_directories(dir);
  export_organic(p, dir, base);
  const std::string table = dir + "/" + base + "_organico.json";
  std::string text, err;
  {
    std::ifstream f(table, std::ios::binary);
    text.assign(std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>());
  }
  Json j;
  if (!Json::parse(text.data(), text.size(), j, err)) throw Error(E_IO, table + ": " + err);
  std::filesystem::remove(table);   // la tabla va dentro del manifest
  auto rel = [&](Json& o, const char* key) {
    if (!o.has(key)) return;
    const std::string nm = o.get(key).str();
    bytes += (size_t)std::filesystem::file_size(dir + "/" + nm);
    o.set(key, "tiles/" + nm);
  };
  rel(j, "orilla");
  rel(j, "interior");
  Json layers = Json::array();
  for (const Json& x : j.get("capas").items()) {
    Json o = x;
    rel(o, "superbloque");
    rel(o, "atlas");
    layers.push(o);
  }
  j.set("capas", layers);
  Json rules = Json::array();
  const Json& det = j.get("detalles");
  for (size_t i = 0; i < det.items().size(); i++) {
    Json o = det.items()[i];
    rel(o, "atlas");
    o.set("impulso", p.organic.scatter[i].boost);
    o.set("solo_cerca", p.organic.scatter[i].only);
    rules.push(o);
  }
  j.set("detalles", rules);
  return j;
}

}  // namespace

PackSummary build_pack(const Catalog& cat, const TileCatalog* tcat, const PackRequest& req, const std::function<void(const std::string&)>& log) {
  if (req.res != 16 && req.res != 32 && req.res != 48 && req.res != 64) throw Error(E_ARG, "res debe ser 16, 32, 48 o 64");
  if (req.out.empty()) throw Error(E_ARG, "falta el directorio de salida");
  if (!cat.real_table().loaded()) throw Error(E_ASSET, "falta catalog/escala_real.json: el paquete necesita la tabla de escala real");
  PackSummary sum;
  const double ppm = req.res / 2.0;
  const int tile_px = std::max(16, req.res / 2);   // 1 tile = 1 m salvo a res 16 (los tiles empiezan en 16 px: 1 tile = 2 m)
  const std::string out = req.out;
  std::filesystem::create_directories(out);
  auto say = [&](const std::string& m) { if (log) log(m); };

  Json manifest = Json::object();
  manifest.set("version", 1);
  manifest.set("res", req.res);
  manifest.set("px_per_m", ppm);
  manifest.set("tile_px", tile_px);
  manifest.set("tile_m", tile_px / ppm);
  manifest.set("camera_pitch_deg", cat.real_table().camera_pitch_deg());
  manifest.set("view_step_deg", 45);
  manifest.set("view_order", "k = índice de la dirección: azimut de cámara -45*k grados (0 frente/abajo, 1 abajo-derecha, 2 derecha, 3 arriba-derecha, 4 arriba/espalda, 5 arriba-izquierda, 6 izquierda, 7 abajo-izquierda)");
  manifest.set("sheet_layout", "fila = indice_anim*views + vista_almacenada (la vista lógica k usa view_map[k]); columnas = fotogramas; celdas de frame_w x frame_h; el suelo (anchor_px) es el mismo en todas las celdas");

  // ---- sprites del catálogo
  std::vector<const CatalogEntry*> sel;
  {
    std::set<std::string> seen;
    auto add = [&](const CatalogEntry* e) { if (seen.insert(e->id).second) sel.push_back(e); };
    if (req.ids.empty() && req.categories.empty()) for (const CatalogEntry& e : cat.entries()) add(&e);
    for (const std::string& id : req.ids) add(&cat.entry(id));
    for (const std::string& c : req.categories) {
      const auto v = cat.entries_in(c, true);
      if (v.empty()) throw Error(E_NOTFOUND, "no hay entradas en la categoría '" + c + "'");
      for (const CatalogEntry* e : v) add(e);
    }
  }
  Json sprites = Json::array();
  for (const CatalogEntry* e : sel) {
    std::shared_ptr<Asset> asset = cat.build(e->id, Json::object(), false, 0, req.res);
    SessionOptions so;
    so.preset = "default";
    so.size = req.res;
    so.jobs = req.jobs;
    so.pixel = req.pixel;
    SpriteSheet sh = make_sheet(asset, so, 0, req.keep_anims);
    std::vector<uint8_t> png = encode_png(sh.img.rgba.data(), sh.img.w, sh.img.h);
    // tope de tamaño por hoja: se guardan menos vistas (4 y luego 1) en objetos casi simétricos
    for (int fv : {4, 1}) {
      if (req.max_sheet_kb <= 0 || png.size() <= (size_t)req.max_sheet_kb * 1024 || sh.views <= fv) continue;
      sh = make_sheet(asset, so, fv, req.keep_anims);
      png = encode_png(sh.img.rgba.data(), sh.img.w, sh.img.h);
      say("aviso: " + e->id + " supera " + std::to_string(req.max_sheet_kb) + " KiB: se guardan " + std::to_string(sh.views) + " vistas");
    }
    const std::string rel = "sprites/" + safe_id(e->id) + ".png";
    write_bytes(out + "/" + rel, png.data(), png.size());
    sum.bytes += png.size();
    std::string c = e->category;
    const Recipe& r = cat.recipes().get(e->recipe);
    if (c.empty()) c = r.category;
    std::vector<std::string> tags = e->tags;
    tags.insert(tags.end(), r.tags.begin(), r.tags.end());
    sprites.push(sprite_json(e->id, e->label_es, c, rel, sh, tags));
    sum.sprites++;
    if (sum.sprites % 25 == 0) say("sprites: " + std::to_string(sum.sprites) + "/" + std::to_string(sel.size()));
  }
  manifest.set("sprites", sprites);

  // ---- personajes (arquetipos): 8 direcciones y marchas
  Json chars = Json::array();
  for (const std::string& spec : req.characters) {
    if (spec.empty() || spec == "none") continue;
    // "arquetipo" o "arquetipo:semilla[:rol]" (p. ej. persona:7:herrero)
    std::string name = spec, role;
    bool has_seed = false;
    uint64_t seed = 0;
    if (const size_t c1 = spec.find(':'); c1 != std::string::npos) {
      name = spec.substr(0, c1);
      const size_t c2 = spec.find(':', c1 + 1);
      const std::string sd = spec.substr(c1 + 1, c2 == std::string::npos ? std::string::npos : c2 - c1 - 1);
      if (!sd.empty()) { has_seed = true; seed = std::stoull(sd); }
      if (c2 != std::string::npos) role = spec.substr(c2 + 1);
    }
    Json extra = Json::object();
    if (!role.empty()) extra.set("role", role);
    std::shared_ptr<Asset> asset = cat.build_archetype(name, has_seed, seed, extra);
    SessionOptions so;
    so.preset = "paradice";
    so.size = req.res;
    so.jobs = req.jobs;
    so.pixel = req.pixel;
    SpriteSheet sh = make_sheet(asset, so, 0);
    const std::string rel = "characters/" + safe_id(spec) + ".png";
    sum.bytes += write_png_file(out + "/" + rel, sh.img);
    std::vector<std::string> tags = {"personaje", name};
    if (!role.empty()) tags.push_back(role);
    Json cj = sprite_json(safe_id(spec), spec, "personajes", rel, sh, tags);
    cj.set("directions", [] { Json d = Json::array(); for (const Direction& x : make_directions(8)) d.push(x.name); return d; }());
    chars.push(cj);
    sum.characters++;
  }
  manifest.set("characters", chars);

  // ---- tiles y biomas
  Json tiles = Json::array();
  Json biomes = Json::array();
  auto add_tile = [&](const std::string& id, const std::string& kind, const std::string& type, const Image& img, int frames, double fps, const std::string& autotile,
                      const Json& atlas, const std::string& label) {
    const std::string rel = "tiles/" + safe_id(id) + ".png";
    sum.bytes += write_png_file(out + "/" + rel, img);
    Json t = Json::object();
    t.set("id", id); t.set("label_es", label); t.set("png", rel); t.set("kind", kind); t.set("type", type);
    t.set("tile_px", tile_px); t.set("frames", frames); t.set("fps", fps);
    t.set("autotile", autotile);
    t.set("atlas", atlas);
    tiles.push(t);
    sum.tiles++;
  };
  auto atlas_of = [&](const AutoSet& as) {
    Json a = Json::object();
    a.set("mode", as.spec.mode); a.set("cols", as.cols); a.set("rows", as.rows); a.set("frames_per_tile", as.frames);
    Json cells = Json::array();
    for (const AutoCell& c : as.cells) { Json o = Json::object(); o.set("mask", c.mask); o.set("x", c.ax); o.set("y", c.ay); cells.push(o); }
    a.set("cells", cells);
    a.set("mask_bits", as.spec.mode == "blob47" ? "N=1,NE=2,E=4,SE=8,S=16,SW=32,W=64,NW=128 (bit = vecino del mismo terreno)" : "TL=1,TR=2,BL=4,BR=8");
    return a;
  };
  if (!req.tiles.empty() || !req.biomes.empty()) {
    if (!tcat) throw Error(E_ASSET, "no se cargó el catálogo de tiles");
    if (tile_px != req.res / 2) say("aviso: a res 16 los tiles miden 16 px (1 tile = 2 m): no hay tiles de 8 px");
  }
  for (const std::string& id : req.tiles) {
    const TileEntry& te = tcat->entry(id);
    const EntryBuild b = tcat->entry_build(id, Json::object(), req.seed, tile_px);
    if (b.type == "tile") add_tile(id, te.kind, b.type, hstrip(b.tile.frames), (int)b.tile.frames.size(), b.tile.fps, "none", Json::object(), te.label_es);
    else if (b.type == "pair") add_tile(id, te.kind, b.type, b.autoset.atlas, b.autoset.frames, b.autoset.fps, b.autoset.spec.mode, atlas_of(b.autoset), te.label_es);
    else if (b.type == "rails") add_tile(id, te.kind, b.type, b.rails.atlas, 1, 0, "none", Json::object(), te.label_es);
    else add_tile(id, te.kind.empty() ? "wall" : te.kind, b.type, wall_sheet(b.wall), 1, 0, "none", Json::object(), te.label_es);
  }
  for (const std::string& bid : req.biomes) {
    const Biome& bio = tcat->biome(bid);
    const TilePack p = tcat->build_pack(bid, req.biome_state, tile_px, req.seed);
    Json roles = Json::object();
    auto role_id = [&](const std::string& r) { return bid + "." + r; };
    for (const auto& kv : p.singles) {
      const std::string& name = kv.first;
      if (name.rfind("rock_stage", 0) == 0 || name == "rubble") continue;
      const bool anim = p.anims.count(name) > 0;
      const std::vector<Image> fr = anim ? p.anims.at(name) : std::vector<Image>{kv.second};
      add_tile(role_id(name), role_kind(name), "tile", hstrip(fr), (int)fr.size(), anim ? 6.0 : 0.0, "none", Json::object(), bio.label_es + ": " + name);
      roles.set(name, role_id(name));
    }
    for (const auto& kv : p.autos) {
      const std::string& role = kv.first;
      add_tile(role_id(role), role_kind(role), "autotile", kv.second.atlas, kv.second.frames, kv.second.fps, kv.second.spec.mode, atlas_of(kv.second), bio.label_es + ": " + role);
      roles.set(role, role_id(role));
    }
    if (p.singles.count("rock_stage0")) {   // rocas rompibles: 4 etapas de grietas + tira de rotura + escombros
      std::vector<Image> st;
      for (int i = 0; p.singles.count("rock_stage" + std::to_string(i)); i++) st.push_back(p.singles.at("rock_stage" + std::to_string(i)));
      Json at = Json::object(); at.set("stages", (int)st.size());
      add_tile(role_id("rock"), "rock", "breakable", hstrip(st), (int)st.size(), 0, "none", at, bio.label_es + ": roca");
      roles.set("rock", role_id("rock"));
      if (p.strips.count("rock_shatter")) {
        add_tile(role_id("rock_shatter"), "rock_break", "strip", hstrip(p.strips.at("rock_shatter")), (int)p.strips.at("rock_shatter").size(), 10.0, "none", Json::object(), bio.label_es + ": rotura de roca");
        roles.set("rock_shatter", role_id("rock_shatter"));
      }
    }
    if (p.singles.count("rubble")) {
      add_tile(role_id("rubble"), "decal", "tile", p.singles.at("rubble"), 1, 0, "none", Json::object(), bio.label_es + ": escombros");
      roles.set("rubble", role_id("rubble"));
    }
    if (p.has_wall) {
      add_tile(role_id("wall"), "wall", "wall", wall_sheet(p.wall), 1, 0, "none", Json::object(), bio.label_es + ": muro");
      roles.set("wall", role_id("wall"));
    }
    Json bj = Json::object();
    bj.set("id", bio.id); bj.set("label_es", bio.label_es);
    Json tg = Json::array(); for (const auto& t : bio.tags) tg.push(t);
    bj.set("tags", tg);
    bj.set("state", req.biome_state);
    bj.set("roles", roles);
    if (bio.body.has("description")) bj.set("description", bio.body.get("description"));
    if (bio.body.has("props")) bj.set("props", bio.body.get("props"));
    Json tr = Json::array();
    for (size_t i = 0; i < p.terrain_roles.size(); i++) tr.push(p.terrain_roles[i]);
    bj.set("terrains", tr);
    if (p.organic.on) bj.set("organic", organic_json(p, out, safe_id(bid), sum.bytes));
    biomes.push(bj);
    sum.biomes++;
  }
  manifest.set("tiles", tiles);
  manifest.set("biomes", biomes);
  const std::string text = manifest.dump(1) + "\n";
  write_bytes(out + "/manifest.json", text.data(), text.size());
  sum.bytes += text.size();
  return sum;
}

}  // namespace pm
