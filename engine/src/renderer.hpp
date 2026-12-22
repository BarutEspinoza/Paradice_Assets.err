// © 2026 Byleem Codex.
// Render de un frame: FK -> ray casting -> toon -> reducción -> limpieza -> contorno -> sombra.
#pragma once
#include <cstdint>
#include <limits>
#include <vector>
#include "asset.hpp"
#include "primitives.hpp"

namespace pm {

constexpr double kNaN = std::numeric_limits<double>::quiet_NaN();

enum class OutlineMode { Selective, Global, None };

struct RenderConfig {
  int size = 32;                 // lado del frame cuadrado; en escala real = modo de resolución (16/32/64) que fija los LOD
  int width = 0, height = 0;     // 0 = size. Escala real: frame no cuadrado ajustado al objeto
  bool real_scale = false;       // escala real: ppu = px_per_m * asset.real_scale (px por unidad de modelo)
  double px_per_m = 0.0;
  double pitch = 40.0;
  bool has_ppu = false;          // false: ppu automático = size*fill/asset.fit
  double ppu = 0.0;
  double fill = 0.78;
  bool has_anchor = false;       // false: automático
  double anchor[2] = {0, 0};
  bool anchor_y_int = false;     // solo afecta al formato del JSON (Python: round() -> int)
  int ss = 4;
  double light[3] = {-0.5, 0.7, 0.55};   // relativa a la cámara (x derecha, y arriba, z hacia el espectador)
  OutlineMode outline = OutlineMode::Selective;
  Rgb outline_color = kDefaultOutline;
  bool inner_outline = true;
  double inner_thr = 0.07;
  double coverage = 0.5;
  bool shadow = true;
  int shadow_core[4] = {52, 48, 60, 96};
  int shadow_edge[4] = {52, 48, 60, 52};
  double yaw_offset = 0.0;
  bool fit_bounds = false;       // true: ppu y pivote encajan la caja proyectada del modelo (iconos)
  bool has_roll = false;         // false: roll = asset.icon_roll en modo bounds, 0 si no
  double roll = 0.0;             // giro de cámara alrededor del eje de visión (grados)
  bool pixel = false;            // estilo "pixel" (pixelart.cpp); false = toon de siempre
};

struct PixelStyle;

struct Camera {
  double az = 0, pitch = 0;
  V3 c{{0, 0, 0}}, d{{0, 0, 0}}, up{{0, 0, 0}}, right{{0, 0, 0}};
  double ppu = 1, ax = 0, ay = 0;
  int size = 32, ss = 4;
  int w = 32, h = 32;     // dimensiones del frame (iguales a size salvo en escala real)
  Camera() = default;
  Camera(double azimuth_deg, double pitch_deg, double ppu, int size, double ax, double ay, int ss, double roll_deg = 0.0,
         int fw = 0, int fh = 0);
  void project(const V3& p, double& px, double& py) const;
  V3 light_world(const double lc[3]) const;
};

// Memoria de trabajo reutilizable (evita reservar en cada frame). Una por hilo.
struct Scratch {
  std::vector<double> depth;
  std::vector<int16_t> mat, pid;
  std::vector<float> lam;
  std::vector<int8_t> band;
  std::vector<int16_t> M, P;
  std::vector<int8_t> B;
  std::vector<double> D;
  std::vector<int16_t> M2, P2;
  std::vector<int8_t> B2;
  std::vector<double> D2;
  std::vector<BoneXf> fk;
  struct PartW { M3 R; V3 t; M3 Li; bool gen = false; double smax = 1.0; };   // gen: transformación afín (hay escalas)
  std::vector<PartW> pw;
  std::vector<uint8_t> aux;   // buffer auxiliar (efectos)
};

class Renderer {
 public:
  Renderer(std::shared_ptr<const Asset> asset, const RenderConfig& cfg);
  const RenderConfig& config() const { return cfg_; }
  const Asset& asset() const { return *asset_; }
  int frame_w() const { return cfg_.width ? cfg_.width : cfg_.size; }
  int frame_h() const { return cfg_.height ? cfg_.height : cfg_.size; }
  // pitch_deg = NaN usa la elevación de la configuración.
  Camera camera(double azimuth_deg, double pitch_deg = kNaN) const;
  // Escribe frame_w*frame_h*4 bytes RGBA (size*size*4 salvo en escala real).
  // shadow_mode: 1 = objeto + sombra según la configuración; 0 = solo objeto; 2 = solo la sombra.
  void render(const Pose& pose, double azimuth_deg, Scratch& sc, uint8_t* rgba, double pitch_deg = kNaN, int shadow_mode = 1) const;
  // Conjunto cerrado de RGBA permitidos en la salida (prueba de paleta cerrada).
  std::vector<uint32_t> allowed_colors() const;

 private:
  std::shared_ptr<const Asset> asset_;
  RenderConfig cfg_;
  std::vector<int> nbands_;
  std::vector<unsigned char> keep_;
  std::vector<uint8_t> colors_;     // nmat*4*3
  std::vector<int> outlines_;       // nmat*3, -1 = sin contorno
  std::shared_ptr<const PixelStyle> pixel_;   // solo con cfg.pixel
};

// Semiextensión conservadora de una parte (orientada con Rw) a lo largo de la dirección unitaria d.
double part_extent(const Part& p, const M3& Rw, const V3& d);
// Caja envolvente (unidades de modelo, ejes del personaje) de las partes del asset en una pose (nullptr = reposo).
struct Bounds3 {
  double lo[3] = {1e30, 1e30, 1e30}, hi[3] = {-1e30, -1e30, -1e30};
  bool valid() const { return lo[0] <= hi[0]; }
  void merge(const Bounds3& o) { for (int i = 0; i < 3; i++) { if (o.lo[i] < lo[i]) lo[i] = o.lo[i]; if (o.hi[i] > hi[i]) hi[i] = o.hi[i]; } }
};
Bounds3 asset_bounds(const Asset& a, const Pose* pose);
RenderConfig resolve_config(const Asset& asset, const RenderConfig& cfg);

}  // namespace pm
