# © 2026 Byleem Codex.
class_name ToolTiers
extends RefCounted
## Golpes necesarios para romper cada recurso según el nivel de la herramienta (0 = imposible).
## Los números están en data/economia.json ("golpes" y "herramientas").

const HP := 1000      # puntos de vida de un recurso; cada golpe quita ceil(HP / golpes)
const TIERS := ["mano", "madera", "piedra", "hierro", "acero"]     # de peor a mejor
const TOOL_FOR := {"tree": "hacha", "rock": "pico", "ore": "pico", "cavar": "pala"}
static var HITS: Dictionary = _load()

static func _load() -> Dictionary:
	var res := {}
	for k in Economy.data["golpes"]:
		var row := {}
		for i in TIERS.size():
			row[TIERS[i]] = int(Economy.data["golpes"][k][i])
		res[k] = row
	return res

static func best_tier(inv: Dictionary, kind: String) -> String:
	var i := Inv.best_tool(inv, TOOL_FOR.get(kind, "-"))
	return "mano" if i < 0 else String(Economy.tool_of(inv["s"][i]["id"])["nivel"])

## Daño por golpe con lo que se lleve en el inventario (0 = no se puede).
static func damage(inv: Dictionary, kind: String) -> int:
	var h: int = HITS.get(kind, {}).get(best_tier(inv, kind), 0)
	return 0 if h <= 0 else ceili(float(HP) / h)
