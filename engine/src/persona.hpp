// © 2026 Byleem Codex.
// Arquetipo "persona": cuerpo humano generativo (proporciones correlacionadas), ropa por capas, peinados, sombreros,
// accesorios y roles. Sustituye a "humanoid" como humano por defecto (humanoid se conserva intacto).
#pragma once
#include "archetypes.hpp"
#include "json.hpp"

namespace pm {

Json persona_sample(PCG32& rng);
Json persona_build(const Json& p);
const Json& persona_schema();   // esquema de parámetros (mismo formato que el de los demás arquetipos)

}  // namespace pm
