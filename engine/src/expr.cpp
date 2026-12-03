// © 2026 Byleem Codex.
#include "expr.hpp"
#include <algorithm>
#include <cmath>
#include <cstring>
#include "mathx.hpp"

namespace pm {

namespace {
enum Op {
  N_NUM, N_STR, N_VAR, N_NEG, N_NOT, N_ADD, N_SUB, N_MUL, N_DIV, N_MOD, N_POW, N_LT, N_LE, N_GT, N_GE, N_EQ, N_NE, N_AND, N_OR,
  N_TERN, N_CALL
};
enum Fn { F_MIN, F_MAX, F_CLAMP, F_ABS, F_SIN, F_COS, F_LERP, F_FLOOR, F_CEIL, F_ROUND, F_SQRT, F_POW, F_RAND, F_RANDI, F_CHOICE };
struct FnDef { const char* name; int id; int min_args, max_args; };
const FnDef kFns[] = {
    {"min", F_MIN, 2, 8}, {"max", F_MAX, 2, 8}, {"clamp", F_CLAMP, 3, 3}, {"abs", F_ABS, 1, 1}, {"sin", F_SIN, 1, 1},
    {"cos", F_COS, 1, 1}, {"lerp", F_LERP, 3, 3}, {"floor", F_FLOOR, 1, 1}, {"ceil", F_CEIL, 1, 1}, {"round", F_ROUND, 1, 1},
    {"sqrt", F_SQRT, 1, 1}, {"pow", F_POW, 2, 2}, {"rand", F_RAND, 2, 2}, {"randi", F_RANDI, 2, 2}, {"choice", F_CHOICE, 1, 32}};

[[noreturn]] void err(const std::string& src, int pos, const std::string& msg) {
  throw Error(E_ASSET, "expresión '" + src + "': " + msg + " (columna " + std::to_string(pos + 1) + ")");
}
}  // namespace

// ---------------------------------------------------------------- analizador
struct Parser {
  const std::string& s;
  Expr& e;
  size_t i = 0;
  int depth = 0;
  Parser(const std::string& src, Expr& ex) : s(src), e(ex) {}

  void ws() { while (i < s.size() && (s[i] == ' ' || s[i] == '\t' || s[i] == '\n' || s[i] == '\r')) i++; }
  int add(Expr::Node n) { e.nodes_.push_back(std::move(n)); return (int)e.nodes_.size() - 1; }
  bool eat(const char* t) {
    ws();
    const size_t n = std::strlen(t);
    if (s.compare(i, n, t) == 0) { i += n; return true; }
    return false;
  }
  bool peek(const char* t) { ws(); return s.compare(i, std::strlen(t), t) == 0; }
  struct Guard {
    Parser& p;
    explicit Guard(Parser& pp) : p(pp) {
      if (++p.depth > 48) err(p.s, (int)p.i, "expresión demasiado anidada (máx. 48 niveles)");
    }
    ~Guard() { p.depth--; }
  };

  int parse_all() {
    if (s.size() > 600) err(s, 0, "expresión demasiado larga (máx. 600 caracteres)");
    int r = ternary();
    ws();
    if (i < s.size()) err(s, (int)i, std::string("carácter inesperado '") + s[i] + "'");
    return r;
  }
  int ternary() {
    Guard g(*this);
    int c = logic_or();
    if (eat("?")) {
      int a = ternary();
      if (!eat(":")) err(s, (int)i, "falta ':' en el ternario c ? a : b");
      int b = ternary();
      Expr::Node n; n.op = N_TERN; n.a = c; n.b = a; n.c = b; n.pos = (int)i;
      return add(n);
    }
    return c;
  }
  int bin(int op, int a, int b) { Expr::Node n; n.op = op; n.a = a; n.b = b; n.pos = (int)i; return add(n); }
  int logic_or() {
    int a = logic_and();
    while (eat("||")) a = bin(N_OR, a, logic_and());
    return a;
  }
  int logic_and() {
    int a = cmp();
    while (eat("&&")) a = bin(N_AND, a, cmp());
    return a;
  }
  int cmp() {
    int a = additive();
    for (;;) {
      if (eat("<=")) a = bin(N_LE, a, additive());
      else if (eat(">=")) a = bin(N_GE, a, additive());
      else if (eat("==")) a = bin(N_EQ, a, additive());
      else if (eat("!=")) a = bin(N_NE, a, additive());
      else if (peek("<") ) { eat("<"); a = bin(N_LT, a, additive()); }
      else if (peek(">")) { eat(">"); a = bin(N_GT, a, additive()); }
      else return a;
    }
  }
  int additive() {
    int a = term();
    for (;;) {
      if (eat("+")) a = bin(N_ADD, a, term());
      else if (peek("-")) { eat("-"); a = bin(N_SUB, a, term()); }
      else return a;
    }
  }
  int term() {
    int a = unary();
    for (;;) {
      if (eat("*")) a = bin(N_MUL, a, unary());
      else if (eat("/")) a = bin(N_DIV, a, unary());
      else if (eat("%")) a = bin(N_MOD, a, unary());
      else return a;
    }
  }
  int unary() {
    Guard g(*this);
    ws();
    if (i < s.size() && s[i] == '-') { i++; Expr::Node n; n.op = N_NEG; n.a = unary(); n.pos = (int)i; return add(n); }
    if (i < s.size() && s[i] == '+') { i++; return unary(); }
    if (i < s.size() && s[i] == '!' && !(i + 1 < s.size() && s[i + 1] == '=')) {
      i++; Expr::Node n; n.op = N_NOT; n.a = unary(); n.pos = (int)i; return add(n);
    }
    return power();
  }
  int power() {
    int a = atom();
    if (eat("^")) return bin(N_POW, a, unary());   // -2^2 = -(2^2); 2^-1 permitido
    return a;
  }
  int atom() {
    Guard g(*this);
    ws();
    if (i >= s.size()) err(s, (int)i, "la expresión termina de forma inesperada");
    const char c = s[i];
    if (c == '(') {
      i++;
      int r = ternary();
      if (!eat(")")) err(s, (int)i, "falta ')'");
      return r;
    }
    if ((c >= '0' && c <= '9') || c == '.') {
      const size_t st = i;
      while (i < s.size() && ((s[i] >= '0' && s[i] <= '9') || s[i] == '.')) i++;
      if (i < s.size() && (s[i] == 'e' || s[i] == 'E') && i + 1 < s.size() &&
          ((s[i + 1] >= '0' && s[i + 1] <= '9') || ((s[i + 1] == '-' || s[i + 1] == '+') && i + 2 < s.size() && s[i + 2] >= '0' && s[i + 2] <= '9'))) {
        i += 2;
        while (i < s.size() && s[i] >= '0' && s[i] <= '9') i++;
      }
      char* end = nullptr;
      const std::string t = s.substr(st, i - st);
      double v = std::strtod(t.c_str(), &end);
      if (*end) err(s, (int)st, "número inválido '" + t + "'");
      Expr::Node n; n.op = N_NUM; n.num = v; n.pos = (int)st;
      return add(n);
    }
    if (c == '\'' || c == '"') {
      const size_t st = i++;
      std::string t;
      while (i < s.size() && s[i] != c) t += s[i++];
      if (i >= s.size()) err(s, (int)st, "texto sin cerrar");
      i++;
      Expr::Node n; n.op = N_STR; n.str = t; n.pos = (int)st;
      return add(n);
    }
    if (c == '$') { i++; }   // $nombre = nombre (compatibilidad con la sintaxis de parámetros)
    if ((s[i] >= 'a' && s[i] <= 'z') || (s[i] >= 'A' && s[i] <= 'Z') || s[i] == '_') {
      const size_t st = i;
      while (i < s.size() && ((s[i] >= 'a' && s[i] <= 'z') || (s[i] >= 'A' && s[i] <= 'Z') || s[i] == '_' || (s[i] >= '0' && s[i] <= '9'))) i++;
      const std::string name = s.substr(st, i - st);
      ws();
      if (i < s.size() && s[i] == '(') {
        i++;
        const FnDef* fd = nullptr;
        for (const FnDef& f : kFns) if (name == f.name) fd = &f;
        if (!fd) {
          std::string all;
          for (const FnDef& f : kFns) all += (all.empty() ? "" : ", ") + std::string(f.name);
          err(s, (int)st, "función desconocida '" + name + "' (hay: " + all + ")");
        }
        Expr::Node n; n.op = N_CALL; n.a = fd->id; n.pos = (int)st;
        ws();
        if (!(i < s.size() && s[i] == ')')) {
          for (;;) {
            n.args.push_back(ternary());
            if (eat(",")) continue;
            break;
          }
        }
        if (!eat(")")) err(s, (int)i, "falta ')' al cerrar la llamada a " + name);
        const int na = (int)n.args.size();
        if (na < fd->min_args || na > fd->max_args)
          err(s, (int)st, "'" + name + "' espera " + (fd->min_args == fd->max_args ? std::to_string(fd->min_args) : std::to_string(fd->min_args) + ".." + std::to_string(fd->max_args)) + " argumentos y recibe " + std::to_string(na));
        return add(n);
      }
      Expr::Node n; n.op = N_VAR; n.str = name; n.pos = (int)st;
      return add(n);
    }
    err(s, (int)i, std::string("carácter inesperado '") + c + "'");
  }
};

Expr Expr::compile(const std::string& text) {
  Expr e;
  e.src_ = text;
  Parser p(e.src_, e);
  e.root_ = p.parse_all();
  return e;
}

// ---------------------------------------------------------------- evaluador
struct Evaluator {
  const Expr& e;
  const Env& env;
  PCG32* rng;
  const std::string& src;

  [[noreturn]] void fail(int pos, const std::string& m) const { err(src, pos, m); }
  double num(const Value& v, int pos) const {
    if (v.s && !std::isfinite(v.n)) fail(pos, "se esperaba un número y es un texto");
    return v.n;
  }
  Value ev(int idx) const {
    const Expr::Node& n = e.nodes_[(size_t)idx];
    Value r;
    switch (n.op) {
      case N_NUM: r.n = n.num; return r;
      case N_STR: r.s = &n.str; r.n = kNaNv(); return r;
      case N_VAR: {
        if (n.str == "pi") { r.n = kPi; return r; }
        if (n.str == "true") { r.n = 1; return r; }
        if (n.str == "false") { r.n = 0; return r; }
        const Value* v = env.find(n.str);
        if (!v) fail(n.pos, "variable desconocida '" + n.str + "' (disponibles: " + env.names() + ")");
        return *v;
      }
      case N_NEG: r.n = -num(ev(n.a), n.pos); return r;
      case N_NOT: r.n = num(ev(n.a), n.pos) == 0.0 ? 1.0 : 0.0; return r;
      case N_TERN: r = num(ev(n.a), n.pos) != 0.0 ? ev(n.b) : ev(n.c); return r;
      case N_AND: r.n = (num(ev(n.a), n.pos) != 0.0 && num(ev(n.b), n.pos) != 0.0) ? 1.0 : 0.0; return r;
      case N_OR: r.n = (num(ev(n.a), n.pos) != 0.0 || num(ev(n.b), n.pos) != 0.0) ? 1.0 : 0.0; return r;
      case N_EQ: case N_NE: {
        Value a = ev(n.a), b = ev(n.b);
        bool eq;
        if (a.s && b.s) eq = *a.s == *b.s;
        else if (a.s || b.s) fail(n.pos, "no se puede comparar un texto con un número");
        else eq = a.n == b.n;
        r.n = (n.op == N_EQ) == eq ? 1.0 : 0.0;
        return r;
      }
      case N_CALL: return call(n);
      default: break;
    }
    const double a = num(ev(n.a), n.pos), b = num(ev(n.b), n.pos);
    switch (n.op) {
      case N_ADD: r.n = a + b; break;
      case N_SUB: r.n = a - b; break;
      case N_MUL: r.n = a * b; break;
      case N_DIV: if (b == 0.0) fail(n.pos, "división por cero"); r.n = a / b; break;
      case N_MOD: if (b == 0.0) fail(n.pos, "módulo por cero"); r.n = a - b * std::floor(a / b); break;
      case N_POW:
        if (a < 0 && b != std::floor(b)) fail(n.pos, "potencia fraccionaria de un número negativo");
        r.n = std::pow(a, b);
        break;
      case N_LT: r.n = a < b; break;
      case N_LE: r.n = a <= b; break;
      case N_GT: r.n = a > b; break;
      case N_GE: r.n = a >= b; break;
      default: fail(n.pos, "operador interno desconocido");
    }
    if (!std::isfinite(r.n)) fail(n.pos, "el resultado no es finito");
    return r;
  }
  static double kNaNv() { return std::nan(""); }
  Value call(const Expr::Node& n) const {
    Value r;
    const std::vector<int>& A = n.args;
    auto arg = [&](size_t k) { return num(ev(A[k]), n.pos); };
    switch (n.a) {
      case F_MIN: { double m = arg(0); for (size_t k = 1; k < A.size(); k++) m = std::min(m, arg(k)); r.n = m; break; }
      case F_MAX: { double m = arg(0); for (size_t k = 1; k < A.size(); k++) m = std::max(m, arg(k)); r.n = m; break; }
      case F_CLAMP: { double v = arg(0), lo = arg(1), hi = arg(2); r.n = std::min(std::max(v, std::min(lo, hi)), std::max(lo, hi)); break; }
      case F_ABS: r.n = std::fabs(arg(0)); break;
      case F_SIN: r.n = std::sin(arg(0) * kDegToRad); break;
      case F_COS: r.n = std::cos(arg(0) * kDegToRad); break;
      case F_LERP: { double a = arg(0), b = arg(1), t = arg(2); r.n = a + (b - a) * t; break; }
      case F_FLOOR: r.n = std::floor(arg(0)); break;
      case F_CEIL: r.n = std::ceil(arg(0)); break;
      case F_ROUND: r.n = std::nearbyint(arg(0)); break;
      case F_SQRT: { double v = arg(0); if (v < 0) fail(n.pos, "sqrt de un número negativo"); r.n = std::sqrt(v); break; }
      case F_POW: { double a = arg(0), b = arg(1); if (a < 0 && b != std::floor(b)) fail(n.pos, "potencia fraccionaria de un número negativo"); r.n = std::pow(a, b); break; }
      case F_RAND: case F_RANDI: case F_CHOICE: {
        if (!rng) fail(n.pos, "rand/randi/choice no están disponibles en este campo");
        if (n.a == F_RAND) { const double a = arg(0), b = arg(1); r.n = rng->uniform(a, b); }
        else if (n.a == F_RANDI) {
          const double a = std::floor(arg(0)), b = std::floor(arg(1));
          if (b < a) fail(n.pos, "randi(a,b) requiere a <= b");
          r.n = a + std::floor(rng->random() * (b - a + 1.0));
        } else {
          const size_t k = (size_t)(rng->random() * (double)A.size());
          return ev(A[std::min(k, A.size() - 1)]);
        }
        break;
      }
      default: fail(n.pos, "función desconocida");
    }
    if (!std::isfinite(r.n)) fail(n.pos, "el resultado no es finito");
    return r;
  }
};

Value Expr::eval(const Env& env, PCG32* rng) const {
  Evaluator ev{*this, env, rng, src_};
  Value v = ev.ev(root_);
  if (!v.s && !std::isfinite(v.n)) err(src_, 0, "el resultado no es finito");
  return v;
}

// ---------------------------------------------------------------- Env y utilidades
void Env::set_num(const std::string& name, double v) {
  Value x; x.n = v;
  vars_.emplace_back(name, x);
}
void Env::set_str(const std::string& name, const std::string& text, double index) {
  strs_.push_back(text);
  Value x; x.n = index; x.s = &strs_.back();
  vars_.emplace_back(name, x);
}
const Value* Env::find(const std::string& name) const {
  for (size_t k = vars_.size(); k-- > 0;) if (vars_[k].first == name) return &vars_[k].second;
  return nullptr;
}
std::string Env::names() const {
  std::string o;
  int n = 0;
  for (size_t k = vars_.size(); k-- > 0 && n < 24;) {
    bool dup = false;
    for (size_t q = k + 1; q < vars_.size(); q++) dup |= vars_[q].first == vars_[k].first;
    if (dup) continue;
    o += (o.empty() ? "" : ", ") + vars_[k].first;
    n++;
  }
  return o.empty() ? "(ninguna)" : o;
}

const Expr& ExprCache::get(const std::string& text) {
  for (auto& it : items_) if (it.first == text) return *it.second;
  items_.emplace_back(text, std::unique_ptr<Expr>(new Expr(Expr::compile(text))));
  return *items_.back().second;
}

std::string format_number(double v) {
  if (std::fabs(v - std::nearbyint(v)) < 1e-9 && std::fabs(v) < 1e9) return std::to_string((long long)std::llround(v));
  return py_float_repr(v);
}

std::string interpolate(const std::string& text, ExprCache& cache, const Env& env, PCG32* rng) {
  if (text.find('{') == std::string::npos) return text;
  std::string out;
  for (size_t i = 0; i < text.size(); i++) {
    if (text[i] != '{') { out += text[i]; continue; }
    const size_t e = text.find('}', i);
    if (e == std::string::npos) throw Error(E_ASSET, "texto '" + text + "': falta '}'");
    Value v = cache.get(text.substr(i + 1, e - i - 1)).eval(env, rng);
    out += v.s ? *v.s : format_number(v.n);
    i = e;
  }
  return out;
}

}  // namespace pm
