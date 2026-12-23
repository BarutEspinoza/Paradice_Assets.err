// © 2026 Byleem Codex.
// Capa de detalles sueltos: calcomanías pequeñas generadas con semilla (ramitas, hojas, pétalos, piedrecitas, matas,
// tréboles, setas, flores, raíces, charcos, grietas, musgo, ondas de arena, conchas) y su reparto por reglas de bioma.
#include <algorithm>
#include <cmath>
#include <cstring>
#include "tiles_int.hpp"

namespace pm {

namespace {

constexpr double kPi2 = 6.283185307179586;

Rgb mulc(const Rgb& c, double r, double g, double b) {
  return Rgb{{std::min(255, (int)std::lround(c.v[0] * r)), std::min(255, (int)std::lround(c.v[1] * g)), std::min(255, (int)std::lround(c.v[2] * b))}};
}
Rgb dk(const Rgb& c) { return mulc(c, 0.62, 0.62, 0.76); }
Rgb lt(const Rgb& c) { return mulc(c, 1.28, 1.24, 1.08); }

struct Canvas {
  Image im;
  double s;           // píxeles por "píxel de arte" (16 px/tile)
  PCG32 rng;
  Canvas(int w16, int h16, int px, uint64_t seed, uint64_t stream) : s(px / 16.0), rng(seed, stream) {
    im.w = std::max(1, (int)std::ceil(w16 * s)); im.h = std::max(1, (int)std::ceil(h16 * s));
    im.rgba.assign((size_t)im.w * (size_t)im.h * 4, 0);
  }
  double r(double a, double b) { return a + (b - a) * rng.random(); }
  int ri(int n) { return std::min(n - 1, (int)(rng.random() * n)); }
  void set(int x, int y, const Rgb& c, int a = 255) {
    if (x < 0 || y < 0 || x >= im.w || y >= im.h) return;
    uint8_t* p = &im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4];
    p[0] = (uint8_t)c.v[0]; p[1] = (uint8_t)c.v[1]; p[2] = (uint8_t)c.v[2]; p[3] = (uint8_t)a;
  }
  int alpha(int x, int y) const { return x < 0 || y < 0 || x >= im.w || y >= im.h ? 0 : im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4 + 3]; }
  // punto de grosor w (en píxeles de arte)
  void dot(double x, double y, double w, const Rgb& c, int a = 255) {
    const int n = std::max(1, (int)std::lround(w * s));
    const int X = (int)std::floor(x * s - (n - 1) / 2.0), Y = (int)std::floor(y * s - (n - 1) / 2.0);
    for (int j = 0; j < n; j++) for (int i = 0; i < n; i++) set(X + i, Y + j, c, a);
  }
  void line(double x0, double y0, double x1, double y1, double w, const Rgb& c, int a = 255) {
    const int n = 1 + (int)(std::max(std::fabs(x1 - x0), std::fabs(y1 - y0)) * s * 1.5);
    for (int i = 0; i <= n; i++) { const double t = (double)i / n; dot(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, w, c, a); }
  }
  // elipse girada; fn(u, v) devuelve el color según la posición normalizada
  template <class F>
  void ellipse(double cx, double cy, double rx, double ry, double ang, F fn, int a = 255) {
    const double ca = std::cos(ang), sa = std::sin(ang);
    bool any = false;
    for (int y = 0; y < im.h; y++)
      for (int x = 0; x < im.w; x++) {
        const double dx = (x + 0.5) / s - cx, dy = (y + 0.5) / s - cy;
        const double u = (dx * ca + dy * sa) / rx, v = (-dx * sa + dy * ca) / ry;
        if (u * u + v * v <= 1.0) { set(x, y, fn(u, v), a); any = true; }
      }
    if (!any) dot(cx, cy, 1.0 / s, fn(0, 0), a);
  }
  // sombra suave abajo-derecha
  void shadow(int a = 80) {
    const int k = std::max(1, (int)std::lround(s - 0.01));
    const std::vector<uint8_t> src = im.rgba;
    auto op = [&](int x, int y) { return x >= 0 && y >= 0 && x < im.w && y < im.h && src[((size_t)y * (size_t)im.w + (size_t)x) * 4 + 3] == 255; };
    for (int y = 0; y < im.h; y++)
      for (int x = 0; x < im.w; x++)
        if (!alpha(x, y) && (op(x, y - k) || op(x - k, y - k))) set(x, y, Rgb{{20, 14, 32}}, a);
  }
};

std::vector<Rgb> def_colors(const std::string& k) {
  auto H = [](std::initializer_list<const char*> l) { std::vector<Rgb> v; for (const char* h : l) v.push_back(hex_color(h)); return v; };
  if (k == "twig") return H({"#7a5434", "#8c6a48", "#5e4028"});
  if (k == "leaf") return H({"#c0461f", "#dd7a24", "#e3aa30", "#8a5a2a", "#a8332a", "#8f9a34"});
  if (k == "petal") return H({"#f4f0ee", "#f2a6c0", "#f6d958", "#c9a0e8"});
  if (k == "pebble") return H({"#9a958e", "#7f7a78", "#b4a890", "#8b8f9c"});
  if (k == "tuft") return H({"#6aa646", "#80b84e", "#55923f"});
  if (k == "clover") return H({"#4f9a48", "#66ae50"});
  if (k == "mushroom") return H({"#c43c30", "#a86a3c", "#d8b080", "#d86a28"});
  if (k == "flower") return H({"#f4f0ee", "#f0d040", "#e86a8a", "#8aa0f0", "#e0503c"});
  if (k == "root") return H({"#6e4a30", "#5c3e2a"});
  if (k == "puddle") return H({"#41678e", "#4c7288"});
  if (k == "crack") return H({"#2a2428"});
  if (k == "moss") return H({"#567c34", "#6c8e38", "#466a32"});
  if (k == "ripple") return H({"#b8955c"});
  if (k == "shell") return H({"#f2e4cc", "#eab6a0", "#d8c0e0", "#f4d8a8"});
  if (k == "stump") return H({"#7a5232"});
  return H({"#808080"});
}

}  // namespace

std::vector<std::string> scatter_kinds() {
  return {"twig", "leaf", "petal", "pebble", "tuft", "clover", "mushroom", "flower", "root", "puddle", "crack", "moss", "ripple", "shell", "stump"};
}

Image scatter_sprite(const std::string& kind, int variant, int px, uint64_t seed, const std::vector<Rgb>& colors) {
  const std::vector<Rgb> pal = colors.empty() ? def_colors(kind) : colors;
  const uint64_t stream = fnv1a64("det:" + kind) + (uint64_t)variant * 1009u;
  const Rgb c = pal[(size_t)variant % pal.size()];
  auto flat = [](const Rgb& col) { return [col](double, double) { return col; }; };
  auto lit = [](const Rgb& col) { return [col](double u, double v) { return u + v < -0.55 ? lt(col) : (u + v > 0.6 ? dk(col) : col); }; };
  if (kind == "twig") {
    Canvas k(11, 9, px, seed, stream);
    const double a = k.r(-0.6, 0.6) + ((variant & 1) ? 1.3 : 0), L = k.r(3.0, 4.6);
    const double cx = 5.5, cy = 4.5, dx = std::cos(a) * L, dy = std::sin(a) * L * 0.8;
    const double mx = cx + k.r(-0.7, 0.7), my = cy + k.r(-0.7, 0.7);
    k.line(cx - dx, cy - dy, mx, my, 0.8, c);
    k.line(mx, my, cx + dx, cy + dy, 0.8, lt(c));
    k.line(mx, my, mx + k.r(-2.5, 2.5), my - k.r(1.0, 2.6), 0.7, dk(c));
    k.shadow();
    return k.im;
  }
  if (kind == "leaf") {
    Canvas k(8, 7, px, seed, stream);
    const double a = k.r(0, kPi2), rx = k.r(1.8, 2.7), ry = k.r(1.0, 1.5);
    k.ellipse(3.8, 3.2, rx, ry, a, [&](double u, double v) { return v < -0.25 ? lt(c) : (u < -0.4 ? dk(c) : c); });
    k.line(3.8 - std::cos(a) * (rx + 0.8), 3.2 - std::sin(a) * (rx + 0.8), 3.8 + std::cos(a) * rx * 0.4, 3.2 + std::sin(a) * rx * 0.4, 0.5, dk(c));
    k.shadow();
    return k.im;
  }
  if (kind == "petal") {
    Canvas k(10, 8, px, seed, stream);
    const int n = 3 + k.ri(3);
    for (int i = 0; i < n; i++) {
      const double x = k.r(1.5, 8.5), y = k.r(1.5, 6.0);
      k.ellipse(x, y, k.r(0.8, 1.2), 0.6, k.r(0, kPi2), flat(i & 1 ? c : lt(c)));
    }
    k.shadow(60);
    return k.im;
  }
  if (kind == "pebble") {
    Canvas k(9, 7, px, seed, stream);
    const int n = 1 + variant % 3;
    k.ellipse(k.r(3.0, 4.0), k.r(2.5, 3.5), k.r(1.3, 2.1), k.r(1.0, 1.5), k.r(-0.5, 0.5), lit(c));
    for (int i = 1; i < n; i++) k.ellipse(i == 1 ? k.r(6.0, 7.2) : k.r(1.5, 3.0), i == 1 ? k.r(3.5, 4.5) : k.r(4.8, 5.4), k.r(0.7, 1.1), k.r(0.6, 0.85), 0, lit(dk(lt(c))));
    k.shadow(95);
    return k.im;
  }
  if (kind == "tuft") {
    Canvas k(10, 8, px, seed, stream);
    const int n = 4 + k.ri(4);
    for (int i = 0; i < n; i++) {
      // briznas en abanico desde una base estrecha, las del centro más altas
      const double t = (double)i / std::max(1, n - 1) - 0.5, x = 5.0 + t * 2.2 + k.r(-0.4, 0.4);
      const double h = k.r(2.6, 4.8) - std::fabs(t) * 2.6, lean = t * 4.2 + k.r(-0.7, 0.7);
      k.line(x, 6.3, x + lean * 0.4, 6.3 - h * 0.65, 0.6, i & 1 ? dk(c) : dk(lt(c)));
      k.line(x + lean * 0.4, 6.3 - h * 0.65, x + lean, 6.3 - h, 0.55, c);
      k.dot(x + lean, 6.3 - h, 0.6, lt(c));
    }
    k.line(3.0, 6.5, 7.0, 6.5, 0.7, dk(c));
    k.shadow(60);
    return k.im;
  }
  if (kind == "clover") {
    Canvas k(11, 9, px, seed, stream);
    const int n = 2 + k.ri(3);
    for (int i = 0; i < n; i++) {
      const double x = k.r(2.0, 9.0), y = k.r(2.0, 7.0), a0 = k.r(0, kPi2);
      for (int l = 0; l < 3; l++) {
        const double a = a0 + l * kPi2 / 3;
        k.ellipse(x + std::cos(a) * 0.95, y + std::sin(a) * 0.95, 0.8, 0.8, 0, lit(i & 1 ? c : dk(lt(c))));
      }
      k.dot(x, y, 0.6, lt(c));
    }
    k.shadow(65);
    return k.im;
  }
  if (kind == "mushroom") {
    Canvas k(10, 9, px, seed, stream);
    const int n = 1 + variant % 3;
    for (int i = 0; i < n; i++) {
      const double x = i == 0 ? k.r(3.5, 4.5) : (i == 1 ? k.r(6.8, 7.8) : k.r(1.8, 2.4)), y = i == 0 ? 4.0 : k.r(5.2, 5.8), rr = i == 0 ? k.r(1.9, 2.7) : k.r(1.1, 1.6);
      k.line(x, y, x, y + rr * 0.9, rr > 1.8 ? 1.5 : 0.9, Rgb{{232, 220, 196}});
      k.ellipse(x, y - 0.1, rr, rr * 0.68, 0, lit(c));
      k.line(x - rr * 0.75, y + rr * 0.55, x + rr * 0.75, y + rr * 0.55, 0.5, dk(dk(c)));
      if (c.v[0] > 180 && c.v[1] < 90 && i == 0) { k.dot(x - 0.9, y - 0.5, 0.7, Rgb{{250, 242, 230}}); k.dot(x + 0.8, y + 0.1, 0.7, Rgb{{250, 242, 230}}); }
    }
    k.shadow(95);
    return k.im;
  }
  if (kind == "flower") {
    Canvas k(10, 10, px, seed, stream);
    const int n = 1 + k.ri(3);
    for (int i = 0; i < n; i++) {
      const double x = i == 0 ? k.r(3.0, 5.0) : (i == 1 ? k.r(6.5, 7.8) : k.r(2.0, 4.0)), y = i == 0 ? k.r(2.5, 3.5) : (i == 1 ? k.r(4.5, 5.5) : k.r(6.0, 6.8));
      k.line(x, y, x + k.r(-0.6, 0.6), y + 2.6, 0.6, Rgb{{62, 122, 52}});
      k.dot(x - 1.0, y + 2.0, 0.8, Rgb{{96, 158, 66}});
      const double a0 = (variant % 2) * 0.785;
      for (int l = 0; l < 4; l++) k.dot(x + std::cos(a0 + l * kPi2 / 4) * 1.0, y + std::sin(a0 + l * kPi2 / 4) * 1.0, 0.95, l == 1 ? dk(lt(c)) : c);
      k.dot(x, y, 0.85, c.v[1] > 180 && c.v[2] < 120 ? Rgb{{180, 100, 30}} : Rgb{{245, 200, 60}});
    }
    k.shadow(60);
    return k.im;
  }
  if (kind == "root") {
    Canvas k(16, 11, px, seed, stream);
    double x = 1.5, y = k.r(3.0, 8.0), a = k.r(-0.35, 0.35);
    for (int i = 0; i < 12; i++) {
      a += k.r(-0.45, 0.45);
      a *= 0.8;
      const double nx = x + std::cos(a) * 1.1, ny = y + std::sin(a) * 1.1;
      k.line(x, y, nx, ny, i < 4 ? 1.6 : (i < 8 ? 1.1 : 0.7), c);
      k.line(x, y - 0.5, nx, ny - 0.5, 0.5, lt(c));
      if (i == 4 || i == 7) k.line(nx, ny, nx + k.r(0.5, 2.5), ny + ((i == 4) ? 1 : -1) * k.r(1.5, 3.0), 0.7, dk(c));
      x = nx; y = ny;
    }
    k.shadow(90);
    return k.im;
  }
  if (kind == "puddle") {   // contorno irregular (varios lóbulos), orilla húmeda oscura y un par de reflejos
    Canvas k(20, 13, px, seed, stream);
    const double rx = k.r(4.5, 7.5), ry = k.r(2.2, 3.6), p1 = k.r(0, kPi2), p2 = k.r(0, kPi2);
    for (int y = 0; y < k.im.h; y++)
      for (int x = 0; x < k.im.w; x++) {
        const double dx = ((x + 0.5) / k.s - 10) / rx, dy = ((y + 0.5) / k.s - 6.5) / ry, a = std::atan2(dy, dx);
        const double d = std::sqrt(dx * dx + dy * dy) / (1.0 + 0.22 * std::sin(2 * a + p1) + 0.16 * std::sin(5 * a + p2));
        if (d >= 1.0) continue;
        if (d > 0.78) k.set(x, y, mulc(c, 0.55, 0.52, 0.55), 135);
        else k.set(x, y, dy < -0.25 ? dk(c) : (dy > 0.45 ? lt(c) : c), 175);
      }
    k.line(10 - rx * 0.4, 6.5 - ry * 0.05, 10 - rx * 0.05, 6.5 - ry * 0.3, 0.6, Rgb{{206, 232, 244}}, 205);
    k.dot(10 + rx * 0.3, 6.5 + ry * 0.2, 0.6, Rgb{{180, 214, 236}}, 205);
    return k.im;
  }
  if (kind == "crack") {
    Canvas k(14, 12, px, seed, stream);
    double x = 2.0, y = k.r(3.0, 9.0), a = k.r(-0.5, 0.5);
    for (int i = 0; i < 6 + variant % 3; i++) {
      a = a * 0.5 + k.r(-0.9, 0.9);
      const double nx = x + std::cos(a) * 1.6, ny = y + std::sin(a) * 1.6;
      k.line(x, y, nx, ny, 0.6, c, 190);
      if (k.r(0, 1) > 0.7) k.line(nx, ny, nx + k.r(-1.5, 2.0), ny + k.r(-2.5, 2.5), 0.5, c, 140);
      x = nx; y = ny;
    }
    return k.im;
  }
  if (kind == "moss") {
    Canvas k(13, 10, px, seed, stream);
    const int n = 9 + k.ri(9);
    for (int i = 0; i < n; i++) {
      const double a = k.r(0, kPi2), d = std::sqrt(k.r(0, 1));
      const double x = 6.5 + std::cos(a) * d * 4.6, y = 5.0 + std::sin(a) * d * 3.2;
      const Rgb col = y < 4.2 ? lt(c) : (y > 6.2 ? dk(lt(c)) : c);
      k.ellipse(x, y, k.r(0.6, 1.4), k.r(0.5, 1.0), 0, flat(col), 235);
    }
    return k.im;
  }
  if (kind == "ripple") {
    Canvas k(18, 9, px, seed, stream);
    const int n = 2 + variant % 2;
    const double ph = k.r(0, kPi2), fq = k.r(0.35, 0.6);
    for (int i = 0; i < n; i++) {
      const double y0 = 2.0 + i * 2.6, x0 = k.r(1.0, 4.0), x1 = k.r(12.0, 16.5);
      for (double x = x0; x < x1; x += 0.3) {
        const double y = y0 + std::sin(x * fq + ph) * 0.9;
        k.dot(x, y, 0.65, c, 130);
        k.dot(x, y + 0.8, 0.65, Rgb{{255, 244, 206}}, 130);
      }
    }
    return k.im;
  }
  if (kind == "shell") {
    Canvas k(8, 7, px, seed, stream);
    if (variant % 3 == 2) {   // caracola en espiral
      k.ellipse(3.8, 3.3, 2.2, 1.8, k.r(-0.6, 0.6), lit(c));
      for (double a = 0; a < 7.5; a += 0.25) k.dot(3.8 + std::cos(a) * a * 0.23, 3.3 + std::sin(a) * a * 0.19, 0.5, dk(lt(c)));
    } else {                  // vieira: abanico con costillas
      const double rr = k.r(2.0, 2.7);
      k.ellipse(3.8, 3.0, rr, rr * 0.85, 0, [&](double u, double v) {
        const double a = std::atan2(1.1 - v, u);
        return ((int)std::floor(a * 4.2) & 1) ? dk(lt(c)) : (v < -0.3 ? lt(c) : c);
      });
      k.line(2.8, 3.0 + rr * 0.85, 4.8, 3.0 + rr * 0.85, 0.8, dk(c));
    }
    k.shadow(75);
    return k.im;
  }
  if (kind == "stump") {
    Canvas k(28, 24, px, seed, stream);
    const Rgb bark = c, wood{{190, 146, 92}};
    for (int i = 0; i < 6; i++) {
      const double a = i * kPi2 / 6 + k.r(-0.3, 0.3);
      const double ex = 14 + std::cos(a) * k.r(9.0, 13.0), ey = 14 + std::sin(a) * k.r(6.0, 9.0);
      const double mx = (14 + ex) / 2 + k.r(-1.5, 1.5), my = (14 + ey) / 2 + k.r(-1.5, 1.5);
      k.line(14, 14, mx, my, 2.4, bark);
      k.line(mx, my, ex, ey, 1.1, dk(bark));
    }
    k.ellipse(14, 14, 6.6, 4.6, 0, lit(bark));
    k.ellipse(14, 11.5, 6.6, 3.4, 0, flat(bark));
    for (double x = 8.5; x < 20; x += 2.2) k.line(x, 12.5, x + k.r(-0.5, 0.5), 16.0, 0.7, dk(bark));
    k.ellipse(14, 10.6, 6.0, 3.9, 0, [&](double u, double v) {
      const double d = std::sqrt(u * u + v * v);
      return d > 0.86 ? dk(wood) : (((int)(d * 5.0) & 1) ? mulc(wood, 0.84, 0.82, 0.82) : wood);
    });
    k.line(14, 10.6, 18.0, 9.6, 0.6, dk(dk(wood)));
    k.shadow(100);
    return k.im;
  }
  throw Error(E_ASSET, "detalle desconocido: " + kind);
}

void scatter_details(Image& im, const TilePack& p, const std::vector<uint8_t>& owner, const std::vector<uint8_t>& blocked,
                     const std::vector<uint8_t>& interior, int mw, int mh, const std::vector<std::pair<int, int>>& rocks,
                     const std::vector<std::pair<int, int>>& stumps, uint64_t seed) {
  const Organic& O = p.organic;
  const int px = p.px, W = im.w, H = im.h;
  const size_t n = (size_t)W * (size_t)H;
  // distancia (de Manhattan) a un conjunto de píxeles semilla
  auto distance = [&](auto seedf) {
    std::vector<int> d(n, 1 << 28);
    for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) if (seedf(x, y)) d[(size_t)y * (size_t)W + (size_t)x] = 0;
    for (int pass = 0; pass < 2; pass++)
      for (int q = 0; q < H; q++)
        for (int r = 0; r < W; r++) {
          const int y = pass ? H - 1 - q : q, x = pass ? W - 1 - r : r, s = pass ? 1 : -1;
          int& v = d[(size_t)y * (size_t)W + (size_t)x];
          if (x + s >= 0 && x + s < W) v = std::min(v, d[(size_t)y * (size_t)W + (size_t)(x + s)] + 1);
          if (y + s >= 0 && y + s < H) v = std::min(v, d[(size_t)(y + s) * (size_t)W + (size_t)x] + 1);
        }
    return d;
  };
  auto own = [&](int x, int y) { return owner[(size_t)y * (size_t)W + (size_t)x]; };
  auto cellv = [&](const std::vector<uint8_t>& v, int x, int y) { return v[(size_t)(y / px) * (size_t)mw + (size_t)(x / px)] != 0; };
  int water = -1;
  for (size_t i = 0; i < O.layers.size(); i++) if (O.layers[i].role == "water") water = (int)i;
  const std::vector<int> dedge = distance([&](int x, int y) { return (x + 1 < W && own(x + 1, y) != own(x, y)) || (y + 1 < H && own(x, y + 1) != own(x, y)); });
  const std::vector<int> dwater = distance([&](int x, int y) { return water >= 0 && own(x, y) == water; });
  const std::vector<int> dwall = distance([&](int x, int y) { return cellv(blocked, x, y); });
  auto dpoint = [&](const std::vector<std::pair<int, int>>& pts, int x, int y) {
    double best = 1e9;
    for (const auto& q : pts) best = std::min(best, std::hypot((double)(x - q.first), (double)(y - q.second)));
    return best;
  };
  std::vector<uint8_t> used(n, 0);
  auto reserve = [&](int cx, int cy, int rx, int ry) {
    for (int y = std::max(0, cy - ry); y < std::min(H, cy + ry); y++)
      for (int x = std::max(0, cx - rx); x < std::min(W, cx + rx); x++) used[(size_t)y * (size_t)W + (size_t)x] = 1;
  };
  for (const auto& q : rocks) reserve(q.first, q.second, px / 2, px / 2);
  for (size_t i = 0; i < stumps.size(); i++) {
    const Image st = scatter_sprite("stump", (int)i, px, seed, {});
    blit_over(im, st, stumps[i].first - st.w / 2, stumps[i].second - st.h / 2);
    reserve(stumps[i].first, stumps[i].second, st.w / 4, st.h / 4);
  }
  Noise N;
  N.seed = (uint32_t)(seed * 7919u + 3u);
  for (size_t ri = 0; ri < O.scatter.size(); ri++) {
    const ScatterRule& r = O.scatter[ri];
    PCG32 rng(seed, fnv1a64("scatter:" + r.kind) + ri * 977u);
    std::map<int, Image> cache;
    std::vector<int> layers;
    for (size_t i = 0; i < O.layers.size(); i++)
      if (std::find(r.on.begin(), r.on.end(), O.layers[i].role) != r.on.end()) layers.push_back((int)i);
    const bool indoor = std::find(r.on.begin(), r.on.end(), std::string("floor_in")) != r.on.end();
    auto allowed = [&](int x, int y) {
      const int o = own(x, y);
      if (o == 254) return indoor && !cellv(blocked, x, y);
      return std::find(layers.begin(), layers.end(), o) != layers.end() && !cellv(blocked, x, y) && !cellv(interior, x, y);
    };
    const double reach = r.radius * px;
    for (int ty = 0; ty < mh; ty++)
      for (int tx = 0; tx < mw; tx++) {
        // manchas de densidad de unos 4 tiles
        const double v = N.value((tx + rng.random()) / mw, (ty + rng.random()) / mh, std::max(1, mw / 4), std::max(1, mh / 4), 11u + (uint32_t)ri);
        const double patch = clamp01((v - 0.38) * 3.0);
        const double dens = r.density * ((1 - r.cluster) + r.cluster * patch * 2.6);
        const int tries = (int)std::ceil(dens * std::max(1.0, r.boost)) + 1;
        for (int t = 0; t < tries; t++) {
          const int x = tx * px + (int)(rng.random() * px), y = ty * px + (int)(rng.random() * px);
          const double roll = rng.random();
          const int variant = (int)(rng.random() * r.variants);
          const size_t i = (size_t)y * (size_t)W + (size_t)x;
          bool close = false;
          if (r.near == "edge") close = dedge[i] <= reach;
          else if (r.near == "water") close = dwater[i] <= reach;
          else if (r.near == "wall") close = dwall[i] <= reach;
          else if (r.near == "stump") close = dpoint(stumps, x, y) <= reach;
          else if (r.near == "rock") close = dpoint(rocks, x, y) <= reach;
          if (r.only && !close) continue;
          if (roll >= dens * (close ? r.boost : 1.0) / tries) continue;
          auto it = cache.find(variant);
          if (it == cache.end()) it = cache.emplace(variant, scatter_sprite(r.kind, variant, px, seed + ri, r.colors)).first;
          const Image& d = it->second;
          const int x0 = x - d.w / 2, y0 = y - d.h / 2;
          if (x0 < 0 || y0 < 0 || x0 + d.w > W || y0 + d.h > H) continue;
          bool ok = true;
          for (int j = 0; j < d.h && ok; j++)
            for (int k = 0; k < d.w; k++) {
              if (d.rgba[((size_t)j * (size_t)d.w + (size_t)k) * 4 + 3] < 120) continue;   // las sombras pueden invadir; el resto no
              if (!allowed(x0 + k, y0 + j) || used[(size_t)(y0 + j) * (size_t)W + (size_t)(x0 + k)]) { ok = false; break; }
            }
          if (!ok) continue;
          blit_over(im, d, x0, y0);
          reserve(x, y, d.w / 2, d.h / 2);
        }
      }
  }
}

Image scatter_sheet(int px, uint64_t seed, int variants, int scale) {
  const std::vector<std::string> kinds = scatter_kinds();
  static const char* es[] = {"ramitas", "hojas", "petalos", "piedrecitas", "matas", "treboles", "setas", "flores", "raices", "charcos", "grietas", "musgo", "ondas arena", "conchas", "tocones"};
  int cw = 1;
  std::vector<std::vector<Image>> rows;
  std::vector<int> rh;
  for (const auto& k : kinds) {
    std::vector<Image> r;
    int h = 1;
    for (int v = 0; v < variants; v++) {
      r.push_back(scatter_sprite(k, v, px, seed, {}));
      cw = std::max(cw, r.back().w); h = std::max(h, r.back().h);
    }
    rows.push_back(r); rh.push_back(h);
  }
  cw += 3;
  const int lw = 56;
  int H = 4;
  for (int h : rh) H += h + 4;
  Image s;
  s.w = lw + cw * variants + 4; s.h = H;
  s.rgba.assign((size_t)s.w * (size_t)s.h * 4, 255);
  for (size_t i = 0; i < (size_t)s.w * (size_t)s.h; i++) { s.rgba[i * 4] = 122; s.rgba[i * 4 + 1] = 128; s.rgba[i * 4 + 2] = 92; }
  int y = 4;
  for (size_t i = 0; i < rows.size(); i++) {
    draw_text(s, 2, y + rh[i] / 2 - 2, text_fold(es[i]), 1, Rgb{{250, 250, 240}});
    for (size_t v = 0; v < rows[i].size(); v++) blit_over(s, rows[i][v], lw + (int)v * cw, y);
    y += rh[i] + 4;
  }
  return upscale(s, std::max(1, scale));
}

}  // namespace pm
