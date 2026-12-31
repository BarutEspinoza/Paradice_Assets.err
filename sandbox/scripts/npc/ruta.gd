# © 2026 Byleem Codex.
class_name NpcPath
extends RefCounted
## A* sobre casillas de 1 m. Las puertas y cancelas cerradas se pueden cruzar (la persona las abre);
## los suelos construidos (caminos) cuestan menos. No corta esquinas.

const MAX_NODES := 6000
const WALLS := ["muro", "ventana", "murete", "cerca", "poste"]
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]

## Coste de pisar la casilla, o 0 si no se puede.
static func coste(w: World, t: Vector2i) -> float:
	var wg := w.wg
	var lv := wg.level(t.x, t.y)
	if lv >= 1000 or wg.off_limits(t.x, t.y) or wg.solid_tile(t.x, t.y):
		return 0.0
	var res := 1.0
	var p: String = w.building.get_block(Vector3i(t.x, 0, t.y)).get("p", "")
	if p in WALLS:
		return 0.0
	if p == "puerta":
		return 2.0
	if not w.building.get_block(Vector3i(t.x, Building.FLOOR_H, t.y)).is_empty():
		res = 0.6
	elif wg.is_water_tile(t.x, t.y, lv):
		return 0.0
	var b := w.get_bld(t)
	if not b.is_empty():
		if b["type"] == "cancela":
			return 2.0
		if World.BUILD.get(b["type"], {}).get("solid", false):
			return 0.0
	var prop := w.prop_present(t)
	if not prop.is_empty() and w.prop_solid_r(prop) > 0.0:
		return 0.0
	return res

## ¿Hay una puerta o cancela cerrada en la casilla?
static func cerrada(w: World, t: Vector2i) -> bool:
	var blk := w.building.get_block(Vector3i(t.x, 0, t.y))
	if blk.get("p", "") == "puerta" and not blk.get("o", false):
		return true
	var gate := w.get_bld(t)
	return gate.get("type", "") == "cancela" and not gate.get("o", false)

## Casillas desde `from` (sin incluirla) hasta `to`, o hasta una vecina si `to` está ocupada. [] = sin camino;
## [from] = ya está. `memo` (casilla -> [coste, cerrada]) se puede compartir entre búsquedas para no preguntar
## dos veces al mundo; `peso` > 1 va más derecho al destino (mira menos casillas, camino algo menos corto).
static func buscar(w: World, from: Vector2i, to: Vector2i, abre: bool = true, tope: int = MAX_NODES,
		memo: Variant = null, peso: float = 1.0) -> Array:
	var cost_of: Dictionary = {} if memo == null else memo
	var goal_free := _cost(w, to, cost_of, abre) > 0.0
	if _arrived(from, to, goal_free):
		return [from]
	var prev := {from: from}
	var g := {from: 0.0}
	var heap: Array = []
	_push(heap, [_h(from, to) * peso, from])
	var n := 0
	while not heap.is_empty() and n < tope:
		var cur: Vector2i = _pop(heap)[1]
		n += 1
		if _arrived(cur, to, goal_free):
			var res: Array = []
			while cur != from:
				res.push_front(cur)
				cur = prev[cur]
			return res
		var lv := w.wg.level(cur.x, cur.y)
		for d in DIRS:
			var next: Vector2i = cur + d
			var c := _cost(w, next, cost_of, abre)
			if c <= 0.0:
				continue
			var step := 1.0
			if d.x != 0 and d.y != 0:      # en diagonal solo por campo abierto
				if c >= 2.0 or _cost(w, cur + Vector2i(d.x, 0), cost_of, abre) != 1.0 and _cost(w, cur + Vector2i(d.x, 0), cost_of, abre) != 0.6 \
						or _cost(w, cur + Vector2i(0, d.y), cost_of, abre) != 1.0 and _cost(w, cur + Vector2i(0, d.y), cost_of, abre) != 0.6:
					continue
				step = 1.414
			var dl := absi(w.wg.level(next.x, next.y) - lv)
			if dl > 1:
				continue
			if dl == 1:
				c += 1.5
			var t: float = g[cur] + step * c
			if t < float(g.get(next, INF)):
				g[next] = t
				prev[next] = cur
				_push(heap, [t + _h(next, to) * peso, next])
	return []

static func _arrived(t: Vector2i, to: Vector2i, goal_free: bool) -> bool:
	if goal_free:
		return t == to
	return t != to and absi(t.x - to.x) <= 1 and absi(t.y - to.y) <= 1

static func _cost(w: World, t: Vector2i, cache: Dictionary, abre: bool) -> float:
	var v: Variant = cache.get(t)
	if v == null:
		var c := coste(w, t)
		v = [c, c > 0.0 and cerrada(w, t)]
		cache[t] = v
	return 0.0 if v[1] and not abre else float(v[0])     # quien no abre puertas las trata como muro

static func _h(a: Vector2i, b: Vector2i) -> float:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	return (maxi(dx, dy) + 0.414 * mini(dx, dy)) * 0.9

static func _push(h: Array, v: Array) -> void:
	h.append(v)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if h[p][0] <= h[i][0]:
			break
		var tmp: Array = h[p]
		h[p] = h[i]
		h[i] = tmp
		i = p

static func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = last
	var i := 0
	while true:
		var m := i
		for k in [i * 2 + 1, i * 2 + 2]:
			if k < h.size() and h[k][0] < h[m][0]:
				m = k
		if m == i:
			return top
		var tmp: Array = h[m]
		h[m] = h[i]
		h[i] = tmp
		i = m
	return top
