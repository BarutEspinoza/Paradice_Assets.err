/* © 2026 Byleem Codex.
 *
 * pixmotor: motor procedural de sprites pixel-art. API C estable (ABI plana).
 *
 * Reglas del API:
 *  - Todas las funciones devuelven pm_status (salvo las de consulta trivial). Ninguna lanza excepciones
 *    hacia el llamador. Tras un error, pm_last_error() devuelve un mensaje legible (por hilo).
 *  - Los objetos son manejadores opacos (pm_model, pm_renderer) con su función *_free.
 *  - Los buffers de salida son del llamador (RGBA con capacidad explícita) o del motor (pm_buffer, que se
 *    libera siempre con pm_buffer_free).
 *  - Un pm_renderer NO es seguro para llamadas concurrentes sobre el mismo manejador (tiene memoria de
 *    trabajo interna reutilizable para renderizar a 60 fps sin reservar memoria): usa uno por hilo o un cerrojo.
 *    Un pm_model es de solo lectura y puede compartirse entre hilos (no se libera mientras haya renderers).
 *  - Texto: UTF-8. Imágenes: RGBA de 8 bits, fila 0 arriba, sin premultiplicar.
 *
 * Opciones del renderer (cadena JSON, todas opcionales; claves desconocidas = error):
 *   "preset": "paradice" | "default" | "icon"      "view": "rpg34"|"side"|"iso"|"top"| grados (número o cadena)
 *   "dirs": 1|4|8|N     "size": px del frame cuadrado   "fill": fracción del frame   "ppu": píxeles por unidad
 *   "roll": grados (giro de cámara)         (preset "icon": 1 dirección, ~85 % del frame, sin sombra, ligero 3/4)
 *   "anchor": [x,y]     "ss": supersampling (1..16)     "outline": "selective"|"global"|"none"
 *   "shadow": bool      "yaw_offset": grados            "light": [x,y,z] relativa a la cámara
 *   "anims": ["walk","idle",...] | "all"    "frames": {"walk": 8, ...}    "transition_frames": n
 *   "mirror": bool      "jobs": hilos para pm_render_sheet (solo si se compiló con hilos)
 *   "scale": "real"|"fit"  "real": escala real (opt-in; "fit" = encuadre al frame, por defecto). Con "real", "size" es el modo
 *      de resolución (16/32/64 = tamaño del frame de un personaje) y px_per_m = size/2 (o "px_per_m"): 1 px = 1/px_per_m m,
 *      el frame es NO cuadrado y se ajusta al objeto (todas las vistas/animaciones; ver pm_renderer_frame_size/anchor).
 */
#ifndef PIXMOTOR_H
#define PIXMOTOR_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#if defined(_WIN32) && defined(PIXMOTOR_SHARED)
#if defined(PIXMOTOR_BUILDING)
#define PM_API __declspec(dllexport)
#else
#define PM_API __declspec(dllimport)
#endif
#elif defined(__GNUC__) && defined(PIXMOTOR_SHARED)
#define PM_API __attribute__((visibility("default")))
#else
#define PM_API
#endif

#define PM_API_VERSION 1u /* se incrementa solo si cambia la ABI */

typedef enum pm_status {
  PM_OK = 0,
  PM_ERR_INVALID_ARG = 1,
  PM_ERR_PARSE = 2,            /* JSON mal formado */
  PM_ERR_ASSET = 3,            /* asset o parámetros inválidos */
  PM_ERR_NOT_FOUND = 4,        /* clip/animación inexistente */
  PM_ERR_BUFFER_TOO_SMALL = 5,
  PM_ERR_UNKNOWN_ARCHETYPE = 6,
  PM_ERR_INTERNAL = 7,
  PM_ERR_IO = 8
} pm_status;

typedef struct pm_model pm_model;       /* asset cargado (esqueleto, partes, materiales) */
typedef struct pm_renderer pm_renderer; /* asset + vista + direcciones + clips */
typedef struct pm_catalog pm_catalog;   /* catálogo de recetas + entradas (datos JSON) */
typedef struct pm_tiles pm_tiles;       /* catálogo de recetas de tile y biomas (hito 5a) */
typedef struct pm_tile_pack pm_tile_pack; /* paquete de un bioma en un estado y un tamaño (atlas + TileSet) */

typedef struct pm_buffer {
  uint8_t* data; /* propiedad del motor; liberar con pm_buffer_free */
  size_t size;   /* bytes (los textos llevan además un 0 final que no cuenta en size) */
} pm_buffer;

typedef struct pm_clip_info {
  const char* name; /* válido hasta liberar o reconfigurar el renderer */
  const char* kind; /* "idle" | "gait" | "static" | "transition" */
  int32_t frames;
  double fps;
  int32_t loop;
} pm_clip_info;

typedef struct pm_direction_info {
  const char* name; /* "down", "down_right", ... o "dir<i>" */
  double azimuth_deg;
} pm_direction_info;

/* ---- información general ---- */
PM_API const char* pm_version(void);           /* "1.0.0" */
PM_API uint32_t pm_api_version(void);          /* PM_API_VERSION con el que se compiló la librería */
PM_API const char* pm_status_string(pm_status s);
PM_API const char* pm_last_error(void);        /* mensaje del último error en este hilo ("" si no hay) */
PM_API void pm_buffer_free(pm_buffer* b);      /* idempotente */

/* ---- arquetipos y variantes por semilla ---- */
PM_API size_t pm_archetype_count(void);
PM_API const char* pm_archetype_name(size_t index);
/* Parámetros muestreados (JSON) con PCG32(seed, FNV-1a(nombre)). */
PM_API pm_status pm_archetype_sample_json(const char* name, uint64_t seed, pm_buffer* out);
/* Asset completo (JSON) a partir de parámetros parciales (params_json puede ser NULL). */
PM_API pm_status pm_archetype_build_json(const char* name, const char* params_json, pm_buffer* out);
/* Esquema de parámetros del arquetipo (JSON UTF-8): lista de {id, label_es, type: "float"|"int"|"bool"|"enum", min, max,
 * step, default, options: [{id, label_es}], group}. Idéntico byte a byte a `python -m generator schema <arquetipo>`.
 * Los valores de params_json de pm_archetype_build_json / pm_model_from_archetype se acotan a estos rangos (clamp). */
PM_API pm_status pm_archetype_schema(const char* name, pm_buffer* out);
/* Semilla de la variante i de una tanda: base*1000 + i (convención de `variants`). */
PM_API uint64_t pm_variant_seed(uint64_t base_seed, uint32_t index);

/* ---- modelo ---- */
/* Asset JSON, o {"archetype": nombre, "params": {...}}. len = 0 -> strlen. */
PM_API pm_status pm_model_from_json(const char* json, size_t len, pm_model** out);
/* Arquetipo por nombre. has_seed != 0: muestrea parámetros con la semilla; params_json (opcional) los sobrescribe. */
PM_API pm_status pm_model_from_archetype(const char* name, int has_seed, uint64_t seed, const char* params_json,
                                         pm_model** out);
PM_API void pm_model_free(pm_model* m);
PM_API const char* pm_model_name(const pm_model* m);
PM_API pm_status pm_model_to_json(const pm_model* m, pm_buffer* out); /* asset normalizado */

/* ---- renderer ---- */
PM_API pm_status pm_renderer_create(const pm_model* m, const char* options_json, pm_renderer** out);
/* Cambia vista/preset/etc. conservando el manejador (reconstruye clips y direcciones). */
PM_API pm_status pm_renderer_reconfigure(pm_renderer* r, const char* options_json);
PM_API void pm_renderer_free(pm_renderer* r);

PM_API pm_status pm_renderer_frame_size(const pm_renderer* r, int32_t* width, int32_t* height);
PM_API pm_status pm_renderer_anchor(const pm_renderer* r, double* x, double* y);
PM_API double pm_renderer_pixels_per_unit(const pm_renderer* r);
PM_API int32_t pm_renderer_clip_count(const pm_renderer* r);
PM_API pm_status pm_renderer_clip_info(const pm_renderer* r, int32_t clip, pm_clip_info* out);
PM_API int32_t pm_renderer_find_clip(const pm_renderer* r, const char* name); /* -1 si no existe */
PM_API int32_t pm_renderer_direction_count(const pm_renderer* r);
PM_API pm_status pm_renderer_direction_info(const pm_renderer* r, int32_t dir, pm_direction_info* out);

/* Un frame (frame del clip, dirección de la lista) -> RGBA width*height*4 en rgba (capacidad cap). */
PM_API pm_status pm_render_frame(pm_renderer* r, int32_t clip, int32_t frame, int32_t direction, uint8_t* rgba,
                                 size_t cap);
/* Un frame con fase continua [0,1) (clips de transición: frame = floor(fase*frames)), azimut de cámara
 * arbitrario en grados y elevación opcional (elevation_deg = NAN usa la de la vista). */
PM_API pm_status pm_render_phase(pm_renderer* r, int32_t clip, double phase, double azimuth_deg, double elevation_deg,
                                 uint8_t* rgba, size_t cap);
/* Sheet de un clip (filas = direcciones, columnas = frames) o el combinado (clip = -1). */
PM_API pm_status pm_sheet_size(const pm_renderer* r, int32_t clip, int32_t* width, int32_t* height);
PM_API pm_status pm_render_sheet(pm_renderer* r, int32_t clip, uint8_t* rgba, size_t cap);

/* ---- exportación ---- */
PM_API pm_status pm_encode_png(const uint8_t* rgba, int32_t width, int32_t height, pm_buffer* out);
/* name = nombre base de los archivos (NULL: nombre del asset). */
PM_API pm_status pm_export_metadata_json(const pm_renderer* r, const char* name, pm_buffer* out);
PM_API pm_status pm_export_godot_tres(const pm_renderer* r, const char* name, const char* res_path, pm_buffer* out);

/* ---- catálogo de recetas (hito 4a) ----
 * Recetas y entradas son JSON (ver catalog/README.md). Un pm_catalog es de solo lectura tras cargarse (no usar
 * concurrentemente mientras se carga). Las listas/esquemas se devuelven como JSON UTF-8 en pm_buffer. */
PM_API pm_status pm_catalog_create(pm_catalog** out);
PM_API void pm_catalog_free(pm_catalog* c);
/* Carga <dir>/categories.json, los .json de <dir>/recipes y <dir>/entries (recursivo) (no disponible en WASM sin sistema de archivos). */
PM_API pm_status pm_catalog_load_dir(pm_catalog* c, const char* dir);
/* kind = "recipes" (objeto o lista), "entries" (lista) o "categories". source = nombre para los mensajes de error;
 * default_category (puede ser NULL) se aplica a recetas/entradas sin 'category'. */
PM_API pm_status pm_catalog_load_json(pm_catalog* c, const char* kind, const char* json, const char* source,
                                      const char* default_category);
PM_API pm_status pm_catalog_categories(const pm_catalog* c, pm_buffer* out);   /* árbol {path,label_es,count,children} */
/* category NULL o "" = todo; recursive != 0 incluye subcategorías. Lista de {id,label_es,recipe,category,tags}. */
PM_API pm_status pm_catalog_list_entries(const pm_catalog* c, const char* category, int recursive, pm_buffer* out);
PM_API pm_status pm_catalog_entry_info(const pm_catalog* c, const char* entry_id, pm_buffer* out);
/* Esquema de parámetros de la entrada (formato de pm_archetype_schema, con el preset como valor por defecto). */
PM_API pm_status pm_catalog_entry_schema(const pm_catalog* c, const char* entry_id, pm_buffer* out);
PM_API pm_status pm_catalog_entry_animations(const pm_catalog* c, const char* entry_id, pm_buffer* out);
/* Construye el modelo: preset de la entrada + variación sembrada (si has_seed) + overrides_json (puede ser NULL).
 * px = tamaño del frame de destino (variable 'px' de las recetas; 0 = 32). */
PM_API pm_status pm_catalog_build_model(const pm_catalog* c, const char* entry_id, const char* overrides_json, int has_seed,
                                        uint64_t seed, int32_t px, pm_model** out);
/* Parámetros resueltos de la entrada (JSON {id: valor}): preset + variación sembrada (si has_seed) + overrides_json
 * (puede ser NULL). Son los valores con los que pm_catalog_build_model construiría el modelo. */
PM_API pm_status pm_catalog_entry_params(const pm_catalog* c, const char* entry_id, const char* overrides_json, int has_seed,
                                         uint64_t seed, pm_buffer* out);
/* Valida todo el catálogo (construye y renderiza cada entrada a 16/32/64 px) -> informe JSON. */
PM_API pm_status pm_catalog_validate(const pm_catalog* c, pm_buffer* report_json);
/* Animaciones de un modelo (JSON: name, kind, frames, fps, loop, effect). */
PM_API pm_status pm_model_animations(const pm_model* m, pm_buffer* out);

/* ---- sistema de tiles (hito 5a) ----
 * Recetas de tile (catalog/tiles, subcarpetas) y biomas (catalog/biomes). Entrada/salida JSON UTF-8; las imágenes
 * salen como PNG en pm_buffer. Un pm_tiles es de solo lectura tras cargarse. px debe ser 16, 32 o 64. */
PM_API pm_status pm_tiles_create(pm_tiles** out);
PM_API void pm_tiles_free(pm_tiles* t);
/* Carga las carpetas tiles y biomes de <dir> (dir = carpeta catalog/). */
PM_API pm_status pm_tiles_load_dir(pm_tiles* t, const char* dir);
/* kind = "recipes" (tiles, muros, rocas), "entries" (entradas de tile, hito 5b) o "biomes". */
PM_API pm_status pm_tiles_load_json(pm_tiles* t, const char* kind, const char* json, const char* source, const char* default_category);
PM_API pm_status pm_tiles_list(const pm_tiles* t, const char* category, pm_buffer* out);   /* [{id,label_es,kind,category,tags,...}] */
PM_API pm_status pm_tiles_biomes(const pm_tiles* t, pm_buffer* out);                       /* [{id,label_es,roles,states,props,...}] */
PM_API pm_status pm_tiles_schema(const pm_tiles* t, const char* recipe_id, pm_buffer* out);
/* Informe JSON de la validación completa (costuras, paleta cerrada, 16/32/64, 4 estados por bioma). */
PM_API pm_status pm_tiles_validate(const pm_tiles* t, pm_buffer* report_json);
/* Textura de una receta. meta_json: {frames,fps,tile_size,palette[]}; png: los frames en una tira horizontal. */
PM_API pm_status pm_tiles_render(const pm_tiles* t, const char* recipe_id, const char* overrides_json, uint64_t seed, int32_t px,
                                 pm_buffer* meta_json, pm_buffer* png);
/* Autotile de A sobre B (b_id NULL o "" = transparente). spec_json (puede ser NULL): mode blob47|corners16, style, inset, noise...
 * atlas_png = atlas, meta_json = piezas con máscara y posición, tres = TileSet Godot 4 (terrain_set 0, peering bits), puede ser NULL. */
PM_API pm_status pm_tiles_autotile(const pm_tiles* t, const char* a_id, const char* b_id, const char* spec_json, uint64_t seed, int32_t px,
                                   const char* res_path, pm_buffer* meta_json, pm_buffer* atlas_png, pm_buffer* tres);
/* Piezas de un muro 3/4 (tapas, frentes, ornamentos): hoja PNG + metadatos. height 1..3 (0 = la de la receta). */
PM_API pm_status pm_tiles_wall(const pm_tiles* t, const char* wall_id, const char* overrides_json, uint64_t seed, int32_t px, int32_t height,
                               pm_buffer* meta_json, pm_buffer* sheet_png);
/* ---- entradas de tile (hito 5b) ----
 * Presets con nombre (carpeta catalog/tile_entries, una subcarpeta por categoría): una receta de tile o de muro con parámetros y variación sembrada,
 * un ornamento de muro (ventana, puerta, arco...) o una pareja de autotile. Mismas convenciones que pm_catalog_*. */
PM_API pm_status pm_tiles_entries_categories(const pm_tiles* t, pm_buffer* out);   /* [{path,count}] */
/* category NULL o "" = todo; recursive != 0 incluye subcategorías. Lista de {id,label_es,recipe,kind,type,category,tags,...}. */
PM_API pm_status pm_tiles_entries_list(const pm_tiles* t, const char* category, int recursive, pm_buffer* out);
PM_API pm_status pm_tiles_entries_info(const pm_tiles* t, const char* entry_id, pm_buffer* out);
/* Esquema de parámetros de la entrada (formato de pm_tiles_schema con los valores de la entrada como defecto y su variación). */
PM_API pm_status pm_tiles_entries_schema(const pm_tiles* t, const char* entry_id, pm_buffer* out);
/* Parámetros resueltos (JSON {id: valor}): preset + variación sembrada (si has_seed) + overrides_json (puede ser NULL). */
PM_API pm_status pm_tiles_entries_params(const pm_tiles* t, const char* entry_id, const char* overrides_json, int has_seed, uint64_t seed,
                                         pm_buffer* out);
/* Construye la entrada a px (16, 32 o 64). png: tile = tira horizontal de frames; muro/ornamento = hoja de piezas; pareja = atlas
 * de autotile; vía = atlas 4x4. meta_json: {id,type,kind,tile_size,frames,fps,palette,params,...} (png y meta pueden ser NULL). */
PM_API pm_status pm_tiles_entries_render(const pm_tiles* t, const char* entry_id, const char* overrides_json, uint64_t seed, int32_t px,
                                         pm_buffer* meta_json, pm_buffer* png);

/* Paquete de un bioma. state = nuevo|gastado|musgoso|ruinas. */
PM_API pm_status pm_tiles_build_pack(const pm_tiles* t, const char* biome_id, const char* state, uint64_t seed, int32_t px, pm_tile_pack** out);
PM_API void pm_tile_pack_free(pm_tile_pack* p);
PM_API pm_status pm_tile_pack_meta(const pm_tile_pack* p, pm_buffer* out);                       /* JSON: terrenos, fuentes, tiles, paleta */
PM_API int32_t pm_tile_pack_source_count(const pm_tile_pack* p);
PM_API pm_status pm_tile_pack_source_png(const pm_tile_pack* p, int32_t index, pm_buffer* out);  /* atlas de la fuente */
PM_API pm_status pm_tile_pack_tileset_tres(const pm_tile_pack* p, const char* res_path, pm_buffer* out);
PM_API pm_status pm_tile_pack_preview_png(const pm_tile_pack* p, uint64_t seed, int32_t map_w, int32_t map_h, pm_buffer* out);

#ifdef __cplusplus
}
#endif
#endif /* PIXMOTOR_H */
