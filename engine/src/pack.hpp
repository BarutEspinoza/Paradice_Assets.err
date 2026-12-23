// © 2026 Byleem Codex.
// Paquete de juego a escala real: sprites (props y personajes) con hojas de 8 vistas, tiles y biomas + manifest.json.
// Formato y convenciones: catalog/README.md, sección "Escala real y paquetes de juego".
#pragma once
#include <functional>
#include <string>
#include <vector>
#include "catalog.hpp"
#include "tiles.hpp"

namespace pm {

struct PackRequest {
  int res = 32;                          // modo de resolución: 16, 32, 48 o 64 (px_per_m = res/2, tile_px = res/2 con mínimo 16)
  std::string out;                       // directorio de salida
  std::vector<std::string> ids;          // ids de entradas del catálogo (vacío + sin categorías = todas)
  std::vector<std::string> categories;   // categorías (recursivas)
  std::vector<std::string> characters = {"humanoid", "dog"};   // arquetipos con 8 direcciones y marchas
  std::vector<std::string> tiles;        // ids de entradas de tile
  std::vector<std::string> biomes;       // ids de bioma
  std::vector<std::string> keep_anims;   // lista blanca de animaciones de los sprites (vacío = todas)
  int max_sheet_kb = 0;                  // tope de PNG por hoja de sprite (0 = sin tope): si se supera se guardan 4 y luego 1 vistas
  std::string biome_state = "nuevo";
  uint64_t seed = 1;                     // semilla de tiles y biomas
  int jobs = 1;
  bool with_tiles_catalog = true;
  bool pixel = false;                    // estilo "pixel" para sprites y personajes (los tiles usan TileCatalog::pixel)
  std::string blocks_dir;                // carpeta del catálogo de la que leer blocks/ (vacío = sin bloques)
  std::vector<std::string> blocks = {"all"};   // "all", "none" o ids bloque_*; solo a res 48
  // transiciones orgánicas y detalles sueltos: se piden con TileCatalog::organic y van en biomes[].organic
};

struct PackSummary {
  int sprites = 0, characters = 0, tiles = 0, biomes = 0, blocks = 0;
  size_t block_bytes = 0;
  size_t bytes = 0;
  std::vector<std::string> warnings;
};

// tcat puede ser nulo si no se piden tiles ni biomas. Lanza Error si algo no se puede construir.
PackSummary build_pack(const Catalog& cat, const TileCatalog* tcat, const PackRequest& req, const std::function<void(const std::string&)>& log = nullptr);

}  // namespace pm
