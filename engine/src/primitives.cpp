// © 2026 Byleem Codex.
#include "primitives.hpp"
#include <algorithm>

namespace pm {

static inline void unit(V3& n) {
  // np.linalg.norm(axis=-1): sqrt((x*x + y*y) + z*z) sin FMA; luego n / max(norm, 1e-12)
  double nn = std::sqrt((n[0] * n[0] + n[1] * n[1]) + n[2] * n[2]);
  double den = nn > 1e-12 ? nn : 1e-12;
  n[0] /= den; n[1] /= den; n[2] /= den;
}
static inline double sgn(double x) { return x > 0 ? 1.0 : (x < 0 ? -1.0 : (x == 0 ? 0.0 : x)); }

void prim_prepare(const Part& p, const V3& dl, PrimCtx& c) {
  c.part = &p;
  c.d = dl;
  switch (p.kind) {
    case Shape::Ellipsoid:
      c.dd = v3(dl[0] / p.size[0], dl[1] / p.size[1], dl[2] / p.size[2]);
      c.a = dot(c.dd, c.dd);
      break;
    case Shape::Capsule:
      c.a = py_pow2(dl[0]) + py_pow2(dl[2]);
      break;
    case Shape::Frustum:
      c.k = (p.r1 - p.r0) / (2 * p.half);
      c.dx = dl[0] / p.sx;
      c.dz = dl[2] / p.sz;
      c.rho1 = c.k * dl[1];
      c.a = (c.dx * c.dx + c.dz * c.dz) - c.rho1 * c.rho1;
      break;
    case Shape::Taper:
      break;
    case Shape::Box:
      c.dd = v3(std::fabs(dl[0]) < 1e-12 ? 1e-12 : dl[0], std::fabs(dl[1]) < 1e-12 ? 1e-12 : dl[1],
                std::fabs(dl[2]) < 1e-12 ? 1e-12 : dl[2]);
      break;
  }
}

static double hit_ellipsoid(const PrimCtx& c, const V3& o, V3& n) {
  const Part& p = *c.part;
  const V3& s = p.size;
  V3 oo = v3(o[0] / s[0], o[1] / s[1], o[2] / s[2]);
  double b = dotv(oo[0], oo[1], oo[2], c.dd[0], c.dd[1], c.dd[2]);
  double cc = ((oo[0] * oo[0] + oo[1] * oo[1]) + oo[2] * oo[2]) - 1.0;
  double disc = b * b - c.a * cc;
  if (!(disc > 0)) return kInf;
  double t = (-b - std::sqrt(disc)) / c.a;
  n = v3((oo[0] + t * c.dd[0]) / s[0], (oo[1] + t * c.dd[1]) / s[1], (oo[2] + t * c.dd[2]) / s[2]);
  unit(n);
  return t;
}

static double hit_capsule(const PrimCtx& c, const V3& o, V3& n) {
  const double r = c.part->radius, h = c.part->half;
  const V3& d = c.d;
  double best = kInf;
  const double ox = o[0], oy = o[1], oz = o[2];
  if (c.a > 1e-10) {
    double b = ox * d[0] + oz * d[2];
    double cc = (ox * ox + oz * oz) - r * r;
    double disc = b * b - c.a * cc;
    double sq = std::sqrt(disc > 0 ? disc : 0.0);
    for (int sg = -1; sg <= 1; sg += 2) {
      double t = (-b + sg * sq) / c.a;
      double y = oy + t * d[1];
      if (disc > 0 && std::fabs(y) <= h && t < best) best = t;
    }
  }
  for (int e = 0; e < 2; e++) {
    double cy = e == 0 ? -h : h;
    V3 oc = v3(ox - 0.0, oy - cy, oz - 0.0);
    double b = dotv(oc[0], oc[1], oc[2], d[0], d[1], d[2]);
    double cc = ((oc[0] * oc[0] + oc[1] * oc[1]) + oc[2] * oc[2]) - r * r;
    double disc = b * b - cc;
    double sq = std::sqrt(disc > 0 ? disc : 0.0);
    for (int sg = -1; sg <= 1; sg += 2) {
      double t = -b + sg * sq;
      double y = oy + t * d[1];
      bool ok = disc > 0 && (cy > 0 ? (y >= h) : (y <= -h));
      if (ok && t < best) best = t;
    }
  }
  if (!std::isfinite(best)) return kInf;
  V3 pl = v3(ox + best * d[0], oy + best * d[1], oz + best * d[2]);
  n = pl;
  n[1] -= std::fmin(std::fmax(pl[1], -h), h);
  unit(n);
  return best;
}

static double hit_frustum(const PrimCtx& c, const V3& o, V3& n) {
  const Part& p = *c.part;
  const double r0 = p.r0, r1 = p.r1, h = p.half, sx = p.sx, sz = p.sz;
  const double k = c.k, dx = c.dx, dz = c.dz, dy = c.d[1], rho1 = c.rho1;
  const double ox = o[0] / sx, oy = o[1], oz = o[2] / sz;
  const double rho0 = r0 + k * (oy + h);
  const double b = (ox * dx + oz * dz) - rho0 * rho1;
  const double cc = (ox * ox + oz * oz) - rho0 * rho0;
  double best = kInf;
  if (std::fabs(c.a) > 1e-9) {
    double disc = b * b - c.a * cc;
    double sq = std::sqrt(disc > 0 ? disc : 0.0);
    for (int sg = -1; sg <= 1; sg += 2) {
      double t = (-b + sg * sq) / c.a;
      double y = oy + t * dy;
      double rho = rho0 + rho1 * t;
      if (disc > 0 && std::fabs(y) <= h && rho >= 0 && t < best) best = t;
    }
  } else {
    double t = -cc / (2 * b);
    double y = oy + t * dy;
    double rho = rho0 + rho1 * t;
    if (std::isfinite(t) && std::fabs(y) <= h && rho >= 0 && t < best) best = t;
  }
  bool cap = false;
  if (std::fabs(dy) > 1e-9) {
    for (int e = 0; e < 2; e++) {
      double yy = e == 0 ? -h : h, rr = e == 0 ? r0 : r1;
      double t = (yy - o[1]) / dy;
      double x = ox + t * dx, z = oz + t * dz;
      bool ok = (x * x + z * z <= rr * rr) && (rr > 0);
      if (ok && t < best) { best = t; cap = true; }
    }
  }
  if (!std::isfinite(best)) return kInf;
  V3 pl = v3(o[0] + best * c.d[0], o[1] + best * c.d[1], o[2] + best * c.d[2]);
  double rho = r0 + k * (pl[1] + h);
  n = v3(pl[0] / (sx * sx), -rho * k, pl[2] / (sz * sz));
  if (cap) n = v3(0.0, pl[1] > 0 ? 1.0 : -1.0, 0.0);
  unit(n);
  return best;
}

static double hit_box(const PrimCtx& c, const V3& o, V3& n) {
  const Part& p = *c.part;
  const V3& h = p.size;
  const V3& dd = c.dd;
  double tmin[3], tmax[3];
  for (int i = 0; i < 3; i++) {
    double t1 = (-h[i] - o[i]) / dd[i];
    double t2 = (h[i] - o[i]) / dd[i];
    tmin[i] = std::fmin(t1, t2);
    tmax[i] = std::fmax(t1, t2);
  }
  double tn = std::fmax(std::fmax(tmin[0], tmin[1]), tmin[2]);
  double tf = std::fmin(std::fmin(tmax[0], tmax[1]), tmax[2]);
  bool hit = tn <= tf;
  const double r = p.round;
  if (r <= 0) {
    if (!hit) return kInf;
    int ax = 0;
    if (tmin[1] > tmin[ax]) ax = 1;
    if (tmin[2] > tmin[ax]) ax = 2;
    n = v3(0, 0, 0);
    n[ax] = -sgn(dd[ax]);
    return tn;
  }
  if (!hit) return kInf;
  // caja redondeada: sphere tracing desde la entrada de la caja envolvente (28 pasos)
  const V3& d = c.d;
  V3 hh = v3(h[0] - r, h[1] - r, h[2] - r);
  double t = tn;
  bool ok = false;
  for (int it = 0; it < 28; it++) {
    V3 pt = v3(o[0] + t * d[0], o[1] + t * d[1], o[2] + t * d[2]);
    V3 q = v3(std::fabs(pt[0]) - hh[0], std::fabs(pt[1]) - hh[1], std::fabs(pt[2]) - hh[2]);
    double m0 = std::fmax(q[0], 0.0), m1 = std::fmax(q[1], 0.0), m2 = std::fmax(q[2], 0.0);
    double qmax = std::fmax(std::fmax(q[0], q[1]), q[2]);
    double sdf = (std::sqrt((m0 * m0 + m1 * m1) + m2 * m2) + std::fmin(qmax, 0.0)) - r;
    if (sdf < 1e-4) { ok = true; break; }
    t = t + std::fmax(sdf, 1e-5);
  }
  if (!(ok && t <= tf + 1e-3)) return kInf;
  V3 pt = v3(o[0] + t * d[0], o[1] + t * d[1], o[2] + t * d[2]);
  V3 q = v3(std::fabs(pt[0]) - hh[0], std::fabs(pt[1]) - hh[1], std::fabs(pt[2]) - hh[2]);
  V3 m = v3(std::fmax(q[0], 0.0), std::fmax(q[1], 0.0), std::fmax(q[2], 0.0));
  bool inside = ((m[0] + m[1]) + m[2]) <= 1e-12;
  double qmax = std::fmax(std::fmax(q[0], q[1]), q[2]);
  for (int i = 0; i < 3; i++) {
    double v = inside ? (q[i] == qmax ? 1.0 : 0.0) : m[i];
    n[i] = v * sgn(pt[i]);
  }
  unit(n);
  return t;
}

// Cono redondeado (esferas de radio r0 en y=-half y r1 en y=+half unidas por su envolvente tangente).
// Intersección analítica (Quilez) y normal por gradiente del SDF.
static double sd_taper(double px, double py, double pz, double h, double ra, double rb) {
  // a=(0,-h,0), b=(0,h,0)
  const double l2 = 4 * h * h, rr = ra - rb, a2 = l2 - rr * rr, il2 = 1.0 / l2;
  const double pax = px, pay = py + h, paz = pz;
  const double y = pay * 2 * h, z = y - l2;
  const double x2 = (pax * l2) * (pax * l2) + (paz * l2) * (paz * l2) + (pay * l2 - 2 * h * y) * (pay * l2 - 2 * h * y);
  const double y2 = y * y * l2, z2 = z * z * l2;
  const double k = sgn(rr) * rr * rr * x2;
  if (sgn(z) * a2 * z2 > k) return std::sqrt(x2 + z2) * il2 - rb;
  if (sgn(y) * a2 * y2 < k) return std::sqrt(x2 + y2) * il2 - ra;
  return (std::sqrt(x2 * a2 * il2) + y * rr) * il2 - ra;
}

static double hit_taper(const PrimCtx& c, const V3& o, V3& n) {
  const Part& p = *c.part;
  const double h = p.half, ra = p.r0, rb = p.r1;
  const V3& d = c.d;
  // pa=(0,-h,0), pb=(0,h,0); ba=(0,2h,0)
  const double bay = 2 * h;
  const double oax = o[0], oay = o[1] + h, oaz = o[2];
  const double obx = o[0], oby = o[1] - h, obz = o[2];
  const double rr = ra - rb;
  const double m0 = bay * bay, m1 = bay * oay, m2 = bay * d[1];
  const double m3 = d[0] * oax + d[1] * oay + d[2] * oaz;
  const double m5 = oax * oax + oay * oay + oaz * oaz;
  const double m6 = d[0] * obx + d[1] * oby + d[2] * obz;
  const double m7 = obx * obx + oby * oby + obz * obz;
  const double d2 = m0 - rr * rr;
  double best = kInf;
  if (d2 > 1e-12) {
    const double k2 = d2 - m2 * m2;
    const double k1 = d2 * m3 - m1 * m2 + m2 * rr * ra;
    const double k0 = d2 * m5 - m1 * m1 + m1 * rr * ra * 2.0 - m0 * ra * ra;
    const double hh = k1 * k1 - k0 * k2;
    if (hh > 0 && std::fabs(k2) > 1e-12) {
      const double t = (-std::sqrt(hh) - k1) / k2;
      const double y = m1 - ra * rr + t * m2;
      if (y > 0.0 && y < d2) best = t;
    }
  }
  if (!std::isfinite(best)) best = kInf;
  if (best == kInf) {
    const double h1 = m3 * m3 - m5 + ra * ra;
    const double h2 = m6 * m6 - m7 + rb * rb;
    if (h1 > 0.0) best = -m3 - std::sqrt(h1);
    if (h2 > 0.0) {
      const double t2 = -m6 - std::sqrt(h2);
      if (t2 < best) best = t2;
    }
  }
  if (best == kInf) return kInf;
  const double px = o[0] + best * d[0], py = o[1] + best * d[1], pz = o[2] + best * d[2];
  const double e = 1e-5;
  n = v3(sd_taper(px + e, py, pz, h, ra, rb) - sd_taper(px - e, py, pz, h, ra, rb),
         sd_taper(px, py + e, pz, h, ra, rb) - sd_taper(px, py - e, pz, h, ra, rb),
         sd_taper(px, py, pz + e, h, ra, rb) - sd_taper(px, py, pz - e, h, ra, rb));
  unit(n);
  return best;
}

double prim_hit(const PrimCtx& c, const V3& ol, V3& nl) {
  switch (c.part->kind) {
    case Shape::Ellipsoid: return hit_ellipsoid(c, ol, nl);
    case Shape::Capsule: return hit_capsule(c, ol, nl);
    case Shape::Frustum: return hit_frustum(c, ol, nl);
    case Shape::Box: return hit_box(c, ol, nl);
    case Shape::Taper: return hit_taper(c, ol, nl);
  }
  return kInf;
}

}  // namespace pm
