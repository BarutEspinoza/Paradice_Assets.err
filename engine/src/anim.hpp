// © 2026 Byleem Codex.
// Animación procedural: clips paramétricos de la fase t en [0,1), marcha por IK de 2 huesos,
// transiciones sincronizadas en fase. Réplica de generator/anim/*.py.
#pragma once
#include <array>
#include <functional>
#include <map>
#include <memory>
#include <string>
#include <vector>
#include "asset.hpp"

namespace pm {

struct ClipEvent {
  int frame;
  std::string name;
  std::string foot;
};

// Efecto "shatter" (rotura en trozos sobre la silueta renderizada). Ver effects.cpp.
struct ShatterCfg {
  int chunks = 9, debris = 16;
  double speed = 1.0, gravity = 1.0, spin = 1.0, bounce = 0.35, shrink = 0.5;
  uint64_t seed = 0;
};

struct Clip {
  std::string name;
  int frames = 1;
  double fps = 1.0;
  bool fps_int = true;      // solo afecta al formato del JSON (Python distingue 4 de 4.0)
  bool loop = true;
  std::string kind = "idle";   // idle | gait | static | transition
  std::vector<ClipEvent> events;
  std::vector<int> smear;                              // fotogramas con estela de golpe (arma)
  std::vector<std::array<double, 2>> root_motion;      // {arriba_m, adelante_m} que el juego aplica por fotograma
  bool hide_main = false, hide_off = false;            // el juego guarda lo que lleva en la mano (capas vacías)
  int food = 0;                                        // 1 = comida, 2 = bebida, pintada en la mano
  double water_y = -1.0;                               // altura de la superficie del agua (unidades); < 0 = sin agua
  std::string loco;                                    // ataque en marcha: ciclo de piernas que sigue
  double loco_phase0 = 0.0, loco_step = 0.0;           // fase del ciclo = loco_phase0 + fotograma * loco_step
  // metadatos
  bool has_speed = false;
  double speed = 0, stride = 0, beta = 0.5;
  std::string from, to;
  int from_frame = 0, to_frame = 0;
  // curva: pose en función de la fase (clips normales) o poses fijas (transiciones)
  std::function<Pose(double)> fn;
  std::vector<Pose> fixed;
  std::string stage_key;                    // clip "stages"/"crack": cada frame usa asset.stage_assets[stage_key][frame]
  std::shared_ptr<ShatterCfg> shatter;      // clip "shatter": el frame se calcula sobre la silueta (fase = frame/(frames-1))

  Pose pose_at_frame(int frame) const;        // frame en [0, frames)
  Pose pose_at_phase(double phase) const;     // fase arbitraria; transiciones: frame = floor(fase*frames)
};

// Parámetros de una marcha (datos): se pueden sobreescribir desde asset.animator.gaits.<walk|run>
struct GaitSpec {
  double beta, stride_k, lift_k, lift_min, yref_k, amp_k, amp_min, amp_max_k, margin;
  int bounce;
  double heel = 0.0, toe = 25.0, ht = 0.0;   // talón-punta (ángulos en grados; ht=1 activa el apoyo talón-punta)
};

struct Gait {
  double beta, stride, lift, y_ref, y_amp;
  int bounce;
  double heel = 0.0, toe = 25.0, ht = 0.0, ball = 0.0, heel_d = 0.0, piv_y = 0.0;
  double hip_y(double phi) const;
  void pivot_shift(double ang, double& dz, double& dy) const;
  void foot(double phi, double ah, double& z, double& y, double& ang) const;
};

class Animator {
 public:
  Animator(const Asset& asset, double upp, const Json* cfg = nullptr)
      : asset_(asset), skel_(*asset.skeleton), upp_(upp), cfg_(cfg ? *cfg : asset.animator) {}
  virtual ~Animator() {}
  // frames: nombre del clip -> número de frames (los ausentes usan el valor por defecto del animador)
  virtual std::vector<Clip> clips(const std::map<std::string, int>& frames) = 0;

 protected:
  const Asset& asset_;
  const Skeleton& skel_;
  double upp_;
  const Json& cfg_;
};

// upp = unidades por píxel (1/ppu)
std::unique_ptr<Animator> make_animator(const Asset& asset, double upp);
// Animadores de personaje (biped/quadruped) con configuración explícita (los usa el animador de recetas).
std::unique_ptr<Animator> make_character_animator(const std::string& type, const Asset& asset, double upp, const Json& cfg);
// Animador de recetas ("type": "recipe"): ver animators.cpp
std::unique_ptr<Animator> make_recipe_animator(const Asset& asset, double upp);

// Clips de transición a_to_b (K frames) entre los pares estándar.
std::vector<Clip> build_transitions(const std::vector<Clip>& clips, int K);

}  // namespace pm
