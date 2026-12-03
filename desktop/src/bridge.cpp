// © 2026 Byleem Codex.
#include "bridge.hpp"
#include <algorithm>
#include <atomic>
#include <cstdlib>
#include <cstring>
#include <chrono>
#include <functional>
#include <map>
#include <memory>
#include <mutex>
#include <thread>
#include "catalog_bundle.hpp"
#include "export_job.hpp"
#include "json.hpp"
#include "pixmotor.h"
#include "platform.hpp"
#include "util.hpp"

namespace studio {
using pm::Json;

namespace {
struct Ctx;
using Handler = Json (*)(Ctx&, const Json& args);
struct Binding { Ctx* ctx; Handler fn; };

struct Ctx {
  webview_t w = nullptr;
  BridgeOptions opt;
  Exporter exporter;
  std::mutex mu;
  std::shared_ptr<const Json> bundle;
  std::string bundle_dir;
  fs::path selftest_dir;
  int exit_code = 0;
  std::vector<std::unique_ptr<Binding>> bindings;
  std::atomic<long long> last_progress_ms{0};
};

Json err(const std::string& m) { Json o = Json::object(); o.set("ok", false); o.set("error", m); return o; }
Json ok() { Json o = Json::object(); o.set("ok", true); return o; }
std::string arg_str(const Json& a, size_t i) { return (a.is_array() && i < a.size() && a.at(i).is_string()) ? a.at(i).str() : std::string(); }

fs::path g_selftest_root;   // en la autoprueba todo (personajes, ajustes) va a una carpeta temporal
fs::path chars_dir() { return g_selftest_root.empty() ? u8(plat::documents_dir()) / "Pixmotor Studio" / "Personajes" : g_selftest_root / "personajes"; }
fs::path settings_path() { return (g_selftest_root.empty() ? u8(plat::config_dir()) : g_selftest_root) / "ajustes.json"; }

long long now_ms() { return std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now().time_since_epoch()).count(); }

// Envía un evento a la interfaz (hilo de la interfaz vía webview_dispatch).
void emit(Ctx& c, const Json& evt) {
  auto* js = new std::string("window.__pxEvent && window.__pxEvent(" + evt.dump() + ");");
  struct Pack { webview_t w; std::string* s; };
  auto* p = new Pack{c.w, js};
  webview_dispatch(c.w, [](webview_t w, void* arg) {
    auto* pk = static_cast<Pack*>(arg);
    webview_eval(w, pk->s->c_str());
    delete pk->s;
    delete pk;
    (void)w;
  }, p);
}

// ------------------------------------------------------------------ handlers
Json h_info(Ctx& c, const Json&) {
  Json o = ok();
  o.set("app", "Pixmotor Studio");
  o.set("version", PIXMOTOR_STUDIO_VERSION);
  o.set("engine", pm_version());
  o.set("platform", plat::platform_name());
  o.set("selftest", c.opt.selftest);
  o.set("selftestDir", to_u8(c.selftest_dir / "salida"));
  o.set("selftestProject", to_u8(c.selftest_dir / "proyecto" / "sprites" / "generado"));
  if (const char* v = std::getenv("PIXMOTOR_START_VIEW")) o.set("startView", v);   // diagnóstico/capturas
  if (const char* v = std::getenv("PIXMOTOR_START_ENTRY")) o.set("startEntry", v);
  o.set("threads", (int)std::thread::hardware_concurrency());
  o.set("charsDir", to_u8(chars_dir()));
  o.set("catalogDir", to_u8(default_catalog_dir()));
  return o;
}

Json h_settings_get(Ctx&, const Json&) {
  Json o = ok();
  Json s = Json::object();
  std::string text;
  if (read_file(settings_path(), text)) {
    Json j;
    std::string e;
    if (Json::parse(text.data(), text.size(), j, e) && j.is_object()) s = j;
  }
  o.set("settings", s);
  return o;
}
Json h_settings_set(Ctx&, const Json& a) {
  if (!a.is_array() || a.size() < 1 || !a.at(0).is_object()) return err("Ajustes no válidos.");
  std::error_code ec;
  fs::create_directories(settings_path().parent_path(), ec);
  std::string e;
  if (!write_text_file(settings_path(), a.at(0).dump(1) + "\n", &e)) return err(e);
  return ok();
}

Json h_catalog_load(Ctx& c, const Json& a) {
  std::string dir = arg_str(a, 0);
  fs::path p = dir.empty() ? default_catalog_dir() : u8(dir);
  if (p.empty()) return err("No se encontró la carpeta del catálogo (junto al programa debería haber una carpeta «catalog»).");
  auto b = std::make_shared<Json>();
  std::string e;
  if (!read_catalog_bundle(p, *b, e)) return err(e);
  Json o = ok();
  o.set("dir", to_u8(p));
  o.set("bundle", *b);
  std::lock_guard<std::mutex> lk(c.mu);
  c.bundle = b;
  c.bundle_dir = to_u8(p);
  return o;
}

Json h_pick_folder(Ctx& c, const Json& a) {
  const std::string p = plat::pick_folder(webview_get_window(c.w), arg_str(a, 0), arg_str(a, 1));
  Json o = ok();
  o.set("path", p);
  return o;
}

Json h_open_text(Ctx& c, const Json& a) {
  const std::string p = plat::pick_open_file(webview_get_window(c.w), arg_str(a, 0), "", {{"Personajes (JSON)", "*.json"}});
  Json o = ok();
  o.set("path", p);
  if (p.empty()) return o;
  std::string text, e;
  std::error_code ec;
  if (fs::file_size(u8(p), ec) > 8u * 1024 * 1024) return err("El archivo es demasiado grande.");
  if (!read_file(u8(p), text, &e)) return err(e);
  o.set("name", to_u8(u8(p).filename()));
  o.set("text", text);
  return o;
}

Json h_save_file(Ctx& c, const Json& a) {
  const std::string name = arg_str(a, 0), b64 = arg_str(a, 1);
  if (name.empty()) return err("Falta el nombre del archivo.");
  std::string ext;
  const size_t dot = name.find_last_of('.');
  if (dot != std::string::npos) ext = name.substr(dot);
  plat::Filters f;
  if (ext == ".zip") f = {{"Archivo ZIP", "*.zip"}};
  else if (ext == ".json") f = {{"JSON", "*.json"}};
  else if (ext == ".png") f = {{"Imagen PNG", "*.png"}};
  std::string p = plat::pick_save_file(webview_get_window(c.w), "Guardar", name, f);
  Json o = ok();
  o.set("path", p);
  if (p.empty()) return o;
  if (!ext.empty() && u8(p).extension().empty()) p += ext;
  const std::string data = base64_decode(b64);
  std::string e;
  if (!write_file(u8(p), data.data(), data.size(), &e)) return err(e);
  o.set("path", p);
  return o;
}

// Nombre de archivo de un personaje: conserva letras Unicode, quita lo que los sistemas de archivos prohíben.
std::string char_file_stem(const std::string& name, const std::string& id) {
  std::string s;
  for (unsigned char ch : name) {
    if (ch < 32 || ch == '<' || ch == '>' || ch == ':' || ch == '"' || ch == '/' || ch == '\\' || ch == '|' || ch == '?' || ch == '*') s.push_back('_');
    else s.push_back((char)ch);
  }
  while (!s.empty() && (s.back() == ' ' || s.back() == '.')) s.pop_back();
  while (!s.empty() && s.front() == ' ') s.erase(s.begin());
  if (s.size() > 60) { s.resize(60); while (!s.empty() && ((unsigned char)s.back() & 0xC0) == 0x80) s.pop_back(); }
  if (s.empty()) s = "personaje";
  return s + "_" + safe_seg(id);
}
bool stem_has_id(const std::string& stem, const std::string& id) {
  const std::string sid = safe_seg(id);
  return stem == sid || (stem.size() > sid.size() && stem.compare(stem.size() - sid.size() - 1, std::string::npos, "_" + sid) == 0);
}

Json h_chars_list(Ctx&, const Json&) {
  Json items = Json::array();
  std::vector<std::pair<double, Json>> v;
  std::error_code ec;
  const fs::path dir = chars_dir();
  if (fs::is_directory(dir, ec)) {
    for (fs::directory_iterator it(dir, ec), end; it != end; it.increment(ec)) {
      if (ec) break;
      if (!it->is_regular_file(ec) || it->path().extension() != ".json") continue;
      std::string text, e;
      if (!read_file(it->path(), text, &e)) continue;
      Json j;
      if (!Json::parse(text.data(), text.size(), j, e) || !j.is_object() || !j.has("archetype") || !j.has("params")) continue;
      const std::string stem = to_u8(it->path().stem());
      if (!j.has("id")) j.set("id", stem);
      if (!j.has("name")) j.set("name", stem);
      double ts = j.has("ts") && j.get("ts").is_num() ? j.get("ts").num() : 0;
      v.push_back({ts, std::move(j)});
    }
  }
  std::stable_sort(v.begin(), v.end(), [](const auto& x, const auto& y) { return x.first > y.first; });
  for (auto& p : v) items.push(std::move(p.second));
  Json o = ok();
  o.set("dir", to_u8(dir));
  o.set("items", items);
  return o;
}
Json h_chars_save(Ctx&, const Json& a) {
  if (!a.is_array() || a.size() < 1 || !a.at(0).is_object()) return err("Personaje no válido.");
  const Json& it = a.at(0);
  const std::string id = it.get_str("id", ""), name = it.get_str("name", "personaje");
  if (id.empty()) return err("Falta el identificador del personaje.");
  std::error_code ec;
  const fs::path dir = chars_dir();
  fs::create_directories(dir, ec);
  for (fs::directory_iterator d(dir, ec), end; d != end; d.increment(ec)) {   // renombrar: quitar la versión anterior
    if (ec) break;
    if (d->path().extension() == ".json" && stem_has_id(to_u8(d->path().stem()), id)) fs::remove(d->path(), ec);
  }
  const fs::path file = dir / u8(char_file_stem(name, id) + ".json");
  std::string e;
  if (!write_text_file(file, it.dump(1) + "\n", &e)) return err(e);
  Json o = ok();
  o.set("path", to_u8(file));
  return o;
}
Json h_chars_delete(Ctx&, const Json& a) {
  const std::string id = arg_str(a, 0);
  if (id.empty()) return err("Falta el identificador.");
  std::error_code ec;
  const fs::path dir = chars_dir();
  if (fs::is_directory(dir, ec))
    for (fs::directory_iterator d(dir, ec), end; d != end; d.increment(ec)) {
      if (ec) break;
      if (d->path().extension() == ".json" && stem_has_id(to_u8(d->path().stem()), id)) fs::remove(d->path(), ec);
    }
  return ok();
}

Json h_open_folder(Ctx&, const Json& a) {
  std::string p = arg_str(a, 0);
  std::error_code ec;
  if (p == "chars") { fs::create_directories(chars_dir(), ec); p = to_u8(chars_dir()); }
  if (p.empty() || !fs::is_directory(u8(p), ec)) return err("La carpeta no existe: " + p);
  if (!plat::open_folder(p)) return err("No se pudo abrir el explorador de archivos.");
  return ok();
}

Json h_godot_hint(Ctx&, const Json& a) {
  const fs::path p = u8(arg_str(a, 0));
  std::error_code ec;
  Json o = ok();
  o.set("project", "");
  o.set("res", "");
  for (fs::path q = p; !q.empty(); q = q.parent_path()) {
    if (fs::exists(q / "project.godot", ec)) {
      std::string rel = to_u8(fs::relative(p, q, ec));
      for (char& ch : rel) if (ch == '\\') ch = '/';
      if (rel == ".") rel.clear();
      o.set("project", to_u8(q));
      o.set("res", normalize_res_prefix(rel));
      break;
    }
    if (q == q.root_path() || q == q.parent_path()) break;
  }
  return o;
}

Json h_export_start(Ctx& c, const Json& a) {
  if (!a.is_array() || a.size() < 1 || !a.at(0).is_object()) return err("Petición no válida.");
  const Json& r = a.at(0);
  ExportRequest req;
  req.out_dir = r.get_str("outDir", "");
  // catálogo: el último cargado con esa carpeta, o se lee de nuevo
  const std::string cdir = r.get_str("catalogDir", "");
  {
    std::lock_guard<std::mutex> lk(c.mu);
    if (c.bundle && (cdir.empty() || cdir == c.bundle_dir)) req.bundle = c.bundle;
  }
  if (!req.bundle) {
    fs::path p = cdir.empty() ? default_catalog_dir() : u8(cdir);
    auto b = std::make_shared<Json>();
    std::string e;
    if (p.empty() || !read_catalog_bundle(p, *b, e)) return err(e.empty() ? "No se encontró el catálogo." : e);
    req.bundle = b;
  }
  const Json* items = r.find("items");
  if (!items || !items->is_array()) return err("Faltan las entradas.");
  for (const Json& it : items->items()) {
    if (!it.is_object() || it.get_str("id", "").empty()) return err("Entrada no válida.");
    ExportItem e;
    e.id = it.get_str("id", "");
    const Json* sd = it.find("seed");
    if (sd && sd->is_num()) { e.has_seed = true; e.seed = (uint64_t)std::max<int64_t>(0, sd->as_int()); }
    const Json* ov = it.find("overrides");
    if (ov && ov->is_object()) e.overrides = ov->dump();
    req.items.push_back(std::move(e));
  }
  if (const Json* s = r.find("sizes")) for (const Json& x : s->items()) if (x.is_num()) req.sizes.push_back((int)x.as_int());
  req.dirs = (int)r.get_num("dirs", 8);
  const std::string view = r.get_str("view", "rpg34");
  req.view = (view == "side" || view == "iso" || view == "top") ? view : "rpg34";
  req.variants = (int)r.get_num("variants", 0);
  req.res_prefix = r.get_str("resPrefix", "res://");
  const Json* ic = r.find("icon");
  req.icon = ic && ic->as_bool();
  const std::string out_dir = req.out_dir;
  int total = 0;
  Ctx* cp = &c;
  const std::string e = c.exporter.start(
      std::move(req),
      [cp](int done, int total2, const std::string& cur) {
        const long long t = now_ms();
        const long long last = cp->last_progress_ms.load();
        if (done < total2 && t - last < 60) return;
        cp->last_progress_ms = t;
        Json ev = Json::object();
        ev.set("type", "export_progress");
        ev.set("done", done);
        ev.set("total", total2);
        ev.set("current", cur);
        emit(*cp, ev);
      },
      [cp, out_dir](const ExportResult& res) {
        Json ev = Json::object();
        ev.set("type", "export_done");
        ev.set("count", res.count);
        ev.set("files", res.files);
        ev.set("seconds", res.seconds);
        ev.set("canceled", res.canceled);
        ev.set("outDir", out_dir);
        Json errs = Json::array();
        for (const std::string& s : res.errors) errs.push(s);
        ev.set("errors", errs);
        log_line("exportación terminada: " + std::to_string(res.count) + " objetos, " + std::to_string(res.files) + " archivos, " + std::to_string(res.errors.size()) + " errores");
        emit(*cp, ev);
      },
      &total);
  if (!e.empty()) return err(e);
  Json o = ok();
  o.set("total", total);
  return o;
}
Json h_log(Ctx&, const Json& a) { log_line("[ui] " + arg_str(a, 0)); return ok(); }
Json h_export_cancel(Ctx& c, const Json&) { c.exporter.cancel(); return ok(); }

// ------------------------------------------------------------------ autoprueba
bool is_png(const fs::path& p) {
  std::string d;
  if (!read_file(p, d) || d.size() < 33) return false;
  return (unsigned char)d[0] == 0x89 && d.compare(1, 3, "PNG") == 0;
}
bool verify_selftest(const fs::path& dir, const Json& result, std::string& why) {
  if (!result.is_object() || !result.get("ok").as_bool()) {
    why = "la interfaz informó de un fallo: " + result.get_str("error", "(sin detalle)");
    return false;
  }
  std::string text, e;
  if (!read_file(dir / "index.json", text, &e)) { why = "falta index.json"; return false; }
  Json idx;
  if (!Json::parse(text.data(), text.size(), idx, e)) { why = "index.json no es JSON: " + e; return false; }
  const Json& items = idx.get("items");
  if (items.size() != 6) { why = "se esperaban 6 objetos en index.json y hay " + std::to_string(items.size()); return false; }
  int files = 0;
  for (const Json& it : items.items()) {
    const std::string sheet = it.get_str("sheet", ""), js = it.get_str("json", ""), tr = it.get_str("tres", ""), ic = it.get_str("icon", "");
    if (!is_png(dir / u8(sheet))) { why = "hoja PNG no válida: " + sheet; return false; }
    if (!is_png(dir / u8(ic))) { why = "icono PNG no válido: " + ic; return false; }
    std::string t;
    if (!read_file(dir / u8(tr), t) || t.rfind("[gd_resource", 0) != 0) { why = "tres no válido: " + tr; return false; }
    if (t.find("res://sprites/generado/") == std::string::npos) { why = "el .tres no usa el prefijo res:// pedido: " + tr; return false; }
    std::string m;
    Json mj;
    if (!read_file(dir / u8(js), m) || !Json::parse(m.data(), m.size(), mj, e)) { why = "json de metadatos no válido: " + js; return false; }
    if (mj.get("directions").size() != 4) { why = "se esperaban 4 direcciones en " + js; return false; }
    files += 4;
  }
  if (files != 24) { why = "recuento de archivos inesperado"; return false; }
  return true;
}
Json h_selftest_done(Ctx& c, const Json& a) {
  if (!c.opt.selftest) return err("No es una autoprueba.");
  std::string why;
  const Json res = a.is_array() && a.size() ? a.at(0) : Json();
  const bool good = verify_selftest(c.selftest_dir / "salida", res, why);
  if (res.is_object()) {
    const Json* st = res.find("steps");
    if (st) for (const Json& s : st->items()) log_line(std::string("  ") + (s.get("ok").as_bool() ? "ok   " : "FALLA ") + s.get_str("step", "") + " " + s.get_str("extra", ""));
  }
  if (good) log_line("AUTOPRUEBA CORRECTA: interfaz, catálogo, motor WASM y exportación nativa (6 objetos) verificados en " + to_u8(c.selftest_dir));
  else log_line("AUTOPRUEBA FALLIDA: " + why);
  c.exit_code = good ? 0 : 1;
  if (!c.opt.keep_selftest_files) { std::error_code ec; fs::remove_all(c.selftest_dir, ec); }
  webview_terminate(c.w);
  return ok();
}

struct Entry { const char* name; Handler fn; };
const Entry kHandlers[] = {
  {"px_info", h_info}, {"px_settings_get", h_settings_get}, {"px_settings_set", h_settings_set},
  {"px_catalog_load", h_catalog_load}, {"px_pick_folder", h_pick_folder}, {"px_open_text", h_open_text},
  {"px_save_file", h_save_file}, {"px_chars_list", h_chars_list}, {"px_chars_save", h_chars_save},
  {"px_chars_delete", h_chars_delete}, {"px_open_folder", h_open_folder}, {"px_godot_hint", h_godot_hint},
  {"px_export_start", h_export_start}, {"px_export_cancel", h_export_cancel}, {"px_log", h_log}, {"px_selftest_done", h_selftest_done},
};

void on_call(const char* seq, const char* req, void* arg) {
  auto* b = static_cast<Binding*>(arg);
  Json args, out;
  std::string e;
  if (!Json::parse(req, std::strlen(req), args, e)) out = err("Petición no válida: " + e);
  else {
    try { out = b->fn(*b->ctx, args); }
    catch (const std::exception& ex) { out = err(ex.what()); }
    catch (...) { out = err("Error interno."); }
  }
  webview_return(b->ctx->w, seq, 0, out.dump().c_str());
}
}  // namespace

void* bridge_create(webview_t w, const BridgeOptions& opt) {
  auto* c = new Ctx();
  c->w = w;
  c->opt = opt;
  if (opt.selftest) {
    std::error_code ec;
    c->selftest_dir = fs::temp_directory_path(ec) / ("pixmotor-studio-autoprueba-" + now_stamp().substr(0, 2) + std::to_string(now_ms() % 100000));
    fs::remove_all(c->selftest_dir, ec);
    fs::create_directories(c->selftest_dir, ec);
    g_selftest_root = c->selftest_dir / "datos";
    fs::create_directories(c->selftest_dir / "proyecto" / "sprites" / "generado", ec);
    write_text_file(c->selftest_dir / "proyecto" / "project.godot", "; Engine configuration file.\n");
  }
  for (const Entry& e : kHandlers) {
    c->bindings.emplace_back(new Binding{c, e.fn});
    webview_bind(w, e.name, on_call, c->bindings.back().get());
  }
  return c;
}
void bridge_destroy(void* ctx) {
  auto* c = static_cast<Ctx*>(ctx);
  if (c) { c->exporter.cancel(); c->exporter.join(); }
  delete c;
}
int bridge_exit_code(void* ctx) { return static_cast<Ctx*>(ctx)->exit_code; }
}  // namespace studio
