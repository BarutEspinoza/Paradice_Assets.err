// © 2026 Byleem Codex.
// Animaciones de juego del personaje "persona": poses clave con curvas de aceleración (anticipación, sobrepaso,
// arrastre de capa y pelo), piernas por IK/FK y colocación del objeto en el puño.
#pragma once
#include <vector>
#include "anim.hpp"

namespace pm {

// 'clips' entra con idle/walk/run/sprint: se completan con el resto y a todas se les coloca el objeto en la mano.
void add_persona_moves(const Skeleton& sk, const Json& cfg, std::vector<Clip>& clips);

}  // namespace pm
