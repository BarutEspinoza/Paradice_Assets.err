# © 2026 Byleem Codex.
# Reloj: avanza, se guarda y es igual en anfitrión y cliente.
#   godot --headless --path . -s tests/test_reloj.gd
extends SceneTree

const PORT := 17793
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
	check(is_equal_approx(Clock.hour_at(0.0), 8.0) and is_equal_approx(Clock.hour_at(60.0), 9.0), "empieza a las 08:00 y una hora de juego dura 1 minuto")
	check(is_equal_approx(Clock.hour_at(Clock.DAY_S), 8.0), "un día completo dura 24 minutos")
	check(not Clock.is_night(19.9) and Clock.is_night(20.0) and Clock.is_night(5.9) and not Clock.is_night(6.0), "noche de 20:00 a 06:00")
	check(Clock.is_dusk(18.0) and not Clock.is_dusk(20.0), "atardecer de 18:00 a 20:00")
	check(Clock.day_at(0.0) == 1 and Clock.day_at(12.0 * 60.0) == 1 and Clock.day_at(22.0 * 60.0) == 2, "el día cambia a las 06:00")

	var srv := make_main("Srv")
	await process_frame
	SaveStore.root = "user://pruebas_reloj_%d" % Time.get_ticks_usec()
	srv.host_game(PORT, 5, 62500.0, "Anfitrion", Color.RED, "Reloj")
	await wait_secs(0.3)
	var w: World = srv.world
	var h0 := w.hora
	await wait_secs(2.0)
	check(w.hora > h0 + 0.02 and w.hora < h0 + 0.1, "el reloj avanza (%.3f -> %.3f)" % [h0, w.hora])
	w.game_time += 13.0 * 60.0       # a las 21:00
	var cli := make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing, 10.0), "el cliente entra")
	await wait_secs(1.0)
	check(absf(cli.world.hora - w.hora) < 0.02 and Clock.is_night(cli.world.hora), "misma hora en anfitrión y cliente (%.2f / %.2f)" % [w.hora, cli.world.hora])
	await wait_secs(6.0)
	check(absf(cli.world.hora - w.hora) < 0.02, "siguen iguales tras 6 s (%.3f / %.3f)" % [w.hora, cli.world.hora])

	var d := w.save_dict()
	var saved_h := w.hora
	cli._stop_net()
	w.game_time = 0.0
	w.load_state(d)
	w.game_time = d["time"]
	check(absf(w.hora - saved_h) < 0.01, "la hora se guarda y se recupera (%.2f)" % w.hora)
	w.load_state({"time": 5000.0})
	w.game_time = 5000.0
	check(is_equal_approx(w.hora, 8.0), "una partida sin reloj abre a las 08:00")
	print("fallos: ", fails)
	srv._stop_net()
	quit(1 if fails > 0 else 0)
