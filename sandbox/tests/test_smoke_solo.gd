# © 2026 Byleem Codex.
# Prueba de humo del modo solo (sin cabeza):  godot --headless --path . -s tests/test_smoke_solo.gd
extends SceneTree

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func _initialize() -> void:
	_run()

func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 62500.0, "Prueba", Color.RED)
	for i in 5:
		await process_frame
	check(main.local_player != null, "el jugador local existe")
	var w: World = main.world
	# esperar a que lleguen chunks generados en hilos
	var t0 := Time.get_ticks_msec()
	while w.chunks.size() < 20 and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	check(w.chunks.size() >= 20, "streaming de chunks (%d cargados)" % w.chunks.size())
	var p: Player = main.local_player
	# buscar un arbol cercano y recolectarlo
	var tree := {}
	for r in range(6, 120):
		for k in 360:
			var a := k * PI / 180.0
			var tx := int(r * cos(a))
			var tz := int(r * sin(a))
			var pr := w.wg.prop_at(tx, tz)
			if not pr.is_empty() and pr["kind"] == "tree":
				tree = pr
				break
		if not tree.is_empty():
			break
	check(not tree.is_empty(), "hay arboles cerca del inicio")
	w.hit_cooldown = 0.0
	p.teleport(tree["t"].x + 0.5, tree["t"].y + 2.0)
	for i in 3:
		await process_frame
	for i in 6:
		w.ask("srv_harvest", [tree["t"].x, tree["t"].y])
		await process_frame
	check(w.is_removed(tree["t"]), "el arbol se talo (diff del servidor)")
	check(int(w.my_inv.get("madera", 0)) >= 4, "madera en el inventario: %d" % int(w.my_inv.get("madera", 0)))
	# caminar unos frames
	p.injected_dir = Vector2(1, 0)
	var x0 := p.px
	for i in 30:
		await process_frame
	check(absf(p.px - x0) > 0.2 or absf(p.pz) > 0.0, "el jugador se mueve")
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	for i in 3:
		await process_frame
	quit(fails)
