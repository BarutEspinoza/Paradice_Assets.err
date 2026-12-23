// © 2026 Byleem Codex.
// Sesión de render: asset + vista + direcciones + clips (equivalente a generator/pipeline.py).
#pragma once
#include <map>
#include <memory>
#include <string>
#include <vector>
#include "anim.hpp"
#include "asset.hpp"
#include "renderer.hpp"

namespace pm {

struct Preset {
  std::string name;
  int size = 32;
  std::string view = "rpg34";
  int dirs = 4;
  std::vector<std::pair<std::string, int>> frames;
  std::vector<std::pair<std::string, int>> fps;
  std::vector<std::string> anim_order;   // vacío = orden natural
  OutlineMode outline = OutlineMode::Selective;
  bool shadow = true;
  double fill = 0.78;
  int shadow_core[4] = {60, 56, 66, 90};
  int shadow_edge[4] = {60, 56, 66, 48};
  int transition_frames = 3;
  double yaw_offset = 0.0;     // yaw por defecto del preset (iconos: ligero 3/4)
  bool fit_bounds = false;     // encaje por caja proyectada (iconos)
};
const Preset& get_preset(const std::string& name);   // lanza E_ARG si no existe
std::vector<std::string> preset_names();

struct Direction {
  std::string name;
  double azimuth;
  bool az_int;      // solo formato JSON (Python: 0 vs 0.0)
};
std::vector<Direction> make_directions(int n);
double view_pitch(const std::string& view);   // nombre o número en grados

// Opciones de construcción (todas opcionales; 0/vacío = valor del preset).
struct SessionOptions {
  std::string preset = "default";
  std::string view;                  // "" = preset
  int ndirs = 0;
  int size = 0;
  bool real_scale = false;           // escala real: px por metro fijo (size/2), frame no cuadrado ajustado al objeto
  double px_per_m = 0.0;             // 0 = size/2
  std::vector<std::string> anims;    // vacío o ["all"] = todas
  std::map<std::string, int> frames;
  bool mirror = false;
  int ss = 4;
  bool has_outline = false;
  OutlineMode outline = OutlineMode::Selective;
  bool has_shadow = false;
  bool shadow = true;
  int transition_frames = 0;
  double yaw_offset = 0.0;
  bool has_yaw = false;              // false: yaw del preset
  bool has_roll = false;
  double roll = 0.0;
  bool has_ppu = false;
  double ppu = 0;
  double fill = 0;                   // 0 = preset
  bool has_anchor = false;
  double anchor[2] = {0, 0};
  int frame_w = 0, frame_h = 0, frame_ay = 0;   // escala real: marco fijo en vez de ajustado
  bool has_light = false;
  double light[3] = {-0.5, 0.7, 0.55};
  bool pixel = false;                // "style": "pixel"
  int jobs = 1;                      // hilos para render_all (solo si PIXMOTOR_THREADS)
};

// Todos los frames renderizados: [clip (en orden de 'order')][dirección][frame] -> RGBA width*height*4
struct FrameSet {
  std::vector<std::vector<std::vector<std::vector<uint8_t>>>> data;
};

class Session {
 public:
  Session(std::shared_ptr<Asset> asset, bool has_seed, uint64_t seed, const SessionOptions& opt);

  std::shared_ptr<Asset> asset;
  std::unique_ptr<Renderer> renderer;
  std::unique_ptr<Animator> animator;
  std::map<std::string, std::vector<std::unique_ptr<Renderer>>> stage_renderers;
  Preset preset;
  std::string view;
  std::vector<Direction> dirs;
  std::vector<Clip> clips;        // en el orden de selección (como res.clips de la referencia)
  std::vector<int> order;         // índices en 'clips' en el orden de exportación (res.order)
  bool mirrored = false;
  bool has_seed = false;
  uint64_t seed = 0;
  std::string name;

  size_t clip_count() const { return order.size(); }
  const Clip& clip(size_t i) const { return clips[(size_t)order[i]]; }
  int find_clip(const std::string& name) const;   // índice en 'order' o -1
  int size() const { return renderer->config().size; }   // lado del frame cuadrado / modo de resolución (16/32/64)
  int width() const { return renderer->frame_w(); }
  int height() const { return renderer->frame_h(); }
  bool real_scale() const { return renderer->config().real_scale; }
  // Escala real: caja del objeto (metros) y ancla del suelo (px) tras ajustar el frame.
  double size_m[3] = {0, 0, 0};       // ancho (x), fondo (z), alto (y) en reposo, en metros
  double frame_extent_m[3] = {0, 0, 0};
  void fit_real_frame();

  void render_frame(size_t clip_i, int frame, size_t dir_i, Scratch& sc, uint8_t* rgba) const;
  void render_phase(size_t clip_i, double phase, double azimuth_deg, double elevation_deg, Scratch& sc, uint8_t* rgba) const;
  FrameSet render_all(int jobs) const;
  // Render de un frame de un clip (maneja stages y shatter). frame < 0: usa 'phase'.
  void draw(const Clip& c, int frame, double phase, double az, double elev, Scratch& sc, uint8_t* rgba) const;
};

// Lista de animaciones de un asset (JSON: name, animator/kind, frames, fps, loop), sin crear renderer.
Json asset_animations(const Asset& asset);

// Arquetipo (+ semilla opcional + parámetros extra) -> asset
std::shared_ptr<Asset> asset_from_archetype(const std::string& name, bool has_seed, uint64_t seed, const Json& extra_params);

}  // namespace pm
