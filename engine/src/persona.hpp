// © 2026 Byleem Codex.
// Arquetipo "persona": cuerpo humano generativo (proporciones correlacionadas), ropa por capas, peinados, sombreros,
// accesorios y roles. Sustituye a "humanoid" como humano por defecto (humanoid se conserva intacto).
#pragma once
#include "archetypes.hpp"
#include <string>
#include "json.hpp"

namespace pm {

Json persona_sample(PCG32& rng);
Json persona_build(const Json& p);
const Json& persona_schema();   // esquema de parámetros (mismo formato que el de los demás arquetipos)

// ---- equipamiento intercambiable (conjunto completo de animaciones)
struct PersonaEquip {
  std::string main_hand, off_hand, head, body, back;   // "" = ranura vacía
  std::string material = "iron";                       // wood | iron | steel | gold
};
// Construye el asset "de juego": esqueleto con huesos de objeto y capa, sin equipamiento propio salvo el pedido.
Json persona_build_equipped(const Json& params, const PersonaEquip& eq);
// Equipamiento natural del personaje según su oficio y semilla (main_hand, off_hand, head, body, back).
PersonaEquip persona_default_loadout(const Json& params);
// Rampa de 4 tonos de un material de equipamiento.
Json persona_material_ramp(const std::string& material);

}  // namespace pm
