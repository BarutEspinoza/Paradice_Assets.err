/* © 2026 Byleem Codex.
 * Prueba mínima (sirve también como binario de humo para WebAssembly/Emscripten y Android):
 * crea un humanoide, renderiza un frame y comprueba que hay píxeles opacos. */
#include <stdio.h>
#include <string.h>
#include "pixmotor.h"

int main(void) {
  pm_model* m = NULL;
  pm_renderer* r = NULL;
  uint8_t frame[32 * 32 * 4];
  int opaque = 0;
  size_t i;
  if (pm_model_from_archetype("humanoid", 1, 7, NULL, &m) != PM_OK) return 1;
  if (pm_renderer_create(m, "{\"preset\":\"paradice\"}", &r) != PM_OK) return 2;
  if (pm_render_frame(r, pm_renderer_find_clip(r, "walk"), 1, 0, frame, sizeof frame) != PM_OK) return 3;
  for (i = 3; i < sizeof frame; i += 4) opaque += frame[i] == 255;
  pm_renderer_free(r);
  pm_model_free(m);
  printf("pixmotor %s: %d pixeles opacos\n", pm_version(), opaque);
  return opaque > 50 ? 0 : 4;
}
