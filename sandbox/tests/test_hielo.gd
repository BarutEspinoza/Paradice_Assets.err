# © 2026 Byleem Codex.
# Hielo, invernadero, brasero, pozo cubierto, sucesos de verano y viento de ventisca, con anfitrión y cliente.
#   godot --headless --path . -s tests/test_hielo.gd
extends SceneTree

const PORT := 17803
const SEED := 2024
var fails := 0
var w: World
var cw: World
var hp: Player
var cp: Player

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

## Pone el reloj en ese día y hora y se lo manda al cliente.
func at(day: int, hour: float) -> void:
	w.clock.zero = 0.0
	w.game_time = ((day - 1) * 24.0 + hour - Clock.START_H) * Clock.DAY_S / 24.0
	w.clock.send(cp.peer_id)
	await wait_until(func(): return cw.clock.day() == w.clock.day() and absf(cw.hora - w.hora) < 0.2, 3.0)

## Agua dulce de una región fría, honda (con agua en las ocho casillas vecinas), y el mar más cercano de su zona.
func find_water() -> Vector2i:
	var wg := w.wg
	for r in range(1200, 30000, 6):
		var n := int(TAU * r / 24.0)
		for i in n:
			var q := Vector2.from_angle(TAU * i / n) * r
			var t := Vector2i(floori(q.x), floori(q.y))
			var s := wg.sample2(t.x, t.y)
			if s.w == WorldGen.R_SNOW and s.y in [WorldGen.W_RIVER, WorldGen.W_LAKE, WorldGen.W_POND]:
				var deep := true
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						deep = deep and wg.sample2(t.x + dx, t.y + dz).x == 0
				if deep:
					return t
	return Vector2i(1 << 30, 0)

func find_fresh_warm() -> Vector2i:
	for r in range(20, 3000, 3):
		for i in 200:
			var q := Vector2.from_angle(TAU * i / 200.0) * r
			var t := Vector2i(floori(q.x), floori(q.y))
			var s := w.wg.sample2(t.x, t.y)
			if s.x == 0 and s.y != WorldGen.W_SEA and w.sky.zone(t.x + 0.5, t.y + 0.5) == "templada":
				return t
	return Vector2i(1 << 30, 0)

func put_bld(t: Vector2i, type: String) -> void:
	var b := {"type": type, "level": 1, "owner": 1, "owner_name": "Anfitrion", "stock": 0.0, "items": {}, "buf": {}, "t": 0.0}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])

func drop_bld(t: Vector2i) -> void:
	w._d(w.chunk_of(t))["bld"].erase(t)
	w._bc("cl_bld", [t.x, t.y, {}])

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	SaveStore.root = "user://pruebas_hielo_%d" % Time.get_ticks_usec()
	var srv := make_main("Srv")
	var cli := make_main("Cli")
	await process_frame
	srv.new_difficulty = "tranquila"
	srv.new_season_days = 5
	srv.host_game(PORT, SEED, 62500.0, "Anfitrion", Color.RED, "Hielo")
	w = srv.world
	w.sky.forced_state = "despejado"
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	cw = cli.world
	cw.sky.forced_state = "despejado"
	hp = srv.local_player
	cp = cli.local_player
	w.enemies.set_process(false)
	check(await wait_until(func(): return cw.sky.season_days == 5, 3.0), "el cliente sabe cuánto dura la estación")

	await _ice(srv)
	_recipes()
	await _farming()
	await _events()
	await _wind()

	print("fallos: ", fails)
	cli._stop_net()
	srv._stop_net()
	quit(1 if fails > 0 else 0)

func _ice(srv: Node) -> void:
	var t := find_water()
	check(t.x != 1 << 30, "hay agua dulce en una región fría (%s)" % t)
	var x := t.x + 0.5
	var z := t.y + 0.5
	var warm := find_fresh_warm()
	var terrain := [w.wg.ground_h(x, z), w.wg.level(t.x, t.y)]
	await at(12, 12.0)       # estación de 5 días: 11-15 es otoño
	check(w.sky.season_name() == "otono" and w.wg.liquid(x, z) and w.wg.deep_water(x, z), "en otoño es agua honda")
	await at(16, 12.0)
	check(w.sky.season_name() == "invierno" and w.wg.frozen(x, z) and cw.wg.frozen(x, z), "en invierno se hiela en anfitrión y cliente")
	check(not w.wg.liquid(x, z) and not w.wg.deep_water(x, z) and w.wg.tile_is_water(x, z), "no se nada; debajo sigue siendo agua")
	check([w.wg.ground_h(x, z), w.wg.level(t.x, t.y)] == terrain, "el terreno no cambia")
	check(warm.x != 1 << 30 and not w.wg.frozen(warm.x + 0.5, warm.y + 0.5), "en zona templada no se hiela")
	var sea_ice := false
	for r in range(900, 20000, 40):
		var q := Vector2.from_angle(r * 0.37) * r
		var s := w.wg.sample2(floori(q.x), floori(q.y))
		if s.y == WorldGen.W_SEA:
			sea_ice = sea_ice or w.wg.frozen(q.x, q.y)
	check(not sea_ice, "el mar no se hiela")
	var same := true
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			same = same and w.ice.state_at(t.x + dx, t.y + dz) == cw.ice.state_at(t.x + dx, t.y + dz)
	check(same, "anfitrión y cliente ven el mismo hielo")
	# andando por encima, los dos
	for p in [hp, cp]:
		p.teleport(x, z)
		p.stamina = 100.0
	await wait_secs(1.2)
	check(not hp.swimming and hp.st.grounded and hp.st.y < 0.1, "el anfitrión pisa el hielo")
	check(not cp.swimming and cp.st.grounded, "y el cliente")
	var x0 := hp.st.x
	var z0 := hp.st.z
	hp.injected_dir = Vector2(1, 0)
	await wait_secs(0.3)
	hp.injected_dir = Vector2.ZERO
	check(Vector2(hp.st.x - x0, hp.st.z - z0).length() > 0.5 and not hp.swimming, "se cruza andando")
	var walker := Movement.State.new()      # quien no nada también cruza
	Movement.place(w.wg, walker, x, z)
	for i in 30:
		Movement.step(w.wg, walker, Vector2(1, 0), false, 1.0 / 60.0)
	check(walker.x - x > 0.2 or not w.wg.frozen(walker.x + 0.6, walker.z), "y también quien no sabe nadar")
	check(w.can_place("fogata", t) != "", "no se construye sobre el hielo")
	hp.teleport(x, z)
	cp.teleport(x, z)
	w.load_around_sync(x, z, 1)
	cw.load_around_sync(x, z, 1)
	await wait_secs(0.8)
	var cc := w.chunk_of(t)
	for wd in [w, cw]:
		wd.ice.refresh(100)
		check(wd.chunks.has(cc) and wd.chunks[cc].has("ice_n"), "el hielo se dibuja (%s)" % ("anfitrión" if wd == w else "cliente"))
	# deshielo: primer día de primavera (día 21)
	var cracks: Array = []
	cw.ice.broke.connect(func(p: Vector2): cracks.append(p))
	var msgs: Array = []
	w.message.connect(func(m: String): msgs.append(m))
	await at(21, 6.5)
	check(w.sky.season_name() == "primavera" and w.ice.state_at(t.x, t.y) == Hielo.CRUJE and cw.ice.state_at(t.x, t.y) == Hielo.CRUJE, "en primavera cruje antes de romperse")
	var h := w.ice.break_hour(t.x, t.y)
	check(h >= 3.0 and h <= 10.0 and is_equal_approx(h, cw.ice.break_hour(t.x, t.y)), "la hora a la que se rompe es la misma en todos (%.1f h)" % h)
	await at(21, 6.0 + h - 0.3)
	await wait_secs(0.8)
	check(w.wg.frozen(x, z) and not hp.swimming and not cp.swimming, "aún aguanta")
	check(msgs.any(func(m): return "cruje" in m), "avisa de que cruje")
	var st_h := hp.stamina
	await at(21, 6.0 + h + 0.2)
	check(await wait_until(func(): return hp.swimming and cp.swimming, 3.0), "se rompe y quien está encima cae al agua (los dos)")
	check(hp.stamina < st_h and msgs.any(func(m): return "roto" in m), "cuesta aguante y se avisa")
	check(await wait_until(func(): return not cracks.is_empty(), 3.0), "suena al romperse")
	await at(21, 17.0)
	check(not w.wg.frozen(x, z) and not cw.wg.frozen(x, z), "después ya es agua")
	await at(1, 12.0)
	check(not w.wg.frozen(x, z) and not w.ice.thawing(), "el primer día del mundo no hay deshielo")
	hp.teleport(0.5, 3.5)
	cp.teleport(1.5, 3.5)
	await wait_secs(0.5)

func _recipes() -> void:
	for id in ["invernadero", "brasero", "pozo_cubierto"]:
		var ok: bool = Economy.recipes.has(id) and Economy.visible_recipe(id) and World.BUILD.has(id) and w.pack.sprites.has(World.BUILD[id]["sprite"])
		check(ok and Economy.name_of(id) != "" and ItemIcons.icon(id) != null, "%s: receta, construible y con dibujo" % id)
	w.inv[1] = {}
	Inv.norm(w.inv[1])
	var spot := Vector2i(1 << 30, 0)
	for r in range(3, 40):
		for i in 40:
			var q := Vector2.from_angle(TAU * i / 40.0) * r
			var t := Vector2i(floori(q.x), floori(q.y))
			if spot.x == 1 << 30 and w.can_place("pozo_cubierto", t) == "":
				spot = t
	hp.teleport(spot.x + 0.5, spot.y + 1.8)
	w.give(1, "pozo_cubierto", 1, true)
	w.ask("srv_place", ["pozo_cubierto", spot.x, spot.y])
	check(w.get_bld(spot).get("type", "") == "pozo_cubierto", "el pozo se coloca con su objeto")
	check(hp.water_in_reach() != Vector2.ZERO, "junto al pozo se puede beber")
	w.give(1, "cubo", 1, true)
	w.eco.ask("srv_fill")
	check(Inv.count(w.inv[1], "cubo_agua") == 1, "y llenar el cubo")
	drop_bld(spot)

func _farming() -> void:
	var o := Vector2i(40, 40)
	var glass := o + Vector2i(3, 0)
	put_bld(o, "huerto")
	put_bld(glass, "invernadero")
	check(w.sky.crop_mult("huerto", o) == 1.0 and w.sky.crop_mult("invernadero", glass) == 1.0, "primavera: x1")
	await at(16, 12.0)
	check(w.sky.crop_mult("huerto", o) == 0.0 and w.sky.crop_mult("invernadero", glass) == 0.5, "invierno: huerto parado, invernadero a la mitad")
	w.eco.produce(150.0)
	var h := Eco.total(w.get_bld(o)["buf"])
	var g := int(w.get_bld(glass)["buf"].get("trigo", 0))
	check(h == 0 and g == 10, "en 150 s de invierno: huerto 0, invernadero 10 (%d, %d)" % [h, g])
	await at(6, 12.0)
	w.sky.forced_events = ["sequia"]
	check(w.sky.crop_mult("huerto", o) == 0.5 and w.sky.crop_mult("invernadero", glass) == 0.5, "en sequía rinden la mitad")
	put_bld(o + Vector2i(0, 6), "pozo_cubierto")
	check(w.sky.crop_mult("huerto", o) == 1.0, "con un pozo cubierto cerca, no")
	drop_bld(o + Vector2i(0, 6))
	w.sky.forced_events = null
	drop_bld(o)
	drop_bld(glass)
	# brasero: luz y calor
	var b := Vector2i(60, 60)
	hp.teleport(b.x + 2.5, b.y + 0.5)
	await wait_secs(0.3)
	w.temp.set_process(false)
	w.temp.air_override = -10.0
	var cold := w.temp.felt_at(hp)
	check(not w.lights.is_lit(Vector2(hp.px, hp.pz)), "sin brasero, oscuro")
	put_bld(b, "brasero")
	check(w.lights.is_lit(Vector2(hp.px, hp.pz)) and is_equal_approx(w.temp.felt_at(hp), cold + 12.0), "brasero: alumbra y da +12")
	check(await wait_until(func(): return cw.lights.is_lit(Vector2(b.x + 2.5, b.y + 0.5)), 3.0), "también en el cliente")
	drop_bld(b)
	w.temp.air_override = NAN

func _events() -> void:
	var days := 7
	var heat := 0
	var dry := 0
	var ok := true
	var lens := {}
	for year in 200:
		var run := {"ola_calor": 0, "sequia": 0}
		for d in range(1, 29):
			var day := year * 28 + d
			var e := Weather.events_for(SEED, day, days)
			ok = ok and e == Weather.events_for(SEED, day, days) and (e.is_empty() or Weather.season_of(day, days) == 1)
			for id in e:
				run[id] += 1
		for id in run:
			if run[id] > 0:
				lens["%s%d" % [id, run[id]]] = true
		heat += int(run["ola_calor"] > 0)
		dry += int(run["sequia"] > 0)
	check(ok, "los sucesos solo salen en verano y son deterministas")
	var got: Array = lens.keys()
	got.sort()
	check(got == ["ola_calor2", "sequia3", "sequia4", "sequia5"], "ola de 2 días, sequía de 3 a 5 (%s)" % [got])
	check(heat > 110 and heat < 170 and dry > 70 and dry < 130, "no pasan todos los veranos (ola %d, sequía %d de 200)" % [heat, dry])
	# en la partida: un día de sequía del calendario, igual en los dos
	var found := {}
	for year in 30:
		for d in range(6, 11):
			var day := year * 20 + d
			for id in Weather.events_for(SEED, day, 5):
				if not found.has(id):
					found[id] = day
	for id in found:
		await at(found[id], 12.0)
		check(id in w.sky.events() and id in cw.sky.events(), "%s el día %d en anfitrión y cliente" % [id, found[id]])
	await at(6, 12.0)
	w.sky.forced_events = []
	var t0 := w.sky.temperature(0.0, 0.0)
	w.sky.forced_events = ["ola_calor"]
	check(is_equal_approx(w.sky.temperature(0.0, 0.0), t0 + 8.0), "la ola de calor sube 8 °C")
	# en sequía no llueve
	w.sky.forced_state = ""
	var rain := [0, 0]
	for k in 2:
		w.sky.forced_events = [] if k == 0 else ["sequia"]
		for i in 200:
			rain[k] += int(w.sky.state(i * 2000.0 - 200000.0, 0.0) in ["lluvia", "tormenta"])
	check(rain[0] > 0 and rain[1] == 0, "en sequía no llueve (%d frente a %d)" % rain)
	w.sky.forced_state = "despejado"
	# el fuego corre más
	w.difficulty = "normal"
	w.set_process(false)
	var res := [0, 0]
	var o := Vector2i(80, 80)
	w.fire.data["propaga_p"] = 0.1       # baja, para no chocar con el tope de 30
	for k in 2:
		w.sky.forced_events = [] if k == 0 else ["sequia"]
		for s in 30:
			w.fire.clear()
			w.building.clear()
			for cc in w.diffs:
				w.diffs[cc].erase("blk")
			for bx in 8:
				for bz in 8:
					w._bc_blk(Vector3i(o.x + bx, 0, o.y + bz), {"p": "muro", "m": "madera", "r": 0})
			w.fire.rng.seed = 500 + s
			w.fire.ignite(o + Vector2i(4, 4))
			var seen := {}
			for i in 60:
				for t in w.fire.fires:
					seen[t] = true
				w.fire.tick(1.0)
			res[k] += seen.size()
	check(res[1] > res[0] * 1.15, "en sequía el fuego se propaga más (%d frente a %d casillas)" % [res[1], res[0]])
	w.fire.data["propaga_p"] = 0.3
	w.fire.clear()
	w.sky.forced_events = null
	w.set_process(true)
	w.difficulty = "tranquila"

func _wind() -> void:
	var dirs := {}
	for b in 200:
		dirs[Weather.wind_dir_for(SEED, b, Vector2i.ZERO).snapped(Vector2(0.01, 0.01))] = true
	check(dirs.size() == 8, "el viento sopla en 8 rumbos")
	await at(16, 12.0)
	check(w.sky.wind_dir(0, 0) == cw.sky.wind_dir(0, 0), "mismo rumbo en anfitrión y cliente")
	for p in [hp, cp]:
		var wd: World = p.world
		p.teleport(0.5, 3.5)
		wd.sky.forced_wind = Vector2.LEFT
		var walk := {}
		for c in [["despejado", Vector2.RIGHT], ["ventisca", Vector2.RIGHT], ["ventisca", Vector2.LEFT]]:
			wd.sky.forced_state = c[0]
			check(wd.sky.move_mult(p.px, p.pz, c[1]) == (0.6 if c == ["ventisca", Vector2.RIGHT] else 1.0), "%s hacia %s" % c)
		wd.sky.forced_state = "despejado"
		wd.sky.forced_wind = Vector2.ZERO
	# andando de verdad
	var dist := {}
	for state in ["despejado", "ventisca"]:
		w.sky.forced_state = state
		w.sky.forced_wind = Vector2.LEFT
		hp.teleport(0.5, 3.5)
		await wait_secs(0.4)
		var x0 := hp.st.x
		hp.injected_dir = Vector2(cos(w.cam_yaw), sin(w.cam_yaw))
		var frames := 0
		while frames < 30:
			await physics_frame
			frames += 1
		hp.injected_dir = Vector2.ZERO
		dist[state] = absf(hp.st.x - x0)
	check(dist["ventisca"] < dist["despejado"] * 0.75, "contra el viento de la ventisca se anda menos (%.2f frente a %.2f m)" % [dist["ventisca"], dist["despejado"]])
