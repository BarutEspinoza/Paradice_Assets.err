# © 2026 Byleem Codex.
# Enemigos: reglas de aparición, vista y oído, avisos, turnos de ataque, golpes, botín, dificultad y
# anfitrión + cliente.
#   godot --headless --path . -s tests/test_ia.gd
extends SceneTree

const PORT := 17796
var fails := 0
var srv: Node
var cli: Node
var w: World
var d: EnemyDirector
var p: Player          # el anfitrión, visto por el servidor
var c: Vector2         # centro de la zona de pruebas, despejada y llana
var hits: Array = []   # [id, peer, aviso, daño]

func check(ok: bool, msg: String) -> void:
	if ok:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func wait_secs(s: float) -> void:
	await wait_until(func(): return false, s)

func make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

## Pone la hora del día `day` (la noche pertenece al día en que empezó).
func set_time(day: int, h: float) -> void:
	w.clock.zero = w.game_time - (fposmod(h - Clock.DAWN, 24.0) + Clock.DAWN - Clock.START_H + 24.0 * (day - 1)) * 60.0

func reset(day: int = 2, h: float = 12.0) -> void:
	for id in d.list.keys():
		d.remove(id)
	d.frozen = false
	d.lit_fn = Callable()
	w.difficulty = "normal"
	set_time(day, h)
	for x in [srv.local_player, cli.local_player]:
		x.hp = 100.0
		x.st.hp = 100.0
		x.action = ""
	p.hp = 100.0
	d._hit_at.clear()
	d._calm.clear()
	d._dead.clear()
	hits.clear()

## El anfitrión se coloca en `at` mirando a `face`; el cliente, lejos.
func put(at: Vector2, face: float = 0.0) -> void:
	srv.local_player.teleport(at.x, at.y)
	srv.local_player.facing = face
	cli.local_player.teleport(c.x, c.y + 150.0)
	await wait_secs(0.4)

func foe(kind: String, at: Vector2, look: Vector2) -> Enemy:
	var e := d.spawn(kind, at)
	var v := look - at
	e.yaw = atan2(v.x, v.y)
	return e

func find_flat() -> Vector2:
	var wg := w.wg
	for r in range(60, 2000, 7):
		for k in 90:
			var t := Vector2i(int(r * cos(k * TAU / 90.0)), int(r * sin(k * TAU / 90.0)))
			var lv := wg.level(t.x, t.y)
			var ok := lv < 1000
			for dx in range(-10, 11):
				for dz in range(-10, 11):
					var q := t + Vector2i(dx, dz)
					if ok and (wg.level(q.x, q.y) != lv or wg.is_water_tile(q.x, q.y, lv) or wg.ramp_at(q.x, q.y, lv) != WorldGen.NONE_RAMP):
						ok = false
			if ok:
				return Vector2(t.x + 0.5, t.y + 0.5)
	return Vector2(60.5, 60.5)

## Quita los recursos de la zona (también en el cliente).
func clear_zone() -> void:
	for m in [srv, cli]:
		var world: World = m.world
		for dx in range(-14, 15):
			for dz in range(-14, 15):
				var t := Vector2i(floori(c.x) + dx, floori(c.y) + dz)
				world._d(world.chunk_of(t), true)["rm"][t] = world.game_time

func block(t: Vector2i, piece: String, h: int = 0) -> void:
	w.building.apply(Vector3i(t.x, h, t.y), {"p": piece, "m": "madera", "r": 0} if piece != "" else {})

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	SaveStore.root = "user://pruebas_ia_%d" % Time.get_ticks_usec()
	seed(7)
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "IA")
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	d = w.enemies
	d.auto_spawn = false
	d.struck.connect(func(id, peer, warned, dmg): hits.append([id, peer, warned, dmg]))
	p = w.players_root.get_node("1")
	c = find_flat()
	clear_zone()

	data_rules()
	await spawn_rules()
	await senses()
	await warning_and_damage()
	await boar()
	await turns()
	await difficulty_and_fire()
	await death_and_loot()
	await animations()
	await network()
	await life_cycle()

	print("fallos: ", fails)
	srv._stop_net()
	cli._stop_net()
	quit(1 if fails > 0 else 0)

func data_rules() -> void:
	print("— datos")
	var want := {"limo": [25, 6], "jabali": [55, 14], "lobo": [45, 11]}
	var ok := true
	for k in want:
		var s := EnemyDirector.species(k)
		ok = ok and int(s["vida"]) == want[k][0] and int(s["dano"]) == want[k][1] and float(s["aviso_s"]) >= 0.45
		for b in s["botin"]:
			ok = ok and Economy.name_of(b["id"]) != b["id"]
	check(ok, "vida y daño del plan, y todo avisa al menos 0,45 s")
	check(int(EnemyDirector.cfg("atacantes_max")) == 2 and EnemyDirector.cfg("aparece_min_m") >= 25.0, "2 atacantes como mucho; nada aparece a menos de 25 m")

func spawn_rules() -> void:
	print("— aparición")
	reset()
	await put(c)
	var far := c + Vector2(30, 0)
	var free := Vector2.ZERO
	for i in 200:
		var q := c + Vector2.from_angle(i * 0.37) * (28.0 + i % 12)
		if d.can_spawn_at("limo", q) == "" and d.can_spawn_at("jabali", q) == "":
			free = q
			break
	check(free != Vector2.ZERO, "hay sitio válido para aparecer")
	check(d.can_spawn_at("limo", c + Vector2(20, 0)) == "cerca_jugador" and d.can_spawn_at("limo", c + Vector2(24.5, 0)) == "cerca_jugador", "nada aparece a menos de 25 m de un jugador")
	d.lit_fn = func(_q): return true
	check(d.can_spawn_at("limo", free) == "luz", "ningún enemigo aparece dentro de una luz")
	d.lit_fn = Callable()
	# hogar: cuarto de 3 x 3 con suelo, tejado, muros y puerta
	var o := Vector2i(floori(c.x) + 28, floori(c.y))
	for x in 5:
		for z in 5:
			var t := o + Vector2i(x, z)
			if x == 0 or z == 0 or x == 4 or z == 4:
				block(t, "puerta" if x == 2 and z == 4 else "muro")
			else:
				block(t, "suelo", -1)
				block(t, "tejado", 3)
	var inside := Vector2(o.x + 2.5, o.y + 2.5)
	check(not w.building.room_at(Vector2i(o.x + 2, o.y + 2)).is_empty() and d.can_spawn_at("limo", inside) == "hogar", "ningún enemigo aparece dentro de un hogar")
	for x in 5:
		for z in 5:
			for h in [-1, 0, 3]:
				block(o + Vector2i(x, z), "", h)
	check(d.can_spawn_at("lobo", free) == "hora" and d.can_spawn_at("limo", free) == "", "de día no hay lobos; el limo sale a cualquier hora")
	set_time(2, 23.0)
	check(d.can_spawn_at("lobo", free) == "" and d.can_spawn_at("jabali", free) == "hora", "desde la segunda noche salen lobos; el jabalí es de día")
	set_time(1, 23.0)
	check(w.clock.day() == 1 and d.can_spawn_at("lobo", free) == "primera_noche" and d.can_spawn_at("jabali", free) == "primera_noche" and d.can_spawn_at("limo", free) == "", "la primera noche solo hay limos")
	check(d.can_spawn_at("limo", Vector2(5, 5)) in ["inicio", "cerca_jugador"], "no salen limos en el inicio")
	# muchas tandas: se respeta todo lo anterior
	for i in 40:
		d.try_spawn()
	var good := true
	var per_host := 0
	for id in d.list:
		var e: Enemy = d.list[id]
		good = good and e.kind == "limo"
		for q in w.players_root.get_children():
			good = good and e.combat_pos().distance_to(Vector2(q.px, q.pz)) >= 25.0
		if e.combat_pos().distance_to(c) < 70.0:
			per_host += 1
	check(good and d.list.size() > 0 and d.list.size() <= 4 and per_host <= 2, "primera noche: %d limos, máximo 2 por jugador, ninguno a menos de 25 m" % d.list.size())
	reset(3, 23.0)
	for i in 60:
		d.try_spawn()
	var total := int(EnemyDirector.cfg("cupo_global"))
	var wolves := 0
	for id in d.list:
		wolves += 1 if d.list[id].kind == "lobo" else 0
	check(d.list.size() > 0 and d.list.size() <= total and wolves >= 2, "cupo global respetado (%d de %d), con manada de %d lobos" % [d.list.size(), total, wolves])
	reset()
	d.age = 0.0
	d.auto_spawn = true
	d._spawn_t = EnemyDirector.cfg("aparece_cada_s")
	await wait_secs(0.2)
	check(d.list.is_empty(), "al abrir el mundo hay un rato de gracia")
	d.age = EnemyDirector.cfg("gracia_s")
	d._spawn_t = EnemyDirector.cfg("aparece_cada_s")
	check(await wait_until(func(): return not d.list.is_empty(), 2.0), "después aparecen solos")
	d.auto_spawn = false

func senses() -> void:
	print("— vista, oído y memoria")
	reset()
	await put(c)
	var e := foe("lobo", c + Vector2(6, 0), c)
	d.frozen = true
	check(d.sees(e, p), "ve delante, en su cono")
	e.yaw += PI
	check(not d.sees(e, p), "no ve a su espalda")
	e.yaw -= PI
	var wall := Vector2i(floori(c.x) + 3, floori(c.y))
	for z in range(-2, 3):
		block(wall + Vector2i(0, z), "muro")
	check(not d.sees(e, p), "no ven a través de muros")
	for z in range(-2, 3):
		block(wall + Vector2i(0, z), "muro" if z != 0 else "puerta")
	check(not d.sees(e, p), "no ven a través de puertas cerradas")
	w.building.apply(Vector3i(wall.x, 0, wall.y), {"p": "puerta", "m": "madera", "r": 0, "o": true})
	check(d.sees(e, p), "por la puerta abierta sí")
	for z in range(-2, 3):
		block(wall + Vector2i(0, z), "")
	# un árbol del mundo
	var tree := {}
	for r in range(20, 120):
		for k in 90:
			var t := Vector2i(floori(c.x + r * cos(k * TAU / 90.0)), floori(c.y + r * sin(k * TAU / 90.0)))
			var pr := w.prop_present(t)
			if tree.is_empty() and not pr.is_empty() and pr["kind"] == "tree":
				tree = pr
	var tp := World.prop_pos(tree)
	check(not d.line_clear(tp + Vector2(-1.5, 0), tp + Vector2(1.5, 0)), "no ven a través de los árboles")
	d.frozen = false

	# perseguir, perder de vista, buscar y volver
	reset()
	e = foe("lobo", c + Vector2(8, 0), c)
	check(await wait_until(func(): return e.state == "chase" or e.state == "windup", 2.0), "al verte sospecha y te persigue (%s)" % e.state)
	for z in range(-8, 9):
		for h in 3:
			block(Vector2i(floori(c.x) + 2, floori(c.y) + z), "muro", h)
	srv.local_player.teleport(c.x - 3.0, c.y)
	e.st.x = c.x + 7.0
	e.set_state("chase")
	check(await wait_until(func(): return e.state == "search", 6.0), "al perderte de vista tras un muro, busca (%s)" % e.state)
	check(e.last_pos.x > c.x - 1.0, "solo sabe dónde te vio por última vez")
	check(await wait_until(func(): return e.state in ["return", "idle", "patrol"], 14.0), "y al rato vuelve a lo suyo (%s)" % e.state)
	check(hits.is_empty(), "sin golpes a través del muro")
	for z in range(-8, 9):
		for h in 3:
			block(Vector2i(floori(c.x) + 2, floori(c.y) + z), "", h)

	# oído
	reset()
	await put(c)
	e = foe("lobo", c + Vector2(6, 0), c + Vector2(20, 0))
	d.frozen = true
	p.moving = false
	p.anim = "idle"
	check(not d.hears(e, p), "quieto no se te oye")
	p.anim = "use_axe"
	check(d.hears(e, p) and not d.sees(e, p), "talar a su espalda se oye")
	p.anim = "crouch_walk"
	p.moving = true
	check(not d.hears(e, p), "agachado no se te oye a 6 m")
	p.anim = "idle"
	p.moving = false
	d.frozen = false

func warning_and_damage() -> void:
	print("— aviso y daño")
	for kind in ["limo", "lobo"]:
		reset(2, 23.0 if kind == "lobo" else 12.0)
		await put(c)
		var e := foe(kind, c + Vector2(2.5, 0), c)
		var t0 := -1
		var t1 := -1
		var from := Time.get_ticks_msec()
		while Time.get_ticks_msec() - from < 8000 and t1 < 0:
			if t0 < 0 and e.state == "windup":
				t0 = Time.get_ticks_msec()
			if not hits.is_empty():
				t1 = Time.get_ticks_msec()
			await process_frame
		var dmg := float(EnemyDirector.species(kind)["dano"])
		check(not hits.is_empty() and hits[0][2] >= 0.45 and t0 > 0 and t1 - t0 >= 450, "%s: avisa %.2f s antes de golpear" % [kind, (t1 - t0) / 1000.0])
		check(not hits.is_empty() and is_equal_approx(hits[0][3], dmg) and await wait_until(func(): return srv.local_player.hp <= 100.0 - dmg + 0.1, 2.0), "%s: el jugador pierde %d de vida (%.0f)" % [kind, dmg, srv.local_player.hp])
	# limo pasivo mientras no te acercas
	reset()
	await put(c)
	var limo := foe("limo", c + Vector2(6, 0), c)
	limo.home = limo.combat_pos()
	await wait_secs(1.5)
	check(limo.state in ["idle", "patrol"] and hits.is_empty(), "el limo es pasivo hasta que te acercas (%s)" % limo.state)

func animations() -> void:
	print("— animaciones")
	reset()
	await put(c + Vector2(0, -12))
	d.frozen = true
	var names := {"limo": ["saltar", "saltar"], "jabali": ["andar", "correr"], "lobo": ["andar", "correr"]}
	for kind in names:
		var info := EnemySheets.info(kind)
		var anims: Dictionary = EnemySheets.species(kind)["animaciones"]
		var good: bool = info["tex"] != null and int(info["views"]) == 8 and info["anims"].size() == anims.size()
		for n in anims:
			good = good and FileAccess.file_exists(EnemySheets.DIR + anims[n]["hoja"])
			good = good and int(info["anims"][n]["row"]) + 8 <= int(info["tex"].get_height() / info["frame_h"])
		check(good and info["anims"].has_all(["reposo", "atacar", "herido", "morir"] + names[kind]), "%s: las hojas cargan (%d animaciones)" % [kind, anims.size()])

		var e := d.spawn(kind, c + Vector2(4, 0))
		var want := {"idle": "reposo", "alert": "reposo", "windup": "atacar", "attack": "atacar", "hurt": "herido", "dead": "morir"}
		var wrong := ""
		for st in want:
			e.state = st
			e.moving = false
			if e.pick_anim() != want[st]:
				wrong += " " + st
		for st in ["patrol", "chase", "search", "return", "flee"]:
			e.state = st
			e.moving = true
			e.vel = 1.2
			if e.pick_anim() != names[kind][0]:
				wrong += " " + st
			e.vel = float(EnemyDirector.species(kind)["vel"])
			if e.pick_anim() != names[kind][1]:
				wrong += " " + st + "(rápido)"
		check(wrong == "", "%s: cada estado y velocidad elige su animación%s" % [kind, wrong])
		var a: Dictionary = anims["atacar"]
		check(EnemySheets.warn_s(kind) >= 0.45 and float(EnemyDirector.species(kind)["aviso_s"]) >= EnemySheets.warn_s(kind) - 0.001,
				"%s: aviso dibujado %.2f s, sin acortar el de los datos" % [kind, EnemySheets.warn_s(kind)])
		check(EnemyDirector.cfg("muerto_s") >= float(anims["morir"]["fotogramas"]) / float(anims["morir"]["fps"]) + 0.3
				and EnemyDirector.cfg("herido_s") >= float(anims["herido"]["fotogramas"]) / float(anims["herido"]["fps"]),
				"%s: la muerte y el golpe recibido se ven enteros" % kind)
		d.remove(e.id)

		# un ataque de verdad: el daño cae con el fotograma de impacto a la vista
		reset(2, 23.0 if kind == "lobo" else 12.0)
		await put(c)
		e = foe(kind, c + Vector2(5.0 if kind == "jabali" else 1.5, 0), c)
		e.provoked = true
		e.target = 1
		e.seen_at = d.age
		e.last_pos = c
		e.set_state("chase")
		var at_hit: Array = []
		var grab := func(_id, _peer, warned, _dmg): at_hit.append([e.t, warned])
		d.struck.connect(grab)
		await wait_until(func(): return not at_hit.is_empty(), 6.0)
		await process_frame
		var impact := int(float(a["impacto_s"]) * float(a["fps"]) + 0.001)
		var frame := e.actor.fixed_frame
		check(not at_hit.is_empty() and at_hit[0][1] >= maxf(0.45, EnemySheets.warn_s(kind)) - 0.001 and e.actor.anim == "atacar" and frame == impact,
				"%s: golpea en el fotograma %d (%d) tras %.2f s de aviso" % [kind, impact, frame, at_hit[0][1] if not at_hit.is_empty() else 0.0])
		if kind != "jabali":
			var delay := EnemySheets.hit_delay_s(kind)
			check(not at_hit.is_empty() and at_hit[0][0] >= delay - 0.001 and at_hit[0][0] < delay + 1.0 / float(a["fps"]),
					"%s: el golpe llega %.2f s después de lanzarse" % [kind, at_hit[0][0] if not at_hit.is_empty() else -1.0])
		d.struck.disconnect(grab)
		d.frozen = true
	d.frozen = false

func boar() -> void:
	print("— jabalí")
	reset()
	await put(c)
	var e := foe("jabali", c + Vector2(5, 0), c)
	d.frozen = false
	check(await wait_until(func(): return e.state == "alert", 2.0), "el jabalí primero advierte")
	await wait_secs(0.8)
	check(e.state == "alert" and hits.is_empty(), "y aún no ataca")
	check(await wait_until(func(): return e.state == "windup", 4.0), "si no te vas, prepara la embestida")
	var line := e.aim
	var from := e.combat_pos()
	check(await wait_until(func(): return e.state == "attack", 2.0), "embiste")
	check(await wait_until(func(): return not hits.is_empty(), 2.0) and hits[0][2] >= 0.45 and is_equal_approx(hits[0][3], 14.0), "la embestida quita 14 y avisó antes")
	await wait_until(func(): return e.state != "attack", 3.0)
	var moved := e.combat_pos() - from
	check(moved.length() > 4.0 and absf(moved.normalized().cross(line)) < 0.15, "en línea recta (%.1f m)" % moved.length())
	# apartarse la esquiva
	reset()
	await put(c)
	e = foe("jabali", c + Vector2(5, 0), c)
	e.provoked = true
	e.target = 1
	e.seen_at = d.age
	e.last_pos = c
	e.set_state("chase")
	await wait_until(func(): return e.state == "windup", 3.0)
	srv.local_player.teleport(c.x, c.y + 3.0)
	await wait_until(func(): return e.state == "attack", 2.0)
	await wait_secs(1.2)
	check(hits.is_empty(), "apartarse durante el aviso esquiva la embestida")

func turns() -> void:
	print("— turnos de ataque")
	reset(2, 23.0)
	await put(c)
	var pack: Array = []
	for i in 6:
		var at := c + Vector2.from_angle(TAU * i / 6.0) * 3.0
		pack.append(foe("lobo", at, c))
	var worst := 0
	var waves := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 9000:
		var n := 0
		for e in pack:
			if e.state in ["windup", "attack"]:
				n += 1
				waves[e.id] = true
		worst = maxi(worst, n)
		p.hp = 100.0
		srv.local_player.hp = 100.0
		srv.local_player.st.hp = 100.0
		await process_frame
	check(worst == 2, "nunca atacan más de 2 a la vez (máximo visto: %d)" % worst)
	var warned := true
	for h in hits:
		warned = warned and h[2] >= 0.45
	check(hits.size() >= 3 and warned, "%d golpes, todos avisados; atacaron %d lobos distintos" % [hits.size(), waves.size()])

func difficulty_and_fire() -> void:
	print("— dificultad y fuego")
	reset(2, 23.0)
	await put(c)
	w.difficulty = "tranquila"
	var e := foe("jabali", c + Vector2(2.0, 0), c)
	foe("limo", c + Vector2(-2.0, 0), c)
	await wait_secs(3.0)
	check(hits.is_empty() and d.attackers() == 0, "en tranquila nadie ataca")
	e.take_hit(5.0, 1, c)
	await wait_secs(2.0)
	check(hits.is_empty() and e.combat_pos().distance_to(c) > 3.0, "y si le pegas, huye")
	check(d.can_spawn_at("lobo", c + Vector2(30, 0)) == "dificultad", "en tranquila no salen lobos")
	reset()
	await put(c)
	w.difficulty = "dura"
	foe("limo", c + Vector2(2.0, 0), c)
	check(await wait_until(func(): return not hits.is_empty(), 6.0) and is_equal_approx(hits[0][3], 7.8), "en dura el limo quita 7,8")
	reset(2, 23.0)
	await put(c)
	d.lit_fn = func(q: Vector2): return q.distance_to(c) < 5.0
	e = foe("lobo", c + Vector2(8, 0), c)
	await wait_secs(4.0)
	check(hits.is_empty() and e.combat_pos().distance_to(c) >= 4.5, "el lobo no entra en la luz (%.1f m)" % e.combat_pos().distance_to(c))
	d.lit_fn = Callable()
	var t := Vector2i(floori(c.x) + 3, floori(c.y))
	w._d(w.chunk_of(t), true)["bld"][t] = {"type": "fogata", "owner": 1, "level": 1}
	check(await wait_until(func(): return e.state == "flee" or e.combat_pos().distance_to(Vector2(t.x + 0.5, t.y + 0.5)) > 3.0, 3.0), "huye del fuego")
	e.st.x = t.x - 1.0
	check(await wait_until(func(): return e.state == "flee", 1.0), "a menos de 3 m de una fogata sale huyendo")
	w._d(w.chunk_of(t), true)["bld"].erase(t)

func death_and_loot() -> void:
	print("— muerte y botín")
	for who in ["anfitrión", "cliente"]:
		reset()
		await put(c)
		var m: Node = srv if who == "anfitrión" else cli
		var id: int = m.local_player.peer_id
		var at := c + Vector2(0, -12) if who == "anfitrión" else c + Vector2(0, 12)
		if who == "cliente":
			srv.local_player.teleport(c.x - 100.0, c.y)
		m.local_player.teleport(at.x, at.y)
		m.local_player.facing = 0.0
		await wait_secs(1.0)
		var inv := Inv.norm(w.inv.get_or_add(id, {}))
		inv["s"].fill(null)
		inv["s"][0] = {"id": "espada_hierro", "n": 1, "d": 50}
		inv["sel"] = 0
		w.send_inv(id)
		await wait_secs(0.3)
		w.drops.clear()
		var e := d.spawn("limo", at + Vector2(0, 1.2))
		d.frozen = true
		var eid := e.id
		m.local_player.request_attack()
		check(await wait_until(func(): return e.state == "dead", 3.0), "%s: su golpe mata al limo" % who)
		check(not e.is_in_group(CombatNet.TARGETS), "%s: el muerto ya no recibe golpes" % who)
		var got := 0
		for k in w.drops:
			if w.drops[k]["item"] == "gelatina":
				got += int(w.drops[k]["n"])
		got += Inv.count(w.inv[id], "gelatina")
		check(got >= 1, "%s: suelta gelatina (%d)" % [who, got])
		d.frozen = false
		check(await wait_until(func(): return not d.list.has(eid), 3.0), "%s: el cuerpo desaparece" % who)

func network() -> void:
	print("— anfitrión y cliente")
	reset(2, 23.0)
	await put(c)
	cli.local_player.teleport(c.x + 1.0, c.y + 1.0)
	await wait_secs(0.5)
	var cw: World = cli.world
	var a := foe("lobo", c + Vector2(7, 2), c)
	var b := foe("jabali", c + Vector2(-9, 0), c + Vector2(-20, 0))
	d.frozen = true
	a.set_state("windup")
	a.take_hit(5.0, 1, c)
	a.set_state("windup")
	var same := func() -> bool:
		if cw.enemies.list.size() != d.list.size():
			return false
		for id in d.list:
			if not cw.enemies.list.has(id):
				return false
			var x: Enemy = d.list[id]
			var y: Enemy = cw.enemies.list[id]
			if x.kind != y.kind or x.state != y.state or x.combat_pos().distance_to(y.combat_pos()) > 0.01 or not is_equal_approx(x.hp, y.hp):
				return false
		return true
	check(await wait_until(same, 2.0), "el cliente ve los mismos enemigos, en el mismo sitio y con el mismo estado")
	var ya: Enemy = cw.enemies.list.get(a.id)
	check(ya != null and ya.is_in_group("enemy") and not ya.is_in_group(CombatNet.TARGETS), "en el cliente son solo para ver")
	await wait_secs(0.3)
	check(ya != null and ya.mark.visible and ya.mark.text == "!" and ya.bar.visible and not b.bar.visible, "el cliente ve el aviso y la barra de vida del herido")
	cw._rebase(float(floori(c.x)), float(floori(c.y)))
	await wait_secs(0.3)
	check(ya != null and ya.position.distance_to(Vector3(ya.dx - cw.origin_x, ya.dy, ya.dz - cw.origin_z)) < 0.01 and absf(ya.position.x) < 10.0, "respeta el desplazamiento de origen")
	d.frozen = false
	check(await wait_until(func(): return ya != null and is_instance_valid(ya) and ya.combat_pos().distance_to(c + Vector2(7, 2)) > 1.0, 4.0), "en el cliente se mueven")
	# golpe a un cliente
	reset()
	await put(c + Vector2(0, -12))
	cli.local_player.teleport(c.x, c.y)
	await wait_secs(0.5)
	foe("limo", c + Vector2(2, 0), c)
	check(await wait_until(func(): return cli.local_player.hp < 100.0, 6.0) and hits[0][1] == cli.local_player.peer_id and hits[0][2] >= 0.45, "un enemigo también hiere al cliente, con aviso (%.0f)" % cli.local_player.hp)
	for id in d.list.keys():
		d.remove(id)
	check(await wait_until(func(): return cw.enemies.list.is_empty(), 2.0), "al quitarlos desaparecen en el cliente")

func life_cycle() -> void:
	print("— cerrar el mundo")
	reset()
	await put(c)
	d.spawn("limo", c + Vector2(8, 0))
	d.frozen = true
	w.apply_radius(w.radius)
	await wait_secs(0.2)
	check(d.list.is_empty(), "al recargar el mundo no quedan enemigos viejos")
