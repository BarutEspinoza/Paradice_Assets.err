// © 2026 Byleem Codex.
// Efectos de rotura sobre la silueta renderizada (funcionan igual en cualquier vista/dirección).
#pragma once
#include "anim.hpp"
#include "renderer.hpp"

namespace pm {

// Rotura: el objeto en reposo se parte en cfg.chunks trozos (Voronoi con borde irregular sobre sus píxeles) que salen
// despedidos con gravedad, giro y un rebote, se encogen y se desvanecen (por tramado, sin colores nuevos), más
// cfg.debris píxeles sueltos. u en [0,1]: u=0 es el objeto intacto; u=1 deja solo la sombra.
void render_shatter(const Renderer& r, const Pose& rest, const ShatterCfg& cfg, double u, double az, double elev, Scratch& sc,
                    uint8_t* rgba);

}  // namespace pm
