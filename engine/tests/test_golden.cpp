// © 2026 Byleem Codex.
// Paridad con los golden de la referencia Python (generator/tests/golden), usando solo el API C.
//  - Metadatos JSON y .tres: igualdad byte a byte.
//  - PNG: igualdad de píxeles decodificados (RGBA). La igualdad de bytes del fichero PNG depende del
//    compresor (la referencia usa zlib-ng vía Pillow; aquí stb) y se informa pero no se exige.
#include <algorithm>
#include <cstring>
#include "../include/pixmotor.h"
#include "export.hpp"
#include "testutil.hpp"

struct Case {
  const char* name;
  const char* archetype;
  int has_seed;
  uint64_t seed;
  const char* options;
};

static const Case kCases[] = {
    {"humanoid_paradice", "humanoid", 0, 0, "{\"preset\":\"paradice\",\"anims\":[\"walk\",\"walk_to_run\"]}"},
    {"pig_paradice", "pig", 0, 0, "{\"preset\":\"paradice\",\"anims\":[\"walk\",\"idle\"]}"},
    {"chair_iso8", "chair", 0, 0, "{\"view\":\"iso\",\"dirs\":8,\"anims\":[\"idle\"]}"},
    {"tree_side", "tree", 0, 0, "{\"view\":\"side\",\"dirs\":4,\"anims\":[\"idle\"]}"},
    {"humanoid_seed7_top", "humanoid", 1, 7, "{\"view\":\"top\",\"dirs\":4,\"anims\":[\"idle\"]}"},
};

// Los .json/.tres de referencia se leen sin '\r' (Git en Windows puede convertir los finales de línea).
static std::string strip_cr(std::string s) {
  s.erase(std::remove(s.begin(), s.end(), '\r'), s.end());
  return s;
}

static std::string join_path(const char* name, const std::string& file) {
  return std::string(PM_GOLDEN_DIR) + "/" + name + "/" + file;
}

int main() {
  int png_total = 0, png_bytes_equal = 0, px_total = 0, px_diff = 0;
  for (const Case& c : kCases) {
    pm_model* m = nullptr;
    pm_renderer* r = nullptr;
    CHECK_OK(pm_model_from_archetype(c.archetype, c.has_seed, c.seed, nullptr, &m));
    CHECK_OK(pm_renderer_create(m, c.options, &r));
    if (!m || !r) continue;
    // sheets por animación y combinado
    int nclips = pm_renderer_clip_count(r);
    for (int ci = -1; ci < nclips; ci++) {
      std::string file;
      if (ci < 0) {
        file = std::string(c.name) + "_sheet.png";
      } else {
        pm_clip_info info;
        CHECK_OK(pm_renderer_clip_info(r, ci, &info));
        file = std::string(c.name) + "_" + info.name + ".png";
      }
      int32_t w = 0, h = 0;
      CHECK_OK(pm_sheet_size(r, ci, &w, &h));
      std::vector<uint8_t> rgba((size_t)w * (size_t)h * 4);
      CHECK_OK(pm_render_sheet(r, ci, rgba.data(), rgba.size()));
      std::string gold = read_file(join_path(c.name, file));
      CHECK_MSG(!gold.empty(), "falta golden " + file);
      pm::Image g = pm::decode_png((const uint8_t*)gold.data(), gold.size());
      CHECK_MSG(g.w == w && g.h == h, file + ": dimensiones");
      if (g.w == w && g.h == h) {
        int nd = 0;
        for (size_t i = 0; i < (size_t)w * (size_t)h; i++)
          if (std::memcmp(&g.rgba[i * 4], &rgba[i * 4], 4) != 0) nd++;
        CHECK_MSG(nd == 0, file + ": " + std::to_string(nd) + " píxeles distintos");
        px_total += w * h;
        px_diff += nd;
      }
      pm_buffer png = {nullptr, 0};
      CHECK_OK(pm_encode_png(rgba.data(), w, h, &png));
      png_total++;
      if (png.size == gold.size() && std::memcmp(png.data, gold.data(), png.size) == 0) png_bytes_equal++;
      pm_buffer_free(&png);
    }
    // metadatos y .tres (byte a byte)
    pm_buffer b = {nullptr, 0};
    CHECK_OK(pm_export_metadata_json(r, c.name, &b));
    std::string want = strip_cr(read_file(join_path(c.name, std::string(c.name) + ".json")));
    CHECK_MSG(b.size == want.size() && std::memcmp(b.data, want.data(), b.size) == 0, std::string(c.name) + ".json");
    pm_buffer_free(&b);
    CHECK_OK(pm_export_godot_tres(r, c.name, "res://", &b));
    want = strip_cr(read_file(join_path(c.name, std::string(c.name) + ".tres")));
    CHECK_MSG(b.size == want.size() && std::memcmp(b.data, want.data(), b.size) == 0, std::string(c.name) + ".tres");
    pm_buffer_free(&b);
    pm_renderer_free(r);
    pm_model_free(m);
  }
  std::printf("  píxeles distintos: %d de %d; PNG idénticos byte a byte: %d de %d (informativo: compresor distinto)\n",
              px_diff, px_total, png_bytes_equal, png_total);
  return finish("test_golden");
}
