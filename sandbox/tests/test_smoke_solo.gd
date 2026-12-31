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

func wait_anim(p: Player, n: String, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	await physics_frame
	await physics_frame
	while (p.anim != n or (n == "idle" and not p.st.grounded)) and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await physics_frame
	return p.anim == n

func _initialize() -> void:
	World.new_gen = 2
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
	for i in 14:
		w.ask("srv_harvest", [tree["t"].x, tree["t"].y])
		await process_frame
	check(w.is_removed(tree["t"]), "el arbol se talo (diff del servidor)")
	check(not w.drops.is_empty(), "la madera cae al suelo")
	var t2 := Time.get_ticks_msec()
	while not w.drops.is_empty() and Time.get_ticks_msec() - t2 < 8000:
		var d: Dictionary = w.drops.values()[0]
		p.teleport(d["x"], d["z"])
		for i in 20:
			await process_frame
	check(Inv.count(w.my_inv, "tronco") >= 4, "troncos en el inventario: %d" % Inv.count(w.my_inv, "tronco"))
	# caminar unos frames
	p.injected_dir = Vector2(1, 0)
	var x0 := p.px
	for i in 30:
		await process_frame
	check(absf(p.px - x0) > 0.2 or absf(p.pz) > 0.0, "el jugador se mueve")
	# ---- animaciones: transiciones de la maquina de estados
	p.injected_dir = Vector2.ZERO
	p.teleport(0.5, 3.5)
	for i in 30:
		await physics_frame
	check(await wait_anim(p, "idle", 3.0), "en reposo: idle")
	p.injected["saltar"] = true
	check(await wait_anim(p, "jump_start", 1.0) and not p.st.grounded, "saltar: jump_start en el aire")
	check(await wait_anim(p, "fall", 2.0), "despues cae (fall)")
	check(await wait_anim(p, "land", 2.0) and p.st.grounded, "al tocar el suelo: land")
	p.injected.erase("saltar")
	check(await wait_anim(p, "idle", 2.0), "vuelve a idle")
	p.injected["rodar"] = true
	check(await wait_anim(p, "roll", 1.0), "voltereta")
	p.injected.erase("rodar")
	var r0 := Vector2(p.px, p.pz)
	check(await wait_anim(p, "idle", 2.0), "la voltereta termina")
	check(Vector2(p.px, p.pz).distance_to(r0) > 0.8, "la voltereta desplaza (%.2f m)" % Vector2(p.px, p.pz).distance_to(r0))
	p.request_attack()
	check(await wait_anim(p, "attack_slash1", 1.0), "primer tajo")
	for i in 12:
		await physics_frame
	p.request_attack()
	check(await wait_anim(p, "attack_slash2", 1.0), "combo: segundo tajo")
	check(await wait_anim(p, "idle", 2.0), "el combo termina")
	p.injected["atacar"] = true
	p.request_attack()
	check(await wait_anim(p, "attack_heavy", 2.0), "mantener atacar: golpe fuerte")
	p.injected.clear()
	check(await wait_anim(p, "idle", 2.0), "termina el golpe fuerte")
	p.injected["bloquear"] = true
	check(await wait_anim(p, "block", 1.0), "bloqueo")
	p.injected_dir = Vector2(1, 0)
	check(await wait_anim(p, "block_walk", 1.0), "bloqueo andando")
	p.injected = {"agacharse": true}
	check(await wait_anim(p, "crouch_walk", 1.0), "agachado andando")
	p.injected_dir = Vector2.ZERO
	check(await wait_anim(p, "crouch", 1.0), "agachado")
	p.injected.clear()
	# trepar un escalon de un nivel
	var ledge := Vector2(INF, INF)
	var probe := Movement.State.new()
	for k in 4000:
		var tx := int(cos(k * 0.7) * (10.0 + k * 0.05))
		var tz := int(sin(k * 0.7) * (10.0 + k * 0.05))
		Movement.place(w.wg, probe, tx + 0.5, tz + 0.6)
		if w.wg.level(tx, tz - 1) == w.wg.level(tx, tz) + 1 and not Movement.ledge_ahead(w.wg, probe, Vector2(0, -1)).is_empty():
			ledge = Vector2(tx + 0.5, tz + 0.6)
			break
	check(ledge.x != INF, "hay un escalon de un nivel")
	p.teleport(ledge.x, ledge.y)
	check(await wait_anim(p, "idle", 3.0), "de pie ante el escalon")
	var y0 := p.py
	p.facing = PI
	p.injected["saltar"] = true
	check(await wait_anim(p, "climb_ledge", 1.0), "saltar contra la terraza: trepar")
	p.injected.clear()
	check(await wait_anim(p, "idle", 3.0) and p.py > y0 + 0.6, "acaba arriba (+%.2f m)" % (p.py - y0))
	# caida grande: dano y animacion
	p.teleport(0.5, 3.5)
	await wait_anim(p, "idle", 3.0)
	p.st.y += 6.0
	p.st.apex = p.st.y
	p.st.grounded = false
	check(await wait_anim(p, "hurt_front", 3.0) and p.hp < 100.0, "la caida hiere (%.0f)" % p.hp)
	await wait_anim(p, "idle", 2.0)
	p.st.y += 12.0
	p.st.apex = p.st.y
	p.st.grounded = false
	var died := [false]
	p.died.connect(func(): died[0] = true)
	check(await wait_anim(p, "death", 3.0), "caida mortal: death")
	var t1 := Time.get_ticks_msec()
	while (not died[0] or p.hp < 100.0) and Time.get_ticks_msec() - t1 < 5000:
		await process_frame
	check(died[0] and p.hp == 100.0 and p.action == "", "reaparece tras la animacion")
	# recoger con la herramienta equipada: la peticion sale en el impacto
	p.equip("main_hand", "axe")
	p.teleport(tree["t"].x + 0.5, tree["t"].y + 2.0)
	var other := {}
	for r in range(6, 150):
		for k in 180:
			var pr3 := w.wg.prop_at(int(r * cos(k * PI / 90.0)), int(r * sin(k * PI / 90.0)))
			if other.is_empty() and not pr3.is_empty() and pr3["kind"] == "tree" and not w.is_removed(pr3["t"]):
				other = pr3
	p.teleport(other["t"].x + 0.5, other["t"].y + 1.5)
	for i in 30:
		await physics_frame
	await wait_anim(p, "idle", 3.0)
	check(p.request_gather({"tile": other["t"], "kind": "tree", "type": "prop"}) and p.anim == "use_axe", "talar con hacha: use_axe")
	t1 = Time.get_ticks_msec()
	while w.get_hits(other["t"]) == 0 and Time.get_ticks_msec() - t1 < 3000:
		await process_frame
	check(w.get_hits(other["t"]) > 0, "el golpe llega al servidor en el fotograma de impacto")
	# composicion por capas
	check(p.actor.layered and p.equipped("main_hand") == "axe" and p.actor.loadout == p.loadout, "el equipo se compone en el actor")
	var a1 := CharLayers.compose(p.info, p.loadout, "walk")
	var a2 := CharLayers.compose(p.info, CharLayers.encode({"main_hand": "sword", "back": "cape"}), "walk")
	check(a1.get_data() != a2.get_data(), "cambiar el equipo cambia la imagen")
	var big := 0
	for f in DirAccess.get_files_at("res://pack/characters/" + p.info["id"]):
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://pack/characters/%s/%s" % [p.info["id"], f]))
		big = maxi(big, maxi(img.get_width(), img.get_height()))
	check(big <= 4096, "ninguna hoja pasa de 4096 px (max %d)" % big)
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	for i in 3:
		await process_frame
	quit(fails)
