# © 2026 Byleem Codex.
# Fauna de estación: oso pardo (bosque profundo, aviso de pie, hibernación, botín), lobos en invierno y aves migratorias.
#   godot --headless --path . -s tests/test_fauna.gd
extends "res://tests/test_ia.gd"

const Aves := preload("res://scripts/enemies/aves.gd")
const FAUNA_PORT := 17804

func season(s: int) -> void:
	w.sky.forced_season = s

func _run() -> void:
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	SaveStore.root = "user://pruebas_fauna_%d" % Time.get_ticks_usec()
	seed(7)
	srv.host_game(FAUNA_PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Fauna")
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", FAUNA_PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	d = w.enemies
	d.auto_spawn = false
	d.struck.connect(func(id, peer, warned, dmg): hits.append([id, peer, warned, dmg]))
	p = w.players_root.get_node("1")
	c = find_flat()
	clear_zone()
	w.sky.forced_state = "despejado"
	season(0)

	sheets_and_data()
	await bear_spawn()
	await bear_behaviour()
	await bear_loot_and_net()
	await winter_wolves()
	await birds()

	print("fallos: ", fails)
	srv._stop_net()
	cli._stop_net()
	quit(1 if fails > 0 else 0)

func sheets_and_data() -> void:
	print("— hojas y datos")
	var info := EnemySheets.info("oso")
	var anims: Dictionary = EnemySheets.species("oso")["animaciones"]
	check(info["anims"].has_all(["reposo", "andar", "correr", "atacar", "herido", "morir"]) and int(info["views"]) == 8, "oso: 6 animaciones en 8 direcciones")
	check(info["tex"].get_width() <= 4096 and info["tex"].get_height() <= 4096, "la textura del oso cabe en 4096 (%d x %d)" % [info["tex"].get_width(), info["tex"].get_height()])
	var a: Dictionary = anims["atacar"]
	var standing := 0.0
	for ev in a["eventos"]:
		if ev["nombre"] == "de_pie":
			standing = float(a["aviso_s"]) - float(ev["t_s"])
	check(standing >= 0.8, "avisa de pie %.1f s antes de lanzarse" % standing)
	check(info["top_aviso_m"] > info["top_m"] + 0.5, "de pie es bastante más alto (%.1f y %.1f m)" % [info["top_m"], info["top_aviso_m"]])
	var s := EnemyDirector.species("oso")
	var ok: bool = s["hiberna"] and int(s["desde_dia"]) >= 2 and int(s["cupo_global"]) == 1 and float(s["prob"]) < 0.2
	for b in s["botin"]:
		ok = ok and b["id"] in ["piel", "carne_cruda"]
	check(ok and s["botin"].size() == 2, "raro, hiberna y suelta piel y carne cruda")
	check(EnemyDirector.cfg("muerto_s") >= float(anims["morir"]["fotogramas"]) / float(anims["morir"]["fps"]) + 0.3, "la muerte se ve entera")

## Un punto a más de 40 m de la zona de pruebas donde `ok` se cumple.
func search_spot(ok: Callable) -> Vector2:
	for r in range(40, 4000, 11):
		for k in 48:
			var q := c + Vector2.from_angle(k * TAU / 48.0) * r
			if ok.call(q):
				return q
	return Vector2.INF

func bear_spawn() -> void:
	print("— dónde y cuándo aparece el oso")
	reset(3)
	await put(c)
	var deep := search_spot(func(q): return d.can_spawn_at("oso", q) == "")
	check(deep != Vector2.INF and d.deep_forest(deep, 14.0), "sale en el bosque profundo")
	var open := search_spot(func(q): return not d.deep_forest(q, 14.0) and d.can_spawn_at("oso", q) == "bosque")
	check(open != Vector2.INF, "fuera del bosque profundo no")
	d.lit_fn = func(_q): return true
	check(d.can_spawn_at("oso", deep) == "luz", "no sale dentro de una luz")
	d.lit_fn = Callable()
	season(3)
	check(d.can_spawn_at("oso", deep) == "hiberna", "en invierno hiberna")
	season(2)
	check(d.can_spawn_at("oso", deep) == "", "en otoño aún anda despierto")
	season(0)
	set_time(1, 12.0)
	check(d.can_spawn_at("oso", deep) == "primera_noche", "nada de osos el primer día")
	set_time(2, 12.0)
	check(d.can_spawn_at("oso", deep) == "dia_temprano", "ni el segundo")
	set_time(3, 12.0)
	w.difficulty = "tranquila"
	check(d.can_spawn_at("oso", deep) == "dificultad", "en tranquila no sale")
	w.difficulty = "normal"
	d.spawn("oso", deep)
	check(d.can_spawn_at("oso", deep + Vector2(3, 0)) != "", "nunca hay dos osos")
	# hibernar quita al que quede lejos
	d.frozen = true
	season(3)
	d._despawn([p])
	check(d.list.is_empty(), "al llegar el invierno, el oso que no se ve se va a dormir")
	season(0)
	d.frozen = false
	# raro: muchas tandas en pleno bosque
	srv.local_player.teleport(deep.x, deep.y)
	await wait_secs(0.3)
	var born := 0
	d._next_ok.clear()
	for i in 400:
		d.try_spawn()
		for id in d.list.keys():
			if d.list[id].kind == "oso":
				born += 1
			d.remove(id)
	check(born <= 1, "tras salir uno, pasa un buen rato hasta el siguiente (%d en 400 tandas seguidas)" % born)
	d._next_ok.clear()

func bear_behaviour() -> void:
	print("— conducta del oso")
	reset(3)
	await put(c)
	var e := foe("oso", c + Vector2(6, 0), c)
	check(await wait_until(func(): return e.state == "alert", 2.0), "al entrar en su territorio primero avisa")
	await wait_secs(1.0)
	check(e.state == "alert" and hits.is_empty(), "y da tiempo a irse")
	srv.local_player.teleport(c.x - 10.0, c.y)
	check(await wait_until(func(): return e.state in ["idle", "patrol"], 2.0) and hits.is_empty(), "si te vas, no te sigue (%s)" % e.state)

	reset(3)
	await put(c)
	e = foe("oso", c + Vector2(2.0, 0), c)
	check(await wait_until(func(): return e.state == "windup", 4.0), "si te quedas, se pone de pie")
	var t0 := Time.get_ticks_msec()
	await wait_secs(0.4)
	check(e.actor.anim == "atacar" and e.actor.fixed_frame >= 3 and e.mark.visible and e.mark.position.y > 2.4, "de pie, con el «!» por encima (fotograma %d)" % e.actor.fixed_frame)
	e.take_hit(5.0, 1, c)
	check(e.state == "windup", "un golpe no le corta el aviso")
	check(await wait_until(func(): return not hits.is_empty(), 3.0) and hits[0][2] >= 1.2 and Time.get_ticks_msec() - t0 >= 800, "avisa %.2f s y golpea" % (hits[0][2] if not hits.is_empty() else 0.0))
	await process_frame
	check(not hits.is_empty() and is_equal_approx(hits[0][3], 22.0) and e.actor.fixed_frame == 13, "quita 22 en el fotograma del zarpazo (%d)" % e.actor.fixed_frame)

	# apartarse durante el aviso
	reset(3)
	await put(c)
	e = foe("oso", c + Vector2(2.0, 0), c)
	await wait_until(func(): return e.state == "windup", 4.0)
	srv.local_player.teleport(c.x - 4.0, c.y)
	await wait_until(func(): return e.state == "attack", 3.0)
	await wait_secs(0.6)
	check(hits.is_empty(), "apartarse durante el aviso lo esquiva")

	# luz y fuego
	reset(3)
	await put(c)
	d.lit_fn = func(q: Vector2): return q.distance_to(c) < 5.0
	e = foe("oso", c + Vector2(8, 0), c)
	await wait_secs(3.0)
	check(hits.is_empty() and e.combat_pos().distance_to(c) >= 4.5, "no entra en la luz (%.1f m)" % e.combat_pos().distance_to(c))
	d.lit_fn = Callable()

	# con lobos alrededor, nunca más de 2 a la vez
	reset(3, 23.0)
	await put(c)
	var pack: Array = [foe("oso", c + Vector2(2.5, 0), c)]
	for i in 4:
		pack.append(foe("lobo", c + Vector2.from_angle(TAU * (i + 1) / 5.0) * 3.0, c))
	var worst := 0
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 6000:
		worst = maxi(worst, d.attackers())
		p.hp = 100.0
		srv.local_player.hp = 100.0
		srv.local_player.st.hp = 100.0
		await process_frame
	check(worst == 2, "oso y lobos: nunca más de 2 atacando (%d)" % worst)

func bear_loot_and_net() -> void:
	print("— botín y cliente")
	reset(3)
	await put(c + Vector2(0, -12))
	cli.local_player.teleport(c.x + 1.0, c.y - 12.0)
	await wait_secs(0.5)
	var cw: World = cli.world
	var e := foe("oso", c + Vector2(6, 0), c)
	d.frozen = true
	e.set_state("windup")
	check(await wait_until(func(): return cw.enemies.list.has(e.id) and cw.enemies.list[e.id].kind == "oso" and cw.enemies.list[e.id].state == "windup", 2.0), "el cliente ve al oso y su aviso")
	w.drops.clear()
	e.take_hit(500.0, 1, c)
	var got := {}
	for k in w.drops:
		var item: String = w.drops[k]["item"]
		got[item] = int(got.get(item, 0)) + int(w.drops[k]["n"])
	check(e.state == "dead" and int(got.get("piel", 0)) >= 3 and int(got.get("carne_cruda", 0)) >= 3 and got.size() == 2, "suelta piel y carne (%s)" % str(got))
	d.frozen = false
	check(await wait_until(func(): return d.list.is_empty() and cw.enemies.list.is_empty(), 3.0), "y el cuerpo desaparece en los dos")

func winter_wolves() -> void:
	print("— lobos en invierno")
	reset(3, 23.0)
	await put(c + Vector2(0, -40))
	var house := c
	w.rest.beds = {"Anfitrion": Vector2i(floori(house.x), floori(house.y))}
	var start := c + Vector2(30, 0)
	season(1)
	var summer := d.spawn("lobo", start)
	season(3)
	check(d.nearest_house(start).distance_to(house) < 1.0, "se sabe dónde está la casa")
	var h := start
	var lit := func(q: Vector2): return q.distance_to(house) < 14.0
	for i in 20:
		h = d.winter_home(h)
	check(h.distance_to(house) < 11.5 and h.distance_to(house) >= 9.5, "en invierno su sitio baja hasta unos 10 m de la casa (%.1f)" % h.distance_to(house))
	d.lit_fn = lit
	h = start
	for i in 20:
		h = d.winter_home(h)
	check(h.distance_to(house) >= 14.0, "sin entrar en la luz (%.1f m)" % h.distance_to(house))
	check(d.sheltered(house), "la casa iluminada queda fuera de su ronda")
	d.lit_fn = Callable()
	d.remove(summer.id)
	# en marcha: un lobo de invierno se acerca, uno de verano no
	var after := {}
	for s in [1, 3]:
		season(s)
		var e := d.spawn("lobo", start)
		e.yaw = PI / 2.0
		for i in 1200:
			e.wait_t = 0.0
			if e.state == "patrol" and e.t > 2.0:
				e.t = 10.0
			EnemyBrain.step(d, e, [], 0.05)
		after[s] = e.home.distance_to(house)
		d.remove(e.id)
	check(is_equal_approx(after[1], 30.0) and after[3] < 20.0, "en verano se queda (%.0f m); en invierno se arrima (%.0f m)" % [after[1], after[3]])
	# aparecer: nunca a menos de 25 m, ni en la luz ni en el hogar
	await put(c)
	season(3)
	var near := 0
	var total := 0
	var fair := true
	for i in 60:
		if d._spawn_group("lobo", c, 1):
			for id in d.list.keys():
				var q: Vector2 = d.list[id].combat_pos()
				total += 1
				near += 1 if q.distance_to(c) <= 33.0 else 0
				fair = fair and q.distance_to(c) >= 25.0
				d.remove(id)
	check(total > 20 and fair and near >= total * 0.6, "salen más cerca (%d de %d a menos de 33 m), ninguno a menos de 25" % [near, total])
	w.rest.beds = {}
	season(0)

func birds() -> void:
	print("— aves migratorias")
	check(Aves.mode_of(0, 0, 7) == "vuelven" and Aves.mode_of(0, 3, 7) == "estancia" and Aves.mode_of(1, 5, 7) == "estancia", "vuelven en primavera y se quedan")
	check(Aves.mode_of(2, 0, 7) == "se_van" and Aves.mode_of(2, 5, 7) == "" and Aves.mode_of(3, 2, 7) == "", "se van en otoño y en invierno no hay")
	var seen := {"estancia": 0, "vuelven": 0, "se_van": 0}
	var ok := true
	var heading := true
	for mode in seen:
		for i in 120:
			var list := Aves.birds_at(2024, i * 5.0, mode, c)
			ok = ok and list.size() <= Aves.POOL and list == Aves.birds_at(2024, i * 5.0, mode, c)
			seen[mode] += list.size()
			for b in list:
				if mode == "vuelven":
					heading = heading and cos(b["yaw"]) < -0.9
				elif mode == "se_van":
					heading = heading and cos(b["yaw"]) > 0.9
	check(ok, "deterministas y con tope")
	check(seen["estancia"] > 0 and heading, "vuelven al norte y se van al sur")
	check(Aves.birds_at(2024, 10.0, "", c).is_empty(), "sin estación de aves, nada")
	var node: Node3D = w.get_node("Birds")
	reset(2, 12.0)
	await put(c)
	season(0)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		node.current(c)
	var ms := (Time.get_ticks_usec() - t0) / 200000.0
	check(ms < 1.0, "coste bajo (%.2f ms por fotograma)" % ms)
	node.force_draw = true
	check(await wait_until(func(): w.game_time += 4.0; return not node.current(Vector2(w.focus_x, w.focus_z)).is_empty() and node.get_child_count() > 0, 8.0), "se dibujan en el mundo")
	set_time(2, 23.0)
	check(node.current(c).is_empty(), "de noche no vuelan")
	season(3)
	set_time(2, 12.0)
	check(node.current(c).is_empty(), "en invierno no hay")
	season(-1)
