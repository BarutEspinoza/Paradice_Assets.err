// © 2026 Byleem Codex.
#pragma once
#include <cstdint>
#include <functional>
#include <string>
#include <vector>

struct AudioOptions {
  std::string catalog, out;
  uint64_t seed = 0;
  int variants = 0;  // 0 = las de la receta
  int jobs = 0;      // 0 = todos los núcleos
};

int cmd_audio(const std::string& sub, const std::string& target, const AudioOptions& opt);
