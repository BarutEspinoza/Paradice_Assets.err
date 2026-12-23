// © 2026 Byleem Codex.
// Bloques de construcción: sprites pixel art 3/4 sobre rejilla (celda 24x16 px, nivel 18 px), definidos en catalog/blocks/*.json.
// Contrato de hojas, anclas y máscaras: catalog/README.md, sección "Bloques de construcción".
#pragma once
#include <map>
#include <string>
#include <vector>
#include "export.hpp"

namespace pm {

constexpr int kBlockW = 24;       // ancho de celda en px (1 m)
constexpr int kBlockD = 16;       // fondo de celda en pantalla (1 m, cabeceo de la cámara)
constexpr int kBlockH = 18;       // alto de un nivel (~0,98 m)
constexpr int kRoofRise = 12;     // subida de un tejado por celda (~0,67 m)

struct BlockDef {
  std::string id, label_es, piece, material;
  std::vector<std::string> tags;
  std::map<std::string, std::string> ramps;   // main, joint, trim, glass
};

struct BlockSheet {
  int fw = kBlockW, fh = 0, cols = 1, rows = 1;
  std::vector<std::string> frames;      // nombre de cada celda (fila * cols + columna)
  std::vector<std::string> row_names;   // piezas por máscara: "normal"[, "apilado"]
  Image img;
};

inline bool is_block_id(const std::string& id) { return id.rfind("bloque_", 0) == 0; }
// Carga <catalog_dir>/blocks/*.json (vacío si no existe la carpeta). Lanza Error si un archivo es inválido.
std::vector<BlockDef> load_blocks(const std::string& catalog_dir);
BlockSheet build_block(const BlockDef& def);

}  // namespace pm
