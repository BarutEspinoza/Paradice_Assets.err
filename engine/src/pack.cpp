// © 2026 Byleem Codex.
#include "pack.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include <filesystem>
#include <fstream>
#include <set>
#include "archetypes.hpp"
#include "blocks.hpp"
#include "export.hpp"
#include "persona.hpp"
#include "pixelart.hpp"
#include "palette.hpp"
#include <map>
#include <cstdlib>
#include "session.hpp"

namespace pm {

namespace {

void write_bytes(const std::string& path, const void* data, size_t n) {
  std::filesystem::create_directories(std::filesystem::path(path).parent_path());
  std::ofstream f(path, std::ios::binary);
  if (!f) throw Error(E_IO, "no se pudo escribir " + path);
  f.write((const char*)data, (std::streamsize)n);
}

size_t write_png_file(const std::string& path, const Image& im) {
  const std::vector<uint8_t> png = encode_png(im.rgba.data(), im.w, im.h);
  write_bytes(path, png.data(), png.size());
  return png.size();
}

Image hstrip(const std::vector<Image>& fr) {
  Image o;
  if (fr.empty()) return o;
  o.w = 0; o.h = fr[0].h;
  for (const Image& f : fr) o.w += f.w;
  o.rgba.assign((size_t)o.w * (size_t)o.h * 4, 0);
  int x0 = 0;
  for (const Image& f : fr) {
    for (int y = 0; y < f.h && y < o.h; y++) std::memcpy(&o.rgba[((size_t)y * (size_t)o.w + (size_t)x0) * 4], &f.rgba[(size_t)y * (size_t)f.w * 4], (size_t)f.w * 4);
    x0 += f.w;
  }
  return o;
}

bool is_break_anim(const std::string& name, const std::string& effect) {
  static const std::set<std::string> names = {"break", "crack", "cracking", "shatter", "fall", "destroy", "burn", "hit"};
  return !effect.empty() || names.count(name) > 0;
}
bool is_destruction_anim(const std::string& name, const std::string& effect) {
  static const std::set<std::string> names = {"break", "crack", "cracking", "shatter", "fall", "destroy"};
  return !effect.empty() ? effect == "shatter" || name == "cracking" || name == "crack" : names.count(name) > 0;
}

std::string safe_id(std::string s) {
  for (char& c : s) if (c == '/' || c == '\\' || c == ':' || c == ' ') c = '_';
  return s;
}

struct SpriteSheet {
  Image img;
  int fw = 0, fh = 0, views = 8;
  std::vector<int> view_map;      // vista lógica k (0..7) -> fila almacenada
  Json anims = Json::object();
  Json info;                      // size_m, anchor, ...
  bool breakable = false;
  std::vector<std::string> break_anims;
};

bool frames_equal(const FrameSet& fs, size_t ci, size_t a, size_t b) {
  for (size_t f = 0; f < fs.data[ci][a].size(); f++)
    if (fs.data[ci][a][f] != fs.data[ci][b][f]) return false;
  return true;
}

// Vistas únicas: 1 si las 8 vistas son idénticas en todos los clips; 4 si la vista k+4 repite la k (simetría de 180 grados).
int unique_views(const FrameSet& fs, size_t nclips, size_t ndirs) {
  if (ndirs != 8) return (int)ndirs;
  bool all_same = true, half = true;
  for (size_t ci = 0; ci < nclips; ci++) {
    for (size_t k = 1; k < 8 && all_same; k++) if (!frames_equal(fs, ci, 0, k)) all_same = false;
    for (size_t k = 0; k < 4 && half; k++) if (!frames_equal(fs, ci, k, k + 4)) half = false;
  }
  return all_same ? 1 : (half ? 4 : 8);
}

SpriteSheet make_sheet(const std::shared_ptr<Asset>& asset, const SessionOptions& so0, int forced_views, const std::vector<std::string>& keep = {}) {
  SessionOptions so = so0;
  so.real_scale = true;
  so.ndirs = 8;
  // solo las animaciones propias del asset (sin las transiciones generadas)
  so.anims.clear();
  const Json anl = asset_animations(*asset);
  Json effects = Json::object();
  for (const Json& a : anl.items()) {
    const std::string nm = a.get("name").str();
    if (!keep.empty() && std::find(keep.begin(), keep.end(), nm) == keep.end()) continue;
    so.anims.push_back(nm); effects.set(nm, a.get("effect"));
  }
  if (so.anims.empty())   // la lista blanca no coincide con ninguna animación: se conservan todas
    for (const Json& a : anl.items()) { so.anims.push_back(a.get("name").str()); effects.set(a.get("name").str(), a.get("effect")); }
  Session s(asset, false, 0, so);
  FrameSet fs = s.render_all(so.jobs);
  SpriteSheet sh;
  sh.fw = s.width(); sh.fh = s.height();
  const size_t nc = s.clip_count(), nd = s.dirs.size();
  int uv = unique_views(fs, nc, nd);
  if (forced_views == 1 || forced_views == 4) uv = std::min(uv == 8 ? forced_views : uv, forced_views);
  sh.views = uv;
  for (int k = 0; k < 8; k++) sh.view_map.push_back(uv == 1 ? 0 : (uv == 4 ? k % 4 : k));
  int cols = 0;
  for (size_t ci = 0; ci < nc; ci++) cols = std::max(cols, s.clip(ci).frames);
  sh.img.w = sh.fw * cols;
  sh.img.h = sh.fh * (int)nc * uv;
  sh.img.rgba.assign((size_t)sh.img.w * (size_t)sh.img.h * 4, 0);
  for (size_t ci = 0; ci < nc; ci++) {
    const Clip& c = s.clip(ci);
    for (int v = 0; v < uv; v++)
      for (int f = 0; f < c.frames; f++) {
        const std::vector<uint8_t>& src = fs.data[ci][(size_t)v][(size_t)f];
        const int row = (int)ci * uv + v;
        for (int y = 0; y < sh.fh; y++)
          std::memcpy(&sh.img.rgba[((size_t)(row * sh.fh + y) * (size_t)sh.img.w + (size_t)f * (size_t)sh.fw) * 4], &src[(size_t)y * (size_t)sh.fw * 4], (size_t)sh.fw * 4);
      }
    const std::string eff = effects.has(c.name) ? effects.get(c.name).str() : "";
    Json e = Json::object();
    e.set("row", (int)ci * uv);
    e.set("frames", c.frames);
    e.set("fps", c.fps_int ? Json((int64_t)c.fps) : Json(c.fps));
    e.set("loop", c.loop);
    if (!eff.empty()) e.set("effect", eff);
    const bool brk = is_break_anim(c.name, eff);
    if (brk) e.set("break", true);
    if (is_destruction_anim(c.name, eff)) { sh.breakable = true; sh.break_anims.push_back(c.name); }
    sh.anims.set(c.name, e);
  }
  Json sm = Json::array();
  for (int i = 0; i < 3; i++) sm.push(py_round_digits(s.size_m[i], 3));
  sh.info = Json::object();
  sh.info.set("size_m", sm);
  const RenderConfig& cfg = s.renderer->config();
  sh.info.set("anchor_px", Json::vec3(cfg.anchor[0], cfg.anchor[1], 0));
  Json ap = Json::array(); ap.push(cfg.anchor[0]); ap.push(cfg.anchor[1]);
  sh.info.set("anchor_px", ap);
  return sh;
}

Json sprite_json(const std::string& id, const std::string& label, const std::string& category, const std::string& png, const SpriteSheet& sh,
                 const std::vector<std::string>& tags) {
  Json o = Json::object();
  o.set("id", id);
  o.set("label_es", label);
  o.set("category", category);
  o.set("png", png);
  o.set("frame_w", sh.fw);
  o.set("frame_h", sh.fh);
  o.set("views", sh.views);
  Json vm = Json::array();
  for (int v : sh.view_map) vm.push(v);
  o.set("view_map", vm);
  o.set("anims", sh.anims);
  o.set("size_m", sh.info.get("size_m"));
  o.set("anchor_px", sh.info.get("anchor_px"));
  o.set("breakable", sh.breakable);
  if (!sh.break_anims.empty()) { Json b = Json::array(); for (const auto& n : sh.break_anims) b.push(n); o.set("break_anims", b); }
  Json t = Json::array();
  std::set<std::string> seen;
  for (const auto& x : tags) if (seen.insert(x).second) t.push(x);
  o.set("tags", t);
  return o;
}

std::string role_kind(const std::string& role) {
  if (role == "water") return "liquid";
  if (role == "edge" || role.rfind("decor", 0) == 0) return "decal";
  if (role == "rock") return "rock";
  if (role == "wall") return "wall";
  return "floor";
}

// Atlas orgánicos y detalles de un bioma en tiles/<bioma>.*; devuelve la tabla de reglas con rutas relativas al paquete.
Json organic_json(const TilePack& p, const std::string& out, const std::string& base, size_t& bytes) {
  const std::string dir = out + "/tiles";
  std::filesystem::create_directories(dir);
  export_organic(p, dir, base);
  const std::string table = dir + "/" + base + "_organico.json";
  std::string text, err;
  {
    std::ifstream f(table, std::ios::binary);
    text.assign(std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>());
  }
  Json j;
  if (!Json::parse(text.data(), text.size(), j, err)) throw Error(E_IO, table + ": " + err);
  std::filesystem::remove(table);   // la tabla va dentro del manifest
  auto rel = [&](Json& o, const char* key) {
    if (!o.has(key)) return;
    const std::string nm = o.get(key).str();
    bytes += (size_t)std::filesystem::file_size(dir + "/" + nm);
    o.set(key, "tiles/" + nm);
  };
  rel(j, "orilla");
  rel(j, "interior");
  Json layers = Json::array();
  for (const Json& x : j.get("capas").items()) {
    Json o = x;
    rel(o, "superbloque");
    rel(o, "atlas");
    layers.push(o);
  }
  j.set("capas", layers);
  Json rules = Json::array();
  const Json& det = j.get("detalles");
  for (size_t i = 0; i < det.items().size(); i++) {
    Json o = det.items()[i];
    rel(o, "atlas");
    o.set("impulso", p.organic.scatter[i].boost);
    o.set("solo_cerca", p.organic.scatter[i].only);
    rules.push(o);
  }
  j.set("detalles", rules);
  return j;
}

// ---------------------------------------------------------------- acantilados píxel (terrazas y montañas del borde)
// Texturas periódicas dibujadas píxel a píxel: cuerpo (estratos, grietas, piedras), labio superior (pasto/nieve que
// cuelga), pie (sombra, escombros) y borde de la cima. Todo envuelve en X (y el cuerpo también en Y).
struct CliffStyle {
  uint32_t rock[5];    // de oscuro a claro
  uint32_t accent[3];  // piedras incrustadas
  uint32_t lip[4];     // vegetación o nieve del labio
  int snow;            // 0 nada, 1 repisas nevadas y carámbanos
  int roots;
  int blocky;          // bloques grandes (montaña)
};

inline uint32_t crnd(uint32_t a, uint32_t b, uint32_t salt) {
  uint32_t h = a * 374761393u + b * 668265263u + salt * 2246822519u + 12345u;
  h = (h ^ (h >> 13)) * 1274126177u;
  return h ^ (h >> 16);
}
// ruido de valor periódico (periodo en celdas)
inline double cnoise(double x, double y, int px, int py, uint32_t salt) {
  const int x0 = (int)std::floor(x), y0 = (int)std::floor(y);
  double fx = x - x0, fy = y - y0;
  fx = fx * fx * (3 - 2 * fx); fy = fy * fy * (3 - 2 * fy);
  auto v = [&](int i, int j) { return (crnd((uint32_t)(((i % px) + px) % px), (uint32_t)(((j % py) + py) % py), salt) & 0xffff) / 65535.0; };
  const double a = v(x0, y0) + (v(x0 + 1, y0) - v(x0, y0)) * fx, b = v(x0, y0 + 1) + (v(x0 + 1, y0 + 1) - v(x0, y0 + 1)) * fx;
  return a + (b - a) * fy;
}

struct Canvas {
  Image im;
  Canvas(int w, int h) { im.w = w; im.h = h; im.rgba.assign((size_t)w * (size_t)h * 4, 0); }
  void put(int x, int y, uint32_t rgb, int a = 255, bool wrapy = false) {
    x = ((x % im.w) + im.w) % im.w;
    if (wrapy) y = ((y % im.h) + im.h) % im.h;
    if (y < 0 || y >= im.h) return;
    uint8_t* p = &im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4];
    p[0] = (uint8_t)(rgb >> 16); p[1] = (uint8_t)(rgb >> 8); p[2] = (uint8_t)rgb; p[3] = (uint8_t)a;
  }
};

Image cliff_body(const CliffStyle& st, uint32_t seed) {
  const int W = 192, H = 48;
  Canvas c(W, H);
  // rocas irregulares (celdas de Voronoi achatadas y deformadas) agrupadas en estratos
  const int nx = st.blocky ? 11 : 15, ny = st.blocky ? 4 : 6;
  const double cw = (double)W / nx, chh = (double)H / ny;
  std::vector<int> id((size_t)W * H);
  for (int y = 0; y < H; y++)
    for (int x = 0; x < W; x++) {
      const double wx = x + (cnoise(x / 8.0, y / 6.0, W / 8, H / 6, seed + 3u) - 0.5) * 7.0;
      const double wy = y + (cnoise(x / 6.0, y / 8.0, W / 6, H / 8, seed + 4u) - 0.5) * 4.0;
      const int gx = (int)std::floor(wx / cw), gy = (int)std::floor(wy / chh);
      double best = 1e9;
      int bid = 0;
      for (int j = gy - 2; j <= gy + 2; j++)
        for (int i = gx - 1; i <= gx + 1; i++) {
          const int mi = ((i % nx) + nx) % nx, mj = ((j % ny) + ny) % ny;
          const double sx = (i + 0.15 + 0.7 * (crnd((uint32_t)mi, (uint32_t)mj, seed + 1u) & 255) / 255.0 + (mj & 1) * 0.5) * cw;
          const double sy = (j + 0.25 + 0.5 * (crnd((uint32_t)mi, (uint32_t)mj, seed + 2u) & 255) / 255.0) * chh;
          const double dx = (wx - sx) * 0.55, dy = wy - sy, d = dx * dx + dy * dy;
          if (d < best) { best = d; bid = mj * nx + mi; }
        }
      id[(size_t)y * W + x] = bid;
    }
  auto at = [&](int x, int y) { return id[(size_t)(((y % H) + H) % H) * W + (((x % W) + W) % W)]; };
  for (int y = 0; y < H; y++)
    for (int x = 0; x < W; x++) {
      const int k = at(x, y);
      int lv = 2;
      const uint32_t r = crnd((uint32_t)k, 3, seed + 5u) % 8;
      if (r < 3) lv = 1;
      if (cnoise(x / 5.0, y / 4.0, W / 5, H / 4, seed + 6u) > 0.68) lv++;
      if (at(x, y - 1) != k) lv = 4;                                  // canto superior iluminado
      else if (at(x, y - 2) != k || at(x - 1, y) != k) lv = std::min(4, lv + 1);
      if (at(x, y + 1) != k || at(x + 1, y) != k) lv = 0;             // junta en sombra
      else if (at(x, y + 2) != k) lv = std::max(0, lv - 1);
      if (st.snow) {   // roca estratificada: vetas horizontales que ordenan la pared y dan escala a la altura
        const double wob = (cnoise(x / 24.0, 0.5, W / 24, 1, seed + 12u) - 0.5) * 4.0;
        const int row = (((int)std::floor(y + wob)) % 16 + 16) % 16;
        lv = std::min(lv, 3);
        if (row == 13) lv = 4;
        else if (row >= 14) lv = 0;
        else if (row < 3) lv = std::max(0, lv - 1);
      }
      // bandas de estratos: tono general
      const double band = cnoise(x / 40.0, y / 8.0, 5, H / 8, seed + 9u);
      if (band < 0.36 && lv > 0) lv--;
      c.put(x, y, st.rock[lv]);
    }
  // piedras incrustadas
  for (int i = 0; i < (st.blocky ? 6 : 12); i++) {
    const int x = (int)(crnd((uint32_t)i, 2, seed + 11u) % W), y = (int)(crnd((uint32_t)i, 3, seed + 11u) % H);
    const int rw = 2 + (int)(crnd((uint32_t)i, 4, seed) % 2), rh = 1 + (int)(crnd((uint32_t)i, 5, seed) % 2);
    for (int dy = -rh; dy <= rh + 1; dy++)
      for (int dx = -rw; dx <= rw; dx++) {
        const double d = (double)dx * dx / (rw * rw + 0.5) + (double)dy * dy / (rh * rh + 0.5);
        if (d <= 1.0) c.put(x + dx, y + dy, st.accent[dy < 0 || (dy == 0 && dx < 0) ? 2 : (dy > 0 ? 0 : 1)], 255, true);
        else if (dy == rh + 1 && std::abs(dx) < rw) c.put(x + dx, y + dy, st.rock[0], 255, true);
      }
  }
  if (st.snow)   // nieve posada en tramos de las repisas
    for (int x = 0; x < W; x++)
      for (int y = 13; y < H; y += 16)
        if (cnoise(x / 9.0, y / 16.0, W / 9 + 1, H / 16, seed + 31u) > 0.55) {
          const int yy = y - (int)std::lround((cnoise(x / 24.0, 0.5, W / 24, 1, seed + 12u) - 0.5) * 4.0);
          c.put(x, yy - 1, st.lip[3], 255, true);
          c.put(x, yy, st.lip[2], 255, true);
          c.put(x, yy + 1, st.lip[0], 255, true);
        }
  return c.im;
}

Image cliff_lip(const CliffStyle& st, uint32_t seed) {
  const int W = 192, H = 14;
  Canvas c(W, H);
  for (int x = 0; x < W; x++) {
    const double n = cnoise(x / 7.0, 0.5, W / 7 + 1, 1, seed + 50u), m = cnoise(x / 3.0, 2.5, W / 3, 4, seed + 51u);
    int d = 2 + (int)(n * 4.0 + m * 2.0);
    if (st.snow) d = 4 + (int)(n * 3.5 + m * 1.5);
    for (int y = 0; y < d; y++) c.put(x, y, st.lip[y == 0 ? 3 : (y >= d - 1 ? 0 : (y < d / 2 ? 2 : 1))]);
    if (st.snow) {   // cornisa: filo blanco grueso y sombra azul suave debajo
      c.put(x, 1, st.lip[3]);
      c.put(x, d, 0x3a5290, 200);
      c.put(x, d + 1, 0x2c3c70, 140);
      c.put(x, d + 2, 0x2c3c70, 80);
      c.put(x, d + 3, 0x2c3c70, 40);
    } else {
      c.put(x, d, st.rock[0], 150);   // sombra bajo el labio
      c.put(x, d + 1, st.rock[0], 80);
    }
    // matas y gotas colgantes / carámbanos
    if (st.snow && crnd((uint32_t)x, 1, seed + 52u) % 9 == 0) {
      const int len = 2 + (int)(crnd((uint32_t)x, 2, seed + 52u) % 5);
      for (int j = 0; j < len && d + j < H; j++) c.put(x, d + j, j < len - 1 ? 0xbfe0f4 : 0x8fb8dc);
      if (len > 3) c.put(x + 1, d, 0x9cc4e4);
    } else if (!st.snow && crnd((uint32_t)x, 1, seed + 52u) % 6 == 0) {
      const int len = 1 + (int)(crnd((uint32_t)x, 2, seed + 52u) % 4);
      for (int j = 0; j < len && d + j < H; j++) c.put(x, d + j, st.lip[j == 0 ? 1 : 0]);
    }
    if (st.roots && crnd((uint32_t)x, 3, seed + 53u) % 17 == 0) {
      int rx = x;
      const int len = 4 + (int)(crnd((uint32_t)x, 4, seed + 53u) % 7);
      for (int j = 0; j < len && d + j < H; j++) {
        c.put(rx, d + j, j < len / 2 ? 0x7a5434 : 0x5a3c28);
        if (crnd((uint32_t)x, (uint32_t)j, seed + 54u) % 3 == 0) rx += (crnd((uint32_t)x, (uint32_t)j, seed + 55u) & 1) ? 1 : -1;
      }
    }
  }
  return c.im;
}

Image cliff_foot(const CliffStyle& st, uint32_t seed) {
  const int W = 192, H = 12;
  Canvas c(W, H);
  for (int x = 0; x < W; x++)
    for (int y = 0; y < H; y++)   // oclusión en bandas
      c.put(x, y, 0x140f1e, y < 4 ? 30 : (y < 8 ? 75 : 125));
  for (int i = 0; i < 46; i++) {   // escombros
    const int x = (int)(crnd((uint32_t)i, 2, seed + 61u) % W), r = 1 + (int)(crnd((uint32_t)i, 3, seed + 61u) % 3);
    const int y = H - 1 - (int)(crnd((uint32_t)i, 4, seed + 61u) % 3);
    for (int dy = -r; dy <= 1; dy++)
      for (int dx = -r; dx <= r; dx++)
        if (dx * dx + dy * dy * 2 <= r * r + 1) c.put(x + dx, y + dy, st.accent[dy < 0 ? 2 : (dy == 0 ? 1 : 0)]);
    if (st.snow && i % 2 == 0)
      for (int dx = -r; dx <= r; dx++) c.put(x + dx, H - 1, st.lip[dx < 0 ? 3 : 2]);
  }
  return c.im;
}

// franja que se apoya sobre la cima: fila 0 = contorno oscuro del escalón, luego canto claro y color hacia dentro
Image cliff_rim(const CliffStyle& st, uint32_t seed) {
  const int W = 192, H = 7;
  Canvas c(W, H);
  for (int x = 0; x < W; x++) {
    const double n = cnoise(x / 5.0, 0.5, W / 5 + 1, 1, seed + 70u);
    const int d = 3 + (int)(n * 3.5);
    c.put(x, 0, st.rock[st.snow ? 1 : 0]);
    c.put(x, 1, st.lip[3]);
    for (int y = 2; y < d && y < H; y++) c.put(x, y, st.lip[y == 2 ? 2 : 1], y == d - 1 ? 170 : 255);
    if (crnd((uint32_t)x, 5, seed + 71u) % 4 == 0 && d < H) c.put(x, d, st.lip[0], 200);
  }
  return c.im;
}

// cima de montaña: roca con grava o nieve con sombras azules (periódica 96x96)
Image mountain_top(const CliffStyle& st, bool snowy, uint32_t seed) {
  const int S = 96;
  Canvas c(S, S);
  static const uint32_t snow[5] = {0x9fb8d8, 0xbdd2ea, 0xdbe8f6, 0xeef5fd, 0xffffff};
  const uint32_t* pal = snowy ? snow : st.rock;
  for (int y = 0; y < S; y++)
    for (int x = 0; x < S; x++) {
      const double n = cnoise(x / 16.0, y / 12.0, 6, 8, seed + 80u) * 0.65 + cnoise(x / 6.0, y / 6.0, 16, 16, seed + 81u) * 0.35;
      int lv = snowy ? (n < 0.38 ? 2 : (n > 0.66 ? 4 : 3)) : (n < 0.34 ? 1 : (n > 0.62 ? 3 : 2));
      c.put(x, y, pal[lv]);
    }
  for (int i = 0; i < (snowy ? 26 : 90); i++) {
    const int x = (int)(crnd((uint32_t)i, 2, seed + 82u) % S), y = (int)(crnd((uint32_t)i, 3, seed + 82u) % S);
    const int r = 1 + (int)(crnd((uint32_t)i, 4, seed + 82u) % (snowy ? 2 : 3));
    for (int dy = -r; dy <= r; dy++)
      for (int dx = -r; dx <= r; dx++)
        if (dx * dx + dy * dy * 2 <= r * r)
          c.put(x + dx, y + dy, snowy ? (dy < 0 ? st.accent[2] : st.accent[1]) : st.accent[dy < 0 || dx < -1 ? 2 : (dy > 0 ? 0 : 1)], 255, true);
    for (int dx = -r + 1; dx <= r; dx++) c.put(x + dx, y + r / 2 + 1, snowy ? pal[1] : st.rock[0], 255, true);
  }
  return c.im;
}

CliffStyle cliff_style(const std::string& kind) {
  if (kind == "nieve")
    return {{0x262f50, 0x3a4a74, 0x50669a, 0x6a82b2, 0x8ea6cc}, {0x343c56, 0x5c6884, 0x8a98b4}, {0x7c9cd0, 0xc4d8f0, 0xe6f1fc, 0xffffff}, 1, 0, 0};
  if (kind == "playa")
    return {{0x7a4a30, 0xa56a3e, 0xc48a52, 0xd9a866, 0xeccb8a}, {0x8c5a38, 0xb98050, 0xe0b878}, {0xb08a50, 0xd8b474, 0xecd296, 0xfae8b6}, 0, 0, 0};
  if (kind == "montana")
    return {{0x262634, 0x424254, 0x5c5c6e, 0x78788a, 0xa0a0ae}, {0x34343e, 0x66626a, 0x928e94}, {0x34343e, 0x66626a, 0x8a8a9a, 0xb8b8c4}, 0, 0, 1};
  if (kind == "montana_nieve")
    return {{0x262a40, 0x404862, 0x586284, 0x747ea0, 0x9ca8c4}, {0x363c54, 0x646e8a, 0x929cb6}, {0x8fb0d8, 0xcadcf2, 0xeaf3fd, 0xffffff}, 1, 0, 1};
  return {{0x2e1c18, 0x4e3224, 0x6b462e, 0x875c3a, 0xa87c4e}, {0x4c4a50, 0x6e6a6c, 0x989090}, {0x2c5c30, 0x3e7a38, 0x589a42, 0x82bc52}, 0, 1, 0};
}

// Atlas de acantilado de un estilo; devuelve {body, lip, foot, rim[, top]} con rutas relativas al paquete.
Json cliff_json(const std::string& kind, const std::string& out, uint64_t seed, size_t& bytes) {
  const CliffStyle st = cliff_style(kind);
  const uint32_t s = (uint32_t)seed * 31u + [&] { uint32_t h = 2166136261u; for (char ch : kind) h = (h ^ (uint8_t)ch) * 16777619u; return h % 100000u; }();
  Json j = Json::object();
  auto add = [&](const char* key, const Image& im) {
    const std::string rel = "tiles/" + kind + "_acantilado_" + key + ".png";
    bytes += write_png_file(out + "/" + rel, im);
    j.set(key, rel);
  };
  add("body", cliff_body(st, s));
  add("lip", cliff_lip(st, s));
  add("foot", cliff_foot(st, s));
  add("rim", cliff_rim(st, s));
  if (kind == "montana") add("top", mountain_top(st, false, s));
  if (kind == "montana_nieve") add("top", mountain_top(st, true, s));
  return j;
}

// ---------------------------------------------------------------- personajes "persona": cuerpo + capas de equipamiento
struct EqItem { const char* slot; const char* id; };
const EqItem kEquipment[] = {
    {"main_hand", "sword"}, {"main_hand", "pickaxe"}, {"main_hand", "axe"}, {"main_hand", "hammer"}, {"main_hand", "staff"},
    {"main_hand", "torch"}, {"main_hand", "hoe"}, {"main_hand", "spear"},
    {"off_hand", "shield_round"}, {"off_hand", "shield_heater"}, {"off_hand", "shield_tower"},
    {"head", "helmet"}, {"head", "miner"}, {"head", "hood"}, {"head", "cap"}, {"head", "straw"}, {"head", "wizard"},
    {"body", "leather"}, {"body", "chain"}, {"body", "plate"},
    {"back", "cape"}, {"back", "backpack"}};
const char* const kSlots[] = {"main_hand", "off_hand", "head", "body", "back"};

std::string* slot_of(PersonaEquip& e, const std::string& s) {
  return s == "main_hand" ? &e.main_hand : s == "off_hand" ? &e.off_hand : s == "head" ? &e.head : s == "body" ? &e.body : &e.back;
}

// Colocación de los clips en la hoja: walk/idle/run empiezan en la columna 0; el resto comparte bloques de 8 filas.
struct Placed { int row, col; };
std::vector<Placed> layout_clips(const Session& s, int cols, int& rows) {
  std::vector<Placed> out;
  int block = 0, col = 0;
  for (size_t ci = 0; ci < s.clip_count(); ci++) {
    const Clip& c = s.clip(ci);
    const bool own = c.name == "walk" || c.name == "idle" || c.name == "run";
    if (col > 0 && (own || col + c.frames > cols)) { block++; col = 0; }
    out.push_back({block * 8, col});
    col += c.frames;
    if (own) { block++; col = 0; }
  }
  rows = (block + (col > 0 ? 1 : 0)) * 8;
  return out;
}

size_t write_sheet(const std::string& path, const Image& im) {
  const std::vector<uint8_t> png = encode_png_indexed(im.rgba.data(), im.w, im.h);
  write_bytes(path, png.data(), png.size());
  return png.size();
}

std::shared_ptr<Asset> equipped_asset(const Json& params, const PersonaEquip& eq) {
  std::shared_ptr<Asset> a = std::make_shared<Asset>(persona_build_equipped(params, eq));
  a->real_scale = 1.0 / a->data.get("meta").get("units_per_m").num();
  return a;
}

// Devuelve la entrada de manifest del personaje y escribe cuerpo, combinación por defecto y capas.
Json persona_character(const std::string& id, const std::string& label, const Json& params, const PackRequest& req, size_t& bytes,
                       const std::function<void(const std::string&)>& say) {
  SessionOptions so;
  so.preset = "completo";
  so.size = req.res;
  so.jobs = req.jobs;
  so.pixel = req.pixel;
  so.real_scale = true;
  so.ndirs = 8;
  const PersonaEquip def = persona_default_loadout(params);
  struct Var { std::string slot, id; PersonaEquip eq; std::shared_ptr<Asset> asset; };
  std::vector<Var> vars;
  {
    Var base;
    base.eq.material = def.material;
    base.asset = equipped_asset(params, base.eq);
    vars.push_back(base);
    std::vector<std::pair<std::string, std::string>> items;
    for (const EqItem& it : kEquipment) items.push_back({it.slot, it.id});
    PersonaEquip d = def;
    for (const char* sl : kSlots) {   // lo propio del personaje siempre está entre las capas
      const std::string v = *slot_of(d, sl);
      if (!v.empty() && std::find(items.begin(), items.end(), std::make_pair(std::string(sl), v)) == items.end()) items.push_back({sl, v});
    }
    for (const auto& it : items) {
      Var v;
      v.slot = it.first; v.id = it.second;
      v.eq.material = def.material;
      *slot_of(v.eq, v.slot) = v.id;
      v.asset = equipped_asset(params, v.eq);
      vars.push_back(v);
    }
  }
  const Json clip_list = asset_animations(*vars[0].asset);
  for (const Json& a : clip_list.items()) so.anims.push_back(a.get("name").str());   // sin transiciones
  double size_m[3] = {0, 0, 0};
  // marco común: el mayor de todas las variantes, para que todas las capas compartan rejilla y ancla
  for (const Var& v : vars) {
    Session s(v.asset, false, 0, so);
    const int ay = (int)s.renderer->config().anchor[1];
    so.frame_w = std::max(so.frame_w, s.width());
    so.frame_h = std::max(so.frame_h, s.height() - ay);   // provisional: parte bajo el ancla
    so.frame_ay = std::max(so.frame_ay, ay);
    if (&v == &vars[0]) for (int i = 0; i < 3; i++) size_m[i] = s.size_m[i];
  }
  so.frame_w += 8;   // margen para las estelas de los tajos
  so.frame_ay += 4;
  so.frame_h += so.frame_ay;
  Session base(vars[0].asset, false, 0, so);
  const FrameSet bf = base.render_all(so.jobs);
  const int fw = base.width(), fh = base.height(), cols = 16;
  int rows = 0;
  const std::vector<Placed> place = layout_clips(base, cols, rows);
  auto blank = [&] {
    Image im;
    im.w = fw * cols; im.h = fh * rows;
    im.rgba.assign((size_t)im.w * (size_t)im.h * 4, 0);
    return im;
  };
  auto at = [&](Image& im, size_t ci, size_t dir, int f) {
    return &im.rgba[((size_t)((place[ci].row + (int)dir) * fh) * (size_t)im.w + (size_t)(place[ci].col + f) * (size_t)fw) * 4];
  };
  Image body = blank();
  for (size_t ci = 0; ci < base.clip_count(); ci++)
    for (size_t k = 0; k < 8; k++)
      for (int f = 0; f < base.clip(ci).frames; f++)
        for (int y = 0; y < fh; y++) std::memcpy(at(body, ci, k, f) + (size_t)y * body.w * 4, &bf.data[ci][k][(size_t)f][(size_t)y * fw * 4], (size_t)fw * 4);

  // voltereta: polvo al apoyar el hombro y al caer sobre los pies, y dos líneas de velocidad tras el ovillo
  for (size_t ci = 0; ci < base.clip_count(); ci++) {
    const Clip& c = base.clip(ci);
    if (c.name != "roll") continue;
    const double ppu = req.res / 2.0 / vars[0].asset->data.get("meta").get("units_per_m").num(), um = 0.47;
    const double ax = base.renderer->config().anchor[0], ay = base.renderer->config().anchor[1];
    for (size_t k = 0; k < 8; k++) {
      const Camera cam(base.dirs[k].azimuth, base.renderer->config().pitch, 1.0, req.res, 0.0, 0.0, 1);
      for (int f = 0; f < c.frames; f++) {
        uint8_t* cell = at(body, ci, k, f);
        auto dot = [&](double x, double y, double z, double r, int cr, int cg, int cb, int alpha) {
          const V3 q = v3(x * um, y * um, z * um);
          const double px = ax + (q[0] * cam.right[0] + q[1] * cam.right[1] + q[2] * cam.right[2]) * ppu;
          const double py = ay - (q[0] * cam.up[0] + q[1] * cam.up[1] + q[2] * cam.up[2]) * ppu;
          for (int yy = (int)(py - r); yy <= (int)(py + r); yy++)
            for (int xx = (int)(px - r); xx <= (int)(px + r); xx++) {
              if (xx < 0 || yy < 0 || xx >= fw || yy >= fh || std::hypot(xx + 0.5 - px, yy + 0.5 - py) > r) continue;
              uint8_t* o = cell + ((size_t)yy * body.w + (size_t)xx) * 4;
              if (o[3] != 0) continue;
              o[0] = (uint8_t)cr; o[1] = (uint8_t)cg; o[2] = (uint8_t)cb; o[3] = (uint8_t)alpha;
            }
        };
        for (const int hit : {3, 8}) {
          const int age = f - hit;
          if (age < 0 || age > 2) continue;
          for (int i = 0; i < 6; i++) {
            const double sd = i % 2 ? 1.0 : -1.0, spread = 0.20 + 0.11 * age + 0.07 * (i / 2);
            dot(sd * spread, 0.04 + 0.06 * (i / 2) + 0.05 * age, -0.14 * (i / 2) - 0.20 * age, 2.4 - 0.5 * age - 0.2 * (i / 2),
                i < 2 ? 214 : 176, i < 2 ? 200 : 158, i < 2 ? 168 : 124, 255 - 70 * age);
          }
        }
        if (f >= 3 && f <= 7)
          for (int i = 0; i < 9; i++) {
            dot(0.16, 0.62, -0.50 - 0.055 * i, 0.8, 236, 236, 228, 200 - 18 * i);
            dot(-0.16, 0.30, -0.56 - 0.055 * i, 0.8, 236, 236, 228, 200 - 18 * i);
          }
      }
    }
  }

  // comida (pan) o bebida (frasco) en el puño derecho, pintada en el cuerpo
  for (size_t ci = 0; ci < base.clip_count(); ci++) {
    const Clip& c = base.clip(ci);
    if (c.food == 0) continue;
    const double ppu = req.res / 2.0 / vars[0].asset->data.get("meta").get("units_per_m").num();
    const double ax = base.renderer->config().anchor[0], ay = base.renderer->config().anchor[1];
    const Skeleton& sk = *vars[0].asset->skeleton;
    static const char* const kBread[4] = {".ooo.", "oLLLo", "oBBBo", ".ooo."};
    static const char* const kFlask[5] = {".oo..", ".ww..", "oLBo.", "oBBo.", ".oo.."};
    for (size_t k = 0; k < 8; k++) {
      const Camera cam(base.dirs[k].azimuth, base.renderer->config().pitch, 1.0, req.res, 0.0, 0.0, 1);
      for (int f = 1; f + 1 < c.frames; f++) {
        std::vector<BoneXf> fk;
        const Pose pose = c.pose_at_frame(f);
        sk.fk(&pose, fk);
        const V3 q = fk[(size_t)sk.require("item_r")].t;
        const int px = (int)std::lround(ax + (q[0] * cam.right[0] + q[1] * cam.right[1] + q[2] * cam.right[2]) * ppu);
        const int py = (int)std::lround(ay - (q[0] * cam.up[0] + q[1] * cam.up[1] + q[2] * cam.up[2]) * ppu);
        const bool behind = k >= 3 && k <= 5;   // de espaldas solo asoma por fuera de la silueta
        const int h = c.food == 1 ? 4 : 5;
        for (int y = 0; y < h; y++)
          for (int x = 0; x < 5; x++) {
            const char ch = (c.food == 1 ? kBread[y] : kFlask[y])[x];
            const int xx = px - 2 + x, yy = py - h / 2 + y;
            if (ch == '.' || xx < 0 || yy < 0 || xx >= fw || yy >= fh) continue;
            uint8_t* o = at(body, ci, k, f) + ((size_t)yy * body.w + (size_t)xx) * 4;
            if (behind && o[3] != 0) continue;
            const Rgb col = ch == 'o' ? Rgb{{58, 34, 24}} : ch == 'w' ? Rgb{{232, 222, 196}}
                            : c.food == 1 ? (ch == 'L' ? Rgb{{236, 190, 108}} : Rgb{{186, 122, 58}})
                                          : (ch == 'L' ? Rgb{{232, 104, 96}} : Rgb{{170, 46, 58}});
            o[0] = (uint8_t)col.v[0]; o[1] = (uint8_t)col.v[1]; o[2] = (uint8_t)col.v[2]; o[3] = 255;
          }
      }
    }
  }

  const std::string dir = "characters/" + id;
  Json layers = Json::array();
  std::map<std::string, Image> dflt;              // capas de la combinación por defecto
  std::map<std::string, std::shared_ptr<Asset>> order_asset;   // una variante por ranura para el orden de dibujo
  PersonaEquip d = def;
  for (size_t vi = 1; vi < vars.size(); vi++) {
    const Var& v = vars[vi];
    Session s(v.asset, false, 0, so);
    const FrameSet fs = s.render_all(so.jobs);
    Image lay = blank();
    Scratch sc;
    std::vector<uint8_t> a((size_t)fw * fh * 4), b((size_t)fw * fh * 4);
    for (size_t ci = 0; ci < s.clip_count(); ci++) {
      const Clip& c = s.clip(ci);
      for (size_t k = 0; k < 8; k++)
        for (int f = 0; f < c.frames; f++) {
          if ((c.hide_main && v.slot == "main_hand") || (c.hide_off && v.slot == "off_hand")) continue;
          uint8_t* out = at(lay, ci, k, f);
          const uint8_t* with = fs.data[ci][k][(size_t)f].data();
          const uint8_t* without = bf.data[ci][k][(size_t)f].data();
          for (int y = 0; y < fh; y++)
            for (int x = 0; x < fw; x++) {
              const size_t p = ((size_t)y * fw + x) * 4;
              if (with[p + 3] == 255 && std::memcmp(with + p, without + p, 4) != 0) std::memcpy(out + ((size_t)y * lay.w + x) * 4, with + p, 4);
            }
          if (v.slot != "main_hand" || std::find(c.smear.begin(), c.smear.end(), f) == c.smear.end()) continue;
          // estela: media luna que deja la punta del arma en instantes intermedios (lo cercano al puño no deja rastro),
          // blanca junto al filo y azulada y translúcida en la cola
          const Camera cam(s.dirs[k].azimuth, s.renderer->config().pitch, 1.0, req.res, 0.0, 0.0, 1);
          const double ppu = req.res / 2.0 / v.asset->data.get("meta").get("units_per_m").num();
          const double ax = s.renderer->config().anchor[0], ay = s.renderer->config().anchor[1];
          const Skeleton& sk = *v.asset->skeleton;
          for (int step = 1; step <= 36; step++) {
            const double ph = ((double)f - 0.018 * step) / c.frames;
            std::vector<BoneXf> fk;
            const Pose pose = c.pose_at_phase(ph);
            sk.fk(&pose, fk);
            const V3 q = fk[(size_t)sk.require("item_r")].t;
            const double hx = ax + (q[0] * cam.right[0] + q[1] * cam.right[1] + q[2] * cam.right[2]) * ppu;
            const double hy = ay - (q[0] * cam.up[0] + q[1] * cam.up[1] + q[2] * cam.up[2]) * ppu;
            s.draw(c, -1, ph, s.dirs[k].azimuth, kNaN, sc, a.data());
            base.draw(base.clip(ci), -1, ph, base.dirs[k].azimuth, kNaN, sc, b.data());
            for (int y = 0; y < fh; y++)
              for (int x = 0; x < fw; x++) {
                const size_t p = ((size_t)y * fw + x) * 4;
                uint8_t* o = out + ((size_t)y * lay.w + x) * 4;
                if (o[3] != 0 || a[p + 3] != 255 || std::memcmp(&a[p], &b[p], 4) == 0) continue;
                const double reach = 8.0 + 0.15 * step;   // la cola se afina hacia la punta
                if (std::hypot(x + 0.5 - hx, y + 0.5 - hy) < reach) continue;
                // colores fijos (hojas indexadas)
                o[0] = (uint8_t)(step <= 10 ? 255 : (step <= 22 ? 208 : 150));
                o[1] = (uint8_t)(step <= 10 ? 252 : (step <= 22 ? 228 : 186));
                o[2] = (uint8_t)(step <= 10 ? 236 : 255);
                o[3] = (uint8_t)(step <= 10 ? 225 : (step <= 22 ? 150 : 80));
              }
          }
        }
    }
    const std::string rel = dir + "/" + v.slot + "_" + v.id + ".png";
    bytes += write_sheet(req.out + "/" + rel, lay);
    Json l = Json::object();
    l.set("slot", v.slot); l.set("id", v.id); l.set("material", v.eq.material); l.set("png", rel);
    layers.push(l);
    if (*slot_of(d, v.slot) == v.id) dflt[v.slot] = std::move(lay);
    if (!order_asset.count(v.slot)) order_asset[v.slot] = v.asset;
    say("  " + id + ": " + v.slot + "/" + v.id);
  }

  // orden de dibujo por animación, vista y fotograma (de atrás hacia delante) según la profundidad de cada ranura;
  // si no cambia en toda la animación se guarda una sola lista
  std::map<std::string, std::unique_ptr<Session>> order_session;
  for (const char* sl : kSlots) order_session[sl].reset(new Session(order_asset.at(sl), false, 0, so));
  Json order = Json::object();
  std::map<std::string, std::vector<std::vector<std::string>>> ord;   // "anim/vista" -> ranuras por fotograma
  const double um = 0.47, pitch = base.renderer->config().pitch;
  for (size_t ci = 0; ci < base.clip_count(); ci++) {
    const Clip& c = base.clip(ci);
    Json views = Json::array();
    for (size_t k = 0; k < 8; k++) {
      const Camera cam(base.dirs[k].azimuth, pitch, 1.0, req.res, 0.0, 0.0, 1);
      const Camera front(0.0, pitch, 1.0, req.res, 0.0, 0.0, 1);
      const double toward = front.d[2] < 0 ? -1.0 : 1.0;
      auto& seq = ord[c.name + "/" + std::to_string(k)];
      for (int f = 0; f < c.frames; f++) {
        std::vector<std::pair<double, std::string>> depth;
        for (const char* sl : kSlots) {
          const std::shared_ptr<Asset>& a = order_asset.at(sl);
          const Skeleton& sk = *a->skeleton;
          const std::string slot = sl;
          const int bone = sk.require(slot == "main_hand" ? "item_r" : slot == "off_hand" ? "item_l" : slot == "head" ? "head" : "spine");
          const V3 off = slot == "main_hand" ? v3(0, 0.25 * um, 0) : slot == "off_hand" ? v3(0, 0, 0.08 * um) : slot == "head" ? v3(0, 0.22 * um, 0)
                         : slot == "body" ? v3(0, 0.22 * um, 0.05 * um) : v3(0, 0.20 * um, -0.22 * um);
          const Pose pose = order_session[slot]->clip(ci).pose_at_frame(f);   // mismas poses, con el agarre propio
          std::vector<BoneXf> fk;
          sk.fk(&pose, fk);
          const V3 q = mulv(fk[(size_t)bone].R, off) + fk[(size_t)bone].t;
          depth.push_back({toward * (q[0] * cam.d[0] + q[1] * cam.d[1] + q[2] * cam.d[2]), slot});
        }
        std::stable_sort(depth.begin(), depth.end(), [](const auto& x, const auto& y) { return x.first < y.first; });
        seq.emplace_back();
        for (const auto& p : depth) seq.back().push_back(p.second);
      }
      auto list = [](const std::vector<std::string>& v) { Json r = Json::array(); for (const auto& x : v) r.push(x); return r; };
      if (std::all_of(seq.begin(), seq.end(), [&](const auto& v) { return v == seq[0]; })) views.push(list(seq[0]));
      else { Json per = Json::array(); for (const auto& v : seq) per.push(list(v)); views.push(per); }
    }
    order.set(c.name, views);
  }
  Image baked = body;
  for (size_t ci = 0; ci < base.clip_count(); ci++)
    for (size_t k = 0; k < 8; k++)
      for (int f = 0; f < base.clip(ci).frames; f++)
        for (const std::string& sl : ord[base.clip(ci).name + "/" + std::to_string(k)][(size_t)f]) {
          auto it = dflt.find(sl);
          if (it == dflt.end()) continue;
          for (int y = 0; y < fh; y++)
            for (int x = 0; x < fw; x++)
            {   // la estela sobre el cuerpo se aplana (sin mezclas nuevas: la hoja sigue siendo indexable)
              uint8_t* dst = at(baked, ci, k, f) + ((size_t)y * baked.w + x) * 4;
              const uint8_t* src = at(it->second, ci, k, f) + ((size_t)y * baked.w + x) * 4;
              if (src[3] == 255 || (src[3] > 0 && dst[3] == 0) || (src[3] >= 100 && dst[3] == 255)) std::memcpy(dst, src, 4);
            }
      }
  const std::string rel = "characters/" + id + ".png", rel_base = dir + "/base.png";
  bytes += write_sheet(req.out + "/" + rel, baked);
  bytes += write_sheet(req.out + "/" + rel_base, body);

  Json anims = Json::object();
  for (size_t ci = 0; ci < base.clip_count(); ci++) {
    const Clip& c = base.clip(ci);
    Json e = Json::object();
    e.set("row", place[ci].row); e.set("col", place[ci].col); e.set("frames", c.frames);
    e.set("fps", c.fps_int ? Json((int64_t)c.fps) : Json(c.fps));
    e.set("loop", c.loop);
    if (!c.events.empty()) {
      Json ev = Json::array();
      for (const ClipEvent& x : c.events) { Json o = Json::object(); o.set("frame", x.frame); o.set("name", x.name); ev.push(o); }
      e.set("events", ev);
    }
    if (!c.root_motion.empty()) {
      Json rm = Json::array();
      for (const auto& m : c.root_motion) { Json o = Json::array(); o.push(m[0]); o.push(m[1]); rm.push(o); }
      e.set("root_motion_m", rm);
    }
    if (c.water_y >= 0) {   // fila de la celda donde está la superficie: de ahí hacia abajo queda sumergido
      const Camera cam(0.0, base.renderer->config().pitch, 1.0, req.res, 0.0, 0.0, 1);
      const double ppu = req.res / 2.0 / vars[0].asset->data.get("meta").get("units_per_m").num();
      const int row = (int)std::lround(base.renderer->config().anchor[1] - c.water_y * cam.up[1] * ppu);
      Json w = Json::array();
      for (int f = 0; f < c.frames; f++) w.push(row);
      e.set("waterline_px", w);
    }
    if (!c.loco.empty()) {
      Json o = Json::object();
      o.set("anim", c.loco); o.set("phase0", c.loco_phase0); o.set("phase_per_frame", py_round_digits(c.loco_step, 5));
      e.set("loco", o);
    }
    if (c.hide_main) e.set("hide_main_hand", true);
    if (c.hide_off) e.set("hide_off_hand", true);
    anims.set(c.name, e);
  }
  SpriteSheet sh;
  sh.fw = fw; sh.fh = fh; sh.views = 8;
  for (int k = 0; k < 8; k++) sh.view_map.push_back(k);
  sh.anims = anims;
  sh.info = Json::object();
  {
    Json sm = Json::array();
    for (int i = 0; i < 3; i++) sm.push(py_round_digits(size_m[i], 3));
    sh.info.set("size_m", sm);
    Json ap = Json::array(); ap.push(base.renderer->config().anchor[0]); ap.push(base.renderer->config().anchor[1]);
    sh.info.set("anchor_px", ap);
  }
  Json cj = sprite_json(id, label, "personajes", rel, sh, {"personaje", "persona", params.get("role").str()});
  cj.set("base_png", rel_base);
  cj.set("equipment", layers);
  Json lo = Json::object();
  for (const char* sl : kSlots) if (!slot_of(d, sl)->empty()) lo.set(sl, *slot_of(d, sl));
  cj.set("loadout", lo);
  cj.set("draw_order", order);
  return cj;
}

// Colores exactos (5 tonos + contorno) de cada material, para recolorear capas en el juego por sustitución.
Json material_table() {
  Json t = Json::object();
  for (const char* m : {"wood", "iron", "steel", "gold"}) {
    std::vector<Rgb> ramp;
    const Json hexes = persona_material_ramp(m);
    for (const Json& h : hexes.items()) {
      const long v = std::strtol(h.str().c_str() + 1, nullptr, 16);
      ramp.push_back(Rgb{{(int)((v >> 16) & 255), (int)((v >> 8) & 255), (int)(v & 255)}});
    }
    Rgb c[5], line;
    pixel_ramp(ramp, c, line);
    Json a = Json::array();
    for (const Rgb& x : c) a.push(hex_string(x));
    a.push(hex_string(line));
    t.set(m, a);
  }
  return t;
}

}  // namespace

PackSummary build_pack(const Catalog& cat, const TileCatalog* tcat, const PackRequest& req, const std::function<void(const std::string&)>& log) {
  if (req.res != 16 && req.res != 32 && req.res != 48 && req.res != 64) throw Error(E_ARG, "res debe ser 16, 32, 48 o 64");
  if (req.out.empty()) throw Error(E_ARG, "falta el directorio de salida");
  if (!cat.real_table().loaded()) throw Error(E_ASSET, "falta catalog/escala_real.json: el paquete necesita la tabla de escala real");
  PackSummary sum;
  const double ppm = req.res / 2.0;
  const int tile_px = std::max(16, req.res / 2);   // 1 tile = 1 m salvo a res 16 (los tiles empiezan en 16 px: 1 tile = 2 m)
  const std::string out = req.out;
  std::filesystem::create_directories(out);
  auto say = [&](const std::string& m) { if (log) log(m); };

  Json manifest = Json::object();
  manifest.set("version", 1);
  manifest.set("res", req.res);
  manifest.set("px_per_m", ppm);
  manifest.set("tile_px", tile_px);
  manifest.set("tile_m", tile_px / ppm);
  manifest.set("camera_pitch_deg", cat.real_table().camera_pitch_deg());
  manifest.set("view_step_deg", 45);
  manifest.set("view_order", "k = índice de la dirección: azimut de cámara -45*k grados (0 frente/abajo, 1 abajo-derecha, 2 derecha, 3 arriba-derecha, 4 arriba/espalda, 5 arriba-izquierda, 6 izquierda, 7 abajo-izquierda)");
  manifest.set("sheet_layout", "fila = anim.row + view_map[k]; columna = anim.col (0 si falta) + fotograma; celdas de frame_w x frame_h; el suelo (anchor_px) es el mismo en todas las celdas. Capas de equipamiento: misma rejilla que base_png, se pintan encima en el orden draw_order[anim][k] (lista de ranuras, o una lista por fotograma)");

  // ---- sprites del catálogo
  std::vector<const CatalogEntry*> sel;
  {
    std::set<std::string> seen;
    auto add = [&](const CatalogEntry* e) { if (seen.insert(e->id).second) sel.push_back(e); };
    if (req.ids.empty() && req.categories.empty()) for (const CatalogEntry& e : cat.entries()) add(&e);
    for (const std::string& id : req.ids) if (!is_block_id(id)) add(&cat.entry(id));
    for (const std::string& c : req.categories) {
      if (c == "construccion" || c == "construccion/bloques") continue;   // se empaquetan aparte (blocks)
      const auto v = cat.entries_in(c, true);
      if (v.empty()) throw Error(E_NOTFOUND, "no hay entradas en la categoría '" + c + "'");
      for (const CatalogEntry* e : v) add(e);
    }
  }
  Json sprites = Json::array();
  for (const CatalogEntry* e : sel) {
    std::shared_ptr<Asset> asset = cat.build(e->id, Json::object(), false, 0, req.res);
    SessionOptions so;
    so.preset = "default";
    so.size = req.res;
    so.jobs = req.jobs;
    so.pixel = req.pixel;
    SpriteSheet sh = make_sheet(asset, so, 0, req.keep_anims);
    std::vector<uint8_t> png = encode_png(sh.img.rgba.data(), sh.img.w, sh.img.h);
    // tope de tamaño por hoja: se guardan menos vistas (4 y luego 1) en objetos casi simétricos
    for (int fv : {4, 1}) {
      if (req.max_sheet_kb <= 0 || png.size() <= (size_t)req.max_sheet_kb * 1024 || sh.views <= fv) continue;
      sh = make_sheet(asset, so, fv, req.keep_anims);
      png = encode_png(sh.img.rgba.data(), sh.img.w, sh.img.h);
      say("aviso: " + e->id + " supera " + std::to_string(req.max_sheet_kb) + " KiB: se guardan " + std::to_string(sh.views) + " vistas");
    }
    const std::string rel = "sprites/" + safe_id(e->id) + ".png";
    write_bytes(out + "/" + rel, png.data(), png.size());
    sum.bytes += png.size();
    std::string c = e->category;
    const Recipe& r = cat.recipes().get(e->recipe);
    if (c.empty()) c = r.category;
    std::vector<std::string> tags = e->tags;
    tags.insert(tags.end(), r.tags.begin(), r.tags.end());
    sprites.push(sprite_json(e->id, e->label_es, c, rel, sh, tags));
    sum.sprites++;
    if (sum.sprites % 25 == 0) say("sprites: " + std::to_string(sum.sprites) + "/" + std::to_string(sel.size()));
  }
  manifest.set("sprites", sprites);

  // ---- bloques de construcción (rejilla 24x16, nivel 18 px: solo existen a res 48)
  std::vector<std::string> want = req.blocks;
  for (const std::string& id : req.ids) if (is_block_id(id)) want.push_back(id);
  const std::vector<BlockDef> defs = req.blocks_dir.empty() ? std::vector<BlockDef>{} : load_blocks(req.blocks_dir);
  const bool all_blocks = std::find(want.begin(), want.end(), "all") != want.end();
  for (const std::string& id : want)
    if (id != "all" && id != "none" && std::none_of(defs.begin(), defs.end(), [&](const BlockDef& d) { return d.id == id; }))
      throw Error(E_NOTFOUND, "bloque desconocido: " + id);
  Json blocks = Json::array();
  for (const BlockDef& d : defs) {
    if (!all_blocks && std::find(want.begin(), want.end(), d.id) == want.end()) continue;
    if (req.res != 48) { say("aviso: los bloques de construcción solo existen a res 48; se omiten"); break; }
    const BlockSheet b = build_block(d);
    const std::string rel = "blocks/" + d.id + ".png";
    const size_t n = write_png_file(out + "/" + rel, b.img);
    Json o = Json::object();
    o.set("id", d.id); o.set("label_es", d.label_es); o.set("category", "construccion/bloques");
    o.set("piece", d.piece); o.set("material", d.material); o.set("png", rel);
    o.set("frame_w", b.fw); o.set("frame_h", b.fh); o.set("cols", b.cols); o.set("rows", b.rows);
    Json an = Json::array(); an.push(b.fw / 2); an.push(b.fh);
    o.set("anchor_px", an);
    Json fr = Json::array(); for (const auto& x : b.frames) fr.push(x);
    o.set("frames", fr);
    blocks.push(o);
    sum.blocks++;
    sum.bytes += n;
    sum.block_bytes += n;
  }
  if (sum.blocks > 0) {
    Json g = Json::object();
    g.set("cell_w", kBlockW); g.set("cell_d", kBlockD); g.set("level_h", kBlockH); g.set("roof_rise", kRoofRise);
    g.set("mask_bits", "N=1,E=2,S=4,W=8; columna = máscara; fila 0 = normal, fila 1 = apilado");
    manifest.set("block_grid", g);
    manifest.set("blocks", blocks);
  }

  // ---- personajes (arquetipos): 8 direcciones y marchas
  Json chars = Json::array();
  for (const std::string& spec : req.characters) {
    if (spec.empty() || spec == "none") continue;
    // "arquetipo" o "arquetipo:semilla[:rol]" (p. ej. persona:7:herrero)
    std::string name = spec, role;
    bool has_seed = false;
    uint64_t seed = 0;
    if (const size_t c1 = spec.find(':'); c1 != std::string::npos) {
      name = spec.substr(0, c1);
      const size_t c2 = spec.find(':', c1 + 1);
      const std::string sd = spec.substr(c1 + 1, c2 == std::string::npos ? std::string::npos : c2 - c1 - 1);
      if (!sd.empty()) { has_seed = true; seed = std::stoull(sd); }
      if (c2 != std::string::npos) role = spec.substr(c2 + 1);
    }
    Json extra = Json::object();
    if (!role.empty()) extra.set("role", role);
    if (name == "persona") {
      Json params = has_seed ? archetype_sample(name, seed) : Json::object();
      for (const auto& m : extra.members()) params.set(m.first, m.second);
      Json cj = persona_character(safe_id(spec), spec, archetype_normalize(name, params), req, sum.bytes, say);
      cj.set("directions", [] { Json d = Json::array(); for (const Direction& x : make_directions(8)) d.push(x.name); return d; }());
      chars.push(cj);
      sum.characters++;
      continue;
    }
    std::shared_ptr<Asset> asset = cat.build_archetype(name, has_seed, seed, extra);
    SessionOptions so;
    so.preset = "paradice";
    so.size = req.res;
    so.jobs = req.jobs;
    so.pixel = req.pixel;
    SpriteSheet sh = make_sheet(asset, so, 0);
    const std::string rel = "characters/" + safe_id(spec) + ".png";
    sum.bytes += write_png_file(out + "/" + rel, sh.img);
    std::vector<std::string> tags = {"personaje", name};
    if (!role.empty()) tags.push_back(role);
    Json cj = sprite_json(safe_id(spec), spec, "personajes", rel, sh, tags);
    cj.set("directions", [] { Json d = Json::array(); for (const Direction& x : make_directions(8)) d.push(x.name); return d; }());
    chars.push(cj);
    sum.characters++;
  }
  manifest.set("characters", chars);
  if (sum.characters > 0) manifest.set("equipment_materials", material_table());

  // ---- tiles y biomas
  Json tiles = Json::array();
  Json biomes = Json::array();
  auto add_tile = [&](const std::string& id, const std::string& kind, const std::string& type, const Image& img, int frames, double fps, const std::string& autotile,
                      const Json& atlas, const std::string& label) {
    const std::string rel = "tiles/" + safe_id(id) + ".png";
    sum.bytes += write_png_file(out + "/" + rel, img);
    Json t = Json::object();
    t.set("id", id); t.set("label_es", label); t.set("png", rel); t.set("kind", kind); t.set("type", type);
    t.set("tile_px", tile_px); t.set("frames", frames); t.set("fps", fps);
    t.set("autotile", autotile);
    t.set("atlas", atlas);
    tiles.push(t);
    sum.tiles++;
  };
  auto atlas_of = [&](const AutoSet& as) {
    Json a = Json::object();
    a.set("mode", as.spec.mode); a.set("cols", as.cols); a.set("rows", as.rows); a.set("frames_per_tile", as.frames);
    Json cells = Json::array();
    for (const AutoCell& c : as.cells) { Json o = Json::object(); o.set("mask", c.mask); o.set("x", c.ax); o.set("y", c.ay); cells.push(o); }
    a.set("cells", cells);
    a.set("mask_bits", as.spec.mode == "blob47" ? "N=1,NE=2,E=4,SE=8,S=16,SW=32,W=64,NW=128 (bit = vecino del mismo terreno)" : "TL=1,TR=2,BL=4,BR=8");
    return a;
  };
  if (!req.tiles.empty() || !req.biomes.empty()) {
    if (!tcat) throw Error(E_ASSET, "no se cargó el catálogo de tiles");
    if (tile_px != req.res / 2) say("aviso: a res 16 los tiles miden 16 px (1 tile = 2 m): no hay tiles de 8 px");
  }
  for (const std::string& id : req.tiles) {
    const TileEntry& te = tcat->entry(id);
    const EntryBuild b = tcat->entry_build(id, Json::object(), req.seed, tile_px);
    if (b.type == "tile") add_tile(id, te.kind, b.type, hstrip(b.tile.frames), (int)b.tile.frames.size(), b.tile.fps, "none", Json::object(), te.label_es);
    else if (b.type == "pair") add_tile(id, te.kind, b.type, b.autoset.atlas, b.autoset.frames, b.autoset.fps, b.autoset.spec.mode, atlas_of(b.autoset), te.label_es);
    else if (b.type == "rails") add_tile(id, te.kind, b.type, b.rails.atlas, 1, 0, "none", Json::object(), te.label_es);
    else add_tile(id, te.kind.empty() ? "wall" : te.kind, b.type, wall_sheet(b.wall), 1, 0, "none", Json::object(), te.label_es);
  }
  for (const std::string& bid : req.biomes) {
    const Biome& bio = tcat->biome(bid);
    const TilePack p = tcat->build_pack(bid, req.biome_state, tile_px, req.seed);
    Json roles = Json::object();
    auto role_id = [&](const std::string& r) { return bid + "." + r; };
    for (const auto& kv : p.singles) {
      const std::string& name = kv.first;
      if (name.rfind("rock_stage", 0) == 0 || name == "rubble") continue;
      const bool anim = p.anims.count(name) > 0;
      const std::vector<Image> fr = anim ? p.anims.at(name) : std::vector<Image>{kv.second};
      add_tile(role_id(name), role_kind(name), "tile", hstrip(fr), (int)fr.size(), anim ? 6.0 : 0.0, "none", Json::object(), bio.label_es + ": " + name);
      roles.set(name, role_id(name));
    }
    for (const auto& kv : p.autos) {
      const std::string& role = kv.first;
      add_tile(role_id(role), role_kind(role), "autotile", kv.second.atlas, kv.second.frames, kv.second.fps, kv.second.spec.mode, atlas_of(kv.second), bio.label_es + ": " + role);
      roles.set(role, role_id(role));
    }
    if (p.singles.count("rock_stage0")) {   // rocas rompibles: 4 etapas de grietas + tira de rotura + escombros
      std::vector<Image> st;
      for (int i = 0; p.singles.count("rock_stage" + std::to_string(i)); i++) st.push_back(p.singles.at("rock_stage" + std::to_string(i)));
      Json at = Json::object(); at.set("stages", (int)st.size());
      add_tile(role_id("rock"), "rock", "breakable", hstrip(st), (int)st.size(), 0, "none", at, bio.label_es + ": roca");
      roles.set("rock", role_id("rock"));
      if (p.strips.count("rock_shatter")) {
        add_tile(role_id("rock_shatter"), "rock_break", "strip", hstrip(p.strips.at("rock_shatter")), (int)p.strips.at("rock_shatter").size(), 10.0, "none", Json::object(), bio.label_es + ": rotura de roca");
        roles.set("rock_shatter", role_id("rock_shatter"));
      }
    }
    if (p.singles.count("rubble")) {
      add_tile(role_id("rubble"), "decal", "tile", p.singles.at("rubble"), 1, 0, "none", Json::object(), bio.label_es + ": escombros");
      roles.set("rubble", role_id("rubble"));
    }
    if (p.has_wall) {
      add_tile(role_id("wall"), "wall", "wall", wall_sheet(p.wall), 1, 0, "none", Json::object(), bio.label_es + ": muro");
      roles.set("wall", role_id("wall"));
    }
    Json bj = Json::object();
    bj.set("id", bio.id); bj.set("label_es", bio.label_es);
    Json tg = Json::array(); for (const auto& t : bio.tags) tg.push(t);
    bj.set("tags", tg);
    bj.set("state", req.biome_state);
    bj.set("roles", roles);
    if (bio.body.has("description")) bj.set("description", bio.body.get("description"));
    if (bio.body.has("props")) bj.set("props", bio.body.get("props"));
    Json tr = Json::array();
    for (size_t i = 0; i < p.terrain_roles.size(); i++) tr.push(p.terrain_roles[i]);
    bj.set("terrains", tr);
    if (p.organic.on) bj.set("organic", organic_json(p, out, safe_id(bid), sum.bytes));
    if (req.pixel) bj.set("cliff", cliff_json(bid == "nieve" || bid == "playa" ? bid : "bosque", out, req.seed, sum.bytes));
    biomes.push(bj);
    sum.biomes++;
  }
  manifest.set("tiles", tiles);
  manifest.set("biomes", biomes);
  if (req.pixel && !req.biomes.empty()) {
    Json mo = Json::object();
    mo.set("roca", cliff_json("montana", out, req.seed, sum.bytes));
    mo.set("nieve", cliff_json("montana_nieve", out, req.seed, sum.bytes));
    manifest.set("montana", mo);
  }
  const std::string text = manifest.dump(1) + "\n";
  write_bytes(out + "/manifest.json", text.data(), text.size());
  sum.bytes += text.size();
  return sum;
}

}  // namespace pm
