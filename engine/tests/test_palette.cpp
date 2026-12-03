// © 2026 Byleem Codex.
// Paleta cerrada: ningún píxel de ninguna salida puede tener un color fuera de la paleta del asset
// (rampas + contornos), el contorno global, las sombras y el transparente. Nunca se promedian colores.
#include <algorithm>
#include <cstring>
#include "archetypes.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

int main() {
  const char* views[] = {"rpg34", "side", "iso", "top", "25"};
  const OutlineMode modes[] = {OutlineMode::Selective, OutlineMode::Global, OutlineMode::None};
  long pixels = 0, frames = 0;
  for (const std::string& arch : archetype_names()) {
    for (uint64_t seed = 0; seed < 2; seed++) {
      std::shared_ptr<Asset> asset = asset_from_archetype(arch, true, seed, Json::object());
      for (const char* v : views) {
        for (OutlineMode om : modes) {
          SessionOptions o;
          o.preset = "paradice";
          o.view = v;
          o.has_outline = true;
          o.outline = om;
          o.ndirs = 8;
          Session s(asset, true, seed, o);
          std::vector<uint32_t> allowed = s.renderer->allowed_colors();
          FrameSet fs = s.render_all(1);
          for (const auto& c : fs.data)
            for (const auto& d : c)
              for (const auto& f : d) {
                frames++;
                for (size_t i = 0; i + 3 < f.size(); i += 4) {
                  uint32_t px;
                  std::memcpy(&px, &f[i], 4);   // little endian: R en el byte bajo (igual que allowed_colors)
                  pixels++;
                  if (!std::binary_search(allowed.begin(), allowed.end(), px)) {
                    CHECK_MSG(false, arch + " vista " + v + ": color fuera de paleta " + std::to_string(px));
                    return finish("test_palette");
                  }
                }
              }
        }
      }
    }
  }
  CHECK(frames > 0);
  std::printf("  %ld frames, %ld píxeles dentro de la paleta\n", frames, pixels);
  return finish("test_palette");
}
