// © 2026 Byleem Codex.
#include "export_job.hpp"
#include <algorithm>
#include <chrono>
#include <map>
#include "pixmotor.h"
#include "util.hpp"

namespace studio {

namespace {
struct Buf {
  pm_buffer b{nullptr, 0};
  ~Buf() { pm_buffer_free(&b); }
  std::string str() const { return b.data ? std::string(reinterpret_cast<const char*>(b.data), b.size) : std::string(); }
};
struct CatHolder {
  pm_catalog* c = nullptr;
  ~CatHolder() { if (c) pm_catalog_free(c); }
};
struct ModelHolder { pm_model* m = nullptr; ~ModelHolder() { if (m) pm_model_free(m); } };
struct RendHolder { pm_renderer* r = nullptr; ~RendHolder() { if (r) pm_renderer_free(r); } };

std::string last_err() {
  const char* e = pm_last_error();
  return e && *e ? e : "error del motor";
}

// Carga el paquete en un catálogo propio de este hilo (RecipeSet tiene cachés mutables: no es compartible entre hilos).
bool load_catalog(const pm::Json& bundle, CatHolder& h) {
  if (pm_catalog_create(&h.c) != PM_OK) return false;
  const pm::Json* cats = bundle.find("categories");
  if (cats && !cats->is_null()) pm_catalog_load_json(h.c, "categories", cats->dump().c_str(), "categories.json", "");
  auto add = [&](const char* kind) {
    const pm::Json* l = bundle.find(kind);
    if (!l) return;
    for (const pm::Json& it : l->items()) {
      const std::string src = it.get_str("source", "(catálogo)"), cat = it.get_str("category", "");
      pm_catalog_load_json(h.c, kind, it.get("data").dump().c_str(), src.c_str(), cat.c_str());
    }
  };
  add("recipes");
  add("entries");
  return true;
}

struct Job {
  size_t item;
  int variant;
  int size;
};
struct JobOut {
  bool ok = false;
  std::string error;
  pm::Json record;
  int files = 0;
  std::string label;
};

pm::Json make_record(const std::string& name, const ExportItem& it, const std::string& label, const std::string& cat, bool seeded,
                     uint64_t seed, int size, int dirs, const std::string& dir, const std::string& res) {
  pm::Json r = pm::Json::object();
  r.set("id", name);
  r.set("entry", it.id);
  r.set("label_es", label);
  r.set("category", cat);
  if (seeded) r.set("seed", pm::Json::uint(seed)); else r.set("seed", pm::Json());
  r.set("size", size);
  r.set("dirs", dirs);
  r.set("dir", dir);
  r.set("sheet", dir + "/" + name + "_sheet.png");
  r.set("json", dir + "/" + name + ".json");
  r.set("tres", dir + "/" + name + ".tres");
  r.set("res_tres", res + dir + "/" + name + ".tres");
  r.set("res_sheet", res + dir + "/" + name + "_sheet.png");
  return r;
}
}  // namespace

std::string normalize_res_prefix(const std::string& in) {
  std::string r;
  size_t a = 0, b = in.size();
  while (a < b && (in[a] == ' ' || in[a] == '\t')) a++;
  while (b > a && (in[b - 1] == ' ' || in[b - 1] == '\t')) b--;
  r = in.substr(a, b - a);
  for (char& c : r) if (c == '\\') c = '/';
  if (r.compare(0, 6, "res://") != 0) {
    size_t k = 0;
    while (k < r.size() && r[k] == '/') k++;
    r = "res://" + r.substr(k);
  }
  if (r.empty() || r.back() != '/') r += '/';
  return r;
}

Exporter::~Exporter() {
  cancel_ = true;
  join();
}
void Exporter::join() { if (sup_.joinable()) sup_.join(); }

std::string Exporter::start(ExportRequest req, Progress progress, Done done, int* total) {
  if (running_) return "Ya hay una exportación en curso.";
  join();
  if (req.out_dir.empty()) return "Falta la carpeta de salida.";
  if (!req.bundle) return "No hay catálogo cargado.";
  if (req.items.empty()) return "No hay entradas que exportar.";
  if (req.sizes.empty()) return "Elige al menos un tamaño.";
  for (int s : req.sizes) if (s != 16 && s != 32 && s != 64) return "Tamaño no admitido: " + std::to_string(s);
  if (req.dirs != 1 && req.dirs != 4 && req.dirs != 8) return "Direcciones no válidas (1, 4 u 8).";
  if (req.variants < 0 || req.variants > 64) return "Variantes fuera de rango (0 a 64).";
  std::error_code ec;
  fs::create_directories(u8(req.out_dir), ec);
  if (ec || !fs::is_directory(u8(req.out_dir))) return "No se pudo crear/usar la carpeta de salida: " + req.out_dir;
  // comprobar que se puede escribir
  const fs::path probe = u8(req.out_dir) / ".pixmotor-escritura";
  std::string werr;
  if (!write_text_file(probe, "ok", &werr)) return "La carpeta de salida no es escribible: " + werr;
  fs::remove(probe, ec);
  const int n = (int)(req.items.size() * req.sizes.size() * (size_t)(1 + req.variants));
  *total = n;
  cancel_ = false;
  running_ = true;
  sup_ = std::thread([this, req = std::move(req), n, progress, done]() mutable { run(std::move(req), n, progress, done); });
  return "";
}

void Exporter::run(ExportRequest req, int total, Progress progress, Done done) {
  const auto t0 = std::chrono::steady_clock::now();
  ExportResult res;
  res.out_dir = req.out_dir;
  req.res_prefix = normalize_res_prefix(req.res_prefix);
  const fs::path out = u8(req.out_dir);

  // etiquetas y categorías de las entradas (con un catálogo temporal de este hilo)
  std::map<std::string, std::pair<std::string, std::string>> meta;   // id -> {label, category}
  {
    CatHolder ch;
    if (load_catalog(*req.bundle, ch)) {
      Buf b;
      if (pm_catalog_list_entries(ch.c, "", 1, &b.b) == PM_OK) {
        pm::Json lst;
        std::string perr;
        const std::string s = b.str();
        if (pm::Json::parse(s.data(), s.size(), lst, perr))
          for (const pm::Json& e : lst.items()) meta[e.get_str("id", "")] = {e.get_str("label_es", ""), e.get_str("category", "")};
      }
    }
  }

  std::vector<Job> jobs;
  for (size_t i = 0; i < req.items.size(); i++)
    for (int v = 0; v <= req.variants; v++)
      for (int s : req.sizes) jobs.push_back({i, v, s});
  std::vector<JobOut> outs(jobs.size());
  std::atomic<size_t> next{0};
  std::atomic<int> finished{0};
  std::mutex mu;

  auto worker = [&]() {
    CatHolder ch;
    if (!load_catalog(*req.bundle, ch)) return;
    for (;;) {
      if (cancel_) break;
      const size_t ji = next++;
      if (ji >= jobs.size()) break;
      const Job& j = jobs[ji];
      const ExportItem& it = req.items[j.item];
      JobOut& jo = outs[ji];
      const std::string name = safe_seg(it.id) + (j.variant ? "_v" + std::to_string(j.variant) : "");
      jo.label = name + " (" + std::to_string(j.size) + " px)";
      const auto mi = meta.find(it.id);
      const std::string label = mi != meta.end() ? mi->second.first : it.id;
      const std::string cat = mi != meta.end() ? mi->second.second : "";
      const bool seeded = j.variant ? true : it.has_seed;
      const uint64_t seed = j.variant ? (uint64_t)j.variant : it.seed;
      const std::string ov = j.variant ? "{}" : it.overrides;
      const std::string dir = std::to_string(j.size) + "px/" + safe_cat(cat) + "/" + name;
      auto fail = [&](const std::string& m) { jo.ok = false; jo.error = jo.label + ": " + m; };
      do {
        ModelHolder mh;
        if (pm_catalog_build_model(ch.c, it.id.c_str(), ov.c_str(), seeded ? 1 : 0, seed, j.size, &mh.m) != PM_OK) { fail(last_err()); break; }
        const std::string opts = "{\"preset\":\"paradice\",\"dirs\":" + std::to_string(req.dirs) + ",\"size\":" + std::to_string(j.size) +
                                 ",\"view\":\"" + req.view + "\",\"jobs\":1}";
        RendHolder rh;
        if (pm_renderer_create(mh.m, opts.c_str(), &rh.r) != PM_OK) { fail(last_err()); break; }
        int32_t w = 0, h = 0;
        if (pm_sheet_size(rh.r, -1, &w, &h) != PM_OK) { fail(last_err()); break; }
        std::vector<uint8_t> px((size_t)w * (size_t)h * 4);
        if (pm_render_sheet(rh.r, -1, px.data(), px.size()) != PM_OK) { fail(last_err()); break; }
        Buf png, meta_json, tres;
        if (pm_encode_png(px.data(), w, h, &png.b) != PM_OK) { fail(last_err()); break; }
        if (pm_export_metadata_json(rh.r, name.c_str(), &meta_json.b) != PM_OK) { fail(last_err()); break; }
        if (pm_export_godot_tres(rh.r, name.c_str(), (req.res_prefix + dir + "/").c_str(), &tres.b) != PM_OK) { fail(last_err()); break; }
        const fs::path d = out / u8(dir);
        std::error_code ec;
        fs::create_directories(d, ec);
        if (ec) { fail("no se pudo crear la carpeta " + to_u8(d)); break; }
        std::string werr;
        if (!write_file(d / u8(name + "_sheet.png"), png.b.data, png.b.size, &werr) || !write_file(d / u8(name + ".json"), meta_json.b.data, meta_json.b.size, &werr) ||
            !write_file(d / u8(name + ".tres"), tres.b.data, tres.b.size, &werr)) { fail(werr); break; }
        jo.files = 3;
        pm::Json rec = make_record(name, it, label, cat, seeded, seed, j.size, req.dirs, dir, req.res_prefix);
        if (req.icon) {
          const std::string iopts = "{\"preset\":\"icon\",\"size\":" + std::to_string(j.size) + ",\"jobs\":1}";
          RendHolder ir;
          if (pm_renderer_create(mh.m, iopts.c_str(), &ir.r) != PM_OK) { fail(last_err()); break; }
          int32_t iw = 0, ih = 0;
          pm_renderer_frame_size(ir.r, &iw, &ih);
          int32_t ci = pm_renderer_find_clip(ir.r, "idle");
          if (ci < 0) ci = 0;
          std::vector<uint8_t> ipx((size_t)iw * (size_t)ih * 4);
          Buf ip;
          if (pm_render_frame(ir.r, ci, 0, 0, ipx.data(), ipx.size()) != PM_OK || pm_encode_png(ipx.data(), iw, ih, &ip.b) != PM_OK) { fail(last_err()); break; }
          if (!write_file(d / u8(name + "_icon.png"), ip.b.data, ip.b.size, &werr)) { fail(werr); break; }
          rec.set("icon", dir + "/" + name + "_icon.png");
          jo.files++;
        }
        jo.record = std::move(rec);
        jo.ok = true;
      } while (false);
      const int d = ++finished;
      if (progress) { std::lock_guard<std::mutex> lk(mu); progress(d, total, jo.label); }
    }
  };

  unsigned hw = std::thread::hardware_concurrency();
  if (hw == 0) hw = 2;
  const size_t nthreads = std::max<size_t>(1, std::min<size_t>({(size_t)hw, jobs.size(), 16}));
  std::vector<std::thread> pool;
  for (size_t i = 1; i < nthreads; i++) pool.emplace_back(worker);
  worker();
  for (auto& t : pool) t.join();

  pm::Json items = pm::Json::array();
  for (const JobOut& o : outs) {
    if (o.ok) { items.push(o.record); res.count++; res.files += o.files; }
    else if (!o.error.empty()) res.errors.push_back(o.error);
  }
  res.canceled = cancel_ && (size_t)finished.load() < jobs.size();
  if (res.count > 0) {
    pm::Json doc = pm::Json::object();
    doc.set("generator", "Pixmotor Studio");
    doc.set("version", pm_version());
    doc.set("res_prefix", req.res_prefix);
    pm::Json sizes = pm::Json::array();
    for (int s : req.sizes) sizes.push(s);
    doc.set("sizes", sizes);
    doc.set("dirs", req.dirs);
    doc.set("view", req.view);
    doc.set("variants", req.variants);
    doc.set("count", res.count);
    doc.set("items", items);
    std::string werr;
    if (write_text_file(out / "index.json", doc.dump(1) + "\n", &werr)) res.files++;
    else res.errors.push_back("index.json: " + werr);
  }
  res.seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - t0).count();
  running_ = false;
  if (done) done(res);
}
}  // namespace studio
