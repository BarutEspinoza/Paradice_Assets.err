# © 2026 Byleem Codex.
# Estaciones y clima: tablas, año completo, mismo tiempo en todos los equipos y guardado.
#   godot --headless --path . -s tests/test_estaciones.gd
extends SceneTree

const PORT := 17799
var fails := 0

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

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var d: Dictionary = Weather.data
	var sums := true
	for zone in d["prob"]:
		for row in d["prob"][zone]:
			var s := 0
			for v in row:
				s += int(v)
			sums = sums and s == 100
	check(sums, "cada fila de probabilidades suma 100")
	var worst := 0.0
	for zone in d["prob"]:
		for season in 4:
			var n := {}
			for i in 10000:
				var st := Weather.state_for(77, i * 20, Vector2i(3, season), zone, season)
				n[st] = int(n.get(st, 0)) + 1
			for k in d["estados"].size():
				worst = maxf(worst, absf(int(n.get(d["estados"][k], 0)) / 100.0 - float(d["prob"][zone][season][k])))
	check(worst < 2.0, "10 000 sorteos se parecen a la tabla (peor desvío %.2f puntos)" % worst)
	var seq: Array = []
	for day in range(1, 36):
		var s := Weather.season_of(day, 7)
		if seq.is_empty() or seq[-1] != s:
			seq.append(s)
	check(seq == [0, 1, 2, 3, 0], "el año recorre 4 estaciones y vuelve a empezar (%s)" % [seq])
	var rep := 0
	for i in 2000:
		if Weather.state_for(5, i, Vector2i.ZERO, "templada", 0) == Weather.state_for(5, i + 1, Vector2i.ZERO, "templada", 0):
			rep += 1
	check(rep > 1000 and rep < 1400, "el tiempo tiende a repetirse (%d de 2000)" % rep)
	check(Weather.temperature("fria", 3, "ventisca", true, 2) == -12.0 - 6.0 - 6.0 - 3.0, "la temperatura suma noche, nieve y viento")

	var srv := make_main("Srv")
	await process_frame
	SaveStore.root = "user://pruebas_est_%d" % Time.get_ticks_usec()
	srv.new_difficulty = "tranquila"
	srv.host_game(PORT, 31, 62500.0, "Anfitrion", Color.RED, "Estaciones")
	await wait_secs(0.3)
	var w: World = srv.world
	check(w.sky.season_name() == "primavera" and w.hora >= 8.0 and w.hora < 8.1, "el mundo empieza en primavera a las 08:00")
	w.game_time += 9.0 * Clock.DAY_S      # día 10: verano
	var cli := make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing, 10.0), "el cliente entra")
	await wait_secs(1.0)
	var same := true
	for k in 40:
		var x := k * 997.0 - 20000.0
		var z := k * 613.0 - 12000.0
		same = same and w.sky.state(x, z) == cli.world.sky.state(x, z) and w.sky.wind(x, z) == cli.world.sky.wind(x, z)
	check(same and cli.world.sky.season_name() == "verano" and w.sky.season_name() == "verano", "anfitrión y cliente ven la misma estación y el mismo clima")
	var before := [w.sky.season(), w.sky.state(100.0, 100.0), w.clock.day()]
	var saved := w.save_dict()
	cli._stop_net()
	w.game_time = 0.0
	w.load_state(saved)
	w.game_time = saved["time"]
	check([w.sky.season(), w.sky.state(100.0, 100.0), w.clock.day()] == before and w.sky.season_days == 7, "guardar y cargar no mueve el calendario")
	var farm := {"type": "huerto", "level": 1, "owner": 1, "owner_name": "x", "stock": 0.0, "items": {}, "buf": {}}
	var ft := Vector2i(6, 6)
	w._d(w.chunk_of(ft), true)["bld"][ft] = farm
	w.sky.forced_season = 0
	w.eco.produce(60.0)
	var grown := Eco.total(farm["buf"])
	w.sky.forced_season = 3
	w.eco.produce(600.0)
	check(grown > 0 and Eco.total(farm["buf"]) == grown, "el huerto para en invierno sin perder lo almacenado (%d)" % grown)
	print("fallos: ", fails)
	srv._stop_net()
	quit(1 if fails > 0 else 0)
