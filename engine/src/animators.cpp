// © 2026 Byleem Codex.
// Animadores nuevos (static, sway, flicker, bob, spin, hinge, pulse, stages, crack, shake, fall, shatter, drive) usables desde
// recetas. Todas las poses son funciones periódicas de la fase (clips en bucle) o de u=frame/(frames-1) (clips sin bucle,
// que empiezan y terminan en poses exactas). Las rotaciones son en grados; la altura relativa del hueso (origen en reposo)
// reparte amplitudes y retardos.
#include "animators.hpp"
#include <algorithm>
#include <cmath>
#include <deque>
#include "archetypes.hpp"

namespace pm {

const std::vector<AnimDef>& anim_defs() {
  static const std::vector<AnimDef> d = {
      {"static", "Una sola pose en reposo.", 1, 1, false, false, {}},
      {"sway",
       "Viento en una cadena de huesos: amplitud creciente con la altura, retardo de fase y ráfagas.",
       8, 6, true, false,
       {{"bones", 'l', "huesos; admite prefijo con * (\"frond_*\"); por defecto todos menos la raíz"}, {"amp", 'n', "grados en la punta"},
        {"freq", 'n', "ciclos enteros por bucle"}, {"lag", 'n', "retardo (ciclos) en la punta"},
        {"lag_by_height", 'b', "retardo según la altura (true)"}, {"gust", 'n', "0..1 ráfagas (modulación)"},
        {"power", 'n', "exponente del crecimiento con la altura"}, {"axis_mix", 'n', "fracción de balanceo adelante/atrás"},
        {"preset", 's', "gentle | gusty | palm | grass"}}},
      {"flicker", "Llama de vela/antorcha: escala y ladeo con ruido periódico sembrado + desplazamiento de rampa.", 8, 10, true,
       false,
       {{"bones", 'l', "huesos de la llama"}, {"amp", 'n', "fracción de variación de escala"}, {"lean", 'n', "grados de ladeo"},
        {"shift", 'l', "materiales cuya rampa se desplaza con la llama"}, {"shift_thr", 'n', "umbral del desplazamiento (0..1)"}}},
      {"bob", "Flotar arriba/abajo (con cabeceo/alabeo opcionales).", 8, 6, true, false,
       {{"bones", 'l', "huesos"}, {"amp", 'n', "unidades de subida"}, {"freq", 'n', "ciclos por bucle"},
        {"roll", 'n', "grados de alabeo (eje z)"}, {"pitch", 'n', "grados de cabeceo (eje x)"},
        {"spread", 'n', "desfase por hueso (ciclos)"}}},
      {"spin", "Giro continuo de huesos alrededor de un eje (molino, rueda, moneda).", 8, 8, true, false,
       {{"bones", 'l', "huesos"}, {"axis", 's', "x | y | z"}, {"degrees", 'n', "grados por bucle (360 = vuelta completa)"}}},
      {"hinge", "Abrir/cerrar (tapa de cofre, puerta): sin bucle, empieza y termina en pose exacta.", 6, 8, false, false,
       {{"bones", 'l', "huesos"}, {"axis", 's', "x | y | z"}, {"angle", 'n', "grados al final"},
        {"reverse", 'b', "true = cerrar (de abierto a reposo)"}, {"dx", 'n', "desplazamiento final x"},
        {"dy", 'n', "desplazamiento final y"}, {"dz", 'n', "desplazamiento final z"}}},
      {"pulse", "Respiración de escala (hongos, cristales) con brillo por desplazamiento de rampa.", 8, 6, true, false,
       {{"bones", 'l', "huesos"}, {"amp", 'n', "fracción de escala"}, {"freq", 'n', "ciclos por bucle"},
        {"squash", 'n', "0 = uniforme; >0 = estira en y y estrecha en xz"},
        {"shift", 'l', "materiales cuya rampa brilla"}, {"shift_thr", 'n', "umbral (0..1)"}}},
      {"stages", "N frames en los que un parámetro de la receta pasa de 'from' a 'to' (cultivo, fuego, nivel).", 4, 4, false,
       false, {{"param", 's', "id del parámetro de la receta"}, {"from", 'n', "valor inicial"}, {"to", 'n', "valor final"}}},
      {"crack", "Etapas de grietas crecientes (picar/golpear): del 'cracks' del objeto hasta 'max'.", 4, 4, false, false,
       {{"max", 'n', "grietas finales 0..1"}, {"damage", 'n', "daño final 0..1 (opcional)"}}},
      {"shake", "Reacción a golpe (tala, minado): oscilación amortiguada que vuelve al reposo; sin bucle.", 6, 12, false, false,
       {{"bones", 'l', "huesos"}, {"amp", 'n', "grados"}, {"cycles", 'n', "oscilaciones"}, {"decay", 'n', "amortiguación"},
        {"power", 'n', "exponente de altura"}, {"shift", 'n', "sacudida lateral en unidades"}}},
      {"fall", "Caída (árbol talado): giro con aceleración y rebote; sin bucle.", 8, 10, false, false,
       {{"bone", 's', "hueso que gira (por defecto la raíz)"}, {"axis", 's', "x | y | z"}, {"angle", 'n', "grados finales"},
        {"bounce", 'n', "rebote final (0..0.3)"}, {"dx", 'n', "desplazamiento lateral final (unidades)"}}},
      {"shatter", "Rotura: el objeto se parte en trozos que salen volando, rebotan, se encogen y se desvanecen.", 10, 12, false,
       false,
       {{"chunks", 'n', "trozos"}, {"debris", 'n', "píxeles sueltos"}, {"speed", 'n', "velocidad"}, {"gravity", 'n', "gravedad"},
        {"spin", 'n', "giro"}, {"bounce", 'n', "rebote 0..1"}, {"shrink", 'n', "encogimiento 0..1"}}},
      {"drive", "Vehículo en marcha: ruedas giran y la carrocería rebota y cabecea.", 8, 8, true, false,
       {{"wheels", 'l', "huesos de las ruedas"}, {"body", 'l', "huesos de la carrocería"}, {"axis", 's', "eje del eje de ruedas"},
        {"degrees", 'n', "grados de rueda por bucle"}, {"bob", 'n', "rebote (unidades)"}, {"rock", 'n', "cabeceo (grados)"},
        {"freq", 'n', "baches por bucle"}}},
      {"biped", "Marcha de bípedo (mismos parámetros que el asset: pelvis, chest, head, legs, arms...).", 4, 4, true, true, {}},
      {"quadruped", "Marcha de cuadrúpedo (mismos parámetros que el asset).", 4, 4, true, true, {}},
  };
  return d;
}
const AnimDef* find_anim_def(const std::string& n) {
  for (const AnimDef& d : anim_defs()) if (n == d.name) return &d;
  return nullptr;
}

namespace {

constexpr double kTau = 6.283185307179586;

V3 axis_rot(const std::string& axis, double deg) {
  if (axis == "x") return v3(deg, 0, 0);
  if (axis == "y") return v3(0, deg, 0);
  return v3(0, 0, deg);
}


class RecipeAnimator : public Animator {
 public:
  RecipeAnimator(const Asset& a, double upp) : Animator(a, upp) {
    const Json* cl = cfg_.find("clips");
    if (!cl || !cl->is_array()) throw Error(E_ASSET, "animador 'recipe': falta la lista 'clips'");
    rest_ = skel_.fk(nullptr);
  }

  std::vector<Clip> clips(const std::map<std::string, int>& frames) override {
    std::vector<Clip> out;
    for (const Json& spec : cfg_.get("clips").items()) {
      const std::string kind = spec.get("animator").str();
      const std::string name = spec.get_str("name", kind);
      if (kind == "biped" || kind == "quadruped") {
        subcfg_.push_back(spec.has("params") ? spec.get("params") : Json::object());
        subs_.push_back(make_character_animator(kind, asset_, upp_, subcfg_.back()));
        std::vector<Clip> cs = subs_.back()->clips(frames);
        for (Clip& c : cs) out.push_back(c);
        continue;
      }
      out.push_back(make_clip(spec, name, kind, frames));
    }
    return out;
  }

 private:
  std::vector<BoneXf> rest_;
  std::deque<Json> subcfg_;
  std::vector<std::unique_ptr<Animator>> subs_;

  [[noreturn]] void bad(const std::string& clip, const std::string& m) const {
    throw Error(E_ASSET, "animación '" + clip + "': " + m);
  }
  const Json* P(const Json& spec, const char* k) const {
    const Json* p = spec.find("params");
    return p ? p->find(k) : nullptr;
  }
  double N(const Json& spec, const char* k, double d) const {
    const Json* v = P(spec, k);
    return v ? v->num() : d;
  }
  std::string S(const Json& spec, const char* k, const std::string& d) const {
    const Json* v = P(spec, k);
    return v ? v->str() : d;
  }
  bool B(const Json& spec, const char* k, bool d) const {
    const Json* v = P(spec, k);
    return v ? v->as_bool() : d;
  }
  std::vector<int> bones(const Json& spec, const char* key, const std::string& clip, bool dflt_all = true) const {
    std::vector<int> r;
    const Json* v = P(spec, key);
    if (!v) {
      if (dflt_all)
        for (size_t i = 0; i < skel_.size(); i++) if (skel_.parent[i] >= 0) r.push_back((int)i);
      return r;
    }
    for (const Json& n : v->items()) {
      const std::string& nm = n.str();
      if (!nm.empty() && nm.back() == '*') {   // comodín de prefijo: "frond_*"
        bool any = false;
        for (size_t i = 0; i < skel_.size(); i++)
          if (skel_.names[i].compare(0, nm.size() - 1, nm, 0, nm.size() - 1) == 0 && skel_.parent[i] >= 0) { r.push_back((int)i); any = true; }
        if (!any) bad(clip, "ningún hueso coincide con '" + nm + "'");
        continue;
      }
      int i = skel_.index(nm);
      if (i < 0) {
        std::string all;
        for (const auto& s : skel_.names) all += (all.empty() ? "" : ", ") + s;
        bad(clip, "hueso inexistente '" + n.str() + "' en '" + key + "' (huesos: " + all + ")");
      }
      r.push_back(i);
    }
    return r;
  }
  std::vector<int> mats(const Json& spec, const char* key, const std::string& clip) const {
    std::vector<int> r;
    if (const Json* v = P(spec, key))
      for (const Json& n : v->items()) {
        int f = -1;
        for (size_t i = 0; i < asset_.materials.size(); i++) if (asset_.materials[i].name == n.str()) f = (int)i;
        if (f < 0) bad(clip, "material inexistente '" + n.str() + "' en '" + key + "'");
        r.push_back(f);
      }
    return r;
  }
  // altura relativa (0..1) de cada hueso entre los seleccionados
  std::vector<double> heights(const std::vector<int>& bs) const {
    double ymax = 1e-9;
    for (int b : bs) ymax = std::max(ymax, rest_[(size_t)b].t[1]);
    std::vector<double> w;
    for (int b : bs) w.push_back(ymax > 1e-6 ? std::min(1.0, std::max(0.0, rest_[(size_t)b].t[1] / ymax)) : 1.0);
    return w;
  }

  Clip make_clip(const Json& spec, const std::string& name, const std::string& kind, const std::map<std::string, int>& fover) {
    const AnimDef& def = *find_anim_def(kind);
    Clip c;
    c.name = name;
    c.frames = std::max(1, (int)spec.get_num("frames", def.frames));
    auto fo = fover.find(name);
    if (fo != fover.end() && kind != "stages" && kind != "crack") c.frames = std::max(1, fo->second);
    if (kind == "static") c.frames = 1;
    const Json* fps = spec.find("fps");
    c.fps = fps ? fps->num() : def.fps;
    c.fps_int = fps ? fps->is_int() : true;
    c.loop = spec.has("loop") ? spec.get("loop").as_bool() : def.loop;
    c.kind = kind == "static" ? "static" : "idle";
    const size_t nb = skel_.size();
    const int N = c.frames;
    const uint64_t seed = (uint64_t)spec.get_num("seed", 0.0);
    // u de clips sin bucle: frame/(frames-1) (empieza y termina en poses exactas)
    auto uof = [N](double ph) { return N > 1 ? std::min(1.0, std::max(0.0, ph * N / (N - 1))) : 0.0; };

    if (kind == "static") {
      c.fn = [nb](double) { return Pose(nb); };
    } else if (kind == "stages" || kind == "crack") {
      c.stage_key = name;
      c.loop = false;
      c.fn = [nb](double) { return Pose(nb); };
    } else if (kind == "shatter") {
      auto sh = std::make_shared<ShatterCfg>();
      sh->chunks = std::max(1, (int)N_(spec, "chunks", 9));
      sh->debris = std::max(0, (int)N_(spec, "debris", 16));
      sh->speed = N_(spec, "speed", 1.0);
      sh->gravity = N_(spec, "gravity", 1.0);
      sh->spin = N_(spec, "spin", 1.0);
      sh->bounce = N_(spec, "bounce", 0.35);
      sh->shrink = N_(spec, "shrink", 0.5);
      sh->seed = seed;
      c.shatter = sh;
      c.loop = false;
      c.fn = [nb](double) { return Pose(nb); };
    } else if (kind == "sway") {
      struct Pr { double amp, freq, lag, gust, power, mix; };
      Pr pr{2.5, 1, 0.18, 0, 1, 0.5};
      const std::string preset = S(spec, "preset", "");
      if (preset == "gentle") pr = {1.6, 1, 0.12, 0, 1, 0.5};
      else if (preset == "gusty") pr = {3.4, 1, 0.2, 0.8, 1.2, 0.5};
      else if (preset == "palm") pr = {3.0, 1, 0.3, 0.3, 1.8, 0.35};
      else if (preset == "grass") pr = {4.5, 2, 0.05, 0.4, 1.3, 0.4};
      else if (!preset.empty()) bad(name, "preset de sway desconocido '" + preset + "' (gentle, gusty, palm, grass)");
      pr.amp = N_(spec, "amp", pr.amp);
      pr.freq = std::max(1.0, std::nearbyint(N_(spec, "freq", pr.freq)));
      pr.lag = N_(spec, "lag", pr.lag);
      pr.gust = N_(spec, "gust", pr.gust);
      pr.power = N_(spec, "power", pr.power);
      pr.mix = N_(spec, "axis_mix", pr.mix);
      const bool lbh = B(spec, "lag_by_height", true);
      std::vector<int> bs = bones(spec, "bones", name);
      std::vector<double> w = heights(bs);
      c.fn = [=](double ph) {
        Pose p(nb);
        const double env = 1.0 + pr.gust * 0.6 * std::sin(kTau * ph + 0.9);
        for (size_t k = 0; k < bs.size(); k++) {
          const double a = kTau * (pr.freq * ph - (lbh ? pr.lag * w[k] : 0.0));
          const double amp = pr.amp * std::pow(w[k], pr.power) * env;
          const double rz = amp * (std::sin(a) + 0.22 * (1 + pr.gust) * std::sin(2 * a - 1.7));
          const double rx = amp * pr.mix * (std::sin(a + 1.1) + 0.2 * std::sin(2 * a));
          p.r(bs[k], rx, 0.0, rz);
        }
        return p;
      };
    } else if (kind == "flicker" || kind == "pulse") {
      std::vector<int> bs = bones(spec, "bones", name);
      std::vector<int> ms = mats(spec, "shift", name);
      const double amp = N_(spec, "amp", kind == "flicker" ? 0.18 : 0.06);
      const double lean = N_(spec, "lean", kind == "flicker" ? 4.0 : 0.0);
      const double thr = N_(spec, "shift_thr", kind == "flicker" ? 0.35 : 0.45);
      const double freq = std::max(1.0, std::nearbyint(N_(spec, "freq", 1)));
      const double squash = N_(spec, "squash", 0.0);
      struct Hm { double ph[3][4]; };
      std::vector<Hm> hm(bs.size());
      for (size_t k = 0; k < bs.size(); k++) {
        PCG32 rng(seed, fnv1a64(name + "#" + skel_.names[(size_t)bs[k]]));
        for (int a = 0; a < 3; a++)
          for (int h = 0; h < 4; h++) hm[k].ph[a][h] = rng.random() * kTau;
      }
      const bool flick = kind == "flicker";
      c.fn = [=](double ph) {
        Pose p(nb);
        double sig = 0;
        for (size_t k = 0; k < bs.size(); k++) {
          if (flick) {
            double v[3];
            for (int a = 0; a < 3; a++) {
              double sum = 0, ws = 0;
              for (int h = 1; h <= 4; h++) {
                const double wgt = 1.0 / (0.6 + 0.4 * h);
                sum += wgt * std::sin(kTau * h * ph + hm[k].ph[a][h - 1]);
                ws += wgt;
              }
              v[a] = sum / ws * 1.5;
            }
            const double sy = 1 + amp * v[0];
            const double sxz = 1 - 0.4 * amp * v[0] + 0.5 * amp * v[1];
            p.s(bs[k], sxz, sy, sxz);
            if (lean != 0) p.r(bs[k], 0, 0, lean * v[2]);
            if (k == 0) sig = v[0];
          } else {
            const double s = std::sin(kTau * freq * ph + hm[k].ph[0][0] * 0.0);
            const double sy = 1 + amp * s;
            const double sxz = squash > 0 ? 1 - squash * amp * s : sy;
            p.s(bs[k], sxz, sy, sxz);
            if (k == 0) sig = s;
          }
        }
        for (int m : ms) p.shift(m, sig > thr ? 1 : (sig < -thr ? -1 : 0));
        return p;
      };
    } else if (kind == "bob") {
      std::vector<int> bs = bones(spec, "bones", name);
      const double amp = N_(spec, "amp", 0.03), roll = N_(spec, "roll", 0), pitch = N_(spec, "pitch", 0);
      const double spread = N_(spec, "spread", 0), freq = std::max(1.0, std::nearbyint(N_(spec, "freq", 1)));
      c.fn = [=](double ph) {
        Pose p(nb);
        for (size_t k = 0; k < bs.size(); k++) {
          const double a = kTau * freq * (ph - spread * (double)k / (double)std::max<size_t>(1, bs.size()));
          p.o(bs[k], 0, amp * std::sin(a), 0);
          if (roll != 0 || pitch != 0) p.r(bs[k], pitch * std::sin(a + 2.0), 0, roll * std::sin(a + 0.8));
        }
        return p;
      };
    } else if (kind == "spin") {
      std::vector<int> bs = bones(spec, "bones", name, false);
      if (bs.empty()) bad(name, "spin necesita 'bones'");
      const std::string ax = S(spec, "axis", "y");
      const double deg = N_(spec, "degrees", 360);
      c.fn = [=](double ph) {
        Pose p(nb);
        const V3 r = axis_rot(ax, deg * ph);
        for (int b : bs) p.r(b, r[0], r[1], r[2]);
        return p;
      };
    } else if (kind == "drive") {
      std::vector<int> ws = bones(spec, "wheels", name, false), bd = bones(spec, "body", name, false);
      if (ws.empty()) bad(name, "drive necesita 'wheels'");
      const std::string ax = S(spec, "axis", "x");
      const double deg = N_(spec, "degrees", 360), bob = N_(spec, "bob", 0.012), rock = N_(spec, "rock", 1.2);
      const double freq = std::max(1.0, std::nearbyint(N_(spec, "freq", 2)));
      c.fn = [=](double ph) {
        Pose p(nb);
        const V3 r = axis_rot(ax, deg * ph);
        for (int b : ws) p.r(b, r[0], r[1], r[2]);
        for (int b : bd) {
          p.o(b, 0, bob * std::sin(kTau * freq * ph), 0);
          p.r(b, rock * std::sin(kTau * freq * ph + 1.0), 0, 0.5 * rock * std::sin(kTau * freq * ph + 2.2));
        }
        return p;
      };
    } else if (kind == "hinge") {
      std::vector<int> bs = bones(spec, "bones", name, false);
      if (bs.empty()) bad(name, "hinge necesita 'bones'");
      const std::string ax = S(spec, "axis", "x");
      const double ang = N_(spec, "angle", 100), dx = N_(spec, "dx", 0), dy = N_(spec, "dy", 0), dz = N_(spec, "dz", 0);
      const bool rev = B(spec, "reverse", false);
      c.fn = [=](double ph) {
        Pose p(nb);
        double u = uof(ph);
        if (rev) u = 1 - u;
        const double e = u * u * (3 - 2 * u);
        const V3 r = axis_rot(ax, ang * e);
        for (int b : bs) {
          p.r(b, r[0], r[1], r[2]);
          if (dx != 0 || dy != 0 || dz != 0) p.o(b, dx * e, dy * e, dz * e);
        }
        return p;
      };
    } else if (kind == "shake") {
      std::vector<int> bs = bones(spec, "bones", name);
      std::vector<double> w = heights(bs);
      const double amp = N_(spec, "amp", 5), cyc = N_(spec, "cycles", 3), dec = N_(spec, "decay", 3), pw = N_(spec, "power", 1);
      const double sh = N_(spec, "shift", 0);
      c.fn = [=](double ph) {
        Pose p(nb);
        const double u = uof(ph);
        const double env = std::exp(-dec * u) * (1 - u);
        const double s = std::sin(kTau * cyc * u);
        for (size_t k = 0; k < bs.size(); k++) {
          const double a = amp * env * std::pow(w[k], pw);
          p.r(bs[k], 0.5 * a * std::sin(kTau * cyc * u + 1.3), 0, a * s);
          if (sh != 0) p.o(bs[k], sh * env * s * w[k], 0, 0);
        }
        return p;
      };
    } else if (kind == "fall") {
      int b = 0;
      const std::string bn = S(spec, "bone", "");
      if (!bn.empty()) {
        b = skel_.index(bn);
        if (b < 0) bad(name, "hueso inexistente '" + bn + "' en 'bone'");
      } else {
        for (size_t i = 0; i < skel_.size(); i++) if (skel_.parent[i] < 0) { b = (int)i; break; }
      }
      const std::string ax = S(spec, "axis", "z");
      const double ang = N_(spec, "angle", 85), bounce = N_(spec, "bounce", 0.08), dx = N_(spec, "dx", 0);
      c.fn = [=](double ph) {
        Pose p(nb);
        const double u = uof(ph);
        double e;
        if (u < 0.8) e = std::pow(u / 0.8, 2.2);
        else { const double v = (u - 0.8) / 0.2; e = 1 - bounce * std::sin(3.141592653589793 * v); }
        const V3 r = axis_rot(ax, ang * e);
        p.r(b, r[0], r[1], r[2]);
        if (dx != 0) p.o(b, dx * std::min(1.0, u / 0.8) * std::min(1.0, u / 0.8), 0, 0);
        return p;
      };
    } else {
      bad(name, "animador desconocido '" + kind + "'");
    }
    return c;
  }
  double N_(const Json& spec, const char* k, double d) const { return N(spec, k, d); }
};

}  // namespace

std::unique_ptr<Animator> make_recipe_animator(const Asset& asset, double upp) {
  return std::unique_ptr<Animator>(new RecipeAnimator(asset, upp));
}

}  // namespace pm
