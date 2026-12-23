# © 2026 Byleem Codex.
class_name ToolTiers
extends RefCounted
## Golpes necesarios para romper cada recurso según el nivel de la herramienta (0 = imposible).
## Para añadir herramientas de madera, piedra o metal basta con registrarlas en TOOLS.

const HP := 1000      # puntos de vida de un recurso; cada golpe quita ceil(HP / golpes)
const TIERS := ["mano", "madera", "piedra", "metal"]     # de peor a mejor
const HITS := {
	"tree": {"mano": 14, "madera": 11, "piedra": 8, "metal": 4},
	"rock": {"mano": 14, "madera": 11, "piedra": 8, "metal": 4},
	"ore": {"mano": 0, "madera": 0, "piedra": 10, "metal": 5},
	"bush": {"mano": 1, "madera": 1, "piedra": 1, "metal": 1},
	"pebble": {"mano": 1, "madera": 1, "piedra": 1, "metal": 1},
	"twig": {"mano": 1, "madera": 1, "piedra": 1, "metal": 1},
}
## objeto del inventario -> nivel y recursos para los que sirve (las actuales cuentan como de piedra)
const TOOLS := {
	"hacha": {"tier": "piedra", "kinds": ["tree"]},
	"pico": {"tier": "piedra", "kinds": ["rock", "ore"]},
}

static func best_tier(inv: Dictionary, kind: String) -> String:
	var best := 0
	for item in TOOLS:
		if int(inv.get(item, 0)) > 0 and kind in TOOLS[item]["kinds"]:
			best = maxi(best, TIERS.find(TOOLS[item]["tier"]))
	return TIERS[best]

## Daño por golpe con lo que se lleve en el inventario (0 = no se puede).
static func damage(inv: Dictionary, kind: String) -> int:
	var h: int = HITS.get(kind, {}).get(best_tier(inv, kind), 0)
	return 0 if h <= 0 else ceili(float(HP) / h)
