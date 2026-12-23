// © 2026 Byleem Codex.
// Apicultura: puntos de anclaje de panales y colmenas, y enjambres ambientales (abejas, abejorros, avispas).
// A 24 px/m una abeja mide ~0,3 px: no se modela en 3D, se dibuja como motas de 1-2 px con ala que centellea.
#pragma once
#include <array>
#include <cstdint>
#include <string>
#include <vector>
#include "json.hpp"

namespace pm {

// Tipos de anclaje que usa el generador de mundo (etiqueta "anclaje:<id>" de las entradas del catálogo).
struct AttachType {
  const char* id;
  const char* label_es;
};
const std::vector<AttachType>& bee_attach_types();                    // arbol_rama, tronco_hueco, roca, pared, suelo
std::string bee_attach_of_tags(const std::vector<std::string>& tags);  // "" si no tiene o no es válido

struct SwarmSpec {
  std::string kind = "abejas";        // abejas | abejorros | avispas
  std::string pattern = "enjambre";   // enjambre (vuelo en bucle alrededor del nido) | flores (nido -> flor -> nido)
  int count = 8;                      // 1..64
  double radius_m = 0.55;             // radio del enjambre
  int frames = 24;                    // 4..240; el fotograma 'frames' coincide con el 0
  int fps = 12;
  double px_per_m = 24.0;
  uint64_t seed = 1;
  std::vector<std::array<double, 2>> flowers_m;   // destinos relativos al nido: x derecha, y abajo (metros en pantalla)
};

struct BeeDot {
  int x = 0, y = 0;    // píxel del cuerpo relativo al nido
  int dir = 1;         // 1 mira a la derecha, -1 a la izquierda
  bool wing = false;   // ala arriba en este fotograma
};

struct SwarmSheet {
  int frame_w = 0, frame_h = 0, frames = 0, fps = 0;
  int anchor_x = 0, anchor_y = 0;      // posición del nido dentro de cada celda
  std::vector<uint8_t> rgba;           // tira horizontal (frame_w*frames x frame_h)
};

std::vector<BeeDot> swarm_positions(const SwarmSpec& s, int frame);   // lanza Error si kind/pattern no existen
SwarmSheet swarm_render(const SwarmSpec& s);
Json swarm_meta(const SwarmSpec& s, const SwarmSheet& sheet);
std::vector<uint32_t> swarm_palette(const std::string& kind);          // 0xRRGGBBAA

}  // namespace pm
