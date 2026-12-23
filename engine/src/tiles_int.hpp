// © 2026 Byleem Codex.
// Interno del sistema de tiles: contexto de generadores y utilidades compartidas.
#pragma once
#include <cmath>
#include <functional>
#include "tiles.hpp"
#ifdef PIXMOTOR_THREADS
#include <atomic>
#include <thread>
#endif

namespace pm {

inline int pmod(int a, int n) { int r = a % n; return r < 0 ? r + n : r; }
inline double clamp01(double x) { return x < 0 ? 0 : (x > 1 ? 1 : x); }
inline double lerpd(double a, double b, double t) { return a + (b - a) * t; }
uint32_t tmix(uint32_t h);
uint32_t thash(uint32_t a, uint32_t b = 0, uint32_t c = 0, uint32_t d = 0);
inline double hrand(uint32_t h) { return (double)(h & 0xFFFFFF) / 16777216.0; }

// Contexto de un generador: valores del bloque "gen" evaluados como expresiones.
struct GenCtx {
  const Json* g = nullptr;
  Env* env = nullptr;
  ExprCache* cache = nullptr;
  PCG32* rng = nullptr;
  RampSet* rs = nullptr;
  Noise N;
  int px = 16;
  int ox = 0, oy = 0;
  double t = 0;           // fase del bucle de animación [0,1)
  int frame = 0, nframes = 1;
  std::string where;      // para los mensajes de error
  std::set<std::string> used;

  bool has(const char* k) const { return g->has(k); }
  double num(const char* k, double d);
  int inum(const char* k, int d) { return (int)std::lround(num(k, (double)d)); }
  bool flag(const char* k, bool d) { return num(k, d ? 1 : 0) != 0; }
  std::string str(const char* k, const std::string& d);
  int ramp(const char* k, const char* dflt);     // id en rs ("$param", nombre o lista de colores)
  double s() const { return px / 16.0; }
  double upx() const { return 1.0 / px; }        // un píxel en tiles
  int dw() const { return px * N.W; }
  int dh() const { return px * N.H; }
  // coordenada del dominio para calcular u, v: con px no potencia de 2 (24) se envuelve antes de dividir, así el
  // redondeo es idéntico a ambos lados de la costura
  int wx(int x) const { return (px & (px - 1)) ? pmod(x + ox, dw()) : x + ox; }
  int wy(int y) const { return (px & (px - 1)) ? pmod(y + oy, dh()) : y + oy; }
  double rnd(int x, int y, uint32_t salt = 0) const { return N.rnd((uint32_t)pmod(x, dw()), (uint32_t)pmod(y, dh()), 0, salt); }
};

using GenFn = void (*)(GenCtx&, Field&);
struct GenDef {
  const char* name;
  GenFn fn;
  bool overlay;       // no es continuo (rocas, escombros)
  bool animated;
};
const GenDef* find_gen(const std::string& name);
std::vector<std::string> gen_names();
const GenDef* find_gen2(const std::string& name);   // generadores de tile_gens2.cpp
std::vector<std::string> gen_names2();

inline void put(Field& f, size_t i, int rid, double tone, double gap = 0, double edge = 1, uint32_t pid = 0) {
  f.rid[i] = (uint8_t)rid; f.tone[i] = (float)tone; f.gap[i] = (float)gap; f.edge[i] = (float)edge; f.pid[i] = pid; f.alpha[i] = 255;
}
// estampa un píxel en coordenadas absolutas del dominio (con envoltura y desplazamiento)
void stamp(GenCtx& c, Field& f, int X, int Y, int rid, double tone);
// sombreado de bisel sobre piezas con juntas (gap > 0.5): luz arriba-izquierda
void bevel(Field& f, double hl, double sh, const RampSet* rs = nullptr, int axis = 0);

struct EnvHolder {
  Env env;
  ExprCache cache;
  PCG32 rng;
  EnvHolder(uint64_t seed, const std::string& id) : rng(seed, fnv1a64(id)) {}
};
void tile_build_env(const TileRecipe& R, const Json& values, uint64_t seed, int px, EnvHolder& H);
TileWeather weather_from(const Json& values);
inline uint32_t tile_noise_seed(const std::string& id, uint64_t seed) { return (uint32_t)(fnv1a64(id) ^ ((seed * 0x9E3779B97F4A7C15ULL) >> 32)); }

// Pipeline completo: campo de un frame (generador + desgaste)
Field make_field(const Json& gen, Env& env, ExprCache& cache, PCG32& rng, RampSet& rs, int px, int W, int H, uint32_t seed, double t,
                 int frame, int nframes, int ox, int oy, const TileWeather& wx, const Json& weather_ramps, const std::string& where, int wall_rows = 0,
                 bool tile_units = false);
Image resolve_field(const Field& f, const RampSet& rs, int ox, int oy, double dither);
void apply_weather(Field& f, RampSet& rs, const Noise& N, const TileWeather& w, int px, int ox, int oy, int moss_r, int dirt_r, int hole_r,
                   bool keep_alpha, int wall_rows = 0);

// Estilo pixel (tile_pixel.cpp): repinta el campo del generador y limpia píxeles sueltos (con envoltura).
void pixel_repaint(GenCtx& c, Field& f, const std::string& type);
void pixel_cleanup(Field& f, const RampSet& rs);

// Reparte f(i) para i en [0,n) entre 'jobs' hilos (0 = automático; sin hilos en WASM). f no debe tocar estado compartido.
template <class F>
void parallel_for(size_t n, int jobs, F f) {
#ifdef PIXMOTOR_THREADS
  if (jobs <= 0) jobs = (int)std::max(1u, std::min(8u, std::thread::hardware_concurrency()));
  jobs = (int)std::max<size_t>(1, std::min<size_t>((size_t)jobs, n));
  if (jobs > 1) {
    std::atomic<size_t> next(0);
    std::vector<std::thread> th;
    for (int t = 0; t < jobs; t++)
      th.emplace_back([&]() {
        for (;;) {
          const size_t i = next.fetch_add(1);
          if (i >= n) break;
          f(i);
        }
      });
    for (auto& t : th) t.join();
    return;
  }
#else
  (void)jobs;
#endif
  for (size_t i = 0; i < n; i++) f(i);
}

}  // namespace pm
