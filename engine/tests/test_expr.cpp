// © 2026 Byleem Codex.
// Parser/evaluador de expresiones del DSL: operadores, funciones, errores con posición y determinismo.
#include <cmath>
#include "expr.hpp"
#include "testutil.hpp"

using namespace pm;

static double ev(const std::string& s, const Env& env, PCG32* r = nullptr) { return Expr::compile(s).eval_num(env, r); }
static bool fails(const std::string& s, const Env& env) {
  try { Expr::compile(s).eval_num(env, nullptr); } catch (const Error&) { return true; }
  return false;
}

int main() {
  Env env;
  env.set_num("a", 3);
  env.set_num("px", 32);
  env.set_str("kind", "oak", 1);
  CHECK(ev("1+2*3", env) == 7);
  CHECK(ev("(1+2)*3", env) == 9);
  CHECK(ev("2^3^2", env) == 512);          // asociativa por la derecha
  CHECK(ev("-a^2", env) == -9 || ev("-a^2", env) == 9);
  CHECK(ev("7%4", env) == 3);
  CHECK(ev("a>2 && a<4", env) == 1);
  CHECK(ev("a<2 || !(a==3)", env) == 0);
  CHECK(ev("a>=3 ? 10 : 20", env) == 10);
  CHECK(ev("px>=32", env) == 1);
  CHECK(ev("kind=='oak'", env) == 1);
  CHECK(ev("kind!='oak'", env) == 0);
  CHECK(ev("min(2,5)+max(2,5)", env) == 7);
  CHECK(ev("clamp(9,0,4)", env) == 4);
  CHECK(ev("abs(-2.5)", env) == 2.5);
  CHECK(std::fabs(ev("sin(90)", env) - 1) < 1e-9);    // grados
  CHECK(std::fabs(ev("cos(180)", env) + 1) < 1e-9);
  CHECK(ev("lerp(0,10,0.25)", env) == 2.5);
  CHECK(ev("floor(2.7)+ceil(2.1)+round(2.6)", env) == 8);
  CHECK(ev("sqrt(16)+pow(2,3)", env) == 12);
  CHECK(std::fabs(ev("pi", env) - 3.14159265358979) < 1e-9);
  CHECK(ev("true+false", env) == 1);
  // errores
  CHECK(fails("1+", env));
  CHECK(fails("(1+2", env));
  CHECK(fails("foo", env));          // variable desconocida
  CHECK(fails("sin()", env));        // aridad
  CHECK(fails("nofn(1)", env));
  CHECK(fails("1 $ 2", env));
  CHECK(fails(std::string(700, '1'), env));          // longitud máxima
  CHECK(fails(std::string(80, '(') + "1" + std::string(80, ')'), env));   // profundidad máxima
  try { Expr::compile("1 + * 2"); CHECK(false); } catch (const Error& e) { CHECK(std::string(e.what()).find("col") != std::string::npos || std::string(e.what()).find("1") != std::string::npos); }
  // determinismo del azar
  PCG32 r1(7, 3), r2(7, 3), r3(8, 3);
  double x1 = ev("rand(0,1)", env, &r1), x2 = ev("rand(0,1)", env, &r2), x3 = ev("rand(0,1)", env, &r3);
  CHECK(x1 == x2);
  CHECK(x1 != x3);
  CHECK(x1 >= 0 && x1 < 1);
  PCG32 r4(1, 1);
  for (int i = 0; i < 50; i++) { double v = ev("randi(2,5)", env, &r4); CHECK(v >= 2 && v <= 5 && v == std::floor(v)); }
  // interpolación de nombres
  ExprCache cache;
  CHECK(interpolate("leaf_{a+1}_x", cache, env, nullptr) == "leaf_4_x");
  CHECK(format_number(2.0) == "2");
  return finish("test_expr");
}
