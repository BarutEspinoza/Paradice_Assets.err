# © 2026 Byleem Codex.
# Montura: silla, alforjas sin duplicados con dos jugadores, galope, agua, huida, silbido y guardado.
#   godot --headless --path . -s tests/test_montura.gd
extends SceneTree

const PORT := 17812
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

func _run() -> void:
	await setup_game("Montura")
	var d := w.animals
	var home := Vector2(0.5, 8.5)
	sp.teleport(home.x - 1.0, home.y)
	cp.teleport(home.x + 1.0, home.y)
	var h := d.spawn("caballo", home, false, false)
	d.frozen = true
	d.dirty = true
	await wait_secs(0.8)
	hold(cid, "silla_montar")
	await wait_secs(0.2)
	cw.mounts.ask("srv_saddle", [h.id])
	await wait_secs(0.3)
	check(not w.mounts.tacks.has(h.id) and count(cid, "silla_montar") == 1, "sin domar no se ensilla")
	h.tamed = true
	h.reserve = 3.0
	h.water = 1.0
	cw.mounts.ask("srv_mount", [h.id])
	await wait_secs(0.3)
	check(w.mounts.horse_of(cid) == 0, "sin silla no se monta")
	cw.mounts.ask("srv_saddle", [h.id])
	check(await wait_until(func(): return w.mounts.tacks.has(h.id) and cw.mounts.tacks.has(h.id), 3.0) and count(cid, "silla_montar") == 0, "el cliente lo ensilla")
	hold(cid, "alforjas")
	await wait_secs(0.2)
	cw.mounts.ask("srv_saddle", [h.id])
	check(await wait_until(func(): return w.mounts.tacks[h.id]["bags"] != null, 3.0) and w.mounts.tacks[h.id]["bags"].size() == 8, "alforjas de 8 huecos")

	print("-- carga con dos jugadores")
	hold(cid, "")
	hold(sid, "")
	w.give(cid, "piedra", 30, true)
	await wait_secs(0.2)
	var slot := -1
	for i in w.inv[cid]["s"].size():
		if w.inv[cid]["s"][i] != null:
			slot = i
	cw.mounts.ask("srv_bags", [h.id, true, slot])
	check(await wait_until(func(): return count(cid, "piedra") == 0, 3.0) and total("piedra") == 30, "guardar: se mueven las 30")
	cw.mounts.ask("srv_bags", [h.id, false, 0])
	w.mounts.ask("srv_bags", [h.id, false, 0])
	await wait_secs(0.5)
	check(total("piedra") == 30 and count(cid, "piedra") + count(sid, "piedra") == 30, "los dos sacan a la vez: sin duplicados (%d)" % total("piedra"))
	w.mounts.ask("srv_bags", [h.id, true, 3])
	await wait_secs(0.2)
	for id in [sid, cid]:
		for i in w.inv[id]["s"].size():
			if w.inv[id]["s"][i] != null:
				if id == sid:
					w.mounts.ask("srv_bags", [h.id, true, i])
				else:
					cw.mounts.ask("srv_bags", [h.id, true, i])
	await wait_secs(0.5)
	check(total("piedra") == 30 and count(cid, "piedra") + count(sid, "piedra") == 0, "y vuelven a las alforjas")

	print("-- montar")
	hold(cid, "")
	await wait_secs(0.2)
	check(cw.explore_use(cp, ""), "F junto al caballo ensillado")
	check(await wait_until(func(): return w.mounts.horse_of(cid) == h.id and cp.ride.get("type", "") == "horse", 3.0), "el cliente monta")
	w.mounts.ask("srv_mount", [h.id])
	await wait_secs(0.3)
	check(w.mounts.horse_of(sid) == 0, "el anfitrión no puede montar el mismo caballo")
	w.mounts.ask("srv_unsaddle", [h.id])
	await wait_secs(0.2)
	check(w.mounts.tacks.has(h.id), "ni quitarle la silla con jinete")
	await wait_secs(0.5)
	var p0 := Vector2(cp.px, cp.pz)
	cp.injected_dir = Vector2(1, 0)
	await wait_secs(1.0)
	var walk := Vector2(cp.px, cp.pz).distance_to(p0)
	cp.injected["correr"] = true
	p0 = Vector2(cp.px, cp.pz)
	await wait_secs(1.0)
	var gallop := Vector2(cp.px, cp.pz).distance_to(p0)
	cp.injected_dir = Vector2.ZERO
	cp.injected.erase("correr")
	check(walk > 3.0 and walk < 5.0, "al paso anda a 4 m/s (%.1f)" % walk)
	check(gallop > 7.0, "galopa (%.1f m/s)" % gallop)
	check(float(cp.ride.get("stamina", 100.0)) < 95.0, "gasta aguante propio")
	await wait_secs(0.5)
	check(h.combat_pos().distance_to(Vector2(cp.px, cp.pz)) < 0.5, "el caballo va debajo en el anfitrión")
	check(cw.animals.list[h.id].combat_pos().distance_to(Vector2(cp.px, cp.pz)) < 1.0, "y en el cliente")

	var shore := find_shore()
	w.mounts.leave(cid)
	h.move_to(shore[0].x, shore[0].y)
	cp.teleport(shore[0].x, shore[0].y)
	d.dirty = true
	await wait_secs(0.8)
	cw.mounts.ask("srv_mount", [h.id])
	await wait_until(func(): return cp.ride.get("type", "") == "horse", 3.0)
	await wait_secs(0.5)
	var seaward: Vector2 = shore[2]
	cp.injected_dir = Vector2(seaward.x, seaward.y)
	await wait_secs(2.0)
	cp.injected_dir = Vector2.ZERO
	check(not w.wg.liquid(cp.px, cp.pz) and w.mounts.horse_of(cid) == h.id, "a caballo no se mete en el agua")

	print("-- huida, silbido y bajar")
	await wait_secs(0.3)
	cp.take_damage(12.0)
	check(await wait_until(func(): return w.mounts.horse_of(cid) == 0 and cp.ride.is_empty(), 3.0), "si le pegan, tira al jinete y huye")
	d.frozen = false
	var at := Vector2(cp.px, cp.pz)
	h.move_to(at.x - seaward.x * 12.0, at.y - seaward.y * 12.0)
	await wait_secs(0.2)
	var d0 := h.combat_pos().distance_to(at)
	cw.mounts.ask("srv_whistle")
	check(await wait_until(func(): return h.combat_pos().distance_to(at) < minf(4.0, d0 - 4.0), 10.0), "al silbar acude (%.1f -> %.1f m)" % [d0, h.combat_pos().distance_to(at)])
	d.frozen = true
	h.move_to(at.x, at.y)
	d.dirty = true
	await wait_secs(0.5)
	cw.mounts.ask("srv_mount", [h.id])
	await wait_until(func(): return cp.ride.get("type", "") == "horse", 3.0)
	await wait_secs(0.4)
	cw.explore_use(cp, "")
	check(await wait_until(func(): return w.mounts.horse_of(cid) == 0, 3.0), "F para bajar")
	await wait_secs(0.4)
	check(not w.wg.liquid(cp.px, cp.pz), "baja en tierra")
	cw.mounts.ask("srv_unsaddle", [h.id])
	await wait_secs(0.3)
	check(w.mounts.tacks.has(h.id), "con carga no se quita la silla")

	print("-- guardado")
	var hid := h.id
	check(SaveStore.save("MonturaCopia", w.save_dict()), "se guarda")
	cli._stop_net()
	srv._stop_net()
	srv._clear_players()
	await wait_secs(0.3)
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "MonturaCopia")
	w = srv.world
	w.animals.auto_spawn = false
	check(await wait_until(func(): return w.animals.list.has(hid), 5.0), "el caballo sigue")
	await wait_secs(0.3)
	var horses := w.animals.list.values().filter(func(a): return a.kind == "caballo").size()
	var cargo := 0
	for sl in w.mounts.tacks.get(hid, {}).get("bags", []):
		if sl != null:
			cargo += int(sl["n"])
	check(horses == 1 and cargo == 30, "uno solo, con silla y su carga (%d, %d)" % [horses, cargo])
	w.animals.remove(hid)
	check(await wait_until(func(): return not w.mounts.tacks.has(hid), 3.0), "si el caballo muere, los arreos se sueltan")
	var dropped := 0
	for dr in w.drops.values():
		if dr["item"] == "piedra":
			dropped += int(dr["n"])
	check(dropped + count(1, "piedra") == 30, "y la carga queda en el suelo (%d)" % dropped)
	finish()
