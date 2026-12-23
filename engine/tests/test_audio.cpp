// © 2026 Byleem Codex.
// Sonido: huellas deterministas, control de calidad, WAV, errores de receta y validación del catálogo.
// Para regenerar las huellas tras un cambio intencionado: PM_AUDIO_DUMP=1 ./tests/test_audio
#include <cinttypes>
#include <cmath>
#include <cstdlib>
#include <map>
#include <set>

#include "audio/audio.hpp"
#include "testutil.hpp"

using namespace pm;

static Json parse(const std::string& s) {
  Json j;
  std::string err;
  if (!Json::parse(s.data(), s.size(), j, err)) std::exit(3);
  return j;
}
static bool throws(const std::string& s) {
  try {
    audio::render(parse(s), 1, 0);
  } catch (const Error&) {
    return true;
  }
  return false;
}

int main() {
  const std::map<std::string, uint64_t> golden = {
      {"a_tonos/0", 0x6f5af7124d565160ULL},
      {"a_tonos/1", 0x658e2a9cc1183581ULL},
      {"b_fisico/0", 0x7a5e0b8400131666ULL},
      {"b_fisico/1", 0x256b1b5dd4e04989ULL},
      {"c_bucle/0", 0x35a5825c99876d43ULL},
  };
  const bool dump = std::getenv("PM_AUDIO_DUMP") != nullptr;
  size_t seen = 0;
  for (const auto& f : audio::load_recipes(std::string(PM_DATA_DIR) + "/../fixtures/audio")) {
    const audio::RecipeInfo info = audio::recipe_info(f.json);
    for (int v = 0; v < info.variants; v++) {
      const audio::Sound s = audio::render(f.json, 1234, v);
      const std::string key = info.id + "/" + std::to_string(v);
      if (dump) std::printf("      {\"%s\", 0x%016" PRIx64 "ULL},\n", key.c_str(), audio::hash_pcm(s));
      auto it = golden.find(key);
      CHECK_MSG(it != golden.end() && it->second == audio::hash_pcm(s), "huella distinta: " + key);
      seen++;
      for (const auto& p : audio::check_sound(s)) CHECK_MSG(false, key + ": " + p);
      CHECK(audio::hash_pcm(audio::render(f.json, 1234, v)) == audio::hash_pcm(s));
      CHECK(audio::hash_pcm(audio::render(f.json, 1235, v)) != audio::hash_pcm(s));
      const auto wav = audio::encode_wav(s);
      CHECK(wav.size() == 44 + s.pcm.size() * 2 && std::string(wav.begin(), wav.begin() + 4) == "RIFF");
      if (info.loop) CHECK(s.frames() == (size_t)(1.5 * audio::kSampleRate));
    }
  }
  CHECK(seen == golden.size());

  CHECK(throws(R"({"id":"x","categoria":"c","capas":[]})"));
  CHECK(throws(R"({"id":"x","categoria":"c","capas":[{"tipo":"nada"}]})"));
  CHECK(throws(R"({"id":"x","categoria":"c","capas":[{"tipo":"ruido","freq":100}]})"));
  CHECK(throws(R"({"id":"x","categoria":"c","capas":[{"tipo":"ruido","gananciadb":1}]})"));
  CHECK(throws(R"({"id":"x","categoria":"c","capas":[{"tipo":"ruido","fx":[{"tipo":"filtro","sala":1}]}]})"));
  CHECK(throws(R"({"id":"../x","categoria":"c","capas":[{"tipo":"ruido"}]})"));

  // Todas las recetas del catálogo pasan el control de calidad en todas sus variantes.
  std::set<std::string> ids;
  for (const auto& f : audio::load_recipes(std::string(PM_DATA_DIR) + "/../../../catalog/sonidos/recetas")) {
    try {
      const audio::RecipeInfo info = audio::recipe_info(f.json);
      CHECK_MSG(ids.insert(info.id).second, "id duplicado: " + info.id);
      for (int v = 0; v < info.variants; v++)
        for (const auto& p : audio::check_sound(audio::render(f.json, 0, v))) CHECK_MSG(false, info.id + ": " + p);
    } catch (const Error& e) {
      CHECK_MSG(false, f.path + ": " + e.what());
    }
  }
  CHECK(ids.size() >= 15);
  return finish("test_audio");
}
