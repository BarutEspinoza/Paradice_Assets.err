from lib import *
def cap(ramp="cream", tone=0.66, sp=0.07): return {"type": "flat", "ramp": ramp, "tone": tone, "speckle": sp}
PF = 'muros/vallas_ext'
recipe(PF, "wall.hedge_x", "Seto ornamental", ["seto", "jardín", "verde"],
  {"type": "hedge", "ramp": "$ramp", "cells": "n", "jitter": "jit", "berries": "berries", "berry_ramp": "$flower", "glint": 0.1},
  {"height": 1, "cap": {"type": "grass", "ramp": "grass_dark", "tufts": 10, "mottle": 0.3}, "cornice": False, "trim": False, "stone": "wood"},
  [ramp_param(["leaf_green", "grass", "grass_dark", "moss", "leaf_autumn", "grass_dry", "grass_swamp"], "leaf_green", label="Follaje"),
   ramp_param(["cloth_red", "cloth_ochre", "cloth_purple", "cloth_blue", "paint_white", "paint_yellow", "cloth_teal"], "cloth_red", pid="flower", label="Flor o baya"),
   int_param("n", "Matas por tile", 3, 8, 5), float_param("jit", "Irregularidad", 0.2, 1.0, 0.8), float_param("berries", "Flores/bayas", 0, 0.6, 0.0)])
recipe(PF, "wall.iron_fence", "Reja de hierro", ["reja", "hierro", "valla", "ciudad"],
  {"type": "fence", "style": "pickets", "ramp": "$ramp", "gap_ramp": "shadow", "n": "n", "tone_var": 0.15, "grain": 0.1},
  {"height": 1, "cap": cap("concrete", 0.72, 0.06), "cornice": False, "trim": False, "metal": "iron", "stone": "iron"},
  [ramp_param(["iron", "metal", "bronze", "rail", "slate"], "iron", label="Metal"), int_param("n", "Barrotes por tile", 3, 8, 6)])
recipe(PF, "wall.wire_fence", "Alambrada", ["alambrada", "valla", "granja", "campo"],
  {"type": "fence", "style": "rails", "ramp": "$ramp", "gap_ramp": "shadow", "n": "n", "tone": 0.6, "tone_var": 0.1, "grain": 0.1},
  {"height": 1, "cap": cap("earth", 0.62, 0.1), "cornice": False, "trim": False, "stone": "iron"},
  [ramp_param(["iron", "metal", "rail", "slate"], "iron", label="Metal"), int_param("n", "Postes por tile", 2, 6, 4)])

PC = 'elevacion/cliffs_ext'
def cliff(rid, label, tags, ramps, dflt, capd, h, tone=None, layers=3, blocks=3, stone="earth"):
    g = {"type": "cliff", "ramp": "$ramp", "layers": "layers", "blocks": "blocks"}
    if tone: g["tone"] = tone
    recipe(PC, rid, label, tags, g, {"height": h, "cap": capd, "cornice": False, "trim": False, "stone": stone},
      [ramp_param(ramps, dflt, label="Roca"), int_param("layers", "Estratos", 2, 5, layers), int_param("blocks", "Bloques por estrato", 2, 5, blocks)])
cliff("wall.cliff_snow", "Acantilado nevado", ["acantilado", "nieve", "elevación"], ["snow", "ice", "slate", "earth"], "ice",
      {"type": "snow", "ramp": "snow", "drifts": 0.5, "sparkle": 0.5}, 1, stone="ice")
cliff("wall.cliff_sand", "Acantilado de arena", ["acantilado", "desierto", "elevación"], ["sandstone", "sand", "earth", "brick_brown"], "sandstone",
      {"type": "sand", "ramp": "sand", "ripples": 3}, 1, stone="sandstone")
cliff("wall.cliff_dry", "Acantilado de pasto seco", ["acantilado", "estepa", "elevación"], ["earth", "mud", "sandstone", "gravel"], "earth",
      {"type": "grass", "ramp": "grass_dry", "tufts": 12, "mottle": 0.3}, 1)
cliff("wall.cliff_swamp", "Acantilado de pantano", ["acantilado", "pantano", "elevación"], ["mud", "bog", "earth"], "mud",
      {"type": "grass", "ramp": "grass_swamp", "tufts": 14, "mottle": 0.3}, 1, stone="earth")
cliff("wall.cliff_cave", "Acantilado de cueva", ["acantilado", "cueva", "elevación"], ["cave_rock", "slate", "wall_dark", "mud"], "cave_rock",
      {"type": "flat", "ramp": "cave_rock", "tone": 0.45, "speckle": 0.14}, 1, tone=0.5, stone="cave_rock")
cliff("wall.cliff_rock_grass", "Acantilado de roca con pasto", ["acantilado", "montaña", "elevación"], ["slate", "wall_stone", "wall_dark", "cave_rock", "flag"], "wall_stone",
      {"type": "grass", "ramp": "grass", "tufts": 14, "mottle": 0.3}, 2, tone=0.55, stone="cave_rock")
cliff("wall.cliff_earth_gravel", "Acantilado de tierra con grava", ["acantilado", "cantera", "elevación"], ["earth", "mud", "sandstone", "cobble"], "earth",
      {"type": "gravel", "ramp": "gravel", "cells": 10}, 1)
cliff("wall.cliff_dirt_top", "Acantilado de tierra con tapa de tierra", ["acantilado", "tierra", "elevación"], ["earth", "mud", "sandstone", "brick_brown"], "earth",
      {"type": "dirt", "ramp": "earth", "mottle": 0.3, "pebbles": 5}, 1)
