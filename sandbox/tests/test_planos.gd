# © 2026 Byleem Codex.
# Mundo grande y por planos (MUNDO_V3.md §2): precisión float64 lejos del origen, tope del borde, precarga,
# traslado validado por el anfitrión y cuatro jugadores muy separados que no se ven ni se golpean.
#   godot --headless --path . -s tests/test_planos.gd
extends SceneTree

const PORT := 17807
const S := 524288.0
const DT := 1.0 / 60.0
const PLANES := [[0.0, 0.0], [S, 0.0], [-S, 0.0], [0.0, S], [0.0, -S], [S, S], [-S, S], [S, -S], [-S, -S],
	[240000.0, 0.0], [0.0, -240000.0]]

## Generador de prueba: llano e igual en todas partes, con un árbol y un charco junto al centro de cada plano.
class Llano extends WorldGen:
	var limite := 1.5 * 524288.0

	static func rel(t: int) -> int:
		var r := t - roundi(t / 524288.0) * 524288
		if absi(r) > 200000:            # las dos posiciones a 240 km
			r -= signi(r) * 240000
		return r

	func outside(x: float, z: float) -> bool:
		return absf(x) > limite or absf(z) > limite

	func level(_tx: int, _tz: int) -> int:
		return 1

	func sample2(_tx: int, _tz: int) -> Vector4i:
		return Vector4i(1, W_NONE, 0, R_MEADOW)

	func mount_rise(_tx: int, _tz: int, _d: float) -> int:
		return 0

	func is_water_tile(tx: int, tz: int, _lv: int) -> bool:
		return rel(tz) == -50 and rel(tx) >= 0 and rel(tx) < 4

	func ramp_of(_tx: int, _tz: int, _lv: int, _nl: Array, _water: bool) -> int:
		return NONE_RAMP

	func prop_at(tx: int, tz: int) -> Dictionary:
		if rel(tx) == 8 and rel(tz) == 40:
			return {"t": Vector2i(tx, tz), "id": "nat_oak", "kind": "tree", "off": Vector2(0.1, -0.05)}
		return {}

	func _prop2(_tx: int, _tz: int, _s: Vector4i, _ramp: int) -> Dictionary:
		return {}

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func wait_secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await process_frame

func llano(w: World, gen: int = 2) -> Llano:
	var g := Llano.new()
	g.setup(w.seed_value, w.radius, w.pack, gen)
	g.ice = w.ice.solid_tile
	return g

## Cambia el generador de un mundo ya en marcha.
func flatten(w: World) -> void:
	w._clear()
	w.wg = llano(w)
	w._gen_id += 1
	w._prop_cache.clear()

## Trayectoria (relativa al plano) andando `n` pasos desde `from`.
func path(wg: WorldGen, off: Array, from: Vector2, dir: Vector2, n: int, solids: Callable = Callable()) -> Array:
	var s := Movement.State.new()
	Movement.place(wg, s, off[0] + from.x, off[1] + from.y)
	var res: Array = []
	for i in n:
		Movement.step(wg, s, dir, false, DT, Movement.SPEED, solids)
		res.append([s.x - off[0], s.z - off[1]])
	return res

static func apart(a: Array, b: Array) -> float:
	var worst := 0.0
	for i in a.size():
		worst = maxf(worst, maxf(absf(a[i][0] - b[i][0]), absf(a[i][1] - b[i][1])))
	return worst

static func jitter(a: Array) -> float:
	var worst := 0.0
	for i in range(a.size() - 60, a.size()):
		worst = maxf(worst, maxf(absf(a[i][0] - a[i - 1][0]), absf(a[i][1] - a[i - 1][1])))
	return worst

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var mains: Array = [make_main("Srv"), make_main("Cli1"), make_main("Cli2"), make_main("Cli3")]
	var srv: Node = mains[0]
	await process_frame
	var sw: World = srv.world
	SaveStore.root = "user://pruebas_planos_%d" % Time.get_ticks_usec()
	srv.host_game(PORT, 77, 62500.0, "Anfitrion", Color.RED, "Planos")
	await wait_secs(0.3)
	for i in range(1, 4):
		mains[i].join_game("127.0.0.1", PORT, "Cliente%d" % i, Color.BLUE)
		check(await wait_until(func(): return mains[i].playing and mains[i].local_player != null, 15.0), "entra el cliente %d" % i)
	check(await wait_until(func(): return srv.players.get_child_count() == 4, 10.0), "cuatro jugadores")
	check(sw.wg.get_script() == load("res://scripts/worldgen.gd"), "con gen 2 World sigue usando WorldGen")
	for m in mains:
		flatten(m.world)
	sw.enemies.auto_spawn = false
	sw.animals.auto_spawn = false
	await wait_secs(0.3)
	var g: WorldGen = sw.wg
	var copy := g.for_thread()
	check(copy != g and copy.get_script() == g.get_script(), "los hilos reciben una copia del mismo generador")

	# ---- andar 200 m: igual en todas partes
	var dir := Vector2(0.8, 0.6)
	var frames_200 := roundi(200.0 / (Movement.SPEED * DT))
	var base := path(g, PLANES[0], Vector2(1.3, 1.7), dir, frames_200)
	var d0 := Vector2(base[-1][0] - 1.3, base[-1][1] - 1.7).length()
	check(absf(d0 - 200.0) < 2.0, "en el origen se andan %.2f m" % d0)
	var worst := 0.0
	for off in PLANES:
		var p := path(g, off, Vector2(1.3, 1.7), dir, frames_200)
		var d := Vector2(p[-1][0] - 1.3, p[-1][1] - 1.7).length()
		worst = maxf(worst, absf(d - d0) / d0)
	check(worst < 0.01, "en los 9 planos y a 240 km se anda lo mismo (peor %.5f %%)" % (worst * 100.0))

	# ---- contra un tronco (recurso del mundo) y un muro (cofre): mismo recorrido y sin temblor
	for off in PLANES:
		var t := Vector2i(int(off[0]) + 8, int(off[1]) + 44)
		sw._d(sw.chunk_of(t), true)["bld"][t] = {"type": "cofre", "level": 1, "owner": 1, "stock": 0.0, "items": {}}
	# [nombre, salida, rumbo, pasos, se queda quieto al final]
	for c in [["tronco de frente", Vector2(5.5, 40.45), Vector2(1, 0), 150, false],
			["tronco de refilón", Vector2(5.5, 40.75), Vector2(1, 0), 150, false],
			["muro de frente", Vector2(5.5, 44.5), Vector2(1, 0), 150, true],
			["muro en diagonal", Vector2(7.0, 43.1), Vector2(0.6, 0.8), 150, false]]:
		var ref := path(g, PLANES[0], c[1], c[2], c[3], sw.solids_near)
		var free := path(g, PLANES[0], c[1], c[2], c[3])
		var diff := 0.0
		var shake := 0.0
		for off in PLANES:
			var p := path(g, off, c[1], c[2], c[3], sw.solids_near)
			diff = maxf(diff, apart(p, ref))
			if c[4]:
				shake = maxf(shake, jitter(p))
		check(apart(ref, free) > 0.02, "%s: el obstáculo desvía el paso" % c[0])
		check(diff < 0.001, "%s: mismo recorrido en todos los planos (difiere %.5f m)" % [c[0], diff])
		if c[4]:
			check(shake < 0.001, "%s: sin temblor (%.5f m)" % [c[0], shake])

	# ---- velocidad medida de un enemigo y dibujo de un animal, lejos
	var e := sw.enemies.spawn("limo", Vector2(S + 20.0, 20.0))
	var a := sw.animals.spawn("vaca", Vector2(S + 24.0, 20.0))
	var step := 4.2 * DT
	e.vel = 4.2
	var vmin := INF
	var vmax := 0.0
	for i in 120:
		e.dx = S + 20.0 + i * step
		e.dz = 20.0
		e._measure(DT)
		vmin = minf(vmin, e.vel)
		vmax = maxf(vmax, e.vel)
	check(absf(vmin - 4.2) < 0.01 and absf(vmax - 4.2) < 0.01, "velocidad medida estable (%.3f a %.3f m/s)" % [vmin, vmax])
	sw._rebase(S, 0.0)
	var last := 0.0
	var uneven := 0.0
	for i in 120:
		a.st.x = S + 24.0 + i * step
		a.draw(DT, false)
		if i > 90:
			uneven = maxf(uneven, absf((a.position.x - last) - step))
		last = a.position.x
	check(uneven < 0.002, "el animal se dibuja avanzando parejo (desvío %.4f m)" % uneven)
	sw.animals.remove(a.id)
	sw.enemies.remove(e.id)

	# ---- tope del borde con wg.outside (v3: centro desplazado)
	var g3 := llano(sw, 3)
	g3.limite = 100.0
	var edge := path(g3, [0.0, 0.0], Vector2(97.0, 0.5), Vector2(1, 0.5).normalized(), 200)
	check(edge[-1][0] <= 100.0 and edge[-1][0] > 99.8 and edge[-1][1] > 4.0, "v3: el borde frena y deja deslizar (%.2f, %.2f)" % [edge[-1][0], edge[-1][1]])
	var v2 := WorldGen.new()
	v2.setup(1, 500.0, null, 2)
	var s := Movement.State.new()
	s.x = 600.0
	s.grounded = false
	Movement.step(v2, s, Vector2.ZERO, false, DT)
	check(absf(s.x - 499.0) < 0.001, "v1/v2: el tope sigue siendo el círculo")

	# ---- precarga
	var w2: World = mains[2].world
	check(not w2.area_ready(-S, 100.0), "la zona lejana no está cargada")
	w2.preload_area(-S, 100.0)
	check(await wait_until(func(): return w2.area_ready(-S, 100.0), 15.0), "precarga los 9 chunks")
	await wait_secs(0.5)
	check(w2.area_ready(-S, 100.0) and w2.area_ready(mains[2].local_player.px, mains[2].local_player.pz),
		"se conservan sin soltar los de alrededor del jugador")

	# ---- traslado con animales atados, validado por el anfitrión
	var ids: Array = [1]
	for i in range(1, 4):
		ids.append(mains[i].local_player.peer_id)
	var cid: int = ids[1]
	var sp: Player = srv.players.get_node(str(cid))
	var cow := sw.animals.spawn("vaca", Vector2(sp.px + 1.0, sp.pz), false, true)
	cow.leader = cid
	check(sw.travel(cid, 3.0 * S, 0.0) == "Fuera del mundo", "rechaza salir del mundo")
	check(sw.travel(cid, S + 1.5, -49.5) == "Hay agua en el destino", "rechaza caer al agua")
	check(sw.travel(999, S, 0.0) != "", "rechaza a quien no está")
	check(mains[1].world.travel(cid, S, 0.0) == "Solo el anfitrión", "un cliente no puede trasladar")
	var hp := sp.hp
	sp.hp = 0.0
	check(sw.travel(cid, S, 0.0) != "", "rechaza a un jugador caído")
	sp.hp = hp
	var dest := [[3.5, 3.5], [S + 3.123456, 3.5], [3.5, S + 3.5], [240003.5, 3.5]]
	for i in 4:
		check(sw.travel(ids[i], dest[i][0], dest[i][1]) == "", "el anfitrión traslada al jugador %d" % i)
	var near_dest := func(x: float, z: float, i: int, r: float) -> bool: return Vector2(x - dest[i][0], z - dest[i][1]).length() < r
	check(await wait_until(func(): return range(4).all(func(i):
		var p: Player = srv.players.get_node(str(ids[i]))
		return near_dest.call(p.px, p.pz, i, 0.5)), 10.0), "el anfitrión ve a los cuatro en destino")
	check(await wait_until(func(): return near_dest.call(cow.st.x, cow.st.z, 1, 3.0), 5.0), "la vaca atada viaja con él")
	await wait_secs(2.5)
	check(cow.leader == cid and near_dest.call(cow.st.x, cow.st.z, 1, 3.0), "y sigue atada")
	var w1: World = mains[1].world
	check(await wait_until(func(): return w1.animals.list.has(cow.id) and near_dest.call(w1.animals.list[cow.id].st.x, w1.animals.list[cow.id].st.z, 1, 3.0), 5.0),
		"el cliente ve a la vaca allí")
	var seen_by_2: Player = mains[2].players.get_node(str(cid))
	check(await wait_until(func(): return absf(seen_by_2.px - mains[1].local_player.px) < 0.001, 5.0),
		"la posición lejana se replica en float64 (error %.6f m)" % absf(seen_by_2.px - mains[1].local_player.px))
	check(await wait_until(func(): return w1.area_ready(dest[1][0], dest[1][1]), 10.0), "el terreno de destino se carga")

	# ---- cuatro jugadores muy separados: no se ven, no se oyen, no se golpean
	sw.enemies.frozen = true
	var foes: Array = []
	for i in 4:
		var f := sw.enemies.spawn("limo", Vector2(dest[i][0], dest[i][1] + 1.2))
		f.yaw = PI
		foes.append(f)
	var cross := 0
	var own := 0
	var t0 := Time.get_ticks_msec()
	for i in 4:
		for j in 4:
			var p: Player = srv.players.get_node(str(ids[j]))
			var was := [p.anim, p.moving]
			p.anim = "run"
			p.moving = true
			var at := Vector2(p.px, p.pz)
			var seen: bool = sw.enemies.sees(foes[i], p)
			var heard: bool = sw.enemies.hears(foes[i], p)
			var line: bool = sw.enemies.line_clear(foes[i].combat_pos(), at)
			p.anim = was[0]
			p.moving = was[1]
			if i == j:
				own += 1 if seen and heard and line else 0
			else:
				cross += 1 if seen or heard or line else 0
	var ms := Time.get_ticks_msec() - t0
	check(own == 4, "cada enemigo ve y oye al jugador de su lado (%d de 4)" % own)
	check(cross == 0, "ninguno ve, oye ni tiene línea con los de otro plano (%d casos)" % cross)
	check(ms < 200, "y comprobarlo no cuesta (%d ms)" % ms)
	await wait_secs(0.6)
	var full: float = foes[0].hp
	t0 = Time.get_ticks_msec()
	mains[1].world.combat.ask("srv_swing", [0.0, false])
	check(await wait_until(func(): return foes[1].hp < full, 3.0), "el golpe alcanza al enemigo de al lado")
	check(Time.get_ticks_msec() - t0 < 1500 and foes[0].hp == full and foes[2].hp == full and foes[3].hp == full,
		"y a ningún otro, sin parar al anfitrión")
	var wrong: Array = []
	sw.enemies.struck.connect(func(eid, peer, _w, _d):
		for i in 4:
			if foes[i].id == eid and ids[i] != peer:
				wrong.append([eid, peer]))
	sw.enemies.frozen = false
	var bad_target := 0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		for i in 4:
			if is_instance_valid(foes[i]) and foes[i].target != 0 and foes[i].target != ids[i]:
				bad_target += 1
		await process_frame
	check(bad_target == 0 and wrong.is_empty(), "persiguiendo, cada uno solo va a por el de su lado")

	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	for i in [3, 2, 1, 0]:      # primero los clientes: cada uno cierra su red antes de desmontar
		mains[i]._stop_net()
		await wait_secs(0.2)
	for m in mains:
		m.queue_free()
	await wait_secs(0.5)
	quit(fails)
