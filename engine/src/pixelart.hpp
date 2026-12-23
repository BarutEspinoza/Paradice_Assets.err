// © 2026 Byleem Codex.
// Estilo "pixel" (opt-in): rampas con giro de tono, detalle procedural en espacio objeto (racimos de hojas,
// corteza, facetas de roca, vetas) y limpieza de pixel art. El estilo "toon" por defecto no pasa por aquí.
#pragma once
#include <cstdint>
#include <memory>
#include <vector>
#include "asset.hpp"
#include "renderer.hpp"

namespace pm {

enum class Surface : uint8_t { Plain, Foliage, Bark, Rock, Wood, Birch, Snow };
enum class Stamp : uint8_t { Leaf, LeafSmall, Needle, Strand, Snow };

struct PixelMat {
  Rgb c[5];               // sombra profunda, sombra, base, luz, brillo
  Rgb line;               // contorno del lado en sombra (tono oscuro del propio relleno, no negro)
  Surface surface = Surface::Plain;
  bool keep = false;
};

struct LeafAnchor {
  int part = 0;
  V3 p{{0, 0, 0}}, n{{0, 0, 0}};   // espacio local de la parte (estables entre fotogramas)
  V3 cl{{0, 0, 0}};                // centro del manojo grande al que pertenece (luz propia por manojo)
  int8_t bias = 0;                 // oscurecer/aclarar fijo (pisos de las coníferas)
  bool has_cl = false;
  Stamp stamp = Stamp::Leaf;
  uint8_t var = 0;
  int mat = -1;                    // material propio (nieve sobre el follaje); -1 = el de la parte
};

struct PixelStyle {
  std::vector<PixelMat> mats;
  std::vector<Part> parts;          // copia de asset.parts con el núcleo del follaje encogido
  std::vector<LeafAnchor> anchors;
  // personajes (asset con pixel_details): detalles, grupo de cada parte y material con suela
  std::vector<PixelDetail> details;
  std::vector<int> group;
  int sole_mat = -1;
};

std::shared_ptr<const PixelStyle> build_pixel_style(const Asset& asset, double ppu, bool stamps);
// Sombreado de un frame ya trazado (sc tiene depth/mat/pid/lam de cast con supermuestreo cam.ss).
void shade_pixel_art(const PixelStyle& st, const Camera& cam, const V3& light_w, Scratch& sc, uint8_t* rgba,
                     OutlineMode outline, const std::vector<signed char>* mshift);
void pixel_ramp(const std::vector<Rgb>& ramp, Rgb out[5], Rgb& line, bool skin = false);
// Rampa de tile con giro de tono (misma longitud): sombras frías, luces cálidas.
std::vector<Rgb> pixel_tile_ramp(const std::vector<Rgb>& ramp);
// Píxeles opacos sin ningún vecino (8) del mismo color (ruido suelto); 'opaque' recibe el total de opacos.
int count_orphan_pixels(const uint8_t* rgba, int w, int h, int* opaque);

// Trazado de rayos (definido en renderer.cpp).
void cast_parts(const Asset& asset, const std::vector<Part>& parts, const Camera& cam, const V3& light_w, Scratch& sc);

}  // namespace pm
