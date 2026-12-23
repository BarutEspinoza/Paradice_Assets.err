// © 2026 Byleem Codex.
// Fauna acuática (arquetipo "fish"): todas las especies, aspectos y animaciones se construyen y se renderizan.
#include "archetypes.hpp"
#include "asset.hpp"
#include "renderer.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

int main() {
  Json schema;
  std::string err;
  const std::string txt = archetype_schema_text("fish");
  CHECK(Json::parse(txt.data(), txt.size(), schema, err));
  const Json species = schema.at(0).get("options");
  CHECK(species.size() == 20);
  for (const Json& o : species.items()) {
    const std::string id = o.get("id").str();
    for (const char* look : {"normal", "sombra"}) {
      Json q = Json::object();
      q.set("species", id); q.set("look", look);
      std::shared_ptr<Asset> a = asset_from_archetype("fish", false, 0, q);
      CHECK(a->data.get("meta").get_num("real_length_m", 0.0) > 0.0);
      SessionOptions so;
      so.size = 48; so.real_scale = true; so.pixel = true; so.ndirs = 8;
      so.anims = {"swim", "idle", "dart"};
      Session s(a, false, 0, so);
      CHECK(s.clip_count() == 3);
      Scratch sc;
      std::vector<uint8_t> px((size_t)s.width() * (size_t)s.height() * 4);
      s.render_frame(0, 2, 2, sc, px.data());
      int opaque = 0;
      for (size_t i = 3; i < px.size(); i += 4) opaque += px[i] == 255;
      CHECK(opaque > 20);
    }
  }
  // misma semilla, mismos parámetros
  CHECK(archetype_sample("fish", 42).dump(0) == archetype_sample("fish", 42).dump(0));
  return finish("test_peces");
}
