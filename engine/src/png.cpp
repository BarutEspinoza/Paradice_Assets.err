// © 2026 Byleem Codex.
// Codificación/decodificación PNG con stb (cabeceras de dominio público/MIT en third_party/stb).
#include <cstdlib>
#include <map>
#include "export.hpp"
#include "palette.hpp"

#define STB_IMAGE_WRITE_IMPLEMENTATION
#define STBI_WRITE_NO_STDIO
#include "stb_image_write.h"
#define STB_IMAGE_IMPLEMENTATION
#define STBI_NO_STDIO
#define STBI_ONLY_PNG
#include "stb_image.h"

namespace pm {

namespace {
bool g_vivid = false;

std::vector<uint8_t> graded(const uint8_t* rgba, int w, int h) {
  std::vector<uint8_t> out(rgba, rgba + (size_t)w * (size_t)h * 4);
  vivid_rgba(out.data(), (size_t)w * (size_t)h);
  return out;
}

std::vector<uint8_t> write_rgba(const uint8_t* rgba, int w, int h) {
  int len = 0;
  unsigned char* p = stbi_write_png_to_mem(rgba, w * 4, w, h, 4, &len);
  if (!p) throw Error(E_INTERNAL, "fallo al codificar PNG");
  std::vector<uint8_t> out(p, p + len);
  STBIW_FREE(p);
  return out;
}
}  // namespace

void set_png_vivid(bool on) { g_vivid = on; }

std::vector<uint8_t> encode_png(const uint8_t* rgba, int w, int h) {
  return g_vivid ? write_rgba(graded(rgba, w, h).data(), w, h) : write_rgba(rgba, w, h);
}

std::vector<uint8_t> encode_png_indexed(const uint8_t* source, int w, int h) {
  const std::vector<uint8_t> copy = g_vivid ? graded(source, w, h) : std::vector<uint8_t>();
  const uint8_t* rgba = g_vivid ? copy.data() : source;
  std::map<uint32_t, int> pal;
  std::vector<uint32_t> colors;
  std::vector<uint8_t> raw((size_t)(w + 1) * (size_t)h, 0);   // cada fila empieza con el filtro 0
  uint32_t last = 0;
  int last_i = -1;
  for (int y = 0; y < h; y++)
    for (int x = 0; x < w; x++) {
      const uint8_t* p = rgba + ((size_t)y * w + x) * 4;
      const uint32_t c = p[3] == 0 ? 0u : ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
      if (last_i < 0 || c != last) {
        auto it = pal.find(c);
        if (it == pal.end()) {
          if (colors.size() == 256) return write_rgba(rgba, w, h);
          it = pal.emplace(c, (int)colors.size()).first;
          colors.push_back(c);
        }
        last = c;
        last_i = it->second;
      }
      raw[(size_t)y * (w + 1) + 1 + x] = (uint8_t)last_i;
    }
  int zlen = 0;
  unsigned char* z = stbi_zlib_compress(raw.data(), (int)raw.size(), &zlen, 64);
  if (!z) throw Error(E_INTERNAL, "fallo al comprimir PNG");
  std::vector<uint8_t> out = {137, 80, 78, 71, 13, 10, 26, 10};
  auto be = [](std::vector<uint8_t>& v, uint32_t n) { for (int s = 24; s >= 0; s -= 8) v.push_back((uint8_t)(n >> s)); };
  auto chunk = [&](const char* type, const std::vector<uint8_t>& data) {
    be(out, (uint32_t)data.size());
    std::vector<uint8_t> body(type, type + 4);
    body.insert(body.end(), data.begin(), data.end());
    uint32_t crc = 0xffffffffu;
    for (uint8_t b : body) {
      crc ^= b;
      for (int k = 0; k < 8; k++) crc = (crc >> 1) ^ (0xedb88320u & (0u - (crc & 1u)));
    }
    out.insert(out.end(), body.begin(), body.end());
    be(out, crc ^ 0xffffffffu);
  };
  std::vector<uint8_t> ihdr, plte, trns;
  be(ihdr, (uint32_t)w); be(ihdr, (uint32_t)h);
  for (int v : {8, 3, 0, 0, 0}) ihdr.push_back((uint8_t)v);
  for (uint32_t c : colors) {
    plte.push_back((uint8_t)(c >> 24)); plte.push_back((uint8_t)(c >> 16)); plte.push_back((uint8_t)(c >> 8));
    trns.push_back((uint8_t)c);
  }
  chunk("IHDR", ihdr);
  chunk("PLTE", plte);
  chunk("tRNS", trns);
  chunk("IDAT", std::vector<uint8_t>(z, z + zlen));
  chunk("IEND", {});
  STBIW_FREE(z);
  return out;
}

Image decode_png(const uint8_t* data, size_t len) {
  int w, h, n;
  unsigned char* p = stbi_load_from_memory(data, (int)len, &w, &h, &n, 4);
  if (!p) throw Error(E_PARSE, "PNG inválido");
  Image im;
  im.w = w;
  im.h = h;
  im.rgba.assign(p, p + (size_t)w * (size_t)h * 4);
  stbi_image_free(p);
  return im;
}

}  // namespace pm
