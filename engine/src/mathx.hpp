// © 2026 Byleem Codex.
// Utilidades matemáticas: vectores/matrices 3x3 y emulación de la aritmética de numpy/Python.
//
// DETERMINISMO. El motor de referencia (Python+numpy) usa BLAS (OpenBLAS) para @ y dot, y ese BLAS
// acumula con FMA y con un orden de sumas concreto. Para reproducirlo bit a bit se ofrecen dos modos:
//   PM_NUMPY_FMA=1 : emula el orden de OpenBLAS (Haswell/SkylakeX) con std::fma (correctamente
//                    redondeado en todas las plataformas; lento si no hay FMA por hardware).
//   PM_NUMPY_FMA=0 : sumas planas (a0*b0 + a1*b1) + a2*b2, sin FMA (más rápido y portable).
// Se compila siempre con contracción FMA desactivada (-ffp-contract=off) para que el compilador no
// introduzca FMAs por su cuenta; nunca se usa -ffast-math.
#pragma once
#include <cmath>
#include <cstdint>
#include <cstdlib>
#include <limits>

#ifndef PM_NUMPY_FMA
#define PM_NUMPY_FMA 0
#endif

namespace pm {

constexpr double kPi = 3.141592653589793;
constexpr double kDegToRad = kPi / 180.0;   // igual que math.radians de CPython
constexpr double kRadToDeg = 180.0 / kPi;   // igual que math.degrees de CPython
constexpr double kInf = std::numeric_limits<double>::infinity();

struct V3 {
  double v[3];
  double& operator[](int i) { return v[i]; }
  double operator[](int i) const { return v[i]; }
};
struct M3 {
  double m[3][3];
};

inline V3 v3(double x, double y, double z) { return V3{{x, y, z}}; }
inline V3 operator+(const V3& a, const V3& b) { return v3(a[0] + b[0], a[1] + b[1], a[2] + b[2]); }
inline V3 operator-(const V3& a, const V3& b) { return v3(a[0] - b[0], a[1] - b[1], a[2] - b[2]); }
inline V3 operator*(const V3& a, double s) { return v3(a[0] * s, a[1] * s, a[2] * s); }

// Producto punto "BLAS ddot/dgemm" (a0*b0, luego a1*b1, luego a2*b2 con FMA encadenado).
inline double dotb(double a0, double a1, double a2, double b0, double b1, double b2) {
#if PM_NUMPY_FMA
  return std::fma(a2, b2, std::fma(a1, b1, a0 * b0));
#else
  return (a0 * b0 + a1 * b1) + a2 * b2;
#endif
}
// Producto punto "BLAS dgemv" (matriz @ vector): el núcleo de OpenBLAS ordena distinto.
inline double dotv(double a0, double a1, double a2, double x0, double x1, double x2) {
#if PM_NUMPY_FMA
  return std::fma(a2, x2, std::fma(a0, x0, a1 * x1));
#else
  return (a0 * x0 + a1 * x1) + a2 * x2;
#endif
}
inline double dot(const V3& a, const V3& b) { return dotb(a[0], a[1], a[2], b[0], b[1], b[2]); }
inline double norm(const V3& a) { return std::sqrt(dot(a, a)); }   // np.linalg.norm (1-D)

inline M3 identity() { return M3{{{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}}; }

// A @ B
inline M3 mul(const M3& A, const M3& B) {
  M3 C;
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 3; j++)
      C.m[i][j] = dotb(A.m[i][0], A.m[i][1], A.m[i][2], B.m[0][j], B.m[1][j], B.m[2][j]);
  return C;
}
// A @ x  (gemv)
inline V3 mulv(const M3& A, const V3& x) {
  return v3(dotv(A.m[0][0], A.m[0][1], A.m[0][2], x[0], x[1], x[2]),
            dotv(A.m[1][0], A.m[1][1], A.m[1][2], x[0], x[1], x[2]),
            dotv(A.m[2][0], A.m[2][1], A.m[2][2], x[0], x[1], x[2]));
}
// x @ A  (vector fila por matriz)
inline V3 vmul(const V3& x, const M3& A) {
  return v3(dotb(x[0], x[1], x[2], A.m[0][0], A.m[1][0], A.m[2][0]),
            dotb(x[0], x[1], x[2], A.m[0][1], A.m[1][1], A.m[2][1]),
            dotb(x[0], x[1], x[2], A.m[0][2], A.m[1][2], A.m[2][2]));
}
// x @ A.T
inline V3 vmulT(const V3& x, const M3& A) {
  return v3(dotb(x[0], x[1], x[2], A.m[0][0], A.m[0][1], A.m[0][2]),
            dotb(x[0], x[1], x[2], A.m[1][0], A.m[1][1], A.m[1][2]),
            dotb(x[0], x[1], x[2], A.m[2][0], A.m[2][1], A.m[2][2]));
}

M3 rot_x(double a);
M3 rot_y(double a);
M3 rot_z(double a);
M3 euler_deg(const V3& deg);   // Rz @ Ry @ Rx
M3 align_y(const V3& v);       // rotación mínima +Y -> v

inline double smoothstep(double x) {
  x = std::fmin(1.0, std::fmax(0.0, x));
  return x * x * (3 - 2 * x);
}

// ---- semántica de Python ----
double py_hypot(double a, double b);               // math.hypot (algoritmo de CPython 3.13)
double py_pow2(double x);                          // x ** 2 (llama a pow de libm, como CPython)
inline double py_mod1(double x) {                  // x % 1.0 con signo del divisor
  double m = std::fmod(x, 1.0);
  if (m != 0.0) {
    if (m < 0.0) m += 1.0;
  } else {
    m = std::copysign(0.0, 1.0);
  }
  return m;
}
inline long py_round_int(double x) { return (long)std::nearbyint(x); }   // round() a entero: mitad a par
double py_round_digits(double x, int nd);          // round(x, nd) correctamente redondeado
inline long py_imod(long a, long n) { long r = a % n; return (r != 0 && ((r < 0) != (n < 0))) ? r + n : r; }

}  // namespace pm
