// © 2026 Byleem Codex.
#include "session.hpp"
#include <algorithm>
#include <atomic>
#include <cstdlib>
#include <cstring>
#include "archetypes.hpp"
#include "effects.hpp"
#ifdef PIXMOTOR_THREADS
#include <thread>
#endif

namespace pm {

// ---------------------------------------------------------------- presets
static std::vector<Preset> make_presets() {
  std::vector<Preset> v;
  Preset p;
  p.name = "paradice"; p.size = 32; p.view = "rpg34"; p.dirs = 8;
  p.frames = {{"idle", 4}, {"walk", 6}, {"run", 6}};
  p.fps = {{"idle", 4}, {"walk", 8}, {"run", 12}};
  p.anim_order = {"walk", "idle", "run"};
  p.outline = OutlineMode::Selective; p.shadow = true; p.fill = 0.78;
  p.transition_frames = 3;
  v.push_back(p);
  Preset d;
  d.name = "default"; d.size = 32; d.view = "rpg34"; d.dirs = 4;
  d.outline = OutlineMode::Selective; d.shadow = true; d.fill = 0.78; d.transition_frames = 3;
  v.push_back(d);
  Preset ic;
  ic.name = "icon"; ic.size = 32; ic.view = "28"; ic.dirs = 1; ic.frames = {{"idle", 1}};
  ic.outline = OutlineMode::Selective; ic.shadow = false; ic.fill = 0.85; ic.transition_frames = 3;
  ic.yaw_offset = 28.0; ic.fit_bounds = true;
  v.push_back(ic);
  return v;
}
const Preset& get_preset(const std::string& name) {
  static const std::vector<Preset> presets = make_presets();
  for (const Preset& p : presets) if (p.name == name) return p;
  throw Error(E_ARG, "preset desconocido: " + name + " (disponibles: paradice, default, icon)");
}
std::vector<std::string> preset_names() { return {"paradice", "default", "icon"}; }

double view_pitch(const std::string& v) {
  if (v == "side") return 0.0;
  if (v == "rpg34") return 40.0;
  if (v == "iso") return 35.264;
  if (v == "top") return 90.0;
  char* end = nullptr;
  double x = std::strtod(v.c_str(), &end);
  if (v.empty() || *end != 0) throw Error(E_ARG, "vista inválida: " + v);
  return x;
}

std::vector<Direction> make_directions(int n) {
  static const char* ring8[8] = {"down", "down_right", "right", "up_right", "up", "up_left", "left", "down_left"};
  static const int az8[8] = {0, -45, -90, -135, 180, 135, 90, 45};
  std::vector<Direction> out;
  if (n == 8) {
    for (int i = 0; i < 8; i++) out.push_back({ring8[i], (double)az8[i], true});
  } else if (n == 4) {
    // orden legado: down, up, left, right
    out.push_back({"down", 0, true});
    out.push_back({"up", 180, true});
    out.push_back({"left", 90, true});
    out.push_back({"right", -90, true});
  } else if (n == 1) {
    out.push_back({"down", 0.0, false});
  } else {
    if (n < 1 || n > 256) throw Error(E_ARG, "número de direcciones inválido");
    for (int i = 0; i < n; i++) out.push_back({"dir" + std::to_string(i), -360.0 * i / n, false});
  }
  return out;
}

Json asset_animations(const Asset& asset) {
  std::unique_ptr<Animator> an = make_animator(asset, 1.0);
  std::map<std::string, int> none;
  Json out = Json::array();
  for (const Clip& c : an->clips(none)) {
    Json o = Json::object();
    o.set("name", c.name);
    o.set("kind", c.kind);
    o.set("frames", c.frames);
    o.set("fps", c.fps_int ? Json((int64_t)c.fps) : Json(c.fps));
    o.set("loop", c.loop);
    o.set("effect", c.shatter ? "shatter" : (!c.stage_key.empty() ? "stages" : ""));
    out.push(o);
  }
  return out;
}

std::shared_ptr<Asset> asset_from_archetype(const std::string& name, bool has_seed, uint64_t seed, const Json& extra) {
  Json params = has_seed ? archetype_sample(name, seed) : Json::object();
  if (extra.is_object())
    for (const auto& m : extra.members()) params.set(m.first, m.second);
  Json src = Json::object();
  src.set("archetype", name);
  src.set("params", params);
  return build_asset(src);
}

// ---------------------------------------------------------------- sesión
Session::Session(std::shared_ptr<Asset> a, bool hs, uint64_t sd, const SessionOptions& o)
    : asset(std::move(a)), has_seed(hs), seed(sd) {
  preset = get_preset(o.preset);
  view = o.view.empty() ? preset.view : o.view;
  const int size = o.size ? o.size : preset.size;
  const int ndirs = o.ndirs ? o.ndirs : preset.dirs;
  RenderConfig cfg;
  cfg.size = size;
  cfg.pitch = view_pitch(view);
  cfg.ss = o.ss;
  cfg.outline = o.has_outline ? o.outline : preset.outline;
  cfg.shadow = o.has_shadow ? o.shadow : preset.shadow;
  cfg.fill = o.fill != 0 ? o.fill : preset.fill;
  for (int i = 0; i < 4; i++) { cfg.shadow_core[i] = preset.shadow_core[i]; cfg.shadow_edge[i] = preset.shadow_edge[i]; }
  cfg.yaw_offset = o.has_yaw ? o.yaw_offset : preset.yaw_offset;
  if (!o.has_yaw && preset.fit_bounds && asset->has_icon_yaw) cfg.yaw_offset = asset->icon_yaw;
  cfg.fit_bounds = preset.fit_bounds;
  if (o.has_roll) { cfg.has_roll = true; cfg.roll = o.roll; }
  if (o.has_ppu && o.ppu != 0) { cfg.has_ppu = true; cfg.ppu = o.ppu; }
  if (o.has_anchor) { cfg.has_anchor = true; cfg.anchor[0] = o.anchor[0]; cfg.anchor[1] = o.anchor[1]; }
  if (o.has_light) for (int i = 0; i < 3; i++) cfg.light[i] = o.light[i];
  renderer.reset(new Renderer(asset, cfg));
  animator = make_animator(*asset, 1.0 / renderer->config().ppu);
  std::map<std::string, int> fr(preset.frames.begin(), preset.frames.end());
  for (const auto& kv : o.frames) fr[kv.first] = kv.second;
  std::vector<Clip> base = animator->clips(fr);
  for (const auto& kv : preset.fps)
    for (Clip& c : base)
      if (c.name == kv.first) { c.fps = kv.second; c.fps_int = true; }
  const int K = o.transition_frames ? o.transition_frames : preset.transition_frames;
  if (K < 1 || K > 64) throw Error(E_ARG, "transition_frames fuera de rango");
  std::vector<Clip> trans = build_transitions(base, K);
  std::vector<Clip> allc = base;
  allc.insert(allc.end(), trans.begin(), trans.end());
  std::vector<std::string> sel;
  if (o.anims.empty() || (o.anims.size() == 1 && o.anims[0] == "all")) {
    for (const Clip& c : allc) sel.push_back(c.name);
  } else {
    sel = o.anims;
  }
  for (const std::string& s : sel) {
    auto it = std::find_if(allc.begin(), allc.end(), [&](const Clip& c) { return c.name == s; });
    if (it == allc.end()) {
      std::string have;
      for (const Clip& c : allc) have += (have.empty() ? "" : ", ") + c.name;
      throw Error(E_NOTFOUND, "animación desconocida '" + s + "' (hay: " + have + ")");
    }
    bool dup = false;
    for (const Clip& c : clips) dup |= c.name == s;
    if (!dup) clips.push_back(*it);
  }
  // orden de exportación: primero los de anim_order del preset, luego el resto
  if (!preset.anim_order.empty()) {
    for (const std::string& k : preset.anim_order) {
      int i = -1;
      for (size_t q = 0; q < clips.size(); q++) if (clips[q].name == k) i = (int)q;
      if (i >= 0) order.push_back(i);
    }
    for (size_t q = 0; q < clips.size(); q++) {
      bool in = std::find(preset.anim_order.begin(), preset.anim_order.end(), clips[q].name) != preset.anim_order.end();
      if (!in) order.push_back((int)q);
    }
  } else {
    for (size_t q = 0; q < clips.size(); q++) order.push_back((int)q);
  }
  dirs = make_directions(ndirs);
  mirrored = o.mirror;
  name = asset->name;
  // renderers alternativos de los clips por etapas (mismo encuadre que el principal)
  for (const Clip& c : clips) {
    if (c.stage_key.empty() || stage_renderers.count(c.stage_key)) continue;
    auto it = asset->stage_assets.find(c.stage_key);
    if (it == asset->stage_assets.end() || (int)it->second.size() != c.frames)
      throw Error(E_ASSET, "clip '" + c.name + "': faltan los assets de etapas");
    RenderConfig rc = renderer->config();
    rc.has_ppu = true;
    rc.has_anchor = true;
    std::vector<std::unique_ptr<Renderer>> v;
    for (const auto& sa : it->second) v.emplace_back(new Renderer(sa, rc));
    stage_renderers[c.stage_key] = std::move(v);
  }
}

void Session::draw(const Clip& c, int frame, double phase, double az, double elev, Scratch& sc, uint8_t* rgba) const {
  if (c.shatter) {
    const double u = frame >= 0 ? (c.frames > 1 ? (double)frame / (double)(c.frames - 1) : 0.0) : phase;
    render_shatter(*renderer, Pose(asset->skeleton->size()), *c.shatter, u, az, elev, sc, rgba);
    return;
  }
  if (!c.stage_key.empty()) {
    int f = frame >= 0 ? frame : (int)std::floor(phase * c.frames);
    f = std::min(std::max(f, 0), c.frames - 1);
    const auto& r = stage_renderers.at(c.stage_key)[(size_t)f];
    r->render(Pose(r->asset().skeleton->size()), az, sc, rgba, elev);
    return;
  }
  const Pose p = frame >= 0 ? c.pose_at_frame(frame) : c.pose_at_phase(py_mod1(phase));
  renderer->render(p, az, sc, rgba, elev);
}

int Session::find_clip(const std::string& n) const {
  for (size_t i = 0; i < order.size(); i++) if (clips[(size_t)order[i]].name == n) return (int)i;
  return -1;
}

void Session::render_frame(size_t ci, int frame, size_t di, Scratch& sc, uint8_t* rgba) const {
  if (ci >= order.size() || di >= dirs.size()) throw Error(E_ARG, "índice de clip o dirección fuera de rango");
  const Clip& c = clip(ci);
  if (frame < 0 || frame >= c.frames) throw Error(E_ARG, "frame fuera de rango");
  draw(c, frame, 0.0, dirs[di].azimuth, kNaN, sc, rgba);
}

void Session::render_phase(size_t ci, double phase, double az, double elev, Scratch& sc, uint8_t* rgba) const {
  if (ci >= order.size()) throw Error(E_NOTFOUND, "clip fuera de rango");
  draw(clip(ci), -1, py_mod1(phase), az, elev, sc, rgba);
}

static void mirror_hflip(const std::vector<uint8_t>& src, int size, std::vector<uint8_t>& dst) {
  dst.resize(src.size());
  for (int y = 0; y < size; y++)
    for (int x = 0; x < size; x++)
      std::memcpy(&dst[((size_t)y * (size_t)size + (size_t)x) * 4], &src[((size_t)y * (size_t)size + (size_t)(size - 1 - x)) * 4], 4);
}

FrameSet Session::render_all(int jobs) const {
  const int sz = size();
  const size_t bytes = (size_t)sz * (size_t)sz * 4;
  FrameSet fs;
  fs.data.resize(order.size());
  for (size_t ci = 0; ci < order.size(); ci++) {
    fs.data[ci].resize(dirs.size());
    for (size_t di = 0; di < dirs.size(); di++) fs.data[ci][di].resize((size_t)clip(ci).frames);
  }
  // pares de espejo: derecha = espejo de izquierda
  std::map<size_t, size_t> mirror_of;
  if (mirrored) {
    auto idx = [&](const char* n) -> int {
      for (size_t i = 0; i < dirs.size(); i++) if (dirs[i].name == n) return (int)i;
      return -1;
    };
    const char* pairs[3][2] = {{"left", "right"}, {"down_left", "down_right"}, {"up_left", "up_right"}};
    for (auto& pr : pairs) {
      int a = idx(pr[0]), b = idx(pr[1]);
      if (a >= 0 && b >= 0) mirror_of[(size_t)b] = (size_t)a;
    }
  }
  struct Task { size_t ci, di; };
  std::vector<Task> tasks;
  for (size_t ci = 0; ci < order.size(); ci++)
    for (size_t di = 0; di < dirs.size(); di++)
      if (!mirror_of.count(di)) tasks.push_back({ci, di});
  std::atomic<size_t> next(0);
  std::atomic<bool> failed(false);
  std::string err;
  auto worker = [&]() {
    Scratch sc;
    try {
      for (;;) {
        size_t t = next.fetch_add(1);
        if (t >= tasks.size() || failed.load()) break;
        const Task& tk = tasks[t];
        const Clip& c = clip(tk.ci);
        for (int f = 0; f < c.frames; f++) {
          std::vector<uint8_t>& out = fs.data[tk.ci][tk.di][(size_t)f];
          out.resize(bytes);
          draw(c, f, 0.0, dirs[tk.di].azimuth, kNaN, sc, out.data());
        }
      }
    } catch (...) {
      failed.store(true);
    }
  };
#ifdef PIXMOTOR_THREADS
  int nt = std::max(1, std::min(jobs, (int)tasks.size()));
  if (nt > 1) {
    std::vector<std::thread> th;
    for (int i = 0; i < nt; i++) th.emplace_back(worker);
    for (auto& t : th) t.join();
  } else {
    worker();
  }
#else
  (void)jobs;
  worker();
#endif
  if (failed.load()) throw Error(E_INTERNAL, "fallo durante el render de frames");
  for (const auto& kv : mirror_of)
    for (size_t ci = 0; ci < order.size(); ci++)
      for (size_t f = 0; f < fs.data[ci][kv.first].size(); f++)
        mirror_hflip(fs.data[ci][kv.second][f], sz, fs.data[ci][kv.first][f]);
  return fs;
}

}  // namespace pm
