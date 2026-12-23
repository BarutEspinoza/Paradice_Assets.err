// © 2026 Byleem Codex.
// Apicultura: enjambres (determinismo, bucle, paleta cerrada) y anclajes.
#include <algorithm>
#include <cstdlib>
#include "fauna_abejas.hpp"
#include "testutil.hpp"

using namespace pm;

int main() {
  for (const char* kind : {"abejas", "abejorros", "avispas"}) {
    for (const char* pattern : {"enjambre", "flores"}) {
      SwarmSpec s;
      s.kind = kind;
      s.pattern = pattern;
      s.seed = 7;
      s.frames = std::string(pattern) == "flores" ? 96 : 24;
      s.flowers_m = {{1.2, 0.6}, {-1.0, 0.8}};
      const SwarmSheet a = swarm_render(s), b = swarm_render(s);
      CHECK(a.rgba == b.rgba);
      CHECK(a.anchor_x > 0 && a.anchor_x < a.frame_w && a.anchor_y > 0 && a.anchor_y < a.frame_h);
      const std::vector<uint32_t> pal = swarm_palette(kind);
      bool closed = true;
      for (size_t i = 0; i < a.rgba.size(); i += 4) {
        const uint32_t c = ((uint32_t)a.rgba[i] << 24) | ((uint32_t)a.rgba[i + 1] << 16) | ((uint32_t)a.rgba[i + 2] << 8) | a.rgba[i + 3];
        closed &= std::find(pal.begin(), pal.end(), c) != pal.end();
      }
      CHECK(closed);
      // bucle: el paso del último fotograma al primero no es mayor que los pasos normales
      int step = 0, wrap = 0;
      for (int f = 0; f < s.frames; f++) {
        const auto p = swarm_positions(s, f), q = swarm_positions(s, f + 1);
        CHECK(p.size() == (size_t)s.count);
        for (size_t i = 0; i < p.size(); i++) {
          const int d = std::abs(p[i].x - q[i].x) + std::abs(p[i].y - q[i].y);
          (f == s.frames - 1 ? wrap : step) = std::max(f == s.frames - 1 ? wrap : step, d);
        }
      }
      CHECK(wrap <= step);
      SwarmSpec other = s;
      other.seed = 8;
      CHECK(swarm_render(other).rgba != a.rgba);
    }
  }
  bool threw = false;
  try { SwarmSpec s; s.kind = "moscas"; swarm_render(s); } catch (const Error&) { threw = true; }
  CHECK(threw);
  CHECK(bee_attach_types().size() == 5);
  CHECK(bee_attach_of_tags({"panal", "anclaje:roca"}) == "roca");
  CHECK(bee_attach_of_tags({"anclaje:nube"}).empty());
  return finish("test_abejas");
}
