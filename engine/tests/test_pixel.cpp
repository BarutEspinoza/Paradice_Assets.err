// © 2026 Byleem Codex.
// Estilo "pixel": determinista, paleta cerrada, casi sin píxeles huérfanos y sin tocar el estilo toon.
#include <algorithm>
#include <cstdio>
#include <vector>
#include "options.hpp"
#include "pixelart.hpp"
#include "session.hpp"

using namespace pm;

static int fails = 0;
#define CHECK(cond, ...) do { if (!(cond)) { fails++; std::printf("FALLO: "); std::printf(__VA_ARGS__); std::printf("\n"); } } while (0)

int main() {
  const double kMaxOrphans = 0.02;   // fracción de píxeles opacos sin ningún vecino igual
  for (const char* arch : {"tree", "chair", "persona", "dog"}) {
    for (uint64_t seed : {1ull, 7ull, 12ull}) {
      for (int res : {16, 32, 64}) {
        SessionOptions o;
        o.size = res;
        o.real_scale = true;
        o.pixel = true;
        o.anims = {"idle"};
        std::shared_ptr<Asset> asset = asset_from_archetype(arch, true, seed, Json::object());
        Session a(asset, true, seed, o), b(asset, true, seed, o);
        const int w = a.width(), h = a.height();
        std::vector<uint8_t> x((size_t)w * h * 4), y(x.size());
        Scratch s1, s2;
        const std::vector<uint32_t> allowed = a.renderer->allowed_colors();
        for (size_t d = 0; d < a.dirs.size(); d++) {
          a.render_frame(0, 0, d, s1, x.data());
          b.render_frame(0, 0, d, s2, y.data());
          CHECK(x == y, "%s seed %d res %d dir %zu: no determinista", arch, (int)seed, res, d);
          bool closed = true;
          for (size_t i = 0; i < x.size(); i += 4) {
            const uint32_t c = x[i] | ((uint32_t)x[i + 1] << 8) | ((uint32_t)x[i + 2] << 16) | ((uint32_t)x[i + 3] << 24);
            closed &= std::binary_search(allowed.begin(), allowed.end(), c);
          }
          CHECK(closed, "%s seed %d res %d dir %zu: color fuera de la paleta", arch, (int)seed, res, d);
          int opaque = 0;
          const int orphans = count_orphan_pixels(x.data(), w, h, &opaque);
          CHECK(opaque > 0, "%s seed %d res %d: render vacío", arch, (int)seed, res);
          if (res >= 32)
            CHECK(orphans <= kMaxOrphans * opaque, "%s seed %d res %d dir %zu: %d huérfanos de %d", arch, (int)seed, res, d, orphans, opaque);
        }
      }
    }
  }
  // la opción "style" se interpreta y el valor por defecto sigue siendo toon
  Json j = Json::object();
  CHECK(!parse_options(j).pixel, "el estilo por defecto debe ser toon");
  j.set("style", "pixel");
  CHECK(parse_options(j).pixel, "\"style\":\"pixel\" no se aplica");
  std::printf("test_pixel: %d fallos\n", fails);
  return fails ? 1 : 0;
}
