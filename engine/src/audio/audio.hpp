// © 2026 Byleem Codex.
// Generador procedural de sonido: receta JSON + semilla -> PCM determinista.
// Formato de receta documentado en catalog/README.md, sección "Sonido".
#pragma once
#include <cstdint>
#include <string>
#include <vector>

#include "../json.hpp"

namespace pm {
namespace audio {

constexpr int kSampleRate = 44100;

struct Sound {
  int channels = 1;
  bool loop = false;
  std::vector<float> pcm;  // intercalado, [-1, 1]
  size_t frames() const { return pcm.size() / (size_t)channels; }
  double seconds() const { return (double)frames() / kSampleRate; }
};

struct RecipeInfo {
  std::string id, category;
  int variants = 1;
  bool loop = false;
};

// Comprueba la cabecera de la receta. Lanza pm::Error si algo no es válido.
RecipeInfo recipe_info(const Json& recipe);
// Renderiza la variante `variant` (desde 0). Lanza pm::Error con la ruta del campo erróneo.
Sound render(const Json& recipe, uint64_t seed, int variant);

std::vector<int16_t> quantize(const Sound& s);
std::vector<uint8_t> encode_wav(const Sound& s);  // WAV PCM 16 bits 44,1 kHz
uint64_t hash_pcm(const Sound& s);                // FNV-1a de las muestras de 16 bits

// Control de calidad de un render; devuelve la lista de problemas (vacía = correcto).
std::vector<std::string> check_sound(const Sound& s);

// Recetas de un archivo .json o de un directorio (recursivo, orden estable).
struct RecipeFile {
  std::string path, subdir;
  Json json;
};
std::vector<RecipeFile> load_recipes(const std::string& path);

}  // namespace audio
}  // namespace pm
