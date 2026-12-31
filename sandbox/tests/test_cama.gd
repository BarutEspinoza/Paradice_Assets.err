# © 2026 Byleem Codex.
# Cama, sueño, muerte con saco, dificultad y una partida real de la versión 3.
#   godot --headless --path . -s tests/test_cama.gd
extends SceneTree

const PORT := 17798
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
	await wait_until(func(): return false, s)

## Casa de 3 × 3 con suelo, muros, puerta y techo alrededor de `o` (esquina).
func house(w: World, o: Vector2i) -> void:
	for x in 5:
		for z in 5:
			var t := o + Vector2i(x, z)
			w._bc_blk(Vector3i(t.x, -1, t.y), {"p": "suelo", "m": "madera", "r": 0})
			if x == 0 or z == 0 or x == 4 or z == 4:
				w._bc_blk(Vector3i(t.x, 0, t.y), {"p": "puerta" if (x == 2 and z == 4) else "muro", "m": "madera", "r": 0})
			w._bc_blk(Vector3i(t.x, 3, t.y), {"p": "tejado", "m": "madera", "r": 0})

func put_bed(w: World, t: Vector2i) -> void:
	var b := {"type": "cama", "level": 1, "owner": 1, "owner_name": "x", "stock": 0.0, "items": {}, "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])

func _initialize() -> void:
	World.new_gen = 2
	_run()

func old_save() -> void:
	var nm := "Vieja"
	DirAccess.make_dir_recursive_absolute(SaveStore.dir_of(nm))
	var file := SaveStore.dir_of(nm).path_join(SaveStore.FILE)
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/mundo_v3.dat"), ProjectSettings.globalize_path(file))
	var d := SaveStore.load_world(nm)
	check(not d.is_empty() and d["version"] == SaveStore.VERSION and d["season_days"] == 7, "una partida real de la versión 3 se abre en la versión actual")
	check(FileAccess.file_exists(SaveStore.dir_of(nm).path_join("mundo.v3.bak")), "queda una copia intacta antes de migrar")
	var inv: Dictionary = d["players"]["Ana"]["inv"]
	check(Inv.count(inv, "tronco") == 40 and Inv.count(inv, "piedra") == 12, "conserva el inventario (%d troncos, %d piedras)" % [Inv.count(inv, "tronco"), Inv.count(inv, "piedra")])
	var chests := 0
	for cc in d["diffs"]:
		for t in d["diffs"][cc]["bld"]:
			chests += 1 if d["diffs"][cc]["bld"][t]["type"] == "cofre" else 0
	check(chests == 1 and d["seed"] == 2024 and d["time"] >= 5000.0, "conserva el cofre, la semilla y el tiempo")
	check(d["difficulty"] == "normal" and d["beds"].is_empty() and d["sacks"].is_empty(), "recibe los campos nuevos")

func _run() -> void:
	SaveStore.root = "user://pruebas_cama_%d" % Time.get_ticks_usec()
	old_save()
	var srv := make_main("Srv")
	var cli := make_main("Cli")
	await process_frame
	srv.new_difficulty = "tranquila"       # sin ataques que estorben la prueba
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Camas")
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	var w: World = srv.world
	check(w.difficulty == "tranquila" and w.save_dict()["difficulty"] == "tranquila", "la dificultad elegida se guarda")
	var hp: Player = srv.local_player
	var cp: Player = cli.local_player
	var cid: int = cp.peer_id
	var o := Vector2i(floori(hp.px) + 4, floori(hp.pz) - 2)
	house(w, o)
	var bed_a := o + Vector2i(1, 1)
	var bed_b := o + Vector2i(3, 1)
	put_bed(w, bed_a)
	put_bed(w, bed_b)
	hp.teleport(o.x + 1.5, o.y + 2.5)
	cp.teleport(o.x + 3.5, o.y + 2.5)
	await wait_secs(0.6)

	# de día: fija reaparición pero no duerme
	w.rest.ask("srv_use_bed", [bed_a])
	cli.world.rest.ask("srv_use_bed", [bed_b])
	await wait_secs(0.4)
	check(w.rest.beds.get("Anfitrion") == bed_a and w.rest.beds.get("Cliente") == bed_b, "cada uno fija su cama")
	check(w.rest.sleepers.is_empty(), "de día no se duerme")
	check(cli.world.rest.my_bed == bed_b and cli.world.rest.bed_point() != null, "el cliente sabe cuál es su cama")

	# de noche: se salta solo cuando están todos
	w.game_time = w.clock.zero + 14.0 * 60.0       # 22:00
	w.clock.send(cid)
	cp.food = 80.0
	hp.food = 80.0
	w.rest.ask("srv_use_bed", [bed_a])
	await wait_secs(0.6)
	check(Clock.is_night(w.hora) and w.rest.sleepers.size() == 1, "con uno solo en cama sigue la noche")
	cli.world.rest.ask("srv_use_bed", [bed_b])
	check(await wait_until(func(): return not Clock.is_night(w.hora), 3.0), "con todos en cama amanece (%.2f)" % w.hora)
	check(w.hora >= 5.99 and w.hora < 6.2, "a las 06:00")
	await wait_secs(0.6)
	check(absf(cli.world.hora - w.hora) < 0.05, "el cliente ve la misma hora")
	check(hp.food < 66.0 and hp.food > 63.0 and cp.food < 66.0 and cp.food > 63.0, "dormir baja 15 de hambre (%.1f, %.1f)" % [hp.food, cp.food])

	# morir: el saco
	var inv := Inv.norm(w.inv.get_or_add(cid, {}))
	inv["s"].fill(null)
	inv["res"] = {}
	inv["s"][0] = {"id": "garrote", "n": 1, "d": 20}
	inv["s"][4] = {"id": "tronco", "n": 30}
	inv["s"][5] = {"id": "lanza_piedra", "n": 1, "d": 33}
	Slots.armor_of(inv)[1] = {"id": "peto_cuero", "n": 1}
	w.send_inv(cid)
	var spot := Vector2(o.x - 3.5, o.y + 2.5)
	cp.teleport(spot.x, spot.y)
	await wait_secs(0.8)
	cp.take_damage(500.0)
	check(await wait_until(func(): return not w.rest.sacks.is_empty(), 6.0), "al morir aparece el saco")
	check(await wait_until(func(): return cp.hp >= 100.0 and Vector2(cp.px, cp.pz).distance_to(Vector2(bed_b) + Vector2(0.5, 0.5)) < 2.5, 4.0), "reaparece junto a su cama (%.1f, %.1f)" % [cp.px, cp.pz])
	check(cp.food >= 50.0, "con al menos 50 de hambre")
	inv = w.inv[cid]
	check(inv["s"][0] != null and inv["s"][0]["id"] == "garrote" and Slots.armor_of(inv)[1] != null, "conserva la barra rápida y lo puesto")
	check(Inv.count(inv, "tronco") == 0 and Inv.count(inv, "lanza_piedra") == 0, "lo de la mochila se queda en el saco")
	check(await wait_until(func(): return cli.world.rest.sacks.size() == 1, 2.0), "el cliente ve el saco")
	var d := w.save_dict()
	check(d["sacks"].size() == 1 and d["beds"].size() == 2, "sacos y camas se guardan")
	hp.teleport(spot.x, spot.y)
	await wait_secs(1.0)
	check(w.rest.sacks.size() == 1 and Inv.count(w.inv[1], "tronco") == 0, "otro jugador no se lo lleva")
	hp.teleport(o.x + 1.5, o.y + 2.5)
	cp.teleport(spot.x, spot.y)
	check(await wait_until(func(): return w.rest.sacks.is_empty(), 4.0), "su dueño lo recupera al pasar")
	inv = w.inv[cid]
	var kept_dur := 0
	for sl in inv["s"]:
		if sl != null and sl["id"] == "lanza_piedra":
			kept_dur = int(sl["d"])
	check(Inv.count(inv, "tronco") == 30 and kept_dur == 33, "todo vuelve, con su desgaste")

	print("fallos: ", fails)
	cli._stop_net()
	srv._stop_net()
	quit(1 if fails > 0 else 0)
