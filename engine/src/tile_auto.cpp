// © 2026 Byleem Codex.
// Autotiles: blob de 47 (Godot "Match Corners and Sides", modo 0) y esquinas de 16 (modo 1), con fronteras irregulares
// por ruido, recortes de borde (flecos, bordillo, sombra) y exportación de TileSet .tres de Godot 4.
//
// Modelo: el píxel es de A si  S = F - inset + ruido >= 0, donde F es la distancia (exacta, euclídea) del píxel a las celdas
// vecinas de B (lados y esquinas), con esquinas convexas redondeadas. Como F es una función global del mapa y el ruido es
// periódico por tile, cada tile coincide con sus vecinos: la columna del borde depende solo de los bits que tocan ese borde.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <sstream>
#include "pixelart.hpp"
#include "tiles_int.hpp"

namespace pm {

static const int N_ = 1, NE_ = 2, E_ = 4, SE_ = 8, S_ = 16, SW_ = 32, W_ = 64, NW_ = 128;

int blob_normalize(int m) {
  int o = m & (N_ | E_ | S_ | W_);
  if ((m & N_) && (m & E_) && (m & NE_)) o |= NE_;
  if ((m & E_) && (m & S_) && (m & SE_)) o |= SE_;
  if ((m & S_) && (m & W_) && (m & SW_)) o |= SW_;
  if ((m & W_) && (m & N_) && (m & NW_)) o |= NW_;
  return o;
}
std::vector<int> blob47_masks() {
  std::vector<int> v;
  for (int m = 0; m < 256; m++) if (blob_normalize(m) == m) v.push_back(m);
  return v;
}
int blob_mask_at(const std::vector<uint8_t>& map, int mw, int mh, int x, int y, uint8_t outside) {
  auto at = [&](int xx, int yy) { return (xx < 0 || yy < 0 || xx >= mw || yy >= mh) ? outside == 1 : map[(size_t)yy * (size_t)mw + (size_t)xx] == 1; };
  int m = 0;
  if (at(x, y - 1)) m |= N_;
  if (at(x + 1, y - 1)) m |= NE_;
  if (at(x + 1, y)) m |= E_;
  if (at(x + 1, y + 1)) m |= SE_;
  if (at(x, y + 1)) m |= S_;
  if (at(x - 1, y + 1)) m |= SW_;
  if (at(x - 1, y)) m |= W_;
  if (at(x - 1, y - 1)) m |= NW_;
  return blob_normalize(m);
}
// Esquinas (modo dual): un vértice es de A si las 4 celdas que lo rodean son de A (así una celda de A aislada = tile vacío)
int corner_mask_at(const std::vector<uint8_t>& map, int mw, int mh, int x, int y, uint8_t outside) {
  auto at = [&](int xx, int yy) { return (xx < 0 || yy < 0 || xx >= mw || yy >= mh) ? outside == 1 : map[(size_t)yy * (size_t)mw + (size_t)xx] == 1; };
  const bool c = at(x, y);
  int m = 0;
  // vértice de la esquina superior izquierda: celdas (x-1,y-1),(x,y-1),(x-1,y),(x,y)
  if (c && at(x - 1, y) && at(x, y - 1) && at(x - 1, y - 1)) m |= 1;
  if (c && at(x + 1, y) && at(x, y - 1) && at(x + 1, y - 1)) m |= 2;
  if (c && at(x - 1, y) && at(x, y + 1) && at(x - 1, y + 1)) m |= 4;
  if (c && at(x + 1, y) && at(x, y + 1) && at(x + 1, y + 1)) m |= 8;
  return m;
}

int AutoSet::index_of(int mask) const {
  for (size_t i = 0; i < cells.size(); i++) if (cells[i].mask == mask) return (int)i;
  return -1;
}
int AutoSet::cell_for(const std::vector<uint8_t>& map, int mw, int mh, int x, int y, uint8_t outside) const {
  if (spec.mode == "corners16") return index_of(corner_mask_at(map, mw, mh, x, y, outside));
  return index_of(blob_mask_at(map, mw, mh, x, y, outside));
}

const char* godot_peering_name(const std::string& mode, int i) {
  static const char* blob[8] = {"top_side", "top_right_corner", "right_side", "bottom_right_corner", "bottom_side", "bottom_left_corner", "left_side", "top_left_corner"};
  static const char* cor[4] = {"top_left_corner", "top_right_corner", "bottom_left_corner", "bottom_right_corner"};
  return mode == "corners16" ? cor[i & 3] : blob[i & 7];
}

// ---------------------------------------------------------------- campo de máscara
namespace {
struct MaskVal { double S; int dirs; };   // dirs: N=1,E=2,S=4,W=8

MaskVal blob_eval(int mask, double u, double v, const AutoSpec& sp, double noise01) {
  const double d = sp.inset, rr = sp.round;
  double F = 1e9;
  int dirs = 0;
  auto cand = [&](double dist, int dr) { if (dist < F) { F = dist; dirs = dr; } };
  const bool n = mask & N_, e = mask & E_, s = mask & S_, w = mask & W_;
  if (!n) cand(v, 1);
  if (!e) cand(1 - u, 2);
  if (!s) cand(1 - v, 4);
  if (!w) cand(u, 8);
  if ((mask & N_) && (mask & E_) && !(mask & NE_)) cand(std::hypot(1 - u, v), 3);
  if ((mask & E_) && (mask & S_) && !(mask & SE_)) cand(std::hypot(1 - u, 1 - v), 6);
  if ((mask & S_) && (mask & W_) && !(mask & SW_)) cand(std::hypot(u, 1 - v), 12);
  if ((mask & W_) && (mask & N_) && !(mask & NW_)) cand(std::hypot(u, v), 9);
  // esquinas convexas redondeadas (dos lados de B contiguos)
  auto round_corner = [&](double da, double db, int dr) {
    const double a = da - d, b = db - d;
    if (a < rr && b < rr && rr > 0) {
      const double fe = d + rr - std::hypot(rr - a, rr - b);
      if (fe < F + 1e-12) { F = fe; dirs = dr; }
      // dentro de la zona el valor redondeado sustituye al bruto
      F = std::min(F, fe);
    }
  };
  if (!n && !w) round_corner(u, v, 9);
  if (!n && !e) round_corner(1 - u, v, 3);
  if (!s && !w) round_corner(u, 1 - v, 12);
  if (!s && !e) round_corner(1 - u, 1 - v, 6);
  if (F > 1e8) return {1e9, 0};
  return {F - d + (noise01 - 0.5) * 2.0 * sp.noise, dirs};
}

MaskVal corner_eval(int mask, double u, double v, const AutoSpec& sp, double noise01) {
  auto sm = [](double t) { return t * t * (3 - 2 * t); };
  const double uu = sm(u), vv = sm(v);
  const double w = ((mask & 1) ? 1.0 : 0.0) * (1 - uu) * (1 - vv) + ((mask & 2) ? 1.0 : 0.0) * uu * (1 - vv) +
                   ((mask & 4) ? 1.0 : 0.0) * (1 - uu) * vv + ((mask & 8) ? 1.0 : 0.0) * uu * vv;
  if (mask == 15) return {1e9, 0};
  if (mask == 0) return {-1e9, 0};
  return {(w - 0.5) * 0.9 + (noise01 - 0.5) * 2.0 * sp.noise, 15};
}

bool trim_matches(const AutoTrim& t, int dirs) {
  if (t.dirs == "all") return true;
  if (t.dirs.size() == 2 && t.dirs[0] == '=') {   // "=S": solo cuando el borde mira exactamente a ese lado
    const char ch = t.dirs[1];
    return dirs == (ch == 'N' ? 1 : ch == 'E' ? 2 : ch == 'S' ? 4 : ch == 'W' ? 8 : 0);
  }
  for (char ch : t.dirs) {
    const int bit = ch == 'N' ? 1 : ch == 'E' ? 2 : ch == 'S' ? 4 : ch == 'W' ? 8 : 0;
    if (dirs & bit) return true;
  }
  return false;
}
}  // namespace

AutoSet build_autoset(const AutoSpec& spec, const std::vector<Image>& a_frames, const std::vector<Image>& b_frames, int px, uint64_t seed,
                      double fps) {
  if (a_frames.empty()) throw Error(E_ARG, "autotile: falta la textura A");
  if (!spec.b_transparent && b_frames.empty()) throw Error(E_ARG, "autotile: falta la textura B");
  if (spec.mode != "blob47" && spec.mode != "corners16") throw Error(E_ASSET, "autotile: modo desconocido '" + spec.mode + "' (blob47 o corners16)");
  if (spec.inset < 0 || spec.inset > 0.42) throw Error(E_ASSET, "autotile: inset fuera de rango (0..0.42)");
  AutoSet set;
  set.spec = spec;
  set.px = px;
  set.fps = fps;
  set.frames = (int)std::max(a_frames.size(), b_frames.size());
  std::vector<int> masks;
  if (spec.mode == "blob47") { masks = blob47_masks(); set.cols = 8; }
  else { for (int m = 0; m < 16; m++) masks.push_back(m); set.cols = 4; }
  set.rows = ((int)masks.size() + set.cols - 1) / set.cols;
  Noise N;
  N.seed = (uint32_t)(seed * 2654435761ULL) ^ 0xA5A5u;
  std::vector<std::vector<Rgb>> trim_ramps;
  std::vector<Rgb> pal;
  for (const AutoTrim& t : spec.trims) {
    trim_ramps.push_back(tile_style_pixel() ? pixel_tile_ramp(tile_ramp(t.ramp)) : tile_ramp(t.ramp));
    for (const Rgb& c : trim_ramps.back()) pal.push_back(c);
  }
  std::sort(pal.begin(), pal.end());
  pal.erase(std::unique(pal.begin(), pal.end()), pal.end());
  set.palette = pal;
  const int fq = std::max(1, spec.noise_freq);
  const double px1 = 1.0 / px;
  set.atlas.w = set.cols * set.frames * px;
  set.atlas.h = set.rows * px;
  set.atlas.rgba = std::vector<uint8_t>((size_t)set.atlas.w * (size_t)set.atlas.h * 4, 0);
  for (size_t mi = 0; mi < masks.size(); mi++) {
    AutoCell cell;
    cell.mask = masks[mi];
    cell.ax = ((int)mi % set.cols) * set.frames;
    cell.ay = (int)mi / set.cols;
    for (int fr = 0; fr < set.frames; fr++) {
      const Image& A = a_frames[(size_t)fr % a_frames.size()];
      const Image* B = b_frames.empty() ? nullptr : &b_frames[(size_t)fr % b_frames.size()];
      Image out;
      out.w = out.h = px;
      out.rgba = std::vector<uint8_t>((size_t)px * (size_t)px * 4, 0);
      for (int y = 0; y < px; y++)
        for (int x = 0; x < px; x++) {
          const double u = (x + 0.5) / px, v = (y + 0.5) / px;
          const double nz = N.fbm(u, v, fq, fq, 2, 7);
          const MaskVal mv = spec.mode == "blob47" ? blob_eval(cell.mask, u, v, spec, nz) : corner_eval(cell.mask, u, v, spec, nz);
          const bool isA = mv.S >= 0;
          uint8_t* o = &out.rgba[((size_t)y * (size_t)px + (size_t)x) * 4];
          if (isA) std::memcpy(o, &A.rgba[((size_t)y * (size_t)px + (size_t)x) * 4], 4);
          else if (B) std::memcpy(o, &B->rgba[((size_t)y * (size_t)px + (size_t)x) * 4], 4);
          else { o[0] = o[1] = o[2] = 0; o[3] = 0; }
          if (mv.S > 1e8 || mv.S < -1e8) continue;
          // estilo pixel: matas de la orilla de hierba que sobresalen 1-2 px sobre el terreno vecino
          if (tile_style_pixel() && !isA && B) {
            for (size_t ti = 0; ti < spec.trims.size(); ti++) {
              if (spec.trims[ti].side != "a" || spec.trims[ti].ramp.compare(0, 5, "grass") != 0) continue;
              const auto& r = trim_ramps[ti];
              const double d = -mv.S * px, h = N.rnd((uint32_t)x, (uint32_t)(y / 2), 7, 71);
              const int top = (int)r.size() - 1;
              int idx = -1;
              if (d < 1.0 && h > 0.45) idx = h > 0.8 ? top : top - 1;
              else if (d < 2.0 && h > 0.82) idx = top;
              else if (d < 2.0 && h < 0.22) idx = 0;
              if (idx >= 0) { const Rgb& c = r[(size_t)std::max(0, idx)]; o[0] = (uint8_t)c.v[0]; o[1] = (uint8_t)c.v[1]; o[2] = (uint8_t)c.v[2]; o[3] = 255; }
              break;
            }
          }
          for (size_t ti = 0; ti < spec.trims.size(); ti++) {
            const AutoTrim& t = spec.trims[ti];
            if (!trim_matches(t, mv.dirs)) continue;
            const double jw = 1.0 + t.jitter * (N.value(u, v, 5, 5, 31 + (uint32_t)ti) * 2.0 - 1.0);
            const double w = std::max(t.width, px1) * jw;
            const double off = t.offset;
            const double dist = t.side == "a" ? mv.S : -mv.S;
            if (t.side == "a" ? !isA : isA) continue;
            if (dist < off || dist >= off + w) continue;
            if (t.fringe > 0 && N.rnd((uint32_t)x, (uint32_t)y, 3, 59 + (uint32_t)ti) >= t.fringe) continue;
            if (t.dither && ((x + y) & 1)) continue;
            if (t.alpha < 255 && o[3] != 0) continue;   // las sombras translúcidas solo sobre transparente (no crean colores nuevos)
            const auto& r = trim_ramps[ti];
            const int idx = std::max(0, std::min((int)r.size() - 1, (int)std::floor(t.tone * (double)r.size())));
            o[0] = (uint8_t)r[(size_t)idx].v[0]; o[1] = (uint8_t)r[(size_t)idx].v[1]; o[2] = (uint8_t)r[(size_t)idx].v[2];
            o[3] = (uint8_t)t.alpha;
          }
        }
      for (int y = 0; y < px; y++)
        std::memcpy(&set.atlas.rgba[((size_t)(cell.ay * px + y) * (size_t)set.atlas.w + (size_t)((cell.ax + fr) * px)) * 4], &out.rgba[(size_t)y * (size_t)px * 4], (size_t)px * 4);
      cell.frames.push_back(std::move(out));
    }
    set.cells.push_back(std::move(cell));
  }
  set.b_frames = b_frames;
  if (set.b_frames.empty()) {
    Image e;
    e.w = e.h = px;
    e.rgba = std::vector<uint8_t>((size_t)px * (size_t)px * 4, 0);
    set.b_frames.push_back(e);
  }
  return set;
}


// ---------------------------------------------------------------- JSON <-> AutoSpec
namespace {
AutoTrim mk_trim(const char* side, const char* ramp, double width, double tone, double jitter = 0, double fringe = 0, int alpha = 255,
                 double offset = 0, const char* dirs = "all", int dither = 0) {
  AutoTrim t;
  t.side = side; t.ramp = ramp; t.width = width; t.tone = tone; t.jitter = jitter; t.fringe = fringe; t.alpha = alpha; t.offset = offset;
  t.dirs = dirs; t.dither = dither;
  return t;
}
AutoTrim parse_trim(const Json& j, const std::string& where) {
  AutoTrim t;
  t.side = j.get_str("side", "a");
  if (t.side != "a" && t.side != "b") throw Error(E_ASSET, where + ".side: debe ser a o b");
  t.dirs = j.get_str("dirs", "all");
  t.ramp = j.get_str("ramp", "");
  if (t.ramp.empty()) throw Error(E_ASSET, where + ": falta 'ramp'");
  t.width = j.get_num("width", 0.06); t.offset = j.get_num("offset", 0); t.tone = j.get_num("tone", 0.5);
  t.jitter = j.get_num("jitter", 0); t.fringe = j.get_num("fringe", 0); t.alpha = (int)j.get_num("alpha", 255);
  t.dither = (int)j.get_num("dither", 0);
  return t;
}
}  // namespace

AutoSpec autospec_from_json(const Json& j) {
  AutoSpec s;
  if (j.is_null()) return s;
  if (!j.is_object()) throw Error(E_ASSET, "autotile: la especificación debe ser un objeto");
  static const char* keys[] = {"mode", "inset", "noise", "noise_freq", "round", "b_transparent", "style", "trim_ramp", "trim2_ramp", "trims", "width"};
  for (const auto& m : j.members()) {
    bool ok = false;
    for (const char* k : keys) ok = ok || m.first == k;
    if (!ok) throw Error(E_ASSET, "autotile: clave desconocida '" + m.first + "'");
  }
  s.mode = j.get_str("mode", s.mode);
  s.inset = j.get_num("inset", s.inset);
  s.noise = j.get_num("noise", s.noise);
  s.noise_freq = (int)j.get_num("noise_freq", s.noise_freq);
  s.round = j.get_num("round", s.round);
  s.b_transparent = j.has("b_transparent") && j.get("b_transparent").as_bool();
  const std::string style = j.get_str("style", "none");
  const std::string tr = j.get_str("trim_ramp", "grass"), tr2 = j.get_str("trim2_ramp", "shadow");
  const double w = j.get_num("width", 0.07);
  if (style == "grass") {
    s.trims.push_back(mk_trim("b", tr.c_str(), w * 0.9, 0.0, 0.5));
    s.trims.push_back(mk_trim("a", tr.c_str(), w * 0.8, 0.95, 0.6));
    s.trims.push_back(mk_trim("b", tr.c_str(), w * 1.4, 0.55, 0.3, 0.45, 255, w * 0.9));
  } else if (style == "curb") {
    s.trims.push_back(mk_trim("a", tr.c_str(), w * 0.7, 0.9, 0.2));
    s.trims.push_back(mk_trim("a", tr.c_str(), w * 0.5, 0.2, 0.0, 0, 255, w * 0.7));
    s.trims.push_back(mk_trim("b", tr.c_str(), w * 1.0, 0.0, 0.0));
  } else if (style == "shore") {
    s.trims.push_back(mk_trim("a", tr.c_str(), w * 0.5, 0.0, 0.3));
    s.trims.push_back(mk_trim("b", tr2.c_str(), w * 1.1, 0.85, 0.6, 0.0, 255, 0.0));
  } else if (style == "dark") {
    s.trims.push_back(mk_trim("a", tr.c_str(), w * 0.7, 0.0, 0.0));
  } else if (style == "shadow") {
    s.trims.push_back(mk_trim("b", tr2.c_str(), w * 2.0, 0.0, 0.3, 0.0, 100));
  } else if (style == "rim") {
    s.trims.push_back(mk_trim("b", tr.c_str(), w * 0.8, 0.0, 0.0));
    s.trims.push_back(mk_trim("a", tr2.c_str(), w * 0.7, 0.85, 0.0));
  } else if (style != "none") {
    throw Error(E_ASSET, "autotile: estilo desconocido '" + style + "' (none, grass, curb, shore, dark, shadow, rim)");
  }
  if (j.has("trims"))
    for (size_t i = 0; i < j.get("trims").size(); i++) s.trims.push_back(parse_trim(j.get("trims").at(i), "autotile.trims[" + std::to_string(i) + "]"));
  return s;
}
Json autospec_to_json(const AutoSpec& s) {
  Json o = Json::object();
  o.set("mode", s.mode); o.set("inset", s.inset); o.set("noise", s.noise); o.set("noise_freq", s.noise_freq); o.set("round", s.round);
  o.set("b_transparent", s.b_transparent);
  Json ts = Json::array();
  for (const AutoTrim& t : s.trims) {
    Json j = Json::object();
    j.set("side", t.side); j.set("dirs", t.dirs); j.set("ramp", t.ramp); j.set("width", t.width); j.set("offset", t.offset);
    j.set("tone", t.tone); j.set("jitter", t.jitter); j.set("fringe", t.fringe); j.set("alpha", t.alpha);
    ts.push(j);
  }
  o.set("trims", ts);
  return o;
}

// ---------------------------------------------------------------- TileSet de Godot 4
std::string godot_tileset_tres(const std::vector<TsSource>& sources, const std::vector<TsTerrain>& terrains, const std::string& res_path,
                               int px, bool physics) {
  std::ostringstream o;
  const size_t load_steps = 1 + sources.size() * 2;
  o << "[gd_resource type=\"TileSet\" load_steps=" << load_steps << " format=3]\n\n";
  for (size_t i = 0; i < sources.size(); i++)
    o << "[ext_resource type=\"Texture2D\" path=\"" << res_path << sources[i].png << "\" id=\"" << (i + 1) << "_tex\"]\n";
  o << "\n";
  int mode = 0;
  bool mode_set = false;
  for (size_t i = 0; i < sources.size(); i++) {
    const TsSource& s = sources[i];
    o << "[sub_resource type=\"TileSetAtlasSource\" id=\"TileSetAtlasSource_" << i << "\"]\n";
    o << "texture = ExtResource(\"" << (i + 1) << "_tex\")\n";
    o << "texture_region_size = Vector2i(" << s.px << ", " << s.px << ")\n";
    const int half = s.px / 2;
    for (const TsTile& t : s.tiles) {
      const std::string c = std::to_string(t.ax) + ":" + std::to_string(t.ay);
      if (t.frames > 1) {
        o << c << "/animation_speed = " << py_float_repr(s.fps > 0 ? s.fps : 6.0) << "\n";
        for (int f = 0; f < t.frames; f++) o << c << "/animation_frame_" << f << "/duration = 1.0\n";
      }
      o << c << "/0 = 0\n";
      if (t.terrain >= 0) {
        if (!mode_set) { mode = s.mode == "corners16" ? 1 : 0; mode_set = true; }
        o << c << "/0/terrain_set = 0\n";
        o << c << "/0/terrain = " << t.terrain << "\n";
        for (size_t b = 0; b < t.bits.size(); b++)
          o << c << "/0/terrains_peering_bit/" << godot_peering_name(s.mode, (int)b) << " = " << t.bits[b] << "\n";
      }
      if (physics && t.solid) {
        o << c << "/0/physics_layer_0/polygon_0/points = PackedVector2Array(" << -half << ", " << -half << ", " << half << ", " << -half << ", "
          << half << ", " << half << ", " << -half << ", " << half << ")\n";
      }
    }
    o << "\n";
  }
  o << "[resource]\n";
  o << "tile_size = Vector2i(" << px << ", " << px << ")\n";
  if (physics) o << "physics_layer_0/collision_layer = 1\n";
  if (!terrains.empty()) {
    o << "terrain_set_0/mode = " << mode << "\n";
    for (size_t i = 0; i < terrains.size(); i++) {
      o << "terrain_set_0/terrain_" << i << "/name = \"" << terrains[i].name << "\"\n";
      char col[96];
      std::snprintf(col, sizeof col, "Color(%.3f, %.3f, %.3f, 1)", terrains[i].color.v[0] / 255.0, terrains[i].color.v[1] / 255.0, terrains[i].color.v[2] / 255.0);
      o << "terrain_set_0/terrain_" << i << "/color = " << col << "\n";
    }
  }
  for (size_t i = 0; i < sources.size(); i++) o << "sources/" << i << " = SubResource(\"TileSetAtlasSource_" << i << "\")\n";
  return o.str();
}

std::vector<TresTile> parse_godot_tileset_tres(const std::string& text) {
  std::vector<TresTile> out;
  std::istringstream in(text);
  std::string line;
  int source = -1;
  while (std::getline(in, line)) {
    if (line.rfind("[sub_resource", 0) == 0) { source++; continue; }
    if (line.rfind("[resource]", 0) == 0) break;
    int ax, ay, idx;
    if (std::sscanf(line.c_str(), "%d:%d/%d = 0", &ax, &ay, &idx) == 3 && line.find("/0 = 0") != std::string::npos && line.find("terrain") == std::string::npos) {
      TresTile t;
      t.source = source; t.ax = ax; t.ay = ay;
      out.push_back(t);
      continue;
    }
    if (out.empty()) continue;
    TresTile& t = out.back();
    const size_t p = line.find('/');
    if (p == std::string::npos) continue;
    const std::string coord = std::to_string(t.ax) + ":" + std::to_string(t.ay);
    if (line.compare(0, coord.size(), coord) != 0) continue;
    int val;
    if (line.find("/terrain_set = ") != std::string::npos && std::sscanf(line.c_str() + line.find("= ") + 2, "%d", &val) == 1) t.terrain_set = val;
    else if (line.find("/0/terrain = ") != std::string::npos && std::sscanf(line.c_str() + line.find("= ") + 2, "%d", &val) == 1) t.terrain = val;
    else if (line.find("terrains_peering_bit/") != std::string::npos) {
      const size_t a = line.find("terrains_peering_bit/") + 21, b = line.find(" = ");
      if (std::sscanf(line.c_str() + b + 3, "%d", &val) == 1) t.bits[line.substr(a, b - a)] = val;
    }
  }
  return out;
}

// ---------------------------------------------------------------- TileCatalog::autotile y hojas de vista previa
AutoSet TileCatalog::autotile(const std::string& a_id, const std::string& b_id, const Json& a_over, const Json& b_over, const Json& spec_json,
                              uint64_t seed, int px) const {
  const TileStyleScope style(pixel);
  AutoSpec spec = autospec_from_json(spec_json);
  TileOut a = render(a_id, a_over, seed, px);
  TileOut b;
  if (!b_id.empty()) b = render(b_id, b_over, seed + 17, px);
  else spec.b_transparent = true;
  AutoSet set = build_autoset(spec, a.frames, b.frames, px, seed, std::max(a.fps, b_id.empty() ? 0.0 : b.fps));
  std::set<Rgb> pal(set.palette.begin(), set.palette.end());
  for (const Rgb& c : a.palette) pal.insert(c);
  for (const Rgb& c : b.palette) pal.insert(c);
  set.palette.assign(pal.begin(), pal.end());
  return set;
}

Image autoset_sheet(const AutoSet& a, int scale) {
  std::vector<Image> v;
  for (const AutoCell& c : a.cells) v.push_back(c.frames[0]);
  return tile_sheet(v, a.cols, scale, 2);
}

}  // namespace pm
