// © 2026 Byleem Codex.
// WAV, huellas, control de calidad y carga de recetas.
#include <algorithm>
#include <cmath>
#include <filesystem>
#include <fstream>
#include <sstream>

#include "audio.hpp"

namespace pm {
namespace audio {

std::vector<int16_t> quantize(const Sound& s) {
  std::vector<int16_t> o(s.pcm.size());
  for (size_t i = 0; i < o.size(); i++) {
    const double v = std::min(std::max((double)s.pcm[i], -1.0), 1.0);
    o[i] = (int16_t)std::floor(v * 32767.0 + 0.5);
  }
  return o;
}

std::vector<uint8_t> encode_wav(const Sound& s) {
  const std::vector<int16_t> q = quantize(s);
  const uint32_t data = (uint32_t)(q.size() * 2);
  std::vector<uint8_t> o;
  o.reserve(44 + data);
  auto tag = [&](const char* t) { o.insert(o.end(), t, t + 4); };
  auto le = [&](uint32_t v, int bytes) { for (int i = 0; i < bytes; i++) o.push_back((uint8_t)(v >> (8 * i))); };
  tag("RIFF"); le(36 + data, 4); tag("WAVE");
  tag("fmt "); le(16, 4); le(1, 2); le((uint32_t)s.channels, 2); le(kSampleRate, 4);
  le((uint32_t)(kSampleRate * s.channels * 2), 4); le((uint32_t)(s.channels * 2), 2); le(16, 2);
  tag("data"); le(data, 4);
  for (int16_t v : q) le((uint16_t)v, 2);
  return o;
}

uint64_t hash_pcm(const Sound& s) {
  uint64_t h = 1469598103934665603ULL;
  for (int16_t v : quantize(s)) {
    h = (h ^ (uint8_t)(v & 0xff)) * 1099511628211ULL;
    h = (h ^ (uint8_t)((uint16_t)v >> 8)) * 1099511628211ULL;
  }
  return h;
}

std::vector<std::string> check_sound(const Sound& s) {
  std::vector<std::string> out;
  if (s.frames() < 64) return {"demasiado corto"};
  const int ch = s.channels;
  double peak = 0;
  for (float v : s.pcm) {
    if (!std::isfinite(v)) return {"muestras no finitas"};
    peak = std::max(peak, (double)std::fabs(v));
  }
  if (peak < 0.01) out.push_back("casi en silencio");
  if (peak > 0.8913 + 1e-4) out.push_back("pico por encima de -1 dBFS");
  for (int c = 0; c < ch; c++) {
    double sum = 0, rms = 0, maxd = 0;
    for (size_t i = 0; i < s.frames(); i++) {
      const double v = s.pcm[i * (size_t)ch + (size_t)c];
      sum += v;
      rms += v * v;
      if (i) maxd = std::max(maxd, std::fabs(v - s.pcm[(i - 1) * (size_t)ch + (size_t)c]));
    }
    if (std::fabs(sum / (double)s.frames()) > 0.01) out.push_back("componente continua");
    if (std::sqrt(rms / (double)s.frames()) < 1e-4) out.push_back("canal sin señal");
    const double first = s.pcm[(size_t)c], last = s.pcm[(s.frames() - 1) * (size_t)ch + (size_t)c];
    if (s.loop) {
      if (std::fabs(first - last) > maxd + 1e-6) out.push_back("salto en la unión del bucle");
    } else if (std::fabs(first) > 0.02 || std::fabs(last) > 0.005) {
      out.push_back("chasquido al inicio o al final");
    }
  }
  return out;
}

std::vector<RecipeFile> load_recipes(const std::string& path) {
  namespace fs = std::filesystem;
  std::error_code ec;
  std::vector<fs::path> files;
  const fs::path root = fs::u8path(path);
  if (fs::is_directory(root, ec)) {
    for (const auto& e : fs::recursive_directory_iterator(root, ec))
      if (e.is_regular_file() && e.path().extension() == ".json") files.push_back(e.path());
  } else if (fs::is_regular_file(root, ec)) {
    files.push_back(root);
  } else {
    throw Error(E_IO, "no existe: " + path);
  }
  std::sort(files.begin(), files.end(), [](const fs::path& a, const fs::path& b) { return a.generic_u8string() < b.generic_u8string(); });
  std::vector<RecipeFile> out;
  for (const fs::path& p : files) {
    std::ifstream f(p, std::ios::binary);
    if (!f) throw Error(E_IO, "no se pudo leer " + p.u8string());
    std::stringstream ss;
    ss << f.rdbuf();
    const std::string txt = ss.str();
    RecipeFile r;
    r.path = p.u8string();
    if (fs::is_directory(root, ec)) r.subdir = p.parent_path().lexically_relative(root).generic_u8string();
    if (r.subdir == ".") r.subdir.clear();
    std::string err;
    if (!Json::parse(txt.data(), txt.size(), r.json, err)) throw Error(E_PARSE, r.path + ": " + err);
    out.push_back(std::move(r));
  }
  return out;
}

}  // namespace audio
}  // namespace pm
