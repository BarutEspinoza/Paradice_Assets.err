// © 2026 Byleem Codex.
// PRNG: vectores de referencia (PCG32), FNV-1a, muestras de parámetros idénticas a la referencia Python.
#include <cmath>
#include "archetypes.hpp"
#include "testutil.hpp"

using namespace pm;

static bool same_value(const Json& a, const Json& b) {
  if (a.is_num() && b.is_num()) return a.num() == b.num();   // exactitud bit a bit (mismos dobles)
  if (a.type() != b.type()) return false;
  if (a.is_string()) return a.str() == b.str();
  if (a.is_bool()) return a.as_bool() == b.as_bool();
  return a.is_null();
}

static void compare_samples(const Json& samples, const char* tag) {
  int n = 0;
  for (const auto& am : samples.members()) {
    for (const auto& sm : am.second.members()) {
      uint64_t seed = std::strtoull(sm.first.c_str(), nullptr, 10);
      Json got = archetype_sample(am.first, seed);
      const Json& want = sm.second;
      bool ok = got.size() == want.size();
      for (const auto& m : want.members()) {
        const Json* g = got.find(m.first);
        if (!g || !same_value(*g, m.second)) ok = false;
      }
      CHECK_MSG(ok, std::string(tag) + " " + am.first + " semilla " + sm.first + ": " + got.dump());
      n++;
    }
  }
  std::printf("  %s: %d muestras comprobadas\n", tag, n);
}

int main() {
  // vector de referencia oficial de PCG32 (seed=42, stream=54)
  {
    PCG32 r(42, 54);
    const uint32_t want[6] = {0xa15c02b7u, 0x7b47f409u, 0xba1d3330u, 0x83d2f293u, 0xbfa4784bu, 0xcbed606eu};
    for (int i = 0; i < 6; i++) CHECK(r.next_u32() == want[i]);
  }
  CHECK(fnv1a64("humanoid") == 10949912913326353602ULL);
  CHECK(fnv1a64("") == 0xCBF29CE484222325ULL);
  // prng.json de la referencia: primeras 8 salidas, FNV y muestras por arquetipo
  Json g = read_json(std::string(PM_GOLDEN_DIR) + "/prng.json");
  {
    PCG32 r(42, 54);
    const Json& first = g.get("pcg32_seed42_stream54_first8");
    for (size_t i = 0; i < first.size(); i++) CHECK(r.next_u32() == (uint32_t)first.at(i).as_int());
    CHECK(fnv1a64("humanoid") == g.get("fnv1a64_humanoid").as_uint());
  }
  compare_samples(g.get("samples"), "prng.json");
  // muestras extendidas (semillas pequeñas, grandes y extremas) generadas con la referencia
  Json e = read_json(std::string(PM_DATA_DIR) + "/prng_extended.json");
  compare_samples(e.get("samples"), "prng_extended.json");
  // muy importante: random() y uniform() usan doble; choice() el suelo de random()*len
  {
    PCG32 r(1, 2);
    double x = r.random();
    CHECK(x >= 0.0 && x < 1.0);
  }
  return finish("test_prng");
}
