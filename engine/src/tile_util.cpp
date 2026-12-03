// © 2026 Byleem Codex.
// Utilidades de imagen para tiles: composición con alfa, escalado, hojas de contacto y GIF animado.
#include <algorithm>
#include <cstring>
#include <map>
#include <unordered_map>
#include "tiles_int.hpp"

namespace pm {

void blit_over(Image& dst, const Image& src, int x0, int y0) {
  for (int y = 0; y < src.h; y++) {
    const int dy = y0 + y;
    if (dy < 0 || dy >= dst.h) continue;
    for (int x = 0; x < src.w; x++) {
      const int dx = x0 + x;
      if (dx < 0 || dx >= dst.w) continue;
      const uint8_t* s = &src.rgba[((size_t)y * (size_t)src.w + (size_t)x) * 4];
      uint8_t* d = &dst.rgba[((size_t)dy * (size_t)dst.w + (size_t)dx) * 4];
      const int a = s[3];
      if (a == 0) continue;
      if (a == 255 || d[3] == 0) { std::memcpy(d, s, 4); continue; }
      // fuente sobre destino parcialmente transparente: alfa de Porter-Duff con redondeo
      const int da = d[3];
      const int oa = a + da * (255 - a) / 255;
      for (int k = 0; k < 3; k++) d[k] = (uint8_t)((s[k] * a * 255 + d[k] * da * (255 - a)) / (oa * 255 + 1));
      d[3] = (uint8_t)oa;
    }
  }
}
Image composite_over(const Image& dst, const Image& src, int x, int y) {
  Image o = dst;
  blit_over(o, src, x, y);
  return o;
}
Image upscale(const Image& im, int s) {
  Image o;
  o.w = im.w * s; o.h = im.h * s;
  o.rgba.resize((size_t)o.w * (size_t)o.h * 4);
  for (int y = 0; y < o.h; y++)
    for (int x = 0; x < o.w; x++) std::memcpy(&o.rgba[((size_t)y * (size_t)o.w + (size_t)x) * 4], &im.rgba[((size_t)(y / s) * (size_t)im.w + (size_t)(x / s)) * 4], 4);
  return o;
}
Image checker_bg(int w, int h, int cell) {
  Image o;
  o.w = w; o.h = h;
  o.rgba.resize((size_t)w * (size_t)h * 4);
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      const bool a = (((x / cell) + (y / cell)) & 1) != 0;
      uint8_t* p = &o.rgba[((size_t)y * (size_t)w + (size_t)x) * 4];
      p[0] = p[1] = p[2] = a ? 196 : 164;
      p[3] = 255;
    }
  return o;
}
Image tile_sheet(const std::vector<Image>& tiles, int cols, int scale, int pad) {
  int cw = 1, ch = 1;
  for (const Image& t : tiles) { cw = std::max(cw, t.w); ch = std::max(ch, t.h); }
  const int n = (int)tiles.size();
  cols = std::max(1, std::min(cols, std::max(1, n)));
  const int rows = (n + cols - 1) / cols;
  const int W = cols * (cw * scale + pad) + pad, H = rows * (ch * scale + pad) + pad;
  Image sheet = checker_bg(W, H, std::max(4, scale * 2));
  for (int i = 0; i < n; i++) {
    const int cx = i % cols, cy = i / cols;
    blit_over(sheet, upscale(tiles[(size_t)i], scale), pad + cx * (cw * scale + pad), pad + cy * (ch * scale + pad));
  }
  return sheet;
}

// ---------------------------------------------------------------- GIF
namespace {
struct BitW {
  std::vector<uint8_t> out;
  uint32_t acc = 0;
  int n = 0;
  void put(int code, int bits) {
    acc |= (uint32_t)code << n;
    n += bits;
    while (n >= 8) { out.push_back((uint8_t)(acc & 255)); acc >>= 8; n -= 8; }
  }
  void flush() { if (n > 0) { out.push_back((uint8_t)(acc & 255)); acc = 0; n = 0; } }
};
std::vector<uint8_t> lzw(const std::vector<uint8_t>& idx) {
  BitW bw;
  std::unordered_map<uint32_t, int> dict;
  int next = 258, bits = 9;
  bw.put(256, bits);
  int cur = idx.empty() ? 0 : idx[0];
  for (size_t i = 1; i < idx.size(); i++) {
    const uint32_t key = ((uint32_t)cur << 8) | idx[i];
    auto it = dict.find(key);
    if (it != dict.end()) { cur = it->second; continue; }
    bw.put(cur, bits);
    if (next < 4096) {
      dict[key] = next++;
      if (next > (1 << bits) && bits < 12) bits++;
    } else {
      bw.put(256, bits);
      dict.clear();
      next = 258; bits = 9;
    }
    cur = idx[i];
  }
  bw.put(cur, bits);
  bw.put(257, bits);
  bw.flush();
  return bw.out;
}
}  // namespace

std::vector<uint8_t> encode_gif(const std::vector<Image>& frames, int delay_cs) {
  std::vector<uint8_t> o;
  if (frames.empty()) return o;
  std::map<uint32_t, int> pal;
  std::vector<uint32_t> list;
  for (const Image& im : frames)
    for (size_t i = 0; i < (size_t)im.w * (size_t)im.h; i++) {
      const uint8_t* p = &im.rgba[i * 4];
      const uint32_t c = ((uint32_t)p[0] << 16) | ((uint32_t)p[1] << 8) | p[2];
      if (!pal.count(c) && list.size() < 256) { pal[c] = (int)list.size(); list.push_back(c); }
    }
  auto lookup = [&](uint32_t c) {
    auto it = pal.find(c);
    if (it != pal.end()) return it->second;
    int best = 0, bd = 1 << 30;
    for (size_t k = 0; k < list.size(); k++) {
      const int dr = (int)((c >> 16) & 255) - (int)((list[k] >> 16) & 255), dg = (int)((c >> 8) & 255) - (int)((list[k] >> 8) & 255), db = (int)(c & 255) - (int)(list[k] & 255);
      const int d = dr * dr + dg * dg + db * db;
      if (d < bd) { bd = d; best = (int)k; }
    }
    return best;
  };
  auto w16 = [&](int v) { o.push_back((uint8_t)(v & 255)); o.push_back((uint8_t)((v >> 8) & 255)); };
  const char* hdr = "GIF89a";
  o.insert(o.end(), hdr, hdr + 6);
  w16(frames[0].w); w16(frames[0].h);
  o.push_back(0xF7); o.push_back(0); o.push_back(0);   // paleta global de 256 entradas
  for (int k = 0; k < 256; k++) {
    const uint32_t c = k < (int)list.size() ? list[(size_t)k] : 0;
    o.push_back((uint8_t)((c >> 16) & 255)); o.push_back((uint8_t)((c >> 8) & 255)); o.push_back((uint8_t)(c & 255));
  }
  o.push_back(0x21); o.push_back(0xFF); o.push_back(11);
  const char* app = "NETSCAPE2.0";
  o.insert(o.end(), app, app + 11);
  o.push_back(3); o.push_back(1); w16(0); o.push_back(0);
  for (const Image& im : frames) {
    o.push_back(0x21); o.push_back(0xF9); o.push_back(4); o.push_back(0x04); w16(delay_cs); o.push_back(0); o.push_back(0);
    o.push_back(0x2C); w16(0); w16(0); w16(im.w); w16(im.h); o.push_back(0);
    std::vector<uint8_t> idx((size_t)im.w * (size_t)im.h);
    for (size_t i = 0; i < idx.size(); i++) {
      const uint8_t* p = &im.rgba[i * 4];
      idx[i] = (uint8_t)lookup(((uint32_t)p[0] << 16) | ((uint32_t)p[1] << 8) | p[2]);
    }
    o.push_back(8);
    const std::vector<uint8_t> data = lzw(idx);
    for (size_t pos = 0; pos < data.size(); pos += 255) {
      const size_t n = std::min<size_t>(255, data.size() - pos);
      o.push_back((uint8_t)n);
      o.insert(o.end(), data.begin() + (long)pos, data.begin() + (long)(pos + n));
    }
    o.push_back(0);
  }
  o.push_back(0x3B);
  return o;
}

}  // namespace pm
