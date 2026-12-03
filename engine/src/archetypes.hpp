// © 2026 Byleem Codex.
// Arquetipos: distribuciones estadísticas de parámetros + constructores de assets (JSON).
// PRNG PCG32 (XSH-RR) escrito a mano; la secuencia es idéntica a generator/archetypes.py.
#pragma once
#include <cstdint>
#include <string>
#include <vector>
#include "json.hpp"

namespace pm {

class PCG32 {
 public:
  PCG32(uint64_t seed, uint64_t stream);
  uint32_t next_u32();
  double random() { return (double)next_u32() / 4294967296.0; }
  double uniform(double a, double b) { return a + (b - a) * random(); }
  template <class T>
  const T& choice(const std::vector<T>& seq) {
    return seq[(size_t)(random() * (double)seq.size())];
  }

 private:
  uint64_t state_, inc_;
};

uint64_t fnv1a64(const std::string& text);
std::vector<std::string> archetype_names();            // ordenados alfabéticamente
bool archetype_exists(const std::string& name);
// PCG32(seed, stream=fnv1a64(nombre)) + 8 salidas descartadas, y muestreo de parámetros.
Json archetype_sample(const std::string& name, uint64_t seed);
Json archetype_defaults(const std::string& name);     // valores por defecto (del esquema)
// Esquema de parámetros (JSON canónico idéntico a `python -m generator schema <arq>`).
std::string archetype_schema_text(const std::string& name);
// Parámetros completos y acotados: faltantes = defecto, números fuera de rango = clamp, enum inválido = defecto.
Json archetype_normalize(const std::string& name, const Json& params);
// params (parcial) + valores por defecto -> asset (JSON listo para Asset)
Json archetype_build(const std::string& name, const Json& params);

}  // namespace pm
