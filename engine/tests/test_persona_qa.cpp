// © 2026 Byleem Codex.
// Control de calidad de semillas "persona" a base 48 (24 px/m, estilo pixel): ojos a la vista, silueta legible, nada
// recortado por el marco y ropa distinta de la piel y entre sí.
#include <cmath>
#include <cstdio>
#include "archetypes.hpp"
#include "pixelart.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

static double value_of(const Rgb& c) {
  auto lin = [](int x) { return std::pow(x / 255.0, 2.2); };
  return std::cbrt(0.2126 * lin(c.v[0]) + 0.7152 * lin(c.v[1]) + 0.0722 * lin(c.v[2]));
}
static const Material* mat(const Asset& a, const char* n) {
  for (const Material& m : a.materials) if (m.name == n) return &m;
  return nullptr;
}

int main() {
  for (uint64_t seed = 0; seed < 64; seed++) {
    const std::string tag = "semilla " + std::to_string(seed);
    std::shared_ptr<Asset> asset = asset_from_archetype("persona", true, seed, Json::object());
    const Json meta = asset->data.get("meta");
    asset->real_scale = 1.0 / meta.get("units_per_m").num();   // como el catálogo: cada uno con su altura real
    const double H = meta.get("real_height_m").num();
    SessionOptions o;
    o.preset = "paradice";
    o.size = 48;
    o.real_scale = true;
    o.pixel = true;
    const bool full = seed < 12;   // todos los clips en unas cuantas; idle en el resto
    if (!full) { o.anims = {"idle"}; o.frames["idle"] = 1; }
    Session s(asset, true, seed, o);
    CHECK_MSG(!s.asset->pixel_details.empty(), tag + " sin detalles");
    const int w = s.renderer->frame_w(), h = s.renderer->frame_h();
    // ropa frente a piel y prenda superior frente a inferior
    const Material *skin = mat(*s.asset, "skin"), *top = mat(*s.asset, "shirt"), *pants = mat(*s.asset, "pants");
    CHECK(skin && top && pants);
    CHECK_MSG(std::fabs(value_of(skin->ramp[2]) - value_of(top->ramp[2])) >= 0.07, tag + " ropa = piel");
    CHECK_MSG(std::fabs(value_of(pants->ramp[2]) - value_of(top->ramp[2])) >= 0.08, tag + " pantalón = camisa");
    Rgb eye[5], line;
    pixel_ramp(mat(*s.asset, "eye")->ramp, eye, line);
    FrameSet fs = s.render_all(2);
    for (size_t ci = 0; ci < s.clip_count(); ci++)
      for (size_t di = 0; di < s.dirs.size(); di++)
        for (int f = 0; f < s.clip(ci).frames; f++) {
          const std::vector<uint8_t>& px = fs.data[ci][di][(size_t)f];
          const std::string where = tag + " " + s.clip(ci).name + "/" + s.dirs[di].name + " " + std::to_string(f);
          int eyes = 0, x0 = w, x1 = -1, y0 = h, y1 = -1, border = 0;
          for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++) {
              const uint8_t* p = &px[((size_t)y * w + x) * 4];
              if (p[3] != 255) continue;
              x0 = std::min(x0, x); x1 = std::max(x1, x); y0 = std::min(y0, y); y1 = std::max(y1, y);
              if (x == 0 || y == 0 || x == w - 1 || y == h - 1) border++;
              if (p[0] == eye[2].v[0] && p[1] == eye[2].v[1] && p[2] == eye[2].v[2]) eyes++;
            }
          CHECK_MSG(border == 0, where + " recortado");
          CHECK_MSG(y1 - y0 >= (int)(H * 24 * 0.65) && x1 - x0 >= 9, where + " silueta " + std::to_string(x1 - x0 + 1) + "x" + std::to_string(y1 - y0 + 1));
          if (s.clip(ci).name != "idle") continue;
          if (s.dirs[di].name == "down") CHECK_MSG(eyes >= 4, where + " ojos tapados (" + std::to_string(eyes) + ")");
          if (s.dirs[di].name == "down_left" || s.dirs[di].name == "down_right")
            CHECK_MSG(eyes >= 2, where + " ojos tapados (" + std::to_string(eyes) + ")");
          if (s.dirs[di].name == "up") CHECK_MSG(eyes == 0, where + " ojos por detrás");
        }
  }
  return finish("test_persona_qa");
}
