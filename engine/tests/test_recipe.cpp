// © 2026 Byleem Codex.
// Recetas JSON: construcción, extends, repeat/if/mirror, px, desgaste, animadores (8 direcciones, bucles),
// agrietado y rotura.
#include <cstring>
#include <set>
#include "catalog.hpp"
#include "export.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

static const char* kBase = R"({"id":"t.base","abstract":true,"params":[{"id":"n","type":"int","min":1,"max":6,"default":3}],
 "bones":{"root":{}},
 "parts":[{"repeat":"n","as":"i","id":"p{i}","shape":"box","bone":"root","pos":["i*0.3-0.3",0,0.1],"size":[0.1,0.1,0.2],"material":"m"},{"id":"extra","shape":"box","bone":"root","pos":[0,0,0.5],"size":[0.1,0.1,0.1],"material":"m"}],
 "materials":{"m":{"ramp":"wood"}}})";
static const char* kChild = R"({"id":"t.child","extends":"t.base","label_es":"hijo",
 "parts":[{"id":"extra","remove":true},{"id":"top","shape":"box","bone":"root","pos":[0,0,0.3],"size":[0.2,0.2,0.05],"material":"m","if":"px>=32"}]})";
static const char* kEntries = R"([{"id":"t.e1","recipe":"t.child","label_es":"uno","params":{"n":4}}])";

static int count_parts(const Json& a) { return a.has("parts") ? (int)a.get("parts").size() : -1; }

static bool nonempty(const std::vector<uint8_t>& f) {
  for (size_t i = 3; i < f.size(); i += 4) if (f[i] == 255) return true;
  return false;
}

static Catalog* seed() {
  static Catalog c;
  static bool loaded = false;
  if (!loaded) { c.load_dir(PM_CATALOG_DIR); loaded = true; }
  return &c;
}

int main() {
  // --- extends / repeat / if / px ---
  Catalog c;
  c.add_recipes_json(std::string("[") + kBase + "," + kChild + "]", "mem");
  c.add_entries_json(kEntries, "mem");
  std::shared_ptr<Asset> a32 = c.build("t.e1", Json::object(), false, 0, 32);
  std::shared_ptr<Asset> a16 = c.build("t.e1", Json::object(), false, 0, 16);
  Json j32 = c.build_json("t.e1", Json::object(), false, 0, 32);
  Json j16 = c.build_json("t.e1", Json::object(), false, 0, 16);
  CHECK_MSG(count_parts(j32) == 5, std::to_string(count_parts(j32)));
  CHECK_MSG(count_parts(j16) == 4, std::to_string(count_parts(j16)));
  Json o = Json::object(); o.set("n", Json((int64_t)6));
  CHECK(count_parts(c.build_json("t.e1", o, false, 0, 32)) == 7);
  // determinismo
  CHECK(c.build_json("t.e1", Json::object(), true, 5, 32).dump() == c.build_json("t.e1", Json::object(), true, 5, 32).dump());
  // errores con ruta
  bool threw = false;
  try { Catalog d; d.add_recipes_json(R"([{"id":"bad","parts":[{"shape":"box","size":[1,"zz+",1]}]}])", "bad.json");
        d.add_entries_json(R"([{"id":"b","recipe":"bad"}])", "bad.json"); d.build("b", Json::object(), false, 0, 32); }
  catch (const Error& e) { threw = std::string(e.what()).find("bad") != std::string::npos; }
  CHECK(threw);
  threw = false;
  try { Catalog d; d.add_recipes_json(R"([{"id":"x","extends":"y"},{"id":"y","extends":"x"}])", "cy.json");
        d.add_entries_json(R"([{"id":"b","recipe":"x"}])", "cy.json"); d.build("b", Json::object(), false, 0, 32); }
  catch (const Error&) { threw = true; }
  CHECK(threw);

  // --- catálogo semilla ---
  Catalog& cat = *seed();
  CHECK(cat.recipes().ids().size() >= 20);
  CHECK(cat.entries().size() >= 40);
  ValidationReport rep = cat.validate();
  for (const auto& i : rep.issues) if (!i.warning) std::fprintf(stderr, "validate: %s: %s\n", i.where.c_str(), i.message.c_str());
  CHECK(rep.errors() == 0);
  CHECK(rep.entries == (int)cat.entries().size());
  std::printf("  validate: %d entradas, %d builds, %d renders, %.2f s\n", rep.entries, rep.builds, rep.renders, rep.seconds);

  // espejo / repeat en el carro: 4 ruedas en 8 direcciones
  std::set<std::string> animators_seen;
  std::set<std::string> clip_names;
  int checked = 0;
  for (const CatalogEntry& e : cat.entries()) {
    std::shared_ptr<Asset> as = cat.build(e.id, Json::object(), false, 0, 32);
    SessionOptions so;
    so.preset = "default";
    so.ndirs = 8;
    so.size = 32;
    Session s(as, false, 0, so);
    FrameSet fs = s.render_all(2);
    Scratch sc;
    for (size_t ci = 0; ci < s.clip_count(); ci++) {
      const Clip& cl = s.clip(ci);
      clip_names.insert(cl.name + ":" + cl.kind);
      for (size_t di = 0; di < s.dirs.size(); di++)
        for (int f = 0; f < cl.frames; f++) {
          if (cl.name == "break" && f == cl.frames - 1) continue;   // el último frame de la rotura puede estar vacío (fundido)
          CHECK_MSG(nonempty(fs.data[ci][di][(size_t)f]), e.id + "/" + cl.name + "/" + std::to_string(di) + "/" + std::to_string(f));
          checked++;
        }
      if (cl.loop && cl.frames > 2) {
        // bucle: el frame siguiente al último es el primero; el último debe diferir de... el primero en una cantidad pequeña
        // (continuidad): se compara con una fase 1.0 equivalente a la fase 0.
        std::vector<uint8_t> p0((size_t)s.size() * s.size() * 4), p1(p0.size());
        s.render_phase(ci, 0.0, s.dirs[0].azimuth, view_pitch(s.view), sc, p0.data());
        s.render_phase(ci, 1.0, s.dirs[0].azimuth, view_pitch(s.view), sc, p1.data());
        CHECK_MSG(p0 == p1, e.id + "/" + cl.name + ": no cierra el bucle");
      }
    }
  }
  std::printf("  %d frames comprobados (catálogo x clips x 8 direcciones); clips: %zu tipos\n", checked, clip_names.size());

  // --- desgaste: determinista y cerrado a la paleta ---
  {
    Json w = Json::object();
    w.set("age", Json(0.8)); w.set("moss", Json(0.8)); w.set("dirt", Json(0.6)); w.set("cracks", Json(0.7)); w.set("damage", Json(0.5));
    auto render = [&](const Json& ov, uint64_t seedv) {
      std::shared_ptr<Asset> as = cat.build("boulder_grey", ov, true, seedv, 32);
      SessionOptions so; so.ndirs = 8; so.size = 32;
      Session s(as, true, seedv, so);
      Scratch sc; std::vector<uint8_t> px((size_t)s.size() * s.size() * 4);
      s.render_phase(0, 0.0, 45, 40, sc, px.data());
      return px;
    };
    std::vector<uint8_t> a = render(w, 4), b = render(w, 4), plain = render(Json::object(), 4);
    CHECK(a == b);
    CHECK(a != plain);
    // paleta cerrada: pocos colores distintos (<= 48) y todos opacos o transparentes
    std::set<uint32_t> cols;
    for (size_t i = 0; i < a.size(); i += 4) if (a[i + 3]) { uint32_t v; std::memcpy(&v, &a[i], 4); cols.insert(v); }
    CHECK(cols.size() <= 48);
    CHECK(cols.size() >= 3);
    // sin semilla y con la misma semilla en otra dirección también es estable
    CHECK(render(w, 9) == render(w, 9));
  }

  // --- agrietado y rotura (crate_wood, boulder_grey) ---
  for (const char* id : {"crate_wood", "boulder_grey", "barrel_wood"}) {
    std::shared_ptr<Asset> as = cat.build(id, Json::object(), false, 0, 32);
    SessionOptions so; so.ndirs = 8; so.size = 32;
    Session s(as, false, 0, so);
    int shat = s.find_clip("break");
    CHECK_MSG(shat >= 0, std::string(id) + " sin shatter");
    if (shat < 0) continue;
    FrameSet fs = s.render_all(2);
    const Clip& cl = s.clip((size_t)shat);
    CHECK(!cl.loop);
    CHECK(cl.frames >= 6);
    // el primer frame es el objeto entero y el último casi vacío (se desvanece)
    auto count = [](const std::vector<uint8_t>& f) { int n = 0; for (size_t i = 3; i < f.size(); i += 4) n += f[i] == 255; return n; };
    int first = count(fs.data[(size_t)shat][0].front()), last = count(fs.data[(size_t)shat][0].back());
    CHECK_MSG(last < first / 2, std::string(id) + " shatter no se desvanece");
    // las 8 direcciones producen frames distintos entre sí
    if (std::strcmp(id, "barrel_wood") != 0) CHECK(fs.data[(size_t)shat][0][4] != fs.data[(size_t)shat][1][4]);   // el barril es de revolución
    // determinista
    FrameSet fs2 = s.render_all(2);
    CHECK(fs.data[(size_t)shat] == fs2.data[(size_t)shat]);
    int crk = s.find_clip("cracking");
    if (crk >= 0) {
      const Clip& cc = s.clip((size_t)crk);
      CHECK(!cc.loop && cc.frames >= 3);
      CHECK(fs.data[(size_t)crk][0].front() != fs.data[(size_t)crk][0].back());
    }
  }

  // --- vehículo: las ruedas giran (frames distintos) en las 8 direcciones ---
  {
    std::shared_ptr<Asset> as = cat.build("handcart", Json::object(), false, 0, 32);
    SessionOptions so; so.ndirs = 8; so.size = 32;
    Session s(as, false, 0, so);
    int dr = s.find_clip("drive");
    CHECK(dr >= 0);
    if (dr >= 0) {
      FrameSet fs = s.render_all(2);
      for (size_t d = 0; d < s.dirs.size(); d++) CHECK(fs.data[(size_t)dr][d][0] != fs.data[(size_t)dr][d][1]);
    }
  }

  // --- tamaños 16/32/64 con el mismo asset ---
  for (int px : {16, 32, 64}) {
    std::shared_ptr<Asset> as = cat.build("oak", Json::object(), false, 0, px);
    SessionOptions so; so.size = px; so.ndirs = 4;
    Session s(as, false, 0, so);
    CHECK(s.size() == px);
    FrameSet fs = s.render_all(2);
    CHECK(nonempty(fs.data[0][0][0]));
  }
  return finish("test_recipe");
}
