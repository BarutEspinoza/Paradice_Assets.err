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
  const char* params;   // JSON de parámetros (o nullptr)
};

static const Case kCases[] = {
    {"humanoid_paradice", "humanoid", 0, 0, "{\"preset\":\"paradice\",\"anims\":[\"walk\",\"walk_to_run\"]}", nullptr},
    {"pig_paradice", "pig", 0, 0, "{\"preset\":\"paradice\",\"anims\":[\"walk\",\"idle\"]}", nullptr},
    {"chair_iso8", "chair", 0, 0, "{\"view\":\"iso\",\"dirs\":8,\"anims\":[\"idle\"]}", nullptr},
    {"tree_side", "tree", 0, 0, "{\"view\":\"side\",\"dirs\":4,\"anims\":[\"idle\"]}", nullptr},
    {"humanoid_seed7_top", "humanoid", 1, 7, "{\"view\":\"top\",\"dirs\":4,\"anims\":[\"idle\"]}", nullptr},
    {"humanoid_run_params", "humanoid", 0, 0, "{\"preset\":\"paradice\",\"anims\":[\"run\",\"idle\"]}",
     "{\"build\":1.4,\"legs\":1.3,\"belly\":0.6,\"muscle\":0.8,\"head\":1.3,\"hand\":1.5}"},
    {"dog_paradice", "dog", 0, 0, "{\"preset\":\"paradice\",\"anims\":[\"walk\",\"run\"]}", nullptr},
    {"cat_params", "cat", 0, 0, "{\"preset\":\"paradice\",\"anims\":[\"walk\",\"idle\"]}",
     "{\"tail_len\":1.6,\"ears\":\"floppy\",\"snout_len\":1.5}"},
    {"tree_lean_cone", "tree", 0, 0, "{\"view\":\"rpg34\",\"dirs\":4,\"anims\":[\"idle\"]}",
     "{\"lean\":0.8,\"canopy_shape\":\"cone\",\"trunk_width\":1.4}"},
    {"item_sword_icon", "item", 0, 0, "{\"preset\":\"icon\",\"anims\":[\"idle\"]}", "{\"kind\":\"sword\",\"style\":1}"},
    {"item_axe_icon", "item", 0, 0, "{\"preset\":\"icon\",\"anims\":[\"idle\"]}", "{\"kind\":\"axe\",\"style\":1}"},
    {"item_potion_icon", "item", 0, 0, "{\"preset\":\"icon\",\"anims\":[\"idle\"]}", "{\"kind\":\"potion\",\"style\":1}"},
    {"item_chest_icon", "item", 0, 0, "{\"preset\":\"icon\",\"anims\":[\"idle\"]}", "{\"kind\":\"chest\",\"style\":1}"},
    {"item_coin_icon", "item", 0, 0, "{\"preset\":\"icon\",\"anims\":[\"idle\"]}", "{\"kind\":\"coin\",\"style\":1}"},
    {"item_shield_icon", "item", 0, 0, "{\"preset\":\"icon\",\"anims\":[\"idle\"]}", "{\"kind\":\"shield\",\"style\":1}"},
    {"item_bow_icon", "item", 0, 0, "{\"preset\":\"icon\",\"anims\":[\"idle\"]}", "{\"kind\":\"bow\",\"style\":1}"},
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
    CHECK_OK(pm_model_from_archetype(c.archetype, c.has_seed, c.seed, c.params, &m));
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
  // esquemas de parámetros: texto idéntico al de `python -m generator schema <arquetipo>`
  for (size_t i = 0; i < pm_archetype_count(); i++) {
    const char* an = pm_archetype_name(i);
    if (std::string(an) == "persona" || std::string(an) == "cow" || std::string(an) == "calf" || std::string(an) == "swine" ||
        std::string(an) == "sheep" || std::string(an) == "goat") continue;   // sin referencia Python
    const std::string s = an;
    if (s == "rabbit" || s == "chicken" || s == "duck" || s == "horse") continue;   // corral (sin referencia Python)
    if (std::string(an) == "persona" || std::string(an) == "cow") continue;   // sin referencia Python
    if (std::string(an) == "persona" || std::string(an) == "cow" || std::string(an) == "fish") continue;   // sin referencia Python
    pm_buffer sb = {nullptr, 0};
    CHECK_OK(pm_archetype_schema(an, &sb));
    std::string want = strip_cr(read_file(std::string(PM_GOLDEN_DIR) + "/schema/" + an + ".json"));
    CHECK_MSG(!want.empty() && sb.size + 1 == want.size() && std::memcmp(sb.data, want.data(), sb.size) == 0 && want.back() == '\n',
              std::string("schema ") + an);
    pm_buffer_free(&sb);
  }
  CHECK(pm_archetype_schema("dragon", nullptr) != PM_OK);
  std::printf("  píxeles distintos: %d de %d; PNG idénticos byte a byte: %d de %d (informativo: compresor distinto)\n",
              px_diff, px_total, png_bytes_equal, png_total);
  return finish("test_golden");
}
