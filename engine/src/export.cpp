// © 2026 Byleem Codex.
#include "export.hpp"
#include <algorithm>
#include <cstdio>
#include <cstring>

namespace pm {

std::string sheet_file_name(const std::string& name, const std::string& anim) { return name + "_" + anim + ".png"; }
std::string combined_file_name(const std::string& name) { return name + "_sheet.png"; }

static void blit(Image& dst, const uint8_t* src, int sw, int sh, int x0, int y0) {
  for (int y = 0; y < sh; y++)
    std::memcpy(&dst.rgba[((size_t)(y0 + y) * (size_t)dst.w + (size_t)x0) * 4], &src[(size_t)y * (size_t)sw * 4], (size_t)sw * 4);
}

Image anim_sheet(const Session& s, const FrameSet& fs, size_t ci) {
  const int sz = s.size();
  const int nf = s.clip(ci).frames;
  Image im;
  im.w = sz * nf;
  im.h = sz * (int)s.dirs.size();
  im.rgba.assign((size_t)im.w * (size_t)im.h * 4, 0);
  for (size_t di = 0; di < s.dirs.size(); di++)
    for (int f = 0; f < nf; f++) blit(im, fs.data[ci][di][(size_t)f].data(), sz, sz, f * sz, (int)di * sz);
  return im;
}

Image combined_sheet(const Session& s, const FrameSet& fs) {
  const int sz = s.size();
  int cols = 0;
  for (size_t ci = 0; ci < s.clip_count(); ci++) cols = std::max(cols, s.clip(ci).frames);
  Image im;
  im.w = sz * cols;
  im.h = sz * (int)(s.clip_count() * s.dirs.size());
  im.rgba.assign((size_t)im.w * (size_t)im.h * 4, 0);
  size_t row = 0;
  for (size_t ci = 0; ci < s.clip_count(); ci++)
    for (size_t di = 0; di < s.dirs.size(); di++, row++)
      for (int f = 0; f < s.clip(ci).frames; f++) blit(im, fs.data[ci][di][(size_t)f].data(), sz, sz, f * sz, (int)row * sz);
  return im;
}

void sheet_size(const Session& s, int clip_i, int& w, int& h) {
  const int sz = s.size();
  if (clip_i >= 0) {
    w = sz * s.clip((size_t)clip_i).frames;
    h = sz * (int)s.dirs.size();
    return;
  }
  int cols = 0;
  for (size_t ci = 0; ci < s.clip_count(); ci++) cols = std::max(cols, s.clip(ci).frames);
  w = sz * cols;
  h = sz * (int)(s.clip_count() * s.dirs.size());
}

// ---------------------------------------------------------------- metadatos
static Json jnum(double v, bool is_int) { return is_int ? Json((int64_t)v) : Json(v); }

Json metadata(const Session& s, const std::string& name) {
  const RenderConfig& cfg = s.renderer->config();
  const double ppu = cfg.ppu;
  Json dirs = Json::array();
  for (size_t i = 0; i < s.dirs.size(); i++) {
    Json d = Json::object();
    d.set("name", s.dirs[i].name);
    d.set("azimuth", jnum(s.dirs[i].azimuth, s.dirs[i].az_int));
    d.set("row", (int)i);
    dirs.push(d);
  }
  const size_t nd = s.dirs.size();
  Json anims = Json::object();
  for (size_t ai = 0; ai < s.clip_count(); ai++) {
    const Clip& c = s.clip(ai);
    Json e = Json::object();
    e.set("frames", c.frames);
    e.set("fps", jnum(c.fps, c.fps_int));
    e.set("loop", c.loop);
    e.set("kind", c.kind);
    Json ev = Json::array();
    for (const ClipEvent& x : c.events) {
      Json o = Json::object();
      o.set("frame", x.frame); o.set("name", x.name); o.set("foot", x.foot);
      ev.push(o);
    }
    e.set("events", ev);
    e.set("sheet", sheet_file_name(name, c.name));
    e.set("combined_row_start", (int)(ai * nd));
    Json rows = Json::object();
    for (size_t i = 0; i < nd; i++) rows.set(s.dirs[i].name, (int)(ai * nd + i));
    e.set("rows", rows);
    if (c.has_speed) {
      e.set("speed_px_per_s", py_round_digits(c.speed * ppu, 3));
      e.set("stride_px", py_round_digits(c.stride * ppu, 3));
    }
    if (c.kind == "transition") {
      e.set("from", c.from); e.set("to", c.to);
      e.set("from_frame", c.from_frame); e.set("to_frame", c.to_frame);
    }
    anims.set(c.name, e);
  }
  Json trans = Json::array();
  for (const Clip& c : s.clips) {
    if (c.kind != "transition") continue;
    Json t = Json::object();
    t.set("name", c.name); t.set("from", c.from); t.set("to", c.to);
    t.set("from_frame", c.from_frame); t.set("to_frame", c.to_frame); t.set("frames", c.frames);
    t.set("note", "reproducir 'from' hasta from_frame, luego esta transición, luego 'to' desde to_frame");
    trans.push(t);
  }
  Json pal = Json::array();
  {
    std::vector<std::string> hx;
    for (const Rgb& c : s.asset->palette()) hx.push_back(hex_string(c));
    std::sort(hx.begin(), hx.end());
    for (const auto& h : hx) pal.push(h);
  }
  Json m = Json::object();
  m.set("generator", "paradice-motor");
  m.set("version", 1);
  m.set("name", s.name);
  m.set("seed", s.has_seed ? Json::uint(s.seed) : Json());
  m.set("preset", s.preset.name);
  Json view = Json::object();
  view.set("name", s.view);
  view.set("pitch_deg", cfg.pitch);
  view.set("yaw_offset_deg", cfg.yaw_offset);
  view.set("pixels_per_unit", py_round_digits(ppu, 4));
  view.set("mirrored_dirs", s.mirrored);
  m.set("view", view);
  Json fr = Json::object();
  fr.set("width", cfg.size); fr.set("height", cfg.size);
  m.set("frame", fr);
  Json an = Json::object();
  an.set("x", cfg.anchor[0]);
  an.set("y", cfg.anchor_y_int ? Json((int64_t)cfg.anchor[1]) : Json(cfg.anchor[1]));
  m.set("anchor", an);
  m.set("directions", dirs);
  m.set("animations", anims);
  m.set("transitions", trans);
  m.set("combined_sheet", combined_file_name(name));
  m.set("palette", pal);
  Json ol = Json::object();
  ol.set("mode", cfg.outline == OutlineMode::Selective ? "selective" : (cfg.outline == OutlineMode::Global ? "global" : "none"));
  ol.set("global_color", hex_string(cfg.outline_color));
  m.set("outline", ol);
  Json sh = Json::object();
  sh.set("enabled", cfg.shadow);
  Json core = Json::array(), edge = Json::array();
  for (int i = 0; i < 4; i++) { core.push(cfg.shadow_core[i]); edge.push(cfg.shadow_edge[i]); }
  sh.set("core", core); sh.set("edge", edge);
  m.set("shadow", sh);
  return m;
}

// ---------------------------------------------------------------- Godot .tres
std::string godot_tres(const Session& s, const std::string& name, const std::string& res_path) {
  const int sz = s.size();
  const std::string comb = combined_file_name(name);
  std::vector<std::string> sub, anims;
  int n = 0;
  char buf[256];
  for (size_t ai = 0; ai < s.clip_count(); ai++) {
    const Clip& c = s.clip(ai);
    for (size_t di = 0; di < s.dirs.size(); di++) {
      std::vector<int> ids;
      for (int f = 0; f < c.frames; f++) {
        n++;
        std::snprintf(buf, sizeof buf,
                      "[sub_resource type=\"AtlasTexture\" id=\"AtlasTexture_%d\"]\natlas = ExtResource(\"1\")\n"
                      "region = Rect2(%d, %d, %d, %d)\n",
                      n, f * sz, (int)(ai * s.dirs.size() + di) * sz, sz, sz);
        sub.push_back(buf);
        ids.push_back(n);
      }
      std::string frames;
      for (size_t i = 0; i < ids.size(); i++) {
        if (i) frames += ", ";
        std::snprintf(buf, sizeof buf, "{\n\"duration\": 1.0,\n\"texture\": SubResource(\"AtlasTexture_%d\")\n}", ids[i]);
        frames += buf;
      }
      char sp[64];
      std::snprintf(sp, sizeof sp, "%.1f", c.fps);
      anims.push_back("{\n\"frames\": [" + frames + "],\n\"loop\": " + (c.loop ? "true" : "false") + ",\n\"name\": &\"" + c.name +
                      "_" + s.dirs[di].name + "\",\n\"speed\": " + sp + "\n}");
    }
  }
  std::string out = "[gd_resource type=\"SpriteFrames\" load_steps=" + std::to_string(n + 2) + " format=3]\n\n";
  out += "[ext_resource type=\"Texture2D\" path=\"" + res_path + comb + "\" id=\"1\"]\n\n";
  for (size_t i = 0; i < sub.size(); i++) {
    if (i) out += "\n";
    out += sub[i];
  }
  out += "\n[resource]\nanimations = [";
  for (size_t i = 0; i < anims.size(); i++) {
    if (i) out += ", ";
    out += anims[i];
  }
  out += "]\n";
  return out;
}

// ---------------------------------------------------------------- previsualización
static const uint8_t kBG[4] = {96, 128, 84, 255};

// escala por vecino más cercano y compone sobre el fondo
static Image on_bg(const Image& im, int scale) {
  Image o;
  o.w = im.w * scale;
  o.h = im.h * scale;
  o.rgba.resize((size_t)o.w * (size_t)o.h * 4);
  for (int y = 0; y < o.h; y++)
    for (int x = 0; x < o.w; x++) {
      const uint8_t* p = &im.rgba[((size_t)(y / scale) * (size_t)im.w + (size_t)(x / scale)) * 4];
      uint8_t* q = &o.rgba[((size_t)y * (size_t)o.w + (size_t)x) * 4];
      const int a = p[3];
      for (int k = 0; k < 3; k++) q[k] = (uint8_t)((p[k] * a + kBG[k] * (255 - a) + 127) / 255);
      q[3] = 255;
    }
  return o;
}

Image contact_sheet(const Session& s, const FrameSet& fs, int scale) {
  const int pad = 6;
  std::vector<Image> blocks;
  for (size_t ci = 0; ci < s.clip_count(); ci++) blocks.push_back(on_bg(anim_sheet(s, fs, ci), scale));
  int W = 0, H = pad;
  for (const Image& b : blocks) { W = std::max(W, b.w); H += b.h + pad; }
  W += 2 * pad;
  Image img;
  img.w = W;
  img.h = H;
  img.rgba.resize((size_t)W * (size_t)H * 4);
  for (size_t i = 0; i < (size_t)W * (size_t)H; i++) { img.rgba[i * 4] = 70; img.rgba[i * 4 + 1] = 92; img.rgba[i * 4 + 2] = 62; img.rgba[i * 4 + 3] = 255; }
  int y = pad;
  for (const Image& b : blocks) {
    blit(img, b.rgba.data(), b.w, b.h, pad, y);
    y += b.h + pad;
  }
  return img;
}

Image variants_sheet(const std::vector<Image>& cells, int scale, int cols) {
  if (cells.empty()) throw Error(E_ARG, "no hay variantes");
  int cw = 0;
  for (const Image& c : cells) cw = std::max(cw, c.w);
  const int ch = cells[0].h;
  const int rows = ((int)cells.size() + cols - 1) / cols;
  const int pad = 4;
  Image img;
  img.w = cols * (cw * scale + pad) + pad;
  img.h = rows * (ch * scale + pad) + pad;
  img.rgba.resize((size_t)img.w * (size_t)img.h * 4);
  for (size_t i = 0; i < (size_t)img.w * (size_t)img.h; i++) { img.rgba[i * 4] = 70; img.rgba[i * 4 + 1] = 92; img.rgba[i * 4 + 2] = 62; img.rgba[i * 4 + 3] = 255; }
  for (size_t i = 0; i < cells.size(); i++) {
    int x = pad + ((int)i % cols) * (cw * scale + pad);
    int y = pad + ((int)i / cols) * (ch * scale + pad);
    Image b = on_bg(cells[i], scale);
    blit(img, b.rgba.data(), b.w, b.h, x, y);
  }
  return img;
}

}  // namespace pm
