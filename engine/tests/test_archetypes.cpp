// © 2026 Byleem Codex.
// Constructores de arquetipos: coinciden con los assets exportados por Python y con las huellas numéricas.
#include <cmath>
#include "archetypes.hpp"
#include "asset.hpp"
#include "renderer.hpp"
#include "session.hpp"
#include "testutil.hpp"

using namespace pm;

static bool num_equal(const Json& a, const Json& b, std::string& where, const std::string& path) {
  if (a.is_num() && b.is_num()) {
    if (a.num() != b.num()) { where = path + ": " + a.dump() + " != " + b.dump(); return false; }
    return true;
  }
  if (a.type() != b.type()) { where = path + ": tipos distintos"; return false; }
  if (a.is_string()) { if (a.str() != b.str()) { where = path + ": " + a.str() + " != " + b.str(); return false; } return true; }
  if (a.is_bool()) return a.as_bool() == b.as_bool();
  if (a.is_array()) {
    if (a.size() != b.size()) { where = path + ": longitud"; return false; }
    for (size_t i = 0; i < a.size(); i++) if (!num_equal(a.at(i), b.at(i), where, path + "[" + std::to_string(i) + "]")) return false;
    return true;
  }
  if (a.is_object()) {
    if (a.size() != b.size()) { where = path + ": nº de claves"; return false; }
    for (size_t i = 0; i < a.size(); i++) {
      if (a.members()[i].first != b.members()[i].first) { where = path + ": orden de claves " + a.members()[i].first; return false; }
      if (!num_equal(a.members()[i].second, b.members()[i].second, where, path + "." + a.members()[i].first)) return false;
    }
    return true;
  }
  return true;
}

struct Fp { double n = 0, s = 0, sum = 0, len = 0; };
static void walk(const Json& o, Fp& f) {
  if (o.is_bool() || o.is_null()) return;
  if (o.is_num()) { f.n++; f.sum += o.num(); }
  else if (o.is_string()) { f.s++; f.len += (double)o.str().size(); }
  else if (o.is_object()) for (const auto& m : o.members()) { f.s++; f.len += (double)m.first.size(); walk(m.second, f); }
  else if (o.is_array()) for (const Json& v : o.items()) walk(v, f);
}

int main() {
  // 1) defaults == assets/*.json de la referencia (orden de claves incluido)
  for (const std::string& n : archetype_names()) {
    if (n == "persona" || n == "cow" || n == "calf" || n == "swine" || n == "sheep" || n == "goat") continue;   // arquetipos propios de C++ (sin referencia Python)
    if (n == "rabbit" || n == "chicken" || n == "duck" || n == "horse") continue;   // corral (sin referencia Python)
    if (n == "persona" || n == "cow") continue;   // arquetipos propios de C++ (sin referencia Python)
    if (n == "persona" || n == "cow" || n == "fish") continue;   // arquetipos propios de C++ (sin referencia Python)
    Json want = read_json(std::string(PM_ASSETS_DIR) + "/" + n + ".json");
    Json got = archetype_build(n, Json::object());
    std::string where;
    CHECK_MSG(num_equal(got, want, where, n), where);
    // el asset debe cargarse
    std::shared_ptr<Asset> a = build_asset(got);
    CHECK(a->parts.size() == want.get("parts").size());
  }
  // 2) huellas numéricas de assets muestreados (idénticas bit a bit a la referencia)
  Json e = read_json(std::string(PM_DATA_DIR) + "/prng_extended.json");
  int n = 0;
  for (const auto& am : e.get("fingerprints").members()) {
    for (const auto& sm : am.second.members()) {
      uint64_t seed = std::strtoull(sm.first.c_str(), nullptr, 10);
      Json asset = archetype_build(am.first, archetype_sample(am.first, seed));
      Fp f;
      walk(asset, f);
      const Json& w = sm.second;
      bool ok = (double)w.at(0).as_int() == f.n && (double)w.at(1).as_int() == f.s &&
                std::strtod(w.at(2).str().c_str(), nullptr) == f.sum && (double)w.at(3).as_int() == f.len &&
                (size_t)w.at(4).as_int() == asset.get("parts").size() && (size_t)w.at(5).as_int() == asset.get("bones").size() &&
                (size_t)w.at(6).as_int() == asset.get("materials").size();
      CHECK_MSG(ok, "huella " + am.first + " semilla " + sm.first);
      n++;
    }
  }
  std::printf("  %d huellas de assets comprobadas\n", n);
  // 2b) extremos: cada parámetro en mín/máx/fuera de rango y cada opción de enum (clamp idéntico a la referencia)
  int nx = 0;
  for (const auto& am : e.get("extremes").members()) {
    for (const Json& it : am.second.items()) {
      Json params = Json::object();
      params.set(it.at(0).str(), it.at(1));
      Json asset = archetype_build(am.first, params);
      Fp f;
      walk(asset, f);
      const Json& w = it.at(2);
      bool ok = (double)w.at(0).as_int() == f.n && (double)w.at(1).as_int() == f.s &&
                std::strtod(w.at(2).str().c_str(), nullptr) == f.sum && (double)w.at(3).as_int() == f.len &&
                (size_t)w.at(4).as_int() == asset.get("parts").size() && (size_t)w.at(5).as_int() == asset.get("bones").size() &&
                (size_t)w.at(6).as_int() == asset.get("materials").size();
      CHECK_MSG(ok, "extremo " + am.first + " " + it.at(0).str());
      build_asset(asset);
      nx++;
    }
  }
  std::printf("  %d huellas de extremos de parámetros comprobadas\n", nx);
  // 2c) normalización: clamp, enum inválido -> defecto, claves desconocidas ignoradas
  {
    Json q = Json::object();
    q.set("height", 99.0); q.set("legs", -3); q.set("hat", "sombrero_loco"); q.set("backpack", true); q.set("nada", 1);
    Json n = archetype_normalize("humanoid", q);
    CHECK(n.get("height").num() == 1.25 && n.get("legs").num() == 0.7 && n.get("hat").str() == "none");
    CHECK(n.get("backpack").as_bool() && !n.has("nada"));
    Json t = Json::object();
    t.set("blobs", 17);
    CHECK(archetype_normalize("tree", t).get("blobs").as_int() == 5);
  }
  // 2d) ganado: medidas reales (modelo en metros), razas, buey y animaciones
  {
    auto build = [](const char* kind, const char* breed) {
      Json q = Json::object();
      q.set("kind", kind); q.set("breed", breed);
      return build_asset(archetype_build("cow", q));
    };
    auto part_top = [](const Asset& a, const char* name) {
      Asset one = Asset(a.data);
      std::vector<Part> keep;
      for (const Part& p : one.parts) if (p.name == name) keep.push_back(p);
      one.parts = keep;
      return asset_bounds(one, nullptr).hi[1];
    };
    auto cow = build("cow", "holstein"), ox = build("ox", "brown");
    const Bounds3 b = asset_bounds(*cow, nullptr);
    const double w = part_top(*cow, "withers"), wo = part_top(*ox, "withers"), len = b.hi[2] - b.lo[2];
    std::printf("  vaca: cruz %.2f m, alto %.2f, morro-ancas %.2f, ancho %.2f; buey cruz %.2f m\n", w, b.hi[1], len,
                b.hi[0] - b.lo[0], wo);
    CHECK(w > 1.34 && w < 1.46);
    CHECK(wo > 1.50 && wo < 1.62);
    CHECK(len > 2.2 && len < 2.75);
    CHECK(cow->parts.size() > 40);
    bool udder = false, udder_ox = false;
    for (const Part& p : cow->parts) udder |= p.name == "udder";
    for (const Part& p : ox->parts) udder_ox |= p.name == "udder";
    CHECK(udder && !udder_ox);
    for (const char* breed : {"holstein", "jersey", "hereford", "angus", "brown"}) build("cow", breed);
    std::shared_ptr<Asset> a = asset_from_archetype("cow", false, 0, Json::object());
    SessionOptions o;
    o.preset = "paradice";
    o.anims = {"idle", "walk", "graze", "pull", "rest"};
    Session s(a, false, 0, o);
    CHECK(s.clip_count() == 5);
  }
  // 3) errores: arquetipo inexistente
  bool threw = false;
  try { archetype_build("dragon", Json::object()); } catch (const Error& er) { threw = er.code == E_ARCH; }
  CHECK(threw);
  return finish("test_archetypes");
}
