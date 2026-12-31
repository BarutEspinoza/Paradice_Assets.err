# © 2026 Byleem Codex.
# Rayos, fuego, pararrayos y temperatura sentida, con anfitrión y cliente.
#   godot --headless --path . -s tests/test_clima.gd
extends SceneTree

const PORT := 17801
var fails := 0
var w: World
var bolts: Array = []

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

func blk(t: Vector2i, piece: String, mat: String, h: int = 0) -> void:
	w._bc_blk(Vector3i(t.x, h, t.y), {"p": piece, "m": mat, "r": 0})

func put_bld(t: Vector2i, type: String, owner_name: String = "Anfitrion") -> void:
	var b := {"type": type, "level": 1, "owner": 1, "owner_name": owner_name, "stock": 0.0, "items": {}, "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])

func house(o: Vector2i, mat: String = "madera") -> void:
	for x in 5:
		for z in 5:
			var t := o + Vector2i(x, z)
			blk(t, "suelo", mat, -1)
			if x == 0 or z == 0 or x == 4 or z == 4:
				blk(t, "puerta" if (x == 2 and z == 4) else "muro", mat)
			blk(t, "tejado", mat, 3)

## Quita todo lo construido y apaga.
func wipe() -> void:
	w.fire.clear()
	for cc in w.diffs.keys():
		for k in w.diffs[cc].get("blk", {}).keys():
			w._bc_blk(k, {})
		for t in w.diffs[cc]["bld"].keys():
			w.diffs[cc]["bld"].erase(t)
			w._bc("cl_bld", [t.x, t.y, {}])

func wood_field(o: Vector2i, n: int, mat: String = "madera") -> void:
	for x in n:
		for z in n:
			blk(o + Vector2i(x, z), "muro", mat)

func run_fire(secs: int) -> int:
	var seen := {}
	for i in secs:
		for t in w.fire.fires:
			seen[t] = true
		w.fire.tick(1.0)
	return seen.size()

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	SaveStore.root = "user://pruebas_clima_%d" % Time.get_ticks_usec()
	var srv := make_main("Srv")
	var cli := make_main("Cli")
	await process_frame
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Clima")
	w = srv.world
	w.sky.forced_state = "despejado"
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	var cw: World = cli.world
	cw.sky.forced_state = "despejado"
	var hp: Player = srv.local_player
	var cp: Player = cli.local_player
	var cid: int = cp.peer_id
	w.set_process(false)          # el fuego y los rayos se avanzan a mano
	w.enemies.set_process(false)
	w.fire.rng.seed = 7
	w.fire.lightning.connect(func(p: Vector2): bolts.append(p))
	var cbolts: Array = []
	cw.fire.lightning.connect(func(p: Vector2): cbolts.append(p))
	var home := Vector2(hp.px, hp.pz)
	var o := Vector2i(floori(home.x) + 30, floori(home.y) + 30)

	_recipes()
	await _fire(o, cw)
	await _rods(o)
	await _storm(o, hp, cp, cbolts)
	await _temperature(o + Vector2i(60, 0), srv, cli)

	print("fallos: ", fails)
	cli._stop_net()
	srv._stop_net()
	quit(1 if fails > 0 else 0)

func _recipes() -> void:
	check(Economy.recipes.has("ropa_fibra") and Economy.recipes.has("pararrayos"), "recetas de abrigo y pararrayos")
	check(Economy.name_of("ropa_fibra") == "Ropa de abrigo de fibra" and World.BUILD.has("pararrayos"), "con nombre y colocables")

func _fire(o: Vector2i, cw: World) -> void:
	# tope de 30
	w.fire.data["propaga_p"] = 1.0
	wood_field(o, 10)
	check(w.fire.ignite(o + Vector2i(5, 5)), "la madera prende")
	check(await wait_until(func(): return cw.fire.burning(o + Vector2i(5, 5)), 3.0), "el cliente ve el fuego")
	var total := run_fire(200)
	check(total == 30, "un incendio se detiene en 30 casillas (%d)" % total)
	check(w.fire.fires.is_empty() and w.building.block_count() == 70, "lo quemado se quita del mundo (quedan %d de 100)" % w.building.block_count())
	check(await wait_until(func(): return cw.building.block_count() == 70 and cw.fire.fires.is_empty(), 3.0), "y en el cliente también")
	var burnt := 0
	for cc in w.save_dict()["diffs"]:
		burnt += w.save_dict()["diffs"][cc].get("blk", {}).size()
	check(burnt == 70, "y así se guarda")
	w.fire.data["propaga_p"] = 0.3
	for s in 40:
		wipe()
		w.fire.rng.seed = s
		wood_field(o, 8)
		w.fire.ignite(o + Vector2i(4, 4))
		total = maxi(run_fire(150), total)
	check(total <= 30, "con la probabilidad del plan nunca supera 30 (máximo %d)" % total)
	# piedra y ladrillo no arden
	wipe()
	for m in [["piedra", 0], ["ladrillo", 1], ["adobe", 2]]:
		blk(o + Vector2i(m[1] * 2, 0), "muro", m[0])
		check(not w.fire.ignite(o + Vector2i(m[1] * 2, 0)), "%s no arde" % m[0])
	blk(o + Vector2i(0, 3), "tejado", "adobe", 3)
	check(w.fire.ignite(o + Vector2i(0, 3)), "el tejado de paja sí")
	wipe()
	w.fire.data["propaga_p"] = 1.0
	blk(o, "muro", "madera")
	blk(o + Vector2i(1, 0), "muro", "piedra")
	blk(o, "muro", "piedra", 1)
	w.fire.ignite(o)
	run_fire(40)
	check(w.building.get_block(Vector3i(o.x, 0, o.y)).is_empty() and not w.building.get_block(Vector3i(o.x, 1, o.y)).is_empty()
		and not w.building.get_block(Vector3i(o.x + 1, 0, o.y)).is_empty(), "al quemarse la madera la piedra queda")
	w.fire.data["propaga_p"] = 0.3
	# árbol
	wipe()
	var tree := Vector2i(9999, 0)
	for r in range(3, 60):
		for x in range(-r, r + 1):
			if tree.x == 9999 and w.prop_present(o + Vector2i(x, r)).get("kind", "") == "tree":
				tree = o + Vector2i(x, r)
	w.fire.data["propaga_p"] = 0.0
	check(w.fire.ignite(tree), "un árbol arde")
	run_fire(20)
	check(w.is_removed(tree) and w.prop_present(tree).is_empty(), "y desaparece")
	# lluvia: menos propagación y apaga
	var res := {}
	for state in ["despejado", "lluvia"]:
		w.sky.forced_state = state
		w.fire.data["propaga_p"] = 0.3
		var sum := 0
		for s in 40:
			wipe()
			w.fire.rng.seed = 100 + s
			wood_field(o, 8)
			w.fire.ignite(o + Vector2i(4, 4))
			sum += run_fire(120)
		res[state] = sum
	check(res["lluvia"] * 3 < res["despejado"], "la lluvia frena el fuego (%d frente a %d casillas)" % [res["lluvia"], res["despejado"]])
	wipe()
	w.fire.data["propaga_p"] = 0.0
	w.fire.data["arde_s"] = 100000.0
	blk(o, "muro", "madera")
	w.fire.ignite(o)
	run_fire(300)
	check(not w.fire.burning(o) and not w.building.get_block(Vector3i(o.x, 0, o.y)).is_empty(), "la lluvia lo apaga sin quemar la pieza")
	w.sky.forced_state = "despejado"
	# agua y pala
	var p: Player = w.players_root.get_node("1")
	p.teleport(o.x + 0.5, o.y - 1.0)
	w.fire.ignite(o)
	w.inv[1] = {}
	Inv.norm(w.inv[1])
	w.eco.ask("srv_douse", [o.x, o.y])
	check(w.fire.burning(o), "con las manos no se apaga")
	w.give(1, "cubo", 1, true)
	w.give(1, "cubo_agua", 1, true)
	w.eco.ask("srv_douse", [o.x, o.y])
	check(not w.fire.burning(o) and Inv.count(w.inv[1], "cubo_agua") == 0 and Inv.count(w.inv[1], "cubo") == 1, "un cubo de agua lo apaga")
	w.inv[1] = {}
	w.give(1, "pala_piedra", 1, true)
	w.fire.ignite(o)
	check(w.eco.can_dig(o) == "", "se puede echar tierra sobre el fuego")
	w.eco.ask("srv_dig", [o.x, o.y])
	check(not w.fire.burning(o), "la pala lo apaga")
	w.fire.ignite(o)
	w.eco.ask("srv_douse", [o.x, o.y])
	check(not w.fire.burning(o), "también desde la mano")
	# el cliente apaga
	var c: Player = w.players_root.get_node(str(cw.multiplayer.get_unique_id()))
	w.give(c.peer_id, "cubo_agua", 1, true)
	for i in w.inv[c.peer_id]["s"].size():
		var sl: Variant = w.inv[c.peer_id]["s"][i]
		if sl != null and sl["id"] == "cubo_agua":
			w.inv[c.peer_id]["s"][0] = sl
			if i != 0:
				w.inv[c.peer_id]["s"][i] = null
	cw.players_root.get_node(str(c.peer_id)).teleport(o.x + 0.5, o.y + 1.8)
	await wait_secs(0.5)
	w.fire.ignite(o)
	cw.eco.ask("srv_douse", [o.x, o.y])
	check(await wait_until(func(): return not w.fire.burning(o) and not cw.fire.burning(o), 3.0), "el cliente también lo apaga")
	# tranquila y casas de desconectados
	wipe()
	blk(o, "muro", "madera")
	w.difficulty = "tranquila"
	check(not w.fire.ignite(o), "en Tranquila no hay incendios")
	w.difficulty = "normal"
	wipe()
	house(o)
	w.building.homes["Ausente"] = Vector3i(o.x + 2, 0, o.y + 2)
	check(not w.fire.ignite(o) and not w.fire.ignite(o + Vector2i(2, 2)), "la casa de un desconectado no arde")
	w.building.homes.erase("Ausente")
	w.building.homes["Cliente"] = Vector3i(o.x + 2, 0, o.y + 2)
	check(w.fire.ignite(o), "la de un conectado sí")
	w.building.homes.erase("Cliente")
	wipe()
	put_bld(o, "cama", "Ausente")
	check(not w.fire.ignite(o), "ni su cama")
	wipe()
	w.fire.data["propaga_p"] = 0.3
	w.fire.data["arde_s"] = 18.0

func _rods(o: Vector2i) -> void:
	w.fire.data["incendio_p"] = 1.0
	wipe()
	var wall := o + Vector2i(6, 0)
	var far := o + Vector2i(12, 0)
	blk(wall, "muro", "madera")
	blk(far, "muro", "madera")
	put_bld(o, "pararrayos")
	bolts.clear()
	w.fire.strike(Vector2(wall) + Vector2(0.5, 0.5))
	check(bolts[-1] == Vector2(o) + Vector2(0.5, 0.5) and not w.fire.burning(wall), "el pararrayos atrae el rayo a 6 m")
	w.fire.strike(Vector2(far) + Vector2(0.5, 0.5))
	check(w.fire.burning(far), "a 12 m ya no protege")
	wipe()
	blk(wall, "muro", "madera")
	w.fire.strike(Vector2(wall) + Vector2(0.5, 0.5))
	check(w.fire.burning(wall), "sin pararrayos prende")
	w.fire.data["incendio_p"] = 0.25
	var n := 0
	for i in 400:
		w.fire.clear()
		w.fire.strike(Vector2(wall) + Vector2(0.5, 0.5))
		n += int(w.fire.burning(wall))
	check(n > 70 and n < 130, "prende 1 de cada 4 veces (%d de 400)" % n)
	wipe()

func _storm(o: Vector2i, hp: Player, cp: Player, cbolts: Array) -> void:
	var at := o + Vector2i(0, 40)
	hp.teleport(at.x + 0.5, at.y + 0.5)
	cp.teleport(at.x + 0.5, at.y + 0.5)
	await wait_secs(0.6)
	for k in 6:
		blk(at + Vector2i(8, 0), "poste", "piedra", k)
	check(w.fire.highest_near(Vector2(at)).distance_to(Vector2(at + Vector2i(8, 0)) + Vector2(0.5, 0.5)) < 25.0, "elige algo alto")
	w.sky.forced_state = "tormenta"
	w.inv[1] = {}
	Inv.norm(w.inv[1])
	bolts.clear()
	var times: Array = []
	for s in 200:
		var n := bolts.size()
		w.fire.tick(1.0)
		if bolts.size() > n:
			times.append(s)
	var ok := times.size() >= 4
	for i in range(1, times.size()):
		ok = ok and times[i] - times[i - 1] >= 20 and times[i] - times[i - 1] <= 41
	check(ok, "en tormenta cae un rayo cada 20-40 s (%s)" % str(times))
	# las pruebas de fuego dejan miles de mensajes en cola: se le da tiempo al cliente a ponerse al día
	check(await wait_until(func(): return cbolts.size() > 0, 30.0), "el cliente ve los rayos")
	# metal en campo abierto: aviso de 1 s
	wipe()
	var field := Vector2(9999, 0)
	Inv.add(w.inv[1], "espada_hierro", 1)
	w.inv[1]["sel"] = 0
	for x in range(0, 80, 4):
		for z in range(0, 80, 4):
			if field.x == 9999:
				hp.teleport(at.x + x + 0.5, at.y + z + 0.5)
				if w.fire.exposed(hp):
					field = Vector2(hp.px, hp.pz)
	check(field.x != 9999, "persona con metal en campo abierto")
	await wait_secs(0.3)
	w.fire.data["metal_p"] = 1.0
	w.fire.data["incendio_p"] = 0.0
	bolts.clear()
	hp.hp = 100.0
	hp.st.hp = 100.0
	w.fire.strike_in = -1.0
	w.fire.storm_strike(hp)
	w.fire.tick(0.9)
	check(bolts.is_empty() and hp.hp == 100.0, "avisa antes")
	w.fire.tick(0.2)
	check(bolts.size() == 1 and bolts[0] == field and hp.hp < 100.0, "y cae al segundo (vida %d)" % int(hp.hp))
	w.difficulty = "tranquila"
	hp.hp = 100.0
	hp.st.hp = 100.0
	w.fire.strike(field)
	check(hp.hp == 100.0, "en Tranquila el rayo no hiere")
	w.difficulty = "normal"
	cp.teleport(field.x, field.y)
	await wait_secs(0.6)
	cp.hp = 100.0
	cp.st.hp = 100.0
	w.fire.strike(field)
	check(await wait_until(func(): return cp.hp < 100.0, 3.0), "el daño llega al cliente")
	w.sky.forced_state = "despejado"
	w.fire.data["incendio_p"] = 0.25
	w.fire.data["metal_p"] = 0.5

func _temperature(o: Vector2i, srv: Node, cli: Node) -> void:
	wipe()
	for m in [srv, cli]:
		var w2: World = m.world
		var t: Temperatura = w2.temp
		t.set_process(false)
		var p: Player = m.local_player
		var who := "anfitrión" if m == srv else "cliente"
		var id: int = p.peer_id
		w.inv[id] = {}
		Inv.norm(w.inv[id])
		w.send_inv(id)
		p.teleport(o.x + 2.5, o.y + 2.5)
		p.hp = 100.0
		p.st.hp = 100.0
		await wait_secs(0.6)
		for c in [[15.0, "normal", 1.0], [5.0, "frio", 0.75], [-5.0, "helado", 0.5], [33.0, "calor", 0.7]]:
			t.air_override = c[0]
			t.tick(0.1)
			check(t.band == c[1] and is_equal_approx(p.weather_regen_mult, c[2]), "%s: %d° -> %s, aguante x%.2f" % [who, int(c[0]), c[1], c[2]])
		t.drank()
		t.tick(0.1)
		check(p.weather_regen_mult == 1.0, "%s: beber quita el calor" % who)
		t.tick(181.0)
		check(is_equal_approx(p.weather_regen_mult, 0.7), "%s: 3 minutos después vuelve" % who)
		t.air_override = -5.0
		t.tick(0.1)
		t.tick(59.0)
		check(p.hp == 100.0, "%s: el frío no quita vida antes de 60 s" % who)
		t.tick(11.0)
		check(p.hp == 98.0, "%s: luego 1 de vida cada 5 s (%d)" % [who, int(p.hp)])
		t.cold_t = 0.0
		w2.difficulty = "tranquila"
		p.hp = 100.0
		p.st.hp = 100.0
		t.tick(300.0)
		check(p.hp == 100.0 and p.weather_regen_mult == 0.5, "%s: en Tranquila no quita vida" % who)
		w2.difficulty = "normal"
		# abrigos
		t.air_override = -20.0
		var base := t.felt_at(p)
		w.give(id, "ropa_fibra", 1, true)
		w.give(id, "antorcha", 1, true)
		await wait_secs(0.3)
		var slot := -1
		for i in w.inv[id]["s"].size():
			if w.inv[id]["s"][i] != null and w.inv[id]["s"][i]["id"] == "ropa_fibra":
				slot = i
		w2.eco.ask("srv_wear", [slot])
		check(await wait_until(func(): return t.coat() == "ropa_fibra", 3.0), "%s: se pone la ropa" % who)
		check(is_equal_approx(t.felt_at(p), base + 8.0), "%s: abrigo +8" % who)
		Slots.armor_of(w.inv[id])[1] = {"id": "peto_cuero", "n": 1}
		for i in w.inv[id]["s"].size():
			if w.inv[id]["s"][i] != null and w.inv[id]["s"][i]["id"] == "antorcha":
				w.inv[id]["s"][0] = w.inv[id]["s"][i]
				if i != 0:
					w.inv[id]["s"][i] = null
		w.inv[id]["sel"] = 0
		w.send_inv(id)
		await wait_secs(0.3)
		check(is_equal_approx(t.felt_at(p), base + 13.0), "%s: armadura +2 y antorcha +3" % who)
		w2.eco.ask("srv_wear", [-1])
		check(await wait_until(func(): return t.coat() == "" and Inv.count(w2.my_inv, "ropa_fibra") == 1, 3.0), "%s: se la quita" % who)
	# fogata y casa
	var t2: Temperatura = w.temp
	var p2: Player = srv.local_player
	w.inv[1] = {}
	w.send_inv(1)
	p2.teleport(o.x + 2.5, o.y + 2.5)
	t2.air_override = -10.0
	check(is_equal_approx(t2.felt_at(p2), -10.0), "a la intemperie, el aire")
	put_bld(o + Vector2i(5, 2), "fogata")
	check(is_equal_approx(t2.felt_at(p2), 5.0), "fogata a menos de 5 m +15")
	wipe()
	put_bld(o + Vector2i(9, 2), "fogata")
	check(is_equal_approx(t2.felt_at(p2), -10.0), "a 7 m no")
	wipe()
	house(o, "piedra")
	check(is_equal_approx(t2.felt_at(p2), 0.0), "bajo techo en casa +10")
	wipe()
	# craftear la ropa la pone sola
	w.set_process(true)
	put_bld(Vector2i(floori(p2.px) + 1, floori(p2.pz)), "mesa_trabajo")
	w.inv[1] = {}
	Inv.norm(w.inv[1])["known"]["mesa_trabajo"] = true
	w.give(1, "fibra", 20, true)
	w.give(1, "cuerda", 2, true)
	w.eco.ask("srv_craft", ["ropa_fibra", 1])
	w.eco.tick(13.0)
	check(String(w.inv[1].get("abrigo", "")) == "ropa_fibra", "al fabricarla se pone sola")
	await wait_secs(0.2)
