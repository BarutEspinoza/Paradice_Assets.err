// © 2026 Byleem Codex.
#include "mathx.hpp"
#include <cstdio>
#include <cstring>

namespace pm {

M3 rot_x(double a) {
  double c = std::cos(a), s = std::sin(a);
  return M3{{{1, 0, 0}, {0, c, -s}, {0, s, c}}};
}
M3 rot_y(double a) {
  double c = std::cos(a), s = std::sin(a);
  return M3{{{c, 0, s}, {0, 1, 0}, {-s, 0, c}}};
}
M3 rot_z(double a) {
  double c = std::cos(a), s = std::sin(a);
  return M3{{{c, -s, 0}, {s, c, 0}, {0, 0, 1}}};
}

M3 euler_deg(const V3& d) {
  double rx = d[0] * kDegToRad, ry = d[1] * kDegToRad, rz = d[2] * kDegToRad;
  return mul(mul(rot_z(rz), rot_y(ry)), rot_x(rx));
}

M3 align_y(const V3& v0) {
  double n = norm(v0);
  if (n < 1e-12) return identity();
  V3 v = v3(v0[0] / n, v0[1] / n, v0[2] / n);
  V3 y = v3(0.0, 1.0, 0.0);
  double c = dot(y, v);
  if (c > 1 - 1e-9) return identity();
  if (c < -1 + 1e-9) return rot_x(kPi);
  V3 ax = v3(y[1] * v[2] - y[2] * v[1], y[2] * v[0] - y[0] * v[2], y[0] * v[1] - y[1] * v[0]);
  double s = norm(ax);
  ax = v3(ax[0] / s, ax[1] / s, ax[2] / s);
  M3 K{{{0, -ax[2], ax[1]}, {ax[2], 0, -ax[0]}, {-ax[1], ax[0], 0}}};
  M3 KK = mul(K, K);
  M3 I = identity();
  M3 R;
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 3; j++) R.m[i][j] = (I.m[i][j] + s * K.m[i][j]) + (1 - c) * KK.m[i][j];
  return R;
}

// math.hypot de CPython 3.12+: norma con corrección de doble longitud (resultado casi siempre
// correctamente redondeado). std::hypot de glibc difiere en ~0.4 % de los casos.
double py_hypot(double a, double b) {
  a = std::fabs(a);
  b = std::fabs(b);
  if (std::isinf(a) || std::isinf(b)) return kInf;
  if (std::isnan(a) || std::isnan(b)) return std::nan("");
  double mx = a > b ? a : b;
  if (mx == 0.0) return mx;
  int e;
  std::frexp(mx, &e);
  if (e < -1022) return std::sqrt(a * a + b * b);   // subnormales: no ocurre en el motor
  double scale = std::ldexp(1.0, -e);
  double csum = 1.0, frac1 = 0.0, frac2 = 0.0;
  const double v[2] = {a, b};
  for (int i = 0; i < 2; i++) {
    double x = v[i] * scale;
    double hi = x * x, lo = std::fma(x, x, -hi);
    double s = csum + hi;
    frac1 += (csum - s) + hi;
    csum = s;
    frac2 += lo;
  }
  double h = std::sqrt(csum - 1.0 + (frac1 + frac2));
  double ph = -h * h, pl = std::fma(-h, h, -ph);
  double s = csum + ph;
  frac1 += (csum - s) + ph;
  csum = s;
  frac2 += pl;
  double x = csum - 1.0 + (frac1 + frac2);
  h += x / (2.0 * h);
  return h / scale;
}

double py_pow2(double x) {
  // El exponente es volátil para impedir que el compilador sustituya pow(x,2) por x*x
  // (CPython llama a pow() de libm y el resultado difiere de x*x en ~0.1 % de los casos).
  volatile double e = 2.0;
  return std::pow(x, e);
}

// round(x, nd) de Python: redondeo correcto del valor binario exacto (mitad a par).
double py_round_digits(double x, int nd) {
  if (!std::isfinite(x)) return x;
  char buf[64];
  std::snprintf(buf, sizeof buf, "%.*f", nd, x);
  return std::strtod(buf, nullptr);
}

}  // namespace pm
