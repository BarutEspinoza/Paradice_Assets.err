// © 2026 Byleem Codex.
#include "persona_moves.hpp"
#include <algorithm>
#include <array>
#include <cmath>

namespace pm {
namespace {

// ------------------------------------------------------------------ vector de pose
// Longitudes en fracción de la pierna; ángulos en grados. Positivo = hacia delante (brazos, muslos), flexión (codo,
// rodilla), inclinación al frente (pelvis, pecho, cabeza). *Y de brazo = hacia el centro del cuerpo; pecho: + gira a la
// izquierda (avanza el hombro derecho). Objeto: IP 0 = hacia arriba, 90 = al frente, 180 = abajo; IY giro (+ izquierda).
enum F {
  HY, HZ, HX, PP, PYW, PR, CP, CY, CR, HP, HYW,
  LZ, LY, LA, LAIR, LTP, LKN, LSP_,   // pierna izquierda (LSP_ = separación)
  RZ, RY, RA, RAIR, RTP, RKN, RSP_,
  ASP, ASA, ASY, AEL,                 // brazo izquierdo
  BSP, BSA, BSY, BEL,                 // brazo derecho
  IP, IY, IR, SP2, SY2,               // objeto derecho (IP, IY, IR) y escudo (inclinación, giro)
  CAPE, TAIL, SQ, GND,                // capa, pelo, estiramiento del torso, apoyo automático en el suelo
  CAPE2,                              // curvatura extra del tramo bajo de la capa
  NF
};
using Vec = std::array<double, NF>;

Vec ready() {
  Vec v{};
  v[ASA] = 4; v[BSA] = 4; v[AEL] = 12; v[BEL] = 16;
  v[IP] = 55; v[IY] = -30; v[SP2] = 0; v[SY2] = 48;
  return v;
}

struct Set { int f; double v; };
enum Ease { LIN, SMOOTH, IN, OUT, BACK };
struct Key { double t; Vec v; Ease e; };   // e: curva con la que se LLEGA a esta clave

Vec with(Vec v, std::initializer_list<Set> s) {
  for (const Set& x : s) v[(size_t)x.f] = x.v;
  return v;
}
double curve(Ease e, double u) {
  switch (e) {
    case LIN: return u;
    case IN: return std::pow(u, 2.2);
    case OUT: return 1.0 - std::pow(1.0 - u, 2.4);
    case BACK: { const double s = 1.4, q = u - 1.0; return 1.0 + (s + 1.0) * q * q * q + s * q * q; }
    default: return u * u * (3 - 2 * u);
  }
}
Vec eval(const std::vector<Key>& k, double t) {
  if (t <= k.front().t) return k.front().v;
  for (size_t i = 1; i < k.size(); i++)
    if (t <= k[i].t + 1e-9) {
      const double u = curve(k[i].e, std::min(1.0, std::max(0.0, (t - k[i - 1].t) / std::max(1e-9, k[i].t - k[i - 1].t))));
      Vec v;
      for (int f = 0; f < NF; f++) v[(size_t)f] = k[i - 1].v[(size_t)f] + (k[i].v[(size_t)f] - k[i - 1].v[(size_t)f]) * u;
      return v;
    }
  return k.back().v;
}

// ------------------------------------------------------------------ esqueleto
struct Rig {
  const Skeleton* sk;
  int pelvis, spine, head, thigh[2], shin[2], foot[2], arm[2], fore[2], cape, cape2, tail, item[2];
  double L1, L2, L, ah, z0[2], hip_y;
  bool long_grip;

  Rig(const Skeleton& s, const Json& cfg) : sk(&s) {
    pelvis = s.require("pelvis"); spine = s.require("spine"); head = s.require("head");
    const char* sd[2] = {"l", "r"};
    for (int i = 0; i < 2; i++) {
      thigh[i] = s.require(std::string("thigh_") + sd[i]); shin[i] = s.require(std::string("shin_") + sd[i]);
      foot[i] = s.require(std::string("foot_") + sd[i]); arm[i] = s.require(std::string("arm_") + sd[i]);
      fore[i] = s.require(std::string("forearm_") + sd[i]); item[i] = s.require(std::string("item_") + sd[i]);
    }
    cape = s.index("cape"); cape2 = s.index("cape2"); tail = s.index("hairtail");
    L1 = norm(s.pos[(size_t)shin[0]]); L2 = norm(s.pos[(size_t)foot[0]]); L = L1 + L2;
    auto fk = s.fk(nullptr);
    ah = fk[(size_t)foot[0]].t[1];
    for (int i = 0; i < 2; i++) z0[i] = fk[(size_t)thigh[i]].t[2];
    hip_y = fk[(size_t)pelvis].t[1];
    long_grip = cfg.get_str("grip", "blade") == "long";
  }

  void leg_ik(Pose& p, const std::vector<BoneXf>& fk, int i, double ty, double tz, double foot_deg, Vec const& v, double air) const {
    const BoneXf& pb = fk[(size_t)pelvis];
    V3 hip = mulv(pb.R, sk->pos[(size_t)thigh[i]]) + pb.t;
    const double ap = std::atan2(pb.R.m[2][1], pb.R.m[1][1]);
    tz += z0[i];
    const double dy = ty - hip[1], dz = tz - hip[2];
    const double d = std::fmin(std::fmax(std::hypot(dy, dz), std::fabs(L1 - L2) + 1e-4), (L1 + L2) * 0.9995);
    const double b0 = std::atan2(-dz, -dy);
    const double A = std::acos(std::fmin(1.0, std::fmax(-1.0, (L1 * L1 + d * d - L2 * L2) / (2 * L1 * d))));
    const double a1 = b0 - A;
    const double ky = hip[1] - L1 * std::cos(a1), kz = hip[2] - L1 * std::sin(a1);
    const double a2 = std::atan2(-(tz - kz), -(ty - ky));
    double th = (a1 - ap) * kRadToDeg, kn = (a2 - a1) * kRadToDeg, ft = foot_deg - a2 * kRadToDeg;
    if (air > 0) {
      const double fth = -v[i == 0 ? LTP : RTP], fkn = v[i == 0 ? LKN : RKN];
      th += (fth - th) * air;
      kn += (fkn - kn) * air;
      const double fft = foot_deg * 0.6;   // en el aire el pie cuelga con la tibia
      ft += (fft - ft) * air;
    }
    p.r(thigh[i], th, 0, (i == 0 ? 1 : -1) * v[i == 0 ? LSP_ : RSP_]);
    p.r(shin[i], kn);
    p.r(foot[i], ft);
  }

  // Punto más bajo aproximado (para rodar y caer sin hundirse ni flotar).
  double lowest(const std::vector<BoneXf>& fk) const {
    double m = 1e9;
    auto at = [&](int b, const V3& off, double r) {
      const V3 q = mulv(fk[(size_t)b].R, off) + fk[(size_t)b].t;
      m = std::min(m, q[1] - r);
    };
    at(head, v3(0, 0.30 * L, 0), 0.24 * L);
    at(spine, v3(0, 0.30 * L, 0), 0.17 * L);
    at(pelvis, v3(0, 0, 0), 0.17 * L);
    for (int i = 0; i < 2; i++) {
      at(shin[i], v3(0, 0, 0), 0.09 * L);
      at(foot[i], v3(0, 0, 0), ah);
      at(item[i], v3(0, 0, 0), 0.06 * L);
    }
    return m;
  }

  Pose pose(const Vec& v) const {
    Pose p(sk->size());
    p.o(pelvis, v[HX] * L, v[HY] * L, v[HZ] * L);
    p.r(pelvis, v[PP], v[PYW], v[PR]);
    p.r(spine, v[CP], v[CY], v[CR]);
    p.r(head, v[HP] - 0.55 * v[CP], v[HYW] - 0.6 * v[CY], -0.6 * v[CR]);
    if (v[SQ] != 0) p.o(head, 0, v[SQ] * 0.25 * L, 0);   // estirar/encoger el cuello (sin escalar huesos)
    for (int i = 0; i < 2; i++) {
      const double sg = i == 0 ? 1 : -1;
      const int o = i == 0 ? ASP : BSP;
      p.r(arm[i], -v[(size_t)o], -sg * v[(size_t)o + 2], sg * v[(size_t)o + 1]);
      p.r(fore[i], -v[(size_t)o + 3]);
    }
    if (cape >= 0) p.r(cape, v[CAPE], 0, -0.3 * v[CY]);
    if (cape2 >= 0) p.r(cape2, 0.35 * v[CAPE] + v[CAPE2], 0, 0);
    if (tail >= 0) p.r(tail, v[TAIL], 0, -0.4 * v[CY]);
    auto fk = sk->fk(&p);
    for (int i = 0; i < 2; i++)
      leg_ik(p, fk, i, ah + v[i == 0 ? LY : RY] * L, v[i == 0 ? LZ : RZ] * L, v[i == 0 ? LA : RA], v, v[i == 0 ? LAIR : RAIR]);
    if (v[GND] > 0) {
      fk = sk->fk(&p);
      p.o(pelvis, 0, -lowest(fk) * v[GND], 0);
    }
    return p;
  }

  // Orienta los huesos de objeto: objetivo en ejes de la pelvis (así acompaña volteretas y caídas).
  void hold(Pose& p, double ip, double iy, double ir, double sp, double sy) const {
    for (int i = 0; i < 2; i++) {
      p.has_rot[(size_t)item[i]] = 0;
      p.rot[(size_t)item[i]] = v3(0, 0, 0);
    }
    const auto fk = sk->fk(&p);
    for (int i = 0; i < 2; i++) {
      const M3 want = mul(fk[(size_t)pelvis].R, i == 0 ? euler_deg(v3(sp, sy, 0)) : mul(rot_y(iy * kDegToRad), mul(rot_x(ip * kDegToRad), rot_y(ir * kDegToRad))));
      const M3& pr = fk[(size_t)fore[i]].R;
      M3 q;
      for (int a = 0; a < 3; a++)
        for (int b = 0; b < 3; b++) q.m[a][b] = pr.m[0][a] * want.m[0][b] + pr.m[1][a] * want.m[1][b] + pr.m[2][a] * want.m[2][b];
      const double ry = std::asin(std::max(-1.0, std::min(1.0, -q.m[2][0])));
      const double rx = std::atan2(q.m[2][1], q.m[2][2]), rz = std::atan2(q.m[1][0], q.m[0][0]);
      p.r(item[i], rx * kRadToDeg, ry * kRadToDeg, rz * kRadToDeg);
    }
  }
};

// ------------------------------------------------------------------ clips
Clip make_clip(const Rig& rig, const char* name, int frames, double fps, bool loop, std::function<Vec(double)> f) {
  Clip c;
  c.name = name; c.frames = frames; c.fps = fps; c.loop = loop; c.kind = "idle";
  c.fn = [rig, f, frames, loop](double ph) {
    const double u = loop ? ph - std::floor(ph) : (frames > 1 ? std::min(1.0, std::max(0.0, ph * frames / (frames - 1))) : 0.0);
    const Vec v = f(u);
    Pose p = rig.pose(v);
    rig.hold(p, v[IP], v[IY], v[IR], v[SP2], v[SY2]);
    return p;
  };
  return c;
}
Clip keyed(const Rig& rig, const char* name, int frames, double fps, bool loop, std::vector<Key> keys) {
  return make_clip(rig, name, frames, fps, loop, [keys](double u) { return eval(keys, u); });
}

// Marcha propia (agachado, escudo arriba, empujar): el pie de apoyo retrocede a velocidad constante (sin deslizar).
void steps(Vec& v, double ph, double stride, double lift) {
  for (int i = 0; i < 2; i++) {
    double q = ph + 0.5 * i;
    q -= std::floor(q);
    const double beta = 0.6;
    double z, y = 0;
    if (q < beta) z = stride * (0.5 - q / beta);
    else {
      const double u = (q - beta) / (1 - beta);
      z = stride * (-0.5 + (0.5 - 0.5 * std::cos(kPi * u)));
      y = lift * std::sin(kPi * u);
    }
    v[(size_t)(i == 0 ? LZ : RZ)] = z;
    v[(size_t)(i == 0 ? LY : RY)] = y;
  }
}
double wave(double u) { return std::sin(2 * kPi * u); }

}  // namespace

void add_persona_moves(const Skeleton& sk, const Json& cfg, std::vector<Clip>& out) {
  const Rig rig(sk, cfg);
  const bool lg = rig.long_grip;
  // ---- marchas: las piernas (IK sin deslizamiento) vienen del animador base; torso, brazos, cabeza, capa y
  // objeto se rehacen: balanceo contrario marcado, giro de hombros, rebote de 1 px y capa con arrastre.
  for (Clip& c : out) {
    const std::string n = c.name;
    if (n != "walk" && n != "run" && n != "sprint") continue;
    const int k = n == "walk" ? 0 : (n == "run" ? 1 : 2);
    const double beta = c.beta;
    auto base = c.fn;
    c.fn = [rig, base, k, beta, lg](double ph) {
      static const double A[3] = {23, 50, 66}, BEND0[3] = {10, 72, 82}, BEND1[3] = {20, 22, 22}, LEAN[3] = {5, 15, 27},
                          TW[3] = {10, 15, 18}, BOB[3] = {0.050, 0.070, 0.070}, ABD[3] = {5, 9, 10};
      Pose p = base(ph);
      const double c2 = std::cos(2 * kPi * ph);
      // paso: contacto = torso abajo, paso de piernas = arriba (al correr, en el aire = arriba)
      const double step = std::cos(4 * kPi * (ph - (k == 0 ? beta / 2 : beta / 2 + 0.25)));
      const double bob = BOB[k] * step * rig.L;
      p.o(rig.spine, 0, bob, 0);
      p.r(rig.spine, LEAN[k] + (k == 0 ? -1.0 : 2.5) * step, TW[k] * c2, (k == 0 ? 2.5 : 2.0) * std::sin(2 * kPi * ph));
      p.o(rig.head, 0, 0.25 * BOB[k] * std::cos(4 * kPi * (ph - 0.12 - beta / 2)) * rig.L, 0);
      p.r(rig.head, -LEAN[k] * 0.75 - 1.5 * step, -0.7 * TW[k] * c2, -(k == 0 ? 2.0 : 1.5) * std::sin(2 * kPi * ph));
      for (int i = 0; i < 2; i++) {
        const double sg = i == 0 ? 1 : -1;
        const double q = ph + (i == 0 ? 0.5 : 0.0);             // brazo contrario a la pierna adelantada
        const double w = i == 1 ? 0.72 : 1.0;                    // la mano armada balancea algo menos
        const double fwd = w * A[k] * std::cos(2 * kPi * (q - 0.03)) + (k ? 6 : 2);
        const double bend = BEND0[k] + BEND1[k] * (0.5 + 0.5 * std::cos(2 * kPi * (q - 0.10))) + (i == 1 && k == 0 ? 6 : 0);
        p.r(rig.arm[i], -fwd, -sg * (k ? 6 : 2), sg * ABD[k]);
        p.r(rig.fore[i], -bend);
      }
      const double flap = std::cos(4 * kPi * (ph - beta / 2 - 0.10)), flap2 = std::cos(4 * kPi * (ph - beta / 2 - 0.24));
      static const double CB[3] = {7, 17, 34}, CA[3] = {5, 6, 8}, C2B[3] = {0, -8, -6}, C2A[3] = {9, 13, 15};
      if (rig.cape >= 0) p.r(rig.cape, CB[k] + CA[k] * flap, 0, 3.5 * std::cos(2 * kPi * (ph - 0.15)));
      if (rig.cape2 >= 0) p.r(rig.cape2, C2B[k] + C2A[k] * flap2, 0, 5.0 * std::cos(2 * kPi * (ph - 0.30)));
      if (rig.tail >= 0) p.r(rig.tail, CB[k] * 0.7 + 10 * flap2, 0, 6 * std::cos(2 * kPi * (ph - 0.25)));
      const double ip = lg ? (k == 2 ? 55 : (k == 1 ? 32 : 6)) : (k == 2 ? 108 : (k == 1 ? 122 : 142));
      rig.hold(p, ip + (k ? 7.0 : 6.0) * std::sin(2 * kPi * (ph - 0.12)), -20, 0, 0, 52);
      return p;
    };
  }
  const Vec R = with(ready(), {{IP, lg ? 6.0 : 40.0}});
  const double carry = lg ? 6.0 : 40.0;

  // ---- reposo: respiración de 1 px con cabeza, brazos y capa a destiempo, pies quietos
  for (Clip& c : out) {
    if (c.name != "idle") continue;
    const Clip b = make_clip(rig, "idle", 8, 6, true, [R](double u) {
      Vec v = R;
      auto br = [u](double lag) { return 0.5 - 0.5 * std::cos(2 * kPi * (u - lag)); };
      v[HY] += -0.035 * (1.0 - br(0.0));
      v[SQ] = 0.060 * br(0.10);
      v[CP] += -3.0 * br(0.05); v[HP] += 2.0 * br(0.22);
      v[HX] = 0.022 * wave(u); v[PR] += -1.2 * wave(u); v[CR] += 1.2 * wave(u);
      v[ASA] += 4 * br(0.15); v[BSA] += 4 * br(0.15); v[AEL] += 6 * br(0.25); v[BEL] += 6 * br(0.25);
      v[IP] += 4 * br(0.3);
      v[CAPE] += 5 * br(0.3); v[CAPE2] += 5 * br(0.45); v[TAIL] += 5 * br(0.35);
      return v;
    });
    c.frames = b.frames; c.fps = b.fps; c.fn = b.fn;
  }

  // ---- reposo alternativo: mira a los lados y cambia el peso
  out.push_back(keyed(rig, "idle_alt", 12, 7, true, {
      {0.00, R, SMOOTH},
      {0.12, with(R, {{HYW, 8}, {CY, 3}, {HX, 0.02}}), IN},
      {0.26, with(R, {{HYW, 52}, {CY, 14}, {HX, 0.05}, {HP, -4}, {PR, -2}}), OUT},
      {0.42, with(R, {{HYW, 48}, {CY, 13}, {HX, 0.05}, {HY, -0.015}, {PR, -2}}), SMOOTH},
      {0.58, with(R, {{HYW, -50}, {CY, -13}, {HX, -0.05}, {HP, -3}, {PR, 2}}), SMOOTH},
      {0.76, with(R, {{HYW, -46}, {CY, -12}, {HX, -0.05}, {HY, -0.015}, {PR, 2}}), SMOOTH},
      {1.00, R, BACK}}));

  // ---- salto en cuatro partes (el juego mueve el cuerpo en vertical)
  const Vec crouched = with(R, {{HY, -0.38}, {CP, 36}, {ASP, -52}, {BSP, -48}, {AEL, 35}, {BEL, 35}, {HP, -10}, {SQ, -0.11}, {IP, carry + 40}, {CAPE, 4}, {TAIL, 10}});
  const Vec takeoff = with(R, {{HY, 0.0}, {CP, -4}, {ASP, 105}, {BSP, 95}, {AEL, 25}, {BEL, 30}, {ASA, 14}, {BSA, 14}, {LA, 30}, {RA, 30}, {SQ, 0.13}, {CAPE, -4}, {CAPE2, -8}, {TAIL, -14}, {HP, -12}, {IP, carry - 20}});
  const Vec rising = with(takeoff, {{LAIR, 1}, {RAIR, 1}, {LTP, 70}, {LKN, 100}, {RTP, 5}, {RKN, 45}, {HY, 0.04}, {ASP, 125}, {BSP, 75}, {CP, 4}, {SQ, 0.08}, {CAPE, 16}, {CAPE2, -14}, {TAIL, 12}});
  const Vec apex = with(rising, {{LTP, 82}, {LKN, 115}, {RTP, 42}, {RKN, 100}, {ASP, 70}, {BSP, 55}, {ASA, 38}, {BSA, 34}, {SQ, -0.02}, {CAPE, 34}, {CAPE2, 14}, {TAIL, 20}});
  const Vec falling = with(R, {{LAIR, 1}, {RAIR, 1}, {LTP, 28}, {LKN, 45}, {RTP, 2}, {RKN, 22}, {HY, 0.02}, {CP, 8}, {HP, 8}, {ASP, 40}, {BSP, 35}, {ASA, 72}, {BSA, 66}, {AEL, 30}, {BEL, 30}, {CAPE, 42}, {CAPE2, 16}, {TAIL, 48}, {SQ, 0.05}, {IP, carry + 15}, {SY2, 75}});
  out.push_back(keyed(rig, "jump_start", 3, 14, false, {{0, with(R, {{HY, -0.14}, {CP, 14}, {ASP, -15}, {BSP, -15}}), LIN}, {0.5, crouched, OUT}, {1, takeoff, IN}}));
  out.push_back(keyed(rig, "jump_air", 3, 10, false, {{0, takeoff, LIN}, {0.5, rising, OUT}, {1, apex, SMOOTH}}));
  out.push_back(make_clip(rig, "fall", 4, 10, true, [falling](double u) {
    Vec v = falling;
    v[CAPE] += 9 * wave(2 * u); v[CAPE2] += 16 * wave(2 * u - 0.2); v[TAIL] += 8 * wave(2 * u - 0.2);
    v[ASA] += 7 * wave(u); v[BSA] += 7 * wave(u + 0.25);
    v[LKN] += 8 * wave(u); v[RKN] -= 8 * wave(u);
    return v;
  }));
  out.push_back(keyed(rig, "land", 5, 14, false, {
      {0.00, with(R, {{HY, -0.10}, {CP, 8}, {ASA, 50}, {BSA, 46}, {CAPE, 30}, {TAIL, 30}}), LIN},
      {0.25, with(crouched, {{HY, -0.48}, {CP, 42}, {HP, 6}, {ASP, 34}, {BSP, 28}, {ASA, 44}, {BSA, 40}, {SQ, -0.15}, {CAPE, 24}, {CAPE2, 18}, {TAIL, -14}, {LZ, 0.08}, {RZ, -0.08}}), OUT},
      {0.50, with(crouched, {{HY, -0.30}, {CP, 24}, {ASP, 8}, {BSP, 8}, {SQ, -0.05}, {CAPE, 14}, {CAPE2, -10}, {TAIL, -6}, {LZ, 0.08}, {RZ, -0.08}}), SMOOTH},
      {1.00, R, BACK}}));

  // ---- agachado
  const Vec low = with(R, {{HY, -0.34}, {CP, 30}, {HP, -8}, {LZ, 0.14}, {RZ, -0.16}, {ASP, 18}, {BSP, 10}, {AEL, 45}, {BEL, 40}, {ASA, 10}, {BSA, 10}, {IP, lg ? 20.0 : 85.0}, {CAPE, 8}});
  out.push_back(make_clip(rig, "crouch", 6, 6, true, [low](double u) {
    Vec v = low;
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * u);
    v[HY] += 0.02 * br; v[CP] -= 2 * br; v[SQ] = 0.025 * br; v[HYW] = 6 * wave(u);
    return v;
  }));
  out.push_back(make_clip(rig, "crouch_walk", 8, 10, true, [low](double u) {
    Vec v = low;
    steps(v, u, 0.62, 0.14);
    v[HY] += 0.025 * std::cos(4 * kPi * u); v[CY] = 8 * wave(u + 0.25); v[HX] = 0.03 * wave(u);
    v[ASP] += -16 * wave(u + 0.25); v[BSP] += 14 * wave(u + 0.25); v[CAPE] += 5 * wave(2 * u);
    return v;
  }));

  // ---- voltereta: se lanza, se hace un ovillo, gira y sale de pie
  const Vec tuck = with(R, {{LAIR, 1}, {RAIR, 1}, {LTP, 122}, {LKN, 142}, {RTP, 112}, {RKN, 136}, {CP, 58}, {HP, 46}, {ASP, 68}, {BSP, 56}, {AEL, 108}, {BEL, 104}, {ASA, -4}, {BSA, -4}, {GND, 1}, {IP, 168}, {SY2, 30}, {CAPE, -4}, {CAPE2, -46}, {SQ, -0.10}});
  out.push_back(keyed(rig, "roll", 10, 18, false, {
      {0.00, with(low, {{HY, -0.42}, {CP, 36}, {ASP, -30}, {BSP, -20}, {CAPE, 18}, {SQ, -0.08}}), LIN},
      {0.11, with(low, {{HY, -0.28}, {PP, 46}, {CP, 40}, {HP, 24}, {ASP, 125}, {BSP, 108}, {AEL, 14}, {BEL, 20}, {CAPE, 30}, {CAPE2, 24}, {GND, 0.6}, {LZ, -0.10}, {RZ, -0.34}, {SQ, 0.08}}), IN},
      {0.24, with(tuck, {{PP, 105}, {CAPE, 4}, {CAPE2, -30}, {TAIL, 30}}), LIN},
      {0.38, with(tuck, {{PP, 172}}), LIN},
      {0.52, with(tuck, {{PP, 236}, {TAIL, -20}}), LIN},
      {0.66, with(tuck, {{PP, 300}, {CAPE, 2}, {CAPE2, -34}}), LIN},
      {0.78, with(low, {{PP, 360}, {HY, -0.46}, {CP, 40}, {ASP, 48}, {BSP, 30}, {ASA, 34}, {CAPE, 46}, {CAPE2, 34}, {TAIL, 28}, {GND, 0}, {LZ, 0.26}, {SQ, -0.10}}), OUT},
      {0.90, with(low, {{PP, 360}, {HY, -0.22}, {CP, 20}, {CAPE, 30}, {CAPE2, -12}}), SMOOTH},
      {1.00, with(R, {{PP, 360}}), BACK}}));
  out.back().root_motion.clear();
  for (int f = 0; f < 10; f++) out.back().root_motion.push_back({0.0, py_round_digits(2.2 * curve(SMOOTH, f / 9.0), 3)});

  // ---- trepar a una terraza de 1 m (el juego desplaza al personaje con root_motion)
  out.push_back(keyed(rig, "climb_ledge", 10, 10, false, {
      {0.00, with(R, {{HY, -0.16}, {CP, 8}, {HP, -18}, {ASP, 115}, {BSP, 110}, {AEL, 18}, {BEL, 20}, {IP, 150}}), LIN},
      {0.12, with(R, {{HY, -0.32}, {CP, 16}, {HP, -16}, {ASP, 95}, {BSP, 92}, {AEL, 30}, {BEL, 32}, {IP, 150}}), SMOOTH},
      {0.30, with(R, {{LAIR, 1}, {RAIR, 1}, {LKN, 35}, {RKN, 55}, {CP, 14}, {HP, -8}, {ASP, 62}, {BSP, 60}, {AEL, 78}, {BEL, 80}, {CAPE, -4}, {SQ, 0.08}, {IP, 150}}), OUT},
      {0.48, with(R, {{LAIR, 1}, {RAIR, 1}, {LTP, 10}, {LKN, 45}, {RTP, 70}, {RKN, 100}, {CP, 30}, {ASP, 18}, {BSP, 16}, {AEL, 62}, {BEL, 62}, {CAPE, 10}, {IP, 140}}), SMOOTH},
      {0.64, with(R, {{LAIR, 1}, {LTP, -5}, {LKN, 30}, {RAIR, 1}, {RTP, 108}, {RKN, 115}, {CP, 44}, {HP, -4}, {ASP, 8}, {BSP, 6}, {AEL, 20}, {BEL, 22}, {CAPE, 20}, {IP, 130}}), SMOOTH},
      {0.80, with(low, {{HY, -0.40}, {CP, 34}, {LZ, 0.0}, {RZ, 0.16}, {CAPE, 14}}), SMOOTH},
      {1.00, R, BACK}}));
  {
    static const double up[10] = {0, 0, 0.08, 0.30, 0.55, 0.78, 0.94, 1, 1, 1};
    static const double fw[10] = {0, 0, 0, 0, 0.04, 0.14, 0.27, 0.38, 0.44, 0.45};
    for (int f = 0; f < 10; f++) out.back().root_motion.push_back({up[f], fw[f]});
  }

  // ---- daño y muerte
  const Vec hit = with(R, {{HY, -0.08}, {HZ, -0.10}, {CP, -22}, {CY, -18}, {HP, -26}, {ASP, 30}, {BSP, -22}, {ASA, 42}, {BSA, 36}, {AEL, 55}, {BEL, 50}, {CAPE, -8}, {TAIL, -26}, {LZ, 0.05}, {RZ, -0.18}, {SQ, -0.05}, {IP, carry + 25}});
  out.push_back(keyed(rig, "hurt", 4, 12, false, {{0, R, LIN}, {0.33, hit, OUT}, {0.66, with(hit, {{CP, -10}, {HP, -8}, {CY, -8}, {HY, -0.12}, {TAIL, 18}, {CAPE, 18}}), SMOOTH}, {1, R, SMOOTH}}));
  const Vec lying = with(R, {{PP, -90}, {GND, 1}, {LAIR, 1}, {RAIR, 1}, {LTP, 6}, {LKN, 8}, {RTP, 30}, {RKN, 55}, {CP, -4}, {HP, -6}, {HYW, 30}, {ASP, 28}, {BSP, 6}, {ASA, 38}, {BSA, 30}, {AEL, 40}, {BEL, 30}, {CAPE, -70}, {TAIL, -30}, {IP, 92}, {SP2, -70}, {SY2, 80}});
  out.push_back(keyed(rig, "death", 10, 10, false, {
      {0.00, R, LIN},
      {0.12, hit, OUT},
      {0.32, with(R, {{HY, -0.34}, {CP, 24}, {HP, 24}, {ASP, 12}, {BSP, 8}, {ASA, 14}, {BSA, 14}, {AEL, 20}, {BEL, 20}, {LZ, 0.14}, {RZ, -0.10}, {IP, carry + 60}, {CAPE, 12}}), SMOOTH},
      {0.50, with(R, {{HY, -0.42}, {PP, -22}, {CP, 4}, {HP, -14}, {ASA, 40}, {BSA, 36}, {AEL, 35}, {BEL, 35}, {LZ, 0.22}, {RZ, 0.04}, {GND, 0.5}, {IP, 100}, {CAPE, -20}}), IN},
      {0.72, with(lying, {{PP, -96}, {LTP, 40}, {LKN, 50}, {RTP, 55}, {HP, -20}, {ASA, 66}, {BSA, 50}}), IN},
      {0.84, with(lying, {{PP, -84}, {HP, 4}, {LTP, 20}}), OUT},
      {1.00, lying, SMOOTH}}));

  // ---- empujar, recoger, interactuar
  const Vec shove = with(R, {{HY, -0.16}, {HZ, 0.06}, {CP, 32}, {HP, -14}, {ASP, 62}, {BSP, 60}, {AEL, 22}, {BEL, 26}, {ASA, 6}, {BSA, 6}, {IP, lg ? 20.0 : 130.0}, {SY2, 20}, {CAPE, 4}});
  out.push_back(make_clip(rig, "push", 8, 8, true, [shove](double u) {
    Vec v = shove;
    steps(v, u, 0.56, 0.10);
    v[HY] += 0.03 * std::cos(4 * kPi * u); v[CP] += 4 * std::sin(4 * kPi * u); v[AEL] += 10 * std::sin(4 * kPi * u); v[BEL] += 10 * std::sin(4 * kPi * u);
    return v;
  }));
  out.push_back(keyed(rig, "pick_up", 7, 10, false, {
      {0.00, R, LIN},
      {0.34, with(low, {{HY, -0.42}, {CP, 48}, {HP, 4}, {BSP, 52}, {BEL, 10}, {ASP, -10}, {ASA, 20}, {IP, 150}, {TAIL, 14}}), SMOOTH},
      {0.52, with(low, {{HY, -0.45}, {CP, 52}, {HP, 6}, {BSP, 40}, {BEL, 24}, {ASP, -14}, {ASA, 22}, {IP, 160}}), OUT},
      {0.78, with(R, {{HY, -0.14}, {CP, 14}, {BSP, 34}, {BEL, 80}}), SMOOTH},
      {1.00, R, BACK}}));
  out.back().events.push_back({3, "pick", ""});
  out.push_back(keyed(rig, "interact", 6, 10, false, {
      {0.00, R, LIN},
      {0.20, with(R, {{BSP, -14}, {BEL, 62}, {CY, -8}}), SMOOTH},
      {0.50, with(R, {{BSP, 82}, {BEL, 12}, {CY, 14}, {CP, 9}, {HZ, 0.04}, {IP, 120}}), OUT},
      {0.70, with(R, {{BSP, 72}, {BEL, 30}, {CY, 10}, {CP, 7}, {IP, 110}}), SMOOTH},
      {1.00, R, SMOOTH}}));
  out.back().events.push_back({3, "use", ""});

  // ---- espada: combo de dos tajos y golpe pesado
  const Vec guard = with(R, {{HY, -0.10}, {LZ, 0.24}, {RZ, -0.22}, {CP, 8}, {CY, -8}, {BSP, 34}, {BEL, 55}, {BSA, 14}, {ASP, 24}, {AEL, 55}, {ASA, 16}, {IP, 40}, {SY2, 40}});
  const Vec coil = with(guard, {{HY, -0.17}, {CY, -22}, {CP, 16}, {BSP, 16}, {BSA, 30}, {BEL, 75}, {IP, 70}, {IY, -60}, {HZ, -0.03}});
  const Vec wind1 = with(guard, {{CY, -50}, {CP, -8}, {HY, -0.08}, {BSP, 112}, {BSA, 74}, {BSY, -24}, {BEL, 62}, {IP, -6}, {IY, -78}, {ASP, 66}, {AEL, 36}, {ASA, 8}, {HZ, -0.10}, {LZ, 0.18}, {CAPE, -4}, {CAPE2, -8}});
  const Vec strike1 = with(guard, {{CY, 42}, {CP, 28}, {HY, -0.26}, {HZ, 0.16}, {LZ, 0.46}, {RZ, -0.30}, {BSP, 72}, {BSA, 6}, {BSY, 38}, {BEL, 4}, {IP, 96}, {IY, 22}, {ASP, -44}, {ASA, 44}, {AEL, 25}, {CAPE, 38}, {CAPE2, -16}, {TAIL, 28}});
  const Vec follow1 = with(strike1, {{CY, 52}, {BSP, 34}, {BSY, 56}, {BEL, 20}, {IP, 132}, {IY, 62}, {CAPE, 30}, {CAPE2, 30}, {TAIL, -12}});
  out.push_back(keyed(rig, "attack_slash1", 9, 18, false, {
      {0.000, guard, LIN}, {0.125, coil, SMOOTH}, {0.250, with(wind1, {{BSP, 100}, {IP, 10}}), OUT}, {0.375, wind1, OUT},
      {0.500, strike1, IN}, {0.625, with(strike1, {{CY, 46}, {IY, 34}, {IP, 104}, {CAPE2, 4}}), OUT},
      {0.750, follow1, OUT}, {0.875, with(follow1, {{CY, 30}, {HY, -0.18}, {BSP, 34}, {CAPE, 8}, {CAPE2, 8}, {TAIL, 6}}), SMOOTH}, {1.000, guard, SMOOTH}}));
  out.back().smear = {4};
  out.back().events.push_back({4, "hit", ""});
  const Vec wind2 = with(guard, {{CY, 54}, {CP, 6}, {HY, -0.14}, {BSP, 66}, {BSY, 72}, {BEL, 82}, {IP, 64}, {IY, 118}, {ASP, -10}, {ASA, 34}, {CAPE, 8}});
  const Vec strike2 = with(guard, {{CY, -40}, {CP, 20}, {HY, -0.24}, {HZ, 0.14}, {LZ, 0.44}, {RZ, -0.28}, {BSP, 88}, {BSA, 56}, {BSY, -16}, {BEL, 2}, {IP, 90}, {IY, -54}, {ASP, 46}, {AEL, 30}, {ASA, 34}, {CAPE, 36}, {CAPE2, -14}, {TAIL, -24}});
  const Vec follow2 = with(strike2, {{CY, -54}, {BSP, 66}, {BSA, 80}, {BEL, 34}, {IP, 56}, {IY, -122}, {CAPE2, 30}, {TAIL, 14}});
  out.push_back(keyed(rig, "attack_slash2", 9, 18, false, {
      {0.000, follow1, LIN}, {0.125, with(wind2, {{BSP, 36}, {IP, 118}, {CY, 30}}), SMOOTH}, {0.250, with(wind2, {{CY, 46}}), OUT}, {0.375, wind2, OUT},
      {0.500, strike2, IN}, {0.625, with(strike2, {{CY, -44}, {IY, -68}, {CAPE2, 4}}), OUT},
      {0.750, follow2, OUT}, {0.875, with(follow2, {{CY, -30}, {HY, -0.17}, {CAPE, 8}, {CAPE2, 6}}), SMOOTH}, {1.000, guard, SMOOTH}}));
  out.back().smear = {4};
  out.back().events.push_back({4, "hit", ""});
  const Vec over = with(guard, {{CP, -20}, {HY, -0.02}, {HZ, -0.06}, {BSP, 164}, {ASP, 152}, {BSA, 10}, {ASA, 2}, {ASY, 20}, {BSY, 6}, {BEL, 36}, {AEL, 46}, {IP, -28}, {HP, -10}, {CY, -6}, {CAPE, -6}, {CAPE2, -10}, {SQ, 0.11}});
  const Vec smash = with(guard, {{CP, 48}, {HY, -0.42}, {HZ, 0.16}, {LZ, 0.48}, {RZ, -0.30}, {BSP, 54}, {ASP, 50}, {BSY, 22}, {ASY, 30}, {ASA, 0}, {BSA, 0}, {BEL, 8}, {AEL, 24}, {IP, 120}, {IY, -58}, {HP, 8}, {CY, 6}, {CAPE, 28}, {CAPE2, -6}, {TAIL, 36}, {SQ, -0.13}});
  out.push_back(keyed(rig, "attack_heavy", 12, 15, false, {
      {0.000, guard, LIN}, {0.091, with(guard, {{HY, -0.28}, {CP, 30}, {BSP, 16}, {ASP, 20}, {BSY, 25}, {ASY, 25}, {SQ, -0.08}, {IP, 110}}), SMOOTH},
      {0.182, with(guard, {{HY, -0.14}, {CP, 0}, {BSP, 100}, {ASP, 92}, {BEL, 60}, {AEL, 66}, {IP, 20}}), IN},
      {0.273, over, OUT}, {0.364, with(over, {{BSP, 170}, {IP, -52}, {CP, -26}}), OUT}, {0.455, with(over, {{BSP, 172}, {IP, -60}, {CP, -27}, {HY, -0.04}}), LIN},
      {0.545, smash, IN}, {0.636, with(smash, {{HY, -0.46}, {CP, 52}, {IP, 128}, {CAPE, 16}, {CAPE2, 30}, {TAIL, -18}}), OUT},
      {0.727, with(smash, {{HY, -0.43}, {IP, 126}, {CAPE, 8}, {CAPE2, 14}, {TAIL, 6}, {SQ, -0.08}}), LIN},
      {0.818, with(smash, {{HY, -0.34}, {CP, 34}, {CAPE, 6}, {SQ, -0.03}}), SMOOTH},
      {0.909, with(guard, {{HY, -0.16}, {CP, 18}, {BSP, 40}, {IP, 78}}), SMOOTH}, {1.000, guard, SMOOTH}}));
  out.back().smear = {6};
  out.back().events.push_back({6, "hit", ""});

  // ---- bloqueo con escudo
  const Vec shield = with(guard, {{HY, -0.18}, {CP, 16}, {CY, -14}, {HP, -4}, {ASP, 62}, {ASA, 2}, {ASY, 30}, {AEL, 72}, {SP2, 2}, {SY2, -6}, {BSP, -8}, {BSA, 22}, {BEL, 70}, {IP, lg ? 30.0 : 105.0}, {LZ, 0.24}, {RZ, -0.24}});
  out.push_back(make_clip(rig, "block", 4, 6, true, [shield](double u) {
    Vec v = shield;
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * u);
    v[HY] += 0.018 * br; v[ASP] -= 3 * br; v[SQ] = 0.02 * br;
    return v;
  }));
  out.push_back(make_clip(rig, "block_walk", 8, 9, true, [shield](double u) {
    Vec v = shield;
    steps(v, u, 0.48, 0.11);
    v[HY] += 0.022 * std::cos(4 * kPi * u); v[BSP] += 8 * wave(u);
    return v;
  }));

  // ---- herramientas: pico (de arriba abajo), hacha (lateral), genérica
  const Vec stance = with(R, {{HY, -0.12}, {LZ, 0.22}, {RZ, -0.18}, {CP, 10}});
  const Vec pick_up_ = with(stance, {{CP, -16}, {HY, -0.02}, {HZ, -0.05}, {BSP, 150}, {ASP, 140}, {BSY, 6}, {ASY, 24}, {BSA, 16}, {BEL, 46}, {AEL, 55}, {IP, -22}, {HP, -8}, {SQ, 0.09}, {CAPE, -4}, {CAPE2, -10}});
  const Vec pick_dn = with(stance, {{CP, 44}, {HY, -0.36}, {HZ, 0.10}, {LZ, 0.32}, {BSP, 52}, {ASP, 46}, {BSY, 18}, {ASY, 34}, {BEL, 12}, {AEL, 28}, {IP, 132}, {HP, 6}, {SQ, -0.10}, {CAPE, 34}, {CAPE2, -8}, {TAIL, 24}});
  const Vec pick_mid = with(stance, {{CP, 12}, {BSP, 76}, {ASP, 68}, {BEL, 46}, {AEL, 56}, {BSY, 14}, {ASY, 30}, {IP, 64}});
  out.push_back(keyed(rig, "use_pickaxe", 10, 13, true, {
      {0.000, pick_mid, LIN},
      {0.111, with(pick_up_, {{BSP, 108}, {ASP, 100}, {IP, 22}, {CP, 0}}), IN}, {0.222, pick_up_, OUT},
      {0.333, with(pick_up_, {{IP, -44}, {BSP, 158}, {CP, -20}}), OUT}, {0.444, with(pick_up_, {{IP, -48}, {BSP, 160}, {CP, -20}, {HY, -0.04}}), LIN},
      {0.556, pick_dn, IN}, {0.667, with(pick_dn, {{IP, 118}, {CP, 36}, {HY, -0.30}, {CAPE, 16}, {CAPE2, 30}, {TAIL, -12}}), OUT},
      {0.778, with(pick_dn, {{IP, 128}, {HY, -0.33}, {CAPE, 6}, {CAPE2, 10}, {SQ, -0.06}}), SMOOTH},
      {0.889, with(pick_mid, {{CP, 28}, {HY, -0.22}, {IP, 108}, {BSP, 60}}), SMOOTH},
      {1.000, pick_mid, SMOOTH}}));
  out.back().events.push_back({5, "hit", ""});
  const Vec chop_w = with(stance, {{CY, -50}, {CP, -2}, {HY, -0.08}, {BSP, 86}, {BSA, 68}, {BSY, -20}, {BEL, 54}, {ASP, 76}, {ASY, 46}, {AEL, 52}, {IP, 24}, {IY, -88}, {CAPE, -4}, {HZ, -0.08}, {SQ, 0.04}});
  const Vec chop_s = with(stance, {{CY, 40}, {CP, 28}, {HY, -0.26}, {HZ, 0.12}, {LZ, 0.36}, {BSP, 66}, {BSA, 0}, {BSY, 38}, {BEL, 6}, {ASP, 44}, {ASY, 6}, {AEL, 20}, {IP, 96}, {IY, 24}, {CAPE, 32}, {CAPE2, -12}, {TAIL, 28}, {SQ, -0.06}});
  const Vec chop_m = with(chop_w, {{CY, -14}, {IY, -30}, {BSP, 52}, {BSA, 30}, {IP, 60}, {HY, -0.14}, {CP, 10}});
  out.push_back(keyed(rig, "use_axe", 10, 13, true, {
      {0.000, chop_m, LIN}, {0.111, with(chop_w, {{CY, -36}, {BSP, 70}}), SMOOTH}, {0.222, chop_w, OUT},
      {0.333, with(chop_w, {{CY, -58}, {IY, -104}, {CP, -6}}), OUT}, {0.444, with(chop_w, {{CY, -60}, {IY, -108}, {CP, -6}, {HY, -0.11}}), LIN},
      {0.556, chop_s, IN}, {0.667, with(chop_s, {{CY, 46}, {IY, 38}, {CAPE, 14}, {CAPE2, 28}, {TAIL, -14}}), OUT},
      {0.778, with(chop_s, {{CY, 40}, {IY, 30}, {CAPE, 6}, {CAPE2, 8}}), SMOOTH},
      {0.889, with(chop_s, {{CY, 14}, {HY, -0.18}, {CP, 16}, {IP, 80}, {IY, -6}}), SMOOTH},
      {1.000, chop_m, SMOOTH}}));
  out.back().smear = {5};
  out.back().events.push_back({5, "hit", ""});
  const Vec tool_up = with(stance, {{BSP, 82}, {BEL, 88}, {BSA, 12}, {IP, -18}, {CY, -10}, {CP, 6}, {ASP, 30}, {AEL, 50}});
  const Vec tool_dn = with(stance, {{BSP, 46}, {BEL, 26}, {IP, 108}, {CY, 10}, {CP, 24}, {HY, -0.17}, {ASP, 24}, {AEL, 55}, {TAIL, 12}});
  out.push_back(keyed(rig, "use_tool", 8, 10, true, {
      {0.000, with(tool_dn, {{BSP, 56}, {IP, 70}, {BEL, 50}}), LIN}, {0.375, tool_up, OUT}, {0.500, with(tool_up, {{IP, -28}}), LIN},
      {0.625, tool_dn, IN}, {0.750, with(tool_dn, {{IP, 98}, {BEL, 34}, {CP, 20}}), OUT}, {1.000, with(tool_dn, {{BSP, 56}, {IP, 70}, {BEL, 50}}), SMOOTH}}));
  out.back().events.push_back({5, "hit", ""});
}

}  // namespace pm
