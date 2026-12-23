/* © 2026 Byleem Codex.
 * Prueba del API C compilada como C11: cabecera válida en C, errores sin excepciones, búferes explícitos. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "pixmotor.h"

static int fails = 0, checks = 0;
#define CHECK(c)                                                         \
  do {                                                                   \
    checks++;                                                            \
    if (!(c)) {                                                          \
      fails++;                                                           \
      fprintf(stderr, "FALLO %s:%d: %s (%s)\n", __FILE__, __LINE__, #c, pm_last_error()); \
    }                                                                    \
  } while (0)

int main(void) {
  pm_model* m = NULL;
  pm_renderer* r = NULL;
  pm_buffer buf = {NULL, 0};
  CHECK(pm_api_version() == PM_API_VERSION);
  CHECK(strcmp(pm_version(), "1.0.0") == 0);
  CHECK(pm_archetype_count() == 18);
  CHECK(strcmp(pm_archetype_name(3), "humanoid") == 0);

  /* errores: devuelven códigos, nunca abortan */
  CHECK(pm_model_from_json("{ no es json", 0, &m) == PM_ERR_PARSE);
  CHECK(m == NULL);
  CHECK(pm_model_from_json("{\"bones\":{}}", 0, &m) == PM_ERR_ASSET);
  CHECK(pm_model_from_archetype("dragon", 0, 0, NULL, &m) == PM_ERR_UNKNOWN_ARCHETYPE);
  CHECK(pm_model_from_archetype(NULL, 0, 0, NULL, &m) == PM_ERR_INVALID_ARG);
  CHECK(pm_archetype_sample_json("humanoid", 1, NULL) == PM_ERR_INVALID_ARG);
  CHECK(strlen(pm_last_error()) > 0);

  /* variantes por semilla */
  CHECK(pm_variant_seed(3, 5) == 3005u);
  CHECK(pm_archetype_sample_json("pig", pm_variant_seed(1, 2), &buf) == PM_OK);
  CHECK(buf.size > 10 && buf.data[buf.size] == 0 && strstr((const char*)buf.data, "\"coat\"") != NULL);
  pm_buffer_free(&buf);
  CHECK(buf.data == NULL && buf.size == 0);
  pm_buffer_free(&buf); /* idempotente */

  /* modelo + renderer */
  CHECK(pm_model_from_archetype("humanoid", 1, 42, "{\"hat\":\"cap\"}", &m) == PM_OK);
  CHECK(strcmp(pm_model_name(m), "humanoid") == 0);
  CHECK(pm_renderer_create(m, "{\"preset\":\"paradice\",\"bogus\":1}", &r) == PM_ERR_INVALID_ARG);
  CHECK(r == NULL);
  CHECK(pm_renderer_create(m, "{\"preset\":\"paradice\"}", &r) == PM_OK);
  int32_t w = 0, h = 0;
  CHECK(pm_renderer_frame_size(r, &w, &h) == PM_OK && w == 32 && h == 32);
  CHECK(pm_renderer_direction_count(r) == 8);
  CHECK(pm_renderer_clip_count(r) == 9);
  int32_t walk = pm_renderer_find_clip(r, "walk");
  CHECK(walk == 0);
  CHECK(pm_renderer_find_clip(r, "volar") == -1);
  pm_clip_info ci;
  CHECK(pm_renderer_clip_info(r, walk, &ci) == PM_OK && ci.frames == 6 && ci.loop == 1 && strcmp(ci.kind, "gait") == 0);
  pm_direction_info di;
  CHECK(pm_renderer_direction_info(r, 2, &di) == PM_OK && strcmp(di.name, "right") == 0 && di.azimuth_deg == -90.0);

  uint8_t frame[32 * 32 * 4];
  CHECK(pm_render_frame(r, walk, 0, 0, frame, sizeof frame) == PM_OK);
  CHECK(pm_render_frame(r, walk, 0, 0, frame, 16) == PM_ERR_BUFFER_TOO_SMALL);
  CHECK(pm_render_frame(r, walk, 99, 0, frame, sizeof frame) == PM_ERR_INVALID_ARG);
  CHECK(pm_render_phase(r, 99, 0.0, 0.0, NAN, frame, sizeof frame) == PM_ERR_NOT_FOUND);
  CHECK(pm_render_frame(r, 99, 0, 0, frame, sizeof frame) == PM_ERR_INVALID_ARG);
  int opaque = 0;
  for (size_t i = 3; i < sizeof frame; i += 4) opaque += frame[i] == 255;
  CHECK(opaque > 50);

  /* azimut y elevación arbitrarios, fase continua */
  CHECK(pm_render_phase(r, walk, 0.37, 17.5, 55.0, frame, sizeof frame) == PM_OK);
  CHECK(pm_render_phase(r, walk, NAN, 0.0, NAN, frame, sizeof frame) == PM_ERR_INVALID_ARG);

  /* reconfigurar: otra vista y 4 direcciones con el mismo manejador */
  CHECK(pm_renderer_reconfigure(r, "{\"view\":\"side\",\"dirs\":4,\"size\":64}") == PM_OK);
  CHECK(pm_renderer_frame_size(r, &w, &h) == PM_OK && w == 64);
  CHECK(pm_renderer_direction_count(r) == 4);
  CHECK(pm_sheet_size(r, -1, &w, &h) == PM_OK && h == 64 * 4 * pm_renderer_clip_count(r));

  /* exportación */
  CHECK(pm_export_metadata_json(r, "demo", &buf) == PM_OK);
  CHECK(strstr((const char*)buf.data, "\"combined_sheet\": \"demo_sheet.png\"") != NULL);
  pm_buffer_free(&buf);
  CHECK(pm_export_godot_tres(r, "demo", "res://sprites/", &buf) == PM_OK);
  CHECK(strstr((const char*)buf.data, "path=\"res://sprites/demo_sheet.png\"") != NULL);
  pm_buffer_free(&buf);
  uint8_t px[4 * 4 * 4];
  memset(px, 200, sizeof px);
  CHECK(pm_encode_png(px, 4, 4, &buf) == PM_OK);
  CHECK(buf.size > 8 && memcmp(buf.data, "\x89PNG\r\n\x1a\n", 8) == 0);
  pm_buffer_free(&buf);
  CHECK(pm_model_to_json(m, &buf) == PM_OK && buf.size > 100);
  pm_buffer_free(&buf);

  pm_renderer_free(r);
  pm_model_free(m);
  pm_renderer_free(NULL); /* no-op */
  printf("test_capi: %d comprobaciones, %d fallos\n", checks, fails);
  return fails ? 1 : 0;
}
