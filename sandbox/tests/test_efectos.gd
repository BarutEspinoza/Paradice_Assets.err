# © 2026 Byleem Codex.
extends SceneTree
## Efectos de imagen: hierba, sombras, opciones de Ajustes. No comprueba cómo se ven (no hay pantalla).

var bad := 0
var m: Node

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("  ok " if ok else "  FALLO ") + what)
	if not ok:
		bad += 1

func wait(n: int) -> void:
	for i in n:
		await process_frame

func set_hour(h: float) -> void:
	for i in 4000:
		if absf(m.world.hora - h) < 0.2:
			return
		m.world.clock.zero -= 5.0

func grass_on(t: Vector2i) -> int:
	var n := 0
	for o in m.fx.grass_spots():
		if Vector2i(floori(o.x), floori(o.z)) == t:
			n += 1
	return n

## La hierba se hace a trozos: espera a que no falte ninguna celda.
func settle() -> void:
	for i in 2000:
		await process_frame
		if m.fx.grass_pending() == 0:
			return

func _run() -> void:
	Settings.path = "user://ajustes_efectos.cfg"
	check(Settings.data["video"]["efectos"] and Settings.data["video"]["destello"] == "redondo",
		"de fábrica: efectos encendidos y brillo redondo")
	Settings.data["video"]["destello"] = "anamorfico"
	Settings.save_file()
	Settings.load_file()
	check(Settings.data["video"]["destello"] == "anamorfico", "la opción anamórfica se guarda")
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	root.add_child(m)
	await wait(3)
	m.start_solo(1, 300.0, "Ana", Color.RED, "Efectos")
	await wait(30)
	m.world.sky.forced_state = "despejado"
	set_hour(8.0)
	await wait(20)
	await settle()
	check(m.fx.active, "activos al jugar")
	check(m.fx.grass_count() > 100, "hay hierba (%d)" % m.fx.grass_count())
	check(m.fx.shadow_count() > 0, "hay sombras de día (%d)" % m.fx.shadow_count())
	check(m.fx.rays > 0.0, "hay rayos con cielo despejado")
	var morning: float = m.fx.sun_dir.x

	# sin hierba donde se construye
	var p = m.local_player
	p.teleport(24.5, 22.5)        # junto al inicio no se puede construir
	await wait(60)
	await settle()
	var spot := Vector2i.MAX
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			var t := Vector2i(floori(p.px) + dx, floori(p.pz) + dz)
			if spot == Vector2i.MAX and grass_on(t) > 0 and m.world.can_place("antorcha", t) == "":
				spot = t
	check(spot != Vector2i.MAX, "hay una casilla con hierba donde construir")
	m.world.give(1, "antorcha", 1, true)
	m.world.srv_place("antorcha", spot.x, spot.y)
	await wait(10)
	await settle()
	check(not m.world.get_bld(spot).is_empty() and grass_on(spot) == 0, "la hierba se quita bajo lo construido")

	set_hour(17.5)
	await wait(10)
	check(m.fx.sun_dir.x > 0.0 and morning < 0.0, "las sombras cambian de lado entre la mañana y la tarde")
	var clear: float = m.fx.sun
	m.world.sky.forced_state = "lluvia"
	await wait(10)
	check(m.fx.rays == 0.0 and m.fx.sun < clear * 0.5, "con lluvia no hay rayos y la sombra se apaga")
	m.world.sky.forced_state = "despejado"
	set_hour(23.0)
	await wait(10)
	check(m.fx.sun == 0.0 and m.fx.shadow_count() == 0 and m.fx.rays == 0.0, "de noche no hay sombras ni rayos")

	Settings.data["video"]["efectos"] = false
	await wait(5)
	check(not m.fx.active and not m.fx.visible and not m.fx._layer.visible, "se apagan desde Ajustes")
	Settings.data["video"]["efectos"] = true
	await wait(5)
	check(m.fx.active, "y se vuelven a encender")
	m.back_to_menu()
	await wait(10)
	check(not m.fx.active, "en el menú no se dibujan")
	m.queue_free()
	await wait(3)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	print("FALLOS: %d" % bad)
	quit(1 if bad > 0 else 0)
