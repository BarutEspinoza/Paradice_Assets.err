# © 2026 Byleem Codex.
# Prueba de resistencia (etapa 10): anfitrión y 3 invitados por ENet en localhost, cada uno un Main en su propia
# rama del árbol, con la revisión antitrampas encendida. Caminan, recogen, construyen, pelean, comen, duermen,
# viajan (a pie, por traslado y en barco con tiempo acelerado) y uno sale y vuelve a entrar cada cierto tiempo.
#   godot --headless --path . -s tools/soak.gd -- --minutos=120 --puerto=18200 --muestra=60 --salida=/tmp/soak.csv
# Cada muestra para a los bots 2,5 s y compara el estado del anfitrión con el de cada invitado.
# Límites: los 4 equipos van en un solo proceso (memoria y CPU son la suma) y sin GPU (el dibujo no se mide).
extends SceneTree

## Mide lo que tardan los _process / _physics_process de los nodos que quedan entre dos sondas.
class Probe extends Node:
	var out_p: Array
	var out_f: Array
	var start: Probe = null      # null = esta es la sonda de inicio
	var t_p := 0
	var t_f := 0
	func _process(_d: float) -> void:
		if start == null:
			t_p = Time.get_ticks_usec()
		else:
			out_p.append((Time.get_ticks_usec() - start.t_p) / 1000.0)
	func _physics_process(_d: float) -> void:
		if start == null:
			t_f = Time.get_ticks_usec()
		else:
			out_f.append((Time.get_ticks_usec() - start.t_f) / 1000.0)

var minutes := 120.0
var port := 18200
var sample_s := 60.0
var out_path := ""
var rejoin_s := 600.0
var sleep_every := 420.0
var travel_every := 300.0
var voyage_every := 900.0
var seed_world := 99

var mains: Array = []            # [anfitrión, invitado1, invitado2, invitado3]
var names_ := ["Anfitrion", "Beto", "Carla", "Dani"]
var quiet := false
var held := false                # un suceso de grupo manda: los bots esperan
var done := false
var home := Vector2(0, 8)        # punto de reunión actual
var samples: Array = []
var counters := {"talas": 0, "construido": 0, "bloques": 0, "golpes": 0, "enemigos": 0, "comidas": 0,
	"noches": 0, "traslados": 0, "viajes": 0, "reentradas": 0, "muertes": 0, "correcciones": 0}
var _proc: Array = []
var _phys: Array = []
var _host_ms: Array = []
var _fix_seen := {}
var _host_msgs: Array = []
var _probes: Array = []
var _out: FileAccess = null
var _t0 := 0
var _cpu0 := 0.0
var _frames0 := 0
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_read_args()
	_run()

func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() < 2:
			continue
		match kv[0]:
			"minutos": minutes = float(kv[1])
			"puerto": port = int(kv[1])
			"muestra": sample_s = float(kv[1])
			"salida": out_path = kv[1]
			"reentrar": rejoin_s = float(kv[1])
			"dormir": sleep_every = float(kv[1])
			"viajar": travel_every = float(kv[1])
			"barco": voyage_every = float(kv[1])
			"semilla": seed_world = int(kv[1])

func now() -> float:
	return (Time.get_ticks_msec() - _t0) / 1000.0

func wait_secs(s: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < s * 1000.0:
		await process_frame

func wait_until(cond: Callable, secs: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func srv() -> Node:
	return mains[0]

func sw() -> World:
	return mains[0].world

func _probe(prio: int, start: Probe, out_p: Array, out_f: Array) -> Probe:
	var p := Probe.new()
	p.process_priority = prio
	p.process_physics_priority = prio
	p.start = start
	p.out_p = out_p
	p.out_f = out_f
	root.add_child(p)
	_probes.append(p)
	return p

# ------------------------------------------------------------------ arranque
func setup() -> bool:
	_t0 = Time.get_ticks_msec()
	Engine.max_fps = 60
	rng.seed = seed_world
	seed(seed_world)
	for i in 4:
		mains.append(_make_main("Soak%d" % i))
	await process_frame
	for m in mains:
		m.world.guard.enabled = true      # las pruebas la apagan (show_menu false): aquí va encendida
	SaveStore.root = "user://soak_%d" % Time.get_ticks_usec()
	sw().message.connect(func(t): _host_msgs.append(t))
	# la sonda de todo el árbol, y otra solo alrededor del World del anfitrión (simulación e IA)
	var a := _probe(-100000, null, [], [])
	_probe(100000, a, _proc, _phys)
	sw().process_priority = -50000
	var h := _probe(-50001, null, [], [])
	_probe(-49999, h, _host_ms, [])
	if srv().host_game(port, seed_world, 62500.0, names_[0], Color.RED, "resistencia") != OK:
		return false
	await wait_secs(0.5)
	for i in range(1, 4):
		mains[i].join_game("127.0.0.1", port, names_[i], Color.BLUE)
	var ok := await wait_until(func(): return mains.all(func(m): return m.playing and m.players.get_child_count() == 4), 60.0)
	return ok

func pid(m: Node) -> int:
	return m.multiplayer.get_unique_id()

func alive(m: Node) -> bool:
	return m.playing and m.local_player != null and m.world.started and m.local_player.hp > 0.0 and m.local_player.action != "death"

## En el anfitrión: material para lo que el bot va a hacer.
func supply(m: Node, item: String, n: int) -> void:
	var id := pid(m)
	var w := sw()
	if not w.inv.has(id):
		return
	if Inv.count(w.inv[id], item) >= n:
		return
	var inv := Inv.norm(w.inv[id])
	if Inv.room(inv, item) < n:      # mochila llena de madera y piedra: se vacía (si no, el regalo cae al suelo)
		for i in range(Inv.HOTBAR, inv["s"].size()):
			inv["s"][i] = null
		for i in Inv.HOTBAR:
			if i > 0:
				inv["s"][i] = null
		inv["res"] = {}
	w.give(id, item, n, true)

# ------------------------------------------------------------------ movimiento
func stop_bot(m: Node) -> void:
	if m.local_player != null:
		m.local_player.injected_dir = Vector2.ZERO
		m.local_player.injected = {}

func walk_to(m: Node, to: Vector2, near: float = 0.8, limit: float = 12.0) -> bool:
	var t := Time.get_ticks_msec()
	var best := INF
	var best_t := t
	while Time.get_ticks_msec() - t < limit * 1000.0:
		if quiet or held or done or not alive(m):
			break
		var p: Player = m.local_player
		var d := to - Vector2(p.px, p.pz)
		var dist := d.length()
		if dist <= near:
			stop_bot(m)
			return true
		p.injected_dir = d.normalized()
		if dist < best - 0.25:
			best = dist
			best_t = Time.get_ticks_msec()
		var stuck := Time.get_ticks_msec() - best_t
		p.injected["saltar"] = stuck > 900 and (stuck / 300) % 2 == 0
		if stuck > 900:
			p.injected_dir = d.normalized().rotated(1.2)
		if stuck > 3500:
			break
		await process_frame
	stop_bot(m)
	return false

# ------------------------------------------------------------------ tareas de cada bot
func task_wander(m: Node) -> void:
	await walk_to(m, home + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 18.0))

func task_harvest(m: Node) -> void:
	var p: Player = m.local_player
	var list: Array = m.world.props_near(p.px, p.pz, 24.0).filter(func(e): return e["type"] == "prop")
	if list.is_empty():
		await task_wander(m)
		return
	list.sort_custom(func(a, b): return a["dist"] < b["dist"])
	var e: Dictionary = list[rng.randi_range(0, mini(5, list.size() - 1))]
	var t: Vector2i = e["tile"]
	var at := Vector2(t.x + 0.5, t.y + 0.5)
	if not await walk_to(m, at, 2.2):
		return
	for i in 14:
		if quiet or held or done or not alive(m) or m.world.is_removed(t):
			break
		m.world.ask("srv_harvest", [t.x, t.y])
		await wait_secs(0.35)
	if m.world.is_removed(t):
		counters["talas"] += 1
	await task_pickup(m)

func task_pickup(m: Node) -> void:
	for i in 3:
		if not alive(m) or quiet or held:
			return
		var p: Player = m.local_player
		var best := Vector2.INF
		for d in m.world.drops.values():
			var at := Vector2(d["x"], d["z"])
			if at.distance_to(Vector2(p.px, p.pz)) < 10.0 and (best == Vector2.INF or at.distance_to(Vector2(p.px, p.pz)) < best.distance_to(Vector2(p.px, p.pz))):
				best = at
		if best == Vector2.INF:
			return
		await walk_to(m, best, 0.6, 6.0)
		await wait_secs(0.6)

func _free_tile(m: Node, type: String, r: int = 3) -> Variant:
	var p: Player = m.local_player
	var base := Vector2i(floori(p.px), floori(p.pz))
	for i in 20:
		var t := base + Vector2i(rng.randi_range(-r, r), rng.randi_range(-r, r))
		if t != base and m.world.can_place(type, t) == "":
			return t
	return null

## Coloca estaciones y paredes y desmonta casi todas: el mundo crece poco y hay mucho movimiento de nodos.
func task_build(m: Node) -> void:
	var type: String = ["fogata", "antorcha", "cofre", "mesa_trabajo", "farol"][rng.randi_range(0, 4)]
	supply(m, type, 1)
	await wait_secs(0.4)
	if not alive(m):
		return
	var t: Variant = _free_tile(m, type)
	if t != null:
		m.world.ask("srv_place", [type, t.x, t.y])
		if await wait_until(func(): return m.world.get_bld(t).get("type", "") == type, 2.0):
			counters["construido"] += 1
			if type == "cofre":
				m.world.ask("srv_interact", [t.x, t.y])
				await wait_secs(0.4)
				m.world.ask("srv_interact", [t.x, t.y])
				await wait_secs(0.4)
			if rng.randf() < 0.85:
				m.world.ask("srv_upgrade", [t.x, t.y])
				await wait_secs(0.3)
	# paredes
	supply(m, "pared_madera", 6)
	await wait_secs(0.4)
	if not alive(m):
		return
	var p: Player = m.local_player
	var base := Vector2i(floori(p.px) + 2, floori(p.pz) - 2)
	var put: Array = []
	for i in 4:
		var k := Vector3i(base.x + i, 0, base.y)
		if m.world.building.can_place("muro", k, 0) == "":
			m.world.building_ask("srv_place", ["muro", "madera", k, 0])
			put.append(k)
			await wait_secs(0.25)
	await wait_secs(0.5)
	for k in put:
		if not m.world.building.get_block(k).is_empty():
			counters["bloques"] += 1
			if rng.randf() < 0.9:
				m.world.building_ask("srv_remove", [k])
				await wait_secs(0.2)

func task_fight(m: Node) -> void:
	var w := sw()
	var hp_id := pid(m)
	var p: Player = m.local_player
	supply(m, "espada_hierro", 1)
	await wait_secs(0.4)
	if not alive(m):
		return
	for i in Inv.HOTBAR:
		var s: Array = m.world.my_inv.get("s", [])
		if i < s.size() and s[i] != null and s[i]["id"] == "espada_hierro":
			m.select_hot(i)
	var sp: Player = srv().players.get_node_or_null(str(hp_id))
	if sp == null:
		return
	if w.enemies.list.size() < 10:
		var at := Vector2(sp.px, sp.pz) + Vector2.from_angle(rng.randf() * TAU) * 5.0
		if not w.wg.liquid(at.x, at.y):
			w.enemies.spawn(["limo", "lobo", "jabali"][rng.randi_range(0, 2)], at)
			counters["enemigos"] += 1
	await wait_secs(0.5)
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 15000 and alive(m) and not quiet and not held and not done:
		p = m.local_player
		var best := Vector2.INF
		for e in m.world.enemies.list.values():
			if e.state != "dead" and e.combat_pos().distance_to(Vector2(p.px, p.pz)) < 14.0:
				var q: Vector2 = e.combat_pos()
				if best == Vector2.INF or q.distance_to(Vector2(p.px, p.pz)) < best.distance_to(Vector2(p.px, p.pz)):
					best = q
		if best == Vector2.INF:
			break
		var d := best - Vector2(p.px, p.pz)
		if d.length() > 1.6:
			p.injected_dir = d.normalized()
		else:
			p.injected_dir = Vector2.ZERO
			p.facing = atan2(d.x, d.y)
			p.request_attack()
			counters["golpes"] += 1
		await wait_secs(0.15)
	stop_bot(m)
	await task_pickup(m)

func task_eat(m: Node) -> void:
	supply(m, "bayas", 3)
	await wait_secs(0.4)
	if alive(m) and m.local_player.request_eat("bayas"):
		counters["comidas"] += 1
	await wait_secs(2.0)

func bot(i: int) -> void:
	var was_alive := true
	while not done:
		var m: Node = mains[i]
		var a := alive(m)
		if was_alive and not a and m.playing and m.local_player != null:
			counters["muertes"] += 1
		was_alive = a
		if quiet or held or not a:
			stop_bot(m)
			await wait_secs(0.3)
			continue
		var r := rng.randf()
		if m.local_player.food < 90.0 and rng.randf() < 0.15:
			await task_eat(m)
		elif r < 0.25:
			await task_wander(m)
		elif r < 0.55:
			await task_harvest(m)
		elif r < 0.75:
			await task_build(m)
		else:
			await task_fight(m)
		await wait_secs(0.2)
	_bots_done += 1

var _bots_done := 0

# ------------------------------------------------------------------ sucesos de grupo
func clear_enemies() -> void:
	for id in sw().enemies.list.keys():
		sw().enemies.remove(id)

func event_sleep() -> void:
	held = true
	await wait_secs(2.0)
	clear_enemies()
	var w := sw()
	var h := w.hora
	w.game_time += fposmod(21.0 - h, 24.0) * Clock.DAY_S / 24.0
	for m in mains:
		w.clock.send(pid(m))
	var beds := {}
	for m in mains:
		if not alive(m):
			continue
		supply(m, "cama", 1)
		await wait_secs(0.4)
		var t: Variant = _free_tile(m, "cama", 2)
		if t != null:
			m.world.ask("srv_place", ["cama", t.x, t.y])
			if await wait_until(func(): return m.world.get_bld(t).get("type", "") == "cama", 2.0):
				beds[m] = t
	var before := w.hora
	for m in beds:
		if alive(m):
			clear_enemies()
			m.world.rest.ask("srv_use_bed", [beds[m]])
			await wait_secs(0.5)
	if await wait_until(func(): return w.hora >= 5.5 and w.hora < 9.0, 4.0):
		counters["noches"] += 1
	else:
		print("  aviso: no se saltó la noche (hora %.1f -> %.1f, en cama %d, camas %d)" % [before, w.hora, w.rest.sleepers.size(), beds.size()])
	for m in beds:
		if alive(m):
			m.world.ask("srv_upgrade", [beds[m].x, beds[m].y])
			await wait_secs(0.3)
	held = false

func _land(at: Vector2) -> bool:
	var w := sw()
	return not w.wg.outside(at.x, at.y) and not w.wg.liquid(at.x, at.y) and w.wg.ground_h(at.x, at.y) < 20.0

## Traslada a los cuatro (como un viaje a pie largo): obliga a descargar y cargar trozos de mundo en todos.
func gather(at: Vector2) -> void:
	var w := sw()
	var i := 0
	for m in mains:
		var q := at
		for k in 20:
			var c := at + Vector2.from_angle(TAU * (i + k * 0.13) / 4.0) * (2.0 + k * 0.4)
			if _land(c):
				q = c
				break
		var why := w.travel(pid(m), q.x, q.y)
		if why == "":
			counters["traslados"] += 1
		i += 1

func event_travel() -> void:
	held = true
	await wait_secs(1.0)
	clear_enemies()
	var to := home
	for k in 200:
		var c := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 1500.0)
		if _land(c) and _land(c + Vector2(6, 6)) and _land(c - Vector2(6, 6)):
			to = c
			break
	home = to
	gather(to)
	await wait_secs(6.0)
	held = false

var _sea := Vector2.INF

func _find_sea() -> Vector2:
	var wg := sw().wg
	for r in range(600, 40000, 40):
		for a in 72:
			var at := Vector2.from_angle(TAU * a / 72.0) * r
			var t := Vector2i(floori(at.x), floori(at.y))
			var s := wg.sample2(t.x, t.y)
			if s.y == WorldGen.W_SEA and s.z == 2 and wg.deep_water(t.x + 0.5, t.y + 0.5):
				return Vector2(t.x + 0.5, t.y + 0.5)
	return Vector2.INF

## Los cuatro suben a un barco y aceptan acelerar el tiempo.
func event_voyage() -> void:
	held = true
	await wait_secs(1.0)
	clear_enemies()
	var w := sw()
	for m in mains:
		m.world.sky.forced_state = "despejado"      # con tormenta el juego no deja acelerar
	if _sea == Vector2.INF:
		_sea = _find_sea()
	if _sea == Vector2.INF:
		for m in mains:
			m.world.sky.forced_state = ""
		held = false
		return
	var bid: int = w.boats._next
	w.boats._next += 1
	w.boats.boats[bid] = {"k": "velero", "x": _sea.x, "z": _sea.y, "yaw": 0.0, "cargo": [], "anchored": true, "riders": []}
	w.boats.share()
	for m in mains:
		if alive(m):
			w.guard.grant(pid(m), _sea)
			m.world.preload_area(_sea.x, _sea.y)
			m.local_player.teleport(_sea.x, _sea.y)
	await wait_secs(3.0)
	for m in mains:
		if alive(m):
			m.world.boats.ask("srv_board", [bid])
			await wait_secs(0.5)
	await wait_secs(1.0)
	var aboard: int = w.boats.boats[bid]["riders"].size()
	var t0 := w.game_time
	if aboard == 4:
		w.enemies.auto_spawn = false                 # y con enemigos cerca tampoco
		clear_enemies()
		for dir in 8:
			srv().world.voyage.ask("srv_propose", [dir, w.voyage.cfg["tramos"].keys()[0]])
			await wait_secs(0.4)
			for i in range(1, 4):
				mains[i].world.voyage.ask("srv_vote", [true])
			await wait_secs(0.8)
			if w.voyage.active():
				break
		if not w.voyage.active():
			print("  aviso: no arrancó el viaje: ", _host_msgs.slice(-3))
		await wait_until(func(): return not w.voyage.active(), 40.0)
		w.voyage.interrupt("fin de la prueba")
		w.enemies.auto_spawn = true
		if w.game_time - t0 > 30.0:
			counters["viajes"] += 1
		else:
			print("  aviso: el viaje solo avanzó %.1f s: %s" % [w.game_time - t0, _host_msgs.slice(-3)])
	else:
		print("  aviso: solo %d de 4 a bordo" % aboard)
	await wait_secs(1.0)
	for m in mains:
		if w.boats.boat_of(pid(m)) != 0:
			w.boats.leave(pid(m))
	w.boats.boats.erase(bid)
	w.boats.share()
	for m in mains:
		m.world.sky.forced_state = ""
	home = Vector2(0, 8)
	gather(home)
	await wait_secs(6.0)
	held = false

## Un invitado sale y vuelve a entrar.
func event_rejoin(i: int) -> void:
	held = true
	await wait_secs(2.0)
	var m: Node = mains[i]
	stop_bot(m)
	m.back_to_menu()
	await wait_secs(2.0)
	m.join_game("127.0.0.1", port, names_[i], Color.BLUE)
	if await wait_until(func(): return m.playing and m.local_player != null and srv().players.get_child_count() == 4, 30.0):
		counters["reentradas"] += 1
	else:
		print("  FALLO: el invitado %d no pudo volver a entrar" % i)
	held = false

# ------------------------------------------------------------------ comparación
static func _slots(inv: Dictionary) -> Array:
	var res: Array = []
	for s in inv.get("s", []):
		res.append("" if s == null else "%s:%d" % [s["id"], int(s["n"])])
	var extra: Array = []
	for k in inv.get("res", {}):
		extra.append("%s:%d" % [k, int(inv["res"][k])])
	extra.sort()
	while not res.is_empty() and res.back() == "":
		res.pop_back()
	return res + extra

static func _bld_sig(b: Dictionary) -> String:
	var items: Array = []
	for s in b.get("s", []):
		if s != null:
			items.append("%s:%d" % [s["id"], int(s["n"])])
	return "%s/%d/%s" % [b.get("type", ""), int(b.get("level", 1)), ",".join(items)]

func _terrain(w: World) -> Dictionary:
	var res := {}
	for cc in w.diffs:
		var d: Dictionary = w.diffs[cc]
		for t in d["rm"]:
			res["rm %s" % t] = 1
		for t in d["hits"]:
			res["hit %s" % t] = int(d["hits"][t])
		for t in d["bld"]:
			res["bld %s" % t] = _bld_sig(d["bld"][t])
		for k in d.get("blk", {}):
			var b: Dictionary = d["blk"][k]
			res["blk %s" % k] = "" if b.is_empty() else "%s/%s/%s" % [b.get("p", ""), b.get("m", ""), b.get("o", false)]
	return res

static func _dict_diff(a: Dictionary, b: Dictionary, out: Array, tag: String) -> int:
	var n := 0
	for k in a:
		if not b.has(k) or b[k] != a[k]:
			n += 1
			if out.size() < 12:
				out.append("%s %s: anfitrión %s / invitado %s" % [tag, k, a[k], b.get(k, "-")])
	for k in b:
		if not a.has(k):
			n += 1
			if out.size() < 12:
				out.append("%s %s: solo en el invitado (%s)" % [tag, k, b[k]])
	return n

static func _keys(d: Dictionary) -> Dictionary:
	var r := {}
	for k in d:
		r[k] = 1
	return r

## Diferencias anfitrión / invitado por tipo.
func compare(detail: Array) -> Dictionary:
	var res := {"terreno": 0, "suelo": 0, "inventario": 0, "posicion": 0, "vida": 0, "reloj": 0, "enemigos": 0, "animales": 0, "npc": 0, "sacos": 0}
	var w := sw()
	var th := _terrain(w)
	var dh := {}
	for id in w.drops:
		dh[id] = "%s:%d" % [w.drops[id]["item"], int(w.drops[id]["n"])]
	for i in range(1, 4):
		var m: Node = mains[i]
		if not m.playing or m.local_player == null:
			continue
		var g: World = m.world
		var tag := "inv%d" % i
		var id := pid(m)
		res["terreno"] += _dict_diff(th, _terrain(g), detail, tag + " terreno")
		var dg := {}
		for k in g.drops:
			dg[k] = "%s:%d" % [g.drops[k]["item"], int(g.drops[k]["n"])]
		res["suelo"] += _dict_diff(dh, dg, detail, tag + " suelo")
		if w.inv.has(id) and _slots(w.inv[id]) != _slots(g.my_inv):
			res["inventario"] += 1
			detail.append("%s inventario: %s / %s" % [tag, _slots(w.inv[id]), _slots(g.my_inv)])
		for p in srv().players.get_children():
			var q: Player = m.players.get_node_or_null(str(p.peer_id))
			if q == null:
				res["posicion"] += 1
				detail.append("%s no ve al jugador %d" % [tag, p.peer_id])
				continue
			if Vector2(p.px - q.px, p.pz - q.pz).length() > 1.5:
				res["posicion"] += 1
				detail.append("%s jugador %d: anfitrión %.1f,%.1f / invitado %.1f,%.1f" % [tag, p.peer_id, p.px, p.pz, q.px, q.pz])
			if absf(p.hp - q.hp) > 3.0:
				res["vida"] += 1
				detail.append("%s vida de %d: %.0f / %.0f" % [tag, p.peer_id, p.hp, q.hp])
		if absf(w.game_time - g.game_time) > 1.5:
			res["reloj"] += 1
			detail.append("%s reloj: %.1f / %.1f" % [tag, w.game_time, g.game_time])
		res["enemigos"] += _dict_diff(_keys(w.enemies.list), _keys(g.enemies.list), detail, tag + " enemigo")
		res["animales"] += _dict_diff(_keys(w.animals.list), _keys(g.animals.list), detail, tag + " animal")
		res["npc"] += _dict_diff(_keys(w.npcs.list), _keys(g.npcs.list), detail, tag + " npc")
		res["sacos"] += _dict_diff(_keys(w.rest.sacks), _keys(g.rest.sacks), detail, tag + " saco")
	return res

# ------------------------------------------------------------------ muestras
static func pct(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return s[mini(s.size() - 1, int(s.size() * q))]

static func rss_mb() -> float:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return 0.0
	for i in 80:
		var l := f.get_line()
		if l.begins_with("VmRSS:"):
			return float(l.get_slice(":", 1).strip_edges().get_slice(" ", 0)) / 1024.0
	return 0.0

static func cpu_s() -> float:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null:
		return 0.0
	var v := f.get_line().get_slice(")", 1).strip_edges().split(" ")
	return (float(v[11]) + float(v[12])) / 100.0

static func _count_nodes(n: Node, by: Dictionary, path: String) -> void:
	for c in n.get_children():
		var key := path
		var s: Script = c.get_script()
		var kind: String = s.resource_path.get_file() if s != null else c.get_class()
		key = kind if path == "" else path
		by[kind] = int(by.get(kind, 0)) + 1
		_count_nodes(c, by, key)

func sample() -> void:
	quiet = true
	await wait_secs(0.3)
	sw().enemies.frozen = true
	await wait_secs(2.5)
	await wait_until(func(): return not held, 90.0)
	var detail: Array = []
	var diff := compare(detail)
	sw().enemies.frozen = false
	for id in sw().guard.fixes:
		var n := int(sw().guard.fixes[id])
		counters["correcciones"] += n - int(_fix_seen.get(id, 0))
		_fix_seen[id] = n
	var frames := Engine.get_process_frames()
	var cpu := cpu_s()
	var total_diff := 0
	for k in diff:
		total_diff += diff[k]
	var row := {
		"min": now() / 60.0,
		"mem_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		"rss_mb": rss_mb(),
		"nodos": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"huerfanos": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objetos": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"recursos": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"fis_p50": pct(_phys, 0.5), "fis_p99": pct(_phys, 0.99),
		"proc_p50": pct(_proc, 0.5), "proc_p99": pct(_proc, 0.99), "proc_max": pct(_proc, 1.0),
		"host_p50": pct(_host_ms, 0.5), "host_p99": pct(_host_ms, 0.99),
		"cpu_ms_fotograma": (cpu - _cpu0) * 1000.0 / maxi(frames - _frames0, 1),
		"fps": (frames - _frames0) / maxf(now() - _last_sample, 0.001),
		"chunks": mains.map(func(m): return m.world.chunks.size()).reduce(func(a, b): return a + b),
		"enemigos": sw().enemies.list.size(), "animales": sw().animals.list.size(), "npc": sw().npcs.list.size(),
		"edificios": sw().all_buildings().size(), "suelo": sw().drops.size(), "diffs": sw().diffs.size(),
		"dif": total_diff,
		"red_kBs_cliente": _sent_bytes() / 3000.0 / maxf(now() - _last_sample, 0.001),
	}
	for k in diff:
		row["d_" + k] = diff[k]
	samples.append(row)
	var line := ""
	for k in row:
		line += "%s=%s " % [k, ("%.2f" % row[k]) if row[k] is float else str(row[k])]
	print("MUESTRA ", line)
	print("  hechos ", counters)
	for d in detail.slice(0, 8):
		print("    ", d)
	var by := {}
	_count_nodes(root, by, "")
	var top: Array = by.keys()
	top.sort_custom(func(a, b): return by[a] > by[b])
	print("  nodos por tipo: ", ", ".join(top.slice(0, 10).map(func(k): return "%s %d" % [k, by[k]])))
	if _out != null:
		if samples.size() == 1:
			_out.store_line(",".join(row.keys()))
		_out.store_line(",".join(row.values().map(func(v): return ("%.3f" % v) if v is float else str(v))))
		_out.flush()
	_proc.clear()
	_phys.clear()
	_host_ms.clear()
	_cpu0 = cpu_s()
	_frames0 = Engine.get_process_frames()
	_last_sample = now()
	quiet = false

var _last_sample := 0.0

## Bytes que ha enviado el anfitrión desde la última muestra (ENet, los tres invitados juntos).
func _sent_bytes() -> float:
	var peer := srv().multiplayer.multiplayer_peer as ENetMultiplayerPeer
	return peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA) if peer != null else 0.0

# ------------------------------------------------------------------ bucle principal
func drive(total_s: float) -> void:
	if out_path != "":
		_out = FileAccess.open(out_path, FileAccess.WRITE)
	_t0 = Time.get_ticks_msec()
	_cpu0 = cpu_s()
	_frames0 = Engine.get_process_frames()
	home = Vector2(0, 8)
	var dir_up := func(m): m.world.players_root.get_node(str(pid(m))).input_enabled = true
	for m in mains:
		dir_up.call(m)
	for i in 4:
		bot(i)
	var next := {"sample": sample_s, "sleep": sleep_every * 0.5, "travel": travel_every * 0.6, "rejoin": rejoin_s * 0.8, "voyage": voyage_every * 0.35}
	var guest := 1
	while now() < total_s:
		await wait_secs(0.5)
		var t := now()
		if t >= next["sample"]:
			await sample()
			next["sample"] += sample_s
		elif t >= next["sleep"]:
			await event_sleep()
			next["sleep"] = now() + sleep_every
		elif t >= next["travel"]:
			await event_travel()
			next["travel"] = now() + travel_every
		elif t >= next["voyage"]:
			await event_voyage()
			next["voyage"] = now() + voyage_every
		elif t >= next["rejoin"]:
			await event_rejoin(guest)
			guest = guest % 3 + 1
			next["rejoin"] = now() + rejoin_s
	await sample()
	done = true
	await wait_until(func(): return _bots_done == 4, 30.0)

func shutdown() -> void:
	for i in [3, 2, 1, 0]:
		mains[i]._stop_net()
	for m in mains:
		m.queue_free()
	for p in _probes:
		p.queue_free()
	await wait_secs(0.5)

func _run() -> void:
	if not await setup():
		print("RESULTADO: FALLO (no se pudo montar la partida)")
		quit(1)
		return
	await drive(minutes * 60.0)
	print("RESISTENCIA terminada: %.1f min, %s" % [now() / 60.0, counters])
	await shutdown()
	quit(0)
