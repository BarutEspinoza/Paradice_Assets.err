// © 2026 Byleem Codex.
// Determinismo: misma semilla -> mismos bytes; independiente del número de hilos y de la memoria reutilizada.
#include <cmath>
#include <cstring>
#include "../include/pixmotor.h"
#include "testutil.hpp"

static std::vector<uint8_t> render_all_sheet(const char* arch, uint64_t seed, const char* opts) {
  pm_model* m = nullptr;
  pm_renderer* r = nullptr;
  CHECK_OK(pm_model_from_archetype(arch, 1, seed, nullptr, &m));
  CHECK_OK(pm_renderer_create(m, opts, &r));
  int32_t w = 0, h = 0;
  CHECK_OK(pm_sheet_size(r, -1, &w, &h));
  std::vector<uint8_t> buf((size_t)w * (size_t)h * 4);
  CHECK_OK(pm_render_sheet(r, -1, buf.data(), buf.size()));
  pm_renderer_free(r);
  pm_model_free(m);
  return buf;
}

int main() {
  const char* archs[] = {"humanoid", "pig", "dog", "cat", "tree", "chair"};
  for (const char* a : archs) {
    auto x = render_all_sheet(a, 5, "{\"preset\":\"paradice\",\"jobs\":1}");
    auto y = render_all_sheet(a, 5, "{\"preset\":\"paradice\",\"jobs\":1}");
    CHECK_MSG(x == y, std::string(a) + ": dos renders con la misma semilla difieren");
    auto z = render_all_sheet(a, 5, "{\"preset\":\"paradice\",\"jobs\":4}");
    CHECK_MSG(x == z, std::string(a) + ": 1 hilo vs 4 hilos difieren");
    auto o = render_all_sheet(a, 6, "{\"preset\":\"paradice\",\"jobs\":1}");
    if (std::strcmp(a, "chair") != 0) CHECK_MSG(x != o, std::string(a) + ": semillas distintas dan el mismo sheet");
  }
  // un frame renderizado dos veces sobre el mismo renderer (memoria de trabajo reutilizada) es idéntico,
  // y no depende del frame renderizado antes
  pm_model* m = nullptr;
  pm_renderer* r = nullptr;
  CHECK_OK(pm_model_from_archetype("humanoid", 1, 3, nullptr, &m));
  CHECK_OK(pm_renderer_create(m, "{\"preset\":\"paradice\"}", &r));
  std::vector<uint8_t> a1(32 * 32 * 4), a2(32 * 32 * 4), tmp(32 * 32 * 4);
  int walk = pm_renderer_find_clip(r, "walk");
  CHECK(walk >= 0);
  CHECK_OK(pm_render_frame(r, walk, 2, 3, a1.data(), a1.size()));
  CHECK_OK(pm_render_frame(r, walk, 4, 6, tmp.data(), tmp.size()));
  CHECK_OK(pm_render_frame(r, walk, 2, 3, a2.data(), a2.size()));
  CHECK(a1 == a2);
  // render por fase con el mismo azimut que la dirección 3 (up_right = -135) y fase 2/6 == frame 2
  std::vector<uint8_t> a3(32 * 32 * 4);
  CHECK_OK(pm_render_phase(r, walk, 2.0 / 6.0, -135.0, NAN, a3.data(), a3.size()));
  CHECK(a1 == a3);
  pm_renderer_free(r);
  pm_model_free(m);
  return finish("test_determinism");
}
