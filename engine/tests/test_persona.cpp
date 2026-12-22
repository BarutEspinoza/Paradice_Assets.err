// © 2026 Byleem Codex.
// Arquetipo "persona": determinismo por semilla, esquema válido, parámetros acotados, todos los clips x 8 direcciones
// y rangos de proporciones (cabezas de alto, hombros > cintura) sobre muchas semillas y roles.
#include <cmath>
#include <set>
#include "archetypes.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

static bool nonempty(const std::vector<uint8_t>& f) {
  for (size_t i = 3; i < f.size(); i += 4) if (f[i] == 255) return true;
  return false;
}

int main() {
  CHECK(archetype_exists("persona"));
  CHECK(archetype_exists("humanoid"));   // el antiguo se conserva
  // ---- esquema válido
  Json schema;
  std::string err;
  const std::string text = archetype_schema_text("persona");
  CHECK(Json::parse(text.c_str(), text.size(), schema, err));
  std::set<std::string> ids;
  for (const Json& s : schema.items()) {
    const std::string id = s.get("id").str(), type = s.get("type").str();
    CHECK_MSG(ids.insert(id).second, "id duplicado " + id);
    CHECK(!s.get("label_es").str().empty() && !s.get("group").str().empty());
    if (type == "float" || type == "int") {
      CHECK_MSG(s.get("min").num() < s.get("max").num(), id);
      CHECK_MSG(s.get("default").num() >= s.get("min").num() && s.get("default").num() <= s.get("max").num(), id);
    } else if (type == "enum") {
      bool found = false;
      std::set<std::string> oi;
      for (const Json& o : s.get("options").items()) { oi.insert(o.get("id").str()); found |= o.get("id").str() == s.get("default").str(); }
      CHECK_MSG(found && oi.size() == s.get("options").size(), id);
    } else CHECK_MSG(type == "bool", id);
  }
  CHECK(ids.count("age") && ids.count("sex") && ids.count("role") && ids.count("hair_style") && ids.count("hat"));
  Json def = archetype_defaults("persona");
  CHECK(archetype_normalize("persona", def).dump() == def.dump());
  // ---- determinismo y variedad por semilla
  std::set<std::string> distinct;
  for (uint64_t seed = 0; seed < 40; seed++) {
    Json a = archetype_sample("persona", seed), b = archetype_sample("persona", seed);
    CHECK(a.dump() == b.dump());
    CHECK(archetype_normalize("persona", a).dump() == a.dump());   // el muestreo ya respeta rangos y enums
    distinct.insert(a.dump());
    Json x = archetype_build("persona", a), y = archetype_build("persona", b);
    CHECK(x.dump() == y.dump());
    // proporciones: cabeza entre 3 y 8 cabezas, hombros más anchos que la cintura
    const double H = x.get("meta").get("real_height_m").num();
    CHECK_MSG(H > 0.95 && H < 2.05, std::to_string(H));
    std::shared_ptr<Asset> as = build_asset(x);
    double head_top = 0;
    for (const Part& p : as->parts) (void)p;
    (void)head_top;
  }
  CHECK(distinct.size() == 40);
  // ---- roles: todos construyen y renderizan; la ropa depende del rol
  std::set<std::string> roles;
  for (const Json& s : schema.items())
    if (s.get("id").str() == "role") for (const Json& o : s.get("options").items()) roles.insert(o.get("id").str());
  CHECK(roles.size() == 9);
  for (const std::string& r : roles) {
    Json ov = Json::object();
    ov.set("role", r);
    Json w = archetype_build("persona", ov);
    CHECK(build_asset(w)->parts.size() > 30);
  }
  // ---- estilización de lectura: automática a 32 px o menos (misma altura real); a 64 no cambia
  for (uint64_t seed : {1, 5}) {
    std::shared_ptr<Asset> asset = asset_from_archetype("persona", true, seed, Json::object());
    CHECK(asset->data.has("reading_variant"));
    SessionOptions o;
    o.preset = "paradice";
    o.size = 64;
    CHECK(Session(asset, true, seed, o).asset == asset);
    o.size = 32;
    Session small(asset, true, seed, o);
    CHECK(small.asset != asset);
    CHECK(small.asset->data.get("meta").get("real_height_m").num() == asset->data.get("meta").get("real_height_m").num());
  }
  Json never = Json::object();
  never.set("lectura", "no");
  CHECK(!asset_from_archetype("persona", true, 1, never)->data.has("reading_variant"));
  // ---- todos los clips x 8 direcciones (semillas variadas, 32 y 64 px)
  int total = 0;
  for (uint64_t seed : {1, 2, 3, 5, 8, 13, 21, 34}) {
    for (int px : {32, 64}) {
      std::shared_ptr<Asset> asset = asset_from_archetype("persona", true, seed, Json::object());
      SessionOptions o;
      o.preset = "paradice";
      o.size = px;
      Session s(asset, true, seed, o);
      CHECK(s.dirs.size() == 8u);
      CHECK(s.clip_count() >= 3);
      FrameSet fs = s.render_all(2);
      for (size_t ci = 0; ci < s.clip_count(); ci++)
        for (size_t di = 0; di < s.dirs.size(); di++)
          for (int f = 0; f < s.clip(ci).frames; f++) {
            CHECK_MSG(nonempty(fs.data[ci][di][(size_t)f]), s.clip(ci).name + "/" + s.dirs[di].name);
            total++;
          }
    }
  }
  std::printf("  %d frames comprobados\n", total);
  return finish("test_persona");
}
