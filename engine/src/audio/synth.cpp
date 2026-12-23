// © 2026 Byleem Codex.
// Intérprete de recetas: capas (generador -> envolvente -> efectos) -> mezcla -> efectos maestros -> acabado.
#include <algorithm>
#include <cmath>
#include <initializer_list>

#include "audio.hpp"
#include "dsp.hpp"

namespace pm {
namespace audio {
namespace {

using dsp::Buf;

[[noreturn]] void bad(const std::string& path, const std::string& msg) { throw Error(E_ASSET, path + ": " + msg); }

// Valor muestreado: número | [min,max] | {"log":[min,max]} | {"elegir":[...]}
double sample_value(const Json& v, uint64_t key, const std::string& path) {
  if (v.is_num()) return v.num();
  dsp::Rng r(key);
  if (v.is_array() && v.size() == 2 && v.at(0).is_num() && v.at(1).is_num()) return r.range(v.at(0).num(), v.at(1).num());
  if (v.is_object()) {
    if (const Json* l = v.find("log")) {
      if (l->is_array() && l->size() == 2 && l->at(0).is_num() && l->at(1).is_num() && l->at(0).num() > 0 && l->at(1).num() > 0)
        return l->at(0).num() * dsp::pow_(l->at(1).num() / l->at(0).num(), r.uni());
    }
    if (const Json* e = v.find("elegir")) {
      if (e->is_array() && e->size() > 0) {
        const Json& c = e->at((size_t)(r.next() % e->size()));
        if (c.is_num()) return c.num();
      }
    }
  }
  bad(path, "se esperaba un número, [min,max], {\"log\":[a,b]} o {\"elegir\":[...]}");
}

// Objeto de parámetros con comprobación de claves desconocidas.
struct Obj {
  const Json& j;
  uint64_t key;
  std::string path;
  Obj(const Json& json, uint64_t k, std::string p, std::initializer_list<const char*> allowed) : j(json), key(k), path(std::move(p)) {
    if (!j.is_object()) bad(path, "se esperaba un objeto");
    for (const auto& m : j.members()) {
      if (m.first.empty() || m.first[0] == '_' || m.first == "nota") continue;
      bool ok = false;
      for (const char* a : allowed) ok = ok || m.first == a;
      if (!ok) bad(path, "clave desconocida \"" + m.first + "\"");
    }
  }
  bool has(const char* n) const { return j.has(n); }
  uint64_t sub(const char* n) const { return dsp::hash_str(key, n); }
  std::string at(const char* n) const { return path + "." + n; }
  double num(const char* n, double d) const {
    const Json* v = j.find(n);
    return v ? sample_value(*v, sub(n), at(n)) : d;
  }
  double clamped(const char* n, double d, double lo, double hi) const { return std::min(std::max(num(n, d), lo), hi); }
  std::string str(const char* n, const char* d) const {
    const Json* v = j.find(n);
    if (!v) return d;
    if (v->is_string()) return v->str();
    if (const Json* e = v->find("elegir")) {
      if (e->is_array() && e->size() > 0) {
        dsp::Rng r(sub(n));
        const Json& c = e->at((size_t)(r.next() % e->size()));
        if (c.is_string()) return c.str();
      }
    }
    bad(at(n), "se esperaba una cadena");
  }
};

// Cada tipo de capa/efecto admite sus claves; un tipo desconocido se informa después.
void check_type_keys(const Obj& o, const std::string& type, std::initializer_list<std::pair<const char*, const char*>> table,
                     const char* common) {
  for (const auto& row : table) {
    if (type != row.first) continue;
    const std::string allowed = std::string(" ") + common + " " + row.second + " ";
    for (const auto& m : o.j.members())
      if (!m.first.empty() && m.first[0] != '_' && m.first != "nota" && allowed.find(" " + m.first + " ") == std::string::npos)
        bad(o.path, "la clave \"" + m.first + "\" no aplica al tipo \"" + type + "\"");
  }
}

// Parámetro automatizable: valor | {"de","a","t","curva":"exp|lin"} | {"puntos":[[t,v],...],"curva"}
struct Curve {
  std::vector<std::pair<double, double>> p;
  bool expo = false;
  double at(double t) const {
    if (p.size() == 1 || t <= p.front().first) return p.front().second;
    for (size_t i = 1; i < p.size(); i++)
      if (t < p[i].first) {
        const double u = (t - p[i - 1].first) / (p[i].first - p[i - 1].first), a = p[i - 1].second, b = p[i].second;
        return (expo && a > 0 && b > 0) ? a * dsp::pow_(b / a, u) : a + (b - a) * u;
      }
    return p.back().second;
  }
};

std::vector<std::pair<double, double>> points(const Json& a, uint64_t key, const std::string& path) {
  if (!a.is_array() || a.size() == 0) bad(path, "se esperaba una lista de puntos [t, v]");
  std::vector<std::pair<double, double>> p;
  for (size_t i = 0; i < a.size(); i++) {
    const Json& q = a.at(i);
    if (!q.is_array() || q.size() != 2) bad(path, "cada punto es [t, v]");
    p.push_back({sample_value(q.at(0), dsp::hash_mix(key, 2 * i), path), sample_value(q.at(1), dsp::hash_mix(key, 2 * i + 1), path)});
    if (i && p[i].first < p[i - 1].first) p[i].first = p[i - 1].first;
  }
  return p;
}

Curve curve(const Obj& o, const char* name, double dflt, double dur) {
  Curve c;
  const Json* v = o.j.find(name);
  if (v && v->is_object() && (v->has("de") || v->has("puntos"))) {
    Obj s(*v, o.sub(name), o.at(name), {"de", "a", "t", "puntos", "curva"});
    const std::string k = s.str("curva", "exp");
    if (k != "exp" && k != "lin") bad(s.path, "curva: exp|lin");
    c.expo = k == "exp";
    if (s.has("puntos")) c.p = points(*v->find("puntos"), s.sub("puntos"), s.path);
    else c.p = {{0.0, s.num("de", dflt)}, {std::max(s.num("t", dur), 1e-4), s.num("a", dflt)}};
  } else {
    c.p = {{0.0, o.num(name, dflt)}};
  }
  return c;
}

// Ruido suave en [-1,1] (para LFO "azar").
double smooth_random(uint64_t key, double x) {
  const double i = std::floor(x), u = x - i;
  dsp::Rng a(dsp::hash_mix(key, (uint64_t)(int64_t)i)), b(dsp::hash_mix(key, (uint64_t)(int64_t)i + 1));
  const double va = a.bi(), vb = b.bi();
  return va + (vb - va) * u * u * (3 - 2 * u);
}

struct Lfo {
  double hz = 0, depth = 0, phase = 0;
  bool random = false;
  uint64_t key = 0;
  double at(double t) const {
    if (depth == 0) return 0;
    return depth * (random ? smooth_random(key, t * hz + phase) : dsp::sin2pi(t * hz + phase));
  }
};
Lfo parse_lfo(const Obj& o, const char* name, const char* depth_key) {
  Lfo l;
  const Json* v = o.j.find(name);
  if (!v) return l;
  Obj s(*v, o.sub(name), o.at(name), {"hz", "semitonos", "prof", "octavas", "azar", "fase"});
  l.hz = s.num("hz", 5);
  l.depth = s.num(depth_key, 0);
  l.phase = s.num("fase", 0);
  l.random = s.j.has("azar") && s.j.find("azar")->as_bool();
  l.key = s.sub("azar_clave");
  return l;
}

// Envolvente: ADSR {"a","d","s","r"} | percusiva {"a","caida"} | {"puntos","curva"}
Buf envelope(const Obj& layer, double dur, size_t n) {
  Buf e(n, 1.0);
  const Json* v = layer.j.find("env");
  if (!v) return e;
  Obj s(*v, layer.sub("env"), layer.at("env"), {"a", "d", "s", "r", "caida", "puntos", "curva"});
  const double sr = kSampleRate;
  if (s.has("puntos")) {
    Curve c;
    c.p = points(*v->find("puntos"), s.sub("puntos"), s.path);
    const std::string k = s.str("curva", "lin");
    if (k != "exp" && k != "lin") bad(s.path, "curva: exp|lin");
    for (auto& p : c.p) if (k == "exp") p.second = std::max(p.second, 0.001);
    c.expo = k == "exp";
    for (size_t i = 0; i < n; i++) e[i] = c.at(i / sr);
  } else if (s.has("caida")) {
    const double a = std::max(s.num("a", 0.001), 1e-5), t60 = std::max(s.num("caida", 0.1), 0.002);
    for (size_t i = 0; i < n; i++) {
      const double t = i / sr;
      e[i] = t < a ? t / a : dsp::exp2_(-9.965784284662087 * (t - a) / t60);
    }
  } else {
    const double a = std::max(s.num("a", 0.005), 1e-5), d = std::max(s.num("d", 0.05), 1e-5), sus = s.clamped("s", 0.7, 0, 1),
                 r = std::max(s.num("r", 0.05), 1e-5), gate = std::max(dur - r, 0.0);
    auto held = [&](double t) {
      if (t < a) return t / a;
      return sus + (1 - sus) * dsp::exp2_(-6.6 * (t - a) / d);
    };
    const double at_gate = held(gate);
    for (size_t i = 0; i < n; i++) {
      const double t = i / sr;
      if (t < gate) e[i] = held(t);
      else { const double u = std::max(0.0, 1 - (t - gate) / r); e[i] = at_gate * u * u; }
    }
  }
  return e;
}

dsp::Noise noise_color(const Obj& o, const char* k, const char* d) {
  const std::string c = o.str(k, d);
  if (c == "blanco") return dsp::Noise::White;
  if (c == "rosa") return dsp::Noise::Pink;
  if (c == "marron") return dsp::Noise::Brown;
  bad(o.at(k), "color: blanco|rosa|marron");
}

// Rango por grano: número o [min,max] (se muestrea en cada grano).
std::pair<double, double> grain_range(const Obj& o, const char* k, double a, double b) {
  const Json* v = o.j.find(k);
  if (!v) return {a, b};
  if (v->is_num()) return {v->num(), v->num()};
  if (v->is_array() && v->size() == 2 && v->at(0).is_num() && v->at(1).is_num()) return {v->at(0).num(), v->at(1).num()};
  bad(o.at(k), "se esperaba número o [min,max]");
}

void granular(const Obj& o, Buf& out) {
  const std::string shape = o.str("grano", "ruido");
  if (shape != "ruido" && shape != "tono" && shape != "burbuja") bad(o.at("grano"), "grano: ruido|tono|burbuja");
  const double density = o.clamped("densidad", 100, 0.1, 5000), q = o.clamped("q", 2, 0.1, 40), pitch = o.num("tono_mult", 1);
  const auto freq = grain_range(o, "freq_grano", 1000, 4000), ms = grain_range(o, "dur_grano_ms", 3, 12),
             amp = grain_range(o, "amp_grano", 0.2, 1);
  const bool first = !o.j.has("inicio") || o.j.find("inicio")->as_bool();
  const dsp::Noise color = noise_color(o, "color", "blanco");
  if (freq.first <= 0 || freq.second <= 0) bad(o.at("freq_grano"), "frecuencias > 0");
  dsp::Rng r(o.sub("granos"));
  double t = first ? 0.0 : -dsp::log2_(1 - r.uni()) * 0.6931471805599453 / density;
  const double end = (double)out.size() / kSampleRate;
  for (int guard = 0; t < end && guard < 200000; guard++) {
    const size_t start = (size_t)(t * kSampleRate);
    const double f = std::min(freq.first * dsp::pow_(freq.second / freq.first, r.uni()) * pitch, 18000.0);
    const double len = std::max(r.range(ms.first, ms.second), 0.3) * 0.001;
    double a = r.range(amp.first, amp.second);
    a *= a;  // distribución natural: muchos granos flojos, pocos fuertes
    const uint64_t gs = r.next();
    const size_t ln = (size_t)(len * kSampleRate) + 1;
    dsp::NoiseGen nz(color, gs);
    dsp::Svf flt;
    flt.set(f, q);
    double ph = 0;
    const double atk = std::max(1.0, 0.0004 * kSampleRate);
    for (size_t i = 0; i < ln && start + i < out.size(); i++) {
      const double u = (double)i / (double)ln;
      const double env = std::min(1.0, (double)i / atk) * (1 - u) * (1 - u) * (1 - u);
      double s;
      if (shape == "ruido") s = flt.run(dsp::FilterType::BP, nz.next()) * 2;
      else {
        const double fi = shape == "burbuja" ? f * (1 + 1.2 * u) : f;
        ph += fi / kSampleRate;
        s = dsp::sin2pi(ph) * (shape == "burbuja" ? std::min(1.0, u * 8) : 1.0);
      }
      out[start + i] += s * env * a;
    }
    // separación exponencial (Poisson) mezclada con regularidad
    t += (0.3 + 0.7 * -dsp::log2_(1 - r.uni()) * 0.6931471805599453) / density;
  }
}

Buf generate(const Obj& o, const std::string& type, double dur, size_t n, double pitch_mult) {
  Buf out(n, 0);
  const double sr = kSampleRate;
  if (type == "osc" || type == "fm" || type == "anillo") {
    Curve f = curve(o, "freq", 440, dur);
    const Lfo vib = parse_lfo(o, "vibrato", "semitonos");
    double ph = o.num("fase", 0), ph2 = 0;
    ph -= std::floor(ph);
    if (type == "osc") {
      const std::string forma = o.str("forma", "sine");
      std::vector<double> harm;
      dsp::Wave w = dsp::Wave::Sine;
      if (forma == "tri") w = dsp::Wave::Tri;
      else if (forma == "saw") w = dsp::Wave::Saw;
      else if (forma == "square") w = dsp::Wave::Square;
      else if (forma == "tabla") {
        const Json* h = o.j.find("armonicos");
        if (!h || !h->is_array() || h->size() == 0) bad(o.path, "forma \"tabla\" necesita \"armonicos\"");
        for (size_t i = 0; i < h->size(); i++) harm.push_back(sample_value(h->at(i), dsp::hash_mix(o.sub("armonicos"), i), o.at("armonicos")));
      } else if (forma != "sine") bad(o.at("forma"), "forma: sine|tri|saw|square|tabla");
      const Curve pw = curve(o, "ancho", 0.5, dur);
      for (size_t i = 0; i < n; i++) {
        const double t = i / sr, hz = f.at(t) * pitch_mult * dsp::exp2_(vib.at(t) / 12), dt = hz / sr;
        if (harm.empty()) out[i] = dsp::osc(w, ph, dt, std::min(std::max(pw.at(t), 0.05), 0.95));
        else
          for (size_t k = 0; k < harm.size(); k++)
            if (hz * (double)(k + 1) < 0.45 * sr) out[i] += harm[k] * dsp::sin2pi(ph * (double)(k + 1));
        ph += dt;
        ph -= std::floor(ph);
      }
    } else if (type == "fm") {
      const double ratio = o.num("ratio", 2);
      const Curve idx = curve(o, "indice", 1, dur);
      for (size_t i = 0; i < n; i++) {
        const double t = i / sr, hz = f.at(t) * pitch_mult * dsp::exp2_(vib.at(t) / 12);
        out[i] = dsp::sin2pi(ph + idx.at(t) / (2 * dsp::kPi) * dsp::sin2pi(ph2));
        ph += hz / sr;
        ph2 += hz * ratio / sr;
      }
    } else {
      const Curve f2 = curve(o, "freq2", 660, dur);
      for (size_t i = 0; i < n; i++) {
        const double t = i / sr, m = pitch_mult * dsp::exp2_(vib.at(t) / 12);
        out[i] = dsp::sin2pi(ph) * dsp::sin2pi(ph2);
        ph += f.at(t) * m / sr;
        ph2 += f2.at(t) * m / sr;
      }
    }
  } else if (type == "ruido") {
    dsp::NoiseGen g(noise_color(o, "color", "blanco"), o.sub("ruido"));
    for (size_t i = 0; i < n; i++) out[i] = g.next();
  } else if (type == "clic") {
    const size_t len = std::min(n, (size_t)(o.clamped("dur_ms", 3, 0.1, 100) * 0.001 * sr) + 2);
    dsp::NoiseGen g(dsp::Noise::White, o.sub("ruido"));
    dsp::Svf hp;
    hp.set(o.num("freq", 2000) * pitch_mult, 0.8);
    for (size_t i = 0; i < len; i++) {
      const double u = (double)i / (double)len;
      out[i] = hp.run(dsp::FilterType::HP, g.next()) * (1 - u) * (1 - u);
    }
  } else if (type == "modal") {
    std::vector<dsp::Mode> modes;
    if (const Json* m = o.j.find("modos")) {
      if (!m->is_array()) bad(o.at("modos"), "lista de [relación, amplitud, t60]");
      for (size_t i = 0; i < m->size(); i++) {
        const Json& q = m->at(i);
        if (!q.is_array() || q.size() != 3 || !q.at(0).is_num() || !q.at(1).is_num() || !q.at(2).is_num())
          bad(o.at("modos"), "cada modo es [relación, amplitud, t60]");
        modes.push_back({q.at(0).num(), q.at(1).num(), q.at(2).num()});
      }
    } else if (!dsp::material_modes(o.str("material", "madera"), modes)) {
      bad(o.at("material"), "material: madera|madera_hueca|piedra|metal|cristal|campana");
    }
    const double decay = o.num("decaimiento", 1), bright = o.num("brillo", 1), spread = o.num("dispersion", 0.02);
    dsp::Rng r(o.sub("modos_azar"));
    for (size_t k = 0; k < modes.size(); k++) {
      modes[k].ratio *= 1 + spread * r.bi();
      modes[k].amp *= dsp::pow_(bright, (double)k) * (1 + 6 * spread * r.bi());
      modes[k].t60 *= decay;
    }
    out = dsp::modal(modes, o.num("freq", 300) * pitch_mult, o.clamped("golpe_ms", 1.5, 0.05, 50) * 0.001,
                     o.clamped("rugosidad", 0.3, 0, 1), n, o.sub("golpe"));
  } else if (type == "cuerda") {
    out = dsp::karplus(o.num("freq", 220) * pitch_mult, o.num("decaimiento", 0.8), o.num("brillo", 0.5), n, o.sub("cuerda"));
  } else if (type == "granos") {
    granular(o, out);
  } else {
    bad(o.at("tipo"), "tipo desconocido \"" + type + "\" (osc|fm|anillo|ruido|clic|modal|cuerda|granos)");
  }
  return out;
}

// Efecto en serie sobre los canales.
void apply_fx(const Json& list, std::vector<Buf>& ch, uint64_t key, const std::string& path, double dur) {
  if (!list.is_array()) bad(path, "se esperaba una lista de efectos");
  for (size_t e = 0; e < list.size(); e++) {
    const std::string p = path + "[" + std::to_string(e) + "]";
    Obj o(list.at(e), dsp::hash_mix(key, e), p,
          {"tipo", "modo", "corte", "q", "lfo", "drive", "mezcla", "tiempo", "realimentacion", "sala", "amortiguacion", "predelay",
           "umbral_db", "ratio", "ataque_ms", "relajacion_ms", "compensacion_db", "freq", "hz", "prof", "azar", "fase", "db"});
    const std::string t = o.str("tipo", "");
    check_type_keys(o, t, {{"filtro", "modo corte q lfo"}, {"saturar", "drive mezcla"}, {"tremolo", "hz prof azar fase"},
                           {"anillo", "freq mezcla"}, {"delay", "tiempo realimentacion mezcla"},
                           {"reverb", "sala amortiguacion mezcla predelay"},
                           {"compresor", "umbral_db ratio ataque_ms relajacion_ms compensacion_db"}, {"ganancia", "db"}},
                    "tipo");
    const double sr = kSampleRate;
    if (t == "filtro") {
      const std::string m = o.str("modo", "lp");
      dsp::FilterType ft = dsp::FilterType::LP;
      if (m == "hp") ft = dsp::FilterType::HP;
      else if (m == "bp") ft = dsp::FilterType::BP;
      else if (m == "notch") ft = dsp::FilterType::Notch;
      else if (m != "lp") bad(o.at("modo"), "modo: lp|hp|bp|notch");
      const Curve cut = curve(o, "corte", 1000, dur);
      const double q = o.num("q", 0.707);
      const Lfo lfo = parse_lfo(o, "lfo", "octavas");
      for (Buf& b : ch) {
        dsp::Svf f;
        for (size_t i = 0; i < b.size(); i++) {
          if ((i & 7) == 0) f.set(cut.at(i / sr) * dsp::exp2_(lfo.at(i / sr)), q);
          b[i] = f.run(ft, b[i]);
        }
      }
    } else if (t == "saturar") {
      const double drive = o.clamped("drive", 2, 0.1, 50), mix = o.clamped("mezcla", 1, 0, 1);
      for (Buf& b : ch) {
        double peak = 0;
        for (double v : b) peak = std::max(peak, std::fabs(v));
        if (peak <= 0) continue;
        for (double& v : b) v = v * (1 - mix) + mix * peak * dsp::tanh_(drive * v / peak) / dsp::tanh_(drive);
      }
    } else if (t == "tremolo") {
      Lfo l;
      l.hz = o.num("hz", 6);
      l.depth = o.clamped("prof", 0.5, 0, 1);
      l.phase = o.num("fase", 0);
      l.random = o.j.has("azar") && o.j.find("azar")->as_bool();
      l.key = o.sub("azar_clave");
      const double d = l.depth;
      l.depth = 1;
      for (Buf& b : ch)
        for (size_t i = 0; i < b.size(); i++) b[i] *= 1 - d * (0.5 + 0.5 * l.at(i / sr));
    } else if (t == "anillo") {
      const Curve f = curve(o, "freq", 200, dur);
      const double mix = o.clamped("mezcla", 1, 0, 1);
      for (Buf& b : ch) {
        double ph = 0;
        for (size_t i = 0; i < b.size(); i++) {
          b[i] *= 1 - mix + mix * dsp::sin2pi(ph);
          ph += f.at(i / sr) / sr;
        }
      }
    } else if (t == "delay") {
      for (Buf& b : ch) dsp::delay_fx(b, o.clamped("tiempo", 0.1, 0.001, 2), o.num("realimentacion", 0.3), o.num("mezcla", 0.3));
    } else if (t == "reverb") {
      for (size_t c = 0; c < ch.size(); c++)
        dsp::reverb_fx(ch[c], o.num("sala", 0.3), o.num("amortiguacion", 0.4), o.num("mezcla", 0.2), o.clamped("predelay", 0.005, 0, 0.2), (int)c);
    } else if (t == "compresor") {
      dsp::compressor(ch, o.num("umbral_db", -18), o.num("ratio", 3), o.num("ataque_ms", 5) * 0.001, o.num("relajacion_ms", 80) * 0.001,
                      o.num("compensacion_db", 0));
    } else if (t == "ganancia") {
      const double g = dsp::db_to_lin(o.num("db", 0));
      for (Buf& b : ch) for (double& v : b) v *= g;
    } else {
      bad(o.at("tipo"), "efecto desconocido \"" + t + "\" (filtro|saturar|tremolo|anillo|delay|reverb|compresor|ganancia)");
    }
  }
}

double peak_of(const std::vector<Buf>& ch) {
  double p = 0;
  for (const Buf& b : ch) for (double v : b) p = std::max(p, std::fabs(v));
  return p;
}

}  // namespace

RecipeInfo recipe_info(const Json& r) {
  Obj o(r, 0, "receta", {"id", "categoria", "descripcion", "duracion", "variantes", "canales", "loop", "crossfade", "pico_db",
                         "sonoridad_db", "capas", "fx"});
  RecipeInfo i;
  i.id = o.str("id", "");
  if (i.id.empty() || i.id.find_first_of("/\\.") != std::string::npos) bad("receta.id", "falta o contiene caracteres no válidos");
  i.category = o.str("categoria", "");
  if (i.category.empty()) bad(i.id, "falta \"categoria\"");
  const Json* v = r.find("variantes");
  if (v && (!v->is_int() || v->as_int() < 1 || v->as_int() > 64)) bad(i.id, "variantes: entero 1..64");
  i.variants = v ? (int)v->as_int() : 1;
  i.loop = r.has("loop") && r.find("loop")->as_bool();
  return i;
}

Sound render(const Json& recipe, uint64_t seed, int variant) {
  const RecipeInfo info = recipe_info(recipe);
  const uint64_t key = dsp::hash_mix(dsp::hash_str(seed, info.id), (uint64_t)variant);
  Obj root(recipe, key, info.id, {"id", "categoria", "descripcion", "duracion", "variantes", "canales", "loop", "crossfade", "pico_db",
                                  "sonoridad_db", "capas", "fx"});
  const double sr = kSampleRate;
  const double dur = root.num("duracion", 0.5);
  if (!(dur >= 0.02 && dur <= 120)) bad(root.at("duracion"), "0.02 a 120 segundos");
  const int channels = (int)root.num("canales", 1);
  if (channels != 1 && channels != 2) bad(root.at("canales"), "1 o 2");
  // Bucle: se rinde pre-rollo (estabiliza filtros y colas) + duración + solapamiento, y se funde la cola con el inicio.
  const size_t n = (size_t)(dur * sr);
  const size_t xf = info.loop ? std::min(n / 2, (size_t)(root.clamped("crossfade", 0.5, 0.01, 10) * sr)) : 0;
  const size_t pre = info.loop ? (size_t)(0.5 * sr) : 0;
  const size_t total = pre + n + xf;
  const double total_s = total / sr;
  std::vector<Buf> mix((size_t)channels, Buf(total, 0));

  const Json* layers = recipe.find("capas");
  if (!layers || !layers->is_array() || layers->size() == 0) bad(info.id, "falta \"capas\"");
  for (size_t li = 0; li < layers->size(); li++) {
    const std::string path = info.id + ".capas[" + std::to_string(li) + "]";
    Obj o(layers->at(li), dsp::hash_mix(key, 1000 + li), path,
          {"tipo", "t", "dur", "ganancia_db", "pan", "env", "fx", "repetir", "forma", "armonicos", "ancho", "freq", "freq2", "fase",
           "vibrato", "ratio", "indice", "color", "dur_ms", "material", "modos", "decaimiento", "brillo", "dispersion", "golpe_ms",
           "rugosidad", "grano", "densidad", "q", "freq_grano", "dur_grano_ms", "amp_grano", "inicio", "tono_mult"});
    const std::string type = o.str("tipo", "");
    check_type_keys(o, type, {{"osc", "forma armonicos ancho freq fase vibrato"}, {"fm", "freq ratio indice vibrato fase"},
                              {"anillo", "freq freq2 vibrato fase"}, {"ruido", "color"}, {"clic", "freq dur_ms"},
                              {"modal", "freq material modos decaimiento brillo dispersion golpe_ms rugosidad"},
                              {"cuerda", "freq decaimiento brillo"},
                              {"granos", "grano color densidad q freq_grano dur_grano_ms amp_grano inicio tono_mult"}},
                    "tipo t dur ganancia_db pan env fx repetir");
    const double start = std::max(o.num("t", 0), 0.0);
    int times = 1;
    double every = 0.1, decay_db = 0, semis = 0;
    if (const Json* rep = o.j.find("repetir")) {
      Obj rr(*rep, o.sub("repetir"), o.at("repetir"), {"veces", "cada", "decae_db", "semitonos"});
      times = (int)rr.clamped("veces", 1, 1, 64);
      every = rr.num("cada", 0.1);
      decay_db = rr.num("decae_db", 0);
      semis = rr.num("semitonos", 0);
    }
    for (int k = 0; k < times; k++) {
      const double t0 = start + k * every;
      // En bucles sin "dur" la capa cubre todo el render.
      double d = o.num("dur", (info.loop ? total_s : dur) - t0);
      const size_t off = (size_t)(t0 * sr);
      if (off >= total || d <= 0) continue;
      const size_t len = std::min(total - off, (size_t)(d * sr));
      if (len == 0) continue;
      std::vector<Buf> ch(1, generate(o, type, d, len, dsp::exp2_(semis * k / 12.0)));
      const Buf env = envelope(o, d, len);
      for (size_t i = 0; i < len; i++) ch[0][i] *= env[i];
      if (const Json* fx = o.j.find("fx")) apply_fx(*fx, ch, o.sub("fx"), o.at("fx"), d);
      // Fundido de 1 ms al cortar la capa.
      const size_t fade = std::min(len, (size_t)(0.001 * sr));
      if (off + len < total) for (size_t i = 0; i < fade; i++) ch[0][len - 1 - i] *= (double)i / (double)fade;
      const double p = peak_of(ch);  // cada capa se normaliza: ganancia_db es su nivel de pico
      if (p <= 1e-12) continue;
      const double g = dsp::db_to_lin(o.num("ganancia_db", 0) - decay_db * k) / p;
      const double pan = o.clamped("pan", 0, -1, 1);
      for (int c = 0; c < channels; c++) {
        const double pg = channels == 1 ? 1.0 : dsp::sin2pi((c == 0 ? 1 - pan : 1 + pan) * 0.125) * 1.4142135623730951;
        for (size_t i = 0; i < len; i++) mix[(size_t)c][off + i] += ch[0][i] * g * pg;
      }
    }
  }
  if (const Json* fx = recipe.find("fx")) apply_fx(*fx, mix, dsp::hash_str(key, "fx"), info.id + ".fx", info.loop ? total_s : dur);

  // Bloqueo de continua (pasa-altos de 2.º orden a 25 Hz).
  for (Buf& b : mix) {
    dsp::Svf hp;
    hp.set(25, 0.707);
    for (double& v : b) v = hp.run(dsp::FilterType::HP, v);
  }
  if (info.loop) {
    for (Buf& b : mix) {
      Buf out(b.begin() + (long)pre, b.begin() + (long)(pre + n));
      for (size_t i = 0; i < xf; i++) {
        const double u = (double)i / (double)xf;
        out[i] = out[i] * dsp::sin2pi(u * 0.25) + b[pre + n + i] * dsp::sin2pi(u * 0.25 + 0.25);
      }
      b.swap(out);
    }
  } else {
    // Recorta el silencio final y aplica fundidos para que no haya chasquidos.
    const double thr = peak_of(mix) * 0.001;  // -60 dB
    size_t last = 0;
    for (const Buf& b : mix)
      for (size_t i = 0; i < b.size(); i++)
        if (std::fabs(b[i]) > thr) last = std::max(last, i);
    const size_t len = std::min(total, last + (size_t)(0.01 * sr));
    const size_t fin = std::min(len, (size_t)(0.0005 * sr)), fout = std::min(len, std::max((size_t)(0.008 * sr), len / 12));
    for (Buf& b : mix) {
      b.resize(len);
      for (size_t i = 0; i < fin; i++) b[i] *= (double)i / (double)fin;
      for (size_t i = 0; i < fout; i++) { const double u = (double)i / (double)fout; b[len - 1 - i] *= u * u; }
    }
  }

  // Normalización: pico a pico_db; con sonoridad_db se iguala el RMS de la ventana de 100 ms más fuerte.
  const double ceil_db = root.clamped("pico_db", -1, -60, -1);
  const double ceil = dsp::db_to_lin(ceil_db);
  double peak = peak_of(mix);
  if (peak <= 1e-9) bad(info.id, "el resultado es silencio");
  double gain = ceil / peak;
  if (root.has("sonoridad_db")) {
    const size_t len = mix[0].size(), win = std::min(len, (size_t)(0.1 * sr));
    double best = 0, acc = 0;
    for (size_t i = 0; i < len; i++) {
      for (const Buf& b : mix) acc += b[i] * b[i];
      if (i >= win) for (const Buf& b : mix) acc -= b[i - win] * b[i - win];
      if (i + 1 >= win) best = std::max(best, acc);
    }
    const double rms = std::sqrt(best / (double)(win * mix.size()));
    gain = dsp::db_to_lin(root.num("sonoridad_db", -18)) / std::max(rms, 1e-9);
  }
  // Rodilla suave: solo actúa si la ganancia de sonoridad supera el techo.
  const bool soft = peak * gain > ceil * 1.0001;
  const double knee = ceil * 0.6;
  Sound s;
  s.channels = channels;
  s.loop = info.loop;
  s.pcm.resize(mix[0].size() * (size_t)channels);
  for (int c = 0; c < channels; c++)
    for (size_t i = 0; i < mix[0].size(); i++) {
      double v = mix[(size_t)c][i] * gain;
      if (soft && std::fabs(v) > knee) {
        const double m = knee + (ceil - knee) * dsp::tanh_((std::fabs(v) - knee) / (ceil - knee));
        v = v < 0 ? -m : m;
      }
      s.pcm[i * (size_t)channels + (size_t)c] = (float)v;
    }
  return s;
}

}  // namespace audio
}  // namespace pm
