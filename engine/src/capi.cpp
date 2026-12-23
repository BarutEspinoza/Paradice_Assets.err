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
#include "tiles.hpp"

struct pm_model {
  std::shared_ptr<pm::Asset> asset;
  bool has_seed = false;
  uint64_t seed = 0;
};

struct pm_catalog {
  pm::Catalog cat;
};

struct pm_tiles {
  pm::TileCatalog cat;
};
struct pm_tile_pack {
  pm::TilePack pack;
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

pm_status put_image_png(pm_buffer* out, const pm::Image& im) {
  const std::vector<uint8_t> d = pm::encode_png(im.rgba.data(), im.w, im.h);
  return put_buffer(out, d.data(), d.size(), false);
}
pm::Image hstrip(const std::vector<pm::Image>& fr) {
  pm::Image o;
  if (fr.empty()) return o;
  o.w = fr[0].w * (int)fr.size();
  o.h = fr[0].h;
  o.rgba = std::vector<uint8_t>((size_t)o.w * (size_t)o.h * 4, 0);
  for (size_t k = 0; k < fr.size(); k++)
    for (int y = 0; y < fr[k].h; y++)
      std::memcpy(&o.rgba[((size_t)y * (size_t)o.w + (size_t)k * (size_t)fr[0].w) * 4], &fr[k].rgba[(size_t)y * (size_t)fr[k].w * 4], (size_t)fr[k].w * 4);
  return o;
}
pm::Json palette_json(const std::vector<pm::Rgb>& pal) {
  pm::Json a = pm::Json::array();
  for (const pm::Rgb& c : pal) a.push(pm::hex_string(c));
  return a;
}
pm_status check_px(int px) {
  if (px != 16 && px != 24 && px != 32 && px != 64) return fail(PM_ERR_INVALID_ARG, "px debe ser 16, 24, 32 o 64");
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
  *w = r->session->width();
  *h = r->session->height();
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
  size_t need = (size_t)r->session->width() * (size_t)r->session->height() * 4;
  if (cap < need) return fail(PM_ERR_BUFFER_TOO_SMALL, "buffer RGBA demasiado pequeño");
  if (clip < 0 || direction < 0) return fail(PM_ERR_INVALID_ARG, "índice negativo");
  r->session->render_frame((size_t)clip, frame, (size_t)direction, r->scratch, rgba);
  return PM_OK;
  PM_END
}
pm_status pm_render_phase(pm_renderer* r, int32_t clip, double phase, double az, double elev, uint8_t* rgba, size_t cap) {
  PM_BEGIN
  if (!r || !rgba) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  size_t need = (size_t)r->session->width() * (size_t)r->session->height() * 4;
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

// ---------------------------------------------------------------- tiles (hito 5a)
pm_status pm_tiles_create(pm_tiles** out) {
  PM_BEGIN
  if (!out) return fail(PM_ERR_INVALID_ARG, "salida nula");
  *out = new pm_tiles();
  return PM_OK;
  PM_END
}
void pm_tiles_free(pm_tiles* t) { delete t; }
pm_status pm_tiles_load_dir(pm_tiles* t, const char* dir) {
  PM_BEGIN
  if (!t || !dir) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  t->cat.load_dir(dir);
  return PM_OK;
  PM_END
}
pm_status pm_tiles_load_json(pm_tiles* t, const char* kind, const char* json, const char* source, const char* dc) {
  PM_BEGIN
  if (!t || !kind || !json) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  const std::string k = kind, src = source ? source : "(cadena)";
  if (k == "recipes") t->cat.add_recipes_json(json, src, dc ? dc : "");
  else if (k == "entries") t->cat.add_entries_json(json, src, dc ? dc : "", false);
  else if (k == "biomes") t->cat.add_biomes_json(json, src);
  else return fail(PM_ERR_INVALID_ARG, "kind debe ser recipes, entries o biomes");
  return PM_OK;
  PM_END
}
pm_status pm_tiles_list(const pm_tiles* t, const char* category, pm_buffer* out) {
  PM_BEGIN
  if (!t) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  return put_text(out, t->cat.list_json(category ? category : "").dump(1));
  PM_END
}
pm_status pm_tiles_biomes(const pm_tiles* t, pm_buffer* out) {
  PM_BEGIN
  if (!t) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  return put_text(out, t->cat.biomes_json().dump(1));
  PM_END
}
pm_status pm_tiles_schema(const pm_tiles* t, const char* id, pm_buffer* out) {
  PM_BEGIN
  if (!t || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  return put_text(out, t->cat.schema(id).dump(1));
  PM_END
}
pm_status pm_tiles_validate(const pm_tiles* t, pm_buffer* out) {
  PM_BEGIN
  if (!t) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  int errors = 0;
  pm::Json issues = t->cat.validate(&errors);
  pm::Json rep = pm::Json::object();
  rep.set("ok", errors == 0);
  rep.set("errors", errors);
  rep.set("issues", issues);
  return put_text(out, rep.dump(1));
  PM_END
}
pm_status pm_tiles_render(const pm_tiles* t, const char* id, const char* overrides, uint64_t seed, int32_t px, pm_buffer* meta,
                          pm_buffer* png) {
  PM_BEGIN
  if (!t || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (check_px(px) != PM_OK) return PM_ERR_INVALID_ARG;
  pm::Json ov = overrides ? parse_json(overrides, 0, "overrides") : pm::Json::object();
  const pm::TileOut o = t->cat.render(id, ov, seed, px);
  if (png) { const pm_status st = put_image_png(png, hstrip(o.frames)); if (st != PM_OK) return st; }
  pm::Json m = pm::Json::object();
  m.set("id", id); m.set("tile_size", px); m.set("frames", (int)o.frames.size()); m.set("fps", o.fps);
  m.set("palette", palette_json(o.palette));
  return meta ? put_text(meta, m.dump(1)) : PM_OK;
  PM_END
}
pm_status pm_tiles_autotile(const pm_tiles* t, const char* a_id, const char* b_id, const char* spec_json, uint64_t seed, int32_t px,
                            const char* res_path, pm_buffer* meta, pm_buffer* atlas, pm_buffer* tres) {
  PM_BEGIN
  if (!t || !a_id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (check_px(px) != PM_OK) return PM_ERR_INVALID_ARG;
  const std::string b = b_id ? b_id : "";
  pm::Json spec = spec_json && *spec_json ? parse_json(spec_json, 0, "spec") : pm::Json::object();
  const pm::AutoSet as = t->cat.autotile(a_id, b, pm::Json::object(), pm::Json::object(), spec, seed, px);
  if (atlas) { const pm_status st = put_image_png(atlas, as.atlas); if (st != PM_OK) return st; }
  if (tres) {
    pm::TsSource ts;
    ts.png = "autotile.png"; ts.px = px; ts.w = as.atlas.w; ts.h = as.atlas.h; ts.mode = as.spec.mode; ts.fps = as.fps;
    const int ta = 0, tb = b.empty() ? -1 : 1;
    for (const pm::AutoCell& c : as.cells) {
      pm::TsTile tt;
      tt.ax = c.ax; tt.ay = c.ay; tt.frames = as.frames; tt.terrain = ta;
      const int nb = as.spec.mode == "blob47" ? 8 : 4;
      for (int k = 0; k < nb; k++) tt.bits.push_back((c.mask & (1 << k)) ? ta : tb);
      ts.tiles.push_back(tt);
    }
    std::vector<pm::TsTerrain> terr = {{a_id, pm::Rgb{{90, 160, 80}}}};
    if (!b.empty()) terr.push_back({b, pm::Rgb{{140, 110, 80}}});
    const pm_status st = put_text(tres, pm::godot_tileset_tres({ts}, terr, res_path ? res_path : "res://tiles/", px, false));
    if (st != PM_OK) return st;
  }
  pm::Json m = pm::Json::object();
  m.set("mode", as.spec.mode); m.set("tile_size", px); m.set("frames", as.frames); m.set("columns", as.cols); m.set("rows", as.rows);
  pm::Json cells = pm::Json::array();
  for (const pm::AutoCell& c : as.cells) {
    pm::Json o = pm::Json::object();
    o.set("mask", c.mask); o.set("atlas", pm::Json::vec3(c.ax, c.ay, 0));
    cells.push(o);
  }
  m.set("cells", cells);
  m.set("palette", palette_json(as.palette));
  return meta ? put_text(meta, m.dump(1)) : PM_OK;
  PM_END
}
pm_status pm_tiles_wall(const pm_tiles* t, const char* id, const char* overrides, uint64_t seed, int32_t px, int32_t height,
                        pm_buffer* meta, pm_buffer* sheet) {
  PM_BEGIN
  if (!t || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (check_px(px) != PM_OK) return PM_ERR_INVALID_ARG;
  if (height < 0 || height > 3) return fail(PM_ERR_INVALID_ARG, "height debe estar entre 1 y 3 (0 = receta)");
  pm::Json ov = overrides ? parse_json(overrides, 0, "overrides") : pm::Json::object();
  const pm::TileRecipe& R = t->cat.recipe(id);
  const int H = height > 0 ? height : (R.body.has("wall") ? (int)R.body.get("wall").get_num("height", 2) : 2);
  const pm::WallPieces w = pm::build_wall(t->cat, id, ov, seed, px, H);
  if (sheet) { const pm_status st = put_image_png(sheet, pm::wall_sheet(w)); if (st != PM_OK) return st; }
  pm::Json m = pm::Json::object();
  m.set("id", id); m.set("tile_size", px); m.set("height", w.height); m.set("caps", (int)w.caps.cells.size());
  m.set("faces", (int)w.face.size());
  pm::Json fe = pm::Json::array();
  for (const auto& kv : w.features) fe.push(kv.first);
  m.set("features", fe);
  m.set("palette", palette_json(w.palette));
  return meta ? put_text(meta, m.dump(1)) : PM_OK;
  PM_END
}
pm_status pm_tiles_entries_categories(const pm_tiles* t, pm_buffer* out) {
  PM_BEGIN
  if (!t) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  return put_text(out, t->cat.entries_categories_json().dump(1));
  PM_END
}
pm_status pm_tiles_entries_list(const pm_tiles* t, const char* category, int recursive, pm_buffer* out) {
  PM_BEGIN
  if (!t) return fail(PM_ERR_INVALID_ARG, "catálogo nulo");
  return put_text(out, t->cat.entries_list_json(category ? category : "", recursive != 0).dump(1));
  PM_END
}
pm_status pm_tiles_entries_info(const pm_tiles* t, const char* id, pm_buffer* out) {
  PM_BEGIN
  if (!t || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  return put_text(out, t->cat.entry_info(id).dump(1));
  PM_END
}
pm_status pm_tiles_entries_schema(const pm_tiles* t, const char* id, pm_buffer* out) {
  PM_BEGIN
  if (!t || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  return put_text(out, t->cat.entry_schema(id).dump(1));
  PM_END
}
pm_status pm_tiles_entries_params(const pm_tiles* t, const char* id, const char* overrides, int has_seed, uint64_t seed, pm_buffer* out) {
  PM_BEGIN
  if (!t || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  pm::Json ov = overrides ? parse_json(overrides, 0, "overrides") : pm::Json::object();
  return put_text(out, t->cat.entry_params(id, ov, has_seed != 0, seed).dump(1));
  PM_END
}
pm_status pm_tiles_entries_render(const pm_tiles* t, const char* id, const char* overrides, uint64_t seed, int32_t px, pm_buffer* meta,
                                  pm_buffer* png) {
  PM_BEGIN
  if (!t || !id) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  if (check_px(px) != PM_OK) return PM_ERR_INVALID_ARG;
  pm::Json ov = overrides ? parse_json(overrides, 0, "overrides") : pm::Json::object();
  const pm::EntryBuild b = t->cat.entry_build(id, ov, seed, px);
  pm::Json m = pm::Json::object();
  m.set("id", id); m.set("type", b.type); m.set("kind", t->cat.entry(id).kind); m.set("tile_size", px);
  int frames = 1;
  double fps = 6;
  pm::Image img;
  if (b.type == "tile") { frames = (int)b.tile.frames.size(); fps = b.tile.fps; img = hstrip(b.tile.frames); }
  else if (b.type == "wall" || b.type == "feature") {
    img = pm::wall_sheet(b.wall);
    m.set("height", b.height); m.set("caps", (int)b.wall.caps.cells.size()); m.set("faces", (int)b.wall.face.size());
    if (!b.feature.empty()) m.set("feature", b.feature);
    pm::Json fe = pm::Json::array();
    for (const auto& kv : b.wall.features) fe.push(kv.first);
    m.set("features", fe);
  } else if (b.type == "pair") {
    img = b.autoset.atlas; frames = b.autoset.frames; fps = b.autoset.fps;
    m.set("mode", b.autoset.spec.mode); m.set("columns", b.autoset.cols); m.set("rows", b.autoset.rows);
    pm::Json cells = pm::Json::array();
    for (const pm::AutoCell& c : b.autoset.cells) {
      pm::Json o = pm::Json::object();
      o.set("mask", c.mask); o.set("atlas", pm::Json::vec3(c.ax, c.ay, 0));
      cells.push(o);
    }
    m.set("cells", cells);
  } else if (b.type == "rails") {
    img = b.rails.atlas;
    m.set("pieces", (int)b.rails.pieces.size()); m.set("mask_bits", "N=1,E=2,S=4,W=8; atlas 4x4, índice = máscara");
  }
  m.set("frames", frames); m.set("fps", fps);
  m.set("palette", palette_json(b.palette));
  if (b.params.is_object()) m.set("params", b.params);
  if (png) { const pm_status st = put_image_png(png, img); if (st != PM_OK) return st; }
  return meta ? put_text(meta, m.dump(1)) : PM_OK;
  PM_END
}
pm_status pm_tiles_build_pack(const pm_tiles* t, const char* biome, const char* state, uint64_t seed, int32_t px, pm_tile_pack** out) {
  PM_BEGIN
  if (!out) return fail(PM_ERR_INVALID_ARG, "salida nula");
  *out = nullptr;
  if (!t || !biome) return fail(PM_ERR_INVALID_ARG, "argumento nulo");
  std::unique_ptr<pm_tile_pack> p(new pm_tile_pack());
  p->pack = t->cat.build_pack(biome, state && *state ? state : "nuevo", px, seed);
  *out = p.release();
  return PM_OK;
  PM_END
}
void pm_tile_pack_free(pm_tile_pack* p) { delete p; }
pm_status pm_tile_pack_meta(const pm_tile_pack* p, pm_buffer* out) {
  PM_BEGIN
  if (!p) return fail(PM_ERR_INVALID_ARG, "paquete nulo");
  return put_text(out, p->pack.meta.dump(1));
  PM_END
}
int32_t pm_tile_pack_source_count(const pm_tile_pack* p) { return p ? (int32_t)p->pack.sources.size() : 0; }
pm_status pm_tile_pack_source_png(const pm_tile_pack* p, int32_t index, pm_buffer* out) {
  PM_BEGIN
  if (!p || index < 0 || (size_t)index >= p->pack.sources.size()) return fail(PM_ERR_INVALID_ARG, "índice de fuente fuera de rango");
  return put_image_png(out, p->pack.sources[(size_t)index].atlas);
  PM_END
}
pm_status pm_tile_pack_tileset_tres(const pm_tile_pack* p, const char* res_path, pm_buffer* out) {
  PM_BEGIN
  if (!p) return fail(PM_ERR_INVALID_ARG, "paquete nulo");
  return put_text(out, pm::godot_tileset_tres(p->pack.ts_sources, p->pack.terrains, res_path ? res_path : "res://", p->pack.px, true));
  PM_END
}
pm_status pm_tile_pack_preview_png(const pm_tile_pack* p, uint64_t seed, int32_t w, int32_t h, pm_buffer* out) {
  PM_BEGIN
  if (!p) return fail(PM_ERR_INVALID_ARG, "paquete nulo");
  return put_image_png(out, pm::preview_map(p->pack, seed, w > 0 ? w : 24, h > 0 ? h : 16));
  PM_END
}

}  // extern "C"
