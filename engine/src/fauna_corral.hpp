// © 2026 Byleem Codex.
// Fauna de corral (conejo, gallina, pato, caballo): adultos macho/hembra y crías, a escala real (modelo en metros).
#pragma once
#include <memory>
#include <string>
#include "anim.hpp"
#include "archetypes.hpp"

namespace pm {

Json rabbit_sample(PCG32& rng);
Json rabbit_build(const Json& p);
Json chicken_sample(PCG32& rng);
Json chicken_build(const Json& p);
Json duck_sample(PCG32& rng);
Json duck_build(const Json& p);
Json horse_sample(PCG32& rng);
Json horse_build(const Json& p);
// Texto JSON del esquema de parámetros; nullptr si el arquetipo no es de corral.
const char* corral_schema_text(const std::string& name);
// Animador "type": "corral".
std::unique_ptr<Animator> make_corral_animator(const Asset& asset, double upp);

}  // namespace pm
