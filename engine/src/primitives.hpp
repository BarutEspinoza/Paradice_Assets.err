// © 2026 Byleem Codex.
// Intersección analítica rayo-primitiva (rayos paralelos: cámara ortográfica).
// Réplica escalar de generator/primitives.py: mismo orden de operaciones en coma flotante.
#pragma once
#include "asset.hpp"
#include "mathx.hpp"

namespace pm {

// Contexto por (parte, dirección de rayo): constantes que no dependen del píxel.
struct PrimCtx {
  const Part* part = nullptr;
  V3 d{{0, 0, 0}};      // dirección del rayo en el espacio local de la parte
  V3 dd{{0, 0, 0}};     // elipsoide: d / size ; caja: d con |d|<1e-12 -> 1e-12
  double a = 0.0;       // elipsoide: dd·dd ; cápsula/tronco: coeficiente cuadrático de la pared
  double k = 0.0, dx = 0.0, dz = 0.0, rho1 = 0.0;   // tronco
};

void prim_prepare(const Part& p, const V3& dl, PrimCtx& c);
// Devuelve t (kInf si falla). Si acierta rellena la normal local unitaria.
double prim_hit(const PrimCtx& c, const V3& ol, V3& nl);

}  // namespace pm
