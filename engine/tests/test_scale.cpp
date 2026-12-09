// © 2026 Byleem Codex.
// Escala real: frame no cuadrado ajustado al objeto, px/m fijo, ancla común, vistas simétricas y manifest del paquete de juego.
#include <cmath>
#include <cstring>
#include <filesystem>
#include <set>
#include "catalog.hpp"
#include "export.hpp"
#include "pack.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

// semiejes de la caja: ancho 2*0.25, fondo 2*0.1, alto 2*0.5 (en unidades de receta; la tabla las reescala)
static const char* kRecipes = R"([
 {"id":"t.slab","params":[],"bones":{"root":{}},
  "parts":[{"id":"b","shape":"box","bone":"root","pos":[0,0.5,0],"size":[0.25,0.5,0.1],"material":"m"},
           {"id":"n","shape":"ellipsoid","bone":"root","pos":[0.2,0.9,0.05],"size":[0.1,0.1,0.1],"material":"m"}],
  "materials":{"m":{"ramp":"wood"}},"animations":[{"name":"idle","animator":"static"}]},
 {"id":"t.ball","params":[],"bones":{"root":{}},
  "parts":[{"id":"b","shape":"ellipsoid","bone":"root","pos":[0,0.3,0],"size":[0.3,0.3,0.3],"material":"m"}],
  "materials":{"m":{"ramp":"wood"}},"animations":[{"name":"idle","animator":"static"}]},
 {"id":"t.box","params":[],"bones":{"root":{}},
  "parts":[{"id":"b","shape":"box","bone":"root","pos":[0,0.2,0],"size":[0.4,0.2,0.2],"material":"m"}],
  "materials":{"m":{"ramp":"wood"}},"animations":[{"name":"idle","animator":"static"}]}
])";
static const char* kEntries = R"([
 {"id":"t.big","recipe":"t.slab"},{"id":"t.small","recipe":"t.slab","size_m":{"h":0.5}},
 {"id":"t.ball","recipe":"t.ball"},{"id":"t.box","recipe":"t.box"}])";
static const char* kTable = R"({"version":1,"archetypes":{"humanoid":{"h":1.75,"range":{"h":[1.6,1.9]}}},
 "recipes":{"t.slab":{"h":2.0,"range":{"h":[0.4,2.5]}},"t.ball":{"max":0.6},"t.box":{"l":1.2}}})";

static Catalog make_catalog() {
  Catalog c;
  c.add_recipes_json(kRecipes, "mem");
  c.add_entries_json(kEntries, "mem");
  c.set_real_json(kTable, "mem");
  return c;
}

static int opaque_rows(const std::vector<uint8_t>& f, int w, int h, int* top, int* bottom) {
  *top = h; *bottom = -1;
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++)
      if (f[((size_t)y * (size_t)w + (size_t)x) * 4 + 3] > 0) { *top = std::min(*top, y); *bottom = std::max(*bottom, y); }
  return *bottom >= 0 ? *bottom - *top + 1 : 0;
}

int main() {
  Catalog c = make_catalog();
  // --- objetivo de tamaño: la receta se mide con sus parámetros por defecto y cada entrada hereda la escala
  const RealDims big = c.entry_dims("t.big"), small = c.entry_dims("t.small"), ball = c.entry_dims("t.ball"), box = c.entry_dims("t.box");
  CHECK_MSG(std::fabs(big.h - 2.0) < 0.01, std::to_string(big.h));
  CHECK_MSG(std::fabs(small.h - 0.5) < 0.01, std::to_string(small.h));      // la entrada con size_m manda
  CHECK_MSG(std::fabs(ball.x() - 0.6) < 0.01, std::to_string(ball.x()));
  CHECK_MSG(std::fabs(box.l() - 1.2) < 0.01, std::to_string(box.l()));
  std::string origin;
  CHECK(c.entry_target("t.big", &origin).valid && origin == "receta");
  CHECK(c.entry_target("t.small", &origin).valid && origin == "entrada");
  CHECK(!c.entry_range("t.ball").any());   // sin rango declarado
  CHECK(c.entry_range("t.big").has_h);

  // --- sin escala real: frame cuadrado y mismos bytes que antes
  {
    SessionOptions so; so.preset = "default"; so.size = 32; so.ndirs = 4;
    Session s(c.build("t.big", Json::object(), false, 0, 32), false, 0, so);
    CHECK(s.width() == 32 && s.height() == 32 && !s.real_scale());
  }

  // --- escala real: frame no cuadrado, px/m = res/2, mismo suelo en todas las vistas
  int fw32 = 0, fh32 = 0, fw64 = 0, fh64 = 0;
  for (int res : {16, 32, 64}) {
    SessionOptions so; so.preset = "default"; so.size = res; so.ndirs = 8; so.real_scale = true; so.ss = 4;
    Session s(c.build("t.big", Json::object(), false, 0, res), false, 0, so);
    CHECK(s.real_scale());
    CHECK(std::fabs(s.renderer->config().px_per_m - res / 2.0) < 1e-9);
    // ppu en px por unidad de receta = px_por_metro * metros por unidad
    CHECK(std::fabs(s.renderer->config().ppu - (res / 2.0) * s.asset->real_scale) < 1e-6);
    const int W = s.width(), H = s.height();
    CHECK(W != H);
    FrameSet fs = s.render_all(1);
    CHECK(fs.data[0].size() == 8);
    int tmin = H, bmax = -1;
    int hgt0 = 0;
    for (size_t d = 0; d < 8; d++) {
      const std::vector<uint8_t>& f = fs.data[0][d][0];
      CHECK(f.size() == (size_t)W * (size_t)H * 4);
      bool border = false;
      for (int x = 0; x < W; x++) border |= f[(size_t)x * 4 + 3] > 0 || f[((size_t)(H - 1) * (size_t)W + (size_t)x) * 4 + 3] > 0;
      for (int y = 0; y < H; y++) border |= f[(size_t)y * (size_t)W * 4 + 3] > 0 || f[((size_t)y * (size_t)W + (size_t)(W - 1)) * 4 + 3] > 0;
      CHECK_MSG(!border, "el objeto toca el borde del frame en la vista " + std::to_string(d) + " a res " + std::to_string(res));
      int t, b;
      const int hh = opaque_rows(f, W, H, &t, &b);
      CHECK(hh > 0);
      tmin = std::min(tmin, t); bmax = std::max(bmax, b);
      if (d == 0) hgt0 = hh;
    }
    // el suelo (ancla) cae dentro del frame y es el mismo para todas las vistas; el objeto no queda por debajo del frame
    const double ax = s.renderer->config().anchor[0], ay = s.renderer->config().anchor[1];
    CHECK(ax == W / 2.0 && ay == std::floor(ay) && ay > 0 && ay < H);
    CHECK(hgt0 >= (int)(1.5 * 0.55 * res / 2.0));   // 2 m * cos(40) ~ 1.5 m en px, con holgura
    if (res == 32) { fw32 = W; fh32 = H; }
    if (res == 64) { fw64 = W; fh64 = H; }
    // metadatos
    const Json md = metadata(s, "t");
    CHECK(md.get("frame").get_num("width", 0) == W && md.get("frame").get_num("height", 0) == H);
    CHECK(md.has("scale") && md.get("scale").get("mode").str() == "real");
    CHECK(std::fabs(md.get("scale").get_num("px_per_m", 0) - res / 2.0) < 1e-6);
    CHECK(std::fabs(md.get("scale").get("size_m").at(2).num() - 2.0) < 0.01);
    CHECK(md.get("scale").get("anchor_px").at(1).num() == ay);
    int sw, sh;
    sheet_size(s, 0, sw, sh);
    CHECK(sw == W && sh == H * 8);
  }
  // doble resolución = doble tamaño (salvo márgenes de 1 px)
  CHECK_MSG(std::abs(fw64 - 2 * fw32) <= 8 && std::abs(fh64 - 2 * fh32) <= 8, std::to_string(fw32) + "x" + std::to_string(fh32) + " -> " + std::to_string(fw64) + "x" + std::to_string(fh64));
  // un objeto de 0.5 m cabe en un frame mucho menor que uno de 2 m (lienzo proporcional al objeto)
  {
    SessionOptions so; so.preset = "default"; so.size = 32; so.ndirs = 8; so.real_scale = true;
    Session sm(c.build("t.small", Json::object(), false, 0, 32), false, 0, so);
    CHECK(sm.height() * 2 < fh32 + 4 && sm.width() * 2 < fw32 + 4);
  }

  // --- persona: altura propia (niño más bajo que adulto, a la misma resolución)
  {
    auto pers_h = [&](int age) {
      Json ex = Json::object();
      ex.set("age", age);
      auto as = c.build_archetype("persona", false, 0, ex);
      const Bounds3 b = asset_bounds(*as, nullptr);
      return (b.hi[1] - b.lo[1]) * as->real_scale;
    };
    const double hc = pers_h(7), ha = pers_h(30);
    CHECK_MSG(hc < ha - 0.3 && hc > 0.8, std::to_string(hc) + " vs " + std::to_string(ha));
    CHECK_MSG(ha > 1.5 && ha < 2.15, std::to_string(ha));
    auto frame_h = [&](int age) {
      Json ex = Json::object();
      ex.set("age", age);
      SessionOptions so; so.preset = "default"; so.size = 32; so.ndirs = 8; so.real_scale = true;
      Session s(c.build_archetype("persona", false, 0, ex), false, 0, so);
      FrameSet fs = s.render_all(1);
      int t, b;
      return opaque_rows(fs.data[0][0][0], s.width(), s.height(), &t, &b);
    };
    CHECK_MSG(frame_h(7) + 4 < frame_h(30), std::to_string(frame_h(7)) + " vs " + std::to_string(frame_h(30)));
  }

  // --- paquete: manifest, hojas, vistas simétricas
  const std::string dir = (std::filesystem::temp_directory_path() / "pm_scale_pack_test").string();
  std::filesystem::remove_all(dir);
  PackRequest rq;
  rq.out = dir; rq.res = 32; rq.ids = {"t.big", "t.ball", "t.box"}; rq.characters = {"humanoid"}; rq.biomes = {"bosque"}; rq.jobs = 1;
  TileCatalog tc;
  tc.load_dir(PM_CATALOG_DIR);
  const PackSummary ps = build_pack(c, &tc, rq);
  CHECK(ps.sprites == 3 && ps.characters == 1 && ps.biomes == 1 && ps.tiles >= 3);
  const Json m = read_json(dir + "/manifest.json");
  CHECK(m.get_num("version", 0) == 1 && m.get_num("res", 0) == 32 && m.get_num("px_per_m", 0) == 16 && m.get_num("tile_px", 0) == 16);
  CHECK(m.get_num("camera_pitch_deg", 0) == 40.0);
  CHECK(m.get("sprites").size() == 3 && m.get("characters").size() == 1);
  std::map<std::string, int> views;
  for (const Json& sp : m.get("sprites").items()) {
    const std::string id = sp.get("id").str();
    const Image png = decode_png((const uint8_t*)read_file(dir + "/" + sp.get("png").str()).data(), read_file(dir + "/" + sp.get("png").str()).size());
    const int fw = (int)sp.get_num("frame_w", 0), fh = (int)sp.get_num("frame_h", 0), v = (int)sp.get_num("views", 0);
    views[id] = v;
    CHECK(v == 1 || v == 4 || v == 8);
    CHECK(sp.get("view_map").size() == 8);
    int cols = 0, nanim = 0;
    for (const auto& a : sp.get("anims").members()) {
      cols = std::max(cols, (int)a.second.get_num("frames", 0));
      CHECK((int)a.second.get_num("row", -1) == nanim * v);
      nanim++;
    }
    CHECK_MSG(png.w == fw * cols && png.h == fh * nanim * v, id + " " + std::to_string(png.w) + "x" + std::to_string(png.h));
    CHECK(sp.get("size_m").size() == 3 && sp.get("anchor_px").size() == 2);
  }
  CHECK_MSG(views["t.ball"] == 1, "esfera: 1 vista única, " + std::to_string(views["t.ball"]));
  CHECK_MSG(views["t.box"] == 4, "caja simétrica 180 grados: 4 vistas, " + std::to_string(views["t.box"]));
  CHECK_MSG(views["t.big"] == 8, "objeto asimétrico: 8 vistas, " + std::to_string(views["t.big"]));
  const Json& hm = m.get("characters").at(0);
  CHECK(hm.get("id").str() == "humanoid" && hm.get_num("views", 0) == 8);
  CHECK(std::fabs(hm.get("size_m").at(2).num() - 1.75) < 0.02);
  CHECK(hm.get("anims").has("walk") && hm.get("anims").has("idle"));
  CHECK(m.get("biomes").size() == 1 && m.get("biomes").at(0).get("roles").get("floor").str() == "bosque.floor");
  std::set<std::string> tids;
  for (const Json& t : m.get("tiles").items()) {
    tids.insert(t.get("id").str());
    const Image png = decode_png((const uint8_t*)read_file(dir + "/" + t.get("png").str()).data(), read_file(dir + "/" + t.get("png").str()).size());
    const std::string ty = t.get("type").str();
    CHECK(png.w > 0 && png.h > 0);
    if (ty == "tile" || ty == "autotile" || ty == "breakable" || ty == "strip")
      CHECK_MSG(png.w % (int)t.get_num("tile_px", 16) == 0 && png.h % (int)t.get_num("tile_px", 16) == 0, t.get("id").str() + " " + std::to_string(png.w) + "x" + std::to_string(png.h));
  }
  CHECK(tids.count("bosque.floor") && tids.count("bosque.water"));
  for (const auto& r : m.get("biomes").at(0).get("roles").members()) CHECK_MSG(tids.count(r.second.str()) > 0, r.second.str());
  std::filesystem::remove_all(dir);
  return finish("test_scale");
}
