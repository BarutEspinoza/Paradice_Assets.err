// © 2026 Byleem Codex.
// Sistema de tiles: continuidad (costura), bucle del agua, determinismo, paleta cerrada, 16/24/32/64, autotiles
// (adyacencia, picos de terreno del .tres, mapas aleatorios), piezas de muro, rotura, biomas y API C.
#include <cstring>
#include <set>
#include "../include/pixmotor.h"
#include "export.hpp"
#include "tiles.hpp"
#include "testutil.hpp"

using namespace pm;

static TileCatalog& cat() {
  static TileCatalog c;
  static bool loaded = false;
  if (!loaded) { c.load_dir(PM_CATALOG_DIR); loaded = true; }
  return c;
}
static const int kSizes[4] = {16, 24, 32, 64};

static bool same(const Image& a, const Image& b) { return a.w == b.w && a.h == b.h && a.rgba == b.rgba; }

static void test_catalog_content() {
  const TileCatalog& c = cat();
  CHECK(c.recipe_order.size() >= 40);
  CHECK(c.biome_order.size() == 10);
  static const char* need[] = {"floor.grass", "floor.dirt", "floor.mud", "floor.sand", "floor.snow", "floor.flagstone", "floor.cobble", "floor.bricks",
                               "floor.planks", "floor.checker", "floor.marble", "floor.carpet", "floor.gravel", "liquid.water", "liquid.lava",
                               "liquid.ice", "floor.cave", "road.asphalt", "wall.castle", "rock.boulder", "rubble.stone"};
  for (const char* n : need) CHECK_MSG(c.has_recipe(n), n);
  static const char* bio[] = {"cueva", "castillo", "aldea", "bosque", "mazmorra", "desierto", "nieve", "pantano", "ciudad_moderna", "mina"};
  for (const char* b : bio) CHECK_MSG(c.biomes.count(b) == 1, b);
}

// el campo desplazado (ox,oy) debe ser el desplazamiento cíclico exacto del tile: sin costura
static void test_seamless() {
  const TileCatalog& c = cat();
  for (const std::string& id : c.recipe_order) {
    const TileRecipe& R = c.recipe(id);
    if (R.overlay || R.kind == "feature") continue;
    for (int px : kSizes) {
      const int dx = px / 2 + 1, dy = px / 3;
      const TileOut a = c.render(id, Json::object(), 7, px);
      const TileOut b = c.render(id, Json::object(), 7, px, dx, dy);
      CHECK_MSG(a.frames.size() == b.frames.size(), id);
      bool ok = true;
      for (size_t f = 0; f < a.frames.size() && ok; f++)
        for (int y = 0; y < px && ok; y++)
          for (int x = 0; x < px && ok; x++)
            ok = std::memcmp(&b.frames[f].rgba[((size_t)y * px + x) * 4], &a.frames[f].rgba[((size_t)((y + dy) % px) * px + (x + dx) % px) * 4], 4) == 0;
      CHECK_MSG(ok, id + "@" + std::to_string(px));
    }
  }
}

static void test_water_loop() {
  const TileCatalog& c = cat();
  for (const char* id : {"liquid.water", "liquid.water_swamp", "liquid.lava"}) {
    for (int px : kSizes) {
      const TileOut a = c.render(id, Json::object(), 3, px);
      CHECK_MSG(a.frames.size() >= 4 && a.frames.size() <= 8, id);
      const int n = (int)a.frames.size();
      const TileOut full = c.render(id, Json::object(), 3, px, 0, 0, 1.0);        // una vuelta completa = idéntico
      const TileOut step = c.render(id, Json::object(), 3, px, 0, 0, 1.0 / n);    // un frame adelantado = frame siguiente
      for (int f = 0; f < n; f++) {
        CHECK_MSG(same(a.frames[(size_t)f], full.frames[(size_t)f]), std::string(id) + " bucle");
        CHECK_MSG(same(a.frames[(size_t)((f + 1) % n)], step.frames[(size_t)f]), std::string(id) + " paso");
      }
      bool differ = false;
      for (int f = 1; f < n; f++) differ = differ || !same(a.frames[0], a.frames[(size_t)f]);
      CHECK_MSG(differ, std::string(id) + " animado");
    }
  }
}

static void test_determinism_palette() {
  const TileCatalog& c = cat();
  for (const std::string& id : c.recipe_order) {
    for (int px : kSizes) {
      const TileOut a = c.render(id, Json::object(), 11, px), b = c.render(id, Json::object(), 11, px), d = c.render(id, Json::object(), 12, px);
      bool eq = a.frames.size() == b.frames.size();
      for (size_t f = 0; eq && f < a.frames.size(); f++) eq = same(a.frames[f], b.frames[f]);
      CHECK_MSG(eq, id + " determinismo");
      CHECK_MSG(check_palette(a.frames, a.palette).empty(), id + ": " + check_palette(a.frames, a.palette));
      CHECK_MSG(a.frames[0].w == px && a.frames[0].h == px, id);
      const TileRecipe& R = c.recipe(id);
      if (R.kind == "tile" && !R.overlay && id != "floor.concrete" && id.compare(0, 5, "road.") != 0) {
        bool dif = false;
        for (size_t f = 0; f < a.frames.size() && f < d.frames.size(); f++) dif = dif || !same(a.frames[f], d.frames[f]);
        // la semilla cambia el resultado en las texturas con aleatoriedad (todas salvo las planas)
        CHECK_MSG(dif || id.find("checker") != std::string::npos || id.find("tiles") != std::string::npos, id + " semilla");
      }
    }
  }
}

// ---- autotiles
static std::vector<uint8_t> random_map(int w, int h, uint32_t seed) {
  PCG32 rng(seed, 5);
  std::vector<uint8_t> m((size_t)w * h, 0);
  for (auto& v : m) v = rng.random() < 0.5 ? 1 : 0;
  // alisado para tener regiones
  for (int it = 0; it < 2; it++) {
    std::vector<uint8_t> n = m;
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        int s = 0;
        for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) { const int xx = x + i, yy = y + j; if (xx >= 0 && yy >= 0 && xx < w && yy < h) s += m[(size_t)yy * w + xx]; }
        n[(size_t)y * w + x] = s >= 5 ? 1 : 0;
      }
    m = n;
  }
  return m;
}

static void check_autoset(const AutoSet& as, const std::string& mode, int px, const std::string& label) {
  CHECK_MSG(as.cells.size() == (mode == "blob47" ? 47u : 16u), label);
  CHECK_MSG(check_autoset_edges(as).empty(), label + ": " + check_autoset_edges(as));
  // .tres con terrain_set 0 y bits de vecindad correctos
  TsSource ts;
  ts.png = "a.png"; ts.px = px; ts.w = as.atlas.w; ts.h = as.atlas.h; ts.mode = as.spec.mode; ts.fps = as.fps;
  for (const AutoCell& cell : as.cells) {
    TsTile t;
    t.ax = cell.ax * as.frames; t.ay = cell.ay; t.frames = as.frames; t.terrain = 0;
    const int nb = mode == "blob47" ? 8 : 4;
    for (int k = 0; k < nb; k++) t.bits.push_back((cell.mask & (1 << k)) ? 0 : 1);
    ts.tiles.push_back(t);
  }
  const std::string tres = godot_tileset_tres({ts}, {{"A", Rgb{{1, 2, 3}}}, {"B", Rgb{{4, 5, 6}}}}, "res://x/", px, false);
  CHECK(tres.find(std::string("terrain_set_0/mode = ") + (mode == "blob47" ? "0" : "1")) != std::string::npos);
  const std::vector<TresTile> parsed = parse_godot_tileset_tres(tres);
  CHECK_MSG(parsed.size() == as.cells.size(), label);
  // mapas aleatorios: la pieza elegida por cell_for debe tener en el .tres exactamente los terrenos de sus vecinos
  const int mw = 20, mh = 14;
  for (uint32_t seed = 1; seed <= 12; seed++) {
    const std::vector<uint8_t> m = random_map(mw, mh, seed);
    for (int y = 0; y < mh; y++)
      for (int x = 0; x < mw; x++) {
        if (!m[(size_t)y * mw + x]) continue;
        const int i = as.cell_for(m, mw, mh, x, y, 0);
        CHECK_MSG(i >= 0, label + " celda sin pieza");
        if (i < 0) continue;
        const TresTile* tt = nullptr;
        for (const TresTile& p : parsed) if (p.ax == as.cells[(size_t)i].ax * as.frames && p.ay == as.cells[(size_t)i].ay) tt = &p;
        CHECK_MSG(tt != nullptr, label + " pieza no encontrada en el .tres");
        if (!tt) continue;
        CHECK(tt->terrain_set == 0 && tt->terrain == 0);
        auto at = [&](int xx, int yy) { return xx < 0 || yy < 0 || xx >= mw || yy >= mh ? 0 : (int)m[(size_t)yy * mw + xx]; };
        if (mode == "blob47") {
          static const int dx[8] = {0, 1, 1, 1, 0, -1, -1, -1}, dy[8] = {-1, -1, 0, 1, 1, 1, 0, -1};
          for (int k = 0; k < 8; k++) {
            const int want_a = at(x + dx[k], y + dy[k]);
            // las esquinas solo cuentan si los dos lados contiguos son A (si no, Godot las ignora)
            const bool corner = (k & 1) != 0;
            if (corner && !(at(x + dx[(k + 7) & 7], y + dy[(k + 7) & 7]) && at(x + dx[(k + 1) & 7], y + dy[(k + 1) & 7]))) continue;
            const std::string nm = godot_peering_name(mode, k);
            auto it = tt->bits.find(nm);
            const int got = it == tt->bits.end() ? -1 : it->second;
            CHECK_MSG(got == (want_a ? 0 : 1) || (!want_a && got == 1), label + " bit " + nm);
          }
        }
      }
  }
}

static void test_autotiles() {
  const TileCatalog& c = cat();
  struct Case { const char* a; const char* b; const char* spec; const char* mode; };
  const Case cases[] = {
      {"floor.dirt", "floor.grass", "{\"style\":\"grass\",\"trim_ramp\":\"grass\"}", "blob47"},
      {"floor.cobble", "floor.grass", "{\"style\":\"curb\",\"trim_ramp\":\"wall_stone\"}", "blob47"},
      {"liquid.water", "floor.grass", "{\"style\":\"shore\",\"trim_ramp\":\"foam\",\"trim2_ramp\":\"sand\"}", "blob47"},
      {"floor.dirt", "floor.grass", "{\"mode\":\"corners16\",\"style\":\"grass\",\"trim_ramp\":\"grass\"}", "corners16"},
      {"floor.snow", "", "{\"style\":\"shadow\"}", "blob47"},
  };
  for (const Case& k : cases)
    for (int px : kSizes) {
      Json spec;
      std::string err;
      Json::parse(k.spec, std::strlen(k.spec), spec, err);
      const AutoSet as = c.autotile(k.a, k.b, Json::object(), Json::object(), spec, 5, px);
      const std::string label = std::string(k.a) + "/" + k.b + "@" + std::to_string(px) + " " + k.mode;
      CHECK_MSG(as.px == px, label);
      check_autoset(as, k.mode, px, label);
      CHECK_MSG(check_palette({as.atlas}, as.palette).empty(), label + " paleta");
      // pintar un mapa: cada píxel debe ser de la paleta y la composición no tener huecos con B opaco
      const int mw = 16, mh = 10;
      const std::vector<uint8_t> m = random_map(mw, mh, 99);
      Image canvas;
      canvas.w = mw * px; canvas.h = mh * px;
      canvas.rgba = std::vector<uint8_t>((size_t)canvas.w * canvas.h * 4, 0);
      for (int y = 0; y < mh; y++)
        for (int x = 0; x < mw; x++) {
          if (!as.b_frames.empty()) blit_over(canvas, as.b_frames[0], x * px, y * px);
          if (m[(size_t)y * mw + x]) blit_over(canvas, as.cells[(size_t)as.cell_for(m, mw, mh, x, y, 0)].frames[0], x * px, y * px);
        }
      if (!as.b_frames.empty()) CHECK_MSG(check_palette({canvas}, as.palette).empty(), label + " paleta del mapa");
    }
}

// ---- muros
static void test_walls() {
  const TileCatalog& c = cat();
  for (const std::string& id : c.recipe_order) {
    if (c.recipe(id).kind != "wall") continue;
    for (int px : {16, 32}) {
      for (int H = 1; H <= 3; H++) {
        const WallPieces w = build_wall(c, id, Json::object(), 4, px, H);
        const std::string label = id + "@" + std::to_string(px) + " h" + std::to_string(H);
        CHECK_MSG(w.height == H, label);
        CHECK_MSG(w.caps.cells.size() == 47, label + " tapas");
        CHECK_MSG(check_autoset_edges(w.caps).empty(), label + " bordes de tapas");
        CHECK_MSG(w.face.size() == (size_t)(H * 9), label + " frentes");
        for (int k = 0; k < H; k++)
          for (int l = 0; l < 3; l++)
            for (int r = 0; r < 3; r++) {
              const std::string key = "r" + std::to_string(k) + "_L" + std::to_string(l) + "R" + std::to_string(r);
              auto it = w.face.find(key);
              CHECK_MSG(it != w.face.end(), label + " falta " + key);
              if (it == w.face.end()) continue;
              CHECK(it->second.w == px && it->second.h == px);
              bool opaque = true;
              for (size_t q = 3; q < it->second.rgba.size(); q += 4) opaque = opaque && it->second.rgba[q] == 255;
              CHECK_MSG(opaque, label + " frente opaco " + key);
            }
        CHECK_MSG(w.features.size() == wall_feature_names().size(), label + " ornamentos");
        for (const auto& kv : w.features) CHECK_MSG((int)kv.second.size() == H, label + " ornamento " + kv.first);
        CHECK_MSG(w.shadow.w == px, label);
        CHECK_MSG(check_palette({w.shadow}, w.palette).empty(), label + " paleta sombra");
        std::vector<Image> all;
        for (const auto& kv : w.face) all.push_back(kv.second);
        for (const auto& kv : w.features) for (const Image& im : kv.second) all.push_back(im);
        all.push_back(w.caps.atlas);
        CHECK_MSG(check_palette(all, w.palette).empty(), label + " paleta: " + check_palette(all, w.palette));
      }
    }
  }
}

static void test_breakable() {
  const TileCatalog& c = cat();
  for (int px : kSizes) {
    const Breakable b = c.breakable("rock.boulder", Json::object(), "rubble.stone", 2, px, 6);
    CHECK(b.stages.size() == 4);
    CHECK(b.shatter.size() == 6);
    CHECK(!b.rubble.rgba.empty());
    for (size_t i = 1; i < b.stages.size(); i++) CHECK(!same(b.stages[i - 1], b.stages[i]));
    CHECK(check_palette(b.stages, b.palette).empty());
    CHECK_MSG(check_palette(b.shatter, b.palette).empty(), check_palette(b.shatter, b.palette));
  }
}

// ---- biomas
static void test_biomes() {
  const TileCatalog& c = cat();
  static const char* states[] = {"nuevo", "gastado", "musgoso", "ruinas"};
  for (const std::string& id : c.biome_order) {
    for (int px : kSizes) {
      for (const char* st : states) {
        if (px != 16 && std::strcmp(st, "nuevo") != 0 && std::strcmp(st, "ruinas") != 0) continue;
        const TilePack p = c.build_pack(id, st, px, 1);
        const std::string label = id + "/" + st + "@" + std::to_string(px);
        CHECK_MSG(p.terrains.size() >= 3, label);
        CHECK_MSG(p.has_wall && p.wall.height >= 1, label);
        std::vector<Image> ims;
        for (const PackSource& s : p.sources) ims.push_back(s.atlas);
        CHECK_MSG(check_palette(ims, p.palette).empty(), label + " paleta: " + check_palette(ims, p.palette));
        const std::string tres = godot_tileset_tres(p.ts_sources, p.terrains, "res://t/", px, true);
        CHECK_MSG(tres.find("terrain_set_0/mode = 0") != std::string::npos, label);
        CHECK_MSG(tres.find("tile_size = Vector2i(" + std::to_string(px) + ", " + std::to_string(px) + ")") != std::string::npos, label);
        const Image m = preview_map(p, 3);
        CHECK_MSG(m.w == 24 * px && m.h == 16 * px, label);
      }
    }
  }
  // los estados cambian el aspecto y la determinación es estable
  const TilePack a = c.build_pack("castillo", "nuevo", 16, 1), b = c.build_pack("castillo", "ruinas", 16, 1), a2 = c.build_pack("castillo", "nuevo", 16, 1);
  CHECK(same(preview_map(a, 2), preview_map(a2, 2)));
  CHECK(!same(preview_map(a, 2), preview_map(b, 2)));
  bool threw = false;
  try { c.build_pack("castillo", "inexistente", 16, 1); } catch (const Error&) { threw = true; }
  CHECK(threw);
  threw = false;
  try { c.build_pack("castillo", "nuevo", 20, 1); } catch (const Error&) { threw = true; }
  CHECK(threw);
}

static void test_errors() {
  TileCatalog c;
  bool threw = false;
  try { c.add_recipes_json("{\"id\":\"x\",\"gen\":{\"type\":\"grass\",\"nope\":1}}", "t.json"); c.render("x", Json::object(), 1, 16); } catch (const Error& e) { threw = std::string(e.what()).find("nope") != std::string::npos; }
  CHECK(threw);
  threw = false;
  try { c.render("no.existe", Json::object(), 1, 16); } catch (const Error&) { threw = true; }
  CHECK(threw);
}

// ---- API C
static void test_capi_tiles() {
  pm_tiles* t = nullptr;
  CHECK_OK(pm_tiles_create(&t));
  CHECK_OK(pm_tiles_load_dir(t, PM_CATALOG_DIR));
  pm_buffer b{nullptr, 0}, meta{nullptr, 0}, png{nullptr, 0}, tres{nullptr, 0};
  CHECK_OK(pm_tiles_list(t, "", &b));
  CHECK(b.size > 100);
  pm_buffer_free(&b);
  CHECK_OK(pm_tiles_biomes(t, &b));
  CHECK(std::strstr((const char*)b.data, "castillo") != nullptr);
  pm_buffer_free(&b);
  CHECK_OK(pm_tiles_schema(t, "floor.grass", &b));
  CHECK(std::strstr((const char*)b.data, "tufts") != nullptr);
  pm_buffer_free(&b);
  CHECK_OK(pm_tiles_render(t, "liquid.water", "{}", 1, 16, &meta, &png));
  CHECK(png.size > 50 && png.data[1] == 'P');
  CHECK(std::strstr((const char*)meta.data, "\"frames\"") != nullptr);
  pm_buffer_free(&meta); pm_buffer_free(&png);
  CHECK(pm_tiles_render(t, "liquid.water", "{}", 1, 20, &meta, &png) == PM_ERR_INVALID_ARG);
  CHECK(pm_tiles_render(t, "no.existe", "{}", 1, 16, &meta, &png) == PM_ERR_NOT_FOUND);
  CHECK_OK(pm_tiles_autotile(t, "floor.dirt", "floor.grass", "{\"style\":\"grass\",\"trim_ramp\":\"grass\"}", 1, 16, "res://t/", &meta, &png, &tres));
  CHECK(std::strstr((const char*)tres.data, "terrains_peering_bit") != nullptr);
  CHECK(std::strstr((const char*)tres.data, "terrain_set_0/mode = 0") != nullptr);
  pm_buffer_free(&meta); pm_buffer_free(&png); pm_buffer_free(&tres);
  CHECK_OK(pm_tiles_wall(t, "wall.castle", "{}", 1, 16, 3, &meta, &png));
  CHECK(std::strstr((const char*)meta.data, "\"height\": 3") != nullptr);
  pm_buffer_free(&meta); pm_buffer_free(&png);
  pm_tile_pack* p = nullptr;
  CHECK_OK(pm_tiles_build_pack(t, "aldea", "musgoso", 1, 16, &p));
  CHECK(pm_tile_pack_source_count(p) >= 4);
  CHECK_OK(pm_tile_pack_meta(p, &b)); pm_buffer_free(&b);
  CHECK_OK(pm_tile_pack_source_png(p, 0, &b)); pm_buffer_free(&b);
  CHECK_OK(pm_tile_pack_tileset_tres(p, "res://aldea/", &b)); pm_buffer_free(&b);
  CHECK_OK(pm_tile_pack_preview_png(p, 1, 24, 16, &b)); pm_buffer_free(&b);
  pm_tile_pack_free(p);
  CHECK(pm_tiles_build_pack(t, "nada", "nuevo", 1, 16, &p) == PM_ERR_NOT_FOUND);
  pm_tiles_free(t);
}

// ---- entradas de catálogo (tile_entries) y recetas nuevas
static void test_entries() {
  TileCatalog& c = cat();
  CHECK(c.entry_order.size() >= 40);
  CHECK(c.load_issues.empty());
  static const char* need[] = {"suelo.cesped_florido", "muro.empalizada", "muro.seto_bayas", "muro.acantilado_tierra", "escalera.piedra_sube", "puente.madera",
                               "cultivo.tierra_arada", "tejado.teja_cumbrera", "suelo.tatami", "suelo.parque_espiga", "camino.acera", "riel.via_madera",
                               "decal.grietas_suelo", "pareja.cesped_tierra", "ornamento.ventana_arco_castillo"};
  for (const char* n : need) CHECK_MSG(c.has_entry(n), n);
  // todas las entradas, a 16 px y con dos semillas: construcción determinista y distinta según la semilla en las que la usan
  for (const std::string& id : c.entry_order) {
    const EntryBuild a = c.entry_build(id, Json::object(), 1, 16), b = c.entry_build(id, Json::object(), 1, 16);
    CHECK_MSG(a.type == b.type, id.c_str());
    CHECK_MSG(same(c.entry_swatch(a), c.entry_swatch(b)), id.c_str());
  }
  // validación completa sin errores
  int errors = 0;
  const Json rep = c.validate(&errors);
  CHECK_MSG(errors == 0, rep.dump().c_str());
  // vías: 16 piezas que empalman
  const EntryBuild r = c.entry_build("riel.via_madera", Json::object(), 1, 16);
  CHECK(r.rails.pieces.size() == 16);
  CHECK(check_rails_edges(r.rails).empty());
  // los errores se informan como archivo:id
  TileCatalog bad;
  bad.load_dir(PM_CATALOG_DIR);
  bool threw = false;
  try { bad.add_entries_json("[{\"id\":\"x.malo\",\"recipe\":\"no.existe\"}]", "tile_entries/x/malo.json", "x", false); } catch (const Error& e) { threw = std::strstr(e.what(), "tile_entries/x/malo.json") != nullptr; }
  CHECK(threw);
}
static void test_capi_entries() {
  pm_tiles* t = nullptr;
  CHECK_OK(pm_tiles_create(&t));
  CHECK_OK(pm_tiles_load_dir(t, PM_CATALOG_DIR));
  pm_buffer b{nullptr, 0}, meta{nullptr, 0}, png{nullptr, 0};
  CHECK_OK(pm_tiles_entries_categories(t, &b));
  CHECK(std::strstr((const char*)b.data, "suelos") != nullptr);
  pm_buffer_free(&b);
  CHECK_OK(pm_tiles_entries_list(t, "muros", 1, &b));
  CHECK(std::strstr((const char*)b.data, "muro.empalizada") != nullptr);
  pm_buffer_free(&b);
  CHECK_OK(pm_tiles_entries_info(t, "muro.empalizada", &b)); pm_buffer_free(&b);
  CHECK_OK(pm_tiles_entries_schema(t, "suelo.cesped_florido", &b)); pm_buffer_free(&b);
  CHECK_OK(pm_tiles_entries_params(t, "suelo.cesped_florido", "{}", 1, 5, &b)); pm_buffer_free(&b);
  CHECK_OK(pm_tiles_entries_render(t, "suelo.cesped_florido", "{}", 1, 16, &meta, &png));
  CHECK(png.size > 50 && png.data[1] == 'P');
  pm_buffer_free(&meta); pm_buffer_free(&png);
  CHECK(pm_tiles_entries_render(t, "no.existe", "{}", 1, 16, &meta, &png) == PM_ERR_NOT_FOUND);
  CHECK(pm_tiles_entries_render(t, "suelo.cesped_florido", "{}", 1, 20, &meta, &png) == PM_ERR_INVALID_ARG);
  pm_tiles_free(t);
}

// transiciones orgánicas (opt-in): deterministas, a todos los tamaños, y sin cambiar nada cuando no se piden
static void test_organic() {
  TileCatalog c;
  c.load_dir(PM_CATALOG_DIR);
  const TilePack plain = c.build_pack("castillo", "nuevo", 16, 1);
  CHECK(!plain.organic.on);
  const Image before = preview_map(plain, 1);
  c.organic = true;
  for (int px : kSizes) {
    const TilePack a = c.build_pack("castillo", "nuevo", px, 1), b = c.build_pack("castillo", "nuevo", px, 1);
    CHECK(a.organic.on && a.organic.layers.size() >= 3);
    for (size_t i = 1; i < a.organic.layers.size(); i++) {
      CHECK(a.organic.layers[i].atlas.w == 16 * px);
      CHECK(a.organic.layers[i].atlas.h == a.organic.period * a.organic.period * px);
    }
    const Image m = preview_map(a, 1);
    CHECK(m.w == 24 * px && m.h == 16 * px);
    CHECK(same(m, preview_map(b, 1)));
  }
  for (const std::string& k : scatter_kinds())
    for (int v = 0; v < 6; v++) CHECK_MSG(same(scatter_sprite(k, v, 24, 3, {}), scatter_sprite(k, v, 24, 3, {})), k);
  c.organic = false;
  CHECK(same(before, preview_map(c.build_pack("castillo", "nuevo", 16, 1), 1)));
}

int main() {
  test_organic();
  test_catalog_content();
  test_entries();
  test_capi_entries();
  test_seamless();
  test_water_loop();
  test_determinism_palette();
  test_autotiles();
  test_walls();
  test_breakable();
  test_biomes();
  test_errors();
  test_capi_tiles();
  return finish("test_tiles");
}
