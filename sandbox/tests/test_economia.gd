# © 2026 Byleem Codex.
# Economía jugable: recetas, cadena tronco→piedra, herramientas, durabilidad, pilas y mochilas, estaciones,
# bloques, producción, comida, pala, migración y un «bot» que llega a una cabaña 4×4 desde cero.
#   godot --headless --path . -s tests/test_economia.gd [-- --semilla=1234]
extends SceneTree

var fails := 0
var w: World
var p: Player
var m: Node

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func make_main() -> Node:
	var mm: Node = load("res://main.tscn").instantiate()
	mm.show_menu = false
	mm.render_enabled = false
	root.add_child(mm)
	return mm

func inv() -> Dictionary:
	return Inv.norm(w.inv[1])

func count(item: String) -> int:
	return Inv.count(inv(), item)

func empty_inv() -> void:
	w.inv[1] = {}
	w.send_inv(1)
	w.eco.jobs.clear()

func learn(items: Array) -> void:
	for k in items:
		inv()["known"][k] = true

func craft(rid: String) -> bool:
	var before := count(Economy.recipes[rid]["resultado"])
	w.eco.ask("srv_craft", [rid, 1])
	w.eco.tick(float(Economy.recipes[rid]["tiempo_s"]) + 0.01)
	return count(Economy.recipes[rid]["resultado"]) > before

## Casilla libre junto a `from` para colocar `type`.
func place_near(type: String, from: Vector2) -> Vector2i:
	for r in range(1, 8):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var t := Vector2i(floori(from.x) + dx, floori(from.y) + dz)
				if w.can_place(type, t) == "":
					w.ask("srv_place", [type, t.x, t.y])
					if not w.get_bld(t).is_empty():
						return t
	return Vector2i(9999, 9999)

func nearest(kinds: Array, from: Vector2, max_r: int = 200) -> Dictionary:
	var best := {}
	var bd := INF
	var c := Vector2i(floori(from.x), floori(from.y))
	for r in range(0, max_r):
		if r > bd + 1.0:
			break
		for i in range(-r, r + 1):
			for t in [c + Vector2i(i, -r), c + Vector2i(i, r), c + Vector2i(-r, i), c + Vector2i(r, i)]:
				var pr := w.prop_present(t)
				if not pr.is_empty() and pr["kind"] in kinds:
					var d := World.prop_pos(pr).distance_to(from)
					if d < bd:
						bd = d
						best = pr
	return best

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var base := "user://pruebas_economia_%d" % Time.get_ticks_usec()
	SaveStore.root = base + "/mundos"
	EcoUI.log_path = base + "_log.txt"
	_data_tests()
	_inventory_tests()
	var seed_v := 1234
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--semilla="):
			seed_v = int(a.get_slice("=", 1))
	m = make_main()
	await process_frame
	m.start_solo(seed_v, 62500.0, "Ana", Color.RED, "Eco")
	await frames(5)
	w = m.world
	p = m.local_player
	w.hit_cooldown = 0.0
	p.teleport(0.5, 3.5)
	await frames(30)
	_chain_tests()
	_building_tests()
	await _production_tests()
	await _food_tests()
	_dig_tests()
	_helper_tests()
	_migration_tests()
	_respawn_tests()
	m.queue_free()
	await frames(3)
	await _speedrun(seed_v)
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

func _data_tests() -> void:
	check(Economy.recipes.size() == 216, "carga las 216 recetas (%d)" % Economy.recipes.size())
	var raw := {}
	for k in Economy.data["recursos"]:
		for e in Economy.data["recursos"][k]:
			raw[e["id"]] = true
	var bad: Array = []
	for id in Economy.recipes:
		var r: Dictionary = Economy.recipes[id]
		for k in r["ingredientes"]:
			if not Economy.exists(k):
				bad.append(k)
		if r["estacion"] != "mano" and not World.BUILD.has(r["estacion"]):
			bad.append(r["estacion"])
	check(bad.is_empty(), "todos los ingredientes y estaciones existen (%s)" % str(bad))
	check(Economy.name_of("tronco") == "Tronco" and Economy.name_of("hacha_piedra") == "Hacha de piedra", "nombres en español")
	for piece in Building.PIECES:
		for mat in Building.MATERIALS:
			if not Economy.recipes.has(Economy.block_recipe(piece, mat)):
				bad.append(piece + "/" + mat)
	check(bad.is_empty(), "cada pieza y material tiene su receta")

func _inventory_tests() -> void:
	var i := Inv.norm({})
	check(Inv.capacity(i) == 12, "3 rápidos + 9 base")
	check(Economy.stack_of("tronco") == 99 and Economy.stack_of("bayas") == 20 and Economy.stack_of("suelo_tablas") == 50 and Economy.stack_of("hacha_piedra") == 1, "tamaños de pila")
	check(Inv.add(i, "tronco", 12 * 99 + 5) == 5, "lleno: sobran 5")
	for bag in [["mochila_basica", 15], ["mochila_intermedia", 18], ["mochila_viajero", 21]]:
		i["bag"] = bag[0]
		Inv.norm(i)
		check(Inv.capacity(i) == bag[1] and i["s"].size() == bag[1], "%s: %d huecos" % [bag[0], bag[1]])
	check(Inv.add(i, "piedra", 9 * 99) == 0 and Inv.room(i, "piedra") == 0, "21 huecos llenos")
	var j := Inv.norm({})
	Inv.add(j, "tronco", 3)
	Inv.add(j, "hacha_madera", 1)
	check(j["s"][0]["id"] == "hacha_madera" and j["s"][3]["id"] == "tronco" and j["s"][0]["d"] == 40, "herramientas a la barra rápida, materiales a la base")
	Inv.add(j, "mochila_basica", 1)
	Inv.auto_bag(j)
	check(j["bag"] == "mochila_basica" and Inv.count(j, "mochila_basica") == 1, "la mochila se equipa sola y cuenta como ingrediente")
	Inv.remove(j, {"mochila_basica": 1})
	check(j["bag"] == "", "se gasta al fabricar la siguiente")
	for c in [["madera", 11], ["hierro", 4], ["piedra", 8], ["mano", 14]]:
		var t := Inv.norm({})
		if c[0] != "mano":
			Inv.add(t, "hacha_" + c[0], 1)
		check(ceili(1000.0 / ToolTiers.damage(t, "tree")) == c[1], "árbol con %s: %d golpes" % [c[0], c[1]])
	var o := Inv.norm({})
	check(ToolTiers.damage(o, "ore") == 0 and ToolTiers.damage(o, "cavar") == 0, "veta y suelo: con la mano no")
	Inv.add(o, "pico_madera", 1)
	check(ToolTiers.damage(o, "ore") == 0, "veta con pico de madera: no")
	Inv.add(o, "pico_piedra", 1)
	check(ceili(1000.0 / ToolTiers.damage(o, "ore")) == 10, "veta con pico de piedra: 10")

func _chain_tests() -> void:
	empty_inv()
	var tree := nearest(["tree"], Vector2(p.px, p.pz))
	p.teleport(tree["t"].x + 0.5, tree["t"].y + 1.8)
	w.drops.clear()
	for i in 20:
		w.ask("srv_harvest", [tree["t"].x, tree["t"].y])
	var logs := 0
	for d in w.drops.values():
		if d["item"] == "tronco":
			logs += d["n"]
	check(w.is_removed(tree["t"]) and logs >= 4 and logs <= 6, "un árbol a mano suelta 4-6 troncos (%d)" % logs)
	w.drops.clear()
	p.teleport(0.5, 3.5)
	empty_inv()
	w.give(1, "tronco", 4, true)
	check(craft("tablones") and craft("tablones") and craft("tablones") and count("tablones") == 12, "tronco → tablones (×4)")
	check(w.eco.why_not(1, "hacha_piedra") != "", "el hacha de piedra no sale a mano")
	check(craft("mesa_trabajo"), "mesa de trabajo")
	check(w.eco.why_not(1, "pico_piedra") != "", "sin la mesa colocada no hay pico de piedra")
	var bench := place_near("mesa_trabajo", Vector2(p.px, p.pz))
	check(bench.x != 9999 and count("mesa_trabajo") == 0, "se coloca gastando el objeto")
	w.give(1, "piedra", 10, true)
	w.give(1, "fibra", 6, true)
	check(craft("cuerda") and craft("cuerda") and craft("pico_piedra"), "cuerda y pico de piedra junto a la mesa")
	# la piedra se pica con él y se gasta
	var rock := nearest(["rock"], Vector2(p.px, p.pz))
	p.teleport(rock["t"].x + 0.5, rock["t"].y + 1.8)
	var slot := Inv.best_tool(inv(), "pico")
	var d0: int = inv()["s"][slot]["d"]
	w.drops.clear()
	var hits := 0
	while not w.is_removed(rock["t"]) and hits < 30:
		w.ask("srv_harvest", [rock["t"].x, rock["t"].y])
		hits += 1
	check(hits == 8 and inv()["s"][slot]["d"] == d0 - 8, "roca con pico de piedra: 8 golpes y 8 de durabilidad")
	check(w.drops.values().any(func(d): return d["item"] == "piedra"), "y suelta piedra")
	inv()["s"][slot]["d"] = 1
	var rock2 := nearest(["rock"], Vector2(p.px, p.pz))
	p.teleport(rock2["t"].x + 0.5, rock2["t"].y + 1.8)
	w.ask("srv_harvest", [rock2["t"].x, rock2["t"].y])
	check(count("pico_piedra") == 0, "a 0 de durabilidad se rompe")
	# estación lejos: no
	p.teleport(bench.x + 30.5, bench.y + 0.5)
	w.give(1, "piedra", 10, true)
	w.give(1, "tablones", 8, true)
	w.give(1, "cuerda", 2, true)
	check(w.eco.why_not(1, "pico_piedra").begins_with("Necesitas estar junto"), "lejos de la mesa no se fabrica")
	check(w.eco.why_not(1, "carne_asada") != "", "asar pide fogata")
	p.teleport(0.5, 3.5)
	# cancelar devuelve lo cobrado; el guardado a medias también
	var n := count("tablones")
	w.eco.ask("srv_craft", ["hacha_piedra", 1])
	w.give(1, "piedra", 10, true)
	w.eco.ask("srv_craft", ["hacha_piedra", 1])
	if w.eco.jobs.has(1):
		check(Inv.count(w.save_dict()["players"]["Ana"]["inv"], "tablones") == n, "guardar a media fabricación no pierde materiales")
		w.eco.ask("srv_cancel")
		check(count("tablones") == n, "cancelar devuelve los materiales")
	# inventario lleno: lo que no cabe va al suelo y no se recoge
	empty_inv()
	w.drops.clear()
	w.give(1, "piedra", 12 * 99 + 7, true)
	check(count("piedra") == 12 * 99 and w.drops.values()[0]["n"] == 7, "lo que no cabe cae al suelo")
	w.drops.clear()
	empty_inv()

func _building_tests() -> void:
	empty_inv()
	check(Building.payment(inv(), "suelo", "madera").is_empty(), "sin materiales no hay suelo")
	learn(["mesa_trabajo", "horno", "mesa_cantero", "adobe"])
	for c in [["suelo", "madera", {"tablones": 1}], ["muro", "madera", {"tablones": 2}], ["muro", "piedra", {"piedra_cortada": 2}],
			["muro", "ladrillo", {"ladrillo": 3, "argamasa": 1}], ["muro", "adobe", {"adobe": 2}], ["puerta", "madera", {"tablones": 6}],
			["tejado", "adobe", {"fibra": 4, "tablones": 1}]]:
		check(Building.cost_of(c[0], c[1]) == c[2], "%s de %s cuesta %s" % [c[0], c[1], Economy.ingredients_text(c[2])])
	Inv.add(inv(), "suelo_tablas", 1)
	check(Building.payment(inv(), "suelo", "madera")["take"] == {"suelo_tablas": 1}, "primero se gasta la pieza fabricada")
	empty_inv()
	learn(["mesa_trabajo"])
	Inv.add(inv(), "palos", 4)
	Inv.add(inv(), "tablones", 1)
	var pay := Building.payment(inv(), "cerca", "madera")
	check(pay["give"] == {"valla": 1} and pay["refund"] == {"valla": 1}, "una tanda de 2 cercas: pone una y guarda otra")

## Desde la etapa 3 el aserradero y la mina piden un buey o vaca con forraje.
func staff(t: Vector2i) -> void:
	w.animals.assign(w.animals.spawn("buey", Vector2(t.x + 0.5, t.y + 1.5), false, true), t)
	w.get_bld(t)["feed"] = {"forraje": 200}

func _production_tests() -> void:
	empty_inv()
	p.teleport(0.5, 3.5)
	await frames(5)
	w.give(1, "aserradero", 1, true)
	var t := place_near("aserradero", Vector2(p.px, p.pz))
	check(t.x != 9999, "aserradero colocado")
	var b := w.get_bld(t)
	staff(t)
	w.eco.produce(60.0)
	check(int(b["buf"].get("tronco", 0)) == 8, "aserradero N1: 8 troncos por minuto (%s)" % str(b["buf"]))
	w.eco.produce(3600.0)
	check(int(b["stock"]) == 120 and Eco.capacity_of(b) == 120, "se llena a 120")
	check(int(b["buf"].get("resina", 0)) + int(b["buf"].get("semilla_arbol", 0)) > 0, "da savia/resina y semillas")
	w.ask("srv_upgrade", [t.x, t.y])
	check(b["level"] == 1, "sin materiales no mejora")
	for k in w.upgrade_cost(b):
		w.give(1, k, w.upgrade_cost(b)[k], true)
	check(w.upgrade_cost(b) == {"tablones": 30, "lingote_hierro": 8, "cuerda": 4}, "coste del nivel 2")
	w.ask("srv_upgrade", [t.x, t.y])
	check(b["level"] == 2 and Eco.capacity_of(b) == 240 and count("tablones") == 0, "nivel 2: almacén 240")
	p.teleport(t.x + 0.5, t.y + 1.8)
	w.ask("srv_interact", [t.x, t.y])
	check(count("tronco") > 0 and int(b["stock"]) == 0, "recoger vacía el almacén (%d troncos)" % count("tronco"))
	w.give(1, "mina", 1, true)
	var tm := place_near("mina", Vector2(p.px, p.pz))
	var mina := w.get_bld(tm)
	staff(tm)
	seed(5)
	w.eco.produce(20.0 * 200)
	check(int(mina["buf"].get("piedra", 0)) > 150 and int(mina["buf"].get("mineral_hierro", 0)) > 0, "la mina da piedra y, por suerte, hierro (%s)" % str(mina["buf"]))
	# cofre: guarda materiales y los devuelve
	empty_inv()
	w.give(1, "cofre", 1, true)
	var tc := place_near("cofre", Vector2(p.px, p.pz))
	p.teleport(tc.x + 0.5, tc.y + 1.6)
	w.give(1, "tronco", 20, true)
	w.give(1, "hacha_madera", 1, true)
	w.ask("srv_interact", [tc.x, tc.y])
	check(count("tronco") == 0 and count("hacha_madera") == 1, "el cofre guarda materiales, no herramientas")
	w.ask("srv_interact", [tc.x, tc.y])
	check(count("tronco") == 20, "y los devuelve")

func _food_tests() -> void:
	empty_inv()
	p.teleport(0.5, 3.5)
	p.food = 100.0
	p.tick_food(60.0)
	check(is_equal_approx(p.food, 97.5), "el hambre baja 2,5 por minuto")
	p.food = 10.0
	p.stamina = 40.0
	await frames(120)
	check(p.stamina_regen_mult == 0.0 and p.stamina <= 40.01, "con menos del 20 % no vuelve el aguante")
	p.food = 0.0
	p.hp = 100.0
	p.st.hp = 100.0
	p.tick_food(9.0)
	check(p.hp == 100.0, "el hambre no quita vida antes de 10 s")
	p.tick_food(1.5)
	check(p.hp == 99.0, "a 0 de comida: 1 de vida cada 10 s (%.0f)" % p.hp)
	await frames(2)
	check(m.hud.starve_lbl.visible, "el HUD avisa de la inanición")
	p.hp = 1.0
	p.st.hp = 1.0
	p.tick_food(10.0)
	check(p.hp == 0.0 and p.action == "death", "se puede morir de hambre")
	var alive := false
	for i in 1200:
		await physics_frame
		if p.action != "death" and p.hp > 0.0:
			alive = true
			break
	check(alive and p.food >= 50.0, "y reaparece con algo de comida")
	await frames(2)
	check(not m.hud.starve_lbl.visible, "sin aviso al reaparecer")
	p.teleport(0.5, 3.5)
	for c in [["bayas", 5.0], ["pan", 22.0], ["guiso", 50.0]]:
		p.food = 20.0
		w.give(1, c[0], 1, true)
		w.ask("srv_consume", [c[0]])
		check(is_equal_approx(p.food, 20.0 + c[1]) and count(c[0]) == 0, "%s: +%d de comida" % [c[0], c[1]])
	p.food = 100.0
	await frames(30)
	check(p.stamina > 45.0, "con comida vuelve el aguante")

func _dig_tests() -> void:
	empty_inv()
	p.teleport(0.5, 3.5)
	var t := Vector2i(9999, 0)
	for r in range(2, 40):
		for i in range(-r, r + 1):
			if t.x == 9999 and w.eco.can_dig(Vector2i(i, r)) == "":
				t = Vector2i(i, r)
	p.teleport(t.x + 0.5, t.y - 0.6)
	w.eco.ask("srv_dig", [t.x, t.y])
	check(w.eco.dug(t)[0] == 0, "sin pala no se cava")
	w.give(1, "pala_piedra", 1, true)
	w.drops.clear()
	var got := {}
	for layer in 3:
		for h in 3:
			w.eco._dig_t.clear()
			w.eco.ask("srv_dig", [t.x, t.y])
		for d in w.drops.values():
			got[d["item"]] = int(got.get(d["item"], 0)) + int(d["n"])
		w.drops.clear()
	# los montones se pueden haber recogido solos
	for sl in inv()["s"]:
		if sl != null and sl["id"] != "pala_piedra":
			got[sl["id"]] = int(got.get(sl["id"], 0)) + int(sl["n"])
	check(w.eco.dug(t)[1] == 3 and not got.is_empty(), "3 capas de 3 golpes con pala de piedra: %s (%s)" % [str(got), w.eco.soil_key(t)])
	check(w.eco.can_dig(t).begins_with("Aquí ya no"), "y la casilla se agota")

func _helper_tests() -> void:
	empty_inv()
	inv()["t"] = 0.0
	m.ui.set_log(true)
	w.eco.tick(65.0)
	w.give(1, "hacha_madera", 1, true)
	w.give(1, "pico_madera", 1, true)
	check(is_equal_approx(inv()["ms"].get("herr_madera", -9.0), 65.0), "hito cronometrado")
	var text := FileAccess.get_file_as_string(EcoUI.log_path)
	check(text.contains("01:05") and text.contains("Hacha y pico de madera"), "el registro de prueba lo apunta")
	m.ui.set_log(false)
	empty_inv()
	w.eco.ask("srv_debug", ["kit"])
	check(count("mesa_trabajo") == 1 and inv()["bag"] == "mochila_viajero" and inv()["help"], "el kit de prueba se entrega y marca la partida")
	check(inv()["ms"].get("herr_piedra", 0.0) == -1.0, "lo que regala el kit no se cronometra")
	w.eco.ask("srv_debug", ["speed", 5.0])
	check(w.eco.gather_mult == 5.0, "recolección x5")
	w.eco.ask("srv_debug", ["speed", 1.0])

func _migration_tests() -> void:
	var cc := Vector2i(0, 0)
	var d := {"version": 2, "seed": 9, "radius": 62500.0, "time": 1.0, "drops": {1: {"item": "madera", "n": 2, "x": 1.0, "z": 1.0, "t": 0.0}},
		"players": {"Ana": {"inv": {"madera": 250, "piedra": 3, "metal": 2, "bayas": 30, "hacha": 1, "pico": 1}}},
		"diffs": {cc: {"rm": {}, "hits": {}, "bld": {Vector2i(1, 1): {"type": "banco", "level": 1, "stock": 0.0, "items": {}},
			Vector2i(2, 2): {"type": "cantera", "level": 2, "stock": 7.5, "items": {}},
			Vector2i(3, 3): {"type": "cofre", "level": 1, "stock": 0.0, "items": {"madera": 4}}},
			"blk": {Vector3i(1, 0, 1): {"p": "muro", "m": "madera", "c": {"madera": 1}}}}}}
	var n := SaveStore.migrate(d)
	var i: Dictionary = n["players"]["Ana"]["inv"]
	check(n["version"] == SaveStore.VERSION and Inv.count(i, "tronco") == 250 and Inv.count(i, "piedra") == 3 and Inv.count(i, "lingote_hierro") == 2
		and Inv.count(i, "bayas") == 30 and Inv.count(i, "hacha_piedra") == 1 and Inv.count(i, "pico_piedra") == 1, "migra el inventario antiguo")
	var bld: Dictionary = n["diffs"][cc]["bld"]
	check(bld[Vector2i(1, 1)]["type"] == "mesa_trabajo" and bld[Vector2i(2, 2)]["type"] == "mina" and bld[Vector2i(2, 2)]["buf"] == {"piedra": 7}
		and bld[Vector2i(3, 3)]["items"] == {"tronco": 4}, "edificios, cofre y almacén")
	check(n["drops"][1]["item"] == "tronco" and n["diffs"][cc]["blk"][Vector3i(1, 0, 1)]["c"] == {"tronco": 1}, "objetos tirados y bloques")
	var big := Inv.from_old({"madera": 2000})
	check(Inv.count(big, "tronco") == 2000 and big["res"]["tronco"] == 2000 - 12 * 99, "lo que no cabe queda en reserva, no se pierde")
	check(SaveStore.save("Vieja", d) and Inv.count(SaveStore.load_world("Vieja")["players"]["Ana"]["inv"], "tronco") == 250, "guarda y recarga migrado")

## Solo los mundos nuevos (gen 2) dejan de reponer árboles, rocas grandes y vetas.
func _respawn_tests() -> void:
	for g in [0, 1, 2]:
		var data := {"seed": 1234, "radius": 62500.0, "diffs": {}, "time": 0.0}
		if g > 0:
			data["gen"] = g
		m._begin_world(1234, 62500.0, "Ana", Color.RED, data)
		w = m.world
		var want := 2 if g == 2 else 1
		var t: Vector2i = nearest(["tree"], Vector2(60.5, 60.5))["t"]
		w._d(w.chunk_of(t), true)["rm"][t] = w.game_time
		w.game_time += 1000.0
		w._tick_regrow()
		check(w.gen == want and w.is_removed(t) == (want == 2), "%s: el árbol talado %s" % [
			"partida sin campo gen" if g == 0 else "mundo gen %d" % g, "no vuelve" if want == 2 else "vuelve"])

# ------------------------------------------------------------------ bot: del inventario vacío a la cabaña 4×4
var t_walk := 0.0
var t_hit := 0.0
var t_craft := 0.0
var t_place := 0.0
var pos := Vector2(0.5, 3.5)
var bench := Vector2i(9999, 0)
var making_tool := false
var broken := {}
var stuck := false

func total() -> float:
	return t_walk + t_hit + t_craft + t_place

func walk_to(to: Vector2) -> void:
	t_walk += pos.distance_to(to) / Movement.SPEED
	pos = to
	p.teleport(to.x, to.y)

func pickup() -> void:
	w.game_time += 5.0
	for id in w.drops.keys():
		if not w.drops.has(id):
			continue
		var d: Dictionary = w.drops[id]
		if d["item"] in ["resina", "semilla_arbol", "bayas", "semilla_cultivo"]:
			continue
		p.teleport(d["x"], d["z"])
		w._tick_drops()
	t_hit += 1.0
	w.drops.clear()
	p.teleport(pos.x, pos.y)
	# lo que no hace falta para la cabaña se tira: 12 huecos se llenan pronto
	for i in inv()["s"].size():
		var sl: Variant = inv()["s"][i]
		if sl != null and sl["id"] in ["resina", "semilla_arbol", "bayas", "semilla_cultivo"]:
			inv()["s"][i] = null

func gather(item: String, n: int) -> void:
	var kinds: Array = {"tronco": ["tree"], "piedra": ["pebble", "rock"], "fibra": ["flower", "bush"]}[item]
	while count(item) < n and not stuck:
		if item == "tronco" and not making_tool and Inv.best_tool(inv(), "hacha") < 0:
			make_tool("hacha")
		var pr := nearest(kinds, pos)
		if pr.is_empty():
			stuck = true
			return
		var at := World.prop_pos(pr)
		walk_to(at + (pos - at).normalized() * 0.9)
		var guard := 0
		while not w.is_removed(pr["t"]) and guard < 20:
			w.ask("srv_harvest", [pr["t"].x, pr["t"].y])
			t_hit += 0.6
			guard += 1
		if guard >= 20:
			stuck = true
		pickup()

func make_tool(fam: String) -> void:
	making_tool = true
	var id := fam + ("_piedra" if bench.x != 9999 else "_madera")
	broken[id] = int(broken.get(id, 0)) + 1
	need(id, count(id) + 1)
	making_tool = false

func need(item: String, n: int) -> void:
	if item in ["tronco", "piedra", "fibra"]:
		gather(item, n)
		return
	var guard := 0
	while count(item) < n and not stuck and guard < 300:
		guard += 1
		var r: Dictionary = Economy.made_by(item)
		for i in 6:
			var ok := true
			for k in r["ingredientes"]:
				need(k, r["ingredientes"][k])
			for k in r["ingredientes"]:
				ok = ok and count(k) >= r["ingredientes"][k]
			if ok:
				break
		if Economy.station_of(r["id"]) != "mano":
			walk_to(Vector2(bench.x + 0.5, bench.y + 1.7))
		if not craft(r["id"]):
			print("    bot: no puede fabricar ", r["id"], " · ", w.eco.why_not(1, r["id"]))
			stuck = true
		t_craft += float(r["tiempo_s"])

func find_plot() -> Vector2i:
	for r in range(3, 80):
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(z)) != r:
					continue
				var o := Vector2i(x, z)
				var lv := w.wg.level(o.x, o.y)
				var flat := true
				for dz in range(-1, 6):
					for dx in range(-1, 6):
						var t := o + Vector2i(dx, dz)
						if w.wg.level(t.x, t.y) != lv or w.wg.is_water_tile(t.x, t.y, lv) or w.wg.dist0(t.x, t.y) < 3.0 \
								or w.wg.ramp_at(t.x, t.y, lv) != WorldGen.NONE_RAMP or not w.get_bld(t).is_empty():
							flat = false
						var pr := w.prop_present(t)
						if not pr.is_empty() and w._prop_class(pr) != "":
							flat = false
				if flat:
					return o
	return Vector2i(9999, 9999)

func put(o: Vector2i, piece: String, x: int, h: int, z: int, mat: String = "madera") -> bool:
	var k := Vector3i(o.x + x, h, o.y + z)
	w.building_ask("srv_place", [piece, mat, k, 0])
	t_place += 3.0
	return not w.building.get_block(k).is_empty()

func _speedrun(seed_v: int) -> void:
	seed(seed_v)
	var mm := make_main()
	await process_frame
	mm.start_solo(seed_v, 62500.0, "Bot", Color.BLUE, "")
	await frames(5)
	m = mm
	w = mm.world
	p = mm.local_player
	w.hit_cooldown = 0.0
	p.teleport(pos.x, pos.y)
	await frames(10)
	p.set_physics_process(false)
	var marks: Array = []
	need("hacha_madera", 1)
	need("pico_madera", 1)
	marks.append(["herramientas de madera", total()])
	need("mesa_trabajo", 1)
	bench = place_near("mesa_trabajo", pos)
	check(bench.x != 9999, "bot: coloca la mesa")
	need("fogata", 1)
	place_near("fogata", pos)
	marks.append(["mesa y fogata", total()])
	need("hacha_piedra", 1)
	need("pico_piedra", 1)
	marks.append(["hacha y pico de piedra", total()])
	var o := find_plot()
	var built := 0
	need("suelo_tablas", 16)
	walk_to(Vector2(o.x + 6.5, o.y + 2.0))
	for x in 4:
		for z in 4:
			built += int(put(o, "suelo", x, -1, z))
	for h in 3:
		var cells: Array = []
		for x in 4:
			for z in 4:
				if (x in [0, 3] or z in [0, 3]) and not (x == 1 and z == 3) and not (h == 1 and x == 0 and z == 1):
					cells.append([x, z])
		need("pared_madera", cells.size())
		if h == 0:
			need("puerta", 1)
		if h == 1:
			need("ventana_madera", 1)
		walk_to(Vector2(o.x + 6.5, o.y + 2.0))
		for c in cells:
			built += int(put(o, "muro", c[0], h, c[1]))
		if h == 0:
			built += int(put(o, "puerta", 1, 0, 3))
		if h == 1:
			built += int(put(o, "ventana", 0, 1, 1))
	need("techo_paja", 16)
	walk_to(Vector2(o.x + 6.5, o.y + 2.0))
	for x in 4:
		for z in 4:
			built += int(put(o, "tejado", x, 3, z, "adobe"))
	marks.append(["cabaña 4×4 (hogar)", total()])
	check(not stuck and built == 16 + 32 + 2 + 16, "bot: levanta la cabaña solo con lo recogido (%d piezas)" % built)
	check(w.building.homes.has("Bot") and inv()["ms"].has("casa"), "bot: cuenta como hogar y como hito")
	print("  --- bot (semilla %d), minutos de juego ---" % seed_v)
	for mk in marks:
		print("      %-26s %5.1f   (con +35 %% de explorar y ordenar: %.1f)" % [mk[0], mk[1] / 60.0, mk[1] * 1.35 / 60.0])
	print("      andar %.1f · golpear/recoger %.1f · fabricar %.1f · colocar %.1f   herramientas hechas: %s" % [
		t_walk / 60.0, t_hit / 60.0, t_craft / 60.0, t_place / 60.0, str(broken)])
	check(total() / 60.0 < 25.0, "bot: en menos de 25 min (diseño: 11-20)")
	mm.queue_free()
	await frames(3)
