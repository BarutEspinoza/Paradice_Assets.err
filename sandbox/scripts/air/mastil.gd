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
		var img := Image.create_empty(24, 112, false, Image.FORMAT_RGBA8)
		var dark := Color("3a2616")
		var wood := Color("9a6a3c")
		img.fill_rect(Rect2i(9, 6, 6, 102), dark)
		img.fill_rect(Rect2i(10, 7, 3, 100), wood)
		for y in range(20, 100, 16):
			img.fill_rect(Rect2i(8, y, 8, 3), Color("4a4c54"))
		img.fill_rect(Rect2i(4, 104, 16, 6), dark)
		img.fill_rect(Rect2i(5, 104, 14, 3), wood)
		img.fill_rect(Rect2i(6, 2, 12, 5), Color("c0c4cc"))
		img.fill_rect(Rect2i(15, 8, 8, 10), Color("c8402c"))
		_art = {"id": "eco_mastil", "tex": ImageTexture.create_from_image(img), "frame_w": 24, "frame_h": 112, "anchor_px": [12, 108], "scale": 1.0,
			"views": 1, "anims": {"idle": {"row": 0, "frames": 1, "fps": 1}}, "size_m": [0.5, 0.5, 4.2], "category": "eco/estacion", "tags": []}
	return _art
