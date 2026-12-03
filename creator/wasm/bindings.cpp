// © 2026 Byleem Codex.
// Capa fina sobre la API C de pixmotor para JavaScript (Emscripten). No cambia el comportamiento del motor:
// agrupa modelo + renderer en "ranuras"  y deja los resultados en
// memorias internas que JS copia de inmediato. Ranuras: 0 = vista previa, 1 = exportación, 2 = vista del catálogo,
// 3 = miniaturas/variantes del catálogo. Las cadenas devueltas son válidas hasta la siguiente llamada.
#include <emscripten.h>
#include <cmath>
#include <string>
#include <vector>
#include "../../engine/include/pixmotor.h"
#include "../../engine/src/palette.hpp"

namespace {
struct Slot {
  pm_model* model = nullptr;
  pm_renderer* rend = nullptr;
  std::vector<uint8_t> frame;   // un frame RGBA
  std::vector<uint8_t> frames;  // todos los frames de un clip
  int w = 0, h = 0;
};
constexpr int kSlots = 4;
Slot g_slots[kSlots];
pm_catalog* g_cat = nullptr;
std::string g_str;
pm_buffer g_out = {nullptr, 0};
std::string g_err;

Slot* slot(int s) { return (s >= 0 && s < kSlots) ? &g_slots[s] : nullptr; }
int fail(const char* what) {
  const char* e = pm_last_error();
  g_err = std::string(what) + (e && *e ? std::string(": ") + e : "");
  return -1;
}
const char* keep(const pm_buffer& b) {
  g_str.assign(reinterpret_cast<const char*>(b.data), b.size);
  return g_str.c_str();
}
}  // namespace

extern "C" {

EMSCRIPTEN_KEEPALIVE const char* pmw_version(void) { return pm_version(); }
EMSCRIPTEN_KEEPALIVE const char* pmw_error(void) { return g_err.c_str(); }

// Esquema de parámetros (JSON) o "" si falla.
EMSCRIPTEN_KEEPALIVE const char* pmw_schema(const char* arch) {
  pm_buffer b = {nullptr, 0};
  if (pm_archetype_schema(arch, &b) != PM_OK) { fail("schema"); return ""; }
  keep(b);
  pm_buffer_free(&b);
  return g_str.c_str();
}

// Parámetros muestreados con la semilla (JSON) o "".
EMSCRIPTEN_KEEPALIVE const char* pmw_sample(const char* arch, double seed) {
  pm_buffer b = {nullptr, 0};
  if (pm_archetype_sample_json(arch, (uint64_t)seed, &b) != PM_OK) { fail("sample"); return ""; }
  keep(b);
  pm_buffer_free(&b);
  return g_str.c_str();
}

// Colores de una rampa ("#rrggbb,#rrggbb,...") o "" si no es una rampa.
EMSCRIPTEN_KEEPALIVE const char* pmw_ramp(const char* id) {
  g_str.clear();
  try {
    if (!pm::ramp_exists(id)) return "";
    for (const auto& c : pm::ramp_by_name(id)) {
      if (!g_str.empty()) g_str += ',';
      g_str += pm::hex_string(c);
    }
  } catch (...) { g_str.clear(); }
  return g_str.c_str();
}

// Instala modelo + renderer en la ranura (toma la propiedad del modelo). 0 = ok.
static int install(Slot* sl, pm_model* m, const char* opts_json) {
  pm_renderer* r = nullptr;
  if (pm_renderer_create(m, opts_json, &r) != PM_OK) { pm_model_free(m); return fail("renderer"); }
  if (sl->rend) pm_renderer_free(sl->rend);
  if (sl->model) pm_model_free(sl->model);
  sl->model = m;
  sl->rend = r;
  int32_t w = 0, h = 0;
  pm_renderer_frame_size(r, &w, &h);
  sl->w = w; sl->h = h;
  sl->frame.assign((size_t)w * h * 4, 0);
  return 0;
}

// Crea (o reemplaza) modelo + renderer de la ranura. 0 = ok.
EMSCRIPTEN_KEEPALIVE int pmw_open(int s, const char* arch, const char* params_json, const char* opts_json) {
  Slot* sl = slot(s);
  if (!sl) { g_err = "ranura inválida"; return -1; }
  pm_model* m = nullptr;
  if (pm_model_from_archetype(arch, 0, 0, params_json, &m) != PM_OK) return fail("modelo");
  return install(sl, m, opts_json);
}

// ---- catálogo (los JSON de recetas/entradas/categorías los carga JS; no hay sistema de archivos) ----
EMSCRIPTEN_KEEPALIVE int pmw_cat_reset(void) {
  if (g_cat) pm_catalog_free(g_cat);
  g_cat = nullptr;
  if (pm_catalog_create(&g_cat) != PM_OK) return fail("catálogo");
  return 0;
}
// kind = "recipes" | "entries" | "categories". default_category puede ser "".
EMSCRIPTEN_KEEPALIVE int pmw_cat_load(const char* kind, const char* json, const char* source, const char* default_category) {
  if (!g_cat) { g_err = "catálogo no creado"; return -1; }
  if (pm_catalog_load_json(g_cat, kind, json, source, default_category) != PM_OK) return fail("carga del catálogo");
  return 0;
}
static const char* cat_text(pm_status st, pm_buffer& b, const char* what) {
  if (st != PM_OK) { fail(what); return ""; }
  keep(b);
  pm_buffer_free(&b);
  return g_str.c_str();
}
EMSCRIPTEN_KEEPALIVE const char* pmw_cat_categories(void) {
  pm_buffer b = {nullptr, 0};
  return g_cat ? cat_text(pm_catalog_categories(g_cat, &b), b, "categorías") : "";
}
EMSCRIPTEN_KEEPALIVE const char* pmw_cat_list(const char* category, int recursive) {
  pm_buffer b = {nullptr, 0};
  return g_cat ? cat_text(pm_catalog_list_entries(g_cat, category, recursive, &b), b, "lista") : "";
}
EMSCRIPTEN_KEEPALIVE const char* pmw_cat_info(const char* id) {
  pm_buffer b = {nullptr, 0};
  return g_cat ? cat_text(pm_catalog_entry_info(g_cat, id, &b), b, "entrada") : "";
}
EMSCRIPTEN_KEEPALIVE const char* pmw_cat_schema(const char* id) {
  pm_buffer b = {nullptr, 0};
  return g_cat ? cat_text(pm_catalog_entry_schema(g_cat, id, &b), b, "esquema") : "";
}
EMSCRIPTEN_KEEPALIVE const char* pmw_cat_params(const char* id, const char* overrides, int has_seed, double seed) {
  pm_buffer b = {nullptr, 0};
  return g_cat ? cat_text(pm_catalog_entry_params(g_cat, id, overrides, has_seed, (uint64_t)seed, &b), b, "parámetros") : "";
}
EMSCRIPTEN_KEEPALIVE const char* pmw_cat_validate(void) {
  pm_buffer b = {nullptr, 0};
  return g_cat ? cat_text(pm_catalog_validate(g_cat, &b), b, "validación") : "";
}
// Modelo de una entrada (preset + semilla + overrides, px = tamaño de frame) + renderer en la ranura. 0 = ok.
EMSCRIPTEN_KEEPALIVE int pmw_cat_open(int s, const char* id, const char* overrides, int has_seed, double seed, int px,
                                      const char* opts_json) {
  Slot* sl = slot(s);
  if (!sl) { g_err = "ranura inválida"; return -1; }
  if (!g_cat) { g_err = "catálogo no cargado"; return -1; }
  pm_model* m = nullptr;
  if (pm_catalog_build_model(g_cat, id, overrides, has_seed, (uint64_t)seed, px, &m) != PM_OK) return fail("modelo del catálogo");
  return install(sl, m, opts_json);
}

EMSCRIPTEN_KEEPALIVE int pmw_frame_w(int s) { return slot(s) ? g_slots[s].w : 0; }
EMSCRIPTEN_KEEPALIVE int pmw_frame_h(int s) { return slot(s) ? g_slots[s].h : 0; }

// Clips y direcciones en JSON.
EMSCRIPTEN_KEEPALIVE const char* pmw_info(int s) {
  Slot* sl = slot(s);
  g_str.clear();
  if (!sl || !sl->rend) return "";
  char buf[256];
  g_str = "{\"w\":" + std::to_string(sl->w) + ",\"h\":" + std::to_string(sl->h) + ",\"clips\":[";
  int n = pm_renderer_clip_count(sl->rend);
  for (int i = 0; i < n; i++) {
    pm_clip_info ci;
    if (pm_renderer_clip_info(sl->rend, i, &ci) != PM_OK) continue;
    snprintf(buf, sizeof buf, "%s{\"name\":\"%s\",\"kind\":\"%s\",\"frames\":%d,\"fps\":%.6g,\"loop\":%d}",
             i ? "," : "", ci.name, ci.kind, ci.frames, ci.fps, ci.loop);
    g_str += buf;
  }
  g_str += "],\"dirs\":[";
  n = pm_renderer_direction_count(sl->rend);
  for (int i = 0; i < n; i++) {
    pm_direction_info di;
    if (pm_renderer_direction_info(sl->rend, i, &di) != PM_OK) continue;
    snprintf(buf, sizeof buf, "%s{\"name\":\"%s\",\"az\":%.6g}", i ? "," : "", di.name, di.azimuth_deg);
    g_str += buf;
  }
  g_str += "]}";
  return g_str.c_str();
}

// Un frame; devuelve puntero a RGBA (w*h*4) o 0.
EMSCRIPTEN_KEEPALIVE uint8_t* pmw_frame(int s, int clip, int frame, int dir) {
  Slot* sl = slot(s);
  if (!sl || !sl->rend) return nullptr;
  if (pm_render_frame(sl->rend, clip, frame, dir, sl->frame.data(), sl->frame.size()) != PM_OK) { fail("frame"); return nullptr; }
  return sl->frame.data();
}

// Fase continua y azimut libre (giro automático).
EMSCRIPTEN_KEEPALIVE uint8_t* pmw_phase(int s, int clip, double phase, double azimuth) {
  Slot* sl = slot(s);
  if (!sl || !sl->rend) return nullptr;
  if (pm_render_phase(sl->rend, clip, phase, azimuth, NAN, sl->frame.data(), sl->frame.size()) != PM_OK) { fail("fase"); return nullptr; }
  return sl->frame.data();
}

// Todos los frames de un clip para una dirección, contiguos (frames*w*h*4).
EMSCRIPTEN_KEEPALIVE uint8_t* pmw_clip_dir(int s, int clip, int dir) {
  Slot* sl = slot(s);
  if (!sl || !sl->rend) return nullptr;
  pm_clip_info ci;
  if (pm_renderer_clip_info(sl->rend, clip, &ci) != PM_OK) { fail("clip"); return nullptr; }
  size_t fs = sl->frame.size();
  sl->frames.assign(fs * (size_t)ci.frames, 0);
  for (int f = 0; f < ci.frames; f++)
    if (pm_render_frame(sl->rend, clip, f, dir, sl->frames.data() + fs * (size_t)f, fs) != PM_OK) { fail("frame"); return nullptr; }
  return sl->frames.data();
}

static void out_free() { pm_buffer_free(&g_out); g_out = {nullptr, 0}; }
EMSCRIPTEN_KEEPALIVE int pmw_out_size(void) { return (int)g_out.size; }
EMSCRIPTEN_KEEPALIVE const uint8_t* pmw_out_data(void) { return g_out.data; }

// Sheet de un clip (-1 = combinado) codificado como PNG en la memoria de salida. 0 = ok.
EMSCRIPTEN_KEEPALIVE int pmw_sheet_png(int s, int clip) {
  Slot* sl = slot(s);
  if (!sl || !sl->rend) { g_err = "sin renderer"; return -1; }
  int32_t w = 0, h = 0;
  if (pm_sheet_size(sl->rend, clip, &w, &h) != PM_OK) return fail("tamaño de hoja");
  std::vector<uint8_t> px((size_t)w * h * 4);
  if (pm_render_sheet(sl->rend, clip, px.data(), px.size()) != PM_OK) return fail("hoja");
  out_free();
  if (pm_encode_png(px.data(), w, h, &g_out) != PM_OK) return fail("png");
  return 0;
}

// PNG de un RGBA que está en la memoria wasm.
EMSCRIPTEN_KEEPALIVE int pmw_encode_png(const uint8_t* rgba, int w, int h) {
  out_free();
  if (pm_encode_png(rgba, w, h, &g_out) != PM_OK) return fail("png");
  return 0;
}

EMSCRIPTEN_KEEPALIVE int pmw_metadata(int s, const char* name) {
  Slot* sl = slot(s);
  if (!sl || !sl->rend) { g_err = "sin renderer"; return -1; }
  out_free();
  return pm_export_metadata_json(sl->rend, name, &g_out) == PM_OK ? 0 : fail("metadatos");
}

EMSCRIPTEN_KEEPALIVE int pmw_tres(int s, const char* name, const char* res_path) {
  Slot* sl = slot(s);
  if (!sl || !sl->rend) { g_err = "sin renderer"; return -1; }
  out_free();
  return pm_export_godot_tres(sl->rend, name, res_path, &g_out) == PM_OK ? 0 : fail("tres");
}

}  // extern "C"
