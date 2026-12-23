// © 2026 Byleem Codex.
// pixmotor-abejas: hoja de animación (tira PNG + JSON) de un enjambre ambiental.
//   pixmotor-abejas --out DIR [--kind abejas|abejorros|avispas] [--pattern enjambre|flores] [--count N] [--radius M]
//                   [--frames N] [--fps N] [--seed S] [--px-per-m P] [--flower X,Y]... [--name NOMBRE]
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <string>
#include "export.hpp"
#include "fauna_abejas.hpp"

int main(int argc, char** argv) {
  pm::SwarmSpec s;
  std::string out, name;
  try {
    for (int i = 1; i < argc; i += 2) {
      const std::string k = argv[i];
      if (i + 1 >= argc) throw pm::Error(pm::E_PARSE, "falta el valor de " + k);
      const std::string v = argv[i + 1];
      if (k == "--out") out = v;
      else if (k == "--name") name = v;
      else if (k == "--kind") s.kind = v;
      else if (k == "--pattern") s.pattern = v;
      else if (k == "--count") s.count = std::atoi(v.c_str());
      else if (k == "--radius") s.radius_m = std::atof(v.c_str());
      else if (k == "--frames") s.frames = std::atoi(v.c_str());
      else if (k == "--fps") s.fps = std::atoi(v.c_str());
      else if (k == "--seed") s.seed = std::strtoull(v.c_str(), nullptr, 10);
      else if (k == "--px-per-m") s.px_per_m = std::atof(v.c_str());
      else if (k == "--flower") {
        const size_t c = v.find(',');
        if (c == std::string::npos) throw pm::Error(pm::E_PARSE, "--flower espera X,Y en metros");
        s.flowers_m.push_back({std::atof(v.substr(0, c).c_str()), std::atof(v.substr(c + 1).c_str())});
      } else throw pm::Error(pm::E_PARSE, "opción desconocida: " + k);
    }
    if (out.empty()) throw pm::Error(pm::E_PARSE, "falta --out DIR (el directorio debe existir)");
    if (name.empty()) name = s.kind + "_" + s.pattern;
    const pm::SwarmSheet sh = pm::swarm_render(s);
    const std::vector<uint8_t> png = pm::encode_png(sh.rgba.data(), sh.frame_w * sh.frames, sh.frame_h);
    const std::string base = out + "/" + name, meta = pm::swarm_meta(s, sh).dump(1);
    std::ofstream p(base + ".png", std::ios::binary), j(base + ".json", std::ios::binary);
    p.write((const char*)png.data(), (std::streamsize)png.size());
    j.write(meta.data(), (std::streamsize)meta.size());
    if (!p || !j) throw pm::Error(pm::E_PARSE, "no se pudo escribir en " + out);
    std::printf("%s.png: %d fotogramas de %dx%d, ancla (%d,%d)\n", base.c_str(), sh.frames, sh.frame_w, sh.frame_h, sh.anchor_x, sh.anchor_y);
  } catch (const std::exception& e) {
    std::fprintf(stderr, "error: %s\n", e.what());
    return 1;
  }
  return 0;
}
