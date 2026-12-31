# © 2026 Byleem Codex.
# Luz: radio de cada luz colocada, al quitarla, en anfitrión y cliente, sin pantalla.
#   godot --headless --path . -s tests/test_luz.gd
extends SceneTree

const PORT := 17794
const RADIOS := {"antorcha": 5.0, "fogata": 7.0, "farol": 8.0}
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

## Coloca o quita (type "") como lo hace el servidor: en los diffs y avisando a todos. Lejos de los chunks dibujados.
func put(w: World, t: Vector2i, type: String) -> void:
	var b := {}
	if type == "":
		w._d(w.chunk_of(t))["bld"].erase(t)
	else:
		b = {"type": type, "level": 1, "owner": 1, "owner_name": "Anfitrion", "stock": 0.0, "items": {}, "buf": {}}
		w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])

## Dentro del radio en los cuatro lados y en diagonal, y fuera justo después.
func lit_to(w: World, t: Vector2i, r: float) -> bool:
	var c := Vector2(t.x + 0.5, t.y + 0.5)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, 1).normalized(), Vector2(-1, -1).normalized()]:
		if not w.lights.is_lit(c + d * (r - 0.05)) or w.lights.is_lit(c + d * (r + 0.05)):
			return false
	return w.lights.is_lit(c)

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var srv := make_main("Srv")
	await process_frame
	SaveStore.root = "user://pruebas_luz_%d" % Time.get_ticks_usec()
	srv.host_game(PORT, 5, 62500.0, "Anfitrion", Color.RED, "Luz")
	await wait_secs(0.3)
	var w: World = srv.world
	var spots := {"antorcha": Vector2i(1000, 1000), "fogata": Vector2i(-1500, 7), "farol": Vector2i(31, -2000)}
	check(not w.lights.is_lit(Vector2(1000.5, 1000.5)), "sin luces = false")
	for type in spots:
		put(w, spots[type], type)
	check(not w.chunks.has(w.chunk_of(spots["antorcha"])), "el chunk de la antorcha no está dibujado")
	for type in RADIOS:
		check(is_equal_approx(w.lights.radius_of(type), RADIOS[type]), "%s: radio %d m en luz.json" % [type, RADIOS[type]])
		check(lit_to(w, spots[type], RADIOS[type]), "anfitrión: %s alumbra hasta %d m y no más" % [type, RADIOS[type]])
	put(w, Vector2i(200, 200), "cofre")
	check(not w.lights.is_lit(Vector2(200.5, 200.5)), "un cofre no da luz")

	var cli := make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing, 10.0), "el cliente entra")
	await wait_secs(0.5)
	var c: World = cli.world
	for type in RADIOS:
		check(lit_to(c, spots[type], RADIOS[type]), "cliente que entra después: %s alumbra igual" % type)
	var late := Vector2i(400, -400)
	put(w, late, "farol")
	check(await wait_until(func(): return c.lights.is_lit(Vector2(400.5, -399.5)), 5.0), "una luz colocada se ve en el cliente")
	for type in spots:
		put(w, spots[type], "")
		var at := Vector2(spots[type].x + 0.5, spots[type].y + 0.5)
		check(not w.lights.is_lit(at), "anfitrión: al quitar %s = false" % type)
		check(await wait_until(func(): return not c.lights.is_lit(at), 5.0), "cliente: al quitar %s = false" % type)

	var t0 := Time.get_ticks_usec()
	for i in 2000:
		put_quiet(w, Vector2i(2000 + (i % 50) * 3, (i / 50) * 3), "antorcha")
	w.buildings_changed.emit()
	w.lights.is_lit(Vector2.ZERO)
	var built := (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	var hits := 0
	for i in 10000:
		hits += int(w.lights.is_lit(Vector2(2000 + (i % 100), (i / 100))))
	var us := (Time.get_ticks_usec() - t0) / 10000.0
	check(hits > 0 and us < 20.0, "10000 consultas con 2000 antorchas: %.2f us cada una (índice en %.0f ms)" % [us, built])

	var day := w.lights.sky_color(12.0)
	var night := w.lights.sky_color(23.0)
	var dusk := w.lights.sky_color(19.0)
	check(day.is_equal_approx(Color.WHITE), "de día no se oscurece")
	check(night.get_luminance() > 0.1 and night.get_luminance() < 0.3, "de noche muy oscuro, no negro (%.2f)" % night.get_luminance())
	check(dusk.r > dusk.g and dusk.g > dusk.b and dusk.get_luminance() > night.get_luminance(), "a las 19:00 tinte naranja")
	var step := 0.0
	for i in 2400:
		var a := w.lights.sky_color(i / 100.0)
		var b := w.lights.sky_color(fmod((i + 1) / 100.0, 24.0))
		step = maxf(step, absf(a.get_luminance() - b.get_luminance()))
	check(step < 0.02, "el cielo cambia sin saltos (máximo %.4f cada 0,01 h)" % step)

	cli._stop_net()
	srv._stop_net()
	print("fallos: ", fails)
	quit(1 if fails > 0 else 0)

func put_quiet(w: World, t: Vector2i, type: String) -> void:
	w._d(w.chunk_of(t), true)["bld"][t] = {"type": type}
