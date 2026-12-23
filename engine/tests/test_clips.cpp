// © 2026 Byleem Codex.
// Cada clip (incluidas las transiciones) en las 8 direcciones produce frames no vacíos; los clips de marcha
// de bípedos y cuadrúpedos cambian entre frames; las transiciones cumplen el contrato de metadatos.
#include <cstring>
#include "archetypes.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

static bool nonempty(const std::vector<uint8_t>& f) {
  for (size_t i = 3; i < f.size(); i += 4) {
    // opaco del objeto (no solo sombra): alfa 255
    if (f[i] == 255) return true;
  }
  return false;
}

int main() {
  int total = 0;
  for (const std::string& arch : archetype_names()) {
    std::shared_ptr<Asset> asset = asset_from_archetype(arch, true, 1, Json::object());
    SessionOptions o;
    o.preset = arch == "item" ? "icon" : "paradice";   // los objetos se renderizan como iconos (1 dirección)
    Session s(asset, true, 1, o);
    CHECK(s.dirs.size() == (arch == "item" ? 1u : 8u));
    FrameSet fs = s.render_all(2);
    for (size_t ci = 0; ci < s.clip_count(); ci++) {
      const Clip& c = s.clip(ci);
      for (size_t di = 0; di < s.dirs.size(); di++)
        for (int f = 0; f < c.frames; f++) {
          CHECK_MSG(nonempty(fs.data[ci][di][(size_t)f]), arch + "/" + c.name + "/" + s.dirs[di].name + "/" + std::to_string(f));
          total++;
        }
      // clips con movimiento: no todos los frames iguales (en dirección down)
      if (c.kind == "gait") {
        bool differ = false;
        for (int f = 1; f < c.frames; f++) differ |= fs.data[ci][0][(size_t)f] != fs.data[ci][0][0];
        CHECK_MSG(differ, arch + "/" + c.name + ": frames idénticos");
      }
      if (c.kind == "transition") {
        CHECK(c.frames == 3);
        CHECK(!c.from.empty() && !c.to.empty());
        CHECK(s.find_clip(c.from) >= 0 && s.find_clip(c.to) >= 0);
        CHECK(c.from_frame >= 0 && c.from_frame < s.clip((size_t)s.find_clip(c.from)).frames);
      }
    }
    // orden de las filas del sheet combinado del preset paradice: walk, idle, run, transiciones
    if (s.clip_count() >= 3 && arch != "fish") {   // la fauna acuática no camina (swim, idle, dart)
      CHECK(s.clip(0).name == "walk" && s.clip(1).name == "idle" && s.clip(2).name == "run");
    }
  }
  std::printf("  %d frames comprobados (todos los clips x direcciones x 7 arquetipos)\n", total);
  // número de clips esperado: bípedos/cuadrúpedos 3 + 6 transiciones; árbol y silla 1
  {
    Session s(asset_from_archetype("humanoid", false, 0, Json::object()), false, 0, SessionOptions{});
    CHECK(s.clip_count() == 9);
    Session t(asset_from_archetype("tree", false, 0, Json::object()), false, 0, SessionOptions{});
    CHECK(t.clip_count() == 1);
  }
  return finish("test_clips");
}
