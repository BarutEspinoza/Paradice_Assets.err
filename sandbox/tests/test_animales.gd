# © 2026 Byleem Codex.
# Vida animal: lazo, cercado y cancela, hambre y enfermedad, pasto, cría, productos, abejas, zorro, edificios,
# guardado y réplica anfitrión + cliente.
#   godot --headless --path . -s tests/test_animales.gd
extends SceneTree

const PORT := 17805
var fails := 0
var srv: Node
var cli: Node
var w: World
var d: AnimalDirector
var o := Vector2i.ZERO        # esquina del corral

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

func _initialize() -> void:
	World.new_gen = 2
	_run()

func flat(t: Vector2i, n: int) -> bool:
	var lv := w.wg.level(t.x, t.y)
	for x in n:
		for z in n:
			var q := t + Vector2i(x, z)
			if w.wg.level(q.x, q.y) != lv or w.wg.is_water_tile(q.x, q.y, lv) or w.wg.ramp_at(q.x, q.y, lv) != WorldGen.NONE_RAMP:
				return false
	return lv < 1000

func find_flat(n: int) -> Vector2i:
	for r in range(8, 400, 3):
		for a in 24:
			var p := Vector2.from_angle(TAU * a / 24.0) * r
			var t := Vector2i(floori(p.x), floori(p.y))
			if flat(t, n) and d.pens.region(t) in Cercado.GRASS:
				return t
	return Vector2i(8, 8)

func clear_zone(n: int) -> void:
	for x in range(-3, n + 3):
		for z in range(-3, n + 3):
			var t := o + Vector2i(x, z)
			w._d(w.chunk_of(t), true)["rm"][t] = w.game_time + 1.0e9

func fence(t: Vector2i) -> void:
	w._bc_blk(Vector3i(t.x, 0, t.y), {"p": "cerca", "m": "madera", "r": 0})

func put(type: String, t: Vector2i) -> Dictionary:
	var b := {"type": type, "level": 1, "owner": 1, "owner_name": "x", "stock": 0.0, "items": {}, "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])
	return b

## Cercado de 9 × 9 por fuera (7 × 7 = 49 casillas dentro) con la cancela al sur.
var gate := Vector2i.ZERO
func corral() -> void:
	for i in 9:
		for t in [o + Vector2i(i, 0), o + Vector2i(i, 8), o + Vector2i(0, i), o + Vector2i(8, i)]:
			if t != gate and w.building.get_block(Vector3i(t.x, 0, t.y)).is_empty():
				fence(t)
	put("cancela", gate)
	d.pens.invalidate()

func at(x: float, z: float) -> Vector2:
	return Vector2(o.x + x, o.y + z)

func wipe() -> void:
	for id in d.list.keys():
		d.remove(id)

func pet(kind: String, x: float, z: float, young: bool = false) -> Animal:
	return d.spawn(kind, at(x, z), young, true)

func give(id: int, item: String, n: int = 1) -> void:
	w.give(id, item, n, true)

func hold(id: int, item: String) -> void:
	var inv := Inv.norm(w.inv[id])
	inv["s"].fill(null)
	inv["res"] = {}
	inv["sel"] = 0
	if item != "":
		inv["s"][0] = {"id": item, "n": 1 if Economy.stack_of(item) == 1 else 10}
	w.send_inv(id)

func _run() -> void:
	SaveStore.root = "user://pruebas_animales_%d" % Time.get_ticks_usec()
	seed(11)
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	srv.new_difficulty = "tranquila"
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Granja")
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	d = w.animals
	d.auto_spawn = false
	w.enemies.auto_spawn = false
	w.sky.forced_season = 0
	w.sky.forced_state = "despejado"
	o = find_flat(11)
	gate = o + Vector2i(4, 8)
	clear_zone(11)
	var hp: Player = srv.local_player
	var cp: Player = cli.local_player
	var cid: int = cp.peer_id

	data_tests()
	await spawn_tests(hp)
	corral()
	hp.teleport(o.x + 4.5, o.y + 10.5)
	cp.teleport(o.x + 6.5, o.y + 10.5)
	await wait_secs(0.6)
	await fence_tests()
	await lasso_tests(cp, cid)
	hunger_tests()
	graze_tests()
	breed_tests()
	await product_tests(cid)
	await bee_tests(cp, cid)
	await fox_tests(hp, cp)
	worker_tests()
	year_test()
	await net_and_save_tests()

	print("fallos: ", fails)
	srv._stop_net()
	quit(1 if fails > 0 else 0)

func cp_of() -> Player:
	return cli.local_player

func data_tests() -> void:
	print("-- datos")
	for r in ["lazo", "tijeras", "comedero", "bebedero", "gallinero", "colmenar", "cancela", "pienso_gallinas", "forraje_rico"]:
		check(Economy.visible_recipe(r), "receta activa: %s" % r)
	var bad: Array = []
	for k in AnimalDirector.data["especies"]:
		var info := AnimalArt.info(k, false)
		for a in AnimalArt.ANIMS:
			if not info["anims"].has(a):
				bad.append(k + "/" + a)
		for item in AnimalDirector.species(k)["productos"]:
			if not Economy.exists(item):
				bad.append(item)
	art_test()
	check(bad.is_empty(), "las %d especies tienen dibujo y productos que existen %s" % [AnimalDirector.data["especies"].size(), str(bad)])

## Con arte en pack/animals/<kind>/ se usa (mismo formato que pack/enemies).
func art_test() -> void:
	var dir := "user://arte_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir + "vaca")
	var img := Image.create_empty(16, 8 * 12, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.save_png(dir + "vaca/reposo.png")
	var f := FileAccess.open(dir + "vaca/anim.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"px_por_m": 24, "cuadro": [16, 12], "ancla": [8, 10], "animaciones": {"reposo": {"fotogramas": 1, "fps": 4}}}))
	f.close()
	var info := AnimalArt.from_pack("vaca", dir)
	check(not info.is_empty() and info["frame_w"] == 16 and info["frame_h"] == 12 and info["anims"].has("enfermo") and AnimalArt.from_pack("oveja", dir).is_empty(), "lee el arte del pack si existe")

func spawn_tests(hp: Player) -> void:
	print("-- salvajes")
	check("vaca" in d.kinds_for("pradera") and not "vaca" in d.kinds_for("nieve") and "cabra" in d.kinds_for("montaña"), "cada bioma tiene sus especies")
	for i in 40:
		d.try_spawn()
	var n := d.list.size()
	var right := true
	for id in d.list:
		var a: Animal = d.list[id]
		right = right and not a.tamed and a.kind != "zorro" and a.combat_pos().distance_to(Vector2(hp.px, hp.pz)) > 8.0
	check(n > 0 and n <= int(AnimalDirector.cfg("cupo_salvajes")) and right, "aparecen salvajes lejos de la gente y con cupo (%d)" % n)
	check(await wait_until(func(): return cli.world.animals.list.size() == d.list.size(), 3.0), "el cliente ve los mismos (%d)" % cli.world.animals.list.size())
	d.live(3.0)
	check(d.list.size() == n, "los salvajes no pasan hambre")
	wipe()

func fence_tests() -> void:
	print("-- cercado y cancela")
	var pen := d.pens.at(o + Vector2i(4, 4))
	check(pen["closed"] and pen["tiles"].size() == 49, "corral cerrado de 49 casillas (%d)" % pen["tiles"].size())
	var a := pet("vaca", 4.5, 4.5)
	var out := d.spawn("caballo", at(4.5, -2.0))
	d.frozen = true
	for dir in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		for i in 80:
			d.move(a, dir.normalized(), 4.0, 0.05)
		if not pen["tiles"].has(a.tile()):
			break
	check(pen["tiles"].has(a.tile()), "la vaca no atraviesa las cercas en ninguna dirección")
	for i in 120:
		d.move(out, Vector2.DOWN, 4.0, 0.05)
	check(not pen["tiles"].has(out.tile()) and out.st.z < o.y, "ni se entra desde fuera (%.1f)" % (out.st.z - o.y))
	srv.local_player.teleport(gate.x + 0.5, gate.y + 8.0)
	w.ask("srv_interact", [gate.x, gate.y])
	check(not w.get_bld(gate).get("o", false), "desde lejos no se abre la cancela")
	srv.local_player.teleport(gate.x + 0.5, gate.y + 1.6)
	w.ask("srv_interact", [gate.x, gate.y])
	check(w.get_bld(gate).get("o", false) and not d.pens.at(o + Vector2i(4, 4))["closed"], "al abrir la cancela el corral deja de estar cerrado")
	check(await wait_until(func(): return cli.world.get_bld(gate).get("o", false), 2.0), "el cliente ve la cancela abierta")
	w.ask("srv_interact", [gate.x, gate.y])
	check(d.pens.at(o + Vector2i(4, 4))["closed"], "y al cerrarla vuelve a estarlo")
	d.frozen = false
	wipe()

func lasso_tests(cp: Player, cid: int) -> void:
	print("-- lazo")
	w.ask("srv_interact", [gate.x, gate.y])      # abierta
	var a := d.spawn("vaca", at(4.5, 11.5))
	a.home = a.combat_pos()
	cp.teleport(o.x + 4.5, o.y + 10.0)
	hold(cid, "")
	await wait_secs(0.6)
	cli.world.eco.ask("srv_animal", [a.id])
	await wait_secs(0.3)
	check(a.leader == 0 and not a.tamed, "sin lazo en la mano no se ata")
	hold(cid, "lazo")
	cli.world.eco.ask("srv_animal", [a.id])
	check(await wait_until(func(): return a.leader == cid and a.tamed, 2.0), "el cliente la ata con el lazo")
	for z in [7.0, 5.5, 4.0, 2.5]:
		cp.teleport(o.x + 4.5, o.y + z)
		await wait_secs(1.0)
	var pen := {}
	check(await wait_until(func(): return a.tile().y < gate.y and a.tile().y >= o.y, 8.0), "le sigue por la cancela hasta dentro (%.1f, %.1f)" % [a.st.x - o.x, a.st.z - o.y])
	check(await wait_until(func(): return cli.world.animals.list.has(a.id) and cli.world.animals.list[a.id].leader == cid and cli.world.animals.list[a.id].combat_pos().distance_to(a.combat_pos()) < 0.6, 3.0), "el cliente la ve donde está")
	await wait_secs(1.0)
	var seen: Animal = cli.world.animals.list[a.id]
	check(cli.world.animals.prompt(cp_of(), "lazo").contains("Soltar vaca"), "el cliente lee qué puede hacer")
	check(seen.actor != null and cli._act_nearest(), "la tecla de acción atiende al animal de al lado")
	check(await wait_until(func(): return a.leader == 0, 2.0), "y la suelta con el lazo")
	cp.teleport(o.x + 4.5, o.y + 9.8)
	srv.local_player.teleport(gate.x + 0.5, gate.y + 1.6)
	await wait_secs(0.3)
	w.ask("srv_interact", [gate.x, gate.y])
	d.pens.invalidate()
	pen = d.pens.at(o + Vector2i(4, 4))
	await wait_secs(2.0)
	check(pen["closed"] and pen["tiles"].has(a.tile()), "queda dentro del corral cerrado")
	wipe()

func hunger_tests() -> void:
	print("-- hambre, enfermedad y muerte")
	d.frozen = true
	w.sky.forced_season = 2      # otoño: sin pasto
	var a := pet("vaca", 3.5, 3.5)
	a.reserve = 0.0
	d.live(1.0)
	check(a.health == "hambre", "al día sin forraje tiene hambre (%s)" % a.health)
	d.live(0.9)
	check(a.health == "hambre", "a los 1,9 días aún no está enferma")
	d.live(0.15)
	check(a.health == "enfermo", "sin forraje enferma a los 2 días")
	d.live(2.0)
	check(a.health == "moribundo" and d.list.has(a.id), "luego está moribunda (%s)" % a.health)
	d.live(0.8)
	check(d.list.has(a.id), "a los 4,85 días sigue viva")
	d.live(0.2)
	check(not d.list.has(a.id), "y muere a los 5")

	a = pet("vaca", 3.5, 3.5)
	var trough := put("comedero", o + Vector2i(1, 1))
	d.pens.invalidate()
	trough["feed"] = {"forraje": 100}
	d.live(6.0)
	check(d.list.has(a.id) and a.health == "sano", "con forraje en el comedero no enferma ni muere")
	var used := 100 - int(trough["feed"].get("forraje", 0))
	check(used >= 22 and used <= 26, "come 4 al día, 10 por hora real (%d en 6 días)" % used)

	# enfermo: se cura con forraje enriquecido y un día
	trough["feed"] = {}
	a.reserve = 0.0
	d.live(2.1)
	check(a.health == "enfermo", "vuelve a enfermar")
	trough["feed"] = {"forraje": 30}
	d.live(2.0)
	check(a.health == "enfermo", "con forraje normal no se cura, pero no muere")
	trough["feed"] = {"forraje_rico": 10}
	d.live(0.6)
	check(a.health == "enfermo", "a medio día sigue enfermo")
	d.live(0.6)
	check(a.health == "sano", "con forraje enriquecido y un día se cura (%s)" % a.health)
	w.sky.forced_season = 0
	wipe()

func graze_tests() -> void:
	print("-- pasto")
	var trough: Dictionary = w.get_bld(o + Vector2i(1, 1))
	var res := []
	for s in [0, 1, 2, 3]:
		w.sky.forced_season = s
		wipe()
		var a := pet("vaca", 3.5, 3.5)
		a.reserve = 0.0
		trough["feed"] = {"forraje": 100}
		d.live(4.0)
		res.append(100 - int(trough["feed"]["forraje"]))
	check(res[0] <= res[2] / 2 + 3 and res[1] == res[0] and res[0] < res[3] and res[2] == res[3], "en primavera y verano gasta la mitad; en otoño e invierno todo %s" % str(res))
	w.sky.forced_season = 0
	wipe()

func breed_tests() -> void:
	print("-- cría")
	var trough: Dictionary = w.get_bld(o + Vector2i(1, 1))
	trough["feed"] = {"forraje": 200}
	var water := put("bebedero", o + Vector2i(2, 1))
	water["water"] = 60.0
	d.pens.invalidate()
	d.breed_prob = 1.0
	var a := pet("vaca", 3.5, 3.5)
	var b := pet("buey", 5.5, 3.5)
	var t := 0.0
	while a.preg < 0.0 and t < 1.1:
		d.live(0.05)
		t += 0.05
	check(a.preg > 0.0 and d.list.size() == 2, "dos adultos alimentados: gestación (%.1f)" % a.preg)
	var waited := 0.0
	while d.list.size() == 2 and waited < 3.0:
		d.live(0.1)
		waited += 0.1
	var baby: Animal = null
	for id in d.list:
		if d.list[id].young:
			baby = d.list[id]
	check(baby != null and baby.kind in Cria.BOVINE and d.list.size() == 3 and waited >= 1.85 and waited <= 2.15, "a los 2 días nace la cría (%.1f)" % waited)
	d.breed_prob = 0.0
	d.live(2.8)
	check(baby != null and baby.young, "a los 2,8 días aún es cría")
	d.live(0.3)
	check(baby != null and not baby.young, "a los 3 es adulta")
	d.breed_prob = 1.0
	for i in 30:
		trough["feed"] = {"forraje": 200}
		water["water"] = 60.0
		d.live(1.0)
	var large := d.tamed_count()
	check(large == 49 / 9, "no pasa de 1 grande por cada 9 casillas (%d en 49)" % large)
	d.breed_prob = 0.0
	wipe()
	d.breed_prob = 1.0
	a = pet("vaca", 3.5, 3.5)
	b = pet("vaca", 5.5, 3.5)
	trough["feed"] = {}
	a.reserve = 0.0
	b.reserve = 0.0
	d.live(1.1)
	check(a.preg < 0.0 and b.preg < 0.0, "sin comer no crían")
	d.breed_prob = -1.0
	wipe()

func product_tests(cid: int) -> void:
	print("-- productos")
	var trough: Dictionary = w.get_bld(o + Vector2i(1, 1))
	trough["feed"] = {"forraje": 200}
	var water: Dictionary = w.get_bld(o + Vector2i(2, 1))
	water["water"] = 60.0
	var cow := pet("vaca", 3.5, 6.5)
	var sheep := pet("oveja", 4.5, 6.5)
	var hen := pet("gallina", 5.5, 6.5)
	d.breed_prob = 0.0
	d.live(1.1)
	check(cow.ready_items.has("leche") and hen.ready_items.has("huevo") and not sheep.ready_items.has("lana"), "en un día hay leche y huevo, lana aún no")
	d.live(2.0)
	check(sheep.ready_items.has("lana"), "a los 3 días la oveja tiene lana")
	cli.local_player.teleport(o.x + 4.5, o.y + 7.3)
	hold(cid, "")
	await wait_secs(0.6)
	cli.world.eco.ask("srv_animal", [cow.id])
	check(await wait_until(func(): return Inv.count(w.inv[cid], "leche") == 1, 2.0), "se ordeña")
	cli.world.eco.ask("srv_animal", [sheep.id])
	await wait_secs(0.3)
	check(Inv.count(w.inv[cid], "lana") == 0, "sin tijeras no hay lana")
	hold(cid, "tijeras")
	cli.world.eco.ask("srv_animal", [sheep.id])
	check(await wait_until(func(): return Inv.count(w.inv[cid], "lana") == 2, 2.0), "con tijeras sí")
	d.live(2.5)
	check(not sheep.ready_items.has("lana"), "la lana tarda 3 días en volver")
	d.live(0.6)
	check(sheep.ready_items.has("lana"), "y vuelve")
	var coop := put("gallinero", o + Vector2i(7, 1))
	d.pens.invalidate()
	hen.ready_items.clear()
	hen.prod.clear()
	d.live(3.2)
	check(int(coop["buf"].get("huevo", 0)) >= 2 and int(coop["buf"].get("pluma", 0)) >= 1, "con gallinero los huevos y plumas se juntan dentro %s" % str(coop["buf"]))
	# pienso y comedero
	hold(cid, "pienso")
	hen.reserve = 0.2
	cli.world.eco.ask("srv_animal", [hen.id])
	check(await wait_until(func(): return hen.reserve > 1.0, 2.0), "la gallina come pienso de la mano")
	trough["feed"] = {}
	cli.local_player.teleport(o.x + 1.5, o.y + 2.5)
	hold(cid, "forraje")
	await wait_secs(0.6)
	cli.world.ask("srv_interact", [o.x + 1, o.y + 1])
	check(await wait_until(func(): return int(trough.get("feed", {}).get("forraje", 0)) == 10, 2.0), "el comedero se llena desde el inventario")
	water["water"] = 0.0
	hold(cid, "cubo_agua")
	cli.world.ask("srv_interact", [o.x + 2, o.y + 1])
	check(await wait_until(func(): return float(water.get("water", 0.0)) == 20.0, 2.0), "y el bebedero con un cubo de agua")
	d.breed_prob = -1.0
	wipe()

func bee_tests(cp: Player, cid: int) -> void:
	print("-- abejas")
	d.frozen = false
	var tree := o + Vector2i(12, 4)
	d.forced_hives[tree] = true
	cp.teleport(tree.x + 0.5, tree.y + 1.4)
	hold(cid, "")
	await wait_secs(0.6)
	cp.hp = 100.0
	cli.world.eco.ask("srv_hive", [tree.x, tree.y])
	check(await wait_until(func(): return not d.swarms.is_empty(), 2.0), "sin humo salen avispones")
	check(await wait_until(func(): return not cli.world.animals.swarms.is_empty(), 2.0), "el cliente los ve")
	check(await wait_until(func(): return cp.hp < 100.0, 4.0), "y pican (vida %.0f)" % cp.hp)
	for id in d.swarms.keys():
		d.swarms[id].t = 99.0
	check(await wait_until(func(): return d.swarms.is_empty(), 2.0), "al rato se van")
	hold(cid, "antorcha")
	cli.world.eco.ask("srv_hive", [tree.x, tree.y])
	check(await wait_until(func(): return Inv.count(w.inv[cid], "abeja_reina") == 1, 2.0), "con una antorcha se recoge la reina")
	check(Inv.count(w.inv[cid], "antorcha") == 9 and Inv.count(w.inv[cid], "miel") == 1 and not Abejas.wild_hive(d, tree), "gasta una antorcha, da miel y el panal queda vacío")
	var spot := o + Vector2i(10, 10)
	var hive := put("colmenar", spot)
	cp.teleport(spot.x + 0.5, spot.y + 1.6)
	await wait_secs(0.6)
	cli.world.ask("srv_interact", [spot.x, spot.y])
	check(await wait_until(func(): return hive.get("reina", false), 2.0), "la reina va al colmenar")
	w.sky.forced_season = 3
	d.live(4.0)
	check(Eco.total(hive["buf"]) == 0, "en invierno no hay miel ni cera")
	w.sky.forced_season = 0
	d.live(4.1)
	check(int(hive["buf"].get("miel", 0)) == 4 and int(hive["buf"].get("cera", 0)) == 2, "en 4 días: 4 de miel y 2 de cera %s" % str(hive["buf"]))
	hold(cid, "antorcha")
	cli.world.ask("srv_interact", [spot.x, spot.y])
	check(await wait_until(func(): return Inv.count(w.inv[cid], "miel") == 4 and Inv.count(w.inv[cid], "cera") == 2, 2.0), "se recogen con humo")

func fox_tests(hp: Player, cp: Player) -> void:
	print("-- zorro")
	d.frozen = false
	hp.teleport(o.x + 30.5, o.y + 4.5)
	cp.teleport(o.x + 32.5, o.y + 4.5)
	await wait_secs(0.6)
	w.game_time = w.clock.zero + 14.0 * 60.0      # 22:00
	var hen := pet("gallina", 4.5, 4.5)
	d.pens.invalidate()
	check(Zorro.exposed_hen(d) == null and Zorro.maybe_spawn(d) == null, "con el corral cerrado no viene")
	var fox := d.spawn("zorro", at(4.5, 12.0))
	await wait_secs(1.5)
	check(d.list.has(hen.id), "y si ronda no entra")
	d.remove(fox.id)
	var b: Dictionary = w.get_bld(gate)
	b["o"] = true
	d.pens.invalidate()
	fox = d.spawn("zorro", at(4.5, 12.0))
	var hid := hen.id
	check(await wait_until(func(): return not d.list.has(hid), 15.0), "con la cancela abierta se lleva la gallina")
	wipe()
	hen = pet("gallina", 4.5, 4.5)
	fox = d.spawn("zorro", at(4.5, 12.0))
	fox.take_hit(1.0, 1, hen.combat_pos())
	await wait_secs(0.6)
	check(fox.state == "flee" and d.list.has(hen.id), "un golpe lo espanta")
	b["o"] = false
	d.pens.invalidate()
	wipe()
	d.frozen = true

func worker_tests() -> void:
	print("-- animales de edificio")
	var spot := o + Vector2i(14, 8)
	var mill := put("aserradero", spot)
	var a := pet("buey", 3.5, 3.5)
	check(d.worker_for(spot, ["buey", "vaca"]) == null, "sin asignar no hay trabajador")
	d.assign(a, spot)
	check(d.worker_for(spot, ["buey", "vaca"]) == a and d.worker_for(spot, ["vaca"]) == null, "worker_for devuelve el asignado y sano")
	a.reserve = 0.0
	mill["feed"] = {"forraje": 50}
	a.st.x = spot.x + 0.5
	a.st.z = spot.y + 1.5
	d.live(2.0)
	var used := 50 - int(mill["feed"]["forraje"])
	check(used >= 16 and used <= 21, "trabajando come el doble, 20 por hora real (%d en 2 días)" % used)
	mill["feed"] = {}
	d.live(3.0)
	check(d.worker_for(spot, ["buey"]) == null, "sin forraje deja de contar")
	d.assign(a, null)
	wipe()

func year_test() -> void:
	print("-- un año de corral")
	var trough: Dictionary = w.get_bld(o + Vector2i(1, 1))
	var water: Dictionary = w.get_bld(o + Vector2i(2, 1))
	trough["feed"] = {"forraje": int(AnimalDirector.cfg("comedero_cap"))}
	water["water"] = AnimalDirector.cfg("bebedero_cap")
	d.breed_prob = 0.0
	var a := pet("vaca", 3.5, 3.5)
	var b := pet("oveja", 5.5, 3.5)
	for s in 4:
		w.sky.forced_season = s
		d.live(7.0)
	check(d.list.has(a.id) and d.list.has(b.id) and a.health == "sano" and b.health == "sano", "llenando una vez comedero y bebedero, 2 animales aguantan un año (quedan %d)" % int(trough["feed"].get("forraje", 0)))
	w.sky.forced_season = 0
	d.breed_prob = -1.0

func net_and_save_tests() -> void:
	print("-- red y guardado")
	var c: AnimalDirector = cli.world.animals
	var a: Animal = d.list.values()[0]
	a.reserve = 0.0
	a.starve = 2.5
	a.sick = true
	d._health(a)
	d.spawn("cerdo", at(6.5, 6.5), true, true)
	d.dirty = true
	check(await wait_until(func(): return c.list.size() == d.list.size(), 3.0), "mismo número en los dos equipos")
	await wait_secs(0.6)
	var same := func() -> bool:
		for id in d.list:
			var x: Animal = d.list[id]
			var y: Animal = c.list.get(id)
			if y == null or y.kind != x.kind or y.young != x.young or y.health != x.health or y.state != x.state \
					or y.combat_pos().distance_to(x.combat_pos()) > 0.1 or not y.is_in_group("animal") or y.actor == null:
				return false
		return true
	check(await wait_until(same, 3.0), "misma especie, edad, salud, estado y sitio")
	var before := d.save_data()
	var n := d.list.size()
	check(SaveStore.save("GranjaCopia", w.save_dict()), "se guarda")
	var file := SaveStore.load_world("GranjaCopia")
	check(file.has("animals") and file["animals"]["list"].size() == n, "con la clave animals (%d)" % n)
	cli._stop_net()
	srv._stop_net()
	await wait_secs(0.3)
	cli.queue_free()
	srv.start_solo(2024, 62500.0, "Anfitrion", Color.RED, "GranjaCopia")
	w = srv.world
	d = w.animals
	d.frozen = true
	d.auto_spawn = false
	check(await wait_until(func(): return d.list.size() == n, 3.0), "al cargar vuelven (%d)" % d.list.size())
	var right := true
	for r in before["list"]:
		var x: Animal = d.list.get(r["id"])
		right = right and x != null and x.kind == r["kind"] and x.young == r["young"] and x.sick == r["sick"] \
			and absf(x.starve - r["starve"]) < 0.05 and x.combat_pos().distance_to(Vector2(r["x"], r["z"])) < 0.2
	check(right, "con su sitio, edad y salud")
	check(w.get_bld(o + Vector2i(1, 1)).get("feed", {}).size() > 0 and w.get_bld(gate).get("type", "") == "cancela", "y el comedero y la cancela")
