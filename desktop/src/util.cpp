// © 2026 Byleem Codex.
#include "util.hpp"
#include <chrono>
#include <cstdio>
#include <ctime>
#include <fstream>
#include <mutex>

namespace studio {

fs::path u8(const std::string& s) {
#if defined(_WIN32)
  // std::filesystem en Windows convierte desde la página de códigos activa salvo que se use u8path
  return fs::u8path(s);
#else
  return fs::path(s);
#endif
}
std::string to_u8(const fs::path& p) {
#if defined(_WIN32)
  return p.u8string();   // C++17: std::string con el contenido UTF-8
#else
  return p.string();
#endif
}

bool read_file(const fs::path& p, std::string& out, std::string* err) {
  std::ifstream f(p, std::ios::binary);
  if (!f) { if (err) *err = "no se pudo abrir " + to_u8(p); return false; }
  out.assign(std::istreambuf_iterator<char>(f), std::istreambuf_iterator<char>());
  return true;
}
bool write_file(const fs::path& p, const void* data, size_t n, std::string* err) {
  std::ofstream f(p, std::ios::binary | std::ios::trunc);
  if (!f) { if (err) *err = "no se pudo crear " + to_u8(p); return false; }
  f.write(static_cast<const char*>(data), (std::streamsize)n);
  f.flush();
  if (!f) { if (err) *err = "error de escritura en " + to_u8(p); return false; }
  return true;
}
bool write_text_file(const fs::path& p, const std::string& s, std::string* err) { return write_file(p, s.data(), s.size(), err); }

std::string base64_decode(const std::string& in) {
  static int T[256];
  static bool init = false;
  if (!init) {
    for (int i = 0; i < 256; i++) T[i] = -1;
    const char* a = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    for (int i = 0; i < 64; i++) T[(unsigned char)a[i]] = i;
    init = true;
  }
  std::string out;
  out.reserve(in.size() * 3 / 4);
  int val = 0, bits = -8;
  for (unsigned char c : in) {
    if (T[c] < 0) continue;
    val = (val << 6) + T[c];
    bits += 6;
    if (bits >= 0) { out.push_back((char)((val >> bits) & 0xFF)); bits -= 8; }
  }
  return out;
}

std::string safe_seg(const std::string& s) {
  std::string o;
  bool lastUnderscore = false;
  for (unsigned char c : s) {
    const bool ok = (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '_' || c == '.' || c == '-';
    if (ok) { o.push_back((char)c); lastUnderscore = false; }
    else if (!lastUnderscore) { o.push_back('_'); lastUnderscore = true; }
  }
  size_t k = 0;
  while (k < o.size() && o[k] == '.') k++;
  if (k > 0) o = "_" + o.substr(k);
  return o.empty() ? "_" : o;
}
std::string safe_cat(const std::string& category) {
  std::string out, cur;
  auto flush = [&] { if (!cur.empty()) { if (!out.empty()) out += '/'; out += safe_seg(cur); cur.clear(); } };
  for (char c : category) { if (c == '/') flush(); else cur.push_back(c); }
  flush();
  return out.empty() ? "sin_categoria" : out;
}

std::string now_stamp() {
  const std::time_t t = std::time(nullptr);
  char buf[32];
  std::strftime(buf, sizeof buf, "%H:%M:%S", std::localtime(&t));
  return buf;
}
static std::mutex g_log_mu;
static std::string g_log_path;
void set_log_file(const std::string& path) { g_log_path = path; }
void log_line(const std::string& s) {
  std::lock_guard<std::mutex> lk(g_log_mu);
  const std::string line = "[" + now_stamp() + "] " + s + "\n";
  std::fputs(line.c_str(), stderr);
  if (!g_log_path.empty()) {
    std::ofstream f(u8(g_log_path), std::ios::app | std::ios::binary);
    f << line;
  }
}
}  // namespace studio
