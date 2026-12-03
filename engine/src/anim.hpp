// © 2026 Byleem Codex.
// Animación procedural: clips paramétricos de la fase t en [0,1), marcha por IK de 2 huesos,
// transiciones sincronizadas en fase. Réplica de generator/anim/*.py.
#pragma once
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

struct Clip {
  std::string name;
  int frames = 1;
  double fps = 1.0;
  bool fps_int = true;      // solo afecta al formato del JSON (Python distingue 4 de 4.0)
  bool loop = true;
  std::string kind = "idle";   // idle | gait | static | transition
  std::vector<ClipEvent> events;
  // metadatos
  bool has_speed = false;
  double speed = 0, stride = 0, beta = 0.5;
  std::string from, to;
  int from_frame = 0, to_frame = 0;
  // curva: pose en función de la fase (clips normales) o poses fijas (transiciones)
  std::function<Pose(double)> fn;
  std::vector<Pose> fixed;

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
  Animator(const Asset& asset, double upp) : asset_(asset), skel_(*asset.skeleton), upp_(upp), cfg_(asset.animator) {}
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

// Clips de transición a_to_b (K frames) entre los pares estándar.
std::vector<Clip> build_transitions(const std::vector<Clip>& clips, int K);

}  // namespace pm
