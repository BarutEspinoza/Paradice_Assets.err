// © 2026 Byleem Codex.
#include "renderer.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include "pixelart.hpp"

namespace pm {

static const double kT0 = 8.0;

// ---------------------------------------------------------------- cámara
Camera::Camera(double azimuth_deg, double pitch_deg, double ppu_, int size_, double ax_, double ay_, int ss_, double roll_deg,
               int fw, int fh) {
  az = azimuth_deg * kDegToRad;
  pitch = pitch_deg;
  double e = pitch_deg * kDegToRad;
  double a = az;
  c = v3(std::cos(e) * std::sin(a), std::sin(e), std::cos(e) * std::cos(a));
  up = v3(-std::sin(e) * std::sin(a), std::cos(e), -std::sin(e) * std::cos(a));
  d = v3(-c[0], -c[1], -c[2]);
  right = v3(up[1] * c[2] - up[2] * c[1], up[2] * c[0] - up[0] * c[2], up[0] * c[1] - up[1] * c[0]);
  if (roll_deg != 0.0) {   // giro alrededor del eje de visión (iconos en diagonal)
    double rr = roll_deg * kDegToRad;
    double cr = std::cos(rr), sr = std::sin(rr);
    V3 r2 = v3(cr * right[0] + sr * up[0], cr * right[1] + sr * up[1], cr * right[2] + sr * up[2]);
    V3 u2 = v3(-sr * right[0] + cr * up[0], -sr * right[1] + cr * up[1], -sr * right[2] + cr * up[2]);
    right = r2;
    up = u2;
  }
  ppu = ppu_;
  size = size_;
  w = fw ? fw : size_;
  h = fh ? fh : size_;
  ax = ax_;
  ay = ay_;
  ss = ss_;
}

void Camera::project(const V3& p, double& px, double& py) const {
  px = ax + dot(p, right) * ppu;
  py = ay - dot(p, up) * ppu;
}

V3 Camera::light_world(const double lc0[3]) const {
  V3 lc = v3(lc0[0], lc0[1], lc0[2]);
  double n = norm(lc);
  lc = v3(lc[0] / n, lc[1] / n, lc[2] / n);
  V3 o;
  for (int k = 0; k < 3; k++) o[k] = (right[k] * lc[0] + up[k] * lc[1]) + c[k] * lc[2];
  return o;
}

// Semiextensión conservadora de una parte (orientada con Rw) a lo largo de la dirección unitaria d.
double part_extent(const Part& p, const M3& Rw, const V3& d) {
  const double q0 = (Rw.m[0][0] * d[0] + Rw.m[1][0] * d[1]) + Rw.m[2][0] * d[2];
  const double q1 = (Rw.m[0][1] * d[0] + Rw.m[1][1] * d[1]) + Rw.m[2][1] * d[2];
  const double q2 = (Rw.m[0][2] * d[0] + Rw.m[1][2] * d[1]) + Rw.m[2][2] * d[2];
  switch (p.kind) {
    case Shape::Ellipsoid: {
      const double a0 = q0 * p.size[0], a1 = q1 * p.size[1], a2 = q2 * p.size[2];
      return std::sqrt((a0 * a0 + a1 * a1) + a2 * a2);
    }
    case Shape::Box:
      return (std::fabs(q0) * p.size[0] + std::fabs(q1) * p.size[1]) + std::fabs(q2) * p.size[2];
    case Shape::Capsule:
      return std::fabs(q1) * p.half + p.radius;
    case Shape::Taper:
      return std::fabs(q1) * p.half + std::max(p.r0, p.r1);
    case Shape::Frustum: {
      const double a0 = p.sx * q0, a2 = p.sz * q2;
      return std::fabs(q1) * p.half + std::max(p.r0, p.r1) * std::sqrt(a0 * a0 + a2 * a2);
    }
  }
  return 0.0;
}

Bounds3 asset_bounds(const Asset& a, const Pose* pose) {
  Bounds3 b;
  std::vector<BoneXf> fk = a.skeleton->fk(pose);
  for (const Part& p : a.parts) {
    const BoneXf& bx = fk[(size_t)p.bone];
    M3 Rw = mul(bx.R, p.R);
    V3 c = mulv(bx.R, p.t) + bx.t;
    for (int ax = 0; ax < 3; ax++) {
      V3 d = v3(ax == 0, ax == 1, ax == 2);
      const double e = part_extent(p, Rw, d);
      b.lo[ax] = std::min(b.lo[ax], c[ax] - e);
      b.hi[ax] = std::max(b.hi[ax], c[ax] + e);
    }
  }
  return b;
}

RenderConfig resolve_config(const Asset& asset, const RenderConfig& cfg) {
  RenderConfig c = cfg;
  if (c.real_scale) {   // escala real: ppu fijo (px por unidad de modelo); el ancla la fija quien calcula el frame
    if (!c.has_ppu) { c.ppu = c.px_per_m * asset.real_scale; c.has_ppu = true; }
    if (!c.has_roll) { c.roll = 0.0; c.has_roll = true; }
    if (!c.has_anchor) {
      c.anchor[0] = (c.width ? c.width : c.size) / 2.0;
      c.anchor[1] = (c.height ? c.height : c.size) * 0.84;
      c.has_anchor = true;
    }
    return c;
  }
  if (!c.has_roll) {
    c.roll = c.fit_bounds ? asset.icon_roll : 0.0;
    c.has_roll = true;
  }
  if (c.fit_bounds) {
    Camera cam(c.yaw_offset, c.pitch, 1.0, c.size, 0.0, 0.0, 1, c.roll);
    std::vector<BoneXf> fk = asset.skeleton->fk(nullptr);
    double x0 = 1e30, y0 = 1e30, x1 = -1e30, y1 = -1e30;
    for (const Part& p : asset.parts) {
      const BoneXf& b = fk[(size_t)p.bone];
      M3 Rw = mul(b.R, p.R);
      V3 ctr = mulv(b.R, p.t) + b.t;
      for (int h = 0; h < 2; h++) {
        const V3& d = h == 0 ? cam.right : cam.up;
        double e = part_extent(p, Rw, d);
        double m = (ctr[0] * d[0] + ctr[1] * d[1]) + ctr[2] * d[2];
        if (h == 0) { x0 = std::min(x0, m - e); x1 = std::max(x1, m + e); }
        else { y0 = std::min(y0, m - e); y1 = std::max(y1, m + e); }
      }
    }
    if (!c.has_ppu) {
      c.ppu = py_round_digits(c.size * c.fill / std::max(std::max(x1 - x0, y1 - y0), 1e-6), 5);
      c.has_ppu = true;
    }
    if (!c.has_anchor) {
      c.anchor[0] = py_round_digits(c.size / 2.0 - (x0 + x1) / 2 * c.ppu, 5);
      c.anchor[1] = py_round_digits(c.size / 2.0 + (y0 + y1) / 2 * c.ppu, 5);
      c.anchor_y_int = false;
      c.has_anchor = true;
    }
    return c;
  }
  if (!c.has_ppu) {
    c.ppu = cfg.size * cfg.fill / asset.fit;
    c.has_ppu = true;
  }
  if (!c.has_anchor) {
    if (c.pitch >= 75) {
      c.anchor[0] = c.size / 2.0;
      c.anchor[1] = c.size / 2.0;
      c.anchor_y_int = false;
    } else if (asset.has_anchor_y) {
      c.anchor[0] = c.size / 2.0;
      c.anchor[1] = asset.anchor_y * c.size;
      c.anchor_y_int = false;
    } else {
      c.anchor[0] = c.size / 2.0;
      c.anchor[1] = (double)py_round_int(c.size * 0.84);
      c.anchor_y_int = true;
    }
    c.has_anchor = true;
  }
  return c;
}

Renderer::Renderer(std::shared_ptr<const Asset> asset, const RenderConfig& cfg)
    : asset_(std::move(asset)), cfg_(resolve_config(*asset_, cfg)) {
  if (cfg_.size < 1 || cfg_.size > 1024) throw Error(E_ARG, "size fuera de rango (1..1024)");
  if (cfg_.width < 0 || cfg_.height < 0 || cfg_.width > 2048 || cfg_.height > 2048) throw Error(E_ARG, "frame fuera de rango (1..2048)");
  if (cfg_.ss < 1 || cfg_.ss > 16) throw Error(E_ARG, "ss fuera de rango (1..16)");
  if ((long)std::max(std::max(cfg_.size, cfg_.width), cfg_.height) * cfg_.ss > 8192) throw Error(E_ARG, "size*ss excede 8192 (memoria de trabajo)");
  if (!cfg_.real_scale && (long)cfg_.size * cfg_.ss > 4096) throw Error(E_ARG, "size*ss excede 4096 (memoria de trabajo)");
  if (!(cfg_.ppu > 0)) throw Error(E_ARG, "ppu debe ser > 0");
  // LOD: a <=16 px el contorno interior, la limpieza de huérfanos/ruido y la 4.ª banda se simplifican para conservar
  // detalles finos (mangos, tallos) de 1 px; los frames de >16 px no cambian.
  if (cfg_.size <= 16) {
    cfg_.inner_outline = false;
    cfg_.coverage = std::min(cfg_.coverage, 0.34);
  }
  const auto& mats = asset_->materials;
  colors_.assign(mats.size() * 12, 0);
  outlines_.assign(mats.size() * 3, -1);
  for (size_t i = 0; i < mats.size(); i++) {
    std::vector<Rgb> ramp = mats[i].ramp;
    if (cfg_.size <= 16 && ramp.size() == 4) ramp = {ramp[0], ramp[2], ramp[3]};   // 3 bandas a 16 px
    nbands_.push_back((int)ramp.size());
    keep_.push_back(mats[i].keep ? 1 : 0);
    for (int b = 0; b < 4; b++) {
      const Rgb& c = ramp[std::min((size_t)b, ramp.size() - 1)];
      for (int k = 0; k < 3; k++) colors_[(i * 4 + (size_t)b) * 3 + (size_t)k] = (uint8_t)c.v[k];
    }
    if (mats[i].has_outline)
      for (int k = 0; k < 3; k++) outlines_[i * 3 + (size_t)k] = mats[i].outline.v[k];
  }
  if (cfg_.pixel) pixel_ = build_pixel_style(*asset_, cfg_.ppu, cfg_.size > 16);
}

Camera Renderer::camera(double azimuth_deg, double pitch_deg) const {
  return Camera(azimuth_deg + cfg_.yaw_offset, std::isnan(pitch_deg) ? cfg_.pitch : pitch_deg, cfg_.ppu, cfg_.size, cfg_.anchor[0], cfg_.anchor[1], cfg_.ss, cfg_.roll, cfg_.width, cfg_.height);
}

std::vector<uint32_t> Renderer::allowed_colors() const {
  auto pack = [](int r, int g, int b, int a) { return (uint32_t)r | ((uint32_t)g << 8) | ((uint32_t)b << 16) | ((uint32_t)a << 24); };
  std::vector<uint32_t> s;
  for (const Rgb& c : asset_->palette()) s.push_back(pack(c.v[0], c.v[1], c.v[2], 255));
  s.push_back(pack(cfg_.outline_color.v[0], cfg_.outline_color.v[1], cfg_.outline_color.v[2], 255));
  s.push_back(pack(cfg_.shadow_core[0], cfg_.shadow_core[1], cfg_.shadow_core[2], cfg_.shadow_core[3]));
  s.push_back(pack(cfg_.shadow_edge[0], cfg_.shadow_edge[1], cfg_.shadow_edge[2], cfg_.shadow_edge[3]));
  if (pixel_)
    for (const PixelMat& m : pixel_->mats) {
      for (const Rgb& c : m.c) s.push_back(pack(c.v[0], c.v[1], c.v[2], 255));
      s.push_back(pack(m.line.v[0], m.line.v[1], m.line.v[2], 255));
    }
  s.push_back(0);
  std::sort(s.begin(), s.end());
  s.erase(std::unique(s.begin(), s.end()), s.end());
  return s;
}

// ---------------------------------------------------------------- desgaste (ruido determinista)
static inline double hash01(int x, int y, int z, uint32_t s) {
  uint32_t h = s * 374761393u + (uint32_t)x * 668265263u + (uint32_t)y * 2246822519u + (uint32_t)z * 3266489917u;
  h = (h ^ (h >> 13)) * 1274126177u;
  h ^= h >> 16;
  return (double)h / 4294967295.0;
}
static double vnoise(double x, double y, double z, uint32_t s) {
  const double fx = std::floor(x), fy = std::floor(y), fz = std::floor(z);
  const int ix = (int)fx, iy = (int)fy, iz = (int)fz;
  const double u = smoothstep(x - fx), v = smoothstep(y - fy), w = smoothstep(z - fz);
  double c[2][2][2];
  for (int a = 0; a < 2; a++)
    for (int b = 0; b < 2; b++)
      for (int d = 0; d < 2; d++) c[a][b][d] = hash01(ix + a, iy + b, iz + d, s);
  auto lerp = [](double p, double q, double t) { return p + (q - p) * t; };
  return lerp(lerp(lerp(c[0][0][0], c[1][0][0], u), lerp(c[0][1][0], c[1][1][0], u), v),
              lerp(lerp(c[0][0][1], c[1][0][1], u), lerp(c[0][1][1], c[1][1][1], u), v), w);
}
static double fbm(double x, double y, double z, uint32_t s) {
  return 0.66 * vnoise(x, y, z, s) + 0.34 * vnoise(x * 2.07 + 11.1, y * 2.07 + 5.3, z * 2.07 + 7.7, s + 101u);
}

enum : uint8_t { WX_CARVE = 1, WX_CRACK = 2, WX_MOSS = 4, WX_DIRT = 8 };
// Decide qué hace el desgaste con una muestra: pl = punto local de la parte (unidades), nw = normal en el mundo,
// wy = altura en el mundo, ndv = cuánto mira la superficie a la cámara.
static uint8_t weather_flags(const Weather& W, size_t k, const V3& pl, const V3& nw, double wy, double ndv) {
  const double inv = 1.0 / W.scale;
  const double ox = (double)k * 17.3, oy = (double)k * 5.1, oz = (double)k * 9.7;
  const double hn = std::fmin(1.0, std::fmax(0.0, wy * inv));
  uint8_t f = 0;
  if (W.age > 0 && ndv < 0.5) {   // desconchado de aristas
    const double n = vnoise(pl[0] * 14 * inv + ox, pl[1] * 14 * inv + oy, pl[2] * 14 * inv + oz, W.seed + 7u);
    if (n > 1.0 - 0.55 * W.age) return WX_CARVE;
  }
  if (W.damage > 0) {   // trozos arrancados (más probables arriba)
    const double n = fbm(pl[0] * 5.5 * inv + ox, pl[1] * 5.5 * inv + oy, pl[2] * 5.5 * inv + oz, W.seed + 13u);
    if (n + 0.22 * hn > 1.0 - 0.30 * W.damage) return WX_CARVE;
  }
  if (W.cracks > 0) {
    const double n = vnoise(pl[0] * 6.0 * inv + ox, pl[1] * 6.0 * inv + oy, pl[2] * 6.0 * inv + oz, W.seed + 29u);
    const double m = vnoise(pl[0] * 3.0 * inv + oz, pl[1] * 3.0 * inv + ox, pl[2] * 3.0 * inv + oy, W.seed + 31u);
    if (std::fabs(n - 0.5) < 0.016 + 0.03 * W.cracks && m > 0.72 - 0.62 * W.cracks) f |= WX_CRACK;
  }
  if (W.moss_mat >= 0) {
    const double mask = fbm(pl[0] * 11 * inv + oy, pl[1] * 11 * inv + oz, pl[2] * 11 * inv + ox, W.seed + 43u);
    const double up = std::fmax(0.0, nw[1]);
    const double score = 0.6 * up + 0.5 * mask + 0.25 * (1.0 - hn);
    if (nw[1] > 0.1 && score > 1.12 - 0.8 * W.moss) f |= WX_MOSS;
  }
  if (W.dirt_mat >= 0) {
    const double mask = vnoise(pl[0] * 12 * inv + oz, pl[1] * 12 * inv + oy, pl[2] * 12 * inv + ox, W.seed + 59u);
    if (hn < W.dirt * (0.10 + 0.30 * mask)) f |= WX_DIRT;
  }
  return f;
}

// ---------------------------------------------------------------- ray casting
void cast_parts(const Asset& asset, const std::vector<Part>& parts, const Camera& cam, const V3& light_w, Scratch& sc) {
  const int S = cam.ss;
  const int W = cam.w * S, H = cam.h * S;
  const size_t n = (size_t)W * (size_t)H;
  sc.depth.assign(n, kInf);
  sc.mat.assign(n, -1);
  sc.pid.assign(n, -1);
  sc.lam.assign(n, 0.0f);
  const V3 dT = v3(cam.d[0] * kT0, cam.d[1] * kT0, cam.d[2] * kT0);
  const Weather& wx = asset.weather;
  std::vector<BoneXf> rest;   // solo si hay materiales con manchas
  for (const Material& m : asset.materials)
    if (m.patch_mat >= 0) { rest = asset.skeleton->fk(nullptr); break; }
  for (size_t k = 0; k < parts.size(); k++) {
    const Part& part = parts[k];
    const M3& R = sc.pw[k].R;
    const V3& t = sc.pw[k].t;
    double cx, cy;
    cam.project(t, cx, cy);
    const Scratch::PartW& pwk = sc.pw[k];
    double r = part.bound * (pwk.gen ? pwk.smax : 1.0) * cam.ppu + 1.0;
    auto clampi = [](double v, int lo, int hi) {
      if (!(v > lo)) return lo;
      if (v > hi) return hi;
      return (int)v;
    };
    int x0 = clampi(std::floor((cx - r) * S), 0, W);
    int x1 = clampi(std::ceil((cx + r) * S), 0, W);
    int y0 = clampi(std::floor((cy - r) * S), 0, H);
    int y1 = clampi(std::ceil((cy + r) * S), 0, H);
    if (x1 <= x0 || y1 <= y0) continue;
    V3 dl = pwk.gen ? mulv(pwk.Li, cam.d) : vmul(cam.d, R);
    PrimCtx ctx;
    prim_prepare(part, dl, ctx);
    const int16_t pmat = (int16_t)part.mat;
    for (int iy = y0; iy < y1; iy++) {
      const double gy = (cam.ay - (iy + 0.5) / S) / cam.ppu;
      for (int ix = x0; ix < x1; ix++) {
        const double gx = ((ix + 0.5) / S - cam.ax) / cam.ppu;
        V3 o;
        for (int c = 0; c < 3; c++) o[c] = (gx * cam.right[c] + gy * cam.up[c]) - dT[c];
        V3 oc = v3(o[0] - t[0], o[1] - t[1], o[2] - t[2]);
        V3 ol = pwk.gen ? mulv(pwk.Li, oc) : vmul(oc, R);
        V3 nl;
        double tt = prim_hit(ctx, ol, nl);
        size_t idx = (size_t)iy * (size_t)W + (size_t)ix;
        if (!(tt < sc.depth[idx])) continue;
        V3 nw = pwk.gen ? vmul(nl, pwk.Li) : vmulT(nl, R);
        if (pwk.gen) {
          const double nn = std::fmax(norm(nw), 1e-12);
          nw = v3(nw[0] / nn, nw[1] / nn, nw[2] / nn);
        }
        int16_t mat_here = pmat;
        bool crack = false;
        if (wx.on) {
          const V3 pl = v3(ol[0] + tt * dl[0], ol[1] + tt * dl[1], ol[2] + tt * dl[2]);
          const double wy = o[1] + tt * cam.d[1];
          const double ndv = -dot(nw, cam.d);
          const uint8_t f = weather_flags(wx, k, pl, nw, wy, ndv);
          if (f & WX_CARVE) continue;
          if (f & WX_DIRT) mat_here = (int16_t)wx.dirt_mat;
          if (f & WX_MOSS) mat_here = (int16_t)wx.moss_mat;
          crack = (f & WX_CRACK) != 0;
        }
        if (!rest.empty() && mat_here == pmat) {
          const Material& m = asset.materials[(size_t)pmat];
          if (m.patch_mat >= 0) {   // punto en reposo: las manchas viajan pegadas al cuerpo
            const V3 pl = v3(ol[0] + tt * dl[0], ol[1] + tt * dl[1], ol[2] + tt * dl[2]);
            const V3 q = mulv(rest[(size_t)part.bone].R, mulv(part.R, pl) + part.t) + rest[(size_t)part.bone].t;
            const double f = 1.0 / m.patch_scale;
            if (fbm(q[0] * f + 7.3, q[1] * f + 3.1, q[2] * f + 5.9, m.patch_seed) > m.patch_cut) mat_here = (int16_t)m.patch_mat;
          }
        }
        double l = dotv(nw[0], nw[1], nw[2], light_w[0], light_w[1], light_w[2]);
        if (!(l > 0.0)) l = 0.0;
        if (crack) l = 0.0;
        sc.depth[idx] = tt;
        sc.mat[idx] = mat_here;
        sc.pid[idx] = (int16_t)k;
        sc.lam[idx] = (float)l;
      }
    }
  }
}

// ---------------------------------------------------------------- reducción y limpieza
static const int NB4[4][2] = {{-1, 0}, {1, 0}, {0, -1}, {0, 1}};   // (dy, dx)

template <class T>
static inline T nb(const T* a, int h, int w, int y, int x, int dy, int dx, T fill) {
  int yy = y + dy, xx = x + dx;
  return (yy < 0 || yy >= h || xx < 0 || xx >= w) ? fill : a[yy * w + xx];
}

static void downsample(Scratch& sc, int S, int h, int w, const std::vector<int>& nbands, const std::vector<unsigned char>& keep,
                       double coverage) {
  const int W = w * S;
  const int nmat = (int)nbands.size();
  // bandas toon por material (umbrales float32, searchsorted side=right)
  static const float TH1[1] = {0.0f};
  static const float TH2[1] = {(float)0.4};
  static const float TH3[2] = {(float)0.18, (float)0.62};
  static const float TH4[3] = {(float)0.12, (float)0.5, (float)0.82};
  sc.band.assign(sc.mat.size(), 0);
  for (size_t i = 0; i < sc.mat.size(); i++) {
    int m = sc.mat[i];
    if (m < 0) continue;
    int nbm = nbands[(size_t)m];
    if (nbm <= 1) continue;
    const float* th = nbm == 2 ? TH2 : (nbm == 3 ? TH3 : TH4);
    int cntn = nbm - 1;
    int b = 0;
    float l = sc.lam[i];
    for (int q = 0; q < cntn; q++) if (th[q] <= l) b++;
    sc.band[i] = (int8_t)b;
  }
  (void)TH1;
  sc.M.assign((size_t)h * (size_t)w, -1);
  sc.B.assign((size_t)h * (size_t)w, 0);
  sc.P.assign((size_t)h * (size_t)w, -1);
  sc.D.assign((size_t)h * (size_t)w, kInf);
  const float need = (float)(coverage * S * S);
  std::vector<float> score((size_t)nmat);
  std::vector<size_t> bi((size_t)(S * S));
  for (int y = 0; y < h; y++) {
    for (int x = 0; x < w; x++) {
      for (int sy = 0; sy < S; sy++)
        for (int sx = 0; sx < S; sx++) bi[(size_t)(sy * S + sx)] = (size_t)(y * S + sy) * (size_t)W + (size_t)(x * S + sx);
      std::fill(score.begin(), score.end(), 0.0f);
      for (int q = 0; q < S * S; q++) {
        int m = sc.mat[bi[(size_t)q]];
        if (m >= 0) score[(size_t)m] += 1.0f;
      }
      int M = 0;
      float best = -1.0f;
      for (int m = 0; m < nmat; m++) {
        float s = score[(size_t)m] * (keep[(size_t)m] ? 2.0f : 1.0f);
        if (s > best) { best = s; M = m; }
      }
      if (nmat == 0 || best < need) M = -1;
      // sel = muestras cuyo material == M (si M=-1: las vacías)
      int amin = 0;
      double dmin = kInf;
      int cnt[4] = {0, 0, 0, 0};
      for (int q = 0; q < S * S; q++) {
        size_t i = bi[(size_t)q];
        if (sc.mat[i] == M) {
          if (sc.depth[i] < dmin) { dmin = sc.depth[i]; amin = q; }
          cnt[sc.band[i] & 3]++;
        }
      }
      size_t o = (size_t)y * (size_t)w + (size_t)x;
      sc.M[o] = (int16_t)M;
      sc.D[o] = dmin;
      sc.P[o] = sc.pid[bi[(size_t)amin]];
      int bb = 0, bestc = -1;
      for (int b = 0; b < 4; b++)
        if (cnt[b] > bestc) { bb = b; bestc = cnt[b]; }
      sc.B[o] = (int8_t)bb;
    }
  }
}

static void cleanup(Scratch& sc, int h, int w, const std::vector<unsigned char>& keep, bool lowres) {
  const size_t n = (size_t)h * (size_t)w;
  int16_t* M = sc.M.data();
  int8_t* B = sc.B.data();
  double* D = sc.D.data();
  int16_t* P = sc.P.data();
  auto keepof = [&](int m) { return m >= 0 ? keep[(size_t)m] != 0 : false; };
  std::vector<unsigned char> op(n);
  std::vector<int> cnt(n);
  for (int iter = 0; iter < 2; iter++) {
    for (size_t i = 0; i < n; i++) op[i] = M[i] >= 0;
    bool anyhole = false;
    std::vector<unsigned char> hole(n, 0);
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        int c = 0;
        for (const auto& d : NB4) c += nb<unsigned char>(op.data(), h, w, y, x, d[0], d[1], 0);
        size_t i = (size_t)y * (size_t)w + (size_t)x;
        hole[i] = (!op[i]) && c >= 3;
        anyhole |= hole[i] != 0;
      }
    if (anyhole) {
      sc.M2.assign(M, M + n);
      sc.B2.assign(B, B + n);
      sc.D2.assign(D, D + n);
      sc.P2.assign(P, P + n);
      for (int y = 0; y < h; y++)
        for (int x = 0; x < w; x++) {
          size_t i = (size_t)y * (size_t)w + (size_t)x;
          if (!hole[i]) continue;
          int bi = 0;
          double bd = nb<double>(sc.D2.data(), h, w, y, x, NB4[0][0], NB4[0][1], kInf);
          for (int q = 1; q < 4; q++) {
            double dq = nb<double>(sc.D2.data(), h, w, y, x, NB4[q][0], NB4[q][1], kInf);
            if (dq < bd) { bd = dq; bi = q; }
          }
          const int dy = NB4[bi][0], dx = NB4[bi][1];
          M[i] = nb<int16_t>(sc.M2.data(), h, w, y, x, dy, dx, -1);
          D[i] = nb<double>(sc.D2.data(), h, w, y, x, dy, dx, kInf);
          B[i] = nb<int8_t>(sc.B2.data(), h, w, y, x, dy, dx, 0);
          P[i] = nb<int16_t>(sc.P2.data(), h, w, y, x, dy, dx, -1);
        }
    }
    for (size_t i = 0; i < n; i++) op[i] = M[i] >= 0;
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        size_t i = (size_t)y * (size_t)w + (size_t)x;
        int c = 0;
        for (const auto& d : NB4) c += nb<unsigned char>(op.data(), h, w, y, x, d[0], d[1], 0);
        cnt[i] = c;
      }
    for (size_t i = 0; i < n; i++)
      if (!lowres && op[i] && cnt[i] == 0 && !keepof(M[i])) M[i] = -1;
  }
  if (lowres) return;   // sin ruido de bandas/material (conserva detalles de 1 px)
  // ruido de bandas: banda distinta de >=3 vecinos del mismo material que coinciden entre sí
  sc.M2.assign(M, M + n);
  sc.B2.assign(B, B + n);
  std::vector<int8_t> Bn(B, B + n);
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      size_t i = (size_t)y * (size_t)w + (size_t)x;
      if (M[i] < 0) continue;
      for (int b = 0; b < 4; b++) {
        int c = 0;
        for (const auto& d : NB4) {
          int nm = nb<int16_t>(M, h, w, y, x, d[0], d[1], -2);
          int nbb = nb<int8_t>(B, h, w, y, x, d[0], d[1], 9);
          if (nm == M[i] && nbb == b) c++;
        }
        if (c >= 3 && B[i] != b) Bn[i] = (int8_t)b;
      }
    }
  std::copy(Bn.begin(), Bn.end(), B);
  // ruido de material (no 'keep'): >=3 vecinos coincidentes de otro material
  std::vector<int16_t> nbm0(M, M + n);   // instantánea previa al bucle (como en la referencia)
  std::vector<int> uniq;
  for (size_t i = 0; i < n; i++) if (M[i] >= 0) uniq.push_back(M[i]);
  std::sort(uniq.begin(), uniq.end());
  uniq.erase(std::unique(uniq.begin(), uniq.end()), uniq.end());
  for (int m : uniq) {
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        size_t i = (size_t)y * (size_t)w + (size_t)x;
        int c = 0;
        for (const auto& d : NB4) c += nb<int16_t>(nbm0.data(), h, w, y, x, d[0], d[1], -2) == m;
        if (M[i] >= 0 && M[i] != m && c >= 3 && !keepof(M[i])) M[i] = (int16_t)m;
      }
  }
}

static void render_rgba(const Scratch& sc, int h, int w, const std::vector<uint8_t>& colors, const std::vector<int>& outlines,
                        OutlineMode mode, const Rgb& global_outline, bool inner, double inner_thr, uint8_t* img,
                        const std::vector<signed char>* mshift) {
  const size_t n = (size_t)h * (size_t)w;
  const int16_t* M = sc.M.data();
  const int8_t* B = sc.B.data();
  const double* D = sc.D.data();
  const int16_t* P = sc.P.data();
  std::memset(img, 0, n * 4);
  for (size_t i = 0; i < n; i++) {
    if (M[i] < 0) continue;
    int mc = M[i];
    int bc = (int)B[i];
    if (mshift && (size_t)mc < mshift->size()) bc += (*mshift)[(size_t)mc];
    bc = std::min(std::max(bc, 0), 3);
    const uint8_t* c = &colors[((size_t)mc * 4 + (size_t)bc) * 3];
    img[i * 4 + 0] = c[0]; img[i * 4 + 1] = c[1]; img[i * 4 + 2] = c[2]; img[i * 4 + 3] = 255;
  }
  if (mode == OutlineMode::None) return;
  auto outline_color = [&](int mc, int rgb[3]) {
    if (mode == OutlineMode::Global) {
      for (int k = 0; k < 3; k++) rgb[k] = global_outline.v[k];
    } else if (outlines[(size_t)mc * 3] < 0) {
      for (int k = 0; k < 3; k++) rgb[k] = colors[((size_t)mc * 4 + 0) * 3 + (size_t)k];
    } else {
      for (int k = 0; k < 3; k++) rgb[k] = outlines[(size_t)mc * 3 + (size_t)k];
    }
  };
  if (inner) {
    std::vector<unsigned char> ink(n, 0);
    for (int y = 0; y < h; y++)
      for (int x = 0; x < w; x++) {
        size_t i = (size_t)y * (size_t)w + (size_t)x;
        if (M[i] < 0) continue;
        for (const auto& d : NB4) {
          int nm = nb<int16_t>(M, h, w, y, x, d[0], d[1], -1);
          double nd = nb<double>(D, h, w, y, x, d[0], d[1], kInf);
          int np_ = nb<int16_t>(P, h, w, y, x, d[0], d[1], -1);
          if (nm >= 0 && np_ != P[i] && (D[i] - nd > inner_thr)) ink[i] = 1;
        }
      }
    for (size_t i = 0; i < n; i++)
      if (ink[i]) {
        int rgb[3];
        outline_color(std::max((int)M[i], 0), rgb);
        for (int k = 0; k < 3; k++) img[i * 4 + (size_t)k] = (uint8_t)rgb[k];
      }
  }
  // contorno exterior 4-conectado
  std::vector<unsigned char> op(n);
  for (size_t i = 0; i < n; i++) op[i] = M[i] >= 0;
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      size_t i = (size_t)y * (size_t)w + (size_t)x;
      if (op[i]) continue;
      int c = 0;
      for (const auto& d : NB4) c += nb<unsigned char>(op.data(), h, w, y, x, d[0], d[1], 0);
      if (c == 0) continue;
      int bi = 0;
      double bd = nb<double>(D, h, w, y, x, NB4[0][0], NB4[0][1], kInf);
      for (int q = 1; q < 4; q++) {
        double dq = nb<double>(D, h, w, y, x, NB4[q][0], NB4[q][1], kInf);
        if (dq < bd) { bd = dq; bi = q; }
      }
      int mm = nb<int16_t>(M, h, w, y, x, NB4[bi][0], NB4[bi][1], -1);
      mm = std::max(mm, 0);
      int rgb[3];
      outline_color(mm, rgb);
      for (int k = 0; k < 3; k++) img[i * 4 + (size_t)k] = (uint8_t)rgb[k];
      img[i * 4 + 3] = 255;
    }
}

// ---------------------------------------------------------------- sombra
static void shadow_layer(const Camera& cam, double rx, double rz, int fw, int fh, const int core[4], const int edge[4],
                         const double off[2], std::vector<uint8_t>& lay) {
  // A = [[right_x, right_z], [up_x, up_z]] * ppu, con la fila y invertida (y de imagen hacia abajo)
  double a00 = cam.right[0] * cam.ppu, a01 = cam.right[2] * cam.ppu;
  double a10 = cam.up[0] * cam.ppu * -1.0, a11 = cam.up[2] * cam.ppu * -1.0;
  // Mx = A @ diag(rx, rz)
  double m00 = a00 * rx, m01 = a01 * rz, m10 = a10 * rx, m11 = a11 * rz;
  // SVD analítica 2x2 (valores singulares s1>=s2 y vectores singulares izquierdos): M = R(phi) diag(sx,sy) R(theta)
  double E = (m00 + m11) / 2, F = (m00 - m11) / 2, G = (m10 + m01) / 2, H = (m10 - m01) / 2;
  double Q = std::hypot(E, H), Rr = std::hypot(F, G);
  double s1 = Q + Rr, s2 = std::fabs(Q - Rr);
  double a1 = std::atan2(G, F), a2 = std::atan2(H, E);
  double phi = (a2 + a1) / 2;
  double u00 = std::cos(phi), u10 = std::sin(phi), u01 = -std::sin(phi), u11 = std::cos(phi);
  s1 = std::fmax(s1, 0.5);
  s2 = std::fmax(s2, 1.3);
  lay.assign((size_t)fw * (size_t)fh * 4, 0);
  for (int y = 0; y < fh; y++)
    for (int x = 0; x < fw; x++) {
      double ux = ((x + 0.5) - cam.ax) - off[0], uy = ((y + 0.5) - cam.ay) - off[1];
      double q0 = (ux * u00 + uy * u10) / s1;
      double q1 = (ux * u01 + uy * u11) / s2;
      double r2 = q0 * q0 + q1 * q1;
      uint8_t* p = &lay[((size_t)y * (size_t)fw + (size_t)x) * 4];
      if (r2 <= 1.0) for (int k = 0; k < 4; k++) p[k] = (uint8_t)edge[k];
      if (r2 <= 0.5) for (int k = 0; k < 4; k++) p[k] = (uint8_t)core[k];
    }
}

// ---------------------------------------------------------------- frame completo
void Renderer::render(const Pose& pose, double azimuth_deg, Scratch& sc, uint8_t* rgba, double pitch_deg, int shadow_mode) const {
  const Asset& asset = *asset_;
  Camera cam = camera(azimuth_deg, pitch_deg);
  const int h = frame_h(), w = frame_w();
  const bool want_shadow = shadow_mode != 0 && cfg_.shadow;
  if (shadow_mode == 2) {
    std::memset(rgba, 0, (size_t)h * (size_t)w * 4);
  } else {
  asset.skeleton->fk(&pose, sc.fk);
  sc.pw.resize(asset.parts.size());
  for (size_t k = 0; k < asset.parts.size(); k++) {
    const Part& p = asset.parts[k];
    const BoneXf& b = sc.fk[(size_t)p.bone];
    sc.pw[k].R = mul(b.R, p.R);
    sc.pw[k].t = mulv(b.R, p.t) + b.t;
    sc.pw[k].gen = pose.scaled;
    if (pose.scaled) {   // transformación afín (escalas): inversa general y radio de descarte ampliado
      const M3& L = sc.pw[k].R;
      const double (*m)[3] = L.m;
      const double c00 = m[1][1] * m[2][2] - m[1][2] * m[2][1], c01 = m[1][2] * m[2][0] - m[1][0] * m[2][2],
                   c02 = m[1][0] * m[2][1] - m[1][1] * m[2][0];
      double det = m[0][0] * c00 + m[0][1] * c01 + m[0][2] * c02;
      if (std::fabs(det) < 1e-12) det = det < 0 ? -1e-12 : 1e-12;
      const double id = 1.0 / det;
      M3 Li;
      Li.m[0][0] = c00 * id; Li.m[0][1] = (m[0][2] * m[2][1] - m[0][1] * m[2][2]) * id; Li.m[0][2] = (m[0][1] * m[1][2] - m[0][2] * m[1][1]) * id;
      Li.m[1][0] = c01 * id; Li.m[1][1] = (m[0][0] * m[2][2] - m[0][2] * m[2][0]) * id; Li.m[1][2] = (m[0][2] * m[1][0] - m[0][0] * m[1][2]) * id;
      Li.m[2][0] = c02 * id; Li.m[2][1] = (m[0][1] * m[2][0] - m[0][0] * m[2][1]) * id; Li.m[2][2] = (m[0][0] * m[1][1] - m[0][1] * m[1][0]) * id;
      sc.pw[k].Li = Li;
      double smax = 0.0;
      for (int c = 0; c < 3; c++) smax = std::fmax(smax, std::sqrt(m[0][c] * m[0][c] + m[1][c] * m[1][c] + m[2][c] * m[2][c]));
      sc.pw[k].smax = smax;
    }
  }
  V3 lw = cam.light_world(cfg_.light);
  if (pixel_) {
    cast_parts(asset, pixel_->parts, cam, lw, sc);
    shade_pixel_art(*pixel_, cam, lw, sc, rgba, cfg_.outline, pose.mshift.empty() ? nullptr : &pose.mshift);
  } else {
  cast_parts(asset, asset.parts, cam, lw, sc);
  downsample(sc, cfg_.ss, h, w, nbands_, keep_, cfg_.coverage);
  cleanup(sc, h, w, keep_, cfg_.size <= 16);
  render_rgba(sc, h, w, colors_, outlines_, cfg_.outline, cfg_.outline_color, cfg_.inner_outline, cfg_.inner_thr, rgba,
              pose.mshift.empty() ? nullptr : &pose.mshift);
  }
  }
  if (want_shadow) {
    std::vector<uint8_t> lay;
    shadow_layer(cam, asset.shadow.rx, asset.shadow.rz, w, h, cfg_.shadow_core, cfg_.shadow_edge, asset.shadow.off, lay);
    for (size_t i = 0; i < (size_t)h * (size_t)w; i++) {
      if (rgba[i * 4 + 3] > 0) std::memcpy(&lay[i * 4], &rgba[i * 4], 4);
    }
    std::memcpy(rgba, lay.data(), lay.size());
  }
}

}  // namespace pm
