# © 2026 Byleem Codex.
# Capturas de las estaciones y el tiempo en el mismo sitio (casa con tejado, árboles) y coste por fotograma:
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_clima.gd -- --salida=/ruta/
# Opcional: --solo=1,5 (solo esos números) y --sin-coste.
extends "res://tools/capturas_noche.gd"

## [nombre, estación, estado, hora]
const SHOTS := [
	["1_primavera", 0, "despejado", 12.0], ["2_verano", 1, "despejado", 12.0], ["3_otono", 2, "despejado", 12.0],
	["4_invierno", 3, "despejado", 12.0], ["5_lluvia", 1, "lluvia", 12.0], ["6_tormenta_noche", 2, "tormenta", 23.0],
	["7_ventisca", 3, "ventisca", 12.0], ["8_niebla", 0, "niebla", 9.0], ["9_nieve", 3, "nieve", 12.0],
	["10_nublado", 1, "nublado", 12.0], ["11_invierno_noche", 3, "despejado", 23.0],
]

func _run() -> void:
	var dir := "user://clima/"
	var only: Array = []
	var cost := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			dir = a.trim_prefix("--salida=")
		elif a.begins_with("--solo="):
			only = Array(a.trim_prefix("--solo=").split(","))
		elif a == "--sin-coste":
			cost = false
	DirAccess.make_dir_recursive_absolute(dir)
	out = dir
	root.size = Vector2i(1280, 720)
	SaveStore.root = "user://capturas_clima_%d" % Time.get_ticks_usec()
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	root.add_child(m)
	await process_frame
	m.start_solo(2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	w = m.world
	p = m.local_player
	var t0 := Time.get_ticks_msec()
	while w.chunks.size() < 40 and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	for i in 90:
		await process_frame
	m.hud.help_lbl.visible = false
	InputHints.gamepad = false
	o = Vector2i(-7, 4)
	stock()
	clear_area(o + Vector2i(5, 5), 5)
	await go(3.0, 8.0, PI)
	floor_and_walls("madera", 5, 4, 1, 2, [])
	floor_and_walls_second("madera")
	put("puerta", 2, 0, 3)
	gable("madera", 5)
	for x in range(-2, 7):
		put("cerca", x, 0, 8)
	m.zoom = 2
	await go(7.5, 6.0, 0.0)
	print("zona ", w.sky.zone(w.focus_x, w.focus_z))
	for s in SHOTS:
		if not only.is_empty() and not only.has(String(s[0]).get_slice("_", 0)):
			continue
		force(s[1], s[2])
		if s[2] == "tormenta":
			w.look._fx._next_bolt = 1000.0
		await at_hour(s[3], s[0])
	if only.is_empty() or only.has("12"):      # misma vista girada: cada árbol conserva su color
		force(2, "despejado")
		m.rotate_camera(1)
		await create_timer(0.6).timeout
		await at_hour(12.0, "12_otono_girada")
		m.rotate_camera(-1)
		await create_timer(0.6).timeout
	if cost:
		await measure_cost()
	quit()

func force(season: int, state: String) -> void:
	w.sky.forced_season = season
	w.sky.forced_state = state
	w.look.refresh()

## Milisegundos por fotograma (media de 90, sin vsync) y llamadas de dibujo, con y sin lo nuevo.
func measure_cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	w.game_time = w.clock.zero + fposmod(12.0 - Clock.START_H, 24.0) * Clock.DAY_S / 24.0
	for s in [[1, "despejado"], [2, "despejado"], [3, "despejado"], [1, "tormenta"], [3, "ventisca"], [0, "niebla"]]:
		force(s[0], s[1])
		for i in 30:
			await process_frame
		var t0 := Time.get_ticks_usec()
		for i in 90:
			await process_frame
		var ms := (Time.get_ticks_usec() - t0) / 90000.0
		print("coste %s %s: %.1f ms/fotograma, %d llamadas de dibujo" % [Weather.season_name(s[0]), s[1], ms,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	# parte de CPU: la de cada fotograma (parámetros, partículas y revisar los props cercanos)
	force(3, "ventisca")
	var c0 := Time.get_ticks_usec()
	for i in 1000:
		w.look._process(0.016)
	var per := (Time.get_ticks_usec() - c0) / 1000.0
	var near: Array = []
	for cc in w.chunks:
		if maxi(absi(cc.x - floori(w.focus_x / World.CS)), absi(cc.y - floori(w.focus_z / World.CS))) <= World.ANIM_R:
			near.append_array(w.chunks[cc]["props"].values())
	c0 = Time.get_ticks_usec()
	for i in 100:
		for a in near:
			World.Estilo.sync(a)
	print("coste CPU: estilo y partículas %.0f µs/fotograma; revisar %d props %.0f µs/fotograma" % [per, near.size(),
		(Time.get_ticks_usec() - c0) / 100.0])
	# referencia: sin materiales de estación ni partículas
	force(1, "despejado")
	w.look.process_mode = Node.PROCESS_MODE_DISABLED
	w.look._fx.hide_all()
	var t0 := Time.get_ticks_usec()
	for i in 30:
		await process_frame
	strip(w)
	for i in 30:
		await process_frame
	t0 = Time.get_ticks_usec()
	for i in 90:
		await process_frame
	print("coste referencia sin lo nuevo: %.1f ms/fotograma" % ((Time.get_ticks_usec() - t0) / 90000.0))
	await shot("0_referencia_sin_estilo")

## Devuelve los materiales originales (solo para medir y comparar).
func strip(n: Node) -> void:
	if n is SpriteActor and n.has_meta("estilo"):
		n.spr.material_override = null
	elif n is MeshInstance3D and n.mesh is ArrayMesh:
		for i in n.mesh.get_surface_count():
			var mt: Material = n.mesh.surface_get_material(i)
			if mt is ShaderMaterial:
				var st := StandardMaterial3D.new()
				st.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				st.cull_mode = BaseMaterial3D.CULL_DISABLED
				st.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				st.vertex_color_use_as_albedo = true
				st.albedo_texture = mt.get_shader_parameter("tex")
				var code: String = mt.shader.code
				st.texture_repeat = code.contains("repeat_enable")
				if code.contains("ALPHA = t.a"):
					st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				elif code.contains("t.a < 0.45"):
					st.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					st.alpha_scissor_threshold = 0.45
				n.mesh.surface_set_material(i, st)
	for c in n.get_children():
		strip(c)
