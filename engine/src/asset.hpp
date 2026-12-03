// © 2026 Byleem Codex.
// Modelo: esqueleto (huesos), pose, cinemática directa, partes (primitivas) y materiales.
#pragma once
#include <map>
#include <memory>
#include <string>
#include <vector>
#include "json.hpp"
#include "mathx.hpp"
#include "palette.hpp"

namespace pm {

// Pose = rotaciones (grados, euler xyz) y desplazamientos por hueso relativos al reposo.
struct Pose {
  std::vector<V3> rot, off;
  std::vector<unsigned char> has_rot, has_off;
  Pose() = default;
  explicit Pose(size_t nbones) : rot(nbones, V3{{0, 0, 0}}), off(nbones, V3{{0, 0, 0}}), has_rot(nbones, 0), has_off(nbones, 0) {}
  Pose& r(int bone, double x = 0.0, double y = 0.0, double z = 0.0) {
    V3& v = rot[(size_t)bone];
    has_rot[(size_t)bone] = 1;
    v[0] += x; v[1] += y; v[2] += z;
    return *this;
  }
  Pose& o(int bone, double x = 0.0, double y = 0.0, double z = 0.0) {
    V3& v = off[(size_t)bone];
    has_off[(size_t)bone] = 1;
    v[0] += x; v[1] += y; v[2] += z;
    return *this;
  }
};
// Mezcla lineal de dos poses (w=0 -> a, w=1 -> b), con la unión de huesos presentes.
Pose blend(const Pose& a, const Pose& b, double w);

struct BoneXf {
  M3 R;
  V3 t;
};

class Skeleton {
 public:
  explicit Skeleton(const Json& bones);
  size_t size() const { return names.size(); }
  int index(const std::string& n) const;   // -1 si no existe
  int require(const std::string& n) const;  // lanza E_ASSET si no existe
  // Cinemática directa: transformación de cada hueso en coordenadas de personaje.
  void fk(const Pose* pose, std::vector<BoneXf>& out) const;
  std::vector<BoneXf> fk(const Pose* pose) const { std::vector<BoneXf> o; fk(pose, o); return o; }

  std::vector<std::string> names;
  std::vector<int> parent;
  std::vector<V3> pos;
  std::vector<M3> rest_R;
  struct Sway { int bone; double amp, lag; };
  std::vector<Sway> sway;
 private:
  std::map<std::string, int> idx_;
};

enum class Shape { Ellipsoid, Box, Capsule, Frustum };

struct Part {
  std::string name;
  int bone = 0;
  int mat = 0;
  Shape kind = Shape::Ellipsoid;
  V3 size{{0, 0, 0}};         // elipsoide / caja (semi-ejes)
  double round = 0.0;         // caja redondeada
  double radius = 0.0, half = 0.0;     // cápsula
  double r0 = 0.0, r1 = 0.0, sx = 1.0, sz = 1.0;   // tronco (half compartido)
  double bound = 0.0;
  M3 R;
  V3 t;
};

struct Material {
  std::string name;
  std::vector<Rgb> ramp;
  bool keep = false;
  bool has_outline = false;
  Rgb outline{{0, 0, 0}};
};

struct ShadowSpec {
  double rx = 0.2, rz = 0.2;
  double off[2] = {0, 0};
};

class Asset {
 public:
  explicit Asset(const Json& data);
  Json data;
  std::string name;
  std::unique_ptr<Skeleton> skeleton;
  std::vector<Material> materials;
  std::vector<Part> parts;
  double fit = 1.0;
  double icon_roll = 0.0;   // giro de cámara (grados) que aplica el modo icono
  ShadowSpec shadow;
  Json animator;     // {"type": ...}
  std::vector<Rgb> palette() const;   // conjunto de colores (rampas + contornos), sin duplicados, ordenado
};

// src: asset JSON o {"archetype": nombre, "params": {...}}
std::shared_ptr<Asset> build_asset(const Json& src);

}  // namespace pm
