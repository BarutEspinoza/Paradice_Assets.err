# © 2026 Byleem Codex.
class_name AnimalDirector
extends Node
## Vida animal (world.animals, autoridad del servidor): aparición, lazo, comida, salud, cría, productos, abejas,
## zorro, guardado y réplica. Los clientes reciben posición, estado y salud, y dibujan. Números en data/animales.json.

const GROUP := "animal"
const BUILDINGS := ["cancela", "comedero", "bebedero", "gallinero", "colmenar"]
const FOODS := ["forraje", "forraje_rico", "pienso"]
const STEP_D := 0.05          # la vida se calcula en pasos de como mucho estos días
const Granja := preload("res://scripts/animals/granja.gd")
const WARN := {"hambre": "tiene hambre", "enfermo": "ha enfermado", "moribundo": "está a punto de morir"}
const WEAPONS := ["lanza", "espada"]      # con ellas en la mano, F sobre un animal propio lo sacrifica

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/animales.json"))

const ROWS_PER_PACKET := 8

var world: World
var pens := Cercado.new()
var list: Dictionary = {}       # id -> Animal
var swarms: Dictionary = {}     # id -> Swarm (avispones)
var hives: Dictionary = {}      # casilla -> game_time en que el panal vuelve
var forced_hives: Dictionary = {}   # pruebas
var auto_spawn := true
var frozen := false             # pruebas: sin IA ni movimiento
var breed_prob := -1.0          # pruebas: >= 0 fija la probabilidad de cría
var dirty := false
var _wg: WorldGen = null
var _pending: Variant = null    # datos del guardado que aún no se han colocado
var _next := 1
var _last := -1.0
var _day := 0.0
var _life_t := 0.0
var _move_t := 0.0
var _spawn_t := 0.0
var _fox_t := 0.0
var _pen_t := 0.0
var _net_t := 0.0
var _draw_t := 0.0
var _seq := 0
var _seen_seq := 0
var _used: Dictionary = {}      # peer -> msec del último lazo
var _kill: Dictionary = {}      # peer -> [animal, msec] a la espera de confirmar
var farm: Node                  # vivero, vagones y montones (cada equipo los dibuja)
var _bees: Dictionary = {}      # casilla -> Swarm (adorno local)

static func cfg(key: String) -> float:
	return float(data["ajustes"][key])

static func species(kind: String) -> Dictionary:
	return data["especies"][kind]

func _ready() -> void:
	pens.world = world
	farm = Granja.new()
	farm.director = self
	add_child(farm)

func msg(peer: int, text: String) -> void:
	world._to(peer, "cl_msg", [text])

func say(text: String) -> void:
	world._bc("cl_msg", [text])

func players() -> Array:
	return [] if world.players_root == null else world.players_root.get_children()

func player_near(pos: Vector2, r: float) -> bool:
	for p in players():
		if pos.distance_to(Vector2(p.px, p.pz)) < r:
			return true
	return false

func tamed_count() -> int:
	var n := 0
	for id in list:
		if list[id].tamed:
			n += 1
	return n

# ------------------------------------------------------------------ mundo y guardado
func _check_world() -> bool:
	if world == null:
		return false
	var wg: WorldGen = world.wg if world.started else null
	if wg != _wg:
		if _wg != null and _pending == null and multiplayer.is_server():
			_pending = save_data()
		clear()
		_wg = wg
		if wg != null:
			if _pending != null and multiplayer.is_server():
				_restore(_pending)
			_pending = null
	return _wg != null

func clear() -> void:
	for id in list:
		list[id].queue_free()
	list.clear()
	for id in swarms:
		swarms[id].queue_free()
	swarms.clear()
	for t in _bees:
		_bees[t].queue_free()
	_bees.clear()
	hives = {}
	forced_hives = {}
	pens.invalidate()
	_used.clear()
	_kill.clear()
	if farm != null:
		farm.clear()
	_next = 1
	_last = -1.0
	_day = 0.0
	_seen_seq = 0

func load_state(saved: Dictionary) -> void:
	_wg = null
	clear()
	_pending = saved.duplicate(true)

func save_data() -> Dictionary:
	if _pending != null:
		return _pending.duplicate(true)
	var rows: Array = []
	for id in list:
		var a: Animal = list[id]
		if a.tamed:
			rows.append({"id": a.id, "kind": a.kind, "young": a.young, "x": a.st.x, "z": a.st.z, "yaw": a.yaw,
				"reserve": a.reserve, "starve": a.starve, "sick": a.sick, "care": a.care, "water": a.water, "age_d": a.age_d,
				"preg": a.preg, "preg_kind": a.preg_kind, "cool": a.cool, "prod": a.prod.duplicate(), "ready": a.ready_items.duplicate(), "work": a.work})
	return {"next": _next, "list": rows, "hives": hives.duplicate(), "day": _day}

func _restore(saved: Dictionary) -> void:
	hives = saved.get("hives", {}).duplicate()
	_day = float(saved.get("day", 0.0))
	for r in saved.get("list", []):
		var a := _make(int(r["id"]), r["kind"], r["young"])
		_place(a, Vector2(r["x"], r["z"]))
		a.tamed = true
		a.yaw = r["yaw"]
		for k in ["reserve", "starve", "sick", "care", "water", "age_d", "preg", "preg_kind", "cool", "work"]:
			a.set(k, r[k])
		a.prod = r["prod"].duplicate()
		a.ready_items = r["ready"].duplicate()
		_health(a)
	_next = int(saved.get("next", 1))
	for id in list:
		_next = maxi(_next, id + 1)

# ------------------------------------------------------------------ crear y quitar
func _make(id: int, kind: String, young: bool) -> Animal:
	var a := Animal.new()
	a.setup(self, id, kind, young)
	list[id] = a
	world.add_child(a)
	if kind == "zorro" and multiplayer.is_server():
		a.add_to_group(CombatNet.TARGETS)
	return a

func _place(a: Animal, pos: Vector2) -> void:
	Movement.place(world.wg, a.st, pos.x, pos.y)
	a.st.floor_fn = world.building.floor_h
	a.home = pos
	a.goal = pos

func spawn(kind: String, pos: Vector2, young: bool = false, tamed: bool = false) -> Animal:
	_check_world()
	var a := _make(_next, kind, young)
	_next += 1
	_place(a, pos)
	a.tamed = tamed
	a.yaw = randf() * TAU
	a.think_t = randf() / cfg("ia_hz")
	if tamed:
		a.reserve = cfg("reserva_captura")
		a.water = 1.0
	dirty = true
	return a

func remove(id: int) -> void:
	if not list.has(id):
		return
	var a: Animal = list[id]
	a.remove_from_group(GROUP)
	a.remove_from_group(CombatNet.TARGETS)
	a.queue_free()
	list.erase(id)
	dirty = true

# ------------------------------------------------------------------ edificios (carril 3-C)
## Animal sano, adulto y alimentado asignado al edificio de `casilla`, o null.
func worker_for(casilla: Vector2i, kinds: Array) -> Animal:
	for id in list:
		var a: Animal = list[id]
		if a.work == casilla and a.kind in kinds and not a.young and a.leader == 0 and a.health == "sano" and a.reserve > 0.0:
			return a
	return null

## Asigna (o libera con casilla = null) un animal domesticado. Deja de seguir a nadie y va junto al edificio.
func assign(node: Animal, casilla: Variant) -> void:
	node.work = casilla
	node.tamed = true
	node.leader = 0
	node.path = []
	if casilla != null:
		node.goal = Vector2(casilla.x + 0.5, casilla.y + 1.5)
		node.home = node.goal
	dirty = true

## El asignado a ese edificio, esté como esté, o null.
func assigned(casilla: Vector2i) -> Animal:
	for id in list:
		if list[id].work == casilla:
			return list[id]
	return null

## Bueyes y vacas adultos y propios que `peer` puede poner a trabajar en `casilla`; el mejor, primero.
func candidates(casilla: Vector2i, peer: int) -> Array:
	var at := Vector2(casilla.x + 0.5, casilla.y + 0.5)
	var res: Array = []
	for id in list:
		var a: Animal = list[id]
		if not a.tamed or a.young or not a.kind in Eco.WORKERS or a.work != null or (a.leader != 0 and a.leader != peer):
			continue
		if a.leader == peer or a.combat_pos().distance_to(at) <= cfg("asignar_m"):
			res.append(a)
	var score := func(a: Animal) -> float:
		return (0.0 if a.leader == peer else 1000.0) + (0.0 if a.health == "sano" else 2000.0) + a.combat_pos().distance_to(at)
	res.sort_custom(func(a, b): return score.call(a) < score.call(b))
	return res

## Sitio del animal que trabaja: delante de la máquina del vivero, o a un lado de la boca de la mina.
func work_spot(casilla: Vector2i) -> Vector2:
	var c := Vector2(casilla.x + 0.5, casilla.y + 0.5)
	if world.get_bld(casilla).get("type", "") == "aserradero":
		return c + Vector2(0, cfg("vivero_dz") + cfg("vivero_radio"))
	return c + Vector2(-2.4, 1.8)

## Asigna y coloca el animal junto al edificio (desde un corral no sabría salir solo).
func put_to_work(a: Animal, casilla: Vector2i) -> void:
	assign(a, casilla)
	_place(a, work_spot(casilla))
	_set_state(a, "idle")

func release(a: Animal) -> void:
	a.work = null
	a.home = a.combat_pos()
	a.goal = a.home
	a.path = []
	_set_state(a, "idle")
	dirty = true

## ¿Está dando vueltas moviendo el vivero?
func turning(a: Animal) -> bool:
	if a.work == null or a.health != "sano" or a.leader != 0:
		return false
	var b := world.get_bld(a.work)
	return b.get("type", "") == "aserradero" and b.get("why", "x") == "" and Eco.total(b.get("buf", {})) < Eco.capacity_of(b)

func _turn(a: Animal, dt: float) -> void:
	var r := cfg("vivero_radio")
	var c := Vector2(a.work.x + 0.5, a.work.y + 0.5 + cfg("vivero_dz"))
	var from := a.combat_pos() - c
	var ang := atan2(from.x, from.y) + float(species(a.kind)["vel"]) * 0.6 / r * dt
	a.st.x = c.x + sin(ang) * r
	a.st.z = c.y + cos(ang) * r
	a.st.y = world.wg.ground_h(a.st.x, a.st.z)
	a.yaw = ang + PI / 2.0
	a.moving = true
	a.goal = a.combat_pos()
	_set_state(a, "walk")

# ------------------------------------------------------------------ bucle del servidor
func tick(dt: float) -> void:
	if not _check_world() or players().is_empty():
		_last = -1.0          # sin nadie en la partida el hambre no corre
		return
	_pen_t += dt
	if _pen_t >= 1.0:
		_pen_t = 0.0
		pens.invalidate()
	_life_t += dt
	if _last < 0.0:
		_last = world.game_time
	if _life_t >= 1.0 or world.game_time - _last >= STEP_D * Clock.DAY_S:
		_life_t = 0.0
		var days := (world.game_time - _last) / Clock.DAY_S
		_last = world.game_time
		live(days)
	if not frozen:
		_move_t += dt
		var every := 1.0 / cfg("mover_hz")
		if _move_t >= every:
			var step := minf(_move_t, 0.2)
			_move_t = 0.0
			_step_animals(step)
		_step_swarms(dt)
		_spawn_t += dt
		if _spawn_t >= cfg("aparece_cada_s"):
			_spawn_t = 0.0
			_despawn()
			if auto_spawn:
				try_spawn()
		_fox_t += dt
		if _fox_t >= cfg("zorro_cada_s"):
			_fox_t = 0.0
			if auto_spawn:
				Zorro.maybe_spawn(self)
	_net_t += dt
	if _net_t >= 1.0 / cfg("red_hz"):
		_send()

## Comida, salud, gestación, productos y colmenares: `days` días de juego.
func live(days: float) -> void:
	while days > 0.000001:
		var d := minf(days, STEP_D)
		days -= d
		for id in list.keys():
			if list.has(id) and list[id].tamed:
				_live_one(list[id], d)
		_day += d
		if _day >= 1.0:
			_day -= 1.0
			Cria.daily(self)
		Abejas.produce(self, d)

func rate_of(a: Animal, pen: Dictionary) -> float:
	var s := species(a.kind)
	var r := cfg("forraje_dia" if s["grande"] else "forraje_dia_pequeno")
	if a.young:
		r *= cfg("gasto_cria")
	if a.work != null:
		r *= cfg("gasto_en_edificio")
	return r

## Comederos del cercado (o a 3 m si está suelto) y el forraje del edificio donde trabaja.
func _troughs(a: Animal, pen: Dictionary) -> Array:
	var res: Array = []
	var tiles: Array = pen["blds"] if pen["closed"] else []
	if not pen["closed"]:
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				tiles.append(a.tile() + Vector2i(dx, dz))
	for t in tiles:
		if world.get_bld(t).get("type", "") == "comedero":
			res.append([t, world.get_bld(t)])
	if a.work != null and not world.get_bld(a.work).is_empty():
		res.append([a.work, world.get_bld(a.work)])
	return res

## Días de saciedad que da una unidad.
func _worth(a: Animal, item: String) -> float:
	var v: float = 1.0 / rate_of(a, {})
	if item == "forraje_rico":
		v *= cfg("rico_dura")
	elif item == "pienso":
		v *= cfg("pienso_dura")
	return v

func _eats(a: Animal, item: String) -> bool:
	return item != "pienso" or species(a.kind).get("ave", false)

## El animal se come una unidad.
func feed(a: Animal, item: String) -> void:
	a.reserve += _worth(a, item)
	if a.sick:
		a.starve = minf(a.starve, float(Economy.data["animales"]["dias_sin_forraje_enfermar"]))
		if item == "forraje_rico" and a.care < 0.0:
			a.care = 0.0
	else:
		a.starve = 0.0
	_health(a)

func _take_from(a: Animal, troughs: Array, item: String) -> bool:
	if not _eats(a, item):
		return false
	for e in troughs:
		var food: Dictionary = e[1].get("feed", {})
		if int(food.get(item, 0)) > 0:
			food[item] = int(food[item]) - 1
			if food[item] <= 0:
				food.erase(item)
			feed(a, item)
			world._bc("cl_bld", [e[0].x, e[0].y, e[1]])
			return true
	return false

func _live_one(a: Animal, d: float) -> void:
	var pen := pens.at(a.tile())
	var at := a.combat_pos()
	var season := world.sky.season_at(at.x, at.y)
	# comer: en primavera y verano los cercados con hierba gastan la mitad
	var use := d * (cfg("gasto_pasto") if pen["closed"] and pen["grass"] and season < 2 and a.work == null else 1.0)
	var eaten := minf(a.reserve, use)
	a.reserve -= eaten
	if use > eaten:
		a.starve += d * (use - eaten) / use
	var troughs := _troughs(a, pen)
	if a.sick and a.care < 0.0:
		_take_from(a, troughs, "forraje_rico")
	for i in 16:
		if a.reserve >= cfg("come_bajo"):
			break
		var got := false
		for item in (["pienso", "forraje", "forraje_rico"] if species(a.kind).get("ave", false) else ["forraje", "forraje_rico"]):
			if _take_from(a, troughs, item):
				got = true
				break
		if not got:
			break
		_set_state(a, "eat")
		a.wait_t = 2.0
	# agua: charca en el cercado o bebedero
	a.water = maxf(0.0, a.water - d)
	if pen["water"]:
		a.water = 1.0
	elif a.water < 0.5:
		for t in pen["blds"]:
			var b := world.get_bld(t)
			if b.get("type", "") == "bebedero" and float(b.get("water", 0.0)) >= cfg("agua_dia"):
				b["water"] = float(b["water"]) - cfg("agua_dia")
				a.water += 1.0
				world._bc("cl_bld", [t.x, t.y, b])
				break
	if a.starve >= float(Economy.data["animales"]["dias_sin_forraje_morir"]) - 0.001:
		say("Se ha muerto de hambre: %s." % a.kind)
		remove(a.id)
		return
	if a.starve >= float(Economy.data["animales"]["dias_sin_forraje_enfermar"]) - 0.001:
		if not a.sick:
			a.sick = true
			a.care = -1.0
	if a.sick and a.care >= 0.0:
		if a.reserve > 0.0:
			a.care += d
			if a.care >= cfg("cura_d"):
				a.sick = false
				a.care = -1.0
				a.starve = 0.0
		else:
			a.care = -1.0
	_health(a)
	a.cool = maxf(0.0, a.cool - d)
	if a.young:
		a.age_d += d
		if a.age_d >= cfg("adulto_d") - 0.001:
			a.young = false
			dirty = true
	if a.preg >= 0.0 and a.health == "sano":
		a.preg -= d
		if a.preg <= 0.001:
			_birth(a, pen)
	_produce(a, pen, d)

func _birth(a: Animal, pen: Dictionary) -> void:
	a.preg = -1.0
	if Cria.room(self, pen, bool(species(a.preg_kind)["grande"])) < 1 or tamed_count() >= int(cfg("cupo_domesticos")):
		return
	var y := spawn(a.preg_kind, a.combat_pos(), true, true)
	y.water = a.water
	say("Ha nacido una cría de %s." % a.preg_kind)

func _produce(a: Animal, pen: Dictionary, d: float) -> void:
	if a.young or a.health != "sano" or a.water <= 0.0 or a.reserve <= 0.0:
		return
	var out: Dictionary = species(a.kind)["productos"]
	for item in out:
		if a.ready_items.has(item):
			continue
		a.prod[item] = float(a.prod.get(item, 0.0)) + d
		if a.prod[item] < float(out[item]["cada_d"]) - 0.001:
			continue
		a.prod[item] = 0.0
		if item in ["huevo", "pluma"] and _to_coop(pen, item, int(out[item]["n"])):
			continue
		a.ready_items[item] = int(out[item]["n"])
		dirty = true

func _to_coop(pen: Dictionary, item: String, n: int) -> bool:
	for t in pen["blds"]:
		var b := world.get_bld(t)
		if b.get("type", "") != "gallinero":
			continue
		var buf: Dictionary = b.get_or_add("buf", {})
		if Eco.total(buf) + n > int(cfg("gallinero_cap")):
			continue
		buf[item] = int(buf.get(item, 0)) + n
		world._bc("cl_bld", [t.x, t.y, b])
		return true
	return false

func _health(a: Animal) -> void:
	var h := "sano"
	if a.starve >= cfg("moribundo_d") - 0.001:
		h = "moribundo"
	elif a.sick:
		h = "enfermo"
	elif a.reserve <= 0.0 and a.starve >= cfg("hambre_aviso_d"):
		h = "hambre"
	if h != a.health:
		a.health = h
		dirty = true
		if a.tamed and WARN.has(h):
			say("Aviso · %s: %s." % [a.kind.capitalize(), WARN[h]])

# ------------------------------------------------------------------ movimiento e IA
func _step_animals(dt: float) -> void:
	for id in list.keys():
		if not list.has(id):
			continue
		var a: Animal = list[id]
		# lejos de todos no se mueve (la vida sigue)
		if not player_near(a.combat_pos(), 80.0):
			a.moving = false
			continue
		if turning(a):
			_turn(a, dt)
			continue
		a.t += dt
		a.wait_t -= dt
		a.think_t -= dt
		if a.think_t <= 0.0:
			a.think_t = 1.0 / cfg("ia_hz")
			_think(a)
			if not list.has(id):
				continue
		_walk(a, dt)

func _set_state(a: Animal, s: String) -> void:
	if a.state != s:
		a.state = s
		a.t = 0.0
		dirty = true

func _leader_of(a: Animal) -> Player:
	for p in players():
		if p.peer_id == a.leader and p.hp > 0.0:
			return p
	return null

func _think(a: Animal) -> void:
	if a.kind == "zorro":
		Zorro.think(self, a)
		return
	if a.leader != 0:
		var p := _leader_of(a)
		if p == null or a.combat_pos().distance_to(Vector2(p.px, p.pz)) > cfg("lazo_rompe_m"):
			a.leader = 0
			a.home = a.combat_pos()
			a.goal = a.home
			_set_state(a, "idle")
			return
		_set_state(a, "follow")
		var at := Vector2(p.px, p.pz)
		a.goal = at
		a.path = []
		if a.combat_pos().distance_to(at) > 1.8:
			a.path = pens.path(a.tile(), Vector2i(floori(at.x), floori(at.y)))
		return
	if species(a.kind).get("huidizo", false) and not a.tamed:
		for p in players():
			var at := Vector2(p.px, p.pz)
			if a.combat_pos().distance_to(at) < 4.0:
				a.goal = a.combat_pos() + (a.combat_pos() - at).normalized() * 5.0
				a.path = []
				_set_state(a, "flee")
				return
	if a.work != null:
		_set_state(a, "walk" if a.combat_pos().distance_to(a.goal) > 0.6 else "idle")
		return
	if a.wait_t > 0.0 or (a.state in ["walk", "flee"] and a.t < 6.0 and a.combat_pos().distance_to(a.goal) > 0.4):
		return
	a.path = []
	if Clock.is_night(world.hora):
		_set_state(a, "sleep")
		a.wait_t = 3.0
		return
	var roll := randf()
	a.wait_t = randf_range(2.0, 5.0)
	if roll < 0.4:
		var to := a.combat_pos() + Vector2.from_angle(randf() * TAU) * randf_range(1.0, 3.0)
		if not a.tamed and to.distance_to(a.home) > 8.0:
			to = a.home
		if pens.passable(Vector2i(floori(to.x), floori(to.y))):
			a.goal = to
			a.wait_t = 0.0
			_set_state(a, "walk")
	else:
		_set_state(a, "eat" if roll < 0.65 else "idle")

func _walk(a: Animal, dt: float) -> void:
	a.moving = false
	if not a.state in ["walk", "follow", "flee"]:
		return
	var me := a.combat_pos()
	var stop := 1.8 if a.state == "follow" else 0.3
	if me.distance_to(a.goal) <= stop:
		return
	while not a.path.is_empty() and me.distance_to(Vector2(a.path[0]) + Vector2(0.5, 0.5)) < 0.35:
		a.path.pop_front()
	var to := a.goal if a.path.is_empty() else Vector2(a.path[0]) + Vector2(0.5, 0.5)
	var speed := float(species(a.kind)["vel"])
	if a.state == "follow":
		speed = 4.6
	elif a.state == "flee":
		speed *= 1.6
	var n := maxi(ceili(speed * dt / 0.15), 1)
	for i in n:
		move(a, (to - a.combat_pos()).normalized(), speed, dt / n)
	var moved := a.combat_pos() - me
	a.moving = moved.length() > speed * dt * 0.1
	if a.moving:
		a.yaw = atan2(moved.x, moved.y)

## Un paso que nunca entra en una cerca ni sale de un cercado cerrado (salvo llevado del lazo).
func move(a: Animal, dir: Vector2, speed: float, dt: float) -> void:
	var x := a.st.x
	var z := a.st.z
	var from := a.tile()
	Movement.step(world.wg, a.st, dir, false, dt, speed, world.solids_near)
	var to := a.tile()
	if to == from:
		return
	var bad := pens.wall(to)
	if to.x != from.x and to.y != from.y:
		bad = bad or (pens.wall(Vector2i(to.x, from.y)) and pens.wall(Vector2i(from.x, to.y)))
	if not bad and a.leader == 0 and a.tamed:
		var pen := pens.at(from)
		bad = pen["closed"] and not pen["tiles"].has(to)
	if bad:
		a.st.x = x
		a.st.z = z

# ------------------------------------------------------------------ aparecer (salvajes)
func _wild(around: Vector2 = Vector2.INF) -> int:
	var n := 0
	for id in list:
		var a: Animal = list[id]
		if not a.tamed and a.kind != "zorro" and (around == Vector2.INF or a.combat_pos().distance_to(around) < 60.0):
			n += 1
	return n

func kinds_for(region: String) -> Array:
	var res: Array = []
	for k in data["especies"]:
		if region in data["especies"][k]["biomas"]:
			res.append(k)
	return res

func try_spawn() -> void:
	_check_world()
	for p in players():
		var here := Vector2(p.px, p.pz)
		if _wild() >= int(cfg("cupo_salvajes")) or _wild(here) >= int(cfg("cupo_salvajes_jugador")):
			continue
		var at := here + Vector2.from_angle(randf() * TAU) * randf_range(cfg("aparece_min_m"), cfg("aparece_max_m"))
		var t := Vector2i(floori(at.x), floori(at.y))
		var kinds := kinds_for(pens.region(t))
		if kinds.is_empty() or not _free_spot(at) or player_near(at, cfg("aparece_min_m")):
			continue
		var kind: String = kinds[randi() % kinds.size()]
		var group: Array = species(kind)["grupo"]
		for i in randi_range(int(group[0]), int(group[1])):
			var q := at + Vector2.from_angle(randf() * TAU) * (0.0 if i == 0 else randf_range(1.0, 2.5))
			if _free_spot(q) and _wild() < int(cfg("cupo_salvajes")):
				spawn(kind, q)

func _free_spot(at: Vector2) -> bool:
	var t := Vector2i(floori(at.x), floori(at.y))
	var wg := world.wg
	if not pens.passable(t) or wg.level(t.x, t.y) >= 1000 or wg.off_limits(t.x, t.y) or wg.solid_tile(t.x, t.y):
		return false
	if not world.get_bld(t).is_empty() or world.building.column_used(t):
		return false
	var p := world.prop_present(t)
	return p.is_empty() or world.prop_solid_r(p) <= 0.0

func _despawn() -> void:
	for id in list.keys():
		var a: Animal = list[id]
		if not a.tamed and not player_near(a.combat_pos(), cfg("borrar_m")):
			remove(id)

# ------------------------------------------------------------------ usar animales
func held(peer: int) -> String:
	return Inv.selected(world.inv.get(peer, {}))

## Usar un animal con lo que se lleva en la mano (lo pide Eco.srv_animal).
func use(peer: int, id: int) -> void:
	var a: Animal = list.get(id)
	var pos: Variant = world._player_pos(peer)
	if a == null or pos == null or a.kind == "zorro":
		return
	var item := held(peer)
	var reach := cfg("lazo_alcance_m" if item == "lazo" else "mano_alcance_m") + a.combat_radius()
	if a.combat_pos().distance_to(pos) > reach:
		msg(peer, "Demasiado lejos.")
		return
	if item == "lazo":
		_lasso(peer, a)
	elif Economy.tool_of(item).get("tipo", "") in WEAPONS and a.tamed:
		_slaughter(peer, a)
	elif item == "tijeras" and a.kind == "oveja":
		if not _collect(peer, a, "lana"):
			msg(peer, "Aún no tiene lana.")
	elif item in FOODS:
		if not a.tamed or not _eats(a, item):
			msg(peer, "No lo quiere.")
		elif a.reserve >= cfg("reserva_max") and not (a.sick and item == "forraje_rico"):
			msg(peer, "No tiene hambre.")
		else:
			world.take(peer, {item: 1})
			feed(a, item)
			_set_state(a, "eat")
			a.wait_t = 2.0
	else:
		var got := false
		for k in a.ready_items.keys():
			if species(a.kind)["productos"][k].get("herramienta", "") == "":
				got = _collect(peer, a, k) or got
		if not got:
			msg(peer, "%s: %s.%s" % [a.kind.capitalize(), a.health, " Lista para esquilar." if a.ready_items.has("lana") else ""])

func _collect(peer: int, a: Animal, item: String) -> bool:
	if not a.ready_items.has(item) or a.young:
		return false
	world.give(peer, item, int(a.ready_items[item]))
	a.ready_items.erase(item)
	dirty = true
	return true

func _lasso(peer: int, a: Animal) -> void:
	var now := Time.get_ticks_msec()
	var again := now - int(_used.get(peer, -10000)) < 800
	_used[peer] = now       # con el botón mantenido no se ata y se suelta sin parar
	if again:
		return
	if a.leader == peer:
		a.leader = 0
		a.home = a.combat_pos()
		a.goal = a.home
		a.path = []
		_set_state(a, "idle")
		msg(peer, "Has soltado: %s." % a.kind)
		return
	if a.leader != 0:
		msg(peer, "Ya lo lleva otra persona.")
		return
	var n := 0
	for id in list:
		if list[id].leader == peer:
			n += 1
	if n >= int(cfg("lazo_max")) or (not a.tamed and tamed_count() >= int(cfg("cupo_domesticos"))):
		msg(peer, "No puedes llevar más animales.")
		return
	if not a.tamed:
		a.tamed = true
		a.reserve = cfg("reserva_captura")
		a.water = 1.0
	a.work = null
	a.leader = peer
	a.wait_t = 0.0
	_set_state(a, "follow")
	msg(peer, "Atado: %s. Llévalo a un cercado y suéltalo con el lazo." % a.kind)

## Sacrificio (piel y carne): pide una segunda pulsación; con la tecla mantenida nunca se confirma.
func _slaughter(peer: int, a: Animal) -> void:
	if a.young:
		msg(peer, "Es una cría: déjala crecer.")
		return
	if a.work != null:
		msg(peer, "Está trabajando: quítalo antes del edificio.")
		return
	var now := Time.get_ticks_msec()
	var ask: Array = _kill.get(peer, [0, -100000])
	var held_down := now - int(ask[1]) < 800
	if held_down or ask[0] != a.id or now - int(ask[1]) > 5000:
		_kill[peer] = [a.id, now]
		if not held_down:
			msg(peer, "¿Sacrificar %s? Pulsa otra vez para confirmar." % a.kind)
		return
	_kill.erase(peer)
	var out: Dictionary = data["sacrificio"].get(a.kind, {})
	var got: Array = []
	for k in out:
		world.give(peer, k, int(out[k]), true)
		got.append("%d %s" % [int(out[k]), Economy.name_of(k).to_lower()])
	remove(a.id)
	msg(peer, "Sacrificado: %s (%s)." % [a.kind, ", ".join(got)])

# ------------------------------------------------------------------ construcciones de la granja
## Lo llama World.srv_interact. false = no es una construcción de la granja.
func interact_bld(peer: int, t: Vector2i, b: Dictionary) -> bool:
	if not b["type"] in BUILDINGS:
		return false
	var inv := Inv.norm(world.inv.get_or_add(peer, {}))
	match b["type"]:
		"cancela":
			if b.get("o", false):
				var c := Vector2(t.x + 0.5, t.y + 0.5)
				var busy := player_near(c, 0.75)
				for id in list:
					busy = busy or list[id].tile() == t
				if busy:
					msg(peer, "Hay alguien en la cancela.")
					return true
			b["o"] = not b.get("o", false)
			pens.invalidate()
		"comedero":
			var food: Dictionary = b.get_or_add("feed", {})
			var moved := 0
			for k in FOODS:
				var n := mini(Inv.count(inv, k), int(cfg("comedero_cap")) - Eco.total(food))
				if n > 0:
					world.take(peer, {k: n})
					food[k] = int(food.get(k, 0)) + n
					moved += n
			msg(peer, "Comedero: %d de %d%s" % [Eco.total(food), int(cfg("comedero_cap")), "" if moved > 0 else " (trae forraje)"])
		"bebedero":
			var have := float(b.get("water", 0.0))
			if Inv.count(inv, "cubo_agua") > 0 and have < cfg("bebedero_cap"):
				world.take(peer, {"cubo_agua": 1})
				b["water"] = minf(have + cfg("agua_por_cubo"), cfg("bebedero_cap"))
			msg(peer, "Bebedero: %d de %d%s" % [int(b.get("water", 0.0)), int(cfg("bebedero_cap")), "" if b.get("water", 0.0) > 0.0 else " (trae un cubo de agua)"])
		"gallinero":
			var buf: Dictionary = b.get("buf", {})
			if buf.is_empty():
				msg(peer, "No hay nada en el gallinero.")
			for k in buf.keys():
				world.give(peer, k, int(buf[k]))
			b["buf"] = {}
		"colmenar":
			Abejas.use_colmenar(self, peer, t, b)
			return true
	world._bc("cl_bld", [t.x, t.y, b])
	return true

## Al desmontar, el forraje y lo recogido vuelven a quien lo desmonta.
func on_dismantle(peer: int, b: Dictionary) -> void:
	if b["type"] in BUILDINGS:
		for key in ["feed", "buf"]:
			for k in b.get(key, {}):
				world.give(peer, k, int(b[key][k]), true)
	if b["type"] == "colmenar" and b.get("reina", false):
		world.give(peer, Abejas.QUEEN, 1, true)

## Golpear un árbol o roca con panal trae avispones.
func on_harvest(peer: int, t: Vector2i) -> void:
	if _check_world() and Abejas.wild_hive(self, t):
		Abejas.attack(self, peer, t)

# ------------------------------------------------------------------ avispones
func spawn_wasps(at: Vector2, peer: int) -> Swarm:
	var s := _swarm(_next, at)
	_next += 1
	s.target = peer
	s.sting_t = 0.6
	dirty = true
	return s

func _swarm(id: int, at: Vector2) -> Swarm:
	var s := Swarm.new()
	s.kind = "avispon"
	s.state = "follow"
	s.id = id
	s.x = at.x
	s.z = at.y
	s.y = world.wg.ground_h(at.x, at.y) + 1.4
	swarms[id] = s
	world.add_child(s)
	return s

func _step_swarms(dt: float) -> void:
	for id in swarms.keys():
		var s: Swarm = swarms[id]
		s.t += dt
		var p: Player = null
		for q in players():
			if q.peer_id == s.target:
				p = q
		var at := Vector2(p.px, p.pz) if p != null else Vector2.ZERO
		if p == null or p.hp <= 0.0 or s.t > cfg("avispon_s") or s.combat_pos().distance_to(at) > 20.0 or world.wg.liquid(at.x, at.y):
			s.queue_free()
			swarms.erase(id)
			dirty = true
			continue
		var next := s.combat_pos().move_toward(at, cfg("avispon_vel") * dt)
		s.x = next.x
		s.z = next.y
		s.y = lerpf(s.y, p.py + 1.3, minf(1.0, dt * 4.0))
		s.sting_t -= dt
		if s.sting_t <= 0.0 and next.distance_to(at) < 0.8:
			s.sting_t = cfg("avispon_cada_s")
			world.combat.hit_player(s.target, cfg("avispon_dano"), next)

# ------------------------------------------------------------------ réplica
func join(peer: int) -> void:
	if peer != multiplayer.get_unique_id():
		cl_hives.rpc_id(peer, hives)

func send_hives() -> void:
	if world._has_remote():
		cl_hives.rpc(hives)

@rpc("authority", "call_remote", "reliable")
func cl_hives(h: Dictionary) -> void:
	hives = h

func _send() -> void:
	_net_t = 0.0
	if not world._has_remote():
		return
	var rows: Array = []
	for id in list:
		var a: Animal = list[id]
		rows.append([id, a.kind, a.young, a.st.x, a.st.z, a.st.y, a.yaw, a.state, a.health, a.moving, a.leader, a.ready_items.keys(), a.tamed, a.work])
	var sw: Array = []
	for id in swarms:
		sw.append([id, swarms[id].x, swarms[id].z, swarms[id].y])
	_seq += 1
	if dirty:
		cl_state.rpc(_seq, rows, sw)
	else:
		# sin reenvíos: en tandas que quepan en un paquete (partido en trozos, uno perdido tiraba la foto entera)
		for i in range(0, maxi(rows.size(), 1), ROWS_PER_PACKET):
			_seq += 1
			cl_move.rpc(_seq, rows.slice(i, i + ROWS_PER_PACKET), sw if i == 0 else [])
	dirty = false

@rpc("authority", "call_remote", "reliable")
func cl_state(seq: int, rows: Array, sw: Array) -> void:
	_apply(seq, rows, sw)

@rpc("authority", "call_remote", "unreliable_ordered")
func cl_move(seq: int, rows: Array, sw: Array) -> void:
	_apply(seq, rows, sw, false)

## `full`: foto completa, lo que no venga ya no existe. Las altas y bajas siempre llegan por cl_state.
func _apply(seq: int, rows: Array, sw: Array, full: bool = true) -> void:
	if not _check_world() or seq <= _seen_seq:
		return
	_seen_seq = seq
	var seen := {}
	for r in rows:
		var id: int = r[0]
		seen[id] = true
		var a: Animal = list[id] if list.has(id) else _make(id, r[1], r[2])
		a.young = r[2]
		a.st.x = r[3]
		a.st.z = r[4]
		a.st.y = r[5]
		a.yaw = r[6]
		a.state = r[7]
		a.health = r[8]
		a.moving = r[9]
		a.leader = r[10]
		a.ready_items = {}
		for k in r[11]:
			a.ready_items[k] = 1
		a.tamed = r[12]
		a.work = r[13]
	for id in list.keys():
		if full and not seen.has(id):
			remove(id)
	var seen_sw := {}
	for r in sw:
		seen_sw[r[0]] = true
		var s: Swarm = swarms[r[0]] if swarms.has(r[0]) else _swarm(r[0], Vector2(r[1], r[2]))
		s.x = r[1]
		s.z = r[2]
		s.y = r[3]
	for id in swarms.keys():
		if full and not seen_sw.has(id):
			swarms[id].queue_free()
			swarms.erase(id)

# ------------------------------------------------------------------ dibujo y cliente
func _process(delta: float) -> void:
	if not _check_world():
		return
	var server := multiplayer.is_server()
	for id in list:
		list[id].draw(delta, server)
	for id in swarms:
		swarms[id].draw(delta, world.origin_x, world.origin_z)
	for t in _bees:
		_bees[t].draw(delta, world.origin_x, world.origin_z)
	_draw_t -= delta
	if _draw_t <= 0.0:
		_draw_t = 0.5
		_refresh_buildings()

## Cancelas abiertas o cerradas y abejas en panales y colmenares cercanos.
func _refresh_buildings() -> void:
	var want := {}
	for cc in world.chunks:
		var e: Dictionary = world.chunks[cc]
		for t in e["blds"]:
			var b := world.get_bld(t)
			if b.get("type", "") == "cancela":
				e["blds"][t].play("open" if b.get("o", false) else "idle")
			elif b.get("type", "") == "colmenar" and b.get("reina", false):
				want[t] = true
	var here := Vector2i(floori(world.focus_x), floori(world.focus_z))
	for dz in range(-16, 17):
		for dx in range(-16, 17):
			var t := here + Vector2i(dx, dz)
			if Abejas.wild_hive(self, t):
				want[t] = true
	for t in _bees.keys():
		if not want.has(t):
			_bees[t].queue_free()
			_bees.erase(t)
	for t in want:
		if not _bees.has(t):
			var s := Swarm.new()
			s.x = t.x + 0.5
			s.z = t.y + 0.9
			s.y = world.wg.ground_h(s.x, s.z) + 1.2
			_bees[t] = s
			world.add_child(s)

## El animal que tiene al lado el jugador (el más cercano), o null.
func near_animal(at: Vector2, item: String) -> Animal:
	var best: Animal = null
	var bd := cfg("lazo_alcance_m" if item == "lazo" else "mano_alcance_m")
	for id in list:
		var a: Animal = list[id]
		var d := a.combat_pos().distance_to(at) - a.combat_radius()
		# el que está trabajando no le quita la tecla al edificio
		if a.work != null and item != "lazo" and not item in FOODS and a.ready_items.is_empty():
			d += 1.5
		if a.kind != "zorro" and d < bd:
			bd = d
			best = a
	return best

func near_hive(at: Vector2) -> Variant:
	var base := Vector2i(floori(at.x), floori(at.y))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var t := base + Vector2i(dx, dz)
			if at.distance_to(Vector2(t.x + 0.5, t.y + 0.5)) <= 2.2 and Abejas.wild_hive(self, t):
				return t
	return null

## Acción del jugador local (F / X). `other` = distancia a lo que hay al lado (prop o edificio). true = atendida.
func act(p: Player, item: String, other: float) -> bool:
	var at := Vector2(p.px, p.pz)
	var a := near_animal(at, item)
	# un animal suelto no le quita la tecla a lo que haya al lado si no se lleva nada para él
	if a != null and not a.tamed and other != INF and not (item == "lazo" or item in FOODS):
		a = null
	if a != null and (item == "lazo" or item == "tijeras" or item in FOODS or a.combat_pos().distance_to(at) - a.combat_radius() < other):
		world.eco.ask("srv_animal", [a.id])
		return true
	var hive: Variant = near_hive(at)
	if hive != null and not Economy.tool_of(item).get("tipo", "") in ["hacha", "pico"]:
		world.eco.ask("srv_hive", [hive.x, hive.y])
		return true
	return false

func prompt(p: Player, item: String) -> String:
	var at := Vector2(p.px, p.pz)
	var a := near_animal(at, item)
	if a != null:
		var verb := "Mirar"
		if item == "lazo":
			verb = "Soltar" if a.leader == p.peer_id else "Atar"
		elif item == "tijeras" and a.kind == "oveja":
			verb = "Esquilar"
		elif item in FOODS:
			verb = "Dar de comer a"
		elif Economy.tool_of(item).get("tipo", "") in WEAPONS and a.tamed and not a.young:
			verb = "Sacrificar (dos veces)"
		elif not a.ready_items.is_empty():
			verb = "Recoger de"
		return "%s %s %s%s (%s)" % [InputHints.tag("F", "X"), verb, a.kind, " (cría)" if a.young else "", a.health]
	if near_hive(at) != null:
		return "%s Panal: con una antorcha se recoge la reina" % InputHints.tag("F", "X")
	return ""
