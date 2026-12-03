// © 2026 Byleem Codex.
// Mini marco de pruebas (sin dependencias).
#pragma once
#include <cstdio>
#include <fstream>
#include <sstream>
#include <string>
#include <vector>
#include "json.hpp"

namespace t {
inline int& failures() { static int n = 0; return n; }
inline int& checks() { static int n = 0; return n; }
}  // namespace t

#define CHECK(cond)                                                                    \
  do {                                                                                 \
    t::checks()++;                                                                     \
    if (!(cond)) {                                                                     \
      t::failures()++;                                                                 \
      std::fprintf(stderr, "FALLO %s:%d: %s\n", __FILE__, __LINE__, #cond);            \
    }                                                                                  \
  } while (0)
#define CHECK_MSG(cond, msg)                                                           \
  do {                                                                                 \
    t::checks()++;                                                                     \
    if (!(cond)) {                                                                     \
      t::failures()++;                                                                 \
      std::fprintf(stderr, "FALLO %s:%d: %s -> %s\n", __FILE__, __LINE__, #cond, std::string(msg).c_str()); \
    }                                                                                  \
  } while (0)
#define CHECK_OK(expr)                                                                 \
  do {                                                                                 \
    t::checks()++;                                                                     \
    int st_ = (int)(expr);                                                             \
    if (st_ != 0) {                                                                    \
      t::failures()++;                                                                 \
      std::fprintf(stderr, "FALLO %s:%d: %s devolvió %d (%s)\n", __FILE__, __LINE__, #expr, st_, pm_last_error()); \
    }                                                                                  \
  } while (0)

inline int finish(const char* name) {
  std::printf("%s: %d comprobaciones, %d fallos\n", name, t::checks(), t::failures());
  return t::failures() ? 1 : 0;
}

inline std::string read_file(const std::string& p) {
  std::ifstream f(p.c_str(), std::ios::binary);
  std::stringstream ss;
  ss << f.rdbuf();
  return ss.str();
}
inline pm::Json read_json(const std::string& p) {
  std::string s = read_file(p);
  pm::Json j;
  std::string err;
  if (!pm::Json::parse(s.data(), s.size(), j, err)) {
    std::fprintf(stderr, "no se pudo leer JSON %s: %s\n", p.c_str(), err.c_str());
    std::exit(3);
  }
  return j;
}
