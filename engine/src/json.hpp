// © 2026 Byleem Codex.
// JSON mínimo, sin dependencias y sin excepciones hacia fuera de la librería.
// - Los objetos conservan el orden de inserción (como dict de Python): el orden de huesos/materiales importa.
// - Distingue enteros de reales (1 vs 1.0), igual que Python.
// - dump(indent=1) reproduce byte a byte json.dump(..., indent=1, ensure_ascii=False) de Python.
#pragma once
#include <cstdint>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace pm {

struct Error : std::runtime_error {
  int code;
  Error(int c, const std::string& m) : std::runtime_error(m), code(c) {}
};
// códigos internos (coinciden con pm_status del API C)
enum ErrCode { E_ARG = 1, E_PARSE = 2, E_ASSET = 3, E_NOTFOUND = 4, E_SMALL = 5, E_ARCH = 6, E_INTERNAL = 7, E_IO = 8 };

class Json {
 public:
  enum class Type : uint8_t { Null, Bool, Int, Real, String, Array, Object };
  using Member = std::pair<std::string, Json>;

  Json() = default;
  Json(bool b) : t_(Type::Bool), b_(b) {}
  Json(int i) : t_(Type::Int), i_(i) {}
  Json(int64_t i) : t_(Type::Int), i_(i) {}
  Json(double d) : t_(Type::Real), d_(d) {}
  Json(const char* s) : t_(Type::String), s_(s) {}
  Json(const std::string& s) : t_(Type::String), s_(s) {}
  static Json array() { Json j; j.t_ = Type::Array; return j; }
  static Json object() { Json j; j.t_ = Type::Object; return j; }
  static Json uint(uint64_t u) { Json j; j.t_ = Type::Int; j.i_ = (int64_t)u; j.u_ = true; return j; }
  static Json vec3(double x, double y, double z) { Json j = array(); j.push(x); j.push(y); j.push(z); return j; }

  Type type() const { return t_; }
  bool is_null() const { return t_ == Type::Null; }
  bool is_bool() const { return t_ == Type::Bool; }
  bool is_int() const { return t_ == Type::Int; }
  bool is_real() const { return t_ == Type::Real; }
  bool is_num() const { return t_ == Type::Int || t_ == Type::Real; }
  bool is_string() const { return t_ == Type::String; }
  bool is_array() const { return t_ == Type::Array; }
  bool is_object() const { return t_ == Type::Object; }
  bool is_unsigned() const { return u_; }

  bool as_bool() const;                 // truthiness estilo Python
  double num() const;                   // Int o Real -> double
  int64_t as_int() const;               // Int, o Real entero
  uint64_t as_uint() const { return (uint64_t)i_; }
  const std::string& str() const;

  // arrays
  size_t size() const { return t_ == Type::Array ? a_.size() : o_.size(); }
  const Json& at(size_t i) const { return a_.at(i); }
  Json& at(size_t i) { return a_.at(i); }
  Json& push(Json v) { a_.push_back(std::move(v)); return a_.back(); }
  const std::vector<Json>& items() const { return a_; }
  // objetos
  const std::vector<Member>& members() const { return o_; }
  const Json* find(const std::string& k) const;
  Json* find(const std::string& k);
  bool has(const std::string& k) const { return find(k) != nullptr; }
  Json& set(const std::string& k, Json v);          // inserta o reemplaza conservando la posición
  Json& setdefault(const std::string& k, Json v);   // inserta solo si no existe
  const Json& get(const std::string& k) const;      // lanza E_ASSET si falta
  double get_num(const std::string& k, double dflt) const;
  std::string get_str(const std::string& k, const std::string& dflt) const;
  bool erase(const std::string& k);

  static bool parse(const char* text, size_t len, Json& out, std::string& err);
  std::string dump(int indent = -1) const;   // indent < 0: compacto con separadores ", " y ": " (como Python)

 private:
  void dump_to(std::string& out, int indent, int level) const;
  Type t_ = Type::Null;
  bool b_ = false;
  bool u_ = false;
  int64_t i_ = 0;
  double d_ = 0;
  std::string s_;
  std::vector<Json> a_;
  std::vector<Member> o_;
};

std::string py_float_repr(double x);   // repr(float) de Python

}  // namespace pm
