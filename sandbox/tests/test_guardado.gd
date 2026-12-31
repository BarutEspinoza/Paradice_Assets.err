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
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	m2.queue_free()
	await frames(3)
	quit(fails)
