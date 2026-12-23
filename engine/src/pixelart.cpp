// © 2026 Byleem Codex.
#include "pixelart.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include "primitives.hpp"

namespace pm {

// ---------------------------------------------------------------- color (OKLab / OKLCh)
namespace {
struct Lch { double L, C, h; };

double to_lin(int v) {
  const double c = v / 255.0;
  return c <= 0.04045 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4);
}
int to_srgb(double c) {
  c = std::fmin(1.0, std::fmax(0.0, c));
  const double s = c <= 0.0031308 ? 12.92 * c : 1.055 * std::pow(c, 1.0 / 2.4) - 0.055;
  return (int)std::lround(s * 255.0);
}
Lch to_lch(const Rgb& c) {
  const double r = to_lin(c.v[0]), g = to_lin(c.v[1]), b = to_lin(c.v[2]);
  const double l = std::cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const double m = std::cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const double s = std::cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  const double L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
  const double a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
  const double bb = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
  return {L, std::hypot(a, bb), std::atan2(bb, a) / kDegToRad};
}
Rgb from_lch(const Lch& x) {
  const double a = x.C * std::cos(x.h * kDegToRad), b = x.C * std::sin(x.h * kDegToRad);
  double l = x.L + 0.3963377774 * a + 0.2158037573 * b;
  double m = x.L - 0.1055613458 * a - 0.0638541728 * b;
  double s = x.L - 0.0894841775 * a - 1.2914855480 * b;
  l = l * l * l; m = m * m * m; s = s * s * s;
  return Rgb{{to_srgb(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
              to_srgb(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
              to_srgb(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)}};
}
// gira el tono h hacia 'target' como mucho 'deg' grados (por el camino corto)
double toward(double h, double target, double deg) {
  double d = std::fmod(target - h + 540.0, 360.0) - 180.0;
  return h + std::fmax(-deg, std::fmin(deg, d));
}
constexpr double kCool = 280.0;   // azul violáceo
constexpr double kWarm = 100.0;   // amarillo

double h01(int x, int y, int z, uint32_t s) {
  uint32_t h = s * 374761393u + (uint32_t)x * 668265263u + (uint32_t)y * 2246822519u + (uint32_t)z * 3266489917u;
  h = (h ^ (h >> 13)) * 1274126177u;
  h ^= h >> 16;
  return (double)h / 4294967295.0;
}
int ifloor(double v) { return (int)std::floor(v); }

bool starts(const std::string& s, const char* p) { return s.compare(0, std::strlen(p), p) == 0; }

Surface classify(const Material& m) {
  const std::string &r = m.ramp_name, &n = m.name;
  const bool leafy_name = n == "m_0" || n == "m_1" || n == "leaf" || n == "leaf2" || n == "pad0" || n == "pad1";
  if (n == "snowm") return Surface::Snow;
  if (starts(r, "leaf_") || r == "moss" || n == "__moss") return Surface::Foliage;
  if (r == "stone" || n == "stone" || n == "stone2" || n == "rock") return Surface::Rock;
  if (n == "bark" || n == "trunk" || r == "bark") return Surface::Bark;
  if (leafy_name && (r.empty() || starts(r, "cloth_") || starts(r, "pig_"))) return Surface::Foliage;
  if (starts(r, "wood")) return Surface::Wood;
  return Surface::Plain;
}
}  // namespace

void pixel_ramp(const std::vector<Rgb>& ramp, Rgb out[5], Rgb& line, bool skin) {
  const size_t n = ramp.size();
  if (n == 1) {   // ojos, tinta, blanco: color plano
    for (int i = 0; i < 5; i++) out[i] = ramp[0];
    line = ramp[0];
    return;
  }
  auto at = [&](double t) { return ramp[(size_t)std::lround(t * (double)(n - 1))]; };
  Lch deep = to_lch(at(0.0)), sh = to_lch(at(1.0 / 3)), base = to_lch(at(2.0 / 3)), lit = to_lch(at(1.0));
  // sombras: tono hacia frío, algo menos saturadas y nunca casi negras; luces: hacia cálido
  // tonos cálidos (piel, madera, tela ocre/roja) giran menos: un giro grande los vuelve magenta
  // la piel casi no gira de tono (girar hacia frío la enrojece) y sus sombras son claras y poco saturadas
  const double warm = skin ? 0.0 : (std::fabs(std::fmod(base.h - 45.0 + 540.0, 360.0) - 180.0) < 55 ? 0.35 : 1.0);
  if (skin) {
    for (Lch* c : {&deep, &sh, &base, &lit}) { c->h = toward(c->h, 62.0, 12); c->C *= 0.88; }
    deep.L += (base.L - deep.L) * 0.35;
    sh.L += (base.L - sh.L) * 0.35;
  }
  deep.h = toward(deep.h, kCool, 22 * warm); deep.C *= 0.90; deep.L = std::fmax(0.28, deep.L * 1.02);
  sh.h = toward(sh.h, kCool, 10 * warm); sh.C *= 0.96; sh.L = std::fmax(deep.L + 0.07, sh.L * 0.99);
  lit.h = toward(lit.h, kWarm, 7 * warm); lit.L = std::fmin(0.91, std::fmax(base.L + 0.07, lit.L));
  Lch hi = lit;
  hi.h = toward(hi.h, kWarm, 9 * warm); hi.L = std::fmin(0.95, lit.L + 0.075); hi.C *= 0.93;
  out[0] = from_lch(deep); out[1] = from_lch(sh); out[2] = from_lch(base); out[3] = from_lch(lit); out[4] = from_lch(hi);
  Lch ln = deep;
  ln.L = std::fmax(0.17, deep.L - 0.10); ln.h = toward(ln.h, kCool, 8 * warm); ln.C *= 0.85;
  line = from_lch(ln);
}

std::vector<Rgb> pixel_tile_ramp(const std::vector<Rgb>& ramp) {
  const size_t n = ramp.size();
  if (n < 2) return ramp;
  std::vector<Lch> x;
  for (const Rgb& c : ramp) x.push_back(to_lch(c));
  const Lch mid = x[n / 2];
  const double warm = std::fabs(std::fmod(mid.h - 45.0 + 540.0, 360.0) - 180.0) < 55 ? 0.4 : 1.0;
  std::vector<Rgb> out;
  for (size_t i = 0; i < n; i++) {
    Lch c = x[i];
    const double t = (double)i / (double)(n - 1) * 2.0 - 1.0;   // -1 sombra .. 1 luz
    if (mid.C > 0.045) c.h = t < 0 ? toward(c.h, kCool, -t * 22 * warm) : toward(c.h, kWarm, t * 12 * warm);
    else if (t < 0) { c.h = toward(c.h, kCool, -t * 30); c.C += 0.006 * -t; }   // grises: sombra apenas azulada
    else { c.h = toward(c.h, 75.0, t * 20); c.C += 0.003 * t; }              // y luz apenas crema
    c.L = std::fmax(0.17, std::fmin(0.97, mid.L + (c.L - mid.L) * 1.06));
    c.C *= t < 0 ? 0.95 : 0.97;
    out.push_back(from_lch(c));
  }
  return out;
}

// ---------------------------------------------------------------- estilo (precálculo por asset)
static double part_surface_area_px(const Part& p, double ppu) {
  switch (p.kind) {
    case Shape::Ellipsoid: {
      const double a = p.size[0] * ppu, b = p.size[1] * ppu, c = p.size[2] * ppu;
      const double q = 1.6;
      return 4.0 * 3.14159265358979 * std::pow((std::pow(a * b, q) + std::pow(a * c, q) + std::pow(b * c, q)) / 3.0, 1.0 / q);
    }
    case Shape::Frustum:
      return 3.14159265358979 * (p.r0 + p.r1) * ppu * std::hypot(2 * p.half, p.r0 - p.r1) * ppu * (p.sx + p.sz) / 2;
    case Shape::Capsule: return 6.2831853 * p.radius * ppu * (2 * p.half + 2 * p.radius) * ppu;
    default: return 0;
  }
}

std::shared_ptr<const PixelStyle> build_pixel_style(const Asset& asset, double ppu, bool stamps) {
  auto st = std::make_shared<PixelStyle>();
  for (const Material& m : asset.materials) {
    PixelMat pm_;
    pixel_ramp(m.ramp, pm_.c, pm_.line, starts(m.ramp_name, "skin"));
    pm_.surface = classify(m);
    if (pm_.surface == Surface::Bark && pm_.c[2].v[0] + pm_.c[2].v[1] + pm_.c[2].v[2] > 540) pm_.surface = Surface::Birch;
    pm_.keep = m.keep;
    st->mats.push_back(pm_);
  }
  st->parts = asset.parts;
  if (!asset.pixel_details.empty()) {
    st->details = asset.pixel_details;
    st->group = asset.part_group;
    for (size_t i = 0; i < asset.materials.size(); i++)
      if (asset.materials[i].name == "shoes") st->sole_mat = (int)i;
  }
  if (!stamps) return st;
  uint32_t seed = 977u;
  int snow_mat = -1;
  for (size_t i = 0; i < asset.materials.size(); i++)
    if (asset.materials[i].name == "snowm")
      for (const Part& p : asset.parts)
        if (p.mat == (int)i) { snow_mat = (int)i; break; }   // solo si el árbol está nevado
  std::vector<LeafAnchor> snow;   // manojos de nieve que se apoyan en ramas y copas
  auto add_snow = [&](LeafAnchor a) {
    a.stamp = Stamp::Snow;
    a.mat = snow_mat;
    a.has_cl = false;
    a.bias = 0;
    snow.push_back(a);
  };
  for (size_t k = 0; k < st->parts.size(); k++) {
    Part& p = st->parts[k];
    if (st->mats[(size_t)p.mat].surface != Surface::Foliage) continue;
    if (p.kind == Shape::Box || p.kind == Shape::Taper) continue;
    // grosor visible de la parte en píxeles
    double thin, thick;
    if (p.kind == Shape::Ellipsoid) {
      thin = std::min(p.size[0], std::min(p.size[1], p.size[2])) * ppu;
      thick = std::max(p.size[0], std::max(p.size[1], p.size[2])) * ppu;
    } else if (p.kind == Shape::Capsule) {
      thin = p.radius * ppu; thick = (p.half + p.radius) * ppu;
    } else {
      thin = std::max(p.r0, p.r1) * ppu; thick = std::max(thin, p.half * ppu);
    }
    Stamp kind;
    double spacing;
    double mid = thin;
    if (p.kind == Shape::Ellipsoid) mid = (p.size[0] + p.size[1] + p.size[2]) * ppu - thin - thick;
    if (p.kind == Shape::Frustum && p.r1 < 0.5 * p.r0 && thin >= 5) { kind = Stamp::Needle; spacing = 5.0; }
    else if (p.kind == Shape::Capsule && thick > 2.5 * thin && thin < 6) {
      if (std::fabs(p.R.m[1][1]) < 0.7) continue;   // solo colgantes (sauce); los raquis de palma se quedan limpios
      kind = Stamp::Strand; spacing = 3.0;
    }
    else if (p.kind == Shape::Ellipsoid && thick > 2.2 * mid) {
      const bool hanging = p.size[1] > 2.2 * std::max(p.size[0], p.size[2]) && thin >= 2.0;
      if (!hanging) continue;   // hojas alargadas (palma): se detallan por píxel
      kind = Stamp::Strand; spacing = 3.8;
    }
    else if (thin >= 9) { kind = Stamp::Leaf; spacing = 5.0; }
    else if (thin >= 3.2) { kind = Stamp::LeafSmall; spacing = 3.6; }
    else if (p.kind == Shape::Ellipsoid && mid >= 4.0) { kind = Stamp::LeafSmall; spacing = 3.4; }   // almohadillas planas (cedro)
    else continue;
    int count = (int)std::lround(part_surface_area_px(p, ppu) / (spacing * spacing));
    count = std::min(std::max(count, 6), 900);
    const double inset = 0.93;
    std::vector<V3> clumps;   // direcciones unitarias de los manojos grandes (~13 px)
    if (p.kind == Shape::Ellipsoid) {
      const int nc = (int)std::lround(part_surface_area_px(p, ppu) / (13.0 * 13.0));
      if (nc >= 4)
        for (int i = 0; i < nc; i++) {
          const double y = 1 - 2 * (i + 0.5) / nc, r = std::sqrt(std::fmax(0.0, 1 - y * y));
          const double ang = i * 2.399963229728653 + 6.28 * h01(i, (int)k, 7, seed);
          clumps.push_back(v3(r * std::cos(ang), y, r * std::sin(ang)));
        }
    }
    const int8_t part_bias = kind == Stamp::Strand && (k & 1) ? -1 : 0;
    for (int i = 0; i < count; i++) {
      LeafAnchor a;
      a.part = (int)k;
      a.stamp = kind;
      const double j0 = h01(i, (int)k, 0, seed), j1 = h01(i, (int)k, 1, seed), j2 = h01(i, (int)k, 2, seed);
      a.var = (uint8_t)(j2 * 250);
      a.bias = part_bias;
      const double ang = i * 2.399963229728653 + (j0 - 0.5) * 0.7;
      const double u = (i + 0.15 + 0.7 * j1) / count;
      if (p.kind == Shape::Ellipsoid) {
        const double y = 1 - 2 * u, r = std::sqrt(std::fmax(0.0, 1 - y * y));
        const V3 s = v3(r * std::cos(ang), y, r * std::sin(ang));
        const double in = inset + 0.10 * (j2 - 0.5);
        a.p = v3(s[0] * p.size[0] * in, s[1] * p.size[1] * in, s[2] * p.size[2] * in);
        a.n = v3(s[0] / p.size[0], s[1] / p.size[1], s[2] / p.size[2]);
        double bd = -2;
        for (const V3& c : clumps) {
          const double d = dot(c, s);
          if (d > bd) { bd = d; a.cl = v3(c[0] * p.size[0] * in, c[1] * p.size[1] * in, c[2] * p.size[2] * in); a.has_cl = true; }
        }
      } else if (p.kind == Shape::Capsule) {
        const double y = (1 - 2 * u) * (p.half + 0.5 * p.radius);
        a.n = v3(std::cos(ang), 0.15, std::sin(ang));
        a.p = v3(a.n[0] * p.radius * 0.8, y, a.n[2] * p.radius * 0.8);
      } else {
        const double t = 1 - std::sqrt(1 - u * 0.97);   // más anclas donde el cono es ancho (abajo)
        // ramas: el piso se reparte en lóbulos cuyas puntas sobresalen y caen
        const int lobes = std::max(5, std::min(9, (int)std::lround(p.r0 * ppu / 3.0)));
        const double f = std::cos(ang * lobes + 6.28 * h01((int)k, 3, 5, seed));
        const double out = t < 0.45 ? 0.82 + 0.30 * std::fmax(0.0, f) : 1.0;
        const double droop = t < 0.3 ? 0.22 * p.half * std::fmax(0.0, f) : 0.0;
        const double rad = (p.r0 + (p.r1 - p.r0) * t) * out;
        a.p = v3(std::cos(ang) * rad * p.sx * inset, -p.half + 2 * p.half * t - droop, std::sin(ang) * rad * p.sz * inset);
        a.n = v3(std::cos(ang) / p.sx, (p.r0 - p.r1) / (2 * p.half), std::sin(ang) / p.sz);
        int bias = t < 0.13 ? 1 : (t > 0.46 ? -2 : (t > 0.28 ? -1 : 0));   // borde del piso claro, bajo el piso siguiente oscuro
        if (t < 0.3) bias += f > 0.6 ? 1 : (f < -0.35 ? -2 : 0);          // punta iluminada, hueco entre ramas oscuro
        a.bias = (int8_t)bias;
        if (snow_mat >= 0 && t < 0.42) {   // grumos irregulares de nieve sobre cada rama
          const int sector = ifloor((std::fmod(ang, 6.283185307) / 6.283185307) * lobes * 2);
          if (h01(sector, (int)k, 11, seed) < 0.62 && h01(i, (int)k, 12, seed) < (t < 0.3 ? 0.75 : 0.4)) {
            LeafAnchor s = a;
            s.p[1] += 1.0 / ppu;
            add_snow(s);
          }
        }
      }
      const double nn = std::fmax(norm(a.n), 1e-12);
      a.n = v3(a.n[0] / nn, a.n[1] / nn, a.n[2] / nn);
      st->anchors.push_back(a);
      if (snow_mat >= 0 && kind != Stamp::Needle && kind != Stamp::Strand && a.n[1] > 0.25) {
        const double cell = 8.0 / ppu;
        const double h = h01(ifloor(a.p[0] / cell), ifloor(a.p[1] / cell) + 31 * (int)k, ifloor(a.p[2] / cell), seed + 5);
        if (h < std::fmin(0.5, (a.n[1] - 0.2) * 0.9) && h01(i, (int)k, 13, seed) < 0.8) add_snow(a);
      }
    }
    // núcleo encogido: la silueta la dibujan los racimos
    const double s = kind == Stamp::Strand ? 0.4 : (kind == Stamp::Needle ? 0.76 : 0.84);
    if (p.kind == Shape::Ellipsoid) for (int c = 0; c < 3; c++) p.size[c] *= s;
    else if (p.kind == Shape::Capsule) p.radius *= s;
    else { p.r0 *= s; p.r1 *= s; }
  }
  // ramas desnudas: nieve a lo largo del lomo
  if (snow_mat >= 0)
    for (size_t k = 0; k < st->parts.size(); k++) {
      const Part& p = st->parts[k];
      const Surface sf = st->mats[(size_t)p.mat].surface;
      if (p.kind != Shape::Capsule || (sf != Surface::Bark && sf != Surface::Birch) || p.radius * ppu > 3.0) continue;
      V3 up = v3(p.R.m[1][0], p.R.m[1][1], p.R.m[1][2]);
      if (std::fabs(up[1]) > 0.93) continue;   // rama casi vertical: no acumula
      up[1] = 0.0;                              // perpendicular al eje de la rama
      const double nn = std::fmax(norm(up), 1e-12);
      up = v3(up[0] / nn, up[1] / nn, up[2] / nn);
      const int cnt = std::max(2, (int)std::lround(2 * p.half * ppu / 3.0));
      for (int i = 0; i < cnt; i++) {
        if (h01(i / 2, (int)k, 15, seed) > 0.6) continue;
        LeafAnchor a;
        a.part = (int)k;
        a.var = (uint8_t)(h01(i, (int)k, 16, seed) * 250);
        const double y = -p.half + 2 * p.half * (i + 0.5) / cnt, r = p.radius + 0.6 / ppu;
        a.p = v3(up[0] * r, y + up[1] * r, up[2] * r);
        a.n = up;
        add_snow(a);
      }
    }
  if (!snow.empty()) {   // la nieve apoyada sustituye a los elipsoides blancos
    for (Part& p : st->parts)
      if (p.mat == snow_mat) { p.size = v3(1e-5, 1e-5, 1e-5); p.radius = p.r0 = p.r1 = 1e-5; p.half = 1e-5; p.bound = 1e-4; }
    st->anchors.insert(st->anchors.end(), snow.begin(), snow.end());
  }
  return st;
}

// ---------------------------------------------------------------- sellos (dibujados a mano)
// H = +2 niveles, l = +1, m = base, d = -1, x = -2, . = transparente
static const char* const kLeaf[3][6] = {
  {"..ll...", ".lHHlm.", "lHllmmm", "lmmmmmd", ".dmmdd.", "..dd..."},
  {"...ll..", ".llHHm.", "llHlmmm", ".mmmmmd", "..dmmdd", "...d..."},
  {".ll....", "lHHll..", "lHlmmm.", ".mmmmmd", ".dmmddd", "..ddd.."}};
static const char* const kLeafSmall[3][4] = {
  {".lH..", "lHmm.", "mmmdd", ".ddd."},
  {"..ll.", ".lHmd", "lmmdd", ".dd.."},
  {".ll..", "lHlm.", ".mmmd", "..dd."}};
static const char* const kNeedle[3][5] = {
  {"...l...", "..lHm..", ".lHmmd.", "lm.md.d", "d..d..d"},
  {"..ll...", ".lHHm..", "lHmmmd.", "m.md.dd", "..d...."},
  {"...l...", "..lHl..", ".llmmd.", ".m.md.d", "d...d.."}};
static const char* const kStrand[2][7] = {
  {"lH", "lm", ".l", "lm", "md", ".m", ".d"},
  {".l", "lH", "lm", "m.", "lm", "md", "d."}};

static const char* const kSnow[3][4] = {
  {"..HH...", ".HHHHl.", "llHHlmm", ".dmddm."},
  {".HHl.", "HHHll", "lmlmd", "..d.."},
  {"...HH.", ".lHHHl", "lHHlmm", "dm.md."}};

struct StampDef { const char* const* rows; int w, h; };
static StampDef stamp_def(Stamp s, int var) {
  switch (s) {
    case Stamp::Leaf: return {kLeaf[var % 3], 7, 6};
    case Stamp::LeafSmall: return {kLeafSmall[var % 3], 5, 4};
    case Stamp::Needle: return {kNeedle[var % 3], 7, 5};
    case Stamp::Snow: return var % 3 == 1 ? StampDef{kSnow[1], 5, 4} : StampDef{kSnow[var % 3], var % 3 ? 6 : 7, 4};
    default: return {kStrand[var % 2], 2, 7};
  }
}

// ---------------------------------------------------------------- sombreado
namespace {
struct Px { int16_t m = -1; int8_t l = 0; int16_t p = -1; double d = kInf; };
int level_of(double l) { return l < 0.06 ? 0 : (l < 0.30 ? 1 : (l < 0.66 ? 2 : (l < 0.93 ? 3 : 4))); }
int clamp_level(int l) { return l < 0 ? 0 : (l > 4 ? 4 : l); }
}  // namespace

void shade_pixel_art(const PixelStyle& st, const Camera& cam, const V3& light_w, Scratch& sc, uint8_t* rgba,
                     OutlineMode outline, const std::vector<signed char>* mshift) {
  const int w = cam.w, h = cam.h, S = cam.ss, W = w * S;
  const size_t n = (size_t)w * (size_t)h;
  const int nmat = (int)st.mats.size();
  std::vector<Px> px(n);
  std::vector<int> score((size_t)nmat);
  const double ppu = cam.ppu;
  const V3 dT = v3(cam.d[0] * 8.0, cam.d[1] * 8.0, cam.d[2] * 8.0);
  // 1) reducción: material mayoritario, luz media y detalle de superficie en el espacio local de la parte
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      std::fill(score.begin(), score.end(), 0);
      for (int sy = 0; sy < S; sy++)
        for (int sx = 0; sx < S; sx++) {
          const int m = sc.mat[(size_t)(y * S + sy) * W + (size_t)(x * S + sx)];
          if (m >= 0) score[(size_t)m]++;
        }
      int M = -1, best = 0;
      for (int m = 0; m < nmat; m++) {
        const int v = score[(size_t)m] * (st.mats[(size_t)m].keep ? 2 : 1);
        if (v > best) { best = v; M = m; }
      }
      if (M < 0 || best * 2 < S * S) continue;
      double sum = 0, dmin = kInf;
      int cnt = 0, part = -1, bx = 0, by = 0;
      for (int sy = 0; sy < S; sy++)
        for (int sx = 0; sx < S; sx++) {
          const size_t i = (size_t)(y * S + sy) * W + (size_t)(x * S + sx);
          if (sc.mat[i] != M) continue;
          sum += sc.lam[i]; cnt++;
          if (sc.depth[i] < dmin) { dmin = sc.depth[i]; part = sc.pid[i]; bx = sx; by = sy; }
        }
      Px& q = px[(size_t)y * w + x];
      q.m = (int16_t)M; q.d = dmin; q.p = (int16_t)part;
      double lam = sum / cnt;
      int add = 0;
      const Surface sf = st.mats[(size_t)M].surface;
      if (part >= 0 && sf != Surface::Plain) {
        const Part& pt = st.parts[(size_t)part];
        const Scratch::PartW& pw = sc.pw[(size_t)part];
        const double gx = ((x + (bx + 0.5) / S) - cam.ax) / ppu, gy = (cam.ay - (y + (by + 0.5) / S)) / ppu;
        V3 o;
        for (int c = 0; c < 3; c++) o[c] = gx * cam.right[c] + gy * cam.up[c] - dT[c] + dmin * cam.d[c] - pw.t[c];
        const V3 pl = pw.gen ? mulv(pw.Li, o) : vmul(o, pw.R);   // punto en píxeles locales
        const double X = pl[0] * ppu, Y = pl[1] * ppu, Z = pl[2] * ppu;
        const uint32_t sd = 4001u + (uint32_t)part;
        if (sf == Surface::Bark || sf == Surface::Birch) {
          const double r = std::max(pt.radius, std::max(pt.r0, pt.r1)) * ppu;
          const double u = std::atan2(pl[2], pl[0]) * std::max(r, 2.0) / 2.2;
          const int cu = ifloor(u);
          const int cv = ifloor((Y + 9.0 * h01(cu, 0, 0, sd)) / 6.0);
          const double k = h01(cu, cv, 1, sd);
          if (k < 0.34) add = -1;
          else if (k > 0.80) add = 1;
          if (h01(cu, ifloor(Y / 2.0), 2, sd) < 0.05) add = -2;   // nudos
          if (sf == Surface::Birch) {   // lentejuelas oscuras horizontales
            if (add < 0) add = 0;
            if (h01(ifloor(u / 2.4), ifloor(Y / 2.6 + 0.4 * h01(cu, 0, 3, sd)), 4, sd) < 0.2) add = -4;
          } else if (r > 5.5) {          // surcos verticales en troncos gruesos
            const double fu = u * 0.8 + 0.6 * h01(ifloor(Y / 7.0), 0, 5, sd);
            if (fu - std::floor(fu) < 0.2) add = -2;
          }
        } else if (sf == Surface::Wood) {
          // veta: líneas a lo largo del eje mayor, cada ~4 px en el eje transversal
          int major = 1;
          if (pt.kind == Shape::Box) major = pt.size[0] >= pt.size[1] && pt.size[0] >= pt.size[2] ? 0 : (pt.size[1] >= pt.size[2] ? 1 : 2);
          const double along = major == 0 ? X : (major == 1 ? Y : Z);
          const double cross = major == 0 ? Y + Z : (major == 1 ? X + Z : X + Y);
          const double row = cross / 4.0 + 0.35 * h01(ifloor(along / 7.0), 0, 0, sd);
          const int cr = ifloor(row);
          if (row - cr < 0.27 && h01(cr, ifloor(along / 5.0), 1, sd) < 0.55) add = -1;
        } else if (sf == Surface::Rock) {
          // facetas: celdas de Voronoi 3D con una normal inclinada por celda
          const double cell = std::max(5.5, std::min(11.0, pt.bound * ppu * 0.65));
          const double cx = X / cell, cy = Y / cell, cz = Z / cell;
          double f1 = 1e9, f2 = 1e9;
          int ix = 0, iy = 0, iz = 0;
          for (int a = -1; a <= 1; a++)
            for (int b = -1; b <= 1; b++)
              for (int c = -1; c <= 1; c++) {
                const int ex = ifloor(cx) + a, ey = ifloor(cy) + b, ez = ifloor(cz) + c;
                const double dx = ex + h01(ex, ey, ez, sd) - cx, dy = ey + h01(ex, ey, ez, sd + 1) - cy, dz = ez + h01(ex, ey, ez, sd + 2) - cz;
                const double d2 = std::sqrt(dx * dx + dy * dy + dz * dz);
                if (d2 < f1) { f2 = f1; f1 = d2; ix = ex; iy = ey; iz = ez; }
                else if (d2 < f2) f2 = d2;
              }
          const double tilt = h01(ix, iy, iz, sd + 5);
          lam += (tilt - 0.5) * 0.42;
          if ((f2 - f1) * cell < 0.9 && h01(ix, iy, iz, sd + 9) < 0.45) add = tilt < 0.55 ? -1 : 1;   // grieta / arista
          const double sp = h01(ifloor(X / 2.0), ifloor(Y), ifloor(Z / 2.0), sd + 11);
          if (sp < 0.02) add -= 1;
          else if (sp > 0.985) add += 1;
        } else if (sf == Surface::Foliage) {
          const double smax = std::max(pt.size[0], std::max(pt.size[1], pt.size[2]));
          const double smin = std::min(pt.size[0], std::min(pt.size[1], pt.size[2]));
          if (pt.kind == Shape::Ellipsoid && smax > 2.2 * (pt.size[0] + pt.size[1] + pt.size[2] - smax - smin)) {
            // hoja alargada (palma): nervio central claro y folíolos en espiga
            int major = pt.size[0] >= pt.size[1] && pt.size[0] >= pt.size[2] ? 0 : (pt.size[1] >= pt.size[2] ? 1 : 2);
            const double along = major == 0 ? X : (major == 1 ? Y : Z);
            const double cross = major == 0 ? (pt.size[1] > pt.size[2] ? Y : Z) : (major == 1 ? (pt.size[0] > pt.size[2] ? X : Z) : (pt.size[0] > pt.size[1] ? X : Y));
            if (std::fabs(cross) < 0.7) add = 1;
            else {
              const int leaflet = ifloor((along - std::fabs(cross) * 1.3) / 5.0);
              const double f = (along - std::fabs(cross) * 1.3) / 5.0 - leaflet;
              if (f < 0.22) add = -2;                              // hendidura entre folíolos
              else if (cross < 0) add = -1;                        // mitad en sombra
              else if (h01(leaflet, 0, 0, sd) < 0.3) add = 1;
            }
          } else {
            add = -1;   // núcleo interior de la copa: oscuro, entre racimos
          }
        }
      }
      if (!st.group.empty()) lam = 0.50 + (lam - 0.47) * 1.18;   // personajes: más contraste entre planos
      int lv = clamp_level(level_of(lam) + add);
      if (sf == Surface::Foliage) lv = std::min(lv, 3);
      q.l = (int8_t)lv;
    }
  // 2) racimos de hojas: proyectar anclas, ordenar de atrás hacia delante y sellar
  if (!st.anchors.empty()) {
    V3 center = v3(0, 0, 0);
    double nc = 0, ylo = 1e30, yhi = -1e30;
    for (size_t k = 0; k < st.parts.size(); k++) {
      if (st.mats[(size_t)st.parts[k].mat].surface != Surface::Foliage) continue;
      center = center + sc.pw[k].t;
      nc += 1;
      ylo = std::min(ylo, sc.pw[k].t[1] - st.parts[k].bound);
      yhi = std::max(yhi, sc.pw[k].t[1] + st.parts[k].bound);
    }
    if (nc > 0) center = v3(center[0] / nc, center[1] / nc, center[2] / nc);
    struct Proj { double depth; int sx, sy, level; const LeafAnchor* a; };
    std::vector<Proj> vis;
    vis.reserve(st.anchors.size());
    for (const LeafAnchor& a : st.anchors) {
      const Scratch::PartW& pw = sc.pw[(size_t)a.part];
      const V3 wp = mulv(pw.R, a.p) + pw.t;
      V3 nw = pw.gen ? vmul(a.n, pw.Li) : mulv(pw.R, a.n);
      double nn = std::fmax(norm(nw), 1e-12);
      nw = v3(nw[0] / nn, nw[1] / nn, nw[2] / nn);
      if (-dot(nw, cam.d) < -0.12) continue;
      double sx, sy;
      cam.project(wp, sx, sy);
      V3 g = wp - center;
      nn = std::fmax(norm(g), 1e-12);
      const double wn = a.stamp == Stamp::Needle ? 0.85 : 0.35;   // coníferas: cada piso se ilumina por sí mismo
      V3 nm = v3(wn * nw[0] + (1 - wn) * g[0] / nn, wn * nw[1] + (1 - wn) * g[1] / nn, wn * nw[2] + (1 - wn) * g[2] / nn);
      nn = std::fmax(norm(nm), 1e-12);
      double lam = dot(nm, light_w) / nn;
      if (a.has_cl) {   // cada manojo: arriba-izquierda iluminado, abajo-derecha en sombra
        const V3 dv = wp - (mulv(pw.R, a.cl) + pw.t);
        const double dn = norm(dv);
        const double rel = dn > 1e-9 ? dot(dv, light_w) / dn : 1.0;
        lam = 0.70 * lam + 0.38 * rel * std::fmin(1.0, dn * ppu / 4.0);
      }
      int lv = lam < -0.05 ? 0 : (lam < 0.42 ? 1 : (lam < 0.80 ? 2 : 3));
      if (a.stamp == Stamp::Snow) {   // blanco en la cara iluminada, gris azulado en la sombra
        const double depth = dot(v3(wp[0] + dT[0], wp[1] + dT[1], wp[2] + dT[2]), cam.d);
        vis.push_back({depth - 0.05, (int)std::floor(sx), (int)std::floor(sy), lam < 0.05 ? 1 : (lam < 0.55 ? 2 : 3), &a});
        continue;
      }
      if (yhi > ylo && (wp[1] - ylo) / (yhi - ylo) < 0.22) lv -= 1;
      if (a.stamp == Stamp::Needle) lv = std::min(lv, 2);   // coníferas: el brillo lo marca el borde de cada piso
      lv += a.bias;
      if (a.stamp != Stamp::Needle && (a.var % 13) == 0) lv -= 1;
      const double depth = dot(v3(wp[0] + dT[0], wp[1] + dT[1], wp[2] + dT[2]), cam.d);
      vis.push_back({depth, (int)std::floor(sx), (int)std::floor(sy), std::min(std::max(lv, 0), 3), &a});
    }
    std::stable_sort(vis.begin(), vis.end(), [](const Proj& a, const Proj& b) { return a.depth > b.depth; });
    const std::vector<Px> solid = px;   // profundidades del núcleo (oclusión)
    for (const Proj& v : vis) {
      const StampDef sd = stamp_def(v.a->stamp, v.a->var);
      const int mat = v.a->mat >= 0 ? v.a->mat : st.parts[(size_t)v.a->part].mat;
      const bool flip = (v.a->var & 8) != 0 && v.a->stamp == Stamp::Needle;
      for (int j = 0; j < sd.h; j++)
        for (int i = 0; i < sd.w; i++) {
          const char ch = sd.rows[j][flip ? sd.w - 1 - i : i];
          if (ch == '.') continue;
          const int x = v.sx - sd.w / 2 + i, y = v.sy - sd.h / 2 + j;
          if (x < 0 || y < 0 || x >= w || y >= h) continue;
          const Px& base = solid[(size_t)y * w + x];
          if (base.m >= 0) {
            const bool fol = st.mats[(size_t)base.m].surface == Surface::Foliage;
            if (base.d < v.depth - (fol ? 0.10 : 0.015)) continue;
          }
          const int off = ch == 'H' ? 2 : (ch == 'l' ? 1 : (ch == 'd' ? -1 : (ch == 'x' ? -2 : 0)));
          Px& q = px[(size_t)y * w + x];
          q.m = (int16_t)mat;
          q.l = (int8_t)clamp_level(v.level + off - (v.level == 0 && off > 1 ? 1 : 0));
          q.p = (int16_t)v.a->part;
          q.d = v.depth;
        }
    }
  }
  auto at = [&](const std::vector<Px>& a, int y, int x) -> const Px* {
    return (x < 0 || y < 0 || x >= w || y >= h) ? nullptr : &a[(size_t)y * w + x];
  };
  auto solid_surface = [&](int m) { return st.mats[(size_t)m].surface != Surface::Foliage && st.mats[(size_t)m].surface != Surface::Snow; };
  // 3) oclusión de contacto (algo más cercano arriba/izquierda) y luz de filo en aristas iluminadas
  {
    const std::vector<Px> src = px;
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        Px& q = px[(size_t)y * w + x];
        if (q.m < 0 || !solid_surface(q.m) || st.mats[(size_t)q.m].keep) continue;
        const Px *up = at(src, y - 1, x), *lf = at(src, y, x - 1), *up2 = at(src, y - 2, x);
        auto occ = [&](const Px* o) { return o && o->m >= 0 && o->p != q.p && q.d - o->d > 0.035; };
        if (occ(up) || occ(lf) || occ(up2)) q.l = (int8_t)clamp_level(q.l - 1);
        else if ((!up || up->m < 0) && q.l >= 1 && q.l < 4) q.l = (int8_t)(q.l + 1);
      }
  }
  // 4) limpieza: agujeros de 1 px y píxeles huérfanos (sin vecino 8 igual)
  for (int pass = 0; pass < 3; pass++) {
    const std::vector<Px> src = px;
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        Px& q = px[(size_t)y * w + x];
        static const int N8[8][2] = {{-1, 0}, {1, 0}, {0, -1}, {0, 1}, {-1, -1}, {-1, 1}, {1, -1}, {1, 1}};
        int opaque4 = 0;
        bool same = false;
        for (int k = 0; k < 8; k++) {
          const Px* o = at(src, y + N8[k][0], x + N8[k][1]);
          if (!o || o->m < 0) continue;
          if (k < 4) opaque4++;
          if (o->m == q.m && o->l == q.l) same = true;
        }
        const bool hole = q.m < 0 && opaque4 >= 3;
        const bool orphan = q.m >= 0 && !same && !st.mats[(size_t)q.m].keep && opaque4 > 0;
        if (!hole && !orphan) continue;
        // color más frecuente entre los 4 vecinos opacos
        const Px* bo = nullptr;
        int bc = 0;
        for (int k = 0; k < 4; k++) {
          const Px* o = at(src, y + N8[k][0], x + N8[k][1]);
          if (!o || o->m < 0) continue;
          int c = 0;
          for (int k2 = 0; k2 < 4; k2++) {
            const Px* o2 = at(src, y + N8[k2][0], x + N8[k2][1]);
            if (o2 && o2->m == o->m && o2->l == o->l) c++;
          }
          if (c > bc) { bc = c; bo = o; }
        }
        if (bo) q = *bo;
      }
  }
  // personajes: contorno interior entre cabeza, torso, brazos y piernas, sombra bajo la barbilla y suela
  if (!st.group.empty()) {
    const std::vector<Px> src = px;
    auto grp = [&](const Px& o) { return o.p >= 0 && (size_t)o.p < st.group.size() ? st.group[(size_t)o.p] : 0; };
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        Px& q = px[(size_t)y * w + x];
        if (q.m < 0 || st.mats[(size_t)q.m].keep) continue;
        const Px& s0 = src[(size_t)y * w + x];
        const int g = grp(s0);
        static const int N4[4][2] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
        bool edge = false;
        for (const auto& d : N4) {
          const Px* o = at(src, y + d[0], x + d[1]);
          if (!o || o->m < 0) continue;
          const int go = grp(*o);
          if (go == g) continue;
          const double front = s0.d - o->d;   // > 0: el vecino está delante
          const bool limb = go == 2 || go == 3, leg = (g == 4 && go == 5) || (g == 5 && go == 4);
          if (limb && g != 2 && g != 3 && front > -0.035) edge = true;          // el brazo recorta al torso
          else if (leg && (front > 0.004 || (front > -0.004 && g == 5))) edge = true;
          else if (g != 1 && go == 1 && d[0] == -1 && front > -0.06) edge = true;   // barbilla / pelo sobre el cuerpo
          else if (front > 0.05) edge = true;
        }
        if (edge) q.l = 0;
        if (q.m == st.sole_mat) {
          const Px* dn = at(src, y + 1, x);
          if (!dn || dn->m < 0) q.l = 0;
        }
      }
  }
  // 5) color + contorno selectivo coloreado
  std::memset(rgba, 0, n * 4);
  auto put = [&](size_t i, const Rgb& c) {
    for (int k = 0; k < 3; k++) rgba[i * 4 + (size_t)k] = (uint8_t)c.v[k];
    rgba[i * 4 + 3] = 255;
  };
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      const size_t i = (size_t)y * w + x;
      const Px& q = px[i];
      if (q.m < 0) continue;
      int l = q.l;
      if (mshift && (size_t)q.m < mshift->size()) l += (*mshift)[(size_t)q.m];
      put(i, st.mats[(size_t)q.m].c[clamp_level(l)]);
      // línea interior donde una parte sólida pasa por delante de otra
      if (outline != OutlineMode::None && solid_surface(q.m) && !st.mats[(size_t)q.m].keep) {
        static const int N4[4][2] = {{1, 0}, {0, 1}, {0, -1}, {-1, 0}};
        for (const auto& d : N4) {
          const Px* o = at(px, y + d[0], x + d[1]);
          if (o && o->m >= 0 && o->p != q.p && q.d - o->d > 0.09) { put(i, st.mats[(size_t)q.m].c[0]); break; }
        }
      }
    }
  if (outline != OutlineMode::None) for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      const size_t i = (size_t)y * w + x;
      if (px[i].m >= 0) continue;
      const Px *up = at(px, y - 1, x), *lf = at(px, y, x - 1), *rt = at(px, y, x + 1), *dn = at(px, y + 1, x);
      // vecino relleno arriba o a la izquierda -> este contorno está en el lado en sombra
      const Px* from = nullptr;
      bool shade = false;
      if (up && up->m >= 0) { from = up; shade = true; }
      else if (lf && lf->m >= 0) { from = lf; shade = true; }
      else if (rt && rt->m >= 0) from = rt;
      else if (dn && dn->m >= 0) from = dn;
      if (!from) continue;
      const PixelMat& pm_ = st.mats[(size_t)from->m];
      if (shade) put(i, pm_.line);
      else if (pm_.surface == Surface::Foliage) put(i, pm_.c[0]);
      else put(i, pm_.c[from->l >= 3 ? 1 : 0]);
    }
  // 6) píxeles sueltos que dejan los contornos y las líneas: toman el color más repetido de sus 4 vecinos
  auto same = [&](size_t a, size_t b) { return std::memcmp(rgba + a * 4, rgba + b * 4, 4) == 0; };
  for (int pass = 0; pass < 3; pass++)
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        const size_t i = (size_t)y * w + x;
        if (rgba[i * 4 + 3] != 255 || (px[i].m >= 0 && st.mats[(size_t)px[i].m].keep)) continue;
        bool alone = true;
        for (int dy = -1; dy <= 1; dy++)
          for (int dx = -1; dx <= 1; dx++)
            if ((dx || dy) && x + dx >= 0 && y + dy >= 0 && x + dx < w && y + dy < h && same(i, (size_t)(y + dy) * w + (x + dx))) alone = false;
        if (!alone) continue;
        std::vector<size_t> nb4;
        if (x > 0) nb4.push_back(i - 1);
        if (x + 1 < w) nb4.push_back(i + 1);
        if (y > 0) nb4.push_back(i - (size_t)w);
        if (y + 1 < h) nb4.push_back(i + (size_t)w);
        size_t best = i;
        int bc = 0;
        for (size_t j : nb4) {
          if (rgba[j * 4 + 3] != 255) continue;
          int c = 0;
          for (size_t k : nb4) c += same(j, k);
          if (c > bc) { bc = c; best = j; }
        }
        if (best != i) std::memcpy(rgba + i * 4, rgba + best * 4, 4);
      }
  // 7) detalles de personaje (ojos, costuras, pliegues, hebillas, mechones): anclados al hueso, no parpadean
  if (!st.details.empty()) {
    const V3 dT0 = v3(cam.d[0] * 8.0, cam.d[1] * 8.0, cam.d[2] * 8.0);
    for (int pass = 0; pass < 2; pass++)   // los rasgos de la cara van al final: nada se pinta encima
    for (const PixelDetail& t : st.details) {
      if (t.face != (pass == 1)) continue;
      const BoneXf& b = sc.fk[(size_t)t.bone];
      if (norm(t.n) > 0 && dot(mulv(b.R, t.n), cam.d) / norm(t.n) > -0.22) continue;
      const V3 wp = mulv(b.R, t.p) + b.t;
      double sx, sy;
      cam.project(wp, sx, sy);
      const double depth = dot(v3(wp[0] + dT0[0], wp[1] + dT0[1], wp[2] + dT0[2]), cam.d);
      const int bx = ifloor(sx + 0.02), by = ifloor(sy + 0.02);
      for (const auto& o : t.px) {
        const int x = bx + o[0], y = by + o[1];
        if (x < 0 || y < 0 || x >= w || y >= h) continue;
        const Px& q = px[(size_t)y * w + x];
        if (q.m < 0 || q.p < 0 || (size_t)q.p >= st.group.size()) continue;
        if (st.group[(size_t)q.p] != t.group && !(t.face && !t.on)) continue;   // los ojos nunca se tapan
        if (t.on && (q.m >= 32 || !(t.on & (1u << q.m)))) continue;
        if (!t.face && q.d < depth - 0.045) continue;
        const int m = t.paint >= 0 ? t.paint : q.m;
        const Rgb& c = st.mats[(size_t)m].c[clamp_level(t.paint >= 0 ? o[2] : q.l + o[2])];
        for (int k = 0; k < 3; k++) rgba[((size_t)y * w + x) * 4 + (size_t)k] = (uint8_t)c.v[k];
      }
    }
  }
}

int count_orphan_pixels(const uint8_t* rgba, int w, int h, int* opaque) {
  int orphans = 0, total = 0;
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      const uint8_t* p = rgba + ((size_t)y * w + x) * 4;
      if (p[3] != 255) continue;
      total++;
      bool same = false;
      for (int dy = -1; dy <= 1 && !same; dy++)
        for (int dx = -1; dx <= 1 && !same; dx++) {
          if ((!dx && !dy) || x + dx < 0 || y + dy < 0 || x + dx >= w || y + dy >= h) continue;
          same = std::memcmp(p, rgba + ((size_t)(y + dy) * w + (x + dx)) * 4, 4) == 0;
        }
      if (!same) orphans++;
    }
  if (opaque) *opaque = total;
  return orphans;
}

}  // namespace pm
