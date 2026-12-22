// © 2026 Byleem Codex.
#include "options.hpp"
#include <cmath>
#include <set>

namespace pm {

static std::string view_string(const Json& v) {
  if (v.is_string()) return v.str();
  if (v.is_num()) {
    // igual que str() de Python: 40 -> "40", 40.5 -> "40.5"
    return v.is_int() ? std::to_string(v.as_int()) : py_float_repr(v.num());
  }
  throw Error(E_ARG, "'view' debe ser cadena o número");
}

static int to_int(const Json& v, const char* key) {
  if (!v.is_num()) throw Error(E_ARG, std::string("'") + key + "' debe ser un número");
  double d = v.num();
  if (d != std::floor(d) || std::fabs(d) > 1e9) throw Error(E_ARG, std::string("'") + key + "' debe ser un entero");
  return (int)d;
}

SessionOptions parse_options(const Json& j) {
  SessionOptions o;
  if (j.is_null()) return o;
  if (!j.is_object()) throw Error(E_ARG, "las opciones deben ser un objeto JSON");
  static const std::set<std::string> known = {"preset", "view", "dirs", "size", "fill", "ppu", "anchor", "ss", "outline",
                                              "shadow", "yaw_offset", "roll", "light", "anims", "frames", "transition_frames",
                                              "mirror", "jobs", "scale", "px_per_m", "style"};
  for (const auto& m : j.members()) {
    const std::string& k = m.first;
    const Json& v = m.second;
    if (!known.count(k)) throw Error(E_ARG, "opción desconocida: " + k);
    if (v.is_null()) continue;
    if (k == "preset") o.preset = v.str();
    else if (k == "view") o.view = view_string(v);
    else if (k == "dirs") o.ndirs = to_int(v, "dirs");
    else if (k == "size") o.size = to_int(v, "size");
    else if (k == "fill") o.fill = v.num();
    else if (k == "scale") {
      const std::string sc = v.str();
      if (sc == "real") o.real_scale = true;
      else if (sc == "fit" || sc == "frame") o.real_scale = false;
      else throw Error(E_ARG, "'scale' debe ser \"real\" o \"fit\"");
    }
    else if (k == "style") {
      const std::string s = v.str();
      if (s == "pixel") o.pixel = true;
      else if (s == "toon") o.pixel = false;
      else throw Error(E_ARG, "'style' debe ser \"toon\" o \"pixel\"");
    }
    else if (k == "px_per_m") { o.px_per_m = v.num(); if (!(o.px_per_m > 0)) throw Error(E_ARG, "'px_per_m' debe ser > 0"); }
    else if (k == "ppu") { o.has_ppu = true; o.ppu = v.num(); }
    else if (k == "anchor") {
      if (!v.is_array() || v.size() != 2) throw Error(E_ARG, "'anchor' debe ser [x,y]");
      o.has_anchor = true; o.anchor[0] = v.at(0).num(); o.anchor[1] = v.at(1).num();
    }
    else if (k == "ss") o.ss = to_int(v, "ss");
    else if (k == "outline") {
      const std::string s = v.str();
      o.has_outline = true;
      if (s == "selective") o.outline = OutlineMode::Selective;
      else if (s == "global") o.outline = OutlineMode::Global;
      else if (s == "none") o.outline = OutlineMode::None;
      else throw Error(E_ARG, "'outline' debe ser selective|global|none");
    }
    else if (k == "shadow") { o.has_shadow = true; o.shadow = v.as_bool(); }
    else if (k == "yaw_offset") { o.has_yaw = true; o.yaw_offset = v.num(); }
    else if (k == "roll") { o.has_roll = true; o.roll = v.num(); }
    else if (k == "light") {
      if (!v.is_array() || v.size() != 3) throw Error(E_ARG, "'light' debe ser [x,y,z]");
      o.has_light = true;
      for (int i = 0; i < 3; i++) o.light[i] = v.at((size_t)i).num();
    }
    else if (k == "anims") {
      o.anims.clear();
      if (v.is_string()) {
        // admite "walk,idle" o "all"
        std::string s = v.str(), cur;
        for (char c : s + ",") {
          if (c == ',') { if (!cur.empty()) o.anims.push_back(cur); cur.clear(); }
          else cur += c;
        }
      } else if (v.is_array()) {
        for (const Json& a : v.items()) o.anims.push_back(a.str());
      } else throw Error(E_ARG, "'anims' debe ser lista o cadena");
    }
    else if (k == "frames") {
      if (!v.is_object()) throw Error(E_ARG, "'frames' debe ser un objeto {anim: n}");
      for (const auto& f : v.members()) o.frames[f.first] = to_int(f.second, "frames");
    }
    else if (k == "transition_frames") o.transition_frames = to_int(v, "transition_frames");
    else if (k == "mirror") o.mirror = v.as_bool();
    else if (k == "jobs") o.jobs = to_int(v, "jobs");
  }
  return o;
}

}  // namespace pm
