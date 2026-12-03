// © 2026 Byleem Codex.
// Goldens de regresión generados por el propio motor C++ (la referencia Python está congelada y no cubre recetas).
// Para regenerarlos tras un cambio intencionado: PM_UPDATE_GOLDEN=1 ./test_golden_cpp
// También prueba el API C del catálogo.
#include <cstdlib>
#include <cstring>
#include "../include/pixmotor.h"
#include "catalog.hpp"
#include "export.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

struct G { const char* entry; int px; const char* anim; int dir; int frames; };
static const G kCases[] = {
    {"oak", 32, "idle", 1, 4},          {"oak", 16, "idle", 1, 2},      {"chest_wood", 32, "open", 1, 5},
    {"candle_white", 32, "idle", 1, 4}, {"handcart", 32, "drive", 1, 4}, {"boulder_mossy", 64, "break", 1, 6},
    {"crate_wood", 32, "cracking", 1, 4},  {"wheat", 32, "grow", 1, 4},
};

int main() {
  Catalog cat;
  cat.load_dir(PM_CATALOG_DIR);
  bool update = std::getenv("PM_UPDATE_GOLDEN") != nullptr;
  for (const G& g : kCases) {
    std::string name = std::string(g.entry) + "_" + std::to_string(g.px) + "_" + g.anim;
    if (!cat.has_entry(g.entry)) { CHECK_MSG(false, std::string("falta entrada ") + g.entry); continue; }
    std::shared_ptr<Asset> as = cat.build(g.entry, Json::object(), false, 0, g.px);
    SessionOptions so; so.ndirs = 8; so.size = g.px; so.anims = {g.anim};
    Session s(as, false, 0, so);
    if (s.clip_count() == 0) { CHECK_MSG(false, name + ": sin clips (" + g.anim + ")"); continue; }
    FrameSet fs = s.render_all(2);
    int nf = s.clip(0).frames;
    int step = nf > g.frames ? nf / g.frames : 1;
    std::vector<int> pick;
    for (int f = 0; f < nf && (int)pick.size() < g.frames; f += step) pick.push_back(f);
    int W = g.px * (int)pick.size(), H = g.px;
    std::vector<uint8_t> img((size_t)W * H * 4, 0);
    for (size_t k = 0; k < pick.size(); k++) {
      const std::vector<uint8_t>& fr = fs.data[0][(size_t)g.dir][(size_t)pick[k]];
      for (int y = 0; y < g.px; y++)
        std::memcpy(&img[((size_t)y * W + k * (size_t)g.px) * 4], &fr[(size_t)y * g.px * 4], (size_t)g.px * 4);
    }
    std::string path = std::string(PM_GOLDEN_CPP_DIR) + "/" + name + ".png";
    if (update) {
      std::vector<uint8_t> png = encode_png(img.data(), W, H);
      FILE* f = std::fopen(path.c_str(), "wb");
      if (f) { std::fwrite(png.data(), 1, png.size(), f); std::fclose(f); }
      continue;
    }
    std::string gold = read_file(path);
    CHECK_MSG(!gold.empty(), "falta golden " + path);
    if (gold.empty()) continue;
    Image gi = decode_png((const uint8_t*)gold.data(), gold.size());
    CHECK_MSG(gi.w == W && gi.h == H, name + ": dimensiones");
    if (gi.w == W && gi.h == H) {
      int nd = 0;
      for (size_t i = 0; i < (size_t)W * H; i++) if (std::memcmp(&gi.rgba[i * 4], &img[i * 4], 4) != 0) nd++;
      CHECK_MSG(nd == 0, name + ": " + std::to_string(nd) + " píxeles distintos");
    }
  }

  // --- API C del catálogo ---
  pm_catalog* c = nullptr;
  CHECK_OK(pm_catalog_create(&c));
  CHECK_OK(pm_catalog_load_dir(c, PM_CATALOG_DIR));
  pm_buffer b = {nullptr, 0};
  CHECK_OK(pm_catalog_categories(c, &b));
  CHECK(b.size > 10);
  pm_buffer_free(&b);
  CHECK_OK(pm_catalog_list_entries(c, "", 1, &b));
  { Json j; std::string err; CHECK(Json::parse((const char*)b.data, b.size, j, err) && j.is_array() && j.size() >= 40); }
  pm_buffer_free(&b);
  CHECK_OK(pm_catalog_list_entries(c, "naturaleza/arboles", 0, &b));
  pm_buffer_free(&b);
  CHECK_OK(pm_catalog_entry_info(c, "oak", &b)); pm_buffer_free(&b);
  CHECK_OK(pm_catalog_entry_schema(c, "oak", &b));
  { std::string s((const char*)b.data, b.size); CHECK(s.find("desgaste") != std::string::npos); }
  pm_buffer_free(&b);
  CHECK_OK(pm_catalog_entry_animations(c, "oak", &b)); pm_buffer_free(&b);
  // parámetros resueltos: preset + semilla + cambios manuales (los cambios mandan)
  {
    pm_buffer p0 = {nullptr, 0}, p1 = {nullptr, 0};
    CHECK_OK(pm_catalog_entry_params(c, "oak", nullptr, 1, 3, &p0));
    CHECK_OK(pm_catalog_entry_params(c, "oak", "{\"moss\":0.5}", 1, 3, &p1));
    Json j0, j1; std::string err;
    CHECK(Json::parse((const char*)p0.data, p0.size, j0, err) && Json::parse((const char*)p1.data, p1.size, j1, err));
    CHECK(j1.get_num("moss", -1) == 0.5 && j0.has("moss"));
    pm_buffer_free(&p0); pm_buffer_free(&p1);
  }
  pm_model* m = nullptr;
  CHECK_OK(pm_catalog_build_model(c, "oak", "{\"moss\":0.5}", 1, 3, 32, &m));
  CHECK(m != nullptr);
  if (m) {
    pm_renderer* r = nullptr;
    CHECK_OK(pm_renderer_create(m, "{\"dirs\":4,\"size\":32,\"anims\":[\"idle\"]}", &r));
    if (r) pm_renderer_free(r);
    CHECK_OK(pm_model_animations(m, &b)); pm_buffer_free(&b);
    pm_model_free(m);
  }
  CHECK(pm_catalog_build_model(c, "no_existe", nullptr, 0, 0, 32, &m) != 0);
  CHECK_OK(pm_catalog_validate(c, &b));
  { Json j; std::string err; CHECK(Json::parse((const char*)b.data, b.size, j, err)); CHECK(j.get_num("errors", -1) == 0); }
  pm_buffer_free(&b);
  pm_catalog_free(c);
  return finish("test_golden_cpp");
}
