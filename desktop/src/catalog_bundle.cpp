// © 2026 Byleem Codex.
#include "catalog_bundle.hpp"
#include <algorithm>
#include <cstdlib>
#include "platform.hpp"

namespace studio {

static bool collect(const fs::path& base, const char* sub, pm::Json& list, std::string& err) {
  const fs::path root = base / sub;
  std::error_code ec;
  if (!fs::is_directory(root, ec)) return true;
  std::vector<fs::path> files;
  for (fs::recursive_directory_iterator it(root, ec), end; it != end; it.increment(ec)) {
    if (ec) break;
    if (it->is_regular_file(ec) && it->path().extension() == ".json") files.push_back(it->path());
  }
  std::sort(files.begin(), files.end());
  for (const fs::path& f : files) {
    std::string text, perr;
    if (!read_file(f, text, &err)) return false;
    pm::Json data;
    if (!pm::Json::parse(text.data(), text.size(), data, perr)) { err = to_u8(fs::relative(f, base)) + ": JSON no válido: " + perr; return false; }
    std::string cat = to_u8(fs::relative(f.parent_path(), root, ec));
    for (char& c : cat) if (c == '\\') c = '/';
    if (cat == ".") cat.clear();
    std::string src = to_u8(fs::relative(f, base, ec));
    for (char& c : src) if (c == '\\') c = '/';
    pm::Json item = pm::Json::object();
    item.set("source", src);
    item.set("category", cat);
    item.set("data", std::move(data));
    list.push(std::move(item));
  }
  return true;
}

bool read_catalog_bundle(const fs::path& dir, pm::Json& out, std::string& err) {
  std::error_code ec;
  if (!fs::is_directory(dir, ec)) { err = "no es una carpeta: " + to_u8(dir); return false; }
  if (!fs::is_directory(dir / "recipes", ec) && !fs::is_directory(dir / "entries", ec)) {
    err = "la carpeta no contiene recipes/ ni entries/: " + to_u8(dir);
    return false;
  }
  out = pm::Json::object();
  out.set("format", 1);
  pm::Json cats;
  const fs::path cf = dir / "categories.json";
  if (fs::exists(cf, ec)) {
    std::string text, perr;
    if (!read_file(cf, text, &err)) return false;
    if (!pm::Json::parse(text.data(), text.size(), cats, perr)) { err = "categories.json: JSON no válido: " + perr; return false; }
  }
  out.set("categories", std::move(cats));
  pm::Json recipes = pm::Json::array(), entries = pm::Json::array();
  if (!collect(dir, "recipes", recipes, err)) return false;
  if (!collect(dir, "entries", entries, err)) return false;
  out.set("recipes", std::move(recipes));
  out.set("entries", std::move(entries));
  return true;
}

static bool looks_like_catalog(const fs::path& p) {
  std::error_code ec;
  return fs::is_directory(p / "recipes", ec) && fs::is_directory(p / "entries", ec);
}
fs::path default_catalog_dir() {
  if (const char* env = std::getenv("PIXMOTOR_CATALOG")) {
    if (*env && looks_like_catalog(u8(env))) return u8(env);
  }
  const fs::path exe = u8(plat::exe_dir());
  const fs::path cands[] = {exe / "catalog", exe.parent_path() / "Resources" / "catalog", exe.parent_path() / "catalog"};
  for (const fs::path& c : cands) if (looks_like_catalog(c)) return c;
  fs::path p = exe;
  for (int i = 0; i < 6 && !p.empty(); i++, p = p.parent_path()) {  // ejecución desde el árbol de compilación
    if (looks_like_catalog(p / "catalog")) return p / "catalog";
    if (p == p.root_path()) break;
  }
  return fs::path();
}
}  // namespace studio
