# © 2026 Byleem Codex.
# Táctica de grupo (etapa 6): muro de escudos, muros que nadie atraviesa, sin fuego amigo, caídos y rescate,
# retirada y moral, golpes del jugador, réplica en el cliente y 14 contra 12 dentro del presupuesto.
#   godot --headless --path . -s tests/test_escuadron.gd
extends SceneTree

const PORT := 17818
const BUDGET_MS := 2.0        # IA en el anfitrión, media (PLAN_JUEGO, presupuestos)
const DT := 1.0 / 30.0
var fails := 0
var srv: Node
var cli: Node
var w: World
var sq: Squads
var c: Vector2i
var arrows: Array = []        # [from, to, distancia al aliado más cercano de quien dispara]

func check(ok: bool, msg: String) -> void:
	print("  ok   " if ok else "  FALLO ", msg)
	fails += int(not ok)

func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func find_flat() -> Vector2i:
	var wg := w.wg
	for r in range(80, 3000, 7):
		for k in 90:
			var t := Vector2i(int(r * cos(k * TAU / 90.0)), int(r * sin(k * TAU / 90.0)))
			var lv := wg.level(t.x, t.y)
			var ok := lv < 1000
			for dx in range(-22, 23):
				for dz in range(-22, 23):
					var q := t + Vector2i(dx, dz)
					if ok and (wg.level(q.x, q.y) != lv or wg.is_water_tile(q.x, q.y, lv) or wg.ramp_at(q.x, q.y, lv) != WorldGen.NONE_RAMP):
						ok = false
			if ok:
				return t
	return Vector2i(60, 60)

func clear_zone(at: Vector2i, r: int = 30) -> void:
	for m in [srv, cli]:
		var world: World = m.world
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var t := at + Vector2i(dx, dz)
				world._d(world.chunk_of(t), true)["rm"][t] = world.game_time

func at(dx: float, dz: float) -> Vector2:
	return Vector2(c.x + 0.5 + dx, c.y + 0.5 + dz)

func block(t: Vector2i, piece: String) -> void:
	for h in 3:
		w._bc_blk(Vector3i(t.x, h, t.y), {"p": piece, "m": "piedra", "r": 0} if piece != "" else {})

func ally(rol: String, pos: Vector2, extra: Dictionary = {}) -> NPC:
	var job: String = {"escudero": "guardia", "lancero": "guardia", "arquero": "cazador", "sanador": "sanador"}.get(rol, "vecino")
	var f := {"nombre": "%s%d" % [rol, w.npcs.list.size()], "oficio": job, "rol": rol, "rasgos": [], "nivel": 2,
		"equipo": {"herramienta": {"id": "lanza_hierro" if rol == "lancero" else "espada_hierro"}}}
	f.merge(extra, true)
	return w.npcs.crear(f, pos)

func foe(kind: String, pos: Vector2, look: Vector2) -> Enemy:
	var e := w.enemies.spawn(kind, pos)
	e.yaw = atan2(look.x - pos.x, look.y - pos.y)
	return e

func face(list: Array, to: Vector2) -> void:
	for n in list:
		var v: Vector2 = to - n.combat_pos()
		n.yaw = atan2(v.x, v.y)

func wipe() -> void:
	sq.clear()
	for id in w.npcs.list.keys():
		w.npcs._remove(w.npcs.list[id])
	for id in w.enemies.list.keys():
		w.enemies.remove(id)
	arrows.clear()

## Avanza la táctica a mano; `each` puede cortar devolviendo true.
func sim(secs: float, each: Callable = Callable(), dt: float = DT) -> bool:
	var t := 0.0
	while t < secs:
		sq.step(dt)
		w.game_time += dt
		t += dt
		if each.is_valid() and each.call():
			return true
	return false

func hp(n: NPC) -> float:
	return float(n.ficha["necesidades"]["salud"])

func in_wall(n: Node) -> bool:
	# dentro = el cuerpo se mete más de 2 cm en la caja de un muro (la pared es más fina que su casilla)
	var x: float = n.st.x
	var z: float = n.st.z
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := Vector3i(floori(x) + dx, 0, floori(z) + dz)
			var b: Dictionary = w.building.get_block(k)
			if b.get("p", "") != "muro":
				continue
			for o in w.building.boxes_of(k, b):
				var near := Vector2(clampf(x - o[0], -o[2], o[2]), clampf(z - o[1], -o[3], o[3]))
				if (Vector2(x - o[0], z - o[1]) - near).length() < Movement.RAD + o[4] - 0.02:
					return true
	return false

## Cuántos arqueros tienen un escudo entre ellos y la amenaza.
func shielded(archers: Array, shields: Array, threat: Vector2) -> int:
	var n := 0
	for a: NPC in archers:
		var from := a.combat_pos()
		var d := threat - from
		for s: NPC in shields:
			var v := s.combat_pos() - from
			var along := v.dot(d.normalized())
			if along > 0.5 and along < d.length() and absf(v.cross(d.normalized())) < 2.0:
				n += 1
				break
	return n

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	SaveStore.root = "user://pruebas_escuadron_%d" % Time.get_ticks_usec()
	seed(11)
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Escuadron")
	await wait_until(func(): return false, 0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	sq = w.squads
	sq.frozen = true
	w.npcs.frozen = true
	w.enemies.frozen = true
	w.enemies.auto_spawn = false
	w.combat.arrow_fired.connect(_on_arrow)
	c = find_flat()
	clear_zone(c)
	far_players()
	await wait_until(func(): return false, 0.4)

	shield_wall()
	walls()
	friendly_fire()
	rescue()
	retreat_and_morale()
	rules()
	await player_and_client()
	budget()

	print("fallos: %d" % fails)
	quit(1 if fails > 0 else 0)

func far_players() -> void:
	srv.local_player.teleport(c.x + 0.5, c.y + 120.5)
	cli.local_player.teleport(c.x + 3.5, c.y + 120.5)

func _on_arrow(from: Vector2, to: Vector2) -> void:
	var u: SquadUnit = null
	for x: SquadUnit in sq.units.values():
		if is_instance_valid(x.node) and x.pos().distance_to(from) < 0.05:
			u = x
	var best := INF
	if u != null:
		for o: SquadUnit in sq.units_of(u.side):
			if o != u and not o.down():
				var p := o.pos()
				var q := Geometry2D.get_closest_point_to_segment(p, from, to)
				if q.distance_to(from) > 0.4:
					best = minf(best, p.distance_to(q))
	arrows.append([from, to, best])

func shield_wall() -> void:
	print("muro de escudos")
	wipe()
	# los arqueros empiezan delante de los escudos: tienen que acabar detrás
	var archers := [ally("arquero", at(-1, 0)), ally("arquero", at(1, 0))]
	var shields := [ally("escudero", at(-2, -3)), ally("escudero", at(0, -3)), ally("escudero", at(2, -3))]
	var healer := ally("sanador", at(0, 2))
	var foes := [foe("bandido", at(-2, 14), at(0, 0)), foe("bandido", at(0, 14), at(0, 0)), foe("bandido", at(2, 14), at(0, 0))]
	face(archers + shields + [healer], at(0, 14))
	var a := sq.form(archers + shields + [healer], "aliados")
	var b := sq.form(foes, "bandidos")
	sq.order(a, "mantener", at(0, 0))
	sq.order(b, "mantener", at(0, 14))
	check(sq.status(a)["total"] == 6 and sq.role_of(shields[0]) == "escudero" and sq.role_of(foes[0]) == "apoyo", "grupos formados con sus roles")
	sim(6.0)
	var threat := at(0, 14)
	check(shielded(archers, shields, threat) == 2, "hay un escudo entre cada arquero y los enemigos (%d de 2)" % shielded(archers, shields, threat))
	var gap := 0.0
	var xs: Array = shields.map(func(n): return n.combat_pos().x)
	xs.sort()
	for i in xs.size() - 1:
		gap = maxf(gap, xs[i + 1] - xs[i])
	check(gap < 1.6, "los escudos van hombro con hombro (hueco máximo %.2f m)" % gap)
	check(healer.combat_pos().y < archers[0].combat_pos().y + 0.1, "el sanador queda el último")

func walls() -> void:
	print("muros")
	wipe()
	var z := c.y + 4
	for x in range(c.x - 29, c.x + 30):
		block(Vector2i(x, z), "muro")
	var a_list := [ally("escudero", at(-1, 0)), ally("arquero", at(1, 0))]
	var foes := [foe("bandido", at(-1, 8), at(0, 0)), foe("bandido_arquero", at(1, 8), at(0, 0))]
	face(a_list, at(0, 8))
	var a := sq.form(a_list, "aliados")
	var b := sq.form(foes, "bandidos")
	sq.order(b, "atacar", at(0, 0))
	sq.order(a, "atacar", at(0, 8))
	var bad := [0, 0]
	var each := func():
		for n in a_list + foes:
			if is_instance_valid(n):
				bad[0] += int(in_wall(n))
				bad[1] += int((n.combat_pos().y < z) != (n in a_list))
		return false
	sim(12.0, each)
	print("  (en muro %d, cruces %d)" % bad)
	check(bad[0] == 0 and bad[1] == 0, "muro cerrado: nadie entra en él ni lo cruza")
	check(a_list.all(func(n): return hp(n) == 100.0) and foes.all(func(e): return e.hp == e.max_hp) and arrows.is_empty(),
		"muro cerrado: ni golpes ni flechas a través")
	# aunque se conozcan de oídas, el golpe no pasa
	sq.board.note(sq.unit_of(a_list[0]), foes[0].get_instance_id(), foes[0].combat_pos(), true)
	Movement.place(w.wg, a_list[0].st, c.x + 0.5, z - 0.4)
	Movement.place(w.wg, foes[0].st, c.x + 0.5, z + 1.4)
	sim(3.0)
	check(foes[0].hp == foes[0].max_hp and hp(a_list[0]) == 100.0, "pegados al muro, uno a cada lado: no se tocan")
	# con una brecha, solo se pasa por ella
	wipe()
	var hole := c.x + 4
	block(Vector2i(hole, z), "")
	a_list = [ally("escudero", at(-1, 0))]
	foes = [foe("bandido", at(-1, 8), at(0, 0)), foe("bandido", at(1, 8), at(0, 0))]
	sq.form(a_list, "aliados")
	b = sq.form(foes, "bandidos")
	sq.order(b, "atacar", at(0, -1))
	for e in foes:
		sq.board.note(sq.unit_of(e), a_list[0].get_instance_id(), a_list[0].combat_pos(), true)
	var crossed := [0, 0]
	var side := {}
	var through := func():
		for e in foes:
			if not is_instance_valid(e):
				continue
			var s: bool = e.combat_pos().y < z + 0.5
			if side.has(e) and side[e] != s:
				crossed[0] += 1
				crossed[1] += int(floori(e.combat_pos().x) != hole)
			side[e] = s
			bad[0] += int(in_wall(e))
		return false
	sim(20.0, through)
	check(crossed[0] > 0 and crossed[1] == 0 and bad[0] == 0, "con brecha: cruzan (%d veces) y solo por ella" % crossed[0])
	for x in range(c.x - 29, c.x + 30):
		block(Vector2i(x, z), "")

func friendly_fire() -> void:
	print("fuego amigo")
	wipe()
	var allies := [ally("arquero", at(0, -4)), ally("arquero", at(1, -4)), ally("escudero", at(0, 0)),
		ally("escudero", at(1, 0)), ally("lancero", at(0, -1.5))]
	var foes := [foe("bandido", at(-1, 8), at(0, 0)), foe("bandido", at(0, 8), at(0, 0)), foe("bandido", at(1, 8), at(0, 0))]
	face(allies, at(0, 8))
	var a := sq.form(allies, "aliados")
	var b := sq.form(foes, "bandidos")
	sq.order(a, "mantener", at(0, 0))
	sq.order(b, "mantener", at(0, 8))
	# los bandidos no pegan: cualquier herida sería de un compañero
	var muzzle := func():
		for e in foes:
			if is_instance_valid(e) and sq.unit_of(e) != null:
				sq.unit_of(e).cool = 10.0
		return false
	sim(25.0, muzzle)
	var worst := INF
	for r in arrows:
		worst = minf(worst, r[2])
	check(arrows.size() >= 3, "los arqueros disparan (%d flechas)" % arrows.size())
	check(worst >= Squads.cfg("fuego_amigo_m") - 0.05, "ninguna flecha pasa rozando a un compañero (lo más cerca %.2f m)" % worst)
	check(allies.all(func(n): return hp(n) == 100.0), "ningún compañero herido")
	check(foes.any(func(e): return not is_instance_valid(e) or e.hp < e.max_hp), "y los enemigos sí reciben")

func rescue() -> void:
	print("caídos y rescate")
	wipe()
	var hurt := ally("lancero", at(0, 2))
	var allies := [hurt, ally("escudero", at(-2, 0)), ally("sanador", at(1, -2)), ally("apoyo", at(2, 0))]
	var bad := foe("bandido", at(0, 6), at(0, 0))
	face(allies, at(0, 6))
	sq.form(allies, "aliados")
	var b := sq.form([bad], "bandidos")
	sq.order(b, "mantener", at(0, 6))
	w.npcs.golpear(hurt, 500.0, at(0, 3))
	check(hurt.state == "caido" and hp(hurt) == 0.0, "cae, no muere")
	var before := hp(hurt)
	w.npcs.golpear(hurt, 50.0, at(0, 3))
	check(hp(hurt) == before and not hurt.targetable(), "al caído no se le remata")
	var y0 := hurt.combat_pos().y
	var hold := func():
		if is_instance_valid(bad) and sq.unit_of(bad) != null:
			sq.unit_of(bad).cool = 10.0
			bad.hp = bad.max_hp
		return hurt.state != "caido"
	check(sim(25.0, hold), "un compañero lo atiende y se levanta (%s)" % hurt.state)
	check(hurt.combat_pos().y < y0 - 1.0, "lo arrastran atrás (%.1f m)" % (y0 - hurt.combat_pos().y))
	# también entre bandidos
	wipe()
	var f1 := foe("bandido", at(0, 0), at(0, -5))
	var f2 := foe("bandido", at(1, 1), at(0, -5))
	var f3 := foe("bandido", at(-1, 1), at(0, -5))
	sq.form([f1, f2, f3], "bandidos")
	w.enemies.hurt(f1, 999.0, 1, at(0, -3))
	check(f1.state == "down" and not f1.targetable(), "el bandido sin vida queda en el suelo")
	check(sim(20.0, func(): return f1.state != "down") and f1.state != "dead" and f1.hp > 0.0, "los suyos lo levantan")

func retreat_and_morale() -> void:
	print("retirada y moral")
	wipe()
	var allies := [ally("escudero", at(-1, 0)), ally("escudero", at(1, 0)), ally("lancero", at(0, -1)), ally("arquero", at(0, -2))]
	var a := sq.form(allies, "aliados")
	sq.order(a, "replegar", at(0, -14))
	var turns := [0, 0]
	var last := {}
	var watch := func():
		var moving := allies.filter(func(n): return last.has(n) and n.combat_pos().distance_to(last[n]) > 0.01).size()
		for n in allies:
			last[n] = n.combat_pos()
		turns[0] += int(moving > 0 and moving <= 2)
		turns[1] += int(moving > 2)
		return false
	sim(5.0, watch)
	check(turns[0] > turns[1], "se retiran por turnos, unos cubren (%d pasos a medias, %d todos)" % [turns[0], turns[1]])
	sim(20.0)
	check(allies.all(func(n): return n.combat_pos().distance_to(at(0, -14)) < 4.0), "todos llegan al punto de repliegue")
	# moral: caen casi todos los bandidos y el que queda huye; acorralado, se rinde
	wipe()
	var foes: Array = []
	for i in 6:
		foes.append(foe("bandido", at(i - 3, 10), at(0, 0)))
	var b := sq.form(foes, "bandidos")
	var guard := ally("escudero", at(2, 40))
	sq.form([guard], "aliados")
	sim(1.0)
	check(sq.status(b)["morale"] > 60.0 and not sq.status(b)["broken"], "moral alta al empezar")
	for i in 5:
		w.enemies.hurt(foes[i], 999.0, 1, at(0, 0))
	sq.unit_of(guard).cool = 100.0        # solo le corta el paso
	Movement.place(w.wg, guard.st, foes[5].st.x, foes[5].st.z + 2.0)
	var gave := sim(8.0, func(): return foes[5].state == "surrender")
	if not gave:
		print("  (%s, moral %.0f, a %.1f m, vida %.0f)" % [foes[5].state, sq.status(b)["morale"], foes[5].combat_pos().distance_to(guard.combat_pos()), foes[5].hp])
	check(sq.status(b).get("broken", false) and sq.status(b)["order"] == "replegar", "con las bajas, el grupo se rompe")
	check(gave, "acorralado y sin moral, se rinde")
	var h: float = foes[5].hp
	w.enemies.hurt(foes[5], 30.0, 1, at(0, 0))
	sim(2.0)
	check(foes[5].hp == h and not foes[5].targetable(), "a quien se rinde no se le daña")

func rules() -> void:
	print("niños")
	wipe()
	var kid := ally("apoyo", at(0, 0), {"nino": true})
	var bad := foe("bandido", at(0, 2), at(0, 0))
	var b := sq.form([bad], "bandidos")
	sq.order(b, "atacar", at(0, 0))
	check(sq.form([kid], "aliados") == 0, "un niño no entra en un escuadrón")
	sim(5.0)
	w.npcs.golpear(kid, 80.0, at(0, 2))
	check(hp(kid) == 100.0 and not kid.targetable(), "a un niño no se le toca")

func player_and_client() -> void:
	print("jugador y cliente")
	wipe()
	var e := foe("bandido_escudo", at(0, 0), at(0, -3))
	sq.form([e], "bandidos")
	var mate := ally("escudero", at(8, 8))
	sq.form([mate], "aliados")
	var p: Player = srv.local_player
	p.teleport(c.x + 0.5, c.y - 0.6)
	await wait_until(func(): return false, 0.3)
	e.yaw = PI
	w.combat.ask("srv_swing", [0.0, false])
	check(e.hp < e.max_hp, "el jugador hiere a un bandido")
	var full: float = p.hp
	sim(5.0)
	await wait_until(func(): return false, 0.3)
	check(p.hp < full, "el bandido hiere al jugador (%.0f)" % p.hp)
	var cw: World = cli.world
	check(await wait_until(func(): return cw.enemies.list.has(e.id) and cw.enemies.list[e.id].kind == "bandido_escudo", 5.0),
		"el cliente ve al bandido con su aspecto")
	p.hp = 100.0
	p.st.hp = 100.0
	far_players()
	await wait_until(func(): return false, 0.3)

func budget() -> void:
	print("14 contra 12")
	wipe()
	var allies: Array = []
	var roles := ["escudero", "escudero", "escudero", "escudero", "lancero", "lancero", "lancero", "arquero", "arquero", "arquero", "sanador", "apoyo"]
	for i in roles.size():
		allies.append(ally(roles[i], at((i % 6) * 1.4 - 4.0, -6.0 - int(i / 6) * 1.5)))
	var kinds := ["jefa", "bandido_escudo", "bandido_escudo", "bandido_escudo", "bandido_lanza", "bandido_lanza", "bandido_arquero",
		"bandido_arquero", "bandido_arquero", "bandido", "bandido", "bandido", "bandido", "bandido"]
	var foes: Array = []
	for i in kinds.size():
		foes.append(foe(kinds[i], at((i % 7) * 1.4 - 4.0, 8.0 + int(i / 7) * 1.5), at(0, -6)))
	face(allies, at(0, 8))
	# unas casas sueltas para que haya muros que rodear
	for x in range(-8, -3):
		block(c + Vector2i(x, 1), "muro")
	for x in range(3, 8):
		block(c + Vector2i(x, 1), "muro")
	var a := sq.form(allies, "aliados")
	var b := sq.form(foes, "bandidos")
	check(sq.status(a)["total"] == 12 and sq.status(b)["total"] == 14, "14 atacantes y 12 defensores")
	sq.order(a, "mantener", at(0, -3))
	sq.order(b, "atacar", at(0, -5))
	var ms: Array = []
	var walls_hit := 0
	var fell := {}
	for i in 2400:          # 40 s a 60 fps
		var t0 := Time.get_ticks_usec()
		sq.step(1.0 / 60.0)
		ms.append((Time.get_ticks_usec() - t0) / 1000.0)
		w.game_time += 1.0 / 60.0
		if i % 30 == 0:
			for n: NPC in allies:
				if n.state == "caido":
					fell[n] = true
			for n in allies + foes:
				walls_hit += int(is_instance_valid(n) and in_wall(n))
	var total := 0.0
	for m in ms:
		total += m
	var mean := total / ms.size()
	ms.sort()
	var sa := sq.status(a)
	var sb := sq.status(b)
	print("  medido: media %.3f ms por paso, p99 %.2f ms, peor %.2f ms" % [mean, ms[int(ms.size() * 0.99)], ms[-1]])
	print("  quedan en pie: aliados %d/12 (%s), bandidos %d/14 (%s); flechas %d; aliados que cayeron %d" % [sa.get("standing", 0), sa.get("order", "-"),
		sb.get("standing", 0), sb.get("order", "-"), arrows.size(), fell.size()])
	check(mean < BUDGET_MS, "media por debajo de %.0f ms" % BUDGET_MS)
	check(walls_hit == 0, "nadie acaba dentro de un muro")
	check(sa.get("standing", 0) < 12 or sb.get("standing", 0) < 14, "hay pelea de verdad")
	var worst := INF
	for r in arrows:
		worst = minf(worst, r[2])
	check(worst >= Squads.cfg("fuego_amigo_m") - 0.05, "sin fuego amigo en la pelea grande (%.2f m)" % worst)
