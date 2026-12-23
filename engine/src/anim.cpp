// © 2026 Byleem Codex.
#include "anim.hpp"
#include "fauna_granja.hpp"
#include "fauna_corral.hpp"
#include "persona_moves.hpp"
#include "fauna_peces.hpp"
#include <algorithm>
#include <cmath>

namespace pm {

Pose Clip::pose_at_frame(int frame) const {
  if (!fixed.empty()) return fixed[(size_t)std::min(std::max(frame, 0), (int)fixed.size() - 1)];
  return fn((double)frame / (double)frames);
}
Pose Clip::pose_at_phase(double phase) const {
  if (!fixed.empty()) {
    int f = (int)std::floor(phase * frames);
    return fixed[(size_t)std::min(std::max(f, 0), (int)fixed.size() - 1)];
  }
  return fn(phase);
}

// ---------------------------------------------------------------- marcha
static double ease(double u) { return 0.5 - 0.5 * std::cos(kPi * u); }
static double smooth01(double x) {
  x = std::fmin(1.0, std::fmax(0.0, x));
  return x * x * (3 - 2 * x);
}

double Gait::hip_y(double phi) const {
  double k = 0.5 - 0.5 * std::cos(4 * kPi * (phi - beta / 2));
  return y_ref + bounce * y_amp * k;
}

// Desplazamiento del tobillo al girar el pie `ang` grados alrededor del talón (ang<0) o del metatarso (ang>0).
void Gait::pivot_shift(double ang, double& dz, double& dy) const {
  if (ang == 0.0 || piv_y == 0.0) { dz = 0.0; dy = 0.0; return; }
  double a = ang * kDegToRad;
  double c = std::cos(a), s = std::sin(a);
  double vz = ang < 0 ? heel_d : -ball;
  double vy = piv_y;
  dz = vz * (c - 1) + vy * s;
  dy = -vz * s + vy * (c - 1);
}

void Gait::foot(double phi, double ah, double& z, double& y, double& ang) const {
  phi = py_mod1(phi);
  const double b = beta, S = stride;
  if (phi < b) {   // apoyo: el pie retrocede a la velocidad del cuerpo -> sin deslizamiento
    double q = phi / b;
    ang = 0.0;
    if (ht > 0) {
      if (q < 0.22) ang = -heel * (1 - smooth01(q / 0.22));
      else if (q > 0.62) ang = toe * smooth01((q - 0.62) / 0.38);
    }
    double dz, dy;
    pivot_shift(ang, dz, dy);
    z = b * S / 2 - S * phi + dz;
    y = ah + dy;
    return;
  }
  double u = (phi - b) / (1 - b);
  z = -b * S / 2 + b * S * ease(u);
  y = ah + lift * std::sin(kPi * u);
  ang = toe * (1 - smooth01(u / 0.4)) - heel * smooth01((u - 0.5) / 0.5);
  if (ht > 0) {
    double dz, dy;
    pivot_shift(ang, dz, dy);
    z = z + dz;
    y = y + dy;
  }
}

static void fit_stride(Gait& g, double L, double ah, double margin) {
  for (int it = 0; it < 80; it++) {
    bool ok = true;
    for (int i = 0; i <= 40; i++) {
      double phi = g.beta * i / 40;
      double z, y, a;
      g.foot(phi, ah, z, y, a);
      if (py_hypot(z, g.hip_y(phi) - y) > margin * L) { ok = false; break; }
    }
    if (ok) return;
    g.stride *= 0.97;
  }
}

static Gait make_gait(const GaitSpec& s, double L, double ah, double upp, double b, double sf, double amp_mul,
                      double ball = 0.0, double heel_d = 0.0, double piv_y = 0.0) {
  Gait g;
  g.beta = s.beta;
  g.stride = s.stride_k * L * sf;
  g.lift = std::fmax(s.lift_k * L, s.lift_min * upp);
  g.y_ref = ah + s.yref_k * L;
  double amp = std::fmax(s.amp_k * L * b, s.amp_min * upp);
  g.y_amp = (std::isinf(s.amp_max_k) ? amp : std::fmin(amp, s.amp_max_k * L)) * amp_mul;
  g.bounce = s.bounce;
  g.heel = s.heel; g.toe = s.toe; g.ht = s.ht;
  g.ball = ball; g.heel_d = heel_d; g.piv_y = piv_y;
  fit_stride(g, L, ah, s.margin);
  return g;
}

static void override_spec(GaitSpec& s, const Json* j) {
  if (!j || !j->is_object()) return;
  s.beta = j->get_num("beta", s.beta);
  s.stride_k = j->get_num("stride_k", s.stride_k);
  s.lift_k = j->get_num("lift_k", s.lift_k);
  s.lift_min = j->get_num("lift_min", s.lift_min);
  s.yref_k = j->get_num("yref_k", s.yref_k);
  s.amp_k = j->get_num("amp_k", s.amp_k);
  s.amp_min = j->get_num("amp_min", s.amp_min);
  if (const Json* m = j->find("amp_max_k")) s.amp_max_k = m->is_null() ? kInf : m->num();
  s.margin = j->get_num("margin", s.margin);
  s.bounce = (int)j->get_num("bounce", s.bounce);
  s.heel = j->get_num("heel", s.heel);
  s.toe = j->get_num("toe", s.toe);
  s.ht = j->get_num("ht", s.ht);
}

// ---------------------------------------------------------------- pierna (IK de 2 huesos)
struct Leg {
  int upper, lower, foot;
  double phase, bend;
  std::string name;
  double L1, L2, z0;
  const Skeleton* skel;

  Leg(const Skeleton& sk, int up, int lo, int ft, double ph, double bd, const std::string& nm)
      : upper(up), lower(lo), foot(ft), phase(ph), bend(bd), name(nm), skel(&sk) {
    L1 = norm(sk.pos[(size_t)lo]);
    L2 = norm(sk.pos[(size_t)ft]);
    z0 = sk.fk(nullptr)[(size_t)up].t[2];
    if (sk.parent[(size_t)up] < 0) throw Error(E_ASSET, "la pierna '" + sk.names[(size_t)up] + "' no tiene hueso padre");
  }

  double solve(Pose& pose, const std::vector<BoneXf>& fk, double ty, double tz, double foot_deg) const {
    const BoneXf& pb = fk[(size_t)skel->parent[(size_t)upper]];
    V3 hip = mulv(pb.R, skel->pos[(size_t)upper]) + pb.t;
    double ap = std::atan2(pb.R.m[2][1], pb.R.m[1][1]);
    tz = tz + z0;
    double dy = ty - hip[1], dz = tz - hip[2];
    double d_real = py_hypot(dy, dz);
    double d = std::fmin(std::fmax(d_real, std::fabs(L1 - L2) + 1e-4), (L1 + L2) * 0.9995);
    double b0 = std::atan2(-dz, -dy);
    double cosA = (py_pow2(L1) + py_pow2(d) - py_pow2(L2)) / (2 * L1 * d);
    double A = std::acos(std::fmin(1.0, std::fmax(-1.0, cosA)));
    double a1 = b0 - bend * A;
    double ky = hip[1] - L1 * std::cos(a1), kz = hip[2] - L1 * std::sin(a1);
    double a2 = std::atan2(-(tz - kz), -(ty - ky));
    pose.r(upper, (a1 - ap) * kRadToDeg);
    pose.r(lower, (a2 - a1) * kRadToDeg);
    pose.r(foot, foot_deg - a2 * kRadToDeg);
    return std::fabs(d_real - d);
  }
};

static std::vector<ClipEvent> foot_events(const std::vector<const Leg*>& legs, int frames) {
  std::vector<ClipEvent> ev;
  for (const Leg* lg : legs) {
    int f = (int)py_imod(py_round_int(lg->phase * frames), frames);
    ev.push_back({f, "footstep", lg->name});
  }
  std::stable_sort(ev.begin(), ev.end(), [](const ClipEvent& a, const ClipEvent& b) { return a.frame < b.frame; });
  return ev;
}

static int bone_of(const Skeleton& sk, const Json& cfg, const char* key) { return sk.require(cfg.get(key).str()); }
static int bone_opt(const Skeleton& sk, const Json& cfg, const char* key) {
  const Json* j = cfg.find(key);
  if (!j || j->is_null()) return -1;
  return sk.require(j->str());
}

static int frames_of(const std::map<std::string, int>& m, const char* k, int dflt) {
  auto it = m.find(k);
  int n = it == m.end() ? dflt : it->second;
  if (n < 1 || n > 4096) throw Error(E_ARG, std::string("número de frames inválido para '") + k + "'");
  return n;
}

// ================================================================ bípedo
class Biped : public Animator {
 public:
  Biped(const Asset& a, double upp, const Json* cfg = nullptr) : Animator(a, upp, cfg) {
    const Json& c = cfg_;
    pelvis_ = bone_of(skel_, c, "pelvis");
    chest_ = bone_of(skel_, c, "chest");
    head_ = bone_of(skel_, c, "head");
    build_ = c.get_num("build", 1.0);
    foot_k_ = c.get_num("foot", 1.0);
    const Json& lj = c.get("legs");
    for (size_t i = 0; i < lj.size(); i++) {
      const Json& lg = lj.at(i);
      legs_.push_back(Leg(skel_, skel_.require(lg.get("upper").str()), skel_.require(lg.get("lower").str()),
                          skel_.require(lg.get("foot").str()), 0.5 * (double)(i % 2), lg.get_num("bend", 1.0),
                          lg.get_str("side", std::to_string(i))));
    }
    if (legs_.empty()) throw Error(E_ASSET, "el animador 'biped' necesita al menos una pierna");
    if (const Json* aj = c.find("arms"))
      for (size_t i = 0; i < aj->size(); i++) {
        const Json& a_ = aj->at(i);
        arms_.push_back({skel_.require(a_.get("upper").str()), skel_.require(a_.get("lower").str()), a_.get("side").str(), a_.get_num("swing", 1.0)});
      }
    if (const Json* cj = c.find("cloth"))
      for (size_t i = 0; i < cj->size(); i++) {
        const Json& e = cj->at(i);
        cloth_.push_back({skel_.require(e.get("bone").str()), e.get_num("amp", 5.0), e.get_num("lag", 0.1)});
      }
    auto fk = skel_.fk(nullptr);
    ah_ = fk[(size_t)legs_[0].foot].t[1];
    L_ = legs_[0].L1 + legs_[0].L2;
    hip_rest_ = fk[(size_t)pelvis_].t[1];
    hipw_ = std::fabs(fk[(size_t)legs_[0].upper].t[0]);
    double leg_ratio = L_ / asset_.fit;
    sf_ = std::fmin(1.25, std::fmax(0.7, leg_ratio / 0.21)) / std::sqrt(build_);
    // marchas (datos): valores por defecto de la referencia, sobreescribibles desde animator.gaits
    const double bob = 0.6 + 0.4 * build_;
    GaitSpec walk{0.6, 1.6, 0.17, 1.4, 0.975, 0.05, 1.0, kInf, 0.985, -1, 10.0, 18.0, 1.0};
    GaitSpec run{0.30, 2.8, 0.35, 2.0, 0.74, 0.12, 1.0, 0.22, 0.985, +1, 8.0, 18.0, 1.0};
    const Json* g = c.find("gaits");
    if (g) { override_spec(walk, g->find("walk")); override_spec(run, g->find("run")); }
    gait_[0] = make_gait(walk, L_, ah_, upp_, build_, sf_, bob, 0.07 * foot_k_, 0.038 * foot_k_, ah_);
    gait_[1] = make_gait(run, L_, ah_, upp_, build_, sf_, 0.8 + 0.2 * build_, 0.07 * foot_k_, 0.038 * foot_k_, ah_);
    GaitSpec sprint{0.24, 3.4, 0.45, 2.4, 0.70, 0.10, 1.0, 0.20, 0.985, +1, 8.0, 25.0, 1.0};
    gait_[2] = make_gait(sprint, L_, ah_, upp_, build_, sf_, 0.8 + 0.2 * build_, 0.07 * foot_k_, 0.038 * foot_k_, ah_);
  }

  Pose idle_pose(double phi) const {
    Pose p(skel_.size());
    double br = 0.5 - 0.5 * std::cos(2 * kPi * phi);
    double brl = 0.5 - 0.5 * std::cos(2 * kPi * (phi - 0.12));
    double sway = std::sin(2 * kPi * phi);
    p.o(pelvis_, 0.18 * hipw_ * sway);
    p.o(chest_, 0.0, 1.0 * upp_ * br - 0.5 * upp_);
    p.o(head_, 0.0, 0.5 * upp_ * (brl - br));
    p.r(head_, 1.5 * (brl - 0.5), 0.0, -1.0 * sway);
    p.r(chest_, 0.8 * br, 0.0, 0.8 * sway);
    for (const Cloth& cl : cloth_) p.r(cl.bone, cl.amp * 0.25 * std::sin(2 * kPi * (phi - cl.lag)), 0.0, 0.0);
    for (const Arm& a : arms_) {
      double sgn = a.side == "l" ? 1 : -1;
      p.r(a.upper, 2.5 * brl, 0.0, sgn * (2.0 + 2.5 * brl));
      p.r(a.lower, -5 - 4.0 * brl);
    }
    return p;
  }

  Pose gait_pose(int kind, double phi) const {
    const Gait& g = gait_[kind];
    const bool sprint = kind == 2;
    const bool run = kind == 1 || sprint;
    Pose p(skel_.size());
    double hy = g.hip_y(phi);
    double c1 = std::cos(2 * kPi * (phi - g.beta / 2));
    p.o(pelvis_, (run ? 0.12 : 0.25) * hipw_ * c1, hy - hip_rest_);
    double lean = sprint ? 25.0 : (run ? 14.0 : 2.5);
    double twist = sprint ? 15.0 : (run ? 12.0 : 6.0);
    double c2 = std::cos(2 * kPi * phi);
    p.r(pelvis_, 0.0, -0.4 * twist * c2, -(run ? 1.5 : 2.5) * c1);
    p.r(chest_, lean + (run ? 2.5 : 0.8) * std::cos(4 * kPi * (phi - g.beta / 2)) * (run ? 1 : -1), twist * c2,
        (run ? 2.0 : 2.5) * c1);
    p.r(head_, -lean * 0.8, -0.6 * twist * c2, -(run ? 1.0 : 1.5) * c1);
    for (const Cloth& cl : cloth_) {
      const double w = std::cos(4 * kPi * (phi - g.beta / 2 - cl.lag));
      p.r(cl.bone, cl.amp * (run ? 1.3 + 0.5 * w : 0.35 + 0.45 * w), 0.0, cl.amp * 0.4 * std::cos(2 * kPi * (phi - cl.lag)));
    }
    double A = sprint ? 78.0 : (run ? 62.0 : 32.0);
    double b0 = sprint ? 92.0 : (run ? 80.0 : 12.0), b1 = 20.0;
    double lag = 0.09;
    for (const Arm& a : arms_) {
      const Leg* opp = nullptr;
      for (const Leg& lg : legs_) if (lg.name != a.side) { opp = &lg; break; }
      if (!opp) throw Error(E_ASSET, "brazo '" + a.side + "': no hay pierna opuesta");
      double ph = py_mod1(phi + opp->phase);
      double fwd = A * std::cos(2 * kPi * (ph - lag * 0.4));
      double bend = b0 + b1 * (0.5 + 0.5 * std::cos(2 * kPi * (ph - lag)));
      p.r(a.upper, -(fwd + (run ? 6.0 : 0.0)) * a.swing, 0.0, (a.side == "l" ? 1 : -1) * (run ? 10 : 5));
      p.r(a.lower, -bend * a.swing);
    }
    auto fk = skel_.fk(&p);
    for (const Leg& lg : legs_) {
      double z, y, ang;
      g.foot(py_mod1(phi + lg.phase), ah_, z, y, ang);
      lg.solve(p, fk, y, z, ang);
    }
    return p;
  }

  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    const int fr_idle = frames_of(frames, "idle", 4), fr_walk = frames_of(frames, "walk", 8), fr_run = frames_of(frames, "run", 8);
    std::vector<Clip> out;
    Clip idle;
    idle.name = "idle"; idle.frames = fr_idle; idle.fps = 4; idle.loop = true; idle.kind = "idle";
    idle.fn = [this](double ph) { return idle_pose(ph); };
    out.push_back(idle);
    std::vector<const Leg*> lp;
    for (const Leg& l : legs_) lp.push_back(&l);
    for (int k = 0; k < 2; k++) {
      Clip c;
      const int fr = k == 0 ? fr_walk : fr_run;
      const double fps = k == 0 ? 10 : 14;
      c.name = k == 0 ? "walk" : "run"; c.frames = fr; c.fps = fps; c.loop = true; c.kind = "gait";
      c.fn = [this, k](double ph) { return gait_pose(k, ph); };
      c.events = foot_events(lp, fr);
      c.has_speed = true;
      c.stride = gait_[k].stride;
      c.beta = gait_[k].beta;
      c.speed = gait_[k].stride * fps / fr;
      out.push_back(c);
    }
    if (cfg_.get_str("moves", "") == "full") {
      Clip c;
      const int fr = frames_of(frames, "sprint", 8);
      c.name = "sprint"; c.frames = fr; c.fps = 16; c.loop = true; c.kind = "gait";
      c.fn = [this](double ph) { return gait_pose(2, ph); };
      c.events = foot_events(lp, fr);
      c.has_speed = true;
      c.stride = gait_[2].stride;
      c.beta = gait_[2].beta;
      c.speed = gait_[2].stride * 16 / fr;
      out.push_back(c);
      add_persona_moves(skel_, cfg_, out);
    }
    return out;
  }

 private:
  struct Arm { int upper, lower; std::string side; double swing; };   // swing < 1: brazo que sujeta algo largo
  struct Cloth { int bone; double amp, lag; };
  std::vector<Cloth> cloth_;
  int pelvis_, chest_, head_;
  double build_, foot_k_ = 1.0, hipw_ = 0.0, ah_, L_, hip_rest_, sf_;
  std::vector<Leg> legs_;
  std::vector<Arm> arms_;
  Gait gait_[3];
};

// ================================================================ cuadrúpedo
class Quadruped : public Animator {
 public:
  Quadruped(const Asset& a, double upp, const Json* cfg = nullptr) : Animator(a, upp, cfg) {
    const Json& c = cfg_;
    body_ = bone_of(skel_, c, "body");
    head_ = bone_opt(skel_, c, "head");
    neck_ = bone_opt(skel_, c, "neck");
    tail_ = bone_opt(skel_, c, "tail");
    tail2_ = bone_opt(skel_, c, "tail2");
    build_ = c.get_num("build", 1.0);
    auto fk = skel_.fk(nullptr);
    const Json& lj = c.get("legs");
    for (size_t k = 0; k < lj.size(); k++) {
      const Json& lg = lj.at(k);
      const std::string n = lg.get("name").str();
      double wp, rp;
      if (n == "lf") { wp = 0.0; rp = 0.0; }
      else if (n == "rh") { wp = 0.9; rp = 0.0; }
      else if (n == "rf") { wp = 0.5; rp = 0.5; }
      else if (n == "lh") { wp = 0.4; rp = 0.5; }
      else throw Error(E_ASSET, "pata desconocida: " + n);
      const Json* front = lg.find("front");
      double bend = lg.get_num("bend", (front && front->as_bool()) ? -1.0 : 1.0);
      int up = skel_.require(lg.get("upper").str()), lo = skel_.require(lg.get("lower").str()),
          ft = skel_.require(lg.get("foot").str());
      names_.push_back(n);
      legs_.push_back({Leg(skel_, up, lo, ft, wp, bend, n), Leg(skel_, up, lo, ft, rp, bend, n)});
    }
    if (legs_.empty()) throw Error(E_ASSET, "el animador 'quadruped' necesita patas");
    ah_ = fk[(size_t)legs_[0].first.foot].t[1];
    L_ = legs_[0].first.L1 + legs_[0].first.L2;
    for (const auto& l : legs_) L_ = std::fmin(L_, l.first.L1 + l.first.L2);
    hip_rest_ = fk[(size_t)body_].t[1];
    sf_ = std::fmin(1.2, std::fmax(0.7, (L_ / asset_.fit) / 0.2)) / std::sqrt(build_);
    GaitSpec walk{0.66, 1.7, 0.14, 1.2, 0.95, 0.03, 0.7, 0.1, 0.97, -1, 10.0, 25.0, 0.0};
    GaitSpec run{0.42, 3.0, 0.3, 1.8, 0.76, 0.1, 1.0, 0.2, 0.97, +1, 10.0, 25.0, 0.0};
    const Json* g = c.find("gaits");
    if (g) { override_spec(walk, g->find("walk")); override_spec(run, g->find("run")); }
    gait_[0] = make_gait(walk, L_, ah_, upp_, build_, sf_, 0.7 + 0.3 * build_);
    gait_[1] = make_gait(run, L_, ah_, upp_, build_, sf_, 0.8 + 0.2 * build_);
  }

  Pose idle_pose(double phi) const {
    Pose p(skel_.size());
    double s1 = std::sin(2 * kPi * (phi - 0.1));
    double br = 0.5 - 0.5 * std::cos(2 * kPi * phi);
    p.o(body_, 0.0, 0.7 * upp_ * br - 0.35 * upp_);
    p.r(body_, 0.6 * s1);
    if (neck_ >= 0) p.r(neck_, 2.5 * s1);
    if (head_ >= 0) p.r(head_, -2.0 * s1, 4.0 * std::sin(2 * kPi * phi));
    if (tail_ >= 0) p.r(tail_, 4, 14 * std::sin(2 * kPi * phi));
    if (tail2_ >= 0) p.r(tail2_, 0.0, 20 * std::sin(2 * kPi * (phi - 0.15)));
    return p;
  }

  Pose gait_pose(int kind, double phi) const {
    const Gait& g = gait_[kind];
    const bool run = kind == 1;
    Pose p(skel_.size());
    p.o(body_, 0.0, g.hip_y(phi) - hip_rest_);
    double a2 = 4 * kPi * (phi - g.beta / 2);
    p.r(body_, (run ? 3.5 : 1.6) * std::sin(a2));
    if (neck_ >= 0) p.r(neck_, (run ? 7.0 : 4.0) * std::sin(a2 + 1.0));
    if (head_ >= 0) p.r(head_, -(run ? 6.0 : 3.0) * std::sin(a2 + 1.0));
    double sw = 2 * kPi * phi;
    if (tail_ >= 0) p.r(tail_, (run ? 12 : 4), (run ? 22 : 12) * std::sin(sw));
    if (tail2_ >= 0) p.r(tail2_, (run ? 8 : 3), (run ? 34 : 22) * std::sin(sw - 0.9));
    auto fk = skel_.fk(&p);
    for (const auto& lgs : legs_) {
      const Leg& lg = kind == 0 ? lgs.first : lgs.second;
      double z, y, ang;
      g.foot(py_mod1(phi + lg.phase), ah_, z, y, ang);
      lg.solve(p, fk, y, z, ang * 0.6);
    }
    return p;
  }

  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    const int fr_idle = frames_of(frames, "idle", 4), fr_walk = frames_of(frames, "walk", 8), fr_run = frames_of(frames, "run", 8);
    std::vector<Clip> out;
    Clip idle;
    idle.name = "idle"; idle.frames = fr_idle; idle.fps = 4; idle.loop = true; idle.kind = "idle";
    idle.fn = [this](double ph) { return idle_pose(ph); };
    out.push_back(idle);
    for (int k = 0; k < 2; k++) {
      Clip c;
      const int fr = k == 0 ? fr_walk : fr_run;
      const double fps = k == 0 ? 10 : 14;
      c.name = k == 0 ? "walk" : "run"; c.frames = fr; c.fps = fps; c.loop = true; c.kind = "gait";
      c.fn = [this, k](double ph) { return gait_pose(k, ph); };
      for (size_t i = 0; i < legs_.size(); i++) {
        const Leg& l = k == 0 ? legs_[i].first : legs_[i].second;
        c.events.push_back({(int)py_imod(py_round_int(l.phase * fr), fr), "footstep", names_[i]});
      }
      std::stable_sort(c.events.begin(), c.events.end(), [](const ClipEvent& a, const ClipEvent& b) { return a.frame < b.frame; });
      c.has_speed = true;
      c.stride = gait_[k].stride;
      c.beta = gait_[k].beta;
      c.speed = gait_[k].stride * fps / fr;
      out.push_back(c);
    }
    return out;
  }

 protected:
  int body_, head_, neck_, tail_, tail2_ = -1;
  double build_, ah_, L_, hip_rest_, sf_;
  std::vector<std::string> names_;
  std::vector<std::pair<Leg, Leg>> legs_;
  Gait gait_[2];
};

// ================================================================ ganado (vaca, buey, toro)
// Cuadrúpedo pesado: paso lateral (PI, MI, PD, MD), pastar, tirar del yugo y echarse.
class Cattle : public Quadruped {
 public:
  Cattle(const Asset& a, double upp, const Json* cfg = nullptr) : Quadruped(a, upp, cfg) {
    jaw_ = bone_opt(skel_, cfg_, "jaw");
    earl_ = bone_opt(skel_, cfg_, "ear_l");
    earr_ = bone_opt(skel_, cfg_, "ear_r");
    for (size_t i = 0; i < legs_.size(); i++) {
      const std::string& n = names_[i];
      legs_[i].first.phase = n == "lh" ? 0.0 : (n == "lf" ? 0.75 : (n == "rh" ? 0.5 : 0.25));
    }
    GaitSpec pull{0.76, 0.75, 0.09, 1.2, 0.93, 0.015, 0.6, 0.05, 0.97, -1, 10.0, 25.0, 0.0};
    pull_ = make_gait(pull, L_, ah_, upp_, build_, sf_, 1.0);
  }

  void ears(Pose& p, double l, double r) const {
    if (earl_ >= 0) p.r(earl_, 0.0, l * 0.6, l);
    if (earr_ >= 0) p.r(earr_, 0.0, -r * 0.6, -r);
  }
  static double pulse(double phi, double at, double width) {
    const double d = std::fabs(py_mod1(phi - at + 0.5) - 0.5);
    return d < width ? 0.5 + 0.5 * std::cos(kPi * d / width) : 0.0;
  }

  Pose still_pose(double phi) const {
    Pose p(skel_.size());
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * phi);
    const double sw = std::sin(2 * kPi * phi);
    p.o(body_, 0.0, 0.9 * upp_ * br - 0.45 * upp_);
    p.r(neck_, 3.0 * sw);
    p.r(head_, -2.0 * sw, 7.0 * std::sin(2 * kPi * (phi - 0.2)));
    p.r(tail_, 3.0, 0.0, 24 * sw);
    p.r(tail2_, 0.0, 0.0, 30 * std::sin(2 * kPi * (phi - 0.18)));
    ears(p, 28 * pulse(phi, 0.3, 0.14), 28 * pulse(phi, 0.75, 0.14));
    return p;
  }

  Pose graze_pose(double phi) const {
    Pose p(skel_.size());
    const double chew = 0.5 - 0.5 * std::cos(6 * kPi * phi);
    const double tug = std::sin(2 * kPi * phi);
    p.r(body_, 2.0);
    p.o(body_, 0.0, -0.025);
    p.r(neck_, 72.0 + 3.0 * tug, 6.0 * tug);
    p.r(head_, 8.0 - 5.0 * chew);
    if (jaw_ >= 0) p.r(jaw_, 20.0 * chew, 5.0 * tug);
    p.r(tail_, 4.0, 0.0, 18 * std::sin(2 * kPi * phi));
    p.r(tail2_, 0.0, 0.0, 26 * std::sin(2 * kPi * (phi - 0.2)));
    ears(p, 20 * pulse(phi, 0.6, 0.16), 0.0);
    auto fk = skel_.fk(&p);
    for (size_t i = 0; i < legs_.size(); i++) {   // una mano adelantada, como al pastar
      const std::string& n = names_[i];
      const double z = n == "lf" ? 0.16 : (n == "rf" ? -0.06 : 0.0);
      legs_[i].first.solve(p, fk, ah_, z, 0.0);
    }
    return p;
  }

  Pose pull_pose(double phi) const {
    Pose p(skel_.size());
    const double a2 = 4 * kPi * (phi - pull_.beta / 2);
    p.o(body_, 0.0, pull_.hip_y(phi) - hip_rest_);
    p.r(body_, 3.5 + 0.8 * std::sin(a2));
    p.r(neck_, 30.0 + 4.0 * std::sin(a2 + 1.0));
    p.r(head_, 4.0 - 3.0 * std::sin(a2 + 1.0));
    p.r(tail_, 8.0, 0.0, 14 * std::sin(2 * kPi * phi));
    p.r(tail2_, 0.0, 0.0, 22 * std::sin(2 * kPi * phi - 0.9));
    ears(p, -14.0, -14.0);
    auto fk = skel_.fk(&p);
    for (const auto& l : legs_) {
      double z, y, ang;
      pull_.foot(py_mod1(phi + l.first.phase), ah_, z, y, ang);
      l.first.solve(p, fk, y, z - 0.05, ang * 0.5);   // patas retrasadas: empuja hacia delante
    }
    return p;
  }

  Pose rest_pose(double phi) const {
    Pose p(skel_.size());
    const double br = 0.5 - 0.5 * std::cos(2 * kPi * phi);
    const double drop = hip_rest_ - 0.42 * hip_rest_;
    p.o(body_, 0.0, -drop + 0.8 * upp_ * br);
    p.r(neck_, -4.0 + 2.0 * br);
    p.r(head_, 6.0);
    if (jaw_ >= 0) p.r(jaw_, 12.0 * (0.5 - 0.5 * std::cos(6 * kPi * phi)));
    p.r(tail_, 32.0, 0.0, 24.0);
    p.r(tail2_, 48.0, 0.0, 34.0 + 10.0 * std::sin(2 * kPi * phi));
    ears(p, 20 * pulse(phi, 0.4, 0.15), 0.0);
    for (size_t i = 0; i < legs_.size(); i++) {   // patas dobladas bajo el cuerpo
      const Leg& l = legs_[i].first;
      const bool front = names_[i] == "lf" || names_[i] == "rf";
      const double side = names_[i][0] == 'l' ? 1.0 : -1.0;
      p.r(l.upper, front ? -68.0 : -82.0, 0.0, side * 14.0);
      p.r(l.lower, front ? 156.0 : 150.0);
      p.r(l.foot, front ? -88.0 : -68.0);
    }
    return p;
  }

  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    std::vector<Clip> out;
    auto add = [&](const char* name, int dflt, double fps, const char* kind, std::function<Pose(double)> fn) {
      Clip c;
      c.name = name; c.frames = frames_of(frames, name, dflt); c.fps = fps; c.loop = true; c.kind = kind; c.fn = std::move(fn);
      out.push_back(std::move(c));
      return &out.back();
    };
    auto steps = [&](Clip* c, const Gait& g) {
      for (size_t i = 0; i < legs_.size(); i++)
        c->events.push_back({(int)py_imod(py_round_int(py_mod1(-legs_[i].first.phase) * c->frames), c->frames), "footstep", names_[i]});
      std::stable_sort(c->events.begin(), c->events.end(), [](const ClipEvent& a, const ClipEvent& b) { return a.frame < b.frame; });
      c->has_speed = true;
      c->stride = g.stride;
      c->beta = g.beta;
      c->speed = g.stride * c->fps / c->frames;
    };
    add("idle", 8, 5, "idle", [this](double ph) { return still_pose(ph); });
    steps(add("walk", 8, 8, "gait", [this](double ph) { return gait_pose(0, ph); }), gait_[0]);
    steps(add("run", 8, 11, "gait", [this](double ph) { return gait_pose(1, ph); }), gait_[1]);
    add("graze", 8, 5, "idle", [this](double ph) { return graze_pose(ph); });
    steps(add("pull", 8, 7, "gait", [this](double ph) { return pull_pose(ph); }), pull_);
    add("rest", 8, 4, "idle", [this](double ph) { return rest_pose(ph); });
    return out;
  }

 private:
  int jaw_ = -1, earl_ = -1, earr_ = -1;
  Gait pull_;
};

// ================================================================ viento y estático
class Sway : public Animator {
 public:
  using Animator::Animator;
  Pose sway_pose(double phi) const {
    Pose p(skel_.size());
    for (const auto& s : skel_.sway) {
      double a = 2 * kPi * (phi - s.lag);
      p.r(s.bone, 0.55 * s.amp * std::sin(a + 1.1) + 0.12 * s.amp * std::sin(2 * a),
          0.0, s.amp * std::sin(a) + 0.22 * s.amp * std::sin(2 * a - 1.7));
    }
    return p;
  }
  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    Clip c;
    c.name = "idle"; c.frames = frames_of(frames, "idle", 8); c.loop = true; c.kind = "idle";
    const Json* f = cfg_.find("fps");
    c.fps = f ? f->num() : 6;
    c.fps_int = f ? f->is_int() : true;
    c.fn = [this](double ph) { return sway_pose(ph); };
    return {c};
  }
};

class Static : public Animator {
 public:
  using Animator::Animator;
  std::vector<Clip> clips(const std::map<std::string, int>&) override {
    Clip c;
    c.name = "idle"; c.frames = 1; c.fps = 1; c.loop = false; c.kind = "static";
    size_t nb = skel_.size();
    c.fn = [nb](double) { return Pose(nb); };
    return {c};
  }
};

std::unique_ptr<Animator> make_animator(const Asset& asset, double upp) {
  const std::string type = asset.animator.get_str("type", "static");
  if (type == "biped") return std::unique_ptr<Animator>(new Biped(asset, upp));
  if (type == "quadruped") return std::unique_ptr<Animator>(new Quadruped(asset, upp));
  if (type == "cattle") return std::unique_ptr<Animator>(new Cattle(asset, upp));
  if (type == "corral") return make_corral_animator(asset, upp);
  if (type == "sway" || type == "tree") return std::unique_ptr<Animator>(new Sway(asset, upp));
  if (type == "static") return std::unique_ptr<Animator>(new Static(asset, upp));
  if (type == "fish") return make_fish_animator(asset, upp);
  if (type == "recipe") return make_recipe_animator(asset, upp);
  if (type == "farm") return make_farm_animator(asset, upp);
  throw Error(E_ASSET, "tipo de animador desconocido: " + type);
}

std::unique_ptr<Animator> make_character_animator(const std::string& type, const Asset& asset, double upp, const Json& cfg) {
  if (type == "biped") return std::unique_ptr<Animator>(new Biped(asset, upp, &cfg));
  if (type == "quadruped") return std::unique_ptr<Animator>(new Quadruped(asset, upp, &cfg));
  throw Error(E_ASSET, "animador de personaje desconocido: " + type);
}

// ================================================================ transiciones
static Clip make_transition(const Clip& a, const Clip& b, int K, size_t nbones) {
  (void)nbones;
  const bool ga = a.kind == "gait", gb = b.kind == "gait";
  const int Na = a.frames, Nb = b.frames;
  int fs;
  std::vector<double> phases;
  std::function<Pose(double)> pa, pb;
  if (ga && gb) {
    fs = (int)py_imod(Na - (K + 1), Na);
    double ps = (double)fs / Na;
    for (int k = 0; k < K; k++) phases.push_back(ps + (1 - ps) * (k + 1) / (K + 1));
    pa = [&a](double ph) { return a.fn(py_mod1(ph)); };
    pb = [&b](double ph) { return b.fn(py_mod1(ph)); };
  } else if (gb) {   // reposo -> marcha: la marcha llega a fase 1 (= 0) en el siguiente frame
    fs = 0;
    for (int k = 0; k < K; k++) phases.push_back((double)(k - K) / Nb);
    pa = [&a](double) { return a.fn(0.0); };
    pb = [&b](double ph) { return b.fn(py_mod1(ph)); };
  } else if (ga) {   // marcha -> reposo: desde la fase de paso (mitad de apoyo)
    double beta = a.beta;
    fs = (int)py_imod(py_round_int(beta / 2 * Na), Na);
    double ps = (double)fs / Na;
    for (int k = 0; k < K; k++) phases.push_back(ps + (double)(k + 1) / Na);
    pa = [&a](double ph) { return a.fn(py_mod1(ph)); };
    pb = [&b](double) { return b.fn(0.0); };
  } else {
    fs = 0;
    phases.assign((size_t)K, 0.0);
    pa = [&a](double) { return a.fn(0.0); };
    pb = [&b](double) { return b.fn(0.0); };
  }
  Clip cl;
  cl.name = a.name + "_to_" + b.name;
  cl.frames = K;
  const Clip& hi = (b.fps > a.fps) ? b : a;   // max(a.fps, b.fps)
  cl.fps = hi.fps;
  cl.fps_int = hi.fps_int;
  cl.loop = false;
  cl.kind = "transition";
  cl.from = a.name; cl.to = b.name; cl.from_frame = fs; cl.to_frame = 0;
  for (int k = 0; k < K; k++) {
    double w = smoothstep((double)(k + 1) / (K + 1));
    cl.fixed.push_back(blend(pa(phases[(size_t)k]), pb(phases[(size_t)k]), w));
  }
  return cl;
}

std::vector<Clip> build_transitions(const std::vector<Clip>& clips, int K) {
  static const char* kPairs[6][2] = {{"idle", "walk"}, {"walk", "idle"}, {"walk", "run"},
                                     {"run", "walk"},  {"run", "idle"},  {"idle", "run"}};
  auto find = [&](const char* n) -> const Clip* {
    for (const Clip& c : clips) if (c.name == n) return &c;
    return nullptr;
  };
  std::vector<Clip> out;
  for (const auto& pr : kPairs) {
    const Clip* x = find(pr[0]);
    const Clip* y = find(pr[1]);
    if (x && y && x->kind != "static") out.push_back(make_transition(*x, *y, K, 0));
  }
  return out;
}

}  // namespace pm
