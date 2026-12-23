// © 2026 Byleem Codex.
// Modelo: esqueleto (huesos), pose, cinemática directa, partes (primitivas) y materiales.
#pragma once
#include <array>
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
  // Escala por hueso (ejes locales del hueso, acumulativa hacia los hijos) y desplazamiento de rampa por material
  // (+1 = una banda más clara, -1 = más oscura; mantiene la paleta cerrada). Solo se usan en animadores de recetas.
  std::vector<V3> sc;
  std::vector<unsigned char> has_sc;
  std::vector<signed char> mshift;
  bool scaled = false;
  Pose() = default;
  explicit Pose(size_t nbones)
      : rot(nbones, V3{{0, 0, 0}}), off(nbones, V3{{0, 0, 0}}), has_rot(nbones, 0), has_off(nbones, 0),
        sc(nbones, V3{{1, 1, 1}}), has_sc(nbones, 0) {}
  Pose& s(int bone, double x, double y, double z) {
    V3& v = sc[(size_t)bone];
    has_sc[(size_t)bone] = 1;
    scaled = true;
    v[0] *= x; v[1] *= y; v[2] *= z;
    return *this;
  }
  Pose& shift(int mat, int amount) {
    if (mshift.size() <= (size_t)mat) mshift.resize((size_t)mat + 1, 0);
    mshift[(size_t)mat] = (signed char)(mshift[(size_t)mat] + amount);
    return *this;
  }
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

enum class Shape { Ellipsoid, Box, Capsule, Frustum, Taper };   // Taper: cono redondeado (dos radios, extremos esféricos)

struct Part {
  std::string name;
  int bone = 0;
  int mat = 0;
  Shape kind = Shape::Ellipsoid;
  V3 size{{0, 0, 0}};         // elipsoide / caja (semi-ejes)
  double round = 0.0;         // caja redondeada
  double radius = 0.0, half = 0.0;     // cápsula
  double r0 = 0.0, r1 = 0.0, sx = 1.0, sz = 1.0;   // tronco / taper (half compartido; taper: r0 en 'from', r1 en 'to')
  double bound = 0.0;
  M3 R;
  V3 t;
};

struct Material {
  std::string name;
  std::string ramp_name;     // nombre de la rampa ("" si es una lista de colores); lo usa el estilo pixel
  std::vector<Rgb> ramp;
  bool keep = false;
  bool has_outline = false;
  Rgb outline{{0, 0, 0}};
  // Manchas orgánicas de pelaje (opcional): ruido en el espacio de reposo del modelo -> se pinta con 'patch_mat'.
  int patch_mat = -1;
  double patch_scale = 0.4, patch_cut = 0.55;
  uint32_t patch_seed = 0;
};

// Desgaste a nivel de material/renderer (todo opcional; con on=false el render es idéntico al sin desgaste).
struct Weather {
  bool on = false;
  double age = 0, moss = 0, dirt = 0, cracks = 0, damage = 0;
  uint32_t seed = 0;
  int moss_mat = -1, dirt_mat = -1;   // índices de materiales añadidos (rampas propias)
  double scale = 1.0;                 // extensión del objeto (fit) para normalizar alturas
};

// Detalle de 1-2 px pegado a un hueso (ojos, costuras, pliegues, hebillas...). Solo lo dibuja el estilo pixel: se
// proyecta el punto y se pinta si la superficie visible es del grupo y material indicados (estable entre fotogramas).
struct PixelDetail {
  int bone = 0;
  V3 p{{0, 0, 0}}, n{{0, 0, 0}};   // espacio del hueso; n = normal para ocultar lo que mira hacia atrás (0 = siempre)
  uint32_t on = 0;                 // materiales sobre los que se puede pintar (bits; 0 = cualquiera del grupo)
  int group = 0;
  int paint = -1;                  // material a pintar (-1 = el de debajo, con 'level' como incremento)
  bool face = false;               // rasgo de la cara: ignora la profundidad (el pelo nunca tapa los ojos)
  std::vector<std::array<int, 3>> px;   // {dx, dy, nivel}
};
// Grupo del cuerpo según el hueso: separa cabeza, torso, brazos y piernas (contorno interior y detalles).
int body_group(const std::string& bone);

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
  std::vector<PixelDetail> pixel_details;
  std::vector<int> part_group;   // solo si hay pixel_details (personajes)
  double fit = 1.0;
  double real_scale = 1.0;  // metros por unidad de modelo (escala real: ppu = px_por_metro * real_scale)
  double icon_roll = 0.0;   // giro de cámara (grados) que aplica el modo icono
  bool has_anchor_y = false;
  double anchor_y = 0.84;   // fracción del alto del frame donde cae el origen (si el asset lo define; recetas con encuadre automático)
  bool has_icon_yaw = false;
  double icon_yaw = 0.0;    // yaw del modo icono (si el asset lo define; si no, el del preset)
  ShadowSpec shadow;
  Weather weather;
  // Assets alternativos por frame para clips "stages" (clave = nombre del clip), construidos de "stage_assets".
  std::map<std::string, std::vector<std::shared_ptr<Asset>>> stage_assets;
  Json animator;     // {"type": ...}
  std::vector<Rgb> palette() const;   // conjunto de colores (rampas + contornos), sin duplicados, ordenado
};

// src: asset JSON o {"archetype": nombre, "params": {...}}
std::shared_ptr<Asset> build_asset(const Json& src);

}  // namespace pm
