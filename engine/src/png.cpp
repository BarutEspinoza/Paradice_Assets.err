// © 2026 Byleem Codex.
// Codificación/decodificación PNG con stb (cabeceras de dominio público/MIT en third_party/stb).
#include <cstdlib>
#include "export.hpp"

#define STB_IMAGE_WRITE_IMPLEMENTATION
#define STBI_WRITE_NO_STDIO
#include "stb_image_write.h"
#define STB_IMAGE_IMPLEMENTATION
#define STBI_NO_STDIO
#define STBI_ONLY_PNG
#include "stb_image.h"

namespace pm {

std::vector<uint8_t> encode_png(const uint8_t* rgba, int w, int h) {
  int len = 0;
  unsigned char* p = stbi_write_png_to_mem(rgba, w * 4, w, h, 4, &len);
  if (!p) throw Error(E_INTERNAL, "fallo al codificar PNG");
  std::vector<uint8_t> out(p, p + len);
  STBIW_FREE(p);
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
