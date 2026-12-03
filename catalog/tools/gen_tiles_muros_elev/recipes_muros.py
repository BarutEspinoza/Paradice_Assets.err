from lib import *
P = 'muros/muros_ext'
STONES = ["wall_stone", "wall_dark", "slate", "sandstone", "brick_brown", "cream", "flag", "cobble", "concrete", "cave_rock"]
def cap(ramp="cream", tone=0.66, sp=0.07): return {"type": "flat", "ramp": ramp, "tone": tone, "speckle": sp}
def corn(ramp, h=0.25): return {"ramp": ramp, "height": h}
def trim(ramp, h=0.28, b=3): return {"ramp": ramp, "height": h, "blocks": b}

# sillería: bloques grandes
recipe(P, "wall.ashlar", "Muro de sillería", ["muro", "piedra", "sillería", "castillo"],
  {"type": "bricks", "ramp": "$ramp", "gap_ramp": "mortar", "rows": "n", "cols": 1, "bond": "running", "mortar": 0.05, "tone": 0.6, "tone_var": 0.14, "surface": 0.06, "bevel": 0.28},
  {"height": 2, "cap": cap(), "cornice": corn("wall_stone", 0.27), "trim": trim("cream", 0.3, 3), "stone": "wall_stone"},
  [ramp_param(STONES, "wall_stone", label="Piedra"), int_param("n", "Hiladas por tile", 2, 5, 3)])
# mampostería irregular
recipe(P, "wall.rubble", "Muro de mampostería", ["muro", "piedra", "mampostería", "rústico"],
  {"type": "slabs", "ramp": "$ramp", "gap_ramp": "wall_stone", "cells": "n", "jitter": 0.7, "mortar": 0.06, "tone": 0.8, "tone_var": 0.18, "surface": 0.1, "bevel": 0.22},
  {"height": 2, "cap": cap("flag", 0.6, 0.1), "cornice": corn("wall_stone", 0.24), "trim": trim("flag", 0.26, 3), "stone": "wall_stone"},
  [ramp_param(STONES, "wall_stone", label="Piedra"), int_param("n", "Piedras por tile", 2, 5, 3)])
# piedra de río (cantos rodados)
recipe(P, "wall.river_stone", "Muro de piedra de río", ["muro", "piedra", "río", "rústico"],
  {"type": "cobble", "ramp": "$ramp", "gap_ramp": "wall_stone", "cells": "n", "mortar": 0.05, "tone": 0.8, "tone_var": 0.2, "dome": 0.3},
  {"height": 2, "cap": cap("cobble", 0.62, 0.08), "cornice": corn("cobble", 0.22), "trim": trim("cobble", 0.24, 3), "stone": "cobble"},
  [ramp_param(["cobble", "flag", "wall_stone", "sandstone", "gravel"], "cobble", label="Piedra"), int_param("n", "Cantos por tile", 3, 6, 4)])
# ladrillo con aparejos
recipe(P, "wall.brick_bond", "Muro de ladrillo con aparejo", ["muro", "ladrillo"],
  {"type": "bricks", "ramp": "$ramp", "gap_ramp": "mortar", "rows": "n", "cols": 2, "bond": "$bond", "mortar": 0.06, "tone_var": 0.18, "surface": 0.1, "bevel": 0.2, "chip": 0.0},
  {"height": 2, "cap": cap("flag", 0.62, 0.07), "cornice": corn("brick_brown", 0.25), "trim": trim("flag", 0.28, 4), "stone": "brick_brown"},
  [ramp_param(["brick", "brick_brown", "sandstone", "paint_white", "paint_yellow", "cream", "concrete"], "brick", label="Ladrillo"),
   int_param("n", "Hiladas por tile", 3, 6, 4),
   enum_param("bond", "Aparejo", [("running", "Soga"), ("stack", "Pila"), ("flemish", "Flamenco")], "running")])
# mármol de palacio
recipe(P, "wall.marble", "Muro de mármol", ["muro", "mármol", "palacio", "lujo"],
  {"type": "marble", "ramp": "$ramp", "gap_ramp": "$ramp", "n": "n", "veins": 2, "grout": 0.03, "vein_width": 0.05, "bevel": 0.16},
  {"height": 2, "cap": cap("marble", 0.8, 0.04), "cornice": corn("gold", 0.2), "trim": trim("marble", 0.28, 3), "stone": "marble", "metal": "gold", "frame": "gold", "glass": "glass"},
  [ramp_param(["marble", "marble_dark", "cream", "paint_white"], "marble", label="Mármol"), int_param("n", "Losas por tile", 1, 4, 2)])
# bloques de templo
recipe(P, "wall.temple", "Muro de templo", ["muro", "templo", "piedra", "sagrado"],
  {"type": "tiles", "pattern": "offset", "ramp": "$ramp", "ramp2": "$ramp", "n": "n", "gap_ramp": "mortar", "grout": 0.035, "bevel": 0.24, "tone_var": 0.14, "speckle": 0.06},
  {"height": 2, "cap": cap("sand", 0.7, 0.06), "cornice": corn("sandstone", 0.25), "trim": trim("sandstone", 0.3, 2), "frame": "gold", "stone": "sandstone"},
  [ramp_param(["sandstone", "cream", "wall_stone", "marble", "flag"], "sandstone", label="Piedra"), int_param("n", "Bloques por tile", 2, 4, 2)])
# troncos horizontales
recipe(P, "wall.logs", "Muro de troncos", ["muro", "madera", "troncos", "cabaña"],
  {"type": "planks", "ramp": "$ramp", "gap_ramp": "bark", "dir": "h", "boards": "n", "segments": 1, "mortar": 0.07, "nails": False, "grain": 0.2, "tone_var": 0.2, "bevel": 0.3},
  {"height": 2, "cap": cap("bark", 0.6, 0.1), "cornice": corn("bark", 0.27), "trim": trim("bark", 0.22, 2), "door": "wood", "stone": "wood"},
  [ramp_param(["wood", "wood_light", "bark"], "wood", label="Madera"), int_param("n", "Troncos por tile", 3, 5, 4)])
# entramado de madera y yeso
recipe(P, "wall.timber_frame", "Muro de entramado", ["muro", "entramado", "aldea", "yeso"],
  {"type": "tiles", "pattern": "$pat", "ramp": "$ramp", "ramp2": "$ramp", "n": "n", "gap_ramp": "$beam", "grout": 0.12, "bevel": 0.05, "tone_var": 0.08, "speckle": 0.1},
  {"height": 2, "cap": cap("cream", 0.6, 0.07), "cornice": corn("wood", 0.27), "trim": trim("wall_stone", 0.3, 3), "door": "wood", "frame": "wood", "stone": "cream"},
  [ramp_param(["cream", "paint_white", "sandstone", "cloth_linen", "paint_yellow"], "cream", label="Yeso"),
   ramp_param(["wood", "bark", "wood_light"], "wood", pid="beam", label="Vigas"),
   enum_param("pat", "Trazado", [("plain", "Cuadros"), ("diamond", "Cruces"), ("offset", "Tresbolillo")], "plain"),
   int_param("n", "Divisiones", 1, 4, 1)])
# adobe
recipe(P, "wall.adobe", "Muro de adobe", ["muro", "adobe", "desierto", "aldea"],
  {"type": "bricks", "ramp": "$ramp", "gap_ramp": "$ramp", "rows": "n", "cols": 1, "bond": "running", "mortar": 0.02, "tone": 0.55, "tone_var": 0.12, "surface": 0.3, "bevel": 0.35},
  {"height": 2, "cap": cap("sand", 0.72, 0.1), "cornice": corn("sandstone", 0.22), "trim": trim("sandstone", 0.24, 2), "door": "wood", "frame": "wood", "stone": "sandstone"},
  [ramp_param(["sandstone", "sand", "earth", "mud", "cream"], "sandstone", label="Adobe"), int_param("n", "Hiladas por tile", 2, 4, 3)])
# enlucido liso
recipe(P, "wall.stucco", "Muro enlucido", ["muro", "yeso", "enlucido", "casa"],
  {"type": "flat", "ramp": "$ramp", "tone": 0.62, "speckle": 0.14},
  {"height": 2, "cap": cap("cream", 0.66, 0.06), "cornice": corn("wood", 0.22), "trim": trim("wall_stone", 0.26, 3), "door": "wood", "frame": "wood", "stone": "cream"},
  [ramp_param(["cream", "paint_white", "paint_yellow", "sandstone", "cloth_linen", "cloth_teal", "cloth_green", "brick_brown"], "cream", label="Color")])
# tablones verticales (granero)
recipe(P, "wall.boards", "Muro de tablas verticales", ["muro", "madera", "tablas", "granero"],
  {"type": "planks", "ramp": "$ramp", "gap_ramp": "$gap", "dir": "v", "boards": "n", "segments": 1, "mortar": 0.05, "nails": False, "grain": 0.14, "tone_var": 0.2},
  {"height": 2, "cap": cap("wood", 0.6, 0.08), "cornice": corn("bark", 0.25), "trim": trim("wall_stone", 0.22, 3), "door": "wood", "stone": "wood_light"},
  [ramp_param(["wood_light", "wood", "bark", "brick", "brick_brown", "paint_white", "cloth_blue", "cloth_green"], "wood_light", label="Madera"),
   ramp_param(["wood", "bark", "brick_brown", "mortar"], "wood", pid="gap", label="Junta"), int_param("n", "Tablas por tile", 3, 7, 5)])
# listones horizontales (casa de campo)
recipe(P, "wall.siding", "Muro de listones horizontales", ["muro", "madera", "listones", "casa"],
  {"type": "planks", "ramp": "$ramp", "gap_ramp": "$gap", "dir": "h", "boards": "n", "segments": 1, "mortar": 0.06, "nails": False, "grain": 0.08, "tone_var": 0.1},
  {"height": 2, "cap": cap("wood", 0.62, 0.08), "cornice": corn("bark", 0.25), "trim": trim("flag", 0.24, 3), "door": "wood", "stone": "wood_light"},
  [ramp_param(["wood_light", "wood", "paint_white", "paint_yellow", "cloth_blue", "cloth_green", "cloth_red", "cloth_teal", "cream"], "wood_light", label="Pintura"),
   ramp_param(["wood", "bark", "mortar", "wall_stone"], "wood", pid="gap", label="Junta"), int_param("n", "Listones por tile", 3, 6, 4)])
# hielo
recipe(P, "wall.ice", "Muro de hielo", ["muro", "hielo", "nieve", "frío"],
  {"type": "ice", "ramp": "$ramp", "fissures": 0.7, "sheen": 0.6},
  {"height": 2, "cap": {"type": "snow", "ramp": "snow", "drifts": 0.5, "sparkle": 0.6}, "cornice": corn("snow", 0.22), "trim": trim("ice", 0.24, 3), "glass": "glass", "stone": "ice", "frame": "iron"},
  [ramp_param(["ice", "snow", "water_deep"], "ice", label="Hielo")])
# bloques de nieve
recipe(P, "wall.snow_block", "Muro de bloques de nieve", ["muro", "nieve", "frío", "iglú"],
  {"type": "bricks", "ramp": "$ramp", "gap_ramp": "ice", "rows": "n", "cols": 2, "bond": "running", "mortar": 0.05, "tone": 0.7, "tone_var": 0.1, "surface": 0.05, "bevel": 0.3},
  {"height": 2, "cap": {"type": "snow", "ramp": "snow", "drifts": 0.6, "sparkle": 0.5}, "cornice": corn("snow", 0.22), "trim": trim("ice", 0.24, 3), "stone": "snow"},
  [ramp_param(["snow", "ice"], "snow", label="Nieve"), int_param("n", "Hiladas por tile", 2, 4, 3)])
# roca natural de cueva
recipe(P, "wall.cave", "Muro de roca de cueva", ["muro", "cueva", "roca"],
  {"type": "cave_rock", "ramp": "$ramp", "gap_ramp": "$ramp", "cells": "n", "jitter": 0.9, "mortar": 0.06, "tone_var": 0.25, "surface": 0.3},
  {"height": 2, "cap": {"type": "gravel", "ramp": "gravel", "cells": 10}, "cornice": False, "trim": False, "stone": "cave_rock"},
  [ramp_param(["cave_rock", "slate", "wall_dark", "wall_stone", "sandstone", "earth", "mud"], "cave_rock", label="Roca"), int_param("n", "Bloques por tile", 2, 5, 3)])
# mina apuntalada
recipe(P, "wall.mine_shored", "Muro de mina apuntalada", ["muro", "mina", "madera", "roca"],
  {"type": "cave_rock", "ramp": "$ramp", "gap_ramp": "$ramp", "cells": "n", "jitter": 0.9, "mortar": 0.06, "tone_var": 0.25, "surface": 0.3},
  {"height": 2, "cap": {"type": "gravel", "ramp": "gravel", "cells": 10}, "cornice": corn("wood", 0.27), "trim": trim("wood", 0.3, 2), "frame": "wood", "door": "wood", "stone": "gravel", "pillar": "wood"},
  [ramp_param(["cave_rock", "slate", "wall_dark", "earth", "mud", "sandstone"], "cave_rock", label="Roca"), int_param("n", "Bloques por tile", 2, 5, 3)])
# chapa ondulada
recipe(P, "wall.corrugated", "Muro de chapa ondulada", ["muro", "industrial", "chapa", "fábrica"],
  {"type": "planks", "ramp": "$ramp", "gap_ramp": "$gap", "dir": "v", "boards": "n", "segments": 1, "mortar": 0.08, "nails": False, "grain": 0.04, "tone_var": 0.12, "bevel": 0.3},
  {"height": 2, "cap": cap("concrete", 0.7, 0.06), "cornice": corn("iron", 0.2), "trim": trim("concrete", 0.24, 4), "metal": "iron", "frame": "iron", "door": "iron", "stone": "metal"},
  [ramp_param(["metal", "iron", "wall_stone", "brick", "cloth_green", "cloth_blue", "paint_yellow"], "metal", label="Chapa"),
   ramp_param(["iron", "slate", "mortar"], "iron", pid="gap", label="Junta"), int_param("n", "Ondas por tile", 4, 8, 6)])
# paneles metálicos
recipe(P, "wall.panels", "Muro de paneles metálicos", ["muro", "industrial", "metal", "panel"],
  {"type": "tiles", "pattern": "$pat", "ramp": "$ramp", "ramp2": "$ramp", "n": "n", "gap_ramp": "slate", "grout": 0.06, "bevel": 0.25, "tone_var": 0.08, "speckle": 0.1},
  {"height": 2, "cap": cap("concrete", 0.7, 0.06), "cornice": corn("iron", 0.22), "trim": trim("iron", 0.26, 2), "metal": "iron", "frame": "iron", "door": "iron", "stone": "metal"},
  [ramp_param(["iron", "metal", "slate", "concrete", "rail"], "iron", label="Metal"),
   enum_param("pat", "Trazado", [("plain", "Cuadros"), ("offset", "Tresbolillo"), ("checker", "Damero")], "plain"), int_param("n", "Paneles", 2, 4, 2)])
# vidrio moderno
recipe(P, "wall.glass", "Muro cortina de vidrio", ["muro", "moderno", "vidrio", "oficina"],
  {"type": "tiles", "pattern": "plain", "ramp": "$ramp", "ramp2": "$ramp", "n": "n", "gap_ramp": "iron", "grout": 0.07, "bevel": 0.12, "tone_var": 0.12, "speckle": 0.08},
  {"height": 2, "cap": cap("concrete", 0.78, 0.05), "cornice": corn("iron", 0.2), "trim": trim("concrete", 0.26, 3), "frame": "iron", "glass": "glass", "door": "iron", "metal": "iron", "stone": "concrete"},
  [ramp_param(["glass", "water", "cloth_teal", "cloth_blue"], "glass", label="Vidrio"), int_param("n", "Paños", 2, 4, 2)])
# cristal mágico
recipe(P, "wall.crystal", "Muro de cristal mágico", ["muro", "mágico", "cristal"],
  {"type": "tiles", "pattern": "offset", "ramp": "$ramp", "ramp2": "$ramp", "n": "n", "gap_ramp": "$edge", "grout": 0.06, "bevel": 0.3, "tone_var": 0.25, "speckle": 0.14},
  {"height": 2, "cap": cap("glass", 0.8, 0.14), "cornice": corn("cloth_purple", 0.22), "trim": trim("cloth_purple", 0.26, 3), "glass": "glass", "metal": "gold", "frame": "gold", "stone": "cloth_purple"},
  [ramp_param(["cloth_purple", "cloth_teal", "glass", "ice", "cloth_blue"], "cloth_purple", label="Cristal"),
   ramp_param(["cloth_purple", "cloth_teal", "marble_dark", "slate", "iron"], "marble_dark", pid="edge", label="Engaste"),
   int_param("n", "Facetas", 2, 4, 4)])
# muro vivo élfico
recipe(P, "wall.living", "Muro vivo élfico", ["muro", "élfico", "vegetal", "bosque"],
  {"type": "hedge", "ramp": "$ramp", "cells": "n", "jitter": 0.7, "berries": 0.0, "glint": 0.14},
  {"height": 2, "cap": {"type": "grass", "ramp": "grass", "tufts": 14, "mottle": 0.3}, "cornice": corn("moss", 0.24), "trim": trim("wood", 0.26, 3), "door": "wood", "frame": "wood_light", "stone": "leaf_green"},
  [ramp_param(["leaf_green", "leaf_dark", "grass_dark", "moss", "leaf_autumn"], "leaf_green", label="Follaje"), int_param("n", "Hojas por tile", 3, 7, 5)])
# frente de tapial / piedra seca en terrazas
recipe(P, "wall.dry_stone", "Muro de piedra seca", ["muro", "piedra", "rústico", "bancal"],
  {"type": "cobble", "ramp": "$ramp", "gap_ramp": "wall_stone", "cells": "n", "mortar": 0.09, "tone": 0.65, "tone_var": 0.25, "dome": 0.2, "jitter": 0.9},
  {"height": 2, "cap": {"type": "grass", "ramp": "grass_dry", "tufts": 12, "mottle": 0.3}, "cornice": False, "trim": False, "stone": "flag"},
  [ramp_param(["flag", "cobble", "wall_stone", "gravel", "sandstone"], "flag", label="Piedra"), int_param("n", "Piedras por tile", 3, 6, 4)])
