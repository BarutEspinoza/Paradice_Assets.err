# © 2026 Byleem Codex.
# Aspecto: los parámetros de dibujo cambian con la estación y el tiempo, los materiales se ponen donde toca y sin
# pantalla no falla nada.
#   godot --headless --path . -s tests/test_aspecto.gd
extends SceneTree

const PORT := 17802
const Estilo := preload("res://scripts/weather/estilo.gd")
const Particulas := preload("res://scripts/weather/particulas.gd")
const ClockWidget := preload("res://ui/clock_widget.gd")
var fails := 0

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

func _initialize() -> void:
	World.new_gen = 2
	_run()

func force(w: World, season: int, state: String) -> Dictionary:
	w.sky.forced_season = season
	w.sky.forced_state = state
	w.look.refresh()
	return w.look.values.duplicate()

func _run() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	m.show_menu = false
	m.render_enabled = false
	root.add_child(m)
	await process_frame
	SaveStore.root = "user://pruebas_aspecto_%d" % Time.get_ticks_usec()
	m.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Aspecto")
	await wait_secs(0.3)
	var w: World = m.world

	print("parámetros por estación y estado")
	var spring := force(w, 0, "despejado")
	var summer := force(w, 1, "despejado")
	var autumn := force(w, 2, "despejado")
	var winter := force(w, 3, "despejado")
	check(spring["season"] == Vector4(1, 0, 0, 0) and summer["season"] == Vector4(0, 1, 0, 0)
		and autumn["season"] == Vector4(0, 0, 1, 0) and winter["season"] == Vector4(0, 0, 0, 1), "cada estación tiene su tinte")
	check(spring["petals"] > 0.0 and autumn["leaves"] > 0.0 and summer["motes"] > 0.0 and winter["leaves"] == 0.0,
		"pétalos en primavera, motas en verano, hojas en otoño")
	check(winter["snow"] > 0.5 and summer["snow"] == 0.0 and autumn["snow"] == 0.0, "solo nieva el suelo en invierno (zona templada)")
	check(Estilo.target(3, "despejado", "seca", 0)["snow"] == 0.0, "en zona seca no hay nieve")
	var by := {}
	for st in Weather.data["estados"]:
		by[st] = force(w, 1, st)
	check(by["despejado"]["veil"].a == 0.0 and by["despejado"]["rain"] == 0.0 and by["despejado"]["flakes"] == 0.0, "despejado: nada")
	check(by["nublado"]["veil"].a > 0.0 and by["nublado"]["clouds"] > 0.0 and by["nublado"]["rain"] == 0.0, "nublado: velo y sombras")
	check(by["lluvia"]["rain"] > 0.0 and by["tormenta"]["rain"] > by["lluvia"]["rain"]
		and by["tormenta"]["veil"].a > by["lluvia"]["veil"].a, "tormenta: más agua y más oscuro que la lluvia")
	check(by["nieve"]["flakes"] > 0.0 and by["ventisca"]["flakes"] > by["nieve"]["flakes"] and by["ventisca"]["wind"] == 1.0, "nieve y ventisca")
	check(by["niebla"]["sight"] < by["despejado"]["sight"] * 0.5 and by["ventisca"]["sight"] <= 6.0
		and by["niebla"]["veil_far"] > 0.8 and by["ventisca"]["veil_far"] > 0.8, "niebla y ventisca acortan la vista (ventisca: 6 m)")

	print("materiales")
	w.load_around_sync(w.focus_x, w.focus_z, 1)
	var prop: SpriteActor = null
	var ground: Material = null
	for cc in w.chunks:
		for t in w.chunks[cc]["props"]:
			var a: SpriteActor = w.chunks[cc]["props"][t]
			if prop == null and a.has_meta("estilo"):
				prop = a
		var mesh: ArrayMesh = w.chunks[cc]["node"].get_child(0).mesh
		if ground == null and mesh.get_surface_count() > 0:
			ground = mesh.surface_get_material(0)
	check(ground is ShaderMaterial, "el suelo usa el material con estación")
	check(prop != null and prop.spr.material_override == prop.get_meta("estilo")[0], "los árboles y matas también")
	if prop != null:
		prop.set_see_alpha(0.35)
		Estilo.sync(prop)
		check(prop.spr.material_override == prop.get_meta("estilo")[1], "el que tapa al jugador se transparenta")
		prop.set_see_alpha(1.0)
		Estilo.sync(prop)
		check(prop.spr.material_override == prop.get_meta("estilo")[0], "y vuelve")

	print("tejados")
	var roof := BuildingMesh.material("tejado_madera", false)
	force(w, 3, "despejado")
	w.look._update_roofs()
	check(roof.next_pass is ShaderMaterial, "en invierno los tejados llevan nieve")
	force(w, 1, "despejado")
	w.look._update_roofs()
	check(roof.next_pass == null, "en verano no")

	print("sin pantalla y piezas de pantalla")
	await wait_secs(0.3)
	check(w.look.get_child_count() == 0, "sin pantalla no se crean partículas")
	if root.get_camera_3d() == null:
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 15.0
		root.add_child(cam)
		cam.current = true
	var fx := Particulas.new()
	fx.world = w
	w.look.add_child(fx)
	var clock := ClockWidget.new()
	clock.world = w
	clock.minimap = Control.new()
	root.add_child(clock.minimap)
	root.add_child(clock)
	var total := 0
	for k in Particulas.KINDS:
		total += Particulas.KINDS[k][0]
	check(total <= 2000, "máximo de partículas acotado (%d)" % total)
	for s in [[0, "niebla"], [2, "tormenta"], [3, "ventisca"], [1, "despejado"]]:
		fx.update(force(w, s[0], s[1]), 0.1)
		clock.queue_redraw()
		await process_frame
		var shown: Array = []
		for k in fx._emit:
			if fx._emit[k].visible:
				shown.append(k)
		print("       %s: %s" % [s[1], ", ".join(shown)])
		if s[1] == "tormenta":
			check("rain" in shown and "splash" in shown and "leaves" in shown, "tormenta de otoño: lluvia, salpicaduras y hojas")
		elif s[1] == "ventisca":
			check("flakes" in shown and not "rain" in shown, "ventisca: copos y no lluvia")
	check(clock.weather() == "despejado", "el reloj sabe qué tiempo hace")

	print("fallos: ", fails)
	quit(1 if fails > 0 else 0)
