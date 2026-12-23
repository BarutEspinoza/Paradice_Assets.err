// © 2026 Byleem Codex.
#include "dsp.hpp"

#include <algorithm>
#include <cmath>

#include "audio.hpp"

namespace pm {
namespace audio {
namespace dsp {

double sin2pi(double c) {
  c -= std::floor(c + 0.5);                    // [-0.5, 0.5)
  if (c > 0.25) c = 0.5 - c;
  else if (c < -0.25) c = -0.5 - c;            // [-0.25, 0.25]
  const double x = c * 2 * kPi, x2 = x * x;    // Taylor hasta x^15 (error < 1e-11)
  return x * (1 + x2 * (-1.0 / 6 + x2 * (1.0 / 120 + x2 * (-1.0 / 5040 + x2 * (1.0 / 362880 +
         x2 * (-1.0 / 39916800 + x2 * (1.0 / 6227020800.0 + x2 * (-1.0 / 1307674368000.0))))))));
}

double exp2_(double x) {
  if (x < -1000) return 0;
  if (x > 1000) x = 1000;
  const double i = std::floor(x + 0.5), f = (x - i) * 0.69314718055994530942;
  double term = 1, sum = 1;
  for (int k = 1; k <= 11; k++) { term *= f / k; sum += term; }
  return std::ldexp(sum, (int)i);
}

double log2_(double x) {
  if (x <= 0) return -1000;
  int e = 0;
  double m = std::frexp(x, &e);
  if (m < 0.70710678118654752440) { m *= 2; e--; }
  const double z = (m - 1) / (m + 1), z2 = z * z;
  double p = z, sum = z;
  for (int k = 3; k <= 17; k += 2) { p *= z2; sum += p / k; }
  return e + sum * 2 * 1.44269504088896340736;
}

double lin_to_db(double v) { return v <= 1e-12 ? -240.0 : log2_(v) * 6.0205999132796239; }

double tanh_(double x) {
  const double e = exp2_(2 * x * 1.44269504088896340736);
  return (e - 1) / (e + 1);
}

uint64_t Rng::next() {
  uint64_t z = (s += 0x9e3779b97f4a7c15ULL);
  z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
  z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
  return z ^ (z >> 31);
}
uint64_t hash_mix(uint64_t h, uint64_t v) { Rng r(h ^ (v * 0xff51afd7ed558ccdULL)); return r.next(); }
uint64_t hash_str(uint64_t h, const std::string& s) {
  uint64_t f = 1469598103934665603ULL;
  for (char c : s) f = (f ^ (uint8_t)c) * 1099511628211ULL;
  return hash_mix(h, f);
}

static double blep(double t, double dt) {
  if (t < dt) { t /= dt; return t + t - t * t - 1; }
  if (t > 1 - dt) { t = (t - 1) / dt; return t * t + t + t + 1; }
  return 0;
}
static double blamp(double t, double dt) {
  if (t < dt) { t = t / dt - 1; return -t * t * t / 3; }
  if (t > 1 - dt) { t = (t - 1) / dt + 1; return t * t * t / 3; }
  return 0;
}
static double frac(double x) { return x - std::floor(x); }

double osc(Wave w, double p, double dt, double pw) {
  dt = std::min(std::max(dt, 1e-9), 0.45);
  switch (w) {
    case Wave::Sine: return sin2pi(p);
    case Wave::Saw: return 2 * p - 1 - blep(p, dt);
    case Wave::Square: return (p < pw ? 1.0 : -1.0) + blep(p, dt) - blep(frac(p + 1 - pw), dt) - (2 * pw - 1);
    case Wave::Tri: {
      double v = 1 - 4 * std::fabs(p - 0.5);  // -1 en p=0, +1 en p=0.5
      return v + 4 * dt * (blamp(p, dt) - blamp(frac(p + 0.5), dt));
    }
  }
  return 0;
}

double NoiseGen::next() {
  const double w = rng.bi();
  if (color == Noise::White) return w;
  if (color == Noise::Brown) {
    b[0] = (b[0] + 0.02 * w) / 1.02;
    return b[0] * 3.5;
  }
  // rosa: filtro de Paul Kellet
  b[0] = 0.99886 * b[0] + w * 0.0555179;
  b[1] = 0.99332 * b[1] + w * 0.0750759;
  b[2] = 0.96900 * b[2] + w * 0.1538520;
  b[3] = 0.86650 * b[3] + w * 0.3104856;
  b[4] = 0.55000 * b[4] + w * 0.5329522;
  b[5] = -0.7616 * b[5] - w * 0.0168980;
  const double out = b[0] + b[1] + b[2] + b[3] + b[4] + b[5] + b[6] + w * 0.5362;
  b[6] = w * 0.115926;
  return out * 0.11;
}

void Svf::set(double hz, double q) {
  hz = std::min(std::max(hz, 10.0), 0.47 * kSampleRate);
  g = tan_(kPi * hz / kSampleRate);
  k = 1.0 / std::max(q, 0.1);
  a1 = 1 / (1 + g * (g + k));
  a2 = g * a1;
  a3 = g * a2;
}
double Svf::run(FilterType t, double v0) {
  const double v3 = v0 - ic2, v1 = a1 * ic1 + a2 * v3, v2 = ic2 + a2 * ic1 + a3 * v3;
  ic1 = 2 * v1 - ic1;
  ic2 = 2 * v2 - ic2;
  switch (t) {
    case FilterType::LP: return v2;
    case FilterType::BP: return k * v1;  // ganancia unidad en la resonancia
    case FilterType::HP: return v0 - k * v1 - v2;
    case FilterType::Notch: return v0 - k * v1;
  }
  return v0;
}

Buf karplus(double hz, double t60, double bright, size_t n, uint64_t seed) {
  Buf out(n, 0);
  const double period = kSampleRate / std::min(std::max(hz, 20.0), 5000.0);
  const double d = period - 0.5;  // el promediado añade media muestra
  const size_t len = (size_t)d + 2;
  Buf line(len, 0);
  Rng r(seed);
  double lp = 0;
  const double a = 0.15 + 0.85 * std::min(std::max(bright, 0.0), 1.0);
  for (size_t i = 0; i < len; i++) { lp += a * (r.bi() - lp); line[i] = lp; }
  const double loss = exp2_(-9.965784284662087 * period / (std::max(t60, 0.02) * kSampleRate));
  const size_t id = (size_t)d;
  const double fr = d - (double)id;
  size_t w = 0;
  double prev = 0;
  for (size_t i = 0; i < n; i++) {
    const double x0 = line[(w + len - id) % len], x1 = line[(w + len - id - 1) % len];
    const double s = x0 + (x1 - x0) * fr;
    out[i] = s;
    line[w] = loss * 0.5 * (s + prev);
    prev = s;
    w = (w + 1) % len;
  }
  return out;
}

bool material_modes(const std::string& m, std::vector<Mode>& o) {
  // {relación de parcial, amplitud, T60 en segundos}
  if (m == "madera") o = {{1, 1, .16}, {2.57, .55, .09}, {4.95, .3, .05}, {7.9, .18, .03}, {11.4, .1, .02}};
  else if (m == "madera_hueca") o = {{1, 1, .28}, {1.63, .7, .2}, {2.71, .45, .12}, {4.2, .3, .07}, {6.8, .15, .04}};
  else if (m == "piedra") o = {{1, 1, .07}, {1.47, .8, .055}, {2.23, .7, .045}, {3.11, .55, .035}, {4.37, .4, .025}, {5.93, .3, .018}};
  else if (m == "metal") o = {{1, 1, .9}, {1.506, .7, .75}, {2.76, .6, .55}, {4.07, .45, .4}, {5.40, .35, .3}, {8.93, .2, .16}};
  else if (m == "cristal") o = {{1, 1, .7}, {2.32, .5, .45}, {4.25, .3, .28}, {6.63, .2, .16}};
  else if (m == "campana") o = {{0.5, .5, 1.6}, {1, 1, 1.2}, {1.19, .5, .9}, {1.5, .35, .7}, {2, .5, .6}, {2.74, .25, .4}};
  else return false;
  return true;
}

Buf modal(const std::vector<Mode>& modes, double f0, double hit_s, double rough, size_t n, uint64_t seed) {
  Buf exc(n, 0), out(n, 0);
  Rng r(seed);
  const size_t hn = std::min(n, std::max<size_t>(2, (size_t)(hit_s * kSampleRate)));
  for (size_t i = 0; i < hn; i++) {
    const double win = 0.5 - 0.5 * sin2pi((double)i / (double)hn + 0.25);
    exc[i] = win * ((1 - rough) + rough * r.bi() * 2) / (double)hn * 2;
  }
  for (const Mode& m : modes) {
    const double f = f0 * m.ratio;
    if (f >= 0.45 * kSampleRate || f <= 0) continue;
    const double rad = exp2_(-9.965784284662087 / (std::max(m.t60, 0.002) * kSampleRate));
    const double c = f / kSampleRate;
    const double a1 = 2 * rad * sin2pi(c + 0.25), a2 = -rad * rad, gain = m.amp * sin2pi(c);
    double y1 = 0, y2 = 0;
    for (size_t i = 0; i < n; i++) {
      const double y = exc[i] * gain + a1 * y1 + a2 * y2;
      y2 = y1;
      y1 = y;
      out[i] += y;
    }
  }
  return out;
}

void delay_fx(Buf& x, double time_s, double fb, double mix) {
  const size_t d = std::max<size_t>(1, (size_t)(time_s * kSampleRate));
  fb = std::min(std::max(fb, 0.0), 0.95);
  Buf line(d, 0);
  for (size_t i = 0; i < x.size(); i++) {
    const double echo = line[i % d];
    line[i % d] = x[i] + echo * fb;
    x[i] += echo * mix;
  }
}

void reverb_fx(Buf& x, double room, double damp, double mix, double predelay_s, int side) {
  room = std::min(std::max(room, 0.0), 1.0);
  damp = std::min(std::max(damp, 0.0), 0.95);
  static const int base[4] = {1117, 1361, 1613, 1889};
  const double scale = 0.35 + 1.3 * room;
  Buf line[4];
  double lp[4] = {0, 0, 0, 0}, g[4];
  const double t60 = 0.15 + 2.6 * room * room;
  for (int k = 0; k < 4; k++) {
    const size_t len = (size_t)(base[k] * scale) + (size_t)(side * (17 + 6 * k));
    line[k].assign(len, 0);
    g[k] = exp2_(-9.965784284662087 * (double)len / (t60 * kSampleRate));
  }
  // dos pasa-todo de difusión a la entrada
  Buf ap1((size_t)(225 + side * 11), 0), ap2((size_t)(341 + side * 7), 0);
  const size_t pre = std::max<size_t>(1, (size_t)(predelay_s * kSampleRate));
  Buf pd(pre, 0);
  for (size_t i = 0; i < x.size(); i++) {
    double in = pd[i % pre];
    pd[i % pre] = x[i];
    for (Buf* ap : {&ap1, &ap2}) {
      const double z = (*ap)[i % ap->size()], v = in + 0.6 * z;
      (*ap)[i % ap->size()] = v;
      in = z - 0.6 * v;
    }
    double y[4];
    for (int k = 0; k < 4; k++) {
      y[k] = line[k][i % line[k].size()];
      lp[k] = y[k] + damp * (lp[k] - y[k]);
    }
    // matriz de Hadamard 4x4
    const double a = lp[0] + lp[1], b = lp[0] - lp[1], c = lp[2] + lp[3], d = lp[2] - lp[3];
    const double m[4] = {(a + c) * 0.5, (b + d) * 0.5, (a - c) * 0.5, (b - d) * 0.5};
    for (int k = 0; k < 4; k++) line[k][i % line[k].size()] = in * 0.5 + m[k] * g[k];
    x[i] += mix * (y[0] - y[1] + y[2] - y[3] + y[side % 4] * 0.5);
  }
}

void compressor(std::vector<Buf>& ch, double thr_db, double ratio, double att_s, double rel_s, double makeup_db) {
  if (ch.empty()) return;
  const double at = exp2_(-1.44269504088896340736 / (std::max(att_s, 1e-4) * kSampleRate));
  const double rt = exp2_(-1.44269504088896340736 / (std::max(rel_s, 1e-3) * kSampleRate));
  const double slope = 1 - 1 / std::max(ratio, 1.0);
  double env = 0;
  for (size_t i = 0; i < ch[0].size(); i++) {
    double p = 0;
    for (const Buf& c : ch) p = std::max(p, std::fabs(c[i]));
    env = p + (p > env ? at : rt) * (env - p);
    const double over = lin_to_db(env) - thr_db;
    const double gain = db_to_lin(makeup_db - (over > 0 ? over * slope : 0));
    for (Buf& c : ch) c[i] *= gain;
  }
}

}  // namespace dsp
}  // namespace audio
}  // namespace pm
