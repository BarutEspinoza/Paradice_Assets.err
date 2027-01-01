# © 2026 Byleem Codex.
# Guardado, autoguardado, migración y exportar/importar (usa carpetas propias, no toca las partidas reales):
#   godot --headless --path . -s tests/test_guardado.gd
extends SceneTree

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func make_main() -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.show_menu = false
	m.render_enabled = false
	root.add_child(m)
	return m

func bayas_de(world_name: String) -> int:
	return Inv.count(SaveStore.load_world(world_name)["players"]["Ana"]["inv"], "bayas")

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var base := "user://pruebas_guardado_%d" % Time.get_ticks_usec()
	SaveStore.root = base + "/mundos"
	SaveStore.legacy_path = base + "/guardado.dat"
	SaveStore.export_override = base + "/exportados"
	DirAccess.make_dir_recursive_absolute(base)
	# partida antigua (versión 1) -> mundo «Mi mundo»
	var f := FileAccess.open(SaveStore.legacy_path, FileAccess.WRITE)
	f.store_var({"version": 1, "seed": 7, "radius": 62500.0, "time": 5.0, "diffs": {}, "inv": {"Ana": {"madera": 9}}})
	f.close()
	SaveStore.import_legacy()
	var old := SaveStore.load_world("Mi mundo")
	check(old.get("seed", 0) == 7 and Inv.count(old["players"]["Ana"]["inv"], "tronco") == 9, "migra la partida antigua")
	check(SaveStore.safe_name('  a/b:c*?. ') == "abc" and SaveStore.safe_name("CON") == "_CON", "nombres de mundo seguros")

	var m := make_main()
	await process_frame
	m.start_solo(1234, 62500.0, "Ana", Color.RED, "Mundo A")
	await frames(5)
	check(SaveStore.exists("Mundo A"), "el mundo se guarda al crearlo")
	var w: World = m.world
	var p: Player = m.local_player
	w.give(1, "tronco", 40, true)
	w.give(1, "piedra", 20, true)
	for item in ["mesa_trabajo", "cofre", "huerto"]:
		w.give(1, item, 1, true)
	w.give(1, "bayas", 10, true)
	p.teleport(2.5, 8.5)
	await frames(40)
	var built := {}
	for type in ["mesa_trabajo", "cofre", "huerto"]:
		for off in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2), Vector2i(2, 2), Vector2i(-2, -2), Vector2i(3, 0)]:
			var t: Vector2i = Vector2i(2, 8) + off
			if w.can_place(type, t) == "":
				w.ask("srv_place", [type, t.x, t.y])
				built[type] = t
				break
	check(built.size() == 3, "construidos banco, cofre y huerto")
	p.teleport(built["cofre"].x + 0.5, built["cofre"].y + 1.5)
	await frames(30)
	w.ask("srv_interact", [built["cofre"].x, built["cofre"].y])
	w.give(1, "lingote_hierro", 3, true)
	p.teleport(12.5, 3.5)
	p.equip("main_hand", "spear")
	p.st.hp = 63.0
	p.hp = 63.0
	await frames(40)
	w.spawn_drop("piedra", 4, Vector2(20.5, 3.5))
	var before := w.save_dict()
	var pos := Vector2(p.px, p.pz)
	m.save_game()
	check(FileAccess.file_exists(SaveStore.dir_of("Mundo A") + "/mundo.bak"), "queda una copia de respaldo")
	# autoguardado por tiempo
	w.give(1, "bayas", 1, true)
	m._save_t = m.AUTOSAVE_S
	await process_frame
	await process_frame
	check(bayas_de("Mundo A") == Inv.count(before["players"]["Ana"]["inv"], "bayas") + 1, "autoguardado cada 2 minutos")
	# cerrar la ventana y salir al menú guardan
	w.give(1, "bayas", 1, true)
	m.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var n0: int = bayas_de("Mundo A")
	check(n0 == Inv.count(before["players"]["Ana"]["inv"], "bayas") + 2, "guarda al cerrar la ventana")
	w.give(1, "bayas", 1, true)
	m.back_to_menu()
	check(bayas_de("Mundo A") == n0 + 1, "guarda al salir al menú")
	m.queue_free()
	await frames(3)

	# recargar y comparar
	var m2 := make_main()
	await process_frame
	m2.start_solo(999, 300.0, "Ana", Color.RED, "Mundo A")
	await frames(20)
	var w2: World = m2.world
	var p2: Player = m2.local_player
	check(w2.seed_value == 1234 and w2.radius == 62500.0, "misma semilla y radio")
	check(w2.get_bld(built["mesa_trabajo"]).get("type", "") == "mesa_trabajo" and w2.get_bld(built["huerto"]).get("type", "") == "huerto", "edificios y cultivos")
	check(w2.get_bld(built["cofre"])["items"] == before["diffs"][w2.chunk_of(built["cofre"])]["bld"][built["cofre"]]["items"]
		and not w2.get_bld(built["cofre"])["items"].is_empty(), "contenido del cofre")
	check(Inv.count(w2.inv[1], "lingote_hierro") == 3, "inventario")
	check(Vector2(p2.px, p2.pz).distance_to(pos) < 0.1 and p2.hp == 63.0, "posición y vida (%.1f, %.1f, %.0f)" % [p2.px, p2.pz, p2.hp])
	check(p2.equipped("main_hand") == "spear", "equipo")
	check(w2.drops.size() == 1 and w2.drops.values()[0]["n"] == 4, "objetos en el suelo")
	check(w2.game_time >= before["time"], "tiempo de juego")

	# exportar e importar
	var path := SaveStore.export_world("Mundo A")
	check(path.ends_with(".paradice") and FileAccess.file_exists(path), "exporta a " + path)
	var imported := SaveStore.import_world(path)
	check(imported == "Mundo A (2)" and SaveStore.load_world(imported)["seed"] == 1234, "importa como mundo nuevo: " + imported)
	check(SaveStore.import_world(SaveStore.legacy_path) == "", "rechaza un archivo que no es un mundo")
	check(SaveStore.list_worlds().size() == 3, "lista de mundos")
	# archivo principal dañado: se usa el respaldo y no se pisa
	m2.save_game()
	var bad := FileAccess.open(SaveStore.dir_of("Mundo A") + "/mundo.dat", FileAccess.WRITE)
	bad.store_32(5000)
	bad.close()
	check(SaveStore.load_world("Mundo A").get("seed", 0) == 1234, "con el archivo dañado carga el respaldo")
	m2.queue_free()
	await frames(3)
	damage_tests()
	crash_tests()
	profile_tests(base)
	await menu_tests()
	await old_versions()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

# ------------------------------------------------------------------ archivos cortados o corrompidos
func bytes_of(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)

func put(path: String, b: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(b)
	f.close()

func cut(path: String) -> void:
	var b := bytes_of(path)
	put(path, b.slice(0, b.size() / 2))

## Cambia un byte del contenido sin tocar el largo: solo la firma lo detecta.
func flip(path: String) -> void:
	var b := bytes_of(path)
	b[b.size() / 2] = b[b.size() / 2] ^ 0x40
	put(path, b)

func mundo(n: int) -> Dictionary:
	return {"seed": 5, "diffs": {}, "players": {}, "time": float(n)}

func t_of(name: String) -> float:
	return SaveStore.load_world(name).get("time", -1.0)

func damage_tests() -> void:
	print("— daños")
	var d := SaveStore.dir_of("Daños") + "/"
	for i in range(1, 7):
		SaveStore.save("Daños", mundo(i))
	check(["mundo.dat", "mundo.bak", "mundo.bak2", "mundo.bak3"].all(func(f): return FileAccess.file_exists(d + f)) and not FileAccess.file_exists(d + "mundo.tmp"), "principal y tres copias")
	check(t_of("Daños") == 6.0 and not SaveStore.load_info("Daños")["recovered"], "sin daños no avisa")
	var f := FileAccess.open(d + "mundo.dat", FileAccess.READ)
	check(f.get_var()["time"] == 6.0, "el lector anterior (get_var) sigue leyendo el archivo firmado")
	f.close()
	cut(d + "mundo.dat")
	check(t_of("Daños") == 5.0 and SaveStore.load_info("Daños")["recovered"], "cortado a la mitad: se recupera de la copia y lo dice")
	flip(d + "mundo.bak")
	check(t_of("Daños") == 4.0, "un byte cambiado se detecta: pasa a la copia siguiente")
	put(d + "mundo.bak2", PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0]))
	check(t_of("Daños") == 3.0, "archivo a ceros: pasa a la última copia")
	check(SaveStore.list_worlds().any(func(w): return w["name"] == "Daños" and w["recovered"]), "la lista marca el mundo recuperado")
	var path := SaveStore.export_world("Daños")
	check(SaveStore.load_world(SaveStore.import_world(path)).get("time", -1.0) == 3.0, "exporta la copia buena, no el archivo dañado")
	SaveStore.save("Daños", mundo(7))
	check(t_of("Daños") == 7.0 and FileAccess.file_exists(d + "mundo.danado"), "al guardar, el dañado se aparta")
	cut(d + "mundo.dat")
	cut(d + "mundo.bak")
	cut(d + "mundo.bak2")
	cut(d + "mundo.bak3")
	check(SaveStore.load_world("Daños").is_empty() and SaveStore.exists("Daños") and SaveStore.broken_worlds().any(func(w): return w["name"] == "Daños"), "sin ninguna copia buena se informa")
	SaveStore.delete_world("Daños")
	check(not DirAccess.dir_exists_absolute(d), "borrar elimina todas las copias")
	# importar un archivo firmado y corrompido
	SaveStore.save("Firma", mundo(1))
	var raw := bytes_of(SaveStore.dir_of("Firma") + "/mundo.dat")
	raw[raw.size() / 2] = raw[raw.size() / 2] ^ 0x40
	var zpath := SaveStore.export_dir() + "/malo.paradice"
	var z := ZIPPacker.new()
	z.open(zpath)
	z.start_file("mundo.dat")
	z.write_file(raw)
	z.close_file()
	z.close()
	check(SaveStore.import_world(zpath) == "", "no importa un mundo corrompido")

func crash_tests() -> void:
	print("— cortes al guardar")
	var d := SaveStore.dir_of("Corte") + "/"
	SaveStore.save("Corte", mundo(1))
	SaveStore.save("Corte", mundo(2))
	# corte mientras se escribía el temporal
	put(d + "mundo.tmp", bytes_of(d + "mundo.dat").slice(0, 20))
	check(t_of("Corte") == 2.0 and not SaveStore.load_info("Corte")["recovered"], "temporal a medias: no afecta")
	# corte entre los dos renombrados: el temporal es lo más nuevo
	DirAccess.rename_absolute(d + "mundo.dat", d + "mundo.tmp")
	check(t_of("Corte") == 2.0, "sin principal se usa el temporal completo")
	SaveStore.save("Corte", mundo(3))
	check(t_of("Corte") == 3.0, "se puede seguir guardando")
	cut(d + "mundo.dat")
	check(t_of("Corte") == 2.0, "y aquel temporal quedó entre las copias")
	# un mundo de una versión más nueva no se cambia por una copia vieja
	SaveStore.save("Nuevo", mundo(1))
	SaveStore.save("Nuevo", mundo(2))
	var p := SaveStore.dir_of("Nuevo") + "/mundo.dat"
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_var({"version": SaveStore.VERSION + 1, "seed": 5, "diffs": {}})
	f.close()
	var info := SaveStore.load_info("Nuevo")
	check(info["newer"] and info["data"].is_empty(), "versión más nueva: no se abre ni se recurre a la copia")

func profile_tests(base: String) -> void:
	print("— personajes")
	Profiles.root = base + "/personajes"
	for i in range(1, 4):
		Profiles.save({"name": "Ana", "role": "x", "playtime": float(i)})
	check(Profiles.load_profile("Ana")["playtime"] == 3.0 and not Profiles.recovered("Ana"), "personaje guardado")
	cut(Profiles.path_of("Ana"))
	check(Profiles.load_profile("Ana").get("playtime") == 2.0 and Profiles.recovered("Ana"), "personaje cortado: se recupera de la copia")
	DirAccess.remove_absolute(Profiles.path_of("Ana"))
	check(Profiles.list().size() == 1 and Profiles.exists("Ana"), "sigue en la lista aunque falte el principal")
	Profiles.save({"name": "Ana", "role": "x", "playtime": 4.0})
	for s in SaveStore.SUFFIXES:
		if FileAccess.file_exists(Profiles.root + "/Ana" + s):
			flip(Profiles.root + "/Ana" + s)
	check(Profiles.list().is_empty() and Profiles.broken() == ["Ana"], "sin copia buena se informa")
	Profiles.delete("Ana")
	check(not Profiles.exists("Ana"), "borrar elimina todas las copias")
	# personaje del formato anterior (sin firma)
	var f := FileAccess.open(Profiles.path_of("Viejo"), FileAccess.WRITE)
	f.store_var({"name": "Viejo", "role": "x", "inv": {"a": 1}})
	f.close()
	check(Profiles.load_profile("Viejo").get("inv") == {"a": 1}, "carga un personaje antiguo")

func texts(n: Node) -> String:
	var res := ""
	for l in n.find_children("*", "Label", true, false):
		res += l.text + "\n"
	return res

func menu_tests() -> void:
	print("— aviso en el menú")
	SaveStore.root += "_menu"
	Profiles.root += "_menu"
	Profiles.save({"name": "Ana", "role": Profiles.roles()[0], "playtime": 1.0})
	Profiles.save({"name": "Ana", "role": Profiles.roles()[0], "playtime": 2.0})
	cut(Profiles.path_of("Ana"))
	SaveStore.save("Uno", mundo(1))
	SaveStore.save("Uno", mundo(2))
	cut(SaveStore.dir_of("Uno") + "/mundo.dat")
	var front := FrontEnd.new()
	front.main = load("res://main.tscn").instantiate()
	root.add_child(front)
	front.show_chars()
	await process_frame
	check("recuperado de una copia" in texts(front.screen), "avisa del personaje recuperado")
	front.show_worlds()
	await process_frame
	check("estaba dañado: se usará la copia" in texts(front.screen), "avisa del mundo recuperado")
	front.main.free()
	front.queue_free()
	await frames(2)

# ------------------------------------------------------------------ partidas de las versiones 1 a 12
## guardado_vN.dat se generó ejecutando el juego de cada versión. La 1 no tenía archivo por mundo: va en línea.
func old_versions() -> void:
	print("— versiones anteriores")
	var v1 := SaveStore.migrate({"version": 1, "seed": 7, "radius": 62500.0, "time": 5.0, "diffs": {}, "inv": {"Ana": {"madera": 9, "piedra": 2}}})
	check(v1.get("version") == SaveStore.VERSION and v1["seed"] == 7 and v1["time"] == 5.0
		and Inv.count(v1["players"]["Ana"]["inv"], "tronco") == 9 and Inv.count(v1["players"]["Ana"]["inv"], "piedra") == 2, "v1")
	for v in range(2, 13):
		var src := "res://tests/fixtures/guardado_v%d.dat" % v
		var f := FileAccess.open(src, FileAccess.READ)
		var raw: Dictionary = f.get_var()
		f.close()
		var nm := "Version %d" % v
		DirAccess.make_dir_recursive_absolute(SaveStore.dir_of(nm))
		put(SaveStore.dir_of(nm) + "/mundo.dat", bytes_of(src))
		var d := SaveStore.load_world(nm)
		var lost: Array = []
		for k in raw:
			# la 2 convierte inventario, objetos caídos y edificios: se comparan aparte
			if k != "version" and not (v == 2 and k in ["players", "drops", "diffs"]) and d.get(k) != raw[k]:
				lost.append(k)
		var inv: Dictionary = d["players"]["Ana"]["inv"]
		var wood := "madera" if v == 2 else "tronco"
		var same_inv: bool = Inv.count(inv, "piedra") > 0 and Inv.count(inv, "bayas") > 0 and Inv.count(inv, "tronco") > 0
		if v == 2:
			same_inv = Inv.count(inv, "tronco") == int(raw["players"]["Ana"]["inv"][wood]) and Inv.count(inv, "piedra") == int(raw["players"]["Ana"]["inv"]["piedra"])
		var blds := func(dd: Dictionary) -> int:
			var n := 0
			for cc in dd["diffs"]:
				n += dd["diffs"][cc].get("bld", {}).size()
			return n
		check(int(raw["version"]) == v and int(d.get("version", 0)) == SaveStore.VERSION and lost.is_empty() and same_inv
			and blds.call(d) == blds.call(raw) and blds.call(raw) > 0 and d["drops"].size() == raw["drops"].size(), "v%d carga sin perder datos %s" % [v, lost])
		# se juega, se guarda y sigue todo
		var m := make_main()
		await process_frame
		m.start_solo(1, 300.0, "Ana", Color.RED, nm)
		await frames(5)
		m.save_game()
		var again := SaveStore.load_world(nm)
		check(again["seed"] == raw["seed"] and blds.call(again) == blds.call(raw)
			and Inv.count(again["players"]["Ana"]["inv"], "tronco") == Inv.count(inv, "tronco"), "v%d se juega y se vuelve a guardar" % v)
		m.back_to_menu()
		m.queue_free()
		await frames(2)
