# © 2026 Byleem Codex.
# Buceo: equipo y oxígeno, profundidad, subir sin meterse en paredes, desmayo, peligros, hielo y fondos v3.
#   godot --headless --path . -s tests/test_buceo.gd
extends SceneTree

const PORT := 17813
var fails := 0
var srv: Node
var cli: Node
var w: World
var cw: World
var sp: Player       # jugador del anfitrión
var cp: Player       # jugador del cliente
var sid := 1
var cid := 0
var msgs: Array = []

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
	await wait_until(func(): return false, s)

func count(id: int, item: String) -> int:
	return Inv.count(w.inv[id], item)

## Cuántos hay en total: mochilas, carga y alforjas.
func total(item: String) -> int:
	var n := 0
	for id in w.inv:
		n += count(id, item)
	for b in w.boats.boats.values():
		for sl in b["cargo"]:
			if sl != null and sl["id"] == item:
				n += int(sl["n"])
	for t in w.mounts.tacks.values():
		for sl in (t["bags"] if t["bags"] != null else []):
			if sl != null and sl["id"] == item:
				n += int(sl["n"])
	return n

func hold(id: int, item: String) -> void:
	w.inv[id] = {}
	Inv.norm(w.inv[id])
	if item != "":
		w.inv[id]["s"][0] = {"id": item, "n": 1}
		if Economy.max_dur(item) > 0:
			w.inv[id]["s"][0]["d"] = Economy.max_dur(item)
	w.send_inv(id)

func setup_game(world_name: String) -> void:
	SaveStore.root = "user://pruebas_%s_%d" % [world_name, Time.get_ticks_usec()]
	seed(7)
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	srv.new_difficulty = "tranquila"
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, world_name)
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	cw = cli.world
	w.animals.auto_spawn = false
	w.enemies.auto_spawn = false
	w.sky.forced_season = 2
	cw.sky.forced_season = 2
	for x in [w, cw]:
		x.sky.forced_state = "despejado"
	cid = cli.local_player.peer_id
	sp = srv.local_player
	cp = cli.local_player
	cw.message.connect(func(t): msgs.append(t))

func finish() -> void:
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	cli._stop_net()
	srv._stop_net()
	quit(1 if fails > 0 else 0)

## Primera casilla de mar de esa profundidad (rodeada de agua), buscando en anillos.
func find_sea(depth: int) -> Vector2:
	var wg := w.wg
	for r in range(600, 40000, 40):
		for a in 72:
			var at := Vector2.from_angle(TAU * a / 72.0) * r
			var t := Vector2i(floori(at.x), floori(at.y))
			var s := wg.sample2(t.x, t.y)
			if s.y == WorldGen.W_SEA and s.z == depth and wg.deep_water(t.x + 0.5, t.y + 0.5):
				return Vector2(t.x + 0.5, t.y + 0.5)
	return Vector2.INF

## Orilla: [punto de tierra, punto de agua a unos metros, dirección de la tierra al mar].
func find_shore() -> Array:
	var sea := find_sea(1)
	var back := -sea.normalized()
	for side in [back, back.rotated(PI / 2), back.rotated(-PI / 2), -back]:
		for i in 600:
			var q: Vector2 = sea + side * (i * 0.5)
			if Boats.walkable(w, q):
				var land: Vector2 = q + side * 0.8
				var water: Vector2 = q - side * 3.0
				if Boats.walkable(w, land) and w.wg.liquid(water.x, water.y):
					return [land, water, -side]
				break
	return []

func _initialize() -> void:
	World.new_gen = 2
	_run()

func equip(items: Array) -> void:
	hold(cid, "")
	for it in items:
		w.give(cid, it, 1, true)

func state() -> Dictionary:
	return w.diving.divers.get(cid, {})

func go(at: Vector2) -> void:
	cp.teleport(at.x, at.y)
	await wait_secs(0.8)

func up() -> void:
	w.diving.stop(cid)
	await wait_secs(0.3)

func _run() -> void:
	await setup_game("Buceo")
	w.diving.auto_hazards = false
	var s1 := find_sea(1)
	var s3 := find_sea(3)
	check(s1 != Vector2.INF and s3 != Vector2.INF, "hay mar somero y hondo")

	print("-- equipo y oxígeno")
	await go(s3)
	equip([])
	await wait_secs(0.3)
	cw.diving.ask("srv_dive", [1])
	check(await wait_until(func(): return state().get("d", 0) == 1 and cp.ride.get("type", "") == "dive", 3.0), "sin equipo: capa 1")
	check(state()["max"] == 15.0, "15 s de aire")
	cw.diving.ask("srv_dive", [1])
	await wait_secs(0.3)
	check(state()["d"] == 1, "no baja más sin equipo")
	var o0: float = state()["o"]
	await wait_secs(2.0)
	check(absf(o0 - state()["o"] - 2.0) < 0.5, "gasta 1 por segundo (%.1f)" % (o0 - state()["o"]))
	check(await wait_until(func(): return absf(float(cw.diving.mine.get("o", 99.0)) - state()["o"]) < 0.6, 2.0), "el cliente ve su aire")
	await up()
	for e in [[["snorkel"], 30.0, 1], [["mascara_buceo", "aletas"], 60.0, 2], [["escafandra"], 40.0, 2], [["escafandra", "farol_estanco", "aceite_pescado"], 40.0, 3]]:
		equip(e[0])
		check(w.diving.oxygen_max(cid, s3) == e[1] and Diving.max_depth(w.inv[cid]) == e[2], "%s: %d s, capa %d" % [str(e[0]), int(e[1]), e[2]])
	equip(["mascara_buceo", "aletas"])
	await go(s3)
	cw.diving.ask("srv_dive", [1])
	await wait_secs(0.3)
	cw.diving.ask("srv_dive", [1])
	check(await wait_until(func(): return state().get("d", 0) == 2, 3.0), "con máscara y aletas: capa 2")
	o0 = state()["o"]
	await wait_secs(2.0)
	check(absf(o0 - state()["o"] - 2.5) < 0.6, "en capa 2 gasta x1,25 (%.1f)" % (o0 - state()["o"]))
	var p0 := Vector2(cp.px, cp.pz)
	cp.injected_dir = Vector2(1, 0)
	await wait_secs(1.0)
	cp.injected_dir = Vector2.ZERO
	var v := Vector2(cp.px, cp.pz).distance_to(p0)
	check(v > 1.7 and v < 2.6, "nada con aletas (%.1f m/s)" % v)
	cw.diving.ask("srv_dive", [-1])
	await wait_secs(0.3)
	cw.diving.ask("srv_dive", [-1])
	check(await wait_until(func(): return state().is_empty() and cp.ride.is_empty(), 3.0), "sube hasta la superficie")

	print("-- manguera al bote")
	equip(["escafandra"])
	var cargo: Array = []
	cargo.resize(12)
	w.boats.boats[99] = {"k": "bote", "x": s3.x + 5.0, "z": s3.y, "yaw": 0.0, "cargo": cargo, "anchored": true, "riders": []}
	w.boats.share()
	check(w.diving.oxygen_max(cid, s3) == -1.0 and w.diving.oxygen_max(cid, s3 + Vector2(20, 0)) == 40.0, "sin límite a menos de 12 m del bote")

	print("-- ahogo y desmayo")
	await go(s3)
	equip([])
	w.give(cid, "piedra", 5, true)
	cw.diving.ask("srv_dive", [1])
	await wait_until(func(): return not state().is_empty(), 3.0)
	state()["o"] = 0.0
	var hp := cp.hp
	check(await wait_until(func(): return cp.hp <= hp - 5.0, 3.0), "sin aire pierde 5 de vida por segundo")
	cp.hp = 4.0
	cp.st.hp = 4.0
	await wait_secs(0.3)
	check(await wait_until(func(): return state().is_empty() and msgs.any(func(t): return t.contains("desmayado")), 4.0), "se desmaya en vez de morir")
	await wait_secs(0.5)
	check(cp.hp > 0.0 and count(cid, "piedra") == 5 and Vector2(cp.px, cp.pz).distance_to(Vector2(w.boats.boats[99]["x"], s3.y)) < 6.0, "despierta junto al bote sin perder nada")
	w.boats.boats.clear()
	w.boats.share()
	cp.hp = 100.0
	cp.st.hp = 100.0

	print("-- subir sin meterse en paredes")
	await go(s1)
	cw.diving.ask("srv_dive", [1])
	await wait_until(func(): return not state().is_empty(), 3.0)
	await wait_secs(1.8)
	var frozen := {}
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			frozen[Vector2i(floori(cp.px) + dx, floori(cp.pz) + dz)] = true
	var ice := func(x: int, z: int): return frozen.has(Vector2i(x, z))
	w.wg.ice = ice
	cw.wg.ice = ice
	cw.diving.ask("srv_dive", [-1])
	await wait_until(func(): return state().is_empty(), 3.0)
	await wait_secs(0.8)
	var here := Vector2(cp.px, cp.pz)
	check(w.wg.liquid(here.x, here.y) or Boats.walkable(w, here), "bajo el hielo sale por un sitio libre")
	w.wg.ice = w.ice.solid_tile
	cw.wg.ice = cw.ice.solid_tile
	var shore := find_shore()
	await go(shore[0])
	cw.diving.ask("srv_dive", [1])
	await wait_secs(0.4)
	check(state().is_empty(), "desde tierra no se bucea")
	var shallow := Vector2.INF
	for i in 60:
		var q: Vector2 = shore[0] + shore[2] * (i * 0.25)
		if w.wg.liquid(q.x, q.y) and not w.wg.deep_water(q.x, q.y):
			shallow = q
			break
	if shallow != Vector2.INF:
		await go(shallow)
		cw.diving.ask("srv_dive", [1])
		await wait_secs(0.4)
		check(state().is_empty(), "donde no cubre no se bucea")
	print("-- peligros")
	equip(["mascara_buceo", "aletas"])
	await go(s3)
	cp.hp = 100.0
	cp.st.hp = 100.0
	cw.diving.ask("srv_dive", [1])
	await wait_until(func(): return not state().is_empty(), 3.0)
	var at := Vector2(cp.px, cp.pz)
	var hid := w.diving.add_hazard("medusa", at, 1)
	check(await wait_until(func(): return cp.hp < 100.0, 3.0) and state()["slow"] > 0.0, "la medusa pica y frena")
	check(await wait_until(func(): return cw.diving.hazards.has(hid), 2.0), "el cliente la ve")
	w.diving.hazards.clear()
	cp.hp = 100.0
	cp.st.hp = 100.0
	await wait_secs(0.3)
	w.diving.add_hazard("tiburon", at + Vector2(4, 0), 1)
	await wait_secs(2.0)
	check(cp.hp == 100.0, "el tiburón ronda sin atacar")
	w.difficulty = "normal"
	w.give(cid, "pescado", 1, true)
	check(await wait_until(func(): return cp.hp < 100.0, 5.0), "con pescado crudo encima, embiste")
	w.inv[cid]["s"][0] = {"id": "arpon", "n": 1, "d": 200}
	w.inv[cid]["sel"] = 0
	w.send_inv(cid)
	await wait_secs(0.3)
	var shark: Dictionary = w.diving.hazards.values()[0]
	shark["x"] = cp.px + 2.0
	shark["z"] = cp.pz
	cw.explore_use(cp, "arpon")
	check(await wait_until(func(): return shark["flee"] > 0.0, 2.0), "el arpón lo ahuyenta")
	w.difficulty = "tranquila"
	await up()
	check(await wait_until(func(): return w.diving.hazards.is_empty(), 2.0), "sin buceadores no quedan peligros")

	print("-- fondos del mundo v3")
	var wg := WorldGen.make(3)
	wg.setup(2024, 250000.0, w.pack, 3)
	var found := {}
	for r in range(100, 40000, 37):
		for a in 48:
			var q := Vector2.from_angle(TAU * a / 48.0 + r) * r
			var depth := Diving.water_depth(wg, q)
			if depth > 0 and wg.sample2(floori(q.x), floori(q.y)).y == WorldGen.W_SEA and not found.has(depth):
				var bed: Variant = Diving.seabed(wg, q, depth)
				if bed != null:
					found[depth] = [q, bed]
		if found.size() >= 2:
			break
	check(not found.is_empty(), "hay mar en v3 (capas %s)" % str(found.keys()))
	for depth in found:
		var bed: Vector2 = found[depth][1]
		check(wg.plane_of(bed.x, bed.y) == 4 + depth and wg.ground_h(bed.x, bed.y) < 3.0, "capa %d: se llega al fondo del plano %d, sin pared" % [depth, 4 + depth])
		var back: Array = wg.to_plane(bed.x, bed.y, 0)
		check(wg.plane_of(back[0], back[1]) == 0 and Vector2(back[0], back[1]).distance_to(found[depth][0]) <= 4.1, "y arriba es el mismo sitio")
	finish()
