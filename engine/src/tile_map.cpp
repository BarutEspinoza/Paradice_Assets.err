// © 2026 Byleem Codex.
// Mapa de ejemplo de un bioma (suelos, camino, sala amurallada con puerta y ventanas, estanque, rocas rompibles),
// exportación de paquetes (PNG + TileSet .tres + JSON) y comprobaciones de calidad.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>
#include <fstream>
#include <filesystem>
#include "tiles_int.hpp"

namespace pm {

namespace {
struct Grid {
  int w, h;
  std::vector<uint8_t> v;
  Grid(int W, int H) : w(W), h(H), v((size_t)W * (size_t)H, 0) {}
  uint8_t get(int x, int y) const { return x < 0 || y < 0 || x >= w || y >= h ? 0 : v[(size_t)y * (size_t)w + (size_t)x]; }
  void set(int x, int y, uint8_t a) { if (x >= 0 && y >= 0 && x < w && y < h) v[(size_t)y * (size_t)w + (size_t)x] = a; }
};

const Image& frame_of(const std::vector<Image>& fr, int f) { return fr[(size_t)f % fr.size()]; }
const Image* pick(const TilePack& p, const std::string& name, int f) {
  auto it = p.anims.find(name);
  return it != p.anims.end() ? &frame_of(it->second, f) : &p.singles.at(name);
}

void draw_auto(Image& dst, const AutoSet& as, const Grid& g, int x, int y, int f, int px) {
  if (!g.get(x, y)) return;
  const int i = as.cell_for(g.v, g.w, g.h, x, y, 0);
  if (i < 0) return;
  blit_over(dst, frame_of(as.cells[(size_t)i].frames, f), x * px, y * px);
}
}  // namespace

std::vector<Image> preview_map_frames(const TilePack& p, uint64_t seed, int mw, int mh) {
  const int px = p.px;
  mw = std::max(mw, 24);
  mh = std::max(mh, 16);
  PCG32 rng(seed, fnv1a64("preview-map"));
  Noise N;
  N.seed = (uint32_t)(seed * 40503u + 7u);
  int nframes = 1;
  for (const auto& kv : p.autos) nframes = std::max(nframes, kv.second.frames);
  for (const auto& kv : p.anims) nframes = std::max(nframes, (int)kv.second.size());
  const int H = p.has_wall ? p.wall.height : 2;

  // ---- plano: sala amurallada (huella del muro)
  const int bx0 = 5, bx1 = 14, by0 = 1, by1 = 7;
  Grid wall(mw, mh), interior(mw, mh), face(mw, mh), blocked(mw, mh), path(mw, mh), alt(mw, mh), water(mw, mh), edge(mw, mh);
  const int door_x = 9;
  std::vector<std::pair<int, int>> removed;
  if (p.has_wall) {
    for (int y = by0; y <= by1; y++)
      for (int x = bx0; x <= bx1; x++) {
        const bool ring = x == bx0 || x == bx1 || y == by0 || y == by1;
        if (ring) wall.set(x, y, 1);
        else interior.set(x, y, 1);
      }
    // ruinas: tramos de muro derruidos (nunca las esquinas ni la zona de la puerta)
    const int nrem = (int)std::lround(p.st_rubble * 9.0);
    for (int k = 0; k < nrem; k++) {
      const int side = (int)(rng.random() * 4);
      int x = 0, y = 0;
      if (side == 0) { x = bx0 + 1 + (int)(rng.random() * (bx1 - bx0 - 1)); y = by0; }
      else if (side == 1) { x = bx0 + 1 + (int)(rng.random() * (bx1 - bx0 - 1)); y = by1; }
      else if (side == 2) { x = bx0; y = by0 + 1 + (int)(rng.random() * (by1 - by0 - 1)); }
      else { x = bx1; y = by0 + 1 + (int)(rng.random() * (by1 - by0 - 1)); }
      if (y == by1 && x >= door_x - 1 && x <= door_x + 1) continue;
      wall.set(x, y, 0);
      removed.push_back({x, y});
    }
  }
  // caras (frentes) de los muros
  struct FaceCell { int k = -1; };
  std::vector<int> frows((size_t)mw * (size_t)mh, -1);
  if (p.has_wall)
    for (int y = 0; y < mh; y++)
      for (int x = 0; x < mw; x++)
        if (wall.get(x, y) && !wall.get(x, y + 1))
          for (int k = 0; k < H; k++) {
            const int yy = y + 1 + k;
            if (yy < mh && !wall.get(x, yy)) frows[(size_t)yy * (size_t)mw + (size_t)x] = k;
          }
  for (int y = 0; y < mh; y++)
    for (int x = 0; x < mw; x++) if (frows[(size_t)y * (size_t)mw + (size_t)x] >= 0 || wall.get(x, y)) blocked.set(x, y, 1);
  // ---- terreno
  const bool has_path = p.autos.count("path") > 0, has_water = p.autos.count("water") > 0, has_alt = p.autos.count("floor_alt") > 0, has_edge = p.autos.count("edge") > 0;
  if (has_water)
    for (int y = 0; y < mh; y++)
      for (int x = 0; x < mw; x++) {
        const double nx = (x + 0.5 - 19.5) / 3.6, ny = (y + 0.5 - 5.0) / 2.6;
        const double jitter = (N.value((x + 0.5) / mw, (y + 0.5) / mh, 8, 6, 3) - 0.5) * 0.8;
        if (nx * nx + ny * ny + jitter < 1.0 && !blocked.get(x, y)) water.set(x, y, 1);
      }
  if (has_edge)
    for (int y = 0; y < mh; y++)
      for (int x = 0; x < mw; x++) {
        const double nx = (x + 0.5 - 20.5) / 2.9, ny = (y + 0.5 - 10.5) / 1.7;
        if (nx * nx + ny * ny + (N.value((x + 0.5) / mw, (y + 0.5) / mh, 7, 5, 9) - 0.5) * 0.6 < 1.0 && !water.get(x, y)) edge.set(x, y, 1);
      }
  if (has_path) {
    const int door_row = p.has_wall ? by1 + H + 1 : 10;
    for (int x = 0; x < mw; x++) { path.set(x, 12, 1); path.set(x, 13, 1); }
    if (p.has_wall)
      for (int y = door_row; y <= 12; y++) { path.set(door_x, y, 1); path.set(door_x + 1, y, 1); }
    for (int y = 0; y < mh; y++) for (int x = 0; x < mw; x++) if (blocked.get(x, y) || edge.get(x, y)) path.set(x, y, 0);
  }
  if (has_alt)
    for (int y = 0; y < mh; y++)
      for (int x = 0; x < mw; x++) {
        const double n = N.fbm((x + 0.5) / mw, (y + 0.5) / mh, 3, 2, 3, 5);
        if (n > 0.60 && !blocked.get(x, y) && !interior.get(x, y) && !path.get(x, y) && !water.get(x, y) && !edge.get(x, y)) alt.set(x, y, 1);
      }
  std::vector<Image> out;
  for (int f = 0; f < nframes; f++) {
    Image im;
    im.w = mw * px; im.h = mh * px;
    im.rgba = std::vector<uint8_t>((size_t)im.w * (size_t)im.h * 4, 0);
    const Image& floor_t = *pick(p, "floor", f);
    const bool has_in = p.singles.count("floor_in") > 0;
    const Image& floor_in = has_in ? *pick(p, "floor_in", f) : floor_t;
    std::vector<uint8_t> owner;
    if (p.organic.on) {
      std::vector<int> cell((size_t)mw * (size_t)mh, 0);
      auto layer_of = [&](const char* r) {
        for (size_t i = 0; i < p.organic.layers.size(); i++) if (p.organic.layers[i].role == r) return (int)i;
        return -1;
      };
      const int lf = layer_of("floor");
      for (int y = 0; y < mh; y++)
        for (int x = 0; x < mw; x++) {
          int l = -1;
          if (water.get(x, y)) l = layer_of("water");
          else if (path.get(x, y)) l = layer_of("path");
          else if (edge.get(x, y)) l = layer_of("edge");
          else if (alt.get(x, y)) l = layer_of("floor_alt");
          cell[(size_t)y * (size_t)mw + (size_t)x] = l < 0 ? lf : l;
        }
      im = organic_ground(p, cell, mw, mh, f, &owner);
      if (!p.organic.inner.empty()) {
        const Image& in = frame_of(p.organic.inner, f);
        for (int y = 0; y < mh * px; y++)
          for (int x = 0; x < mw * px; x++)
            if (interior.get(x / px, y / px)) {
              std::memcpy(&im.rgba[((size_t)y * (size_t)im.w + (size_t)x) * 4], &in.rgba[((size_t)(y % in.h) * (size_t)in.w + (size_t)(x % in.w)) * 4], 4);
              owner[(size_t)y * (size_t)im.w + (size_t)x] = 254;
            }
      }
    } else
    for (int y = 0; y < mh; y++)
      for (int x = 0; x < mw; x++) blit_over(im, interior.get(x, y) ? floor_in : floor_t, x * px, y * px);
    for (int y = 0; y < mh; y++)
      for (int x = 0; x < mw; x++) {
        if (p.organic.on) break;
        if (has_alt) draw_auto(im, p.autos.at("floor_alt"), alt, x, y, f, px);
        if (has_edge) draw_auto(im, p.autos.at("edge"), edge, x, y, f, px);
        if (has_path) draw_auto(im, p.autos.at("path"), path, x, y, f, px);
        if (has_water) draw_auto(im, p.autos.at("water"), water, x, y, f, px);
      }
    // decoración dispersa
    PCG32 drng(seed, fnv1a64("decor"));
    for (const auto& kv : p.decor_density) {
      const Image& d = *pick(p, kv.first, f);
      for (int y = 0; y < mh; y++)
        for (int x = 0; x < mw; x++) {
          const double r = drng.random();
          if (r < kv.second && !blocked.get(x, y) && !path.get(x, y) && !water.get(x, y) && !edge.get(x, y)) blit_over(im, d, x * px, y * px);
        }
    }
    // detalles sueltos (solo con transiciones orgánicas); las rocas se prevén antes para agrupar alrededor
    if (p.organic.on) {
      std::vector<std::pair<int, int>> rock_at, stump_at;
      PCG32 r2(seed, fnv1a64("rocks"));
      int placed = 0, tries = 0;
      while (p.singles.count("rock_stage0") && placed < 6 && tries < 400) {
        tries++;
        const int x = (int)(r2.random() * mw), y = (int)(r2.random() * mh);
        if (blocked.get(x, y) || path.get(x, y) || water.get(x, y) || edge.get(x, y) || interior.get(x, y) || y >= 11) continue;
        r2.random();
        rock_at.push_back({x * px + px / 2, y * px + px / 2});
        placed++;
      }
      PCG32 sr(seed, fnv1a64("stumps"));
      tries = 0;
      while ((int)stump_at.size() < p.organic.stumps && tries < 600) {
        tries++;
        const int x = 1 + (int)(sr.random() * (mw - 2)), y = 1 + (int)(sr.random() * (mh - 2));
        bool ok = true;
        for (int dy = -1; dy <= 1; dy++)
          for (int dx = -1; dx <= 1; dx++) ok = ok && !blocked.get(x + dx, y + dy) && !path.get(x + dx, y + dy) && !water.get(x + dx, y + dy) && !interior.get(x + dx, y + dy);
        for (const auto& o : rock_at) ok = ok && std::abs(o.first / px - x) + std::abs(o.second / px - y) > 2;
        for (const auto& o : stump_at) ok = ok && std::abs(o.first / px - x) + std::abs(o.second / px - y) > 6;
        if (ok) stump_at.push_back({x * px + px / 2, y * px + px / 2});
      }
      scatter_details(im, p, owner, blocked.v, interior.v, mw, mh, rock_at, stump_at, seed);
    }
    // rocas rompibles y escombros
    PCG32 rr(seed, fnv1a64("rocks"));
    if (p.singles.count("rock_stage0")) {
      int placed = 0, tries = 0;
      while (placed < 6 && tries < 400) {
        tries++;
        const int x = (int)(rr.random() * mw), y = (int)(rr.random() * mh);
        if (blocked.get(x, y) || path.get(x, y) || water.get(x, y) || edge.get(x, y) || interior.get(x, y)) continue;
        if (y >= 11) continue;
        int stage = 0;
        const double q = rr.random();
        stage = std::min(3, (int)(q * (1.0 + 3.0 * p.st_cracks)));
        blit_over(im, p.singles.at("rock_stage" + std::to_string(stage)), x * px, y * px);
        placed++;
      }
      if (p.strips.count("rock_shatter") && p.st_cracks < 0.1) {
        // un tile de ejemplo mostrando el frame medio de la rotura junto a otra roca
        blit_over(im, p.strips.at("rock_shatter")[p.strips.at("rock_shatter").size() / 2], 2 * px, 9 * px);
      }
    }
    if (p.has_wall) {
      const WallPieces& w = p.wall;
      // sombra sobre el suelo bajo los frentes
      for (int y = 0; y < mh; y++)
        for (int x = 0; x < mw; x++) {
          if (frows[(size_t)y * (size_t)mw + (size_t)x] == H - 1 && !blocked.get(x, y + 1)) blit_over(im, w.shadow, x * px, (y + 1) * px);
        }
      // frentes
      for (int y = 0; y < mh; y++)
        for (int x = 0; x < mw; x++) {
          const int k = frows[(size_t)y * (size_t)mw + (size_t)x];
          if (k < 0 || wall.get(x, y)) continue;
          auto side = [&](int xx) {
            const int kk = (xx < 0 || xx >= mw) ? -2 : frows[(size_t)y * (size_t)mw + (size_t)xx];
            if (kk >= 0 && !wall.get(xx, y)) return 0;
            if (wall.get(xx, y)) return 2;
            return 1;
          };
          const std::string key = "r" + std::to_string(k) + "_L" + std::to_string(side(x - 1)) + "R" + std::to_string(side(x + 1));
          blit_over(im, w.face.at(key), x * px, y * px);
        }
      // ornamentos
      auto swapped = [&](const std::string& name, int x, int y) {
        auto it = p.st_swaps.find(name);
        if (it && p.st_broken > 0 && hrand(thash((uint32_t)x, (uint32_t)y, 99u, (uint32_t)seed)) < p.st_broken && w.features.count(it->str())) return it->str();
        return name;
      };
      auto place = [&](const std::string& role, int x, int y0) {
        auto it = p.feature_roles.find(role);
        if (it == p.feature_roles.end()) return;
        const std::string name = swapped(it->second, x, y0);
        auto ft = w.features.find(name);
        if (ft == w.features.end()) return;
        if (!(wall.get(x, y0 - 1) && frows[(size_t)y0 * (size_t)mw + (size_t)x] == 0)) return;   // solo sobre un frente intacto
        for (int k = 0; k < H; k++) blit_over(im, ft->second[(size_t)k], x * px, (y0 + k) * px);
      };
      place("door", door_x, by1 + 1);
      place("window", 7, by1 + 1);
      place("window", 12, by1 + 1);
      place("torch", 8, by1 + 1);
      place("torch", 10, by1 + 1);
      place("window2", 9, by0 + 1);
      place("window", 12, by0 + 1);
      place("torch", 7, by0 + 1);
      place("banner", 10, by0 + 1);
      place("torch", 13, by0 + 1);
      // tapas
      for (int y = 0; y < mh; y++)
        for (int x = 0; x < mw; x++) draw_auto(im, w.caps, wall, x, y, f, px);
      // columnas del interior
      auto pit = p.feature_roles.find("pillar");
      if (pit != p.feature_roles.end() && w.features.count(pit->second)) {
        const auto& st = w.features.at(pit->second);
        for (int x : {7, 12}) {
          const int y = by1 - 1;   // última fila del interior
          for (int k = 0; k < H; k++) blit_over(im, st[(size_t)k], x * px, (y - H + 1 + k) * px);
        }
      }
      // escombros donde cayó el muro
      if (p.singles.count("rubble"))
        for (const auto& rc : removed) blit_over(im, p.singles.at("rubble"), rc.first * px, rc.second * px);
    }
    out.push_back(std::move(im));
  }
  return out;
}

Image preview_map(const TilePack& p, uint64_t seed, int mw, int mh) { return preview_map_frames(p, seed, mw, mh)[0]; }

// ---------------------------------------------------------------- exportación
namespace {
void write_bytes(const std::string& path, const std::vector<uint8_t>& d) {
  std::ofstream f(path, std::ios::binary);
  if (!f) throw Error(E_IO, "no se pudo escribir " + path);
  f.write((const char*)d.data(), (std::streamsize)d.size());
}
void write_text(const std::string& path, const std::string& t) {
  std::ofstream f(path, std::ios::binary);
  if (!f) throw Error(E_IO, "no se pudo escribir " + path);
  f << t;
}
}  // namespace

void export_pack(const TilePack& p, const std::string& dir, const std::string& res_path) {
  std::filesystem::create_directories(dir);
  for (size_t i = 0; i < p.sources.size(); i++) {
    const Image& im = p.sources[i].atlas;
    write_bytes(dir + "/" + p.ts_sources[i].png, encode_png(im.rgba.data(), im.w, im.h));
  }
  const std::string base = p.biome + "_" + p.state + "_" + std::to_string(p.px);
  write_text(dir + "/" + base + ".tres", godot_tileset_tres(p.ts_sources, p.terrains, res_path, p.px, true));
  write_text(dir + "/" + base + ".json", p.meta.dump(1) + "\n");
  if (p.organic.on) export_organic(p, dir, base);
}

// ---------------------------------------------------------------- comprobaciones
std::string check_palette(const std::vector<Image>& imgs, const std::vector<Rgb>& pal) {
  std::set<Rgb> ps(pal.begin(), pal.end());
  for (size_t k = 0; k < imgs.size(); k++) {
    const Image& im = imgs[k];
    for (size_t i = 0; i < (size_t)im.w * (size_t)im.h; i++) {
      const uint8_t* q = &im.rgba[i * 4];
      if (q[3] == 0) continue;
      Rgb c{{q[0], q[1], q[2]}};
      if (!ps.count(c)) return "color fuera de la paleta " + hex_string(c) + " en el píxel " + std::to_string(i % (size_t)im.w) + "," + std::to_string(i / (size_t)im.w) + " (imagen " + std::to_string(k) + ")";
    }
  }
  return "";
}

std::string check_autoset_edges(const AutoSet& a) {
  const int px = a.px;
  auto col = [&](const AutoCell& c, int side) {   // 0 derecha, 1 izquierda, 2 arriba, 3 abajo
    std::vector<uint8_t> v;
    const Image& im = c.frames[0];
    for (int k = 0; k < px; k++) {
      const int x = side == 0 ? px - 1 : (side == 1 ? 0 : k), y = side == 2 ? 0 : (side == 3 ? px - 1 : k);
      const uint8_t* q = &im.rgba[((size_t)y * (size_t)px + (size_t)x) * 4];
      v.insert(v.end(), q, q + 4);
    }
    return v;
  };
  static const char* names[4] = {"derecho", "izquierdo", "superior", "inferior"};
  for (int side = 0; side < 4; side++) {
    std::map<int, std::vector<uint8_t>> seen;
    for (const AutoCell& c : a.cells) {
      int sig;
      if (a.spec.mode == "blob47") {
        const int m = c.mask;
        static const int sel[4] = {1 | 2 | 4 | 8 | 16, 1 | 128 | 64 | 32 | 16, 64 | 128 | 1 | 2 | 4, 64 | 32 | 16 | 8 | 4};
        sig = m & sel[side];
      } else {
        static const int sel[4] = {2 | 8, 1 | 4, 1 | 2, 4 | 8};
        sig = c.mask & sel[side];
      }
      const std::vector<uint8_t> v = col(c, side);
      auto it = seen.find(sig);
      if (it == seen.end()) seen[sig] = v;
      else if (it->second != v) return std::string("el borde ") + names[side] + " del tile con máscara " + std::to_string(c.mask) + " no depende solo de los bits que lo tocan";
    }
  }
  return "";
}

// ---------------------------------------------------------------- validación global
Json TileCatalog::validate(int* errors_out) const {
  const auto t0 = std::chrono::steady_clock::now();
  entries_prepare();   // resuelve las recetas: después el catálogo solo se lee y las tareas pueden ir en paralelo
  Json issues = Json::array();
  int errors = 0, builds = 0, warnings = 0;
  auto add = [&](const std::string& where, const std::string& msg, bool warn = false) {
    Json j = Json::object();
    j.set("where", where); j.set("message", msg); j.set("severity", warn ? "warning" : "error");
    issues.push(j);
    if (warn) warnings++; else errors++;
  };
  static const int sizes[4] = {16, 24, 32, 64};
  struct Iss { std::string where, msg; };
  struct Res { std::vector<Iss> v; int builds = 0; };

  // ---- recetas (una tarea por receta)
  std::vector<std::string> rids;
  for (const std::string& id : recipe_order) rids.push_back(id);
  std::vector<Res> rres(rids.size());
  parallel_for(rids.size(), jobs, [&](size_t k) {
    const std::string& id = rids[k];
    Res& R_ = rres[k];
    auto issue = [&](const std::string& w, const std::string& m) { R_.v.push_back({w, m}); };
    const TileRecipe* R = nullptr;
    try { R = &recipe(id); } catch (const Error& e) { issue(R_.v.empty() ? recipes.at(id).source + ":" + id : id, e.what()); return; }
    if (R->kind == "feature") return;
    const std::string base = R->source + ":" + id;
    for (int px : sizes) {
      try {
        const TileOut a = render(id, Json::object(), 1, px);
        R_.builds++;
        if (a.frames.empty()) { issue(base + "@" + std::to_string(px), "sin frames"); continue; }
        std::string e = check_palette(a.frames, a.palette);
        if (!e.empty()) issue(base + "@" + std::to_string(px), e);
        bool any = false;
        for (size_t i = 0; i < a.frames[0].rgba.size(); i += 4) any = any || a.frames[0].rgba[i + 3] != 0;
        if (!any) issue(base + "@" + std::to_string(px), "tile vacío");
        bool seam = false;
        if (!R->overlay) {
          // continuidad: el campo desplazado = desplazamiento cíclico del campo (periodicidad exacta, sin costura)
          const int dx = px / 2 + 1, dy = px / 3;
          const TileOut b = render(id, Json::object(), 1, px, dx, dy);
          R_.builds++;
          for (size_t f = 0; f < a.frames.size() && !seam; f++)
            for (int y = 0; y < px && !seam; y++)
              for (int x = 0; x < px; x++) {
                const uint8_t* s = &b.frames[f].rgba[((size_t)y * (size_t)px + (size_t)x) * 4];
                const uint8_t* o = &a.frames[f].rgba[((size_t)((y + dy) % px) * (size_t)px + (size_t)((x + dx) % px)) * 4];
                if (std::memcmp(s, o, 4) != 0) { seam = true; break; }
              }
          if (seam) issue(base + "@" + std::to_string(px), "no es continuo (costura al desplazar)");
        }
        if (seam) continue;
        if (a.frames.size() > 1) {
          const TileOut loop = render(id, Json::object(), 1, px, 0, 0, 1.0);
          R_.builds++;
          for (size_t f = 0; f < a.frames.size(); f++)
            if (loop.frames[f].rgba != a.frames[f].rgba) { issue(base + "@" + std::to_string(px), "la animación no cierra el bucle en el tiempo"); break; }
        }
        // con desgaste fuerte también debe construirse y mantener la paleta
        Json ov = Json::object();
        for (const char* k : {"age", "moss", "dirt", "cracks", "damage"}) ov.set(k, 1.0);
        const TileOut w = render(id, ov, 3, px);
        R_.builds++;
        std::string e2 = check_palette(w.frames, w.palette);
        if (!e2.empty()) issue(base + "@" + std::to_string(px) + "+desgaste", e2);
      } catch (const Error& e) {
        issue(base + "@" + std::to_string(px), e.what());
      }
    }
    if (R->kind == "wall") {
      for (int px : sizes)
        for (int h = 1; h <= 3; h++) {
          const std::string w = base + "@" + std::to_string(px) + " h" + std::to_string(h);
          try {
            const WallPieces wp = build_wall(*this, id, Json::object(), 1, px, h);
            R_.builds++;
            if (wp.caps.cells.size() != 47) issue(w, "la tapa no tiene 47 piezas");
            if ((int)wp.face.size() != 9 * h) issue(w, "frentes incompletos");
            if (wp.features.size() != wall_feature_names().size()) issue(w, "faltan ornamentos");
            std::vector<Image> all;
            for (const auto& kv : wp.face) all.push_back(kv.second);
            for (const auto& kv : wp.features) for (const Image& im : kv.second) all.push_back(im);
            all.push_back(wp.shadow);
            for (const AutoCell& c : wp.caps.cells) all.push_back(c.frames[0]);
            std::string e = check_palette(all, wp.palette);
            if (!e.empty()) issue(w, e);
            e = check_autoset_edges(wp.caps);
            if (!e.empty()) issue(w + ".tapa", e);
          } catch (const Error& er) {
            issue(w, er.what());
          }
        }
    }
    if (R->kind == "rails") {
      for (int px : sizes) {
        const std::string w = base + "@" + std::to_string(px) + " vías";
        try {
          const RailSet rs = build_rails(*this, id, Json::object(), 1, px);
          R_.builds++;
          if (rs.pieces.size() != 16) issue(w, "la vía no tiene 16 piezas");
          std::string e = check_palette(rs.pieces, rs.palette);
          if (!e.empty()) issue(w, e);
          e = check_rails_edges(rs);
          if (!e.empty()) issue(w, e);
        } catch (const Error& er) {
          issue(w, er.what());
        }
      }
    }
  });
  for (const Res& r : rres) {
    builds += r.builds;
    for (const Iss& i : r.v) add(i.where, i.msg);
  }

  // ---- biomas (una tarea por bioma, estado y tamaño)
  struct BT { std::string b, st; int px; };
  std::vector<BT> bts;
  for (const std::string& bid : biome_order)
    for (const char* st : {"nuevo", "gastado", "musgoso", "ruinas"})
      for (int px : sizes) bts.push_back({bid, st, px});
  std::vector<Res> bres(bts.size());
  parallel_for(bts.size(), jobs, [&](size_t k) {
    const BT& t = bts[k];
    Res& R_ = bres[k];
    const std::string w = biome(t.b).source + ":" + t.b + "/" + t.st + "@" + std::to_string(t.px);
    auto issue = [&](const std::string& ww, const std::string& m) { R_.v.push_back({ww, m}); };
    try {
      const TilePack p = build_pack(t.b, t.st, t.px, 1);
      R_.builds++;
      std::vector<Image> all;
      for (const auto& s : p.sources) all.push_back(s.atlas);
      std::string e = check_palette(all, p.palette);
      if (!e.empty()) issue(w, e);
      for (const auto& kv : p.autos) {
        e = check_autoset_edges(kv.second);
        if (!e.empty()) issue(w + "." + kv.first, e);
      }
      const std::string tres = godot_tileset_tres(p.ts_sources, p.terrains, "res://tiles/", t.px, true);
      const std::vector<TresTile> parsed = parse_godot_tileset_tres(tres);
      size_t expect = 0;
      for (const auto& s : p.ts_sources) expect += s.tiles.size();
      if (parsed.size() != expect) issue(w, "el .tres no contiene todos los tiles");
      for (const TresTile& tt : parsed)
        if (tt.terrain >= 0 && tt.bits.size() != 8 && tt.bits.size() != 4) issue(w, "tile con terreno y bits de emparejamiento incompletos");
      if (t.px == 16 || t.st == std::string("ruinas")) {
        const Image m = preview_map(p, 1);
        if (m.w != 24 * t.px || m.h != 16 * t.px) issue(w, "mapa de ejemplo con tamaño inesperado");
      }
    } catch (const Error& er) {
      issue(w, er.what());
    }
  });
  for (const Res& r : bres) {
    builds += r.builds;
    for (const Iss& i : r.v) add(i.where, i.msg);
  }

  // ---- entradas de tile
  validate_entries(issues, errors, warnings, builds);

  Json rep = Json::object();
  rep.set("recipes", (int)recipe_order.size()); rep.set("entries", (int)entry_order.size()); rep.set("biomes", (int)biome_order.size());
  rep.set("builds", builds); rep.set("errors", errors); rep.set("warnings", warnings);
  rep.set("seconds", std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count());
  rep.set("issues", issues);
  if (errors_out) *errors_out = errors;
  return rep;
}

}  // namespace pm
