// © 2026 Byleem Codex.
// pixmotor-cli: réplica de la CLI de Python (render, variants, preview, export-asset).
#include <chrono>
#include <algorithm>
#include <filesystem>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <functional>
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
#include "audio_cli.hpp"
#include "catalog.hpp"
#include "export.hpp"
#include "options.hpp"
#include "pack.hpp"
#include "blocks.hpp"
#include "session.hpp"
#include "tiles.hpp"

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
  std::vector<std::string> frames, params, pos;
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
      "  pixmotor-cli list                                                      (arquetipos y presets)\n"
      "  pixmotor-cli sizes <arquetipo[,arquetipo...]> [--seed S] --out FILE    (hoja 16/32/64 px lado a lado)\n"
      "  pixmotor-cli catalog list|render|sheet|validate|export ...             (catálogo de recetas; ver catalog/README.md)\n"
      "      catalog list [--category C]\n"
      "      catalog render <entrada> [--seed S] [--anim a,b] [--view V] [--dirs N] [--size PX] [--icon] [--param K=V] --out DIR\n"
      "      catalog sheet <categoría> [--sizes 16,32,64] [--seed S] [--cols N] --out FILE.png\n"
      "      catalog validate                                                   (construye y renderiza todo a 16/32/64 px)\n"
      "      catalog export <dir> [--variants N] [--dirs N] [--size PX] [--view V]\n"
      "      (todas aceptan --catalog DIR; por defecto $PIXMOTOR_CATALOG o ./catalog)\n"
      "  pixmotor-cli tiles list|render|autotile|wall|biome|preview-map|validate|ramps|entries ...   (tiles y biomas; ver catalog/README.md)\n"
      "      tiles render <receta> [--size 16|32|64] [--state nuevo|gastado|musgoso|ruinas] [--seed S] [--param K=V] [--scale N] [--gif] --out F.png\n"
      "      tiles autotile <A> <B|none> [--style grass|curb|shore|dark|shadow|rim] [--trim-ramp R] [--mode blob47|corners16] [--spec JSON]\n"
      "                     [--size N] [--scale N] --out atlas.png [--tres F.tres] [--res-path res://tiles/]\n"
      "      tiles wall <receta> [--height 1..3] [--size N] [--scale N] --out hoja.png\n"
      "      tiles biome <bioma> [--state S] [--size N] [--seed S] --out DIR      (atlas PNG + TileSet .tres + JSON)\n"
      "      (todos los subcomandos de tiles admiten --style pixel: píxel art con relieve; autotile además --art pixel)\n"
      "      tiles preview-map|biome ... [--transitions organic] (bordes orgánicos y detalles); tiles scatter --out F.png\n"
      "      tiles preview-map <bioma> [--state S] [--size N] [--seed S] [--scale N] [--gif] --out F.png\n"
      "      tiles entries list [--category C] | info <id> | render <id> [--size N] [--seed S] [--param K=V] [--gif] --out F.png\n"
      "      tiles entries sheet <categoría|all> [--size 16|32] [--scale N] [--cols N] [--seed S] --out hoja.png   (muestras 2x2 etiquetadas)\n"
      "      tiles validate [--jobs N]                                       (recetas, entradas y biomas a 16/32/64 px; hilos en nativo)\n\n"
      "  pixmotor-cli audio render <receta|id> --out DIR [--seed S] [--variants N]   (sonido procedural; ver catalog/README.md)\n"
      "      audio batch <dir> --out DIR [--seed S] [--variants N] [--jobs N] | audio validate [receta|dir]\n\n"
      "Opciones de render/preview/variants:\n"
      "  --view rpg34|side|iso|top|<grados>  --dirs 1|4|8|N  --size PX  --preset paradice|default|icon  --icon  --roll DEG  --seed S\n"
      "  --anim a,b|all  --frames ANIM=N (repetible)  --param K=V (repetible)  --mirror  --jobs N  --ss N\n"
      "  --style toon|pixel  --outline selective|global|none  --no-shadow  --transition-frames N  --yaw-offset DEG\n"
      "  --ppu F  --fill F  --anchor X,Y  --name NOMBRE  --no-tres  --res-path res://  --contact");
}

bool is_value_opt(const std::string& k) {
  static const char* v[] = {"--view", "--dirs", "--size", "--preset", "--seed", "--anim", "--frames", "--param", "--jobs", "--ss",
                            "--outline", "--transition-frames", "--yaw-offset", "--roll", "--ppu", "--fill", "--anchor", "--out", "--name",
                            "--res-path", "--count", "--cols", "--catalog", "--category", "--variants", "--sizes",
                            "--transitions", "--state", "--style", "--art", "--spec", "--height", "--scale", "--res", "--px-per-m", "--ids", "--categories", "--characters", "--keep-anims", "--max-sheet-kb", "--tiles", "--biome", "--views-file", "--tres", "--mode", "--trim-ramp", "--inset", "--over", "--grade"};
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
    } else {
      a.pos.push_back(k);
      if (a.target.empty()) a.target = k;
      else if (a.cmd != "catalog" && a.cmd != "tiles" && a.cmd != "audio" && a.pos.size() > 1) die("argumento inesperado: " + k);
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
  if (has(a, "--res")) o.size = (int)to_long(opt(a, "--res"), "--res");
  if (opt(a, "--scale") == "real") o.real_scale = true;
  else if (has(a, "--scale") && opt(a, "--scale") != "fit") die("--scale: real|fit");
  if (opt(a, "--style") == "pixel") o.pixel = true;
  else if (has(a, "--style") && opt(a, "--style") != "toon") die("--style: toon|pixel");
  if (has(a, "--px-per-m")) o.px_per_m = to_double(opt(a, "--px-per-m"), "--px-per-m");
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

std::string catalog_dir(const Args& a) {
  std::string dir = opt(a, "--catalog");
  if (dir.empty()) { const char* e = std::getenv("PIXMOTOR_CATALOG"); dir = e ? e : "catalog"; }
  return dir;
}

// Catálogo vacío con solo la tabla de escala real (para arquetipos: personajes, animales...).
Catalog scale_catalog(const Args& a) {
  Catalog c;
  const std::string p = catalog_dir(a) + "/escala_real.json";
  if (file_exists(p)) c.set_real_json(read_file(p), "escala_real.json");
  else std::fprintf(stderr, "aviso: no hay %s: se usa 1 unidad = 1 m\n", p.c_str());
  return c;
}

Built build(const Args& a, const std::string& target, bool has_seed, uint64_t seed, const SessionOptions& so, const Json& extra) {
  std::shared_ptr<Asset> asset;
  if (!file_exists(target)) {
    if (!archetype_exists(target)) die("'" + target + "' no es un archivo ni un arquetipo (hay: " + [] {
      std::string s;
      for (const auto& n : archetype_names()) s += (s.empty() ? "" : ", ") + n;
      return s;
    }() + ")");
    asset = so.real_scale ? scale_catalog(a).build_archetype(target, has_seed, seed, extra) : asset_from_archetype(target, has_seed, seed, extra);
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
    const int sz = s.width(), sh = s.height();
    cell.w = sz * (int)want.size();
    cell.h = sh;
    cell.rgba.assign((size_t)cell.w * (size_t)cell.h * 4, 0);
    for (size_t k = 0; k < want.size(); k++)
      for (int y = 0; y < sh; y++)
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
  std::vector<uint8_t> buf((size_t)s.width() * (size_t)s.height() * 4);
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


// ---------------------------------------------------------------- catálogo
Catalog load_catalog(const Args& a) {
  Catalog c;
  std::string dir = opt(a, "--catalog");
  if (dir.empty()) { const char* e = std::getenv("PIXMOTOR_CATALOG"); dir = e ? e : "catalog"; }
  c.load_dir(dir);
  return c;
}

std::string safe_path(const std::string& cat) { return cat.empty() ? "sin_categoria" : cat; }

// Primer frame (clip 0, dirección 0) de un asset a un tamaño dado.
Image first_frame(const std::shared_ptr<Asset>& asset, int size, const char* preset = "default") {
  SessionOptions so;
  so.preset = preset;
  so.ndirs = 8;   // las hojas muestran la dirección 1 (down_right): un 3/4 que lee mejor los muebles
  so.size = size;
  Session s(asset, false, 0, so);
  Scratch sc;
  Image im;
  im.w = im.h = size;
  im.rgba.resize((size_t)size * (size_t)size * 4);
  s.render_frame(0, 0, 1, sc, im.rgba.data());
  return im;
}

const uint8_t kTextCol[4] = {240, 236, 220, 255};

// Hoja de contacto: una celda por entrada (o por tamaño), con índice y etiqueta.
Image labeled_sheet(const std::vector<std::vector<Image>>& cells, const std::vector<std::string>& labels, int cols, const std::vector<int>& sizes) {
  const int cellh = 128 + 14, pad = 4;
  int cw = 0;
  for (int s : sizes) cw += (s <= 16 ? 8 : (s <= 32 ? 4 : 2)) * s + pad;
  cw = std::max(cw, 136);
  const int rows = ((int)cells.size() + cols - 1) / cols;
  Image img;
  img.w = cols * cw + pad;
  img.h = rows * (cellh + pad) + pad;
  img.rgba.resize((size_t)img.w * (size_t)img.h * 4);
  for (size_t i = 0; i < (size_t)img.w * (size_t)img.h; i++) { img.rgba[i * 4] = 70; img.rgba[i * 4 + 1] = 92; img.rgba[i * 4 + 2] = 62; img.rgba[i * 4 + 3] = 255; }
  for (size_t i = 0; i < cells.size(); i++) {
    int x = pad + ((int)i % cols) * cw, y = pad + ((int)i / cols) * (cellh + pad);
    for (size_t k = 0; k < cells[i].size(); k++) {
      const int sc = cells[i][k].w <= 16 ? 8 : (cells[i][k].w <= 32 ? 4 : 2);
      Image b = scaled_on_bg(cells[i][k], sc);
      for (int yy = 0; yy < b.h; yy++)
        std::memcpy(&img.rgba[((size_t)(y + yy) * (size_t)img.w + (size_t)x) * 4], &b.rgba[(size_t)yy * (size_t)b.w * 4], (size_t)b.w * 4);
      x += b.w + pad;
    }
    x = pad + ((int)i % cols) * cw;
    draw_text(img, x + 1, y + 130, 2, std::to_string(i) + " " + labels[i].substr(0, std::max<size_t>(4, (size_t)(cw / 8) - 4)), kTextCol);
  }
  return img;
}

std::vector<int> parse_sizes(const std::string& s, int dflt) {
  std::vector<int> v;
  std::string cur;
  for (char c : s + ",") {
    if (c == ',') { if (!cur.empty()) v.push_back((int)to_long(cur, "--sizes")); cur.clear(); } else cur += c;
  }
  if (v.empty()) v.push_back(dflt);
  return v;
}

int cmd_sizes(const Args& a) {
  if (a.target.empty()) die("sizes espera arquetipos separados por comas");
  const std::vector<int> sizes = parse_sizes(opt(a, "--sizes", "16,32,64"), 32);
  std::vector<std::vector<Image>> cells;
  std::vector<std::string> labels;
  std::string cur;
  std::vector<std::string> names;
  for (char c : a.target + ",") { if (c == ',') { if (!cur.empty()) names.push_back(cur); cur.clear(); } else cur += c; }
  const bool hs = has(a, "--seed");
  for (const std::string& n : names) {
    std::shared_ptr<Asset> asset = asset_from_archetype(n, hs, hs ? to_seed(opt(a, "--seed")) : 0, params_json(a));
    std::vector<Image> row;
    for (int s : sizes) row.push_back(first_frame(asset, s, flag(a, "--icon") ? "icon" : "default"));
    cells.push_back(row);
    labels.push_back(n);
  }
  const std::string out = opt(a, "--out", "sizes.png");
  write_png(out, labeled_sheet(cells, labels, (int)std::min<size_t>(cells.size(), 3), sizes));
  std::printf("hoja de tamaños -> %s\n", out.c_str());
  return 0;
}

std::vector<std::string> split_csv(const std::string& s) {
  std::vector<std::string> v;
  std::string cur;
  for (char c : s + ",") { if (c == ',') { if (!cur.empty()) v.push_back(cur); cur.clear(); } else cur += c; }
  return v;
}

int cmd_catalog(const Args& a) {
  if (a.pos.empty()) die("catalog espera un subcomando: list, render, sheet, validate, export");
  const std::string sub = a.pos[0];
  const std::string arg = a.pos.size() > 1 ? a.pos[1] : "";
  if (sub == "blocks") {   // bloques de construcción: sin --out lista; con --out DIR escribe <id>.png y blocks.json
    try {
      const std::vector<std::string> ids = split_csv(opt(a, "--ids"));
      Json rep = Json::array();
      for (const BlockDef& d : load_blocks(catalog_dir(a))) {
        if (!ids.empty() && std::find(ids.begin(), ids.end(), d.id) == ids.end()) continue;
        if (!has(a, "--out")) { std::printf("  %-28s %s\n", d.id.c_str(), d.label_es.c_str()); continue; }
        const BlockSheet b = build_block(d);
        std::filesystem::create_directories(opt(a, "--out"));
        write_png(join(opt(a, "--out"), d.id + ".png"), b.img);
        Json o = Json::object();
        o.set("id", d.id); o.set("frame_w", b.fw); o.set("frame_h", b.fh); o.set("cols", b.cols); o.set("rows", b.rows);
        Json fr = Json::array(); for (const auto& x : b.frames) fr.push(x);
        o.set("frames", fr);
        rep.push(o);
      }
      if (has(a, "--out")) write_text(join(opt(a, "--out"), "blocks.json"), rep.dump(1));
    } catch (const Error& e) { die(e.what()); }
    return 0;
  }
  Catalog cat = load_catalog(a);
  if (sub == "list") {
    const std::string c = opt(a, "--category");
    if (c.empty()) {
      std::printf("categorías:\n");
      std::function<void(const Json&, int)> walk = [&](const Json& arr, int d) {
        for (const Json& n : arr.items()) {
          std::printf("%*s%s  (%s, %lld)\n", d * 2 + 2, "", n.get("path").str().c_str(), n.get("label_es").str().c_str(), (long long)n.get("count").as_int());
          walk(n.get("children"), d + 1);
        }
      };
      const Json tree = cat.categories_json();
      walk(tree, 0);
    }
    std::printf("entradas:\n");
    const Json listing = cat.list_entries_json(c, true);
    for (const Json& e : listing.items())
      std::printf("  %-28s %-24s %-24s %s\n", e.get("id").str().c_str(), e.get("recipe").str().c_str(), e.get("category").str().c_str(), e.get("label_es").str().c_str());
    return 0;
  }
  if (sub == "measure") {   // tamaño en reposo de cada entrada (unidades de modelo x real_scale), TSV: id categoría receta w d h
    for (const CatalogEntry* e : cat.entries_in(arg, true)) {
      std::shared_ptr<Asset> as = cat.build(e->id, Json::object(), false, 0, 32);
      const Bounds3 b = asset_bounds(*as, nullptr);
      std::string c = e->category.empty() ? cat.recipes().get(e->recipe).category : e->category;
      std::printf("%s\t%s\t%s\t%.3f\t%.3f\t%.3f\n", e->id.c_str(), c.c_str(), e->recipe.c_str(), (b.hi[0] - b.lo[0]) * as->real_scale,
                  (b.hi[2] - b.lo[2]) * as->real_scale, (b.hi[1] - b.lo[1]) * as->real_scale);
    }
    return 0;
  }
  if (sub == "audit") {   // auditoría de escala real: tamaño (m) de cada entrada frente al rango plausible de escala_real.json
    if (!cat.real_table().loaded()) die("no hay catalog/escala_real.json");
    Json rep = Json::array();
    int n = 0, bad = 0, noscale = 0;
    std::map<std::string, std::pair<int, int>> percat;
    auto chk = [&](const std::string& id, const std::string& category, const std::string& recipe, const RealDims& d, const RealRange& rg, const std::string& origin) {
      n++;
      std::string why;
      char buf[160];
      auto test = [&](const char* nm, bool has, const double* v, double val) {
        if (has && (val < v[0] - 1e-9 || val > v[1] + 1e-9)) { std::snprintf(buf, sizeof buf, "%s=%.2f fuera de [%.2f, %.2f]", nm, val, v[0], v[1]); why += (why.empty() ? "" : "; ") + std::string(buf); }
      };
      test("h", rg.has_h, rg.h, d.h);
      test("l", rg.has_l, rg.l, d.l());
      test("max", rg.has_x, rg.x, d.x());
      if (!rg.any()) noscale++;
      percat[category].first++;
      if (!why.empty()) { bad++; percat[category].second++; std::printf("FUERA  %-30s %-26s %-22s w=%.2f d=%.2f h=%.2f m  (%s)  %s\n", id.c_str(), category.c_str(), recipe.c_str(), d.w, d.d, d.h, origin.c_str(), why.c_str()); }
      Json o = Json::object();
      o.set("id", id); o.set("category", category); o.set("recipe", recipe); o.set("origin", origin);
      o.set("size_m", Json::vec3(py_round_digits(d.w, 3), py_round_digits(d.d, 3), py_round_digits(d.h, 3)));
      o.set("ok", why.empty());
      if (!why.empty()) o.set("why", why);
      rep.push(o);
    };
    for (const CatalogEntry* e : cat.entries_in(arg, true)) {
      std::string origin;
      cat.entry_target(e->id, &origin);
      const std::string c = e->category.empty() ? cat.recipes().get(e->recipe).category : e->category;
      chk(e->id, c, e->recipe, cat.entry_dims(e->id), cat.entry_range(e->id), origin.empty() ? "sin objetivo" : origin);
    }
    if (arg.empty())
      for (const char* an : {"humanoid", "dog", "cat", "pig", "tree", "chair", "persona"}) {
        std::shared_ptr<Asset> as = cat.build_archetype(an, false, 0, Json::object());
        const Bounds3 b = asset_bounds(*as, nullptr);
        RealDims d;
        d.w = (b.hi[0] - b.lo[0]) * as->real_scale; d.d = (b.hi[2] - b.lo[2]) * as->real_scale; d.h = (b.hi[1] - b.lo[1]) * as->real_scale;
        chk(an, "arquetipos", an, d, cat.real_table().archetype_range(an), "arquetipo");
      }
    for (const auto& kv : percat) if (kv.second.second) std::printf("  %-28s %3d/%3d fuera de rango\n", kv.first.c_str(), kv.second.second, kv.second.first);
    std::printf("%d objetos auditados, %d fuera de rango, %d sin rango definido\n", n, bad, noscale);
    if (has(a, "--out")) write_text(opt(a, "--out"), rep.dump(1));
    return bad ? 1 : 0;
  }
  if (sub == "validate") {
    ValidationReport r = cat.validate();
    int blocks = 0, block_errors = 0;
    try {
      for (const BlockDef& d : load_blocks(catalog_dir(a))) {
        blocks++;
        try {
          const BlockSheet b = build_block(d);
          if (b.frames.size() != (size_t)(b.cols * b.rows)) throw Error(E_ASSET, "rejilla de fotogramas incoherente");
          for (int k = 0; k < b.cols * b.rows; k++) {
            bool any = false;
            for (int y = 0; y < b.fh && !any; y++)
              for (int x = 0; x < b.fw && !any; x++) any = b.img.rgba[((size_t)((k / b.cols) * b.fh + y) * (size_t)b.img.w + (size_t)((k % b.cols) * b.fw + x)) * 4 + 3] != 0;
            // en "apilado" los tramos puramente norte-sur no tienen cara visible
            const bool hidden_ok = d.piece == "muro" && k >= 16 && ((k - 16) & 4);
            if (!any && !hidden_ok) throw Error(E_ASSET, "fotograma vacío: " + b.frames[(size_t)k]);
          }
        } catch (const Error& e) { block_errors++; std::printf("ERROR: %s: %s\n", d.id.c_str(), e.what()); }
      }
    } catch (const Error& e) { block_errors++; std::printf("ERROR: blocks: %s\n", e.what()); }
    for (const auto& i : r.issues) std::printf("%s: %s: %s\n", i.warning ? "aviso" : "ERROR", i.where.c_str(), i.message.c_str());
    const int per = r.entries + r.recipes > 0 ? 1 : 0;
    (void)per;
    std::printf("%d recetas, %d entradas, %d construcciones, %d renders, %d errores, %d avisos en %.2fs (%.2f ms por entrada)\n", r.recipes,
                r.entries, r.builds, r.renders, r.errors(), r.warnings(), r.seconds, r.entries ? r.seconds * 1000.0 / r.entries : 0.0);
    if (has(a, "--out")) write_text(opt(a, "--out"), r.to_json().dump(1));
    std::printf("%d bloques de construcción, %d errores\n", blocks, block_errors);
    return r.errors() || block_errors ? 1 : 0;
  }
  const bool hs = has(a, "--seed");
  const uint64_t seed = hs ? to_seed(opt(a, "--seed")) : 0;
  if (sub == "render") {
    if (arg.empty()) die("catalog render espera un id de entrada");
    SessionOptions so = session_options(a);
    const int px = so.size ? so.size : (so.preset == "icon" ? 32 : 32);
    std::shared_ptr<Asset> asset = cat.build(arg, params_json(a), hs, seed, px);
    Session s(asset, hs, seed, so);
    FrameSet fs = s.render_all(so.jobs);
    write_all(s, fs, opt(a, "--out", "out"), opt(a, "--name"), !flag(a, "--no-tres"), opt(a, "--res-path", "res://"));
    write_png(join(opt(a, "--out", "out"), s.name + "_contact.png"), contact_sheet(s, fs, 3));
    std::printf("%s: %zu animaciones, %zu direcciones -> %s\n", arg.c_str(), s.clip_count(), s.dirs.size(), opt(a, "--out", "out").c_str());
    return 0;
  }
  if (sub == "sheet") {
    const std::vector<int> sizes = parse_sizes(opt(a, "--sizes", "32"), 32);
    std::vector<const CatalogEntry*> es = cat.entries_in(arg, true);
    if (es.empty()) die("no hay entradas en la categoría '" + arg + "'");
    std::vector<std::vector<Image>> cells;
    std::vector<std::string> labels;
    std::string legend;
    for (size_t i = 0; i < es.size(); i++) {
      std::vector<Image> row;
      for (int s : sizes) row.push_back(first_frame(cat.build(es[i]->id, params_json(a), hs, seed, s), s));
      cells.push_back(row);
      labels.push_back(es[i]->id);
      legend += std::to_string(i) + "\t" + es[i]->id + "\t" + es[i]->label_es + "\n";
    }
    std::string out = opt(a, "--out", "sheet.png");
    const int cols = has(a, "--cols") ? (int)to_long(opt(a, "--cols"), "--cols") : (sizes.size() > 1 ? 2 : 6);
    write_png(out, labeled_sheet(cells, labels, cols, sizes));
    write_text(out + ".txt", legend);
    std::printf("%zu entradas -> %s (índice en %s.txt)\n", es.size(), out.c_str(), out.c_str());
    return 0;
  }
  if (sub == "export") {
    if (arg.empty()) die("catalog export espera un directorio de salida");
    const int variants = has(a, "--variants") ? (int)to_long(opt(a, "--variants"), "--variants") : 0;
    SessionOptions so = session_options(a);
    if (!has(a, "--dirs")) so.ndirs = 8;
    const int px = so.size ? so.size : 32;
    double t = now();
    int n = 0;
    Json index = Json::array();
    for (const CatalogEntry& e : cat.entries()) {
      for (int v = 0; v <= variants; v++) {
        const std::string id = v ? e.id + "_v" + std::to_string(v) : e.id;
        std::shared_ptr<Asset> asset = cat.build(e.id, Json::object(), v > 0, (uint64_t)v, px);
        Session s(asset, v > 0, (uint64_t)v, so);
        FrameSet fs = s.render_all(so.jobs);
        std::string c = e.category;
        if (c.empty()) c = cat.recipes().get(e.recipe).category;
        const std::string dir = join(join(arg, safe_path(c)), id);
        write_all(s, fs, dir, id, true, opt(a, "--res-path", "res://") + safe_path(c) + "/" + id + "/");
        Json ie = Json::object();
        ie.set("id", id); ie.set("entry", e.id); ie.set("category", c); ie.set("label_es", e.label_es);
        ie.set("seed", v); ie.set("dir", safe_path(c) + "/" + id);
        index.push(ie);
        n++;
      }
    }
    write_text(join(arg, "index.json"), index.dump(1));
    std::printf("%d objetos exportados en %.2fs -> %s\n", n, now() - t, arg.c_str());
    return 0;
  }
  die("subcomando de catalog desconocido: " + sub);
}

// ---------------------------------------------------------------- tiles
TileCatalog load_tiles(const Args& a) {
  TileCatalog c;
  std::string dir = opt(a, "--catalog");
  if (dir.empty()) { const char* e = std::getenv("PIXMOTOR_CATALOG"); dir = e ? e : "catalog"; }
  c.load_dir(dir);
  return c;
}
void write_png_image(const std::string& path, const Image& im) {
  const auto png = encode_png(im.rgba.data(), im.w, im.h);
  write_file(path, png.data(), png.size());
}
std::string dir_of(const std::string& path) {
  const size_t p = path.find_last_of("/\\");
  return p == std::string::npos ? "" : path.substr(0, p);
}
void ensure_dir(const std::string& d) {
  if (d.empty()) return;
  std::string cur;
  for (size_t i = 0; i <= d.size(); i++) {
    if (i == d.size() || d[i] == '/') { if (!cur.empty()) PM_MKDIR(cur.c_str()); }
    if (i < d.size()) cur += d[i];
  }
}
Json state_overrides(const std::string& st) {
  Json ov = Json::object();
  if (st.empty()) return ov;
  const BiomeState s = biome_default_state(st);
  for (const auto& m : s.weathering.members()) ov.set(m.first, m.second);
  return ov;
}

Json overrides_from(const Args& a) {
  Json ov = state_overrides(opt(a, "--state"));
  for (const std::string& kv : a.params) {
    const size_t p = kv.find('=');
    if (p == std::string::npos) die("--param espera K=V");
    ov.set(kv.substr(0, p), auto_value(kv.substr(p + 1)));
  }
  return ov;
}

// tiles entries list|info|sheet|render
int cmd_tile_entries(const Args& a, TileCatalog& cat) {
  if (a.pos.size() < 2) die("tiles entries espera un subcomando: list, info, sheet, render");
  const std::string sub = a.pos[1];
  const std::string arg = a.pos.size() > 2 ? a.pos[2] : "";
  const int px = has(a, "--size") ? (int)to_long(opt(a, "--size"), "--size") : 16;
  const uint64_t seed = has(a, "--seed") ? to_seed(opt(a, "--seed")) : 1;
  const int scale = has(a, "--scale") ? (int)to_long(opt(a, "--scale"), "--scale") : 0;
  if (!cat.load_issues.empty())
    std::fprintf(stderr, "aviso: %zu errores de carga en entradas de tile (ejecuta 'tiles validate' para verlos)\n", cat.load_issues.size());
  if (sub == "list") {
    const Json l = cat.entries_list_json(opt(a, "--category"), true);
    for (const Json& e : l.items())
      std::printf("  %-38s %-8s %-8s %-22s %s%s\n", e.get("id").str().c_str(), e.get("kind").str().c_str(), e.get("type").str().c_str(), e.get("category").str().c_str(),
                  e.get("label_es").str().c_str(), e.has("error") ? "  [ERROR]" : "");
    std::printf("%zu entradas\n", l.size());
    return 0;
  }
  if (arg.empty()) die("tiles entries " + sub + " espera un argumento (" + std::string(sub == "sheet" ? "categoría" : "id de entrada") + ")");
  if (sub == "info") {
    std::printf("%s\n", cat.entry_info(arg).dump(1).c_str());
    return 0;
  }
  if (sub == "sheet") {
    if (!has(a, "--out")) die("falta --out");
    if (px != 16 && px != 24 && px != 32) die("tiles entries sheet admite --size 16, 24 o 32");
    const double t0 = now();
    const int sc = scale ? scale : (px <= 24 ? 3 : 2);
    const Image sh = cat.entries_sheet(arg == "all" ? "" : arg, px, seed, sc, has(a, "--cols") ? (int)to_long(opt(a, "--cols"), "--cols") : 0);
    ensure_dir(dir_of(opt(a, "--out")));
    write_png_image(opt(a, "--out"), sh);
    std::printf("hoja de '%s' a %d px (%dx%d) en %.0f ms -> %s\n", arg.c_str(), px, sh.w, sh.h, (now() - t0) * 1000, opt(a, "--out").c_str());
    return 0;
  }
  if (sub == "render") {
    if (!has(a, "--out")) die("falta --out");
    Json ov = Json::object();
    for (const std::string& kv : a.params) {
      const size_t p = kv.find('=');
      if (p == std::string::npos) die("--param espera K=V");
      ov.set(kv.substr(0, p), auto_value(kv.substr(p + 1)));
    }
    const double t0 = now();
    const EntryBuild b = cat.entry_build(arg, ov, seed, px);
    const int sc = scale ? scale : (px == 16 ? 8 : (px <= 32 ? 4 : 2));
    ensure_dir(dir_of(opt(a, "--out")));
    if (b.type == "tile") {
      std::vector<Image> items;
      items.push_back(cat.entry_swatch(b));
      Image m;
      m.w = m.h = px * 3;
      m.rgba.assign((size_t)m.w * (size_t)m.h * 4, 0);
      for (int y = 0; y < 3; y++) for (int x = 0; x < 3; x++) blit_over(m, b.tile.frames[0], x * px, y * px);
      items[0] = m;
      for (const Image& f : b.tile.frames) items.push_back(f);
      write_png_image(opt(a, "--out"), tile_sheet(items, std::min<int>(4, (int)items.size()), std::max(1, sc / 2), 4));
      if (flag(a, "--gif") && b.tile.frames.size() > 1) {
        std::vector<Image> up;
        for (const Image& f : b.tile.frames) up.push_back(upscale(f, sc));
        const auto gif = encode_gif(up, std::max(1, (int)std::lround(100.0 / std::max(1.0, b.tile.fps))));
        write_file(opt(a, "--out") + ".gif", gif.data(), gif.size());
      }
    } else if (b.type == "wall" || b.type == "feature") {
      write_png_image(opt(a, "--out"), upscale(wall_sheet(b.wall), std::max(1, sc / 2)));
    } else {
      write_png_image(opt(a, "--out"), tile_sheet({cat.entry_swatch(b)}, 1, std::max(1, sc / 2), 4));
    }
    std::printf("%s (%s) a %d px, semilla %llu: %zu colores, %.0f ms -> %s\n", arg.c_str(), b.type.c_str(), px, (unsigned long long)seed, b.palette.size(), (now() - t0) * 1000, opt(a, "--out").c_str());
    return 0;
  }
  die("subcomando de tiles entries desconocido: " + sub);
}

int cmd_tiles(const Args& a) {
  if (a.pos.empty()) die("tiles espera un subcomando: list, render, autotile, wall, biome, preview-map, validate, ramps");
  const std::string sub = a.pos[0];
  const std::string arg = a.pos.size() > 1 ? a.pos[1] : "";
  const int px = has(a, "--size") ? (int)to_long(opt(a, "--size"), "--size") : 16;
  const uint64_t seed = has(a, "--seed") ? to_seed(opt(a, "--seed")) : 1;
  const int scale = has(a, "--scale") ? (int)to_long(opt(a, "--scale"), "--scale") : 0;
  if (sub == "ramps") {
    for (const auto& n : tile_ramp_names()) {
      std::printf("%-14s", n.c_str());
      for (const Rgb& c : tile_ramp(n)) std::printf(" %s", hex_string(c).c_str());
      std::printf("\n");
    }
    std::printf("generadores:");
    for (const auto& n : gen_names()) std::printf(" %s", n.c_str());
    std::printf("\nornamentos de muro:");
    for (const auto& n : wall_feature_names()) std::printf(" %s", n.c_str());
    std::printf("\n");
    return 0;
  }
  TileCatalog cat = load_tiles(a);
  // --style pixel|toon es el estilo gráfico; en autotile los demás valores son el preajuste de borde (--art pixel también vale)
  cat.pixel = opt(a, "--style") == "pixel" || opt(a, "--art") == "pixel";
  if (sub != "autotile" && has(a, "--style") && opt(a, "--style") != "pixel" && opt(a, "--style") != "toon") die("--style: toon|pixel");
  if (has(a, "--transitions")) {
    const std::string tr = opt(a, "--transitions");
    if (tr != "organic" && tr != "blocks") die("--transitions: organic|blocks");
    cat.organic = tr == "organic";
  }
  if (sub == "scatter") {
    if (!has(a, "--out")) die("falta --out");
    if (!tile_px_ok(px)) die("--size: 16, 24, 32 o 64");
    ensure_dir(dir_of(opt(a, "--out")));
    write_png_image(opt(a, "--out"), scatter_sheet(px, seed, 10, scale ? scale : 4));
    std::printf("hoja de detalles a %d px -> %s\n", px, opt(a, "--out").c_str());
    return 0;
  }
  if (has(a, "--jobs")) cat.jobs = (int)to_long(opt(a, "--jobs"), "--jobs");
  if (sub == "entries") return cmd_tile_entries(a, cat);
  if (sub == "list") {
    std::printf("recetas de tile:\n");
    const Json listing = cat.list_json(opt(a, "--category"));
    for (const Json& e : listing.items())
      std::printf("  %-28s %-6s %-22s %s\n", e.get("id").str().c_str(), e.get("kind").str().c_str(), e.get("category").str().c_str(), e.get("label_es").str().c_str());
    std::printf("entradas de tile: %zu (tiles entries list)\n", cat.entry_order.size());
    std::printf("biomas:\n");
    for (const auto& id : cat.biome_order) std::printf("  %-16s %s\n", id.c_str(), cat.biome(id).label_es.c_str());
    return 0;
  }
  if (sub == "validate") {
    int errors = 0;
    const Json rep = cat.validate(&errors);
    std::printf("tiles validate: %lld recetas, %lld entradas, %lld biomas, %lld construcciones en %.1fs: %d errores, %lld avisos\n", (long long)rep.get("recipes").as_int(),
                (long long)rep.get("entries").as_int(), (long long)rep.get("biomes").as_int(), (long long)rep.get("builds").as_int(), rep.get("seconds").num(), errors, (long long)rep.get("warnings").as_int());
    const Json issues = rep.get("issues");
    for (const Json& i : issues.items())
      std::printf("  [%s] %s: %s\n", i.get("severity").str().c_str(), i.get("where").str().c_str(), i.get("message").str().c_str());
    if (has(a, "--out")) write_text(opt(a, "--out"), rep.dump(1));
    return errors ? 1 : 0;
  }
  if (arg.empty()) die("tiles " + sub + " espera un argumento (receta o bioma)");
  if (sub == "render") {
    if (!has(a, "--out")) die("falta --out");
    Json ov = overrides_from(a);
    const TileRecipe& R = cat.recipe(arg);
    if (R.kind == "wall") {
      // un muro se previsualiza como su textura de frente
    }
    const double t0 = now();
    const TileOut o = cat.render(arg, ov, seed, px);
    const int sc = scale ? scale : (px == 16 ? 8 : (px <= 32 ? 4 : 2));
    // hoja: frames sueltos y un mosaico 3x3 del primero (comprueba que no hay costuras)
    std::vector<Image> items;
    for (const Image& f : o.frames) items.push_back(f);
    Image mosaic;
    mosaic.w = mosaic.h = px * 3;
    mosaic.rgba.assign((size_t)mosaic.w * (size_t)mosaic.h * 4, 0);
    for (int y = 0; y < 3; y++) for (int x = 0; x < 3; x++) blit_over(mosaic, o.frames[0], x * px, y * px);
    items.insert(items.begin(), mosaic);
    ensure_dir(dir_of(opt(a, "--out")));
    write_png_image(opt(a, "--out"), tile_sheet(items, std::min<int>(4, (int)items.size()), std::max(1, sc / 2), 4));
    if (flag(a, "--gif") && o.frames.size() > 1) {
      std::vector<Image> up;
      for (const Image& f : o.frames) up.push_back(upscale(f, sc));
      const auto gif = encode_gif(up, std::max(1, (int)std::lround(100.0 / std::max(1.0, o.fps))));
      write_file(opt(a, "--out") + ".gif", gif.data(), gif.size());
    }
    std::printf("%s a %d px: %d frame(s), %zu colores, %.0f ms -> %s\n", arg.c_str(), px, (int)o.frames.size(), o.palette.size(), (now() - t0) * 1000, opt(a, "--out").c_str());
    return 0;
  }
  if (sub == "autotile") {
    if (a.pos.size() < 3) die("tiles autotile espera <A> <B|none>");
    if (!has(a, "--out")) die("falta --out");
    Json spec = Json::object();
    if (has(a, "--spec")) {
      std::string err;
      const std::string t = opt(a, "--spec");
      if (!Json::parse(t.data(), t.size(), spec, err)) die("--spec: " + err);
    }
    if (has(a, "--style") && opt(a, "--style") != "pixel" && opt(a, "--style") != "toon") spec.set("style", opt(a, "--style"));
    if (has(a, "--trim-ramp")) spec.set("trim_ramp", opt(a, "--trim-ramp"));
    if (has(a, "--mode")) spec.set("mode", opt(a, "--mode"));
    if (has(a, "--inset")) spec.set("inset", to_double(opt(a, "--inset"), "--inset"));
    Json ova = state_overrides(opt(a, "--state"));
    const std::string b = a.pos[2] == "none" ? "" : a.pos[2];
    const AutoSet as = cat.autotile(arg, b, ova, ova, spec, seed, px);
    const int sc = scale ? scale : (px == 16 ? 4 : (px <= 32 ? 2 : 1));
    ensure_dir(dir_of(opt(a, "--out")));
    write_png_image(opt(a, "--out"), autoset_sheet(as, sc));
    if (has(a, "--tres")) {
      const std::string png_name = "autotile.png";
      write_png_image(dir_of(opt(a, "--tres")).empty() ? png_name : dir_of(opt(a, "--tres")) + "/" + png_name, as.atlas);
      TsSource ts;
      ts.png = png_name; ts.px = px; ts.w = as.atlas.w; ts.h = as.atlas.h; ts.mode = as.spec.mode; ts.fps = as.fps;
      const int ta = 0, tb = b.empty() ? -1 : 1;
      for (const AutoCell& c : as.cells) {
        TsTile t;
        t.ax = c.ax; t.ay = c.ay; t.frames = as.frames; t.terrain = ta;
        const int nb = as.spec.mode == "blob47" ? 8 : 4;
        for (int k = 0; k < nb; k++) t.bits.push_back((c.mask & (1 << k)) ? ta : tb);
        ts.tiles.push_back(t);
      }
      std::vector<TsTerrain> terr = {{arg, Rgb{{90, 160, 80}}}};
      if (!b.empty()) {
        terr.push_back({b, Rgb{{140, 110, 80}}});
        TsTile full;
        full.ax = (as.cols * as.frames) % 64; full.ay = as.rows;   // el tile B completo no está en el atlas: se omite
        (void)full;
      }
      write_text(opt(a, "--tres"), godot_tileset_tres({ts}, terr, opt(a, "--res-path", "res://tiles/"), px, false));
    }
    std::printf("autotile %s sobre %s: %zu piezas (%s), %d px, %zu colores -> %s\n", arg.c_str(), b.empty() ? "transparente" : b.c_str(), as.cells.size(),
                as.spec.mode.c_str(), px, as.palette.size(), opt(a, "--out").c_str());
    return 0;
  }
  if (sub == "wall") {
    if (!has(a, "--out")) die("falta --out");
    const int h = has(a, "--height") ? (int)to_long(opt(a, "--height"), "--height") : 2;
    Json ov = overrides_from(a);
    const WallPieces w = build_wall(cat, arg, ov, seed, px, h);
    ensure_dir(dir_of(opt(a, "--out")));
    const Image sheet = wall_sheet(w);
    const int sc = scale ? scale : 1;
    write_png_image(opt(a, "--out"), sc > 1 ? upscale(sheet, sc) : sheet);
    std::printf("muro %s: tapa de %zu piezas, %zu frentes, %zu ornamentos, altura %d, %d px -> %s\n", arg.c_str(), w.caps.cells.size(), w.face.size(),
                w.features.size(), h, px, opt(a, "--out").c_str());
    return 0;
  }
  if (sub == "biome" || sub == "preview-map") {
    if (!has(a, "--out")) die("falta --out");
    const std::string state = opt(a, "--state", "nuevo");
    const double t0 = now();
    const TilePack p = cat.build_pack(arg, state, px, seed);
    const double tb = now() - t0;
    if (sub == "biome") {
      export_pack(p, opt(a, "--out"), opt(a, "--res-path", "res://tiles/"));
      const int sc = scale ? scale : 2;
      write_png_image(join(opt(a, "--out"), arg + "_" + state + "_" + std::to_string(px) + "_preview.png"), upscale(preview_map(p, seed), sc));
      std::printf("bioma %s (%s) a %d px: %zu atlas, %zu terrenos, %zu colores, %.0f ms -> %s\n", arg.c_str(), state.c_str(), px, p.sources.size(), p.terrains.size(),
                  p.palette.size(), tb * 1000, opt(a, "--out").c_str());
      return 0;
    }
    const int sc = scale ? scale : (px <= 24 ? 3 : (px == 32 ? 2 : 1));
    ensure_dir(dir_of(opt(a, "--out")));
    write_png_image(opt(a, "--out"), upscale(preview_map(p, seed), sc));
    if (flag(a, "--gif")) {
      std::vector<Image> fr;
      for (const Image& f : preview_map_frames(p, seed)) fr.push_back(upscale(f, sc));
      const auto gif = encode_gif(fr, 16);
      write_file(opt(a, "--out") + ".gif", gif.data(), gif.size());
    }
    std::printf("mapa de %s (%s) a %d px -> %s (%.0f ms)\n", arg.c_str(), state.c_str(), px, opt(a, "--out").c_str(), tb * 1000);
    return 0;
  }
  die("subcomando de tiles desconocido: " + sub);
}

}  // namespace

// ---------------------------------------------------------------- pack
int cmd_pack(const Args& a) {
  if (!has(a, "--out")) die("pack espera --out DIR");
  PackRequest rq;
  rq.out = opt(a, "--out");
  rq.res = has(a, "--res") ? (int)to_long(opt(a, "--res"), "--res") : (has(a, "--size") ? (int)to_long(opt(a, "--size"), "--size") : 32);
  rq.seed = has(a, "--seed") ? to_seed(opt(a, "--seed")) : 1;
  rq.biome_state = opt(a, "--state", "nuevo");
  if (has(a, "--ids")) {
    const std::string v = opt(a, "--ids");
    if (file_exists(v)) {   // un id por línea (o lista JSON)
      const std::string txt = read_file(v);
      Json j; std::string err;
      if (Json::parse(txt.data(), txt.size(), j, err) && j.is_array()) { for (const Json& x : j.items()) rq.ids.push_back(x.str()); }
      else {
        std::string cur;
        for (char c : txt + "\n") { if (c == '\n' || c == '\r' || c == ',') { size_t b = cur.find_first_not_of(" \t"); if (b != std::string::npos && cur[b] != '#') rq.ids.push_back(cur.substr(b, cur.find_last_not_of(" \t") - b + 1)); cur.clear(); } else cur += c; }
      }
    } else rq.ids = split_csv(v);
  }
  if (has(a, "--categories")) rq.categories = split_csv(opt(a, "--categories"));
  if (has(a, "--characters")) rq.characters = split_csv(opt(a, "--characters"));
  if (has(a, "--keep-anims")) rq.keep_anims = split_csv(opt(a, "--keep-anims"));
  if (has(a, "--max-sheet-kb")) rq.max_sheet_kb = (int)to_long(opt(a, "--max-sheet-kb"), "--max-sheet-kb");
  rq.blocks_dir = catalog_dir(a);
  if (has(a, "--blocks")) rq.blocks = split_csv(opt(a, "--blocks"));
  if (has(a, "--tiles")) rq.tiles = split_csv(opt(a, "--tiles"));
  if (has(a, "--biome")) rq.biomes = split_csv(opt(a, "--biome"));
  const int jobs = has(a, "--jobs") ? (int)to_long(opt(a, "--jobs"), "--jobs") : 0;
  rq.jobs = jobs > 0 ? jobs : session_options(a).jobs;
  Catalog cat = load_catalog(a);
  TileCatalog tc;
  const bool need_tiles = !rq.tiles.empty() || !rq.biomes.empty();
  if (has(a, "--style") && opt(a, "--style") != "pixel" && opt(a, "--style") != "toon") die("--style: toon|pixel");
  rq.pixel = opt(a, "--style") == "pixel";
  if (has(a, "--transitions") && opt(a, "--transitions") != "organic" && opt(a, "--transitions") != "blocks") die("--transitions: organic|blocks");
  if (need_tiles) { tc = load_tiles(a); tc.pixel = rq.pixel; tc.organic = opt(a, "--transitions") == "organic"; }
  const double t0 = now();
  try {
    const PackSummary sm = build_pack(cat, need_tiles ? &tc : nullptr, rq, [](const std::string& m) { std::fprintf(stderr, "%s\n", m.c_str()); });
    std::printf("paquete res %d (%g px/m): %d sprites, %d personajes, %d tiles, %d biomas, %.1f MiB en %.1fs -> %s/manifest.json\n", rq.res, rq.res / 2.0,
                sm.sprites, sm.characters, sm.tiles, sm.biomes, (double)sm.bytes / 1048576.0, now() - t0, rq.out.c_str());
    if (sm.blocks) std::printf("bloques de construcción: %d hojas, %.1f KiB\n", sm.blocks, (double)sm.block_bytes / 1024.0);
  } catch (const Error& e) { die(e.what()); }
  return 0;
}

int main(int argc, char** argv) {
  try {
    Args a = parse_args(argc, argv);
    if (has(a, "--grade")) {          // color global de todo lo que se escriba (render, tiles y pack)
      if (opt(a, "--grade") != "vivid") die("--grade: vivid");
      set_png_vivid(true);
    }
    if (a.cmd == "render") return cmd_render(a);
    if (a.cmd == "preview") return cmd_preview(a);
    if (a.cmd == "variants") return cmd_variants(a);
    if (a.cmd == "export-asset") return cmd_export_asset(a);
    if (a.cmd == "bench") return cmd_bench(a);
    if (a.cmd == "catalog") return cmd_catalog(a);
    if (a.cmd == "tiles") return cmd_tiles(a);
    if (a.cmd == "audio") {
      AudioOptions o;
      o.catalog = catalog_dir(a);
      o.out = opt(a, "--out");
      if (has(a, "--seed")) o.seed = to_seed(opt(a, "--seed"));
      if (has(a, "--variants")) o.variants = (int)to_long(opt(a, "--variants"), "--variants");
      if (has(a, "--jobs")) o.jobs = (int)to_long(opt(a, "--jobs"), "--jobs");
      return cmd_audio(a.pos.empty() ? "" : a.pos[0], a.pos.size() > 1 ? a.pos[1] : "", o);
    }
    if (a.cmd == "sizes") return cmd_sizes(a);
    if (a.cmd == "pack") return cmd_pack(a);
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
