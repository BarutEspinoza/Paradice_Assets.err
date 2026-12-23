# © 2026 Byleem Codex.
# Capturas de animaciones y equipo (necesita pantalla, p. ej. xvfb):
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_anim.gd
extends "res://tools/capturas.gd"

var m: Node
var p: Player

## Congela al jugador en el instante `t` de la accion en curso y captura con zoom.
func shot_action(name: String, t: float, factor: float = 0.45) -> void:
	var t0 := Time.get_ticks_msec()
	while p.action_t < t and Time.get_ticks_msec() - t0 < 4000:
		await process_frame
	await process_frame
	await freeze(name, factor)

func freeze(name: String, factor: float = 0.45) -> void:
	p.set_physics_process(false)
	var others: Array = m.players.get_children()
	for o in others:
		o.set_process(false)
	await shot_zoom(m, name, factor)
	for o in others:
		o.set_process(true)
	p.set_physics_process(true)

func rest() -> void:
	p.injected.clear()
	p.injected_dir = Vector2.ZERO
	await create_timer(1.2).timeout

func _run() -> void:
	root.size = Vector2i(1280, 720)
	m = make_main("Srv", true)
	await process_frame
	m.host_game(17791, 2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	await wait_chunks(m, 30)
	p = m.local_player
	m.hud.craft_panel.visible = false
	var wg: WorldGen = m.world.wg
	# claro llano cerca del inicio
	var spot := Vector2(0.5, 3.5)
	var best := 1 << 30
	for k in 3000:
		var tx := int(cos(k * 0.7) * (8.0 + k * 0.1))
		var tz := int(sin(k * 0.7) * (8.0 + k * 0.1))
		var lv := wg.level(tx, tz)
		var cost := 0
		for dx in range(-6, 7):
			for dz in range(-3, 10):
				var near := absi(dx) <= 3 and absi(dz) <= 2
				if near and (wg.level(tx + dx, tz + dz) != lv or wg.is_water_tile(tx + dx, tz + dz, lv) or wg.ramp_at(tx + dx, tz + dz, lv) != WorldGen.NONE_RAMP):
					cost += 100000
				var pr: Dictionary = wg.prop_at(tx + dx, tz + dz)
				if not pr.is_empty():
					if pr["kind"] == "tree":
						cost += 1000
					elif near:
						cost += 50
		if cost < best:
			best = cost
			spot = Vector2(tx + 0.5, tz + 0.5)
			if cost == 0:
				break
	print("claro ", spot, " coste ", best)
	p.teleport(spot.x, spot.y)
	await wait_chunks(m, 40)
	for id in [["main_hand", "sword"], ["off_hand", "shield_heater"], ["head", "helmet"], ["body", "plate"], ["back", "cape"]]:
		p.equip(id[0], id[1])
	await rest()
	p.facing = 0.6
	await freeze("20_equipo_completo", 0.3)
	# salto
	p.injected_dir = Vector2(1, 0)
	await create_timer(0.3).timeout
	p.injected["saltar"] = true
	var t0 := Time.get_ticks_msec()
	while (p.st.grounded or p.st.vy > 1.0) and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	await freeze("21_salto")
	await rest()
	p.teleport(spot.x - 2.0, spot.y)
	await rest()
	p.injected_dir = Vector2(1, 0)
	await create_timer(0.3).timeout
	p.injected["rodar"] = true
	await process_frame
	await physics_frame
	await physics_frame
	p.injected.erase("rodar")
	await shot_action("22_voltereta", 0.22)
	await rest()
	p.teleport(spot.x, spot.y)
	await rest()
	p.facing = 1.2
	p.request_attack()
	await shot_action("23_tajo_1", 0.17, 0.35)
	p.request_attack()
	t0 = Time.get_ticks_msec()
	while p.action != "attack_slash2" and Time.get_ticks_msec() - t0 < 2000:
		await process_frame
	await shot_action("24_tajo_2", 0.18, 0.35)
	await rest()
	p.facing = 0.7
	p.injected["bloquear"] = true
	await create_timer(0.5).timeout
	await freeze("25_bloqueo", 0.3)
	await rest()
	# escalar una terraza
	var ledge := _find_ledge(wg)
	if ledge.x != INF:
		p.teleport(ledge.x, ledge.y)
		await wait_chunks(m, 40)
		await rest()
		p.facing = PI
		p.injected_dir = Vector2(0, -1)
		await create_timer(0.1).timeout
		p.injected["saltar"] = true
		await create_timer(0.05).timeout
		await shot_action("26_trepar", 0.3)
		await rest()
	# minar
	var rock := _find_prop(wg, "rock")
	p.teleport(rock.x - 0.5, rock.y + 0.6)
	await wait_chunks(m, 40)
	p.equip("main_hand", "pickaxe")
	p.equip("head", "miner")
	await rest()
	var list: Array = m.world.props_near(p.px, p.pz, 3.5)
	for e in list:
		if e["kind"] == "rock":
			m._act(e)
			break
	await shot_action("27_minando", p._event_t - 0.02, 0.35)
	await rest()
	# dos jugadores con equipo distinto
	p.teleport(spot.x, spot.y)
	var c := make_main("Cli", false)
	await process_frame
	c.world.visible = false
	c.players.visible = false
	c.join_game("127.0.0.1", 17791, "Amiga", Color(0.4, 0.6, 1.0))
	t0 = Time.get_ticks_msec()
	while (c.local_player == null or m.players.get_child_count() < 2) and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	await create_timer(0.5).timeout
	var q: Player = c.local_player
	q.teleport(spot.x + 1.8, spot.y)
	q.equip("main_hand", "staff")
	q.equip("off_hand", "")
	q.equip("head", "wizard")
	q.equip("body", "leather")
	q.equip("back", "backpack")
	p.equip("main_hand", "sword")
	p.equip("head", "helmet")
	await wait_chunks(m, 40)
	await create_timer(1.0).timeout
	q.facing = -0.4
	p.facing = 0.4
	await create_timer(0.3).timeout
	await freeze("28_dos_jugadores_equipo", 0.35)
	c._stop_net()
	c.queue_free()
	await create_timer(0.3).timeout
	m._toggle_equipment()
	await create_timer(0.3).timeout
	await shot("29_panel_equipo")
	m._toggle_equipment()
	# rendimiento: corriendo, con capas
	var tc := Time.get_ticks_usec()
	for i in 20:
		CharLayers.compose(p.info, p.loadout, "run")
	print("componer 'run': %.2f ms" % ((Time.get_ticks_usec() - tc) / 20000.0))
	p.injected_dir = Vector2(1, 0.3)
	await create_timer(3.0).timeout
	print("FPS ", Engine.get_frames_per_second())
	print("VRAM texturas MB ", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)
	m.queue_free()
	await process_frame
	quit(0)

func _find_prop(wg: WorldGen, kind: String) -> Vector2i:
	for r in range(5, 200):
		for k in 360:
			var tx := int(r * cos(k * PI / 180.0))
			var tz := int(r * sin(k * PI / 180.0))
			var pr := wg.prop_at(tx, tz)
			if pr.is_empty() or pr["kind"] != kind or wg.is_water_tile(tx - 1, tz, wg.level(tx - 1, tz)) or wg.level(tx - 1, tz) != wg.level(tx, tz):
				continue
			var clear := true
			for dx in range(-5, 6):
				for dz in range(-2, 10):
					var o: Dictionary = wg.prop_at(tx + dx, tz + dz)
					if not o.is_empty() and o["kind"] == "tree":
						clear = false
			if clear:
				return pr["t"]
	return Vector2i.ZERO

## Punto al sur de un escalon de un nivel (mirando al norte).
func _find_ledge(wg: WorldGen) -> Vector2:
	var s := Movement.State.new()
	for k in 4000:
		var tx := int(cos(k * 0.7) * (10.0 + k * 0.05))
		var tz := int(sin(k * 0.7) * (10.0 + k * 0.05))
		Movement.place(wg, s, tx + 0.5, tz + 0.6)
		if wg.level(tx, tz - 1) != wg.level(tx, tz) + 1 or Movement.ledge_ahead(wg, s, Vector2(0, -1)).is_empty():
			continue
		var clear := true
		for dx in range(-2, 3):
			for dz in range(-3, 9):
				var pr: Dictionary = wg.prop_at(tx + dx, tz + dz)
				if not pr.is_empty() and pr["kind"] == "tree":
					clear = false
		if clear:
			return Vector2(tx + 0.5, tz + 0.6)
	return Vector2(INF, INF)
