// © 2026 Byleem Codex.
// Exportación: spritesheets, metadatos JSON, SpriteFrames .tres de Godot 4, PNG.
#pragma once
#include <cstdint>
#include <map>
#include <string>
#include <vector>
#include "session.hpp"

namespace pm {

struct Image {
  int w = 0, h = 0;
  std::vector<uint8_t> rgba;
};

Image anim_sheet(const Session& s, const FrameSet& fs, size_t clip_i);   // filas = direcciones, columnas = frames
Image combined_sheet(const Session& s, const FrameSet& fs);              // filas = (clip, dirección)
void sheet_size(const Session& s, int clip_i, int& w, int& h);           // clip_i = -1: combinado

// nombre de archivo de cada sheet: <name>_<anim>.png ; combinado: <name>_sheet.png
std::string sheet_file_name(const std::string& name, const std::string& anim);
std::string combined_file_name(const std::string& name);

Json metadata(const Session& s, const std::string& name);
std::string godot_tres(const Session& s, const std::string& name, const std::string& res_path);

std::vector<uint8_t> encode_png(const uint8_t* rgba, int w, int h);
// Color global de todos los PNG que se codifiquen desde ahora (paleta vívida). Apagado por defecto: las pruebas golden no cambian.
void set_png_vivid(bool on);
// PNG indexado (paleta + alfa) si la imagen usa 256 colores o menos; si no, RGBA como encode_png. Mismos píxeles visibles.
std::vector<uint8_t> encode_png_indexed(const uint8_t* rgba, int w, int h);       // lanza Error si falla
Image decode_png(const uint8_t* data, size_t len);                        // para pruebas y herramientas

// previsualización
Image contact_sheet(const Session& s, const FrameSet& fs, int scale);
// Texto con fuente 3x5 propia (A-Z, 0-9, _ . - / :), escala entera. Recorta fuera de la imagen.
void draw_text(Image& im, int x, int y, int scale, const std::string& text, const uint8_t rgba[4]);
// Compone sobre el fondo de la hoja y escala por vecino más cercano.
Image scaled_on_bg(const Image& im, int scale);
Image variants_sheet(const std::vector<Image>& cells, int scale, int cols);

}  // namespace pm
