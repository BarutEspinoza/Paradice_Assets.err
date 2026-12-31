# © 2026 Byleem Codex.
class_name SquadSpots
extends RefCounted
## Dónde ponerse y cómo llegar: formación, casillas puntuadas (línea, cobertura, altura, escape, aliados) y
## caminar sin atravesar nada.

var sq: Squads
var _cost: Dictionary = {}      # casilla -> coste (memoria corta)
var _solids: Dictionary = {}    # casilla -> obstáculos cercanos (memoria corta)
var _t := 0.0
var _far: Dictionary = {}       # casilla -> [coste, cerrada] para buscar caminos (memoria más larga)
var _far_t := 0.0
var _failed: Dictionary = {}    # destino -> [hasta cuándo, desde dónde]: no repetir enseguida una búsqueda sin salida
var paths_left := 0

func _init(p_sq: Squads) -> void:
	sq = p_sq

func clear() -> void:
	_cost.clear()
	_solids.clear()

## Algo se ha construido o roto: los caminos hay que volver a mirarlos.
func forget_paths() -> void:
	clear()
	_far.clear()
	_failed.clear()

func _find(from: Vector2i, to: Vector2i, doors: bool) -> Array:
	var bad: Array = _failed.get(to, [])
	if not bad.is_empty() and sq.clock < bad[0] and Vector2(bad[1] - from).length() <= 3.0:
		return []
	var res := NpcPath.buscar(sq.world, from, to, doors, int(Squads.cfg("ruta_nodos")), _far, Squads.cfg("ruta_peso"))
	if res.is_empty():
		_failed[to] = [sq.clock + 4.0, from]
	return res

func tick(dt: float) -> void:
	paths_left = int(Squads.cfg("rutas_por_paso"))
	_far_t += dt
	if _far_t >= 5.0:
		_far_t = 0.0
		_far.clear()
	_t += dt
	if _t >= 1.0:
		_t = 0.0
		clear()
		sq.board.forget_world()

## Coste de pisar una casilla. `doors` = puede abrir puertas cerradas (los enemigos no).
func cost(t: Vector2i, doors: bool) -> float:
	var v: Variant = _cost.get(t)
	if v == null:
		var c := NpcPath.coste(sq.world, t)
		v = [c, c > 0.0 and NpcPath.cerrada(sq.world, t)]
		_cost[t] = v
	return 0.0 if v[1] and not doors else float(v[0])

static func tile(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.y))

func open_at(p: Vector2, doors: bool = false) -> bool:
	return cost(tile(p), doors) > 0.0

## ¿Se puede ir en línea recta? (mira también los bordes del cuerpo)
func straight(a: Vector2, b: Vector2, doors: bool) -> bool:
	var d := b - a
	var n := ceili(d.length() / 0.4)
	if n <= 0:
		return true
	var side := d.orthogonal().normalized() * Movement.RAD
	var lv := sq.world.wg.level(floori(a.x), floori(a.y))
	for i in range(1, n + 1):
		var q := a + d * (float(i) / n)
		if not open_at(q, doors) or (i < n and (not open_at(q + side, doors) or not open_at(q - side, doors))):
			return false
		var l := sq.world.wg.level(floori(q.x), floori(q.y))
		if absi(l - lv) > 1:
			return false
		lv = l
	return true

func _near_solids(x: float, z: float) -> Array:
	var k := Vector2i(floori(x), floori(z))
	var v: Variant = _solids.get(k)
	if v == null:
		v = sq.world.solids_near(x, z)
		_solids[k] = v
	return v

## Avanza hacia `goal`. Devuelve true si se ha movido.
func walk(u: SquadUnit, goal: Vector2, speed: float, dt: float) -> bool:
	# a 30 pasos por segundo basta: a 60 se junta de dos en dos
	u.walk_t += dt
	if u.walk_t < 0.03:
		return u.walked
	dt = minf(u.walk_t, 0.1)
	u.walk_t = 0.0
	u.walked = _walk(u, goal, speed, dt)
	return u.walked

func _walk(u: SquadUnit, goal: Vector2, speed: float, dt: float) -> bool:
	var me := u.pos()
	if me.distance_to(goal) <= 0.25:
		return false
	var doors := u.side == "aliados" and u.is_npc()
	var to := goal
	if sq.clock >= u.line_at or u.line_to.distance_squared_to(goal) > 1.0:     # mirar la recta, de vez en cuando
		u.line_at = sq.clock + 0.25 + randf() * 0.15
		u.line_to = goal
		u.direct = me.distance_to(goal) < 14.0 and straight(me, goal, false)
	if u.direct:
		u.path = []
	else:
		var gt := tile(goal)
		if (u.path.is_empty() or (u.path_to - gt).length() > 1.5) and sq.clock - u.path_at > (3.0 if u.path.is_empty() else 1.0) and paths_left > 0:
			paths_left -= 1
			u.path_at = sq.clock
			u.path_to = gt
			u.path = _find(tile(me), gt, doors)
		if u.path.is_empty():
			return false           # sin camino (puerta cerrada, muro): no se empuja contra él
		var next: Vector2i = u.path[0]
		to = Vector2(next.x + 0.5, next.y + 0.5)
		if me.distance_to(to) < 0.35:
			u.path.pop_front()
			if u.path.is_empty():
				return false
			next = u.path[0]
			to = Vector2(next.x + 0.5, next.y + 0.5)
		if doors:
			sq.world.npcs._open_door(u.node, next)
	var dir := (to - me).normalized()
	for o: SquadUnit in sq.near_units(me):
		if o != u and not o.down():
			var away := me - o.pos()
			var l := away.length()
			if l < 0.7 and l > 0.001:
				dir += away / l * (0.7 - l) * 1.5
	dir = dir.limit_length(1.0)
	var st: Movement.State = u.node.st
	var step := minf(speed * dt, me.distance_to(to))
	var v := dir * step
	var front := me + v + v.normalized() * Movement.RAD
	if (u.direct or not u.path.is_empty()) and open_at(front, doors) and open_at(me + v, doors):
		# camino ya comprobado casilla a casilla: basta avanzar (la física completa es cara y no hace falta)
		st.x += v.x
		st.z += v.y
		st.y = sq.world.building.floor_h(st.x, st.z, st.y, sq.board.height(Vector2(st.x, st.z)))
		# el atajo solo mira hacia delante: de lado se podía meter en una pared
		var out := Movement.push_out(sq.world.wg, st.y, st.x, st.z, _near_solids)
		st.x += out.x
		st.z += out.y
	else:
		Movement.step(sq.world.wg, st, dir, false, dt, step / maxf(dt, 0.0001), _near_solids)
	var moved := u.pos() - me
	if moved.length() < speed * dt * 0.1:
		u.path_to = Vector2i(1 << 30, 0)
		u.line_at = 0.0
		return false
	u.node.yaw = atan2(moved.x, moved.y)
	return true

## Puesto de formación: `dir` mira a la amenaza. Si cae en un muro, se acerca al centro hasta que se pueda.
func slot(anchor: Vector2, dir: Vector2, forward: float, i: int, n: int, spacing: float) -> Vector2:
	var p := anchor + dir * forward + dir.orthogonal() * ((i - (n - 1) / 2.0) * spacing)
	for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var q := p.lerp(anchor, f)
		if open_at(q):
			return q
	return anchor

## Corta la línea de tiro de `from` hasta `q` (muro, árbol o desnivel).
func covered_from(q: Vector2, from: Vector2) -> bool:
	return not sq.board.sees_line(from, q)

## ¿Hay alguien de los míos en la línea del disparo?
func ally_in_line(u: SquadUnit, a: Vector2, b: Vector2) -> bool:
	var width := Squads.cfg("fuego_amigo_m")
	for o: SquadUnit in sq.units_of(u.side):
		if o == u or o.down():
			continue
		var p := o.pos()
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if q.distance_to(p) < width and q.distance_to(a) > 0.4:
			return true
	return false

## La mejor casilla alrededor de `u` para disparar (`shoot`) o para quedar a cubierto, contra `foe`.
func best(u: SquadUnit, foe: Vector2, shoot: bool, ideal: float) -> Vector2:
	var me := u.pos()
	var best_p := Vector2.INF
	var best_s := -INF
	var h0 := sq.board.height(me)
	for i in (17 if shoot else 9):      # para disparar se mira también más lejos (a los lados del muro de escudos)
		var q := me
		if i > 0:
			q = me + Vector2.from_angle(TAU * i / 8.0) * (2.2 if i <= 8 else 4.5)
		if not open_at(q) or (i > 0 and not straight(me, q, false)):
			continue
		var line := sq.board.sees_line(q, foe)
		var s := -me.distance_to(q) * 0.3
		if shoot:
			if not line:
				continue
			s += -absf(q.distance_to(foe) - ideal) * 0.6
			s += -6.0 if ally_in_line(u, q, foe) else 0.0
		else:
			s += 6.0 if not line else 0.0
			s += q.distance_to(foe) * 0.2
		s += (sq.world.building.floor_h(q.x, q.y, h0 + 1.0, sq.board.height(q)) - h0) * 2.0     # altura
		var exits := 0
		var cover := 0
		for d: Vector2i in Building.DIR4:
			var n := tile(q) + d
			if cost(n, false) > 0.0:
				exits += 1
			elif Vector2(d).dot(foe - q) > 0.0:
				cover += 1
		s += exits * 0.25 + cover * 0.8
		for o: SquadUnit in sq.near_units(q):
			if o != u and o.pos().distance_to(q) < 1.1:
				s -= 1.0
		if s > best_s:
			best_s = s
			best_p = q
	return best_p
