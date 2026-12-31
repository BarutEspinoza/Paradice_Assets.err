# © 2026 Byleem Codex.
class_name Mastil
extends RefCounted
## Dónde se puede amarrar: los mástiles construidos y la plaza de cada pueblo.

const TYPE := "mastil_amarre"
const DOCK := Vector2(0, 1.1)        # la cesta queda junto al palo, no dentro

static var _art: Dictionary = {}

## Puntos de amarre de los mástiles construidos.
static func built(w: World) -> Array:
	var res: Array = []
	for cc in w.diffs:
		for t in w.diffs[cc]["bld"]:
			if w.diffs[cc]["bld"][t]["type"] == TYPE:
				res.append(Vector2(t.x + 0.5, t.y + 0.5) + DOCK)
	if w.project.lit():      # la cima del Gran Faro
		res.append(w.project.center() + DOCK)
	return res

## Amarre del pueblo cercano, o null.
static func village(w: World, pos: Vector2, r: float) -> Variant:
	if w.gen < 2:
		return null
	var v := w.villages.nearest(pos, r + 8.0)
	if v.is_empty():
		return null
	var at := Vector2(v["pos"]) + Vector2(3.5, 3.5)
	return at if at.distance_to(pos) <= r else null

static func info() -> Dictionary:
	if _art.is_empty():
		_art = {"id": "eco_mastil", "tex": AireArte.mastil(), "frame_w": 32, "frame_h": 112, "anchor_px": [16, 108], "scale": 1.0,
			"views": 1, "anims": {"idle": {"row": 0, "frames": 1, "fps": 1}}, "size_m": [0.5, 0.5, 4.2], "category": "eco/estacion", "tags": []}
	return _art
