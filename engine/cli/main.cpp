// © 2026 Byleem Codex.
// pixmotor-cli: réplica de la CLI de Python (render, variants, preview, export-asset).
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <map>
#include <sstream>
#include <string>
#include <sys/stat.h>
#include <vector>
#ifdef PIXMOTOR_THREADS
#include <thread>
#endif
#include "../include/pixmotor.h"
#include "archetypes.hpp"
#include "export.hpp"
#include "options.hpp"
#include "session.hpp"

#ifdef _WIN32
#include <direct.h>
#define PM_MKDIR(p) _mkdir(p)
#else
#define PM_MKDIR(p) mkdir(p, 0755)
#endif

using namespace pm;

namespace {

struct Args {
  std::string cmd, target;
  std::map<std::string, std::string> opt;
  std::vector<std::string> frames, params;
  std::map<std::string, bool> flag;
};

[[noreturn]] void die(const std::string& m) {
  std::fprintf(stderr, "error: %s\n", m.c_str());
  std::exit(2);
}

void usage() {
  std::puts(
      "pixmotor-cli — motor procedural de sprites pixel-art (© 2026 Byleem Codex.)\n\n"
      "Uso:\n"
      "  pixmotor-cli render <asset.json|arquetipo> [opciones] --out DIR\n"
      "  pixmotor-cli variants <arquetipo> --count N --seed S [--sheets] [--cols N] --out DIR\n"
      "  pixmotor-cli preview <asset.json|arquetipo> [opciones] --out DIR      (hoja de contacto PNG; sin GIF)\n"
      "  pixmotor-cli export-asset <arquetipo> [--seed S] [--param K=V] --out asset.json\n"
      "  pixmotor-cli schema <arquetipo>                                        (esquema de parámetros en JSON)\n"
      "  pixmotor-cli bench [arquetipo] [--count N] [--size PX]                (coste de render por frame, 1 hilo)\n"
      "  pixmotor-cli list                                                      (arquetipos y presets)\n\n"
      "Opciones de render/preview/variants:\n"
      "  --view rpg34|side|iso|top|<grados>  --dirs 1|4|8|N  --size PX  --preset paradice|default|icon  --icon  --roll DEG  --seed S\n"
      "  --anim a,b|all  --frames ANIM=N (repetible)  --param K=V (repetible)  --mirror  --jobs N  --ss N\n"
      "  --outline selective|global|none  --no-shadow  --transition-frames N  --yaw-offset DEG\n"
      "  --ppu F  --fill F  --anchor X,Y  --name NOMBRE  --no-tres  --res-path res://  --contact");
}

bool is_value_opt(const std::string& k) {
  static const char* v[] = {"--view", "--dirs", "--size", "--preset", "--seed", "--anim", "--frames", "--param", "--jobs", "--ss",
                            "--outline", "--transition-frames", "--yaw-offset", "--roll", "--ppu", "--fill", "--anchor", "--out", "--name",
                            "--res-path", "--count", "--cols"};
  for (const char* s : v) if (k == s) return true;
  return false;
}

Args parse_args(int argc, char** argv) {
  Args a;
  if (argc < 2) { usage(); std::exit(2); }
  a.cmd = argv[1];
  for (int i = 2; i < argc; i++) {
    std::string k = argv[i];
    if (k.rfind("--", 0) == 0) {
      if (is_value_opt(k)) {
        if (i + 1 >= argc) die("falta el valor de " + k);
        std::string v = argv[++i];
        if (k == "--frames") a.frames.push_back(v);
        else if (k == "--param") a.params.push_back(v);
        else a.opt[k] = v;
      } else {
        a.flag[k] = true;
      }
    } else if (a.target.empty()) {
      a.target = k;
    } else {
      die("argumento inesperado: " + k);
    }
  }
  return a;
}

long to_long(const std::string& s, const char* what) {
  char* end = nullptr;
  long v = std::strtol(s.c_str(), &end, 10);
  if (s.empty() || *end) die(std::string("valor entero inválido para ") + what + ": " + s);
  return v;
}
double to_double(const std::string& s, const char* what) {
  char* end = nullptr;
  double v = std::strtod(s.c_str(), &end);
  if (s.empty() || *end) die(std::string("valor numérico inválido para ") + what + ": " + s);
  return v;
}
uint64_t to_seed(const std::string& s) {
  char* end = nullptr;
  unsigned long long v = std::strtoull(s.c_str(), &end, 10);
  if (s.empty() || *end || s[0] == '-') die("semilla inválida: " + s);
  return (uint64_t)v;
}

Json auto_value(const std::string& v) {   // _auto de la CLI de Python: int, float, bool, cadena
  char* end = nullptr;
  long long i = std::strtoll(v.c_str(), &end, 10);
  if (!v.empty() && !*end) return Json((int64_t)i);
  double d = std::strtod(v.c_str(), &end);
  if (!v.empty() && !*end) return Json(d);
  std::string l;
  for (char c : v) l += (char)std::tolower((unsigned char)c);
  if (l == "true") return Json(true);
  if (l == "false") return Json(false);
  return Json(v);
}

std::string opt(const Args& a, const char* k, const char* d = "") {
  auto it = a.opt.find(k);
  return it == a.opt.end() ? d : it->second;
}
bool has(const Args& a, const char* k) { return a.opt.count(k) > 0; }
bool flag(const Args& a, const char* k) { return a.flag.count(k) > 0; }

bool file_exists(const std::string& p) {
  struct stat st;
  return stat(p.c_str(), &st) == 0;
}
void make_dirs(const std::string& path) {
  std::string cur;
  for (size_t i = 0; i <= path.size(); i++) {
    if (i == path.size() || path[i] == '/' || path[i] == '\\') {
      if (!cur.empty() && cur != "." ) PM_MKDIR(cur.c_str());
    }
    if (i < path.size()) cur += path[i];
  }
}
void write_file(const std::string& path, const void* data, size_t n) {
  std::ofstream f(path.c_str(), std::ios::binary);
  if (!f) die("no se pudo escribir " + path);
  f.write((const char*)data, (std::streamsize)n);
}
void write_text(const std::string& path, const std::string& s) { write_file(path, s.data(), s.size()); }
void write_png(const std::string& path, const Image& im) {
  std::vector<uint8_t> png = encode_png(im.rgba.data(), im.w, im.h);
  write_file(path, png.data(), png.size());
}
std::string read_file(const std::string& path) {
  std::ifstream f(path.c_str(), std::ios::binary);
  if (!f) die("no se pudo leer " + path);
  std::stringstream ss;
  ss << f.rdbuf();
  return ss.str();
}
std::string join(const std::string& dir, const std::string& f) {
  if (dir.empty()) return f;
  char l = dir.back();
  return (l == '/' || l == '\\') ? dir + f : dir + "/" + f;
}

SessionOptions session_options(const Args& a) {
  SessionOptions o;
  o.preset = flag(a, "--icon") ? "icon" : opt(a, "--preset", "default");
  o.view = opt(a, "--view");
  if (has(a, "--dirs")) o.ndirs = (int)to_long(opt(a, "--dirs"), "--dirs");
  if (has(a, "--size")) o.size = (int)to_long(opt(a, "--size"), "--size");
  std::string anim = opt(a, "--anim", "all");
  std::string cur;
  for (char c : anim + ",") {
    if (c == ',') { if (!cur.empty()) o.anims.push_back(cur); cur.clear(); } else cur += c;
  }
  for (const std::string& f : a.frames) {
    size_t eq = f.find('=');
    if (eq == std::string::npos) die("--frames espera ANIM=N");
    o.frames[f.substr(0, eq)] = (int)to_long(f.substr(eq + 1), "--frames");
  }
  o.mirror = flag(a, "--mirror");
  if (has(a, "--ss")) o.ss = (int)to_long(opt(a, "--ss"), "--ss");
  if (has(a, "--outline")) {
    std::string s = opt(a, "--outline");
    o.has_outline = true;
    if (s == "selective") o.outline = OutlineMode::Selective;
    else if (s == "global") o.outline = OutlineMode::Global;
    else if (s == "none") o.outline = OutlineMode::None;
    else die("--outline: selective|global|none");
  }
  if (flag(a, "--no-shadow")) { o.has_shadow = true; o.shadow = false; }
  if (has(a, "--transition-frames")) o.transition_frames = (int)to_long(opt(a, "--transition-frames"), "--transition-frames");
  if (has(a, "--yaw-offset")) { o.has_yaw = true; o.yaw_offset = to_double(opt(a, "--yaw-offset"), "--yaw-offset"); }
  if (has(a, "--roll")) { o.has_roll = true; o.roll = to_double(opt(a, "--roll"), "--roll"); }
  if (has(a, "--ppu")) { o.has_ppu = true; o.ppu = to_double(opt(a, "--ppu"), "--ppu"); }
  if (has(a, "--fill")) o.fill = to_double(opt(a, "--fill"), "--fill");
  if (has(a, "--anchor")) {
    std::string s = opt(a, "--anchor");
    size_t c = s.find(',');
    if (c == std::string::npos) die("--anchor espera X,Y");
    o.has_anchor = true;
    o.anchor[0] = to_double(s.substr(0, c), "--anchor");
    o.anchor[1] = to_double(s.substr(c + 1), "--anchor");
  }
  int jobs = has(a, "--jobs") ? (int)to_long(opt(a, "--jobs"), "--jobs") : 0;
  if (jobs <= 0) {
#ifdef PIXMOTOR_THREADS
    unsigned hc = std::thread::hardware_concurrency();
    jobs = (int)(hc ? (hc < 4 ? hc : 4) : 1);
#else
    jobs = 1;
#endif
  }
  o.jobs = jobs;
  return o;
}

Json params_json(const Args& a) {
  Json p = Json::object();
  for (const std::string& kv : a.params) {
    size_t eq = kv.find('=');
    if (eq == std::string::npos) die("--param espera K=V");
    p.set(kv.substr(0, eq), auto_value(kv.substr(eq + 1)));
  }
  return p;
}

struct Built {
  std::unique_ptr<Session> session;
  FrameSet frames;
};

Built build(const Args& a, const std::string& target, bool has_seed, uint64_t seed, const SessionOptions& so, const Json& extra) {
  std::shared_ptr<Asset> asset;
  if (!file_exists(target)) {
    if (!archetype_exists(target)) die("'" + target + "' no es un archivo ni un arquetipo (hay: " + [] {
      std::string s;
      for (const auto& n : archetype_names()) s += (s.empty() ? "" : ", ") + n;
      return s;
    }() + ")");
    asset = asset_from_archetype(target, has_seed, seed, extra);
  } else {
    Json j;
    std::string err;
    std::string txt = read_file(target);
    if (!Json::parse(txt.data(), txt.size(), j, err)) die(target + ": " + err);
    asset = build_asset(j);
  }
  (void)a;
  Built b;
  b.session.reset(new Session(asset, has_seed, seed, so));
  b.frames = b.session->render_all(so.jobs);
  return b;
}

void write_all(const Session& s, const FrameSet& fs, const std::string& out, const std::string& name_in, bool tres,
               const std::string& res_path) {
  make_dirs(out);
  const std::string name = name_in.empty() ? s.name : name_in;
  for (size_t ci = 0; ci < s.clip_count(); ci++)
    write_png(join(out, sheet_file_name(name, s.clip(ci).name)), anim_sheet(s, fs, ci));
  write_png(join(out, combined_file_name(name)), combined_sheet(s, fs));
  write_text(join(out, name + ".json"), metadata(s, name).dump(1));
  if (tres) write_text(join(out, name + ".tres"), godot_tres(s, name, res_path));
}

double now() {
  return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count();
}

size_t count_frames(const Session& s) {
  size_t n = 0;
  for (size_t ci = 0; ci < s.clip_count(); ci++) n += (size_t)s.clip(ci).frames * s.dirs.size();
  return n;
}

int cmd_render(const Args& a) {
  if (a.target.empty()) die("falta el asset o arquetipo");
  double t = now();
  SessionOptions so = session_options(a);
  bool hs = has(a, "--seed");
  Built b = build(a, a.target, hs, hs ? to_seed(opt(a, "--seed")) : 0, so, params_json(a));
  write_all(*b.session, b.frames, opt(a, "--out", "out"), opt(a, "--name"), !flag(a, "--no-tres"), opt(a, "--res-path", "res://"));
  if (flag(a, "--contact"))
    write_png(join(opt(a, "--out", "out"), (opt(a, "--name").empty() ? b.session->name : opt(a, "--name")) + "_contact.png"),
              contact_sheet(*b.session, b.frames, 3));
  std::printf("%s: %zu frames, %zu direcciones, %.2fs -> %s\n", b.session->name.c_str(), count_frames(*b.session),
              b.session->dirs.size(), now() - t, opt(a, "--out", "out").c_str());
  return 0;
}

int cmd_preview(const Args& a) {
  if (a.target.empty()) die("falta el asset o arquetipo");
  SessionOptions so = session_options(a);
  bool hs = has(a, "--seed");
  Built b = build(a, a.target, hs, hs ? to_seed(opt(a, "--seed")) : 0, so, params_json(a));
  const std::string out = opt(a, "--out", "out");
  make_dirs(out);
  const std::string name = opt(a, "--name").empty() ? b.session->name : opt(a, "--name");
  write_png(join(out, name + "_contact.png"), contact_sheet(*b.session, b.frames, 3));
  std::printf("hoja de contacto en %s (los GIF no están implementados en el port C++)\n", out.c_str());
  return 0;
}

int cmd_variants(const Args& a) {
  if (a.target.empty() || !archetype_exists(a.target)) die("variants espera un arquetipo válido");
  double t = now();
  const int count = has(a, "--count") ? (int)to_long(opt(a, "--count"), "--count") : 16;
  const int cols = has(a, "--cols") ? (int)to_long(opt(a, "--cols"), "--cols") : 2;
  if (count < 1 || cols < 1) die("--count y --cols deben ser >= 1");
  const uint64_t base = has(a, "--seed") ? to_seed(opt(a, "--seed")) : 0;
  const std::string out = opt(a, "--out", "out");
  make_dirs(out);
  SessionOptions so = session_options(a);
  Json extra = params_json(a);
  Json log = Json::array();
  std::vector<Image> cells;
  for (int i = 0; i < count; i++) {
    uint64_t seed = base * 1000 + (uint64_t)i;
    Json params = archetype_sample(a.target, seed);
    for (const auto& m : extra.members()) params.set(m.first, m.second);
    Json spec = Json::object();
    spec.set("archetype", a.target);
    spec.set("params", params);
    std::shared_ptr<Asset> asset = build_asset(spec);
    Session s(asset, true, seed, so);
    FrameSet fs = s.render_all(so.jobs);
    char nm[256];
    std::snprintf(nm, sizeof nm, "%s_%02d", a.target.c_str(), i);
    if (flag(a, "--sheets")) write_all(s, fs, join(out, nm), nm, true, "res://");
    size_t ai = 0;
    int ia = s.find_clip("idle");
    if (ia >= 0) ai = (size_t)ia;
    std::vector<size_t> want;
    for (const char* d : {"down", "right", "up", "left"})
      for (size_t di = 0; di < s.dirs.size(); di++) if (s.dirs[di].name == d) want.push_back(di);
    if (want.empty()) for (size_t di = 0; di < s.dirs.size() && di < 4; di++) want.push_back(di);
    Image cell;
    const int sz = s.size();
    cell.w = sz * (int)want.size();
    cell.h = sz;
    cell.rgba.assign((size_t)cell.w * (size_t)cell.h * 4, 0);
    for (size_t k = 0; k < want.size(); k++)
      for (int y = 0; y < sz; y++)
        std::memcpy(&cell.rgba[((size_t)y * (size_t)cell.w + k * (size_t)sz) * 4], &fs.data[ai][want[k]][0][(size_t)y * (size_t)sz * 4], (size_t)sz * 4);
    cells.push_back(cell);
    Json e = Json::object();
    e.set("index", i);
    e.set("seed", Json::uint(seed));
    e.set("params", params);
    log.push(e);
  }
  write_png(join(out, a.target + "_variants.png"), variants_sheet(cells, 3, cols));
  write_text(join(out, a.target + "_variants.json"), log.dump(1));
  std::printf("%d variantes de '%s' en %.2fs -> %s\n", count, a.target.c_str(), now() - t, out.c_str());
  return 0;
}

// Mide el coste de render por frame (sin codificar PNG ni escribir ficheros): todos los clips x todas las
// direcciones, repetido --count veces (por defecto 5) con un solo hilo.
int cmd_bench(const Args& a) {
  const std::string target = a.target.empty() ? "humanoid" : a.target;
  SessionOptions so = session_options(a);
  if (!has(a, "--preset")) so.preset = "paradice";
  const int reps = has(a, "--count") ? (int)to_long(opt(a, "--count"), "--count") : 5;
  bool hs = has(a, "--seed");
  std::shared_ptr<Asset> asset = asset_from_archetype(target, hs, hs ? to_seed(opt(a, "--seed")) : 0, Json::object());
  Session s(asset, hs, 0, so);
  Scratch sc;
  std::vector<uint8_t> buf((size_t)s.size() * (size_t)s.size() * 4);
  double best = 1e30;
  size_t nframes = 0;
  for (int r = 0; r < reps; r++) {
    double t = now();
    nframes = 0;
    for (size_t ci = 0; ci < s.clip_count(); ci++)
      for (size_t di = 0; di < s.dirs.size(); di++)
        for (int f = 0; f < s.clip(ci).frames; f++) {
          s.render_frame(ci, f, di, sc, buf.data());
          nframes++;
        }
    best = std::min(best, now() - t);
  }
  std::printf("%s (%s, %dpx): %zu frames en %.1f ms (mejor de %d) = %.3f ms/frame, %.0f frames/s (1 hilo)\n",
              target.c_str(), so.preset.c_str(), s.size(), nframes, best * 1000, reps, best * 1000 / (double)nframes,
              (double)nframes / best);
  return 0;
}

int cmd_export_asset(const Args& a) {
  if (a.target.empty() || !archetype_exists(a.target)) die("export-asset espera un arquetipo válido");
  if (!has(a, "--out")) die("falta --out");
  Json params = has(a, "--seed") ? archetype_sample(a.target, to_seed(opt(a, "--seed"))) : Json::object();
  const Json extra = params_json(a);
  for (const auto& m : extra.members()) params.set(m.first, m.second);
  write_text(opt(a, "--out"), archetype_build(a.target, params).dump(1));
  std::printf("asset escrito en %s\n", opt(a, "--out").c_str());
  return 0;
}

}  // namespace

int main(int argc, char** argv) {
  try {
    Args a = parse_args(argc, argv);
    if (a.cmd == "render") return cmd_render(a);
    if (a.cmd == "preview") return cmd_preview(a);
    if (a.cmd == "variants") return cmd_variants(a);
    if (a.cmd == "export-asset") return cmd_export_asset(a);
    if (a.cmd == "bench") return cmd_bench(a);
    if (a.cmd == "schema") {
      if (a.target.empty() || !archetype_exists(a.target)) die("schema espera un arquetipo válido");
      std::printf("%s\n", archetype_schema_text(a.target).c_str());
      return 0;
    }
    if (a.cmd == "list") {
      std::printf("arquetipos:");
      for (const auto& n : archetype_names()) std::printf(" %s", n.c_str());
      std::printf("\npresets:");
      for (const auto& n : preset_names()) std::printf(" %s", n.c_str());
      std::printf("\n");
      return 0;
    }
    if (a.cmd == "--help" || a.cmd == "-h" || a.cmd == "help") { usage(); return 0; }
    die("comando desconocido: " + a.cmd);
  } catch (const Error& e) {
    std::fprintf(stderr, "error: %s\n", e.what());
    return 1;
  } catch (const std::exception& e) {
    std::fprintf(stderr, "error interno: %s\n", e.what());
    return 1;
  }
}
