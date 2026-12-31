# © 2026 Byleem Codex.
# Hemisferios y planos (MUNDO_V3.md §3): estación, sucesos, temperatura y cielo según latitud y plano.
#   godot --headless --path . -s tests/test_hemisferios.gd
extends SceneTree

const PORT := 17808
const SEED := 2024
var fails := 0
var w: World

## Generador de prueba: el terreno de la v2 con la latitud y el plano que se quiera.
class Gen extends WorldGen:
	var lat := 0.0
	var at_plane := 0
	func latitude(z: float) -> float:
		return lat + z
	func plane_of(_x: float, _z: float) -> int:
		return at_plane

var g: Gen

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func wait_secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await process_frame

func day(d: int) -> void:
	w.clock.zero = 0.0
	w.game_time = ((d - 1) * 24.0 + 12.0 - Clock.START_H) * Clock.DAY_S / 24.0

func seasons(lat: float) -> Array:
	g.lat = lat
	var res: Array = []
	for k in 4:
		day(1 + k * w.sky.season_days)
		res.append(w.sky.season_at(0.0, 0.0))
	return res

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	SaveStore.root = "user://pruebas_hemi_%d" % Time.get_ticks_usec()
	var m: Node = load("res://main.tscn").instantiate()
	m.name = "Srv"
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/Srv"))
	root.add_child(m)
	await process_frame
	m.new_difficulty = "normal"
	m.host_game(PORT, SEED, 62500.0, "Anfitrion", Color.RED, "Hemisferios")
	w = m.world
	await wait_secs(0.3)
	w.set_process(false)
	w.enemies.set_process(false)
	var sky := w.sky
	var days := sky.season_days

	_old_worlds()

	g = Gen.new()
	g.setup(w.seed_value, w.radius, w.pack, 2)
	g.gen = 3
	g.ice = w.ice.solid_tile
	w.wg = g

	check(seasons(-100000.0) == [0, 1, 2, 3], "en el norte manda el calendario")
	check(seasons(100000.0) == [2, 3, 0, 1], "en el sur, dos estaciones después")
	check(seasons(-19999.0) == [0, 0, 0, 0] and seasons(19999.0) == [0, 0, 0, 0], "en la franja central siempre es primavera")

	# temperatura fundida entre 20 y 25 km
	sky.forced_state = "despejado"
	day(1 + 3 * days)      # invierno en el norte
	var t := {}
	for lat in [0.0, 19999.0, 20000.0, 22500.0, 25000.0, 100000.0]:
		g.lat = -lat
		t[lat] = sky.temperature(0.0, 0.0)
	var cold: float = t[100000.0]
	check(t[0.0] > cold and is_equal_approx(t[19999.0], t[0.0]) and is_equal_approx(t[20000.0], t[0.0]), "central: temperatura de primavera (%.1f frente a %.1f)" % [t[0.0], cold])
	check(is_equal_approx(t[22500.0], (t[0.0] + cold) / 2.0) and is_equal_approx(t[25000.0], cold), "se funde entre 20 y 25 km (%.1f)" % t[22500.0])
	g.lat = 100000.0
	check(sky.temperature(0.0, 0.0) > t[0.0], "en el sur es verano a la vez")
	var plot := Vector2i(0, 0)
	g.lat = -100000.0
	var winter_crop := sky.crop_mult("huerto", plot)
	g.lat = 100000.0
	check(winter_crop == 0.0 and sky.crop_mult("huerto", plot) > 0.0, "el huerto sigue la estación de su sitio")

	# sucesos: el sur tiene los suyos en su verano; el centro, ninguno
	var north := 0
	var south := 0
	var right := true
	var center := 0
	for year in 30:
		for k in 4:
			for d in days:
				day(year * 4 * days + k * days + d + 1)
				g.lat = -100000.0
				var en := sky.events_at(0.0, 0.0)
				g.lat = 100000.0
				var es := sky.events_at(0.0, 0.0)
				g.lat = 0.0
				center += sky.events_at(0.0, 0.0).size()
				north += en.size()
				south += es.size()
				right = right and (k == 1 or en.is_empty()) and (k == 3 or es.is_empty())
				if k == 3:
					right = right and es == Weather.events_for(SEED, sky.world.clock.day() + 2 * days, days)
	check(north > 0 and south > 0 and right, "cada hemisferio tiene sucesos solo en su verano (%d y %d)" % [north, south])
	check(center == 0, "la franja central no tiene sucesos")

	# hielo: solo donde hay invierno, y deshielo solo donde lo hubo
	var ft := _fresh_cold()
	check(ft.x != 1 << 30, "hay agua dulce fría de prueba (%s)" % ft)
	var x := ft.x + 0.5
	var z := ft.y + 0.5
	day(1 + 3 * days)
	g.lat = -100000.0
	check(w.ice.state_at(ft.x, ft.y) == Hielo.FIRME, "invierno del norte: helado")
	g.lat = 100000.0
	check(w.ice.state_at(ft.x, ft.y) == Hielo.AGUA, "a la vez en el sur, agua")
	day(1 + days)
	check(w.ice.state_at(ft.x, ft.y) == Hielo.FIRME, "invierno del sur en el verano del calendario")
	day(1 + 2 * days)
	check(w.ice.thawing_at(x, z), "deshielo del sur en el otoño del calendario")
	g.lat = -z
	check(not w.ice.thawing_at(x, z) and w.ice.state_at(ft.x, ft.y) == Hielo.AGUA, "en el centro no hay ni hielo ni deshielo")
	day(1 + 4 * days)
	check(not w.ice.thawing_at(x, z), "ni en la primavera del calendario")
	g.lat = -100000.0
	check(w.ice.thawing_at(x, z), "en el norte sí")

	# bajo tierra: sin estación, clima, rayos, lluvia ni partículas, y temperatura fija
	day(1 + days)
	g.lat = -100000.0
	sky.forced_state = "tormenta"
	sky.forced_events = ["ola_calor", "sequia"]
	var fixed := {1: 12.0, 2: 14.0, 3: 18.0, 4: 38.0, 8: 14.0}
	var p := m.local_player as Player
	var bolts := [0]
	w.fire.lightning.connect(func(_q: Vector2): bolts[0] += 1)
	for pl in [1, 2, 3, 4, 8]:
		g.at_plane = pl
		var ok: bool = not sky.outdoors(0.0, 0.0) and sky.state(0.0, 0.0) == "despejado" and sky.events_at(0.0, 0.0).is_empty()
		ok = ok and sky.wind(0.0, 0.0) == 0 and sky.temperature(0.0, 0.0) == fixed[pl] and not sky.has_season(0.0, 0.0)
		ok = ok and w.ice.state_at(ft.x, ft.y) == Hielo.AGUA
		check(ok, "plano %d: sin clima, %d °C" % [pl, int(fixed[pl])])
	g.at_plane = 1
	w.fire.strike(Vector2(p.px, p.pz))
	for i in 200:
		w.fire.tick(1.0)
	check(bolts[0] == 0 and w.fire.warned.is_empty(), "bajo tierra no caen rayos")
	_look(false, "bajo tierra")
	for pl in [5, 6, 7]:
		g.at_plane = pl
		sky.forced_events = null
		check(not sky.outdoors(0.0, 0.0) and sky.has_season(0.0, 0.0) and sky.state(0.0, 0.0) == "despejado" \
			and sky.zone(0.0, 0.0) == "costa" and sky.temperature(0.0, 0.0) == float(Weather.data["temperatura"]["costa"][1]),
			"plano %d: temperatura de costa de su estación, sin cielo" % pl)
	_look(false, "fondo del mar")
	g.at_plane = 0
	w.fire.strike(Vector2(p.px + 30.0, p.pz))
	check(bolts[0] == 1, "en la superficie sí caen")
	_look(true, "superficie")

	# reloj de pantalla
	sky.forced_state = "despejado"
	var clock_ui: Control = load("res://ui/clock_widget.gd").new()
	clock_ui.world = w
	day(1)
	g.lat = 100000.0
	check(clock_ui.season() == 2, "el reloj enseña la estación local (sur: otoño)")
	g.at_plane = 2
	check(clock_ui.season() == -1, "y ninguna bajo tierra")
	g.at_plane = 0
	clock_ui.free()

	print("fallos: ", fails)
	m._stop_net()
	quit(1 if fails > 0 else 0)

## Con gen 2 la latitud no cuenta.
func _old_worlds() -> void:
	var sky := w.sky
	var ok := w.wg.gen < 3
	for k in 4:
		day(1 + k * sky.season_days)
		for z in [-100000.0, 0.0, 100000.0]:
			ok = ok and sky.season_at(0.0, z) == sky.season() and sky.events_at(0.0, z) == sky.events() and sky.outdoors(0.0, z)
			var want := Weather.temperature(sky.zone(0.0, z), sky.season(), sky.state(0.0, z), false, sky.wind(0.0, z))
			if "ola_calor" in sky.events():
				want += float(Weather.data["sucesos"]["ola_calor"]["grados"])
			ok = ok and is_equal_approx(sky.temperature(0.0, z), want)
	check(ok, "en gen 2 todo sigue igual que antes")

## Lo que se dibujaría mirando desde aquí.
func _look(open: bool, where: String) -> void:
	w.look.refresh(1.0)
	var v: Dictionary = w.look.values
	var falling: float = v["rain"] + v["flakes"] + v["leaves"] + v["petals"] + v["motes"]
	if open:
		check(v["rain"] > 0.0, "%s: llueve" % where)
	else:
		check(falling == 0.0 and v["snow"] == 0.0 and v["veil"].a == 0.0 and v["clouds"] == 0.0 and v["season"] == Vector4.ZERO,
			"%s: ni lluvia, ni partículas, ni velo" % where)

## Agua dulce de región de nieve cerca de alguna parte del mundo v2.
func _fresh_cold() -> Vector2i:
	for r in range(1200, 30000, 6):
		var n := int(TAU * r / 24.0)
		for i in n:
			var q := Vector2.from_angle(TAU * i / n) * r
			var t := Vector2i(floori(q.x), floori(q.y))
			var s := w.wg.sample2(t.x, t.y)
			if s.w == WorldGen.R_SNOW and s.y in [WorldGen.W_RIVER, WorldGen.W_LAKE, WorldGen.W_POND] and w.ice.freezable(t.x, t.y):
				return t
	return Vector2i(1 << 30, 0)
