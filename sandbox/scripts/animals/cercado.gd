# © 2026 Byleem Codex.
class_name Cercado
extends RefCounted
## Cercados: casillas conectadas sin cruzar cercas, muros, puertas ni cancelas cerradas. Si caben en `cercado_max`
## es un cercado cerrado; si no, campo abierto. Se recalcula cada segundo (y al abrir una cancela).

const WALLS := ["cerca", "muro", "murete", "ventana", "poste", "puerta"]
const DIR4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const GRASS := ["pradera", "bosque", "pantano", "sabana"]

var world: World
var _cache: Dictionary = {}    # casilla -> {closed, tiles, blds, water, grass}

func invalidate() -> void:
	_cache.clear()

func wall(t: Vector2i) -> bool:
	var b := world.building.get_block(Vector3i(t.x, 0, t.y))
	if not b.is_empty() and b["p"] in WALLS and not b.get("o", false):
		return true
	var d := world.get_bld(t)
	return d.get("type", "") == "cancela" and not d.get("o", false)

func passable(t: Vector2i) -> bool:
	return not wall(t) and not world.wg.tile_is_water(t.x + 0.5, t.y + 0.5)

func region(t: Vector2i) -> String:
	var wg := world.wg
	if wg.gen >= 2:
		return WorldGen.REGION_NAMES[wg.region_at(t.x, t.y)]
	return String(wg.biome_ids[wg.biome_index(t.x, t.y)])

func at(start: Vector2i) -> Dictionary:
	if _cache.has(start):
		return _cache[start]
	var max_n := int(AnimalDirector.cfg("cercado_max"))
	var res := {"closed": false, "tiles": {start: true}, "blds": [], "water": false, "grass": region(start) in GRASS}
	var queue: Array = [start]
	var i := 0
	while i < queue.size() and queue.size() <= max_n:
		var c: Vector2i = queue[i]
		i += 1
		if not world.get_bld(c).is_empty():
			res["blds"].append(c)
		for d in DIR4:
			var n: Vector2i = c + d
			if res["tiles"].has(n) or wall(n):
				continue
			if world.wg.tile_is_water(n.x + 0.5, n.y + 0.5):
				res["water"] = true
				continue
			res["tiles"][n] = true
			queue.append(n)
	res["closed"] = queue.size() <= max_n
	for c in queue:
		_cache[c] = res
	return res

## Camino de casillas (sin la de partida) rodeando cercas; [] si no lo hay a la vista.
func path(from: Vector2i, to: Vector2i, max_n: int = 600) -> Array:
	var prev := {from: from}
	var queue: Array = [from]
	var i := 0
	while i < queue.size() and i < max_n:
		var c: Vector2i = queue[i]
		i += 1
		if c == to:
			var res: Array = []
			while c != from:
				res.push_front(c)
				c = prev[c]
			return res
		for d in DIR4:
			var n: Vector2i = c + d
			if not prev.has(n) and passable(n):
				prev[n] = c
				queue.append(n)
	return []
