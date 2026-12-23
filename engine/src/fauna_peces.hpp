// © 2026 Byleem Codex.
// Fauna acuática (arquetipo "fish"): peces de agua dulce y de mar, raya, pulpo, calamar, cangrejo, langosta, medusa y tortuga.
// Modelo en metros (1 unidad = 1 m). Las especies pequeñas se amplían (parámetro "ampliar") para que se lean a 24 px/m.
#pragma once
#include <memory>
#include "anim.hpp"
#include "archetypes.hpp"

namespace pm {

const Json& fish_schema();
Json fish_sample(PCG32& rng);
Json fish_build(const Json& params);
std::unique_ptr<Animator> make_fish_animator(const Asset& asset, double upp);

}  // namespace pm
