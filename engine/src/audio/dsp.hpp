// © 2026 Byleem Codex.
// Primitivas DSP. Sin libm trascendental (solo sqrt/floor/ldexp/frexp, exactas): mismo resultado en toda plataforma.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace pm {
namespace audio {
namespace dsp {

constexpr double kPi = 3.14159265358979323846;

double sin2pi(double cycles);  // sin(2*pi*cycles)
double exp2_(double x);
double log2_(double x);
inline double pow_(double b, double e) { return b <= 0 ? 0.0 : exp2_(e * log2_(b)); }
inline double db_to_lin(double db) { return exp2_(db * 0.16609640474436813); }
double lin_to_db(double v);
double tanh_(double x);
inline double tan_(double rad) { const double c = rad / (2 * kPi); return sin2pi(c) / sin2pi(c + 0.25); }

struct Rng {  // splitmix64
  uint64_t s;
  explicit Rng(uint64_t seed) : s(seed) {}
  uint64_t next();
  double uni() { return (double)(next() >> 11) * (1.0 / 9007199254740992.0); }
  double range(double a, double b) { return a + (b - a) * uni(); }
  double bi() { return 2.0 * uni() - 1.0; }
};
uint64_t hash_str(uint64_t h, const std::string& s);
uint64_t hash_mix(uint64_t h, uint64_t v);

enum class Wave { Sine, Tri, Saw, Square };
// Oscilador band-limited (PolyBLEP / PolyBLAMP). `phase` en ciclos [0,1), `dt` = freq/sr.
double osc(Wave w, double phase, double dt, double pw);

enum class Noise { White, Pink, Brown };
struct NoiseGen {
  Noise color;
  Rng rng;
  double b[7] = {0, 0, 0, 0, 0, 0, 0};
  NoiseGen(Noise c, uint64_t seed) : color(c), rng(seed) {}
  double next();
};

enum class FilterType { LP, HP, BP, Notch };
struct Svf {  // filtro de estado variable (TPT), estable con barridos
  double ic1 = 0, ic2 = 0;
  double g = 0, k = 1, a1 = 0, a2 = 0, a3 = 0;
  void set(double hz, double q);
  double run(FilterType t, double v0);
};

using Buf = std::vector<double>;
// Cuerda pulsada (Karplus-Strong). t60 en segundos, brillo 0..1.
Buf karplus(double hz, double t60, double bright, size_t n, uint64_t seed);

struct Mode { double ratio, amp, t60; };
// Banco de resonadores (síntesis modal) excitado por un golpe de `hit_s` segundos con fracción de ruido `rough`.
Buf modal(const std::vector<Mode>& modes, double f0, double hit_s, double rough, size_t n, uint64_t seed);
bool material_modes(const std::string& name, std::vector<Mode>& out);

void delay_fx(Buf& x, double time_s, double feedback, double mix);
// Reverberación FDN de 4 líneas. `side` cambia la descorrelación (canal izquierdo/derecho).
void reverb_fx(Buf& x, double room, double damp, double mix, double predelay_s, int side);
// Compresor con detector enlazado sobre los canales dados.
void compressor(std::vector<Buf>& ch, double thr_db, double ratio, double att_s, double rel_s, double makeup_db);

}  // namespace dsp
}  // namespace audio
}  // namespace pm
