// © 2026 Byleem Codex.
// Expresiones numéricas seguras para recetas: analizador descendente recursivo (sin eval, profundidad acotada).
// Operadores: + - * / % ^ (potencia, asociativa a la derecha), comparaciones (< <= > >= == !=), && || !, ternario c ? a : b.
// Funciones: min max clamp abs sin cos lerp floor ceil round sqrt pow rand randi choice. Constantes: pi, true, false.
// sin/cos trabajan en GRADOS. rand/randi/choice consumen el PCG32 del llamador (determinista).
#pragma once
#include <deque>
#include <memory>
#include <string>
#include <utility>
#include <vector>
#include "archetypes.hpp"

namespace pm {

struct Value {
  double n = 0.0;
  const std::string* s = nullptr;   // valor de texto (enums, literales 'abc'); n = índice de la opción
};

// Variables con ámbitos (pila): set_* añade, mark()/release() recorta.
class Env {
 public:
  void set_num(const std::string& name, double v);
  void set_str(const std::string& name, const std::string& text, double index);
  size_t mark() const { return vars_.size(); }
  void release(size_t m) { vars_.resize(m); }
  const Value* find(const std::string& name) const;
  std::string names() const;   // lista corta para mensajes de error
 private:
  std::vector<std::pair<std::string, Value>> vars_;
  std::deque<std::string> strs_;
};

class Expr {
 public:
  // Compila; lanza Error(E_ASSET) con mensaje claro y columna.
  static Expr compile(const std::string& text);
  // Evalúa; rng puede ser nulo (rand() falla con error claro). El resultado debe ser finito.
  Value eval(const Env& env, PCG32* rng) const;
  double eval_num(const Env& env, PCG32* rng) const { return eval(env, rng).n; }
  const std::string& source() const { return src_; }

  struct Node {
    int op = 0, a = -1, b = -1, c = -1, pos = 0;
    double num = 0;
    std::string str;
    std::vector<int> args;
  };

 private:
  std::string src_;
  std::vector<Node> nodes_;
  int root_ = -1;
  friend struct Parser;
  friend struct Evaluator;
};

// Cache de expresiones compiladas por texto (una por construcción de receta).
class ExprCache {
 public:
  const Expr& get(const std::string& text);
 private:
  std::vector<std::pair<std::string, std::unique_ptr<Expr>>> items_;
};

// Interpola {expr} dentro de un texto ("branch_{i}"): enteros sin decimales.
std::string interpolate(const std::string& text, ExprCache& cache, const Env& env, PCG32* rng);
std::string format_number(double v);

}  // namespace pm
