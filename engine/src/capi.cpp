// © 2026 Byleem Codex.
// API C estable (pixmotor.h). Ninguna excepción cruza esta frontera.
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <new>
#include <string>
#include "../include/pixmotor.h"
#include "archetypes.hpp"
#include "catalog.hpp"
#include "export.hpp"
#include "options.hpp"
#include "session.hpp"

struct pm_model {
  std::shared_ptr<pm::Asset> asset;
  bool has_seed = false;
  uint64_t seed = 0;
};

struct pm_catalog {
  pm::Catalog cat;
};

struct pm_renderer {
  std::shared_ptr<pm::Asset> asset;
  bool has_seed = false;
  uint64_t seed = 0;
  std::unique_ptr<pm::Session> session;
  pm::Scratch scratch;
  int jobs = 1;
};

namespace {

thread_local std::string g_err;

pm_status fail(pm_status st, const std::string& msg) {
  g_err = msg;
  return st;
}

pm_status from_error(const pm::Error& e) {
  switch (e.code) {
    case pm::E_ARG: return fail(PM_ERR_INVALID_ARG, e.what());
    case pm::E_PARSE: return fail(PM_ERR_PARSE, e.what());
    case pm::E_ASSET: return fail(PM_ERR_ASSET, e.what());
    case pm::E_NOTFOUND: return fail(PM_ERR_NOT_FOUND, e.what());
    case pm::E_SMALL: return fail(PM_ERR_BUFFER_TOO_SMALL, e.what());
    case pm::E_ARCH: return fail(PM_ERR_UNKNOWN_ARCHETYPE, e.what());
    case pm::E_IO: return fail(PM_ERR_IO, e.what());
    default: return fail(PM_ERR_INTERNAL, e.what());
  }
}

#define PM_BEGIN try {
#define PM_END                                                         \
  }                                                                    \
  catch (const pm::Error& e) { return from_error(e); }                 \
  catch (const std::bad_alloc&) { return fail(PM_ERR_INTERNAL, "memoria insuficiente"); } \
  catch (const std::exception& e) { return fail(PM_ERR_INTERNAL, e.what()); } \
  catch (...) { return fail(PM_ERR_INTERNAL, "error desconocido"); }

pm::Json parse_json(const char* text, size_t len, const char* what) {
  if (!text) throw pm::Error(pm::E_ARG, std::string(what) + ": puntero nulo");
  if (len == 0) len = std::strlen(text);
  pm::Json j;
  std::string err;
  if (!pm::Json::parse(text, len, j, err)) throw pm::Error(pm::E_PARSE, std::string(what) + ": " + err);
  return j;
}

pm_status put_buffer(pm_buffer* out, const void* data, size_t n, bool text) {
  if (!out) return fail(PM_ERR_INVALID_ARG, "buffer de salida nulo");
  uint8_t* p = (uint8_t*)std::malloc(n + (text ? 1 : 0));
  if (!p) return fail(PM_ERR_INTERNAL, "memoria insuficiente");
  if (n) std::memcpy(p, data, n);
  if (text) p[n] = 0;
  out->data = p;
  out->size = n;
  return PM_OK;
}
pm_status put_text(pm_buffer* out, const std::string& s) { return put_buffer(out, s.data(), s.size(), true); }

pm_status make_renderer_session(pm_renderer* r, const char* options_json) {
  pm::Json oj;
  if (options_json && *options_json) oj = parse_json(options_json, 0, "opciones");
  pm::SessionOptions o = pm::parse_options(oj);
  r->session.reset(new pm::Session(r->asset, r->has_seed, r->seed, o));
  r->jobs = o.jobs > 0 ? o.jobs : 1;
  return PM_OK;
}

}  // namespace

extern "C" {

const char* pm_version(void) { return "1.0.0"; }
uint32_t pm_api_version(void) { return PM_API_VERSION; }
const char* pm_status_string(pm_status s) {
  switch (s) {
    case PM_OK: return "ok";
    case PM_ERR_INVALID_ARG: return "argumento inválido";
    case PM_ERR_PARSE: return "JSON mal formado";
    case PM_ERR_ASSET: return "asset o parámetros inválidos";
    case PM_ERR_NOT_FOUND: return "no encontrado";
    case PM_ERR_BUFFER_TOO_SMALL: return "buffer demasiado pequeño";
    case PM_ERR_UNKNOWN_ARCHETYPE: return "arquetipo desconocido";
    case PM_ERR_INTERNAL: return "error interno";
    case PM_ERR_IO: return "error de entrada/salida";
  }
  return "estado desconocido";
}
const char* pm_last_error(void) { return g_err.c_str(); }
void pm_buffer_free(pm_buffer* b) {
  if (!b) return;
  std::free(b->data);
  b->data = nullptr;
  b->size = 0;
}

size_t pm_archetype_count(void) { return pm::archetype_names().size(); }
const char* pm_archetype_name(size_t i) {
  static const std::vector<std::string> names = pm::archetype_names();
  return i < names.size() ? names[i].c_str() : nullptr;
}
pm_status pm_archetype_sample_json(const char* name, uint64_t seed, pm_buffer* out) {
  PM_BEGIN
  if (!name) return fail(PM_ERR_INVALID_ARG, "nombre nulo");
  return put_text(out, pm::archetype_sample(name, seed).dump(1));
  PM_END
}
pm_status pm_archetype_build_json(const char* name, const char* params_json, pm_buffer* out) {
  PM_BEGIN
  if (!name) return fail(PM_ERR_INVALID_ARG, "nombre nulo");
  pm::Json params = params_json ? parse_json(params_json, 0, "params") : pm::Json::object();
  return put_text(out, pm::archetype_build(name, params).dump(1));
  PM_END
}
pm_status pm_archetype_schema(const char* name, pm_buffer* out) {
  PM_BEGIN
  if (!name) return fail(PM_ERR_INVALID_ARG, "nombre nulo");
  return put_text(out, pm::archetype_schema_text(name));
  PM_END
}
uint64_t pm_variant_seed(uint64_t base, uint32_t index) { return base * 1000ULL + index; }

pm_status pm_model_from_json(const char* json, size_t len, pm_model** out) {
  PM_BEGIN
  if (!out) return fail(PM_ERR_INVALID_ARG, "salida nula");
  *out = nullptr;
  pm::Json j = parse_json(json, len, "asset");
  std::unique_ptr<pm_model> m(new pm_model());
  m->asset = pm::build_asset(j);
  *out = m.release();
  return PM_OK;
  PM_END
}
pm_status pm_model_from_archetype(const char* name, int has_seed, uint64_t seed, const char* params_json, pm_model** out) {
  PM_BEGIN
  if (!out) return fail(PM_ERR_INVALID_ARG, "salida nula");
  *out = nullptr;
  if (!name) return fail(PM_ERR_INVALID_ARG, "nombre nulo");
  pm::Json extra = params_json ? parse_json(params_json, 0, "params") : pm::Json::object();
  std::unique_ptr<pm_model> m(new pm_model());
  m->has_seed = has_seed != 0;
  m->seed = seed;
  m->asset = pm::asset_from_archetype(name, m->has_seed, seed, extra);
  *out = m.release();
  return PM_OK;
  PM_END
}
void pm_model_free(pm_model* m) { delete m; }
const char* pm_model_name(const pm_model* m) { return m ? m->asset->name.c_str() : ""; }
pm_status pm_model_to_json(const pm_model* m, pm_buffer* out) {
  PM_BEGIN
  if (!m) return fail(PM_ERR_INVALID_ARG, "modelo nulo");
  return put_text(out, m->asset->data.dump(1));
  PM_END
}

pm_status pm_renderer_create(const pm_model* m, const char* options_json, pm_renderer** out) {
  PM_BEGIN
  if (!out) return fail(PM_ERR_INVALID_ARG, "salida nula");
  *out = nullptr;
  if (!m) return fail(PM_ERR_INVALID_ARG, "modelo nulo");
  std::unique_ptr<pm_renderer> r(new pm_renderer());
  r->asset = m->asset;
  r->has_seed = m->has_seed;
  r->seed = m->seed;
  make_renderer_session(r.get(), options_json);
  *out = r.release();
  return PM_OK;
  PM_END
}
pm_status pm_renderer_reconfigure(pm_renderer* r, const char* options_json) {
  PM_BEGIN
  if (!r) return fail(PM_ERR_INVALID_ARG, "renderer nulo");
  return make_renderer_session(r, options_json);
  PM_END
}
void pm_renderer_free(pm_renderer* r) { delete r; }

pm_status pm_renderer_frame_size(const pm_renderer* r, int32_t* w, int32_t* h) {
  if (!r || !w || !h) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  *w = *h = r->session->size();
  return PM_OK;
}
pm_status pm_renderer_anchor(const pm_renderer* r, double* x, double* y) {
  if (!r || !x || !y) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  *x = r->session->renderer->config().anchor[0];
  *y = r->session->renderer->config().anchor[1];
  return PM_OK;
}
double pm_renderer_pixels_per_unit(const pm_renderer* r) { return r ? r->session->renderer->config().ppu : 0.0; }
int32_t pm_renderer_clip_count(const pm_renderer* r) { return r ? (int32_t)r->session->clip_count() : 0; }
pm_status pm_renderer_clip_info(const pm_renderer* r, int32_t clip, pm_clip_info* out) {
  if (!r || !out) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (clip < 0 || (size_t)clip >= r->session->clip_count()) return fail(PM_ERR_NOT_FOUND, "clip fuera de rango");
  const pm::Clip& c = r->session->clip((size_t)clip);
  out->name = c.name.c_str();
  out->kind = c.kind.c_str();
  out->frames = c.frames;
  out->fps = c.fps;
  out->loop = c.loop ? 1 : 0;
  return PM_OK;
}
int32_t pm_renderer_find_clip(const pm_renderer* r, const char* name) {
  return (r && name) ? (int32_t)r->session->find_clip(name) : -1;
}
int32_t pm_renderer_direction_count(const pm_renderer* r) { return r ? (int32_t)r->session->dirs.size() : 0; }
pm_status pm_renderer_direction_info(const pm_renderer* r, int32_t dir, pm_direction_info* out) {
  if (!r || !out) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (dir < 0 || (size_t)dir >= r->session->dirs.size()) return fail(PM_ERR_NOT_FOUND, "dirección fuera de rango");
  out->name = r->session->dirs[(size_t)dir].name.c_str();
  out->azimuth_deg = r->session->dirs[(size_t)dir].azimuth;
  return PM_OK;
}

pm_status pm_render_frame(pm_renderer* r, int32_t clip, int32_t frame, int32_t direction, uint8_t* rgba, size_t cap) {
  PM_BEGIN
  if (!r || !rgba) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  size_t need = (size_t)r->session->size() * (size_t)r->session->size() * 4;
  if (cap < need) return fail(PM_ERR_BUFFER_TOO_SMALL, "buffer RGBA demasiado pequeño");
  if (clip < 0 || direction < 0) return fail(PM_ERR_INVALID_ARG, "índice negativo");
  r->session->render_frame((size_t)clip, frame, (size_t)direction, r->scratch, rgba);
  return PM_OK;
  PM_END
}
pm_status pm_render_phase(pm_renderer* r, int32_t clip, double phase, double az, double elev, uint8_t* rgba, size_t cap) {
  PM_BEGIN
  if (!r || !rgba) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  size_t need = (size_t)r->session->size() * (size_t)r->session->size() * 4;
  if (cap < need) return fail(PM_ERR_BUFFER_TOO_SMALL, "buffer RGBA demasiado pequeño");
  if (clip < 0 || !std::isfinite(phase) || !std::isfinite(az)) return fail(PM_ERR_INVALID_ARG, "argumento inválido");
  if (std::isinf(elev)) return fail(PM_ERR_INVALID_ARG, "elevación inválida");
  r->session->render_phase((size_t)clip, phase, az, elev, r->scratch, rgba);
  return PM_OK;
  PM_END
}
pm_status pm_sheet_size(const pm_renderer* r, int32_t clip, int32_t* w, int32_t* h) {
  PM_BEGIN
  if (!r || !w || !h) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (clip >= 0 && (size_t)clip >= r->session->clip_count()) return fail(PM_ERR_NOT_FOUND, "clip fuera de rango");
  int ww, hh;
  pm::sheet_size(*r->session, clip < 0 ? -1 : clip, ww, hh);
  *w = ww;
  *h = hh;
  return PM_OK;
  PM_END
}
pm_status pm_render_sheet(pm_renderer* r, int32_t clip, uint8_t* rgba, size_t cap) {
  PM_BEGIN
  if (!r || !rgba) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (clip >= 0 && (size_t)clip >= r->session->clip_count()) return fail(PM_ERR_NOT_FOUND, "clip fuera de rango");
  int w, h;
  pm::sheet_size(*r->session, clip < 0 ? -1 : clip, w, h);
  if (cap < (size_t)w * (size_t)h * 4) return fail(PM_ERR_BUFFER_TOO_SMALL, "buffer RGBA demasiado pequeño");
  pm::FrameSet fs = r->session->render_all(r->jobs);
  pm::Image im = clip < 0 ? pm::combined_sheet(*r->session, fs) : pm::anim_sheet(*r->session, fs, (size_t)clip);
  std::memcpy(rgba, im.rgba.data(), im.rgba.size());
  return PM_OK;
  PM_END
}

pm_status pm_encode_png(const uint8_t* rgba, int32_t w, int32_t h, pm_buffer* out) {
  PM_BEGIN
  if (!rgba || !out || w <= 0 || h <= 0) return fail(PM_ERR_INVALID_ARG, "argumento inválido");
  std::vector<uint8_t> png = pm::encode_png(rgba, w, h);
  return put_buffer(out, png.data(), png.size(), false);
  PM_END
}
pm_status pm_export_metadata_json(const pm_renderer* r, const char* name, pm_buffer* out) {
  PM_BEGIN
  if (!r) return fail(PM_ERR_INVALID_ARG, "renderer nulo");
  return put_text(out, pm::metadata(*r->session, name ? name : r->session->name).dump(1));
  PM_END
}
pm_status pm_export_godot_tres(const pm_renderer* r, const char* name, const char* res_path, pm_buffer* out) {
  PM_BEGIN
  if (!r) return fail(PM_ERR_INVALID_ARG, "renderer nulo");
  return put_text(out, pm::godot_tres(*r->session, name ? name : r->session->name, res_path ? res_path : "res://"));
  PM_END
}


// ---------------------------------------------------------------- catálogo
pm_status pm_catalog_create(pm_catalog** out) {
  PM_BEGIN
  if (!out) return fail(PM_ERR_INVALID_ARG, "salida nula");
  *out = new pm_catalog();
  return PM_OK;
  PM_END
}
void pm_catalog_free(pm_catalog* c) { delete c; }
pm_status pm_catalog_load_dir(pm_catalog* c, const char* dir) {
  PM_BEGIN
  if (!c || !dir) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  c->cat.load_dir(dir);
  return PM_OK;
  PM_END
}
pm_status pm_catalog_load_json(pm_catalog* c, const char* kind, const char* json, const char* source, const char* dc) {
  PM_BEGIN
  if (!c || !kind || !json) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  const std::string k = kind, src = source ? source : "(cadena)", d = dc ? dc : "";
  if (k == "recipes") c->cat.add_recipes_json(json, src, d);
  else if (k == "entries") c->cat.add_entries_json(json, src, d);
  else if (k == "categories") c->cat.set_categories_json(json, src);
  else return fail(PM_ERR_INVALID_ARG, "kind debe ser recipes, entries o categories");
  return PM_OK;
  PM_END
}
pm_status pm_catalog_categories(const pm_catalog* c, pm_buffer* out) {
  PM_BEGIN
  if (!c) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  return put_text(out, c->cat.categories_json().dump(1));
  PM_END
}
pm_status pm_catalog_list_entries(const pm_catalog* c, const char* category, int recursive, pm_buffer* out) {
  PM_BEGIN
  if (!c) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  return put_text(out, c->cat.list_entries_json(category ? category : "", recursive != 0).dump(1));
  PM_END
}
pm_status pm_catalog_entry_info(const pm_catalog* c, const char* id, pm_buffer* out) {
  PM_BEGIN
  if (!c || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  return put_text(out, c->cat.entry_info_json(id).dump(1));
  PM_END
}
pm_status pm_catalog_entry_schema(const pm_catalog* c, const char* id, pm_buffer* out) {
  PM_BEGIN
  if (!c || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  return put_text(out, c->cat.entry_schema(id).dump(1));
  PM_END
}
pm_status pm_catalog_entry_animations(const pm_catalog* c, const char* id, pm_buffer* out) {
  PM_BEGIN
  if (!c || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  return put_text(out, pm::asset_animations(*c->cat.build(id, pm::Json::object(), false, 0)).dump(1));
  PM_END
}
pm_status pm_catalog_build_model(const pm_catalog* c, const char* id, const char* overrides, int has_seed, uint64_t seed,
                                 int32_t px, pm_model** out) {
  PM_BEGIN
  if (!out) return fail(PM_ERR_INVALID_ARG, "salida nula");
  *out = nullptr;
  if (!c || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  pm::Json ov = overrides ? parse_json(overrides, 0, "overrides") : pm::Json::object();
  std::unique_ptr<pm_model> m(new pm_model());
  m->has_seed = has_seed != 0;
  m->seed = seed;
  m->asset = c->cat.build(id, ov, m->has_seed, seed, px > 0 ? px : 32);
  *out = m.release();
  return PM_OK;
  PM_END
}
pm_status pm_catalog_entry_params(const pm_catalog* c, const char* id, const char* overrides, int has_seed, uint64_t seed,
                                  pm_buffer* out) {
  PM_BEGIN
  if (!c || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  pm::Json ov = overrides ? parse_json(overrides, 0, "overrides") : pm::Json::object();
  return put_text(out, c->cat.entry_params(id, ov, has_seed != 0, seed).dump(1));
  PM_END
}
pm_status pm_catalog_validate(const pm_catalog* c, pm_buffer* out) {
  PM_BEGIN
  if (!c) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  return put_text(out, c->cat.validate().to_json().dump(1));
  PM_END
}
pm_status pm_model_animations(const pm_model* m, pm_buffer* out) {
  PM_BEGIN
  if (!m) return fail(PM_ERR_INVALID_ARG, "modelo nulo");
  return put_text(out, pm::asset_animations(*m->asset).dump(1));
  PM_END
}

}  // extern "C"
