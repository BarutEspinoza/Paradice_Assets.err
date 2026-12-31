# © 2026 Byleem Codex.
# Capturas de los planos del mundo v3 (necesita pantalla, p. ej. xvfb):
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_planos.gd -- [carpeta]
extends SceneTree

const SEED := 777

var out := "res://capturas/planos/"
var main: Node
var w: WorldGen3

func _initialize() -> void:
	_run()

func shot(name: String, zoom: float = 1.0) -> void:
	var cam: Camera3D = root.get_camera_3d()
	var old := cam.size
	if zoom != 1.0:
		main.set_process(false)
		cam.size = old * zoom
	await process_frame
	await process_frame
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("captura ", name)
	cam.size = old
	main.set_process(true)

## Lleva al jugador a la casilla (coordenadas de su plano) y saca la vista normal y una de lejos.
func visit(t: Vector2i, name: String) -> void:
	var p: Player = main.local_player
	p.teleport(t.x + 0.5, t.y + 0.5)
	var at := Vector2i(t.x >> 4, t.y >> 4)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000:
		var ready := true
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				ready = ready and main.world.chunks.has(at + Vector2i(dx, dz))
		if ready:
			break
		await process_frame
	for i in 90:
		await process_frame
	await shot(name)
	await shot(name + "_lejos", 2.4)

## Primera casilla de suelo seco cerca de una posición (coordenadas de su plano).
func floor_near(c: Vector2i, open: int = 2) -> Vector2i:
	for k in 6000:
		var t := c + Vector2i(Vector2.from_angle(k * 2.39996) * sqrt(float(k)) * 1.2)
		var ok := true
		for dz in range(-open, open + 1):
			for dx in range(-open, open + 1):
				var s := w.sample2(t.x + dx, t.y + dz)
				ok = ok and s.x >= 1 and s.x <= 2 and (w.plane_of(t.x, t.y) != 0 or s.y == 0)
		if ok:
			return t
	return c

func off(plane: int) -> Vector2i:
	return WorldGen3.PLANE_OFF[plane] * WorldGen3.PLANE_S

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	out = ProjectSettings.globalize_path(out)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	main = load("res://main.tscn").instantiate()
	main.name = "Srv"
	main.show_menu = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/Srv"))
	root.add_child(main)
	await process_frame
	main.start_solo(SEED, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	await create_timer(0.5).timeout
	# el juego aún no crea mundos v3: se arranca a mano, a mediodía
	main.world.start(SEED, 250000.0, {}, main.world.game_time, {}, 3)
	w = main.world.wg
	var sink: Dictionary = w.planos.sink()
	var st: Vector2i = sink["t"]
	await visit(floor_near(st + Vector2i(0, 4), 1), "p0_sima_inicio")
	# una boca de cueva
	for k in 3000:
		var h := w.planos.hole(w, 0, k % 41 - 20, k / 41 - 30)
		if not h.is_empty() and h["kind"] == "boca":
			await visit(floor_near(h["t"] + Vector2i(1, 5), 0), "p0_boca")
			break
	await visit(floor_near(st + off(1) + Vector2i(1, 3), 0), "p1_subsuelo_sima")
	var iron: Vector2i = w.planos.start_iron(w) + off(1)
	await visit(floor_near(iron, 0), "p1_hierro")
	# plano 2: la sala con lago más cercana
	var best := floor_near(st + off(2))
	for k in 8000:
		var t := st + off(2) + Vector2i(Vector2.from_angle(k * 2.39996) * sqrt(float(k)) * 4.0)
		if w.sample2(t.x, t.y).x == 0:
			best = floor_near(t + Vector2i(0, 5), 1)
			break
	await visit(best, "p2_cavernas")
	await visit(floor_near(st + off(3) + Vector2i(40, 40), 0), "p3_profundo")
	await visit(floor_near(st + off(4) + Vector2i(30, 20), 2), "p4_corazon")
	# una excavación a mano en el subsuelo
	var base := floor_near(st + off(1) + Vector2i(40, -30), 0)
	for x in range(base.x, base.x + 40):
		if w.is_rock(x, base.y):
			for d in 7:
				w.carve(Vector2i(x + d, base.y))
			for d in 4:
				w.carve(Vector2i(x + 6, base.y - d))
			await visit(Vector2i(x + 2, base.y), "p1_excavado")
			break
	# fondos: la primera casilla de fondo de cada profundidad mar adentro
	var names := {5: "p5_arrecife", 6: "p6_algas", 7: "p7_abismo"}
	for plane in names:
		var found := Vector2i.ZERO
		for r in range(200, 40000, 60):
			for a in 48:
				var q := Vector2i(Vector2.from_angle(TAU * a / 48.0) * r)
				var s := w.sample2(q.x, q.y)
				if s.y == WorldGen.W_SEA and (s.z <= 2 if plane == 5 else s.z == plane - 3):
					found = q
					break
			if found != Vector2i.ZERO:
				break
		if found != Vector2i.ZERO:
			await visit(floor_near(found + off(plane)), names[plane])
	for j in range(-30, 30):
		var s: Dictionary = w.macro.grid_site(WorldMacro.K_WRECK, j, 3)
		if not s.is_empty():
			await visit(Vector2i(s["pos"]) + off(8), "p8_interior")
			break
	quit()
