# © 2026 Byleem Codex.
class_name SquadBoard
extends RefCounted
## Percepción y pizarra: cada uno sabe solo lo que ve u oye, o lo que le grita un compañero al alcance de la voz.
## Nada se usa antes del tiempo de reacción. No lee vida ni aguante de nadie.

var sq: Squads
var _los: Dictionary = {}       # par de casillas -> [bool, hasta cuándo]
var _tiles: Dictionary = {}     # casilla -> lo que tapa en ella (memoria de 1 s)
var _ground: Dictionary = {}    # media casilla -> altura del terreno (cara de calcular: se guarda más rato)
var _ground_at := 0.0

func _init(p_sq: Squads) -> void:
	sq = p_sq

## Vista con memoria corta (el rayo es caro). Los golpes y disparos vuelven a mirar sin memoria.
func sees_line(a: Vector2, b: Vector2) -> bool:
	var ka := Vector2i(floori(a.x * 2.0), floori(a.y * 2.0))
	var kb := Vector2i(floori(b.x * 2.0), floori(b.y * 2.0))
	var k: Vector4i = Vector4i(ka.x, ka.y, kb.x, kb.y) if ka < kb else Vector4i(kb.x, kb.y, ka.x, ka.y)
	var c: Array = _los.get(k, [])
	if not c.is_empty() and sq.clock < float(c[1]):
		return c[0]
	if _los.size() > 6000:
		_los.clear()
	var res := line(a, b)
	_los[k] = [res, sq.clock + 0.4 + randf() * 0.2]
	return res

func clear() -> void:
	_los.clear()
	_tiles.clear()
	_ground.clear()

## El mundo puede haber cambiado (puertas, muros): lo llaman las posiciones cada medio segundo.
func forget_world() -> void:
	_tiles.clear()
	if absf(sq.world.game_time - _ground_at) > 10.0 or _ground.size() > 40000:
		_ground_at = sq.world.game_time
		_ground.clear()

## Altura del terreno en ese punto (a media casilla).
func height(p: Vector2) -> float:
	var k := Vector2i(floori(p.x * 2.0), floori(p.y * 2.0))
	var v: Variant = _ground.get(k)
	if v == null:
		v = sq.world.wg.ground_h(p.x, p.y)
		_ground[k] = v
	return v

## [círculos de árboles [centro, radio], cajas [Rect2, y0, y1]] de la casilla y sus vecinas que tapan.
func _tile(t: Vector2i) -> Array:
	var v: Variant = _tiles.get(t)
	if v != null:
		return v
	var trees: Array = []
	var boxes: Array = []
	var pr := sq.world.prop_present(t)
	if not pr.is_empty() and pr["kind"] == "tree":
		trees = [World.prop_pos(pr), sq.world.prop_solid_r(pr)]
	for h in 3:
		var k := Vector3i(t.x, h, t.y)
		var blk := sq.world.building.get_block(k)
		if blk.is_empty() or not blk["p"] in EnemyDirector.BLOCKS_SIGHT:
			continue
		for o in sq.world.building.boxes_of(k, blk):
			boxes.append([Rect2(o[0] - o[2], o[1] - o[3], o[2] * 2.0, o[3] * 2.0), o[5], o[6]])
	v = [trees, boxes]
	_tiles[t] = v
	return v

## Lo mismo que `EnemyDirector.line_clear` (muros, ventanas, puertas, árboles, terreno), recorriendo solo las
## casillas que cruza la línea y recordando lo que hay en cada una.
func line(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var dist := d.length()
	if dist < 0.01:
		return true
	if dist > EnemyDirector.SIGHT_MAX:
		return false
	var ya := height(a) + 0.8
	var yb := height(b) + 0.8
	var top := maxf(ya, yb)
	var low := minf(ya, yb)
	var n := ceili(dist / 0.5)
	var side := d.orthogonal() / dist * 0.45
	var seen := {}
	for i in n + 1:
		var f := float(i) / n
		var q := a + d * f
		if i % 2 == 0 and height(q) > lerpf(ya, yb, f) + 0.2:
			return false
		for p in [q, q + side, q - side]:
			var t := Vector2i(floori(p.x), floori(p.y))
			if seen.has(t):
				continue
			seen[t] = true
			var it := _tile(t)
			var tree: Array = it[0]
			if not tree.is_empty() and Geometry2D.get_closest_point_to_segment(tree[0], a, b).distance_to(tree[0]) < float(tree[1]):
				return false
			for box in it[1]:
				if box[1] < top and box[2] > low and EnemyDirector._segment_box(a, b, box[0]):
					return false
	return true

## Mira y escucha. `foes` = rivales en pie.
func perceive(u: SquadUnit, foes: Array) -> void:
	var me := u.pos()
	var reach := Squads.cfg("vista_vigia_m" if u.role == "vigia" else "vista_m")
	reach *= sq.world.sky.sight_mult(me.x, me.y)
	var yaw: float = u.node.yaw
	if foes.size() > 7:          # basta con mirar a los más cercanos
		foes = foes.duplicate()
		foes.sort_custom(func(x, y): return x.pos().distance_squared_to(me) < y.pos().distance_squared_to(me))
		foes.resize(7)
	for f: SquadUnit in foes:
		var at := f.pos()
		var d := me.distance_to(at)
		var seen := false
		if d <= Squads.cfg("cerca_m"):
			seen = sees_line(me, at)
		elif d <= reach and (u.role == "vigia" or (u.known.is_empty() and d <= reach * 0.5) or u.known.has(f.key) or Combat.in_arc(me, yaw, at, Squads.cfg("cono_grados") / 2.0)):
			seen = sees_line(me, at)
		var heard: bool = not seen and d <= Squads.cfg("oido_m") and _noisy(f)
		if seen or heard:
			note(u, f.key, at, seen)
	for k in u.known.keys():
		var e: Dictionary = u.known[k]
		if sq.clock - float(e["seen_at"]) > Squads.cfg("olvido_s"):
			u.known.erase(k)
		elif sq.clock - float(e["seen_at"]) > 0.6:
			e["visible"] = false

func _noisy(f: SquadUnit) -> bool:
	if f.is_player():
		return sq.world.enemies.noise_of(f.node) > 0.0
	return f.node.moving or f.state() in ["windup", "attack"]

func note(u: SquadUnit, key: int, at: Vector2, visible: bool) -> void:
	var e: Dictionary = u.known.get(key, {})
	if e.is_empty():
		u.known[key] = {"pos": at, "seen_at": sq.clock, "visible": visible,
			"ready_at": sq.clock + randf_range(Squads.cfg("reaccion_min_s"), Squads.cfg("reaccion_max_s"))}
		return
	e["pos"] = at
	e["seen_at"] = sq.clock
	e["visible"] = e["visible"] or visible

## Lo que uno ve, lo grita: solo lo oyen los suyos al alcance de la voz (y reaccionan con retraso).
func share(u: SquadUnit, mates: Array) -> void:
	var voice := Squads.cfg("voz_m")
	var me := u.pos()
	for k in u.known:
		var e: Dictionary = u.known[k]
		if not e["visible"] or sq.clock < float(e["ready_at"]):
			continue
		for m: SquadUnit in mates:
			if m == u or m.pos().distance_to(me) > voice:
				continue
			var o: Dictionary = m.known.get(k, {})
			if o.is_empty() or float(o["seen_at"]) < float(e["seen_at"]):
				note(m, k, e["pos"], false)

## Lo que ya se puede usar (pasada la reacción).
func ready(u: SquadUnit, key: int) -> Variant:
	var e: Dictionary = u.known.get(key, {})
	if e.is_empty() or sq.clock < float(e["ready_at"]):
		return null
	return e
