// © 2026 Byleem Codex.
#include "json.hpp"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <cerrno>

namespace pm {

bool Json::as_bool() const {
  switch (t_) {
    case Type::Null: return false;
    case Type::Bool: return b_;
    case Type::Int: return i_ != 0;
    case Type::Real: return d_ != 0.0;
    case Type::String: return !s_.empty();
    case Type::Array: return !a_.empty();
    case Type::Object: return !o_.empty();
  }
  return false;
}
double Json::num() const {
  if (t_ == Type::Int) return u_ ? (double)(uint64_t)i_ : (double)i_;
  if (t_ == Type::Real) return d_;
  if (t_ == Type::Bool) return b_ ? 1.0 : 0.0;
  throw Error(E_ASSET, "se esperaba un número");
}
int64_t Json::as_int() const {
  if (t_ == Type::Int) return i_;
  if (t_ == Type::Real && d_ == std::floor(d_)) return (int64_t)d_;
  if (t_ == Type::Bool) return b_ ? 1 : 0;
  throw Error(E_ASSET, "se esperaba un entero");
}
const std::string& Json::str() const {
  if (t_ != Type::String) throw Error(E_ASSET, "se esperaba una cadena");
  return s_;
}
const Json* Json::find(const std::string& k) const {
  for (const auto& m : o_) if (m.first == k) return &m.second;
  return nullptr;
}
Json* Json::find(const std::string& k) {
  for (auto& m : o_) if (m.first == k) return &m.second;
  return nullptr;
}
Json& Json::set(const std::string& k, Json v) {
  if (t_ == Type::Null) t_ = Type::Object;
  if (Json* p = find(k)) { *p = std::move(v); return *p; }
  o_.emplace_back(k, std::move(v));
  return o_.back().second;
}
Json& Json::setdefault(const std::string& k, Json v) {
  if (Json* p = find(k)) return *p;
  return set(k, std::move(v));
}
const Json& Json::get(const std::string& k) const {
  const Json* p = find(k);
  if (!p) throw Error(E_ASSET, "falta la clave '" + k + "'");
  return *p;
}
double Json::get_num(const std::string& k, double d) const {
  const Json* p = find(k);
  return (p && !p->is_null()) ? p->num() : d;
}
std::string Json::get_str(const std::string& k, const std::string& d) const {
  const Json* p = find(k);
  return (p && p->is_string()) ? p->str() : d;
}
bool Json::erase(const std::string& k) {
  for (size_t i = 0; i < o_.size(); i++)
    if (o_[i].first == k) { o_.erase(o_.begin() + (long)i); return true; }
  return false;
}

// ---------------------------------------------------------------- repr de float (Python)
std::string py_float_repr(double x) {
  if (std::isnan(x)) return "NaN";
  if (std::isinf(x)) return x < 0 ? "-Infinity" : "Infinity";
  if (x == 0.0) return std::signbit(x) ? "-0.0" : "0.0";
  char buf[48];
  int p = 1;
  for (; p <= 17; p++) {
    std::snprintf(buf, sizeof buf, "%.*e", p - 1, x);
    if (std::strtod(buf, nullptr) == x) break;
  }
  // buf = [-]d.ddddde[+-]XX
  const char* s = buf;
  bool neg = false;
  if (*s == '-') { neg = true; s++; }
  std::string digits;
  const char* e = std::strchr(s, 'e');
  for (const char* q = s; q < e; q++) if (*q != '.') digits += *q;
  int exp10 = std::atoi(e + 1);
  while (digits.size() > 1 && digits.back() == '0') digits.pop_back();
  int nd = (int)digits.size();
  int decpt = exp10 + 1;
  std::string out = neg ? "-" : "";
  if (decpt <= -4 || decpt > 16) {
    out += digits[0];
    if (nd > 1) { out += '.'; out += digits.substr(1); }
    char eb[16];
    std::snprintf(eb, sizeof eb, "e%c%02d", exp10 < 0 ? '-' : '+', std::abs(exp10));
    out += eb;
  } else if (decpt <= 0) {
    out += "0.";
    out.append((size_t)(-decpt), '0');
    out += digits;
  } else if (decpt >= nd) {
    out += digits;
    out.append((size_t)(decpt - nd), '0');
    out += ".0";
  } else {
    out += digits.substr(0, (size_t)decpt);
    out += '.';
    out += digits.substr((size_t)decpt);
  }
  return out;
}

// ---------------------------------------------------------------- escritura
static void escape_to(std::string& out, const std::string& s) {
  out += '"';
  for (unsigned char c : s) {
    switch (c) {
      case '"': out += "\\\""; break;
      case '\\': out += "\\\\"; break;
      case '\n': out += "\\n"; break;
      case '\r': out += "\\r"; break;
      case '\t': out += "\\t"; break;
      case '\b': out += "\\b"; break;
      case '\f': out += "\\f"; break;
      default:
        if (c < 0x20) {
          char b[8];
          std::snprintf(b, sizeof b, "\\u%04x", c);
          out += b;
        } else {
          out += (char)c;
        }
    }
  }
  out += '"';
}

void Json::dump_to(std::string& out, int indent, int level) const {
  switch (t_) {
    case Type::Null: out += "null"; return;
    case Type::Bool: out += b_ ? "true" : "false"; return;
    case Type::Int: out += u_ ? std::to_string((uint64_t)i_) : std::to_string(i_); return;
    case Type::Real: out += py_float_repr(d_); return;
    case Type::String: escape_to(out, s_); return;
    case Type::Array:
      if (a_.empty()) { out += "[]"; return; }
      out += '[';
      for (size_t i = 0; i < a_.size(); i++) {
        if (i) out += indent >= 0 ? "," : ", ";
        if (indent >= 0) { out += '\n'; out.append((size_t)(indent * (level + 1)), ' '); }
        a_[i].dump_to(out, indent, level + 1);
      }
      if (indent >= 0) { out += '\n'; out.append((size_t)(indent * level), ' '); }
      out += ']';
      return;
    case Type::Object:
      if (o_.empty()) { out += "{}"; return; }
      out += '{';
      for (size_t i = 0; i < o_.size(); i++) {
        if (i) out += indent >= 0 ? "," : ", ";
        if (indent >= 0) { out += '\n'; out.append((size_t)(indent * (level + 1)), ' '); }
        escape_to(out, o_[i].first);
        out += ": ";
        o_[i].second.dump_to(out, indent, level + 1);
      }
      if (indent >= 0) { out += '\n'; out.append((size_t)(indent * level), ' '); }
      out += '}';
      return;
  }
}
std::string Json::dump(int indent) const {
  std::string out;
  dump_to(out, indent, 0);
  return out;
}

// ---------------------------------------------------------------- lectura
namespace {
struct Parser {
  const char* p;
  const char* end;
  std::string err;
  int depth = 0;

  bool fail(const char* m) {
    if (err.empty()) err = m;
    return false;
  }
  void ws() {
    while (p < end && (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r')) p++;
  }
  bool lit(const char* s) {
    size_t n = std::strlen(s);
    if ((size_t)(end - p) >= n && std::memcmp(p, s, n) == 0) { p += n; return true; }
    return false;
  }
  static void utf8(std::string& o, unsigned cp) {
    if (cp < 0x80) o += (char)cp;
    else if (cp < 0x800) { o += (char)(0xC0 | (cp >> 6)); o += (char)(0x80 | (cp & 0x3F)); }
    else if (cp < 0x10000) { o += (char)(0xE0 | (cp >> 12)); o += (char)(0x80 | ((cp >> 6) & 0x3F)); o += (char)(0x80 | (cp & 0x3F)); }
    else { o += (char)(0xF0 | (cp >> 18)); o += (char)(0x80 | ((cp >> 12) & 0x3F)); o += (char)(0x80 | ((cp >> 6) & 0x3F)); o += (char)(0x80 | (cp & 0x3F)); }
  }
  bool hex4(unsigned& v) {
    if (end - p < 4) return false;
    v = 0;
    for (int i = 0; i < 4; i++) {
      char c = *p++;
      v <<= 4;
      if (c >= '0' && c <= '9') v |= (unsigned)(c - '0');
      else if (c >= 'a' && c <= 'f') v |= (unsigned)(c - 'a' + 10);
      else if (c >= 'A' && c <= 'F') v |= (unsigned)(c - 'A' + 10);
      else return false;
    }
    return true;
  }
  bool string(std::string& out) {
    if (p >= end || *p != '"') return fail("se esperaba una cadena");
    p++;
    while (p < end) {
      unsigned char c = (unsigned char)*p++;
      if (c == '"') return true;
      if (c < 0x20) return fail("carácter de control en cadena");
      if (c != '\\') { out += (char)c; continue; }
      if (p >= end) break;
      char e = *p++;
      switch (e) {
        case '"': out += '"'; break;
        case '\\': out += '\\'; break;
        case '/': out += '/'; break;
        case 'b': out += '\b'; break;
        case 'f': out += '\f'; break;
        case 'n': out += '\n'; break;
        case 'r': out += '\r'; break;
        case 't': out += '\t'; break;
        case 'u': {
          unsigned v;
          if (!hex4(v)) return fail("escape \\u inválido");
          if (v >= 0xD800 && v < 0xDC00) {
            unsigned lo;
            if (end - p >= 2 && p[0] == '\\' && p[1] == 'u') {
              p += 2;
              if (!hex4(lo) || lo < 0xDC00 || lo > 0xDFFF) return fail("sustituto UTF-16 inválido");
              v = 0x10000 + ((v - 0xD800) << 10) + (lo - 0xDC00);
            } else {
              return fail("sustituto UTF-16 huérfano");
            }
          }
          utf8(out, v);
          break;
        }
        default: return fail("escape inválido");
      }
    }
    return fail("cadena sin cerrar");
  }
  bool number(Json& out) {
    const char* s = p;
    if (p < end && *p == '-') p++;
    if (p >= end) return fail("número inválido");
    if (*p == '0') p++;
    else if (*p >= '1' && *p <= '9') while (p < end && *p >= '0' && *p <= '9') p++;
    else return fail("número inválido");
    bool real = false;
    if (p < end && *p == '.') {
      real = true;
      p++;
      if (p >= end || *p < '0' || *p > '9') return fail("número inválido");
      while (p < end && *p >= '0' && *p <= '9') p++;
    }
    if (p < end && (*p == 'e' || *p == 'E')) {
      real = true;
      p++;
      if (p < end && (*p == '+' || *p == '-')) p++;
      if (p >= end || *p < '0' || *p > '9') return fail("número inválido");
      while (p < end && *p >= '0' && *p <= '9') p++;
    }
    std::string t(s, (size_t)(p - s));
    if (!real) {
      errno = 0;
      if (t[0] == '-') {
        long long v = std::strtoll(t.c_str(), nullptr, 10);
        if (errno == 0) { out = Json((int64_t)v); return true; }
      } else {
        unsigned long long v = std::strtoull(t.c_str(), nullptr, 10);
        if (errno == 0) {
          out = v > (unsigned long long)INT64_MAX ? Json::uint(v) : Json((int64_t)v);
          return true;
        }
      }
    }
    out = Json(std::strtod(t.c_str(), nullptr));
    return true;
  }
  bool value(Json& out) {
    ws();
    if (p >= end) return fail("fin de entrada inesperado");
    if (++depth > 256) return fail("anidamiento excesivo");
    bool ok = value_inner(out);
    depth--;
    return ok;
  }
  bool value_inner(Json& out) {
    char c = *p;
    if (c == '{') {
      p++;
      out = Json::object();
      ws();
      if (p < end && *p == '}') { p++; return true; }
      for (;;) {
        ws();
        std::string k;
        if (!string(k)) return false;
        ws();
        if (p >= end || *p != ':') return fail("se esperaba ':'");
        p++;
        Json v;
        if (!value(v)) return false;
        out.set(k, std::move(v));
        ws();
        if (p < end && *p == ',') { p++; continue; }
        if (p < end && *p == '}') { p++; return true; }
        return fail("se esperaba ',' o '}'");
      }
    }
    if (c == '[') {
      p++;
      out = Json::array();
      ws();
      if (p < end && *p == ']') { p++; return true; }
      for (;;) {
        Json v;
        if (!value(v)) return false;
        out.push(std::move(v));
        ws();
        if (p < end && *p == ',') { p++; continue; }
        if (p < end && *p == ']') { p++; return true; }
        return fail("se esperaba ',' o ']'");
      }
    }
    if (c == '"') { std::string s; if (!string(s)) return false; out = Json(s); return true; }
    if (lit("true")) { out = Json(true); return true; }
    if (lit("false")) { out = Json(false); return true; }
    if (lit("null")) { out = Json(); return true; }
    return number(out);
  }
};
}  // namespace

bool Json::parse(const char* text, size_t len, Json& out, std::string& err) {
  Parser ps{text, text + len, {}, 0};
  Json v;
  if (!ps.value(v)) { err = ps.err; return false; }
  ps.ws();
  if (ps.p != ps.end) { err = "texto sobrante tras el JSON"; return false; }
  out = std::move(v);
  return true;
}

}  // namespace pm
