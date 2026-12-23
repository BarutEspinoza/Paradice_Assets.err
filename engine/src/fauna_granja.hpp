// © 2026 Byleem Codex.
// Fauna de granja a escala real (modelos en metros): crías de vaca, cerdo, oveja y cabra, con etapas de edad.
#pragma once
#include <memory>
#include <string>
#include "anim.hpp"
#include "archetypes.hpp"

namespace pm {

Json granja_calf_sample(PCG32& rng);
Json granja_calf_build(const Json& p);    // becerro/ternera, novillo/vaquilla, toro/vaca (usa el arquetipo cow)
Json granja_swine_sample(PCG32& rng);
Json granja_swine_build(const Json& p);   // cerda, verraco y lechones
Json granja_sheep_sample(PCG32& rng);
Json granja_sheep_build(const Json& p);   // oveja, carnero, borrego y cordero
Json granja_goat_sample(PCG32& rng);
Json granja_goat_build(const Json& p);    // cabra, macho cabrío y cabrito
const char* granja_schema_text(const std::string& name);   // nullptr si no es de este módulo

// Animador "farm": idle, walk, run, graze, rest; las crías añaden hop, follow y nurse.
std::unique_ptr<Animator> make_farm_animator(const Asset& asset, double upp);

}  // namespace pm
