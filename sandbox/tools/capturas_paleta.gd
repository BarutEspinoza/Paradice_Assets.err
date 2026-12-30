# © 2026 Byleem Codex.
# Mismos lugares antes y después de cambiar el color (paisaje, pueblo de bloques y personaje):
#   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . -s tools/capturas_paleta.gd -- --salida=/ruta/
extends "res://tools/capturas_construir.gd"

func _run() -> void:
	var dir := "user://paleta/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--salida="):
			dir = a.trim_prefix("--salida=")
	DirAccess.make_dir_recursive_absolute(dir)
	out = dir
	root.size = Vector2i(1280, 720)
	SaveStore.root = "user://capturas_paleta_%d" % Time.get_ticks_usec()
	m = load("res://main.tscn").instantiate()
	m.show_menu = false
	root.add_child(m)
	await process_frame
	m.start_solo(2024, 62500.0, "Byleem", Color(0.95, 0.35, 0.35))
	w = m.world
	p = m.local_player
	await settle()
	m.hud.help_lbl.visible = false
	InputHints.gamepad = false
	# pueblo de bloques: dos casas y una cerca en la pradera del inicio
	o = Vector2i(-7, 4)
	stock()
	clear_area(o + Vector2i(8, 3), 11)
	await go(2.5, 7.5, PI)
	for x in 5:
		for z in 4:
			put("suelo", x, -1, z)
	floor_and_walls("madera", 5, 4, 1, 2, [])
	floor_and_walls_second("madera")
	put("puerta", 2, 0, 3)
	gable("madera", 5)
	o = Vector2i(1, 3)
	await go(3.0, 8.0, PI)
	floor_and_walls("piedra", 6, 5, 3, 2, [Vector2i(1, 4), Vector2i(4, 4)])
	put("puerta", 2, 0, 4, "madera")
	for x in 6:
		for z in 5:
			put("tejado", x, 3, z, "ladrillo")
	for x in range(-2, 7):
		put("cerca", x, 0, 7)
	m.zoom = 2
	await go(-1.0, 6.5, PI)
	await settle()
	await shot("pueblo")
	# personaje de cerca
	m.zoom = 5
	await go(-1.0, 6.5, 0.0)
	await settle()
	await shot("personaje")
	# paisajes
	m.zoom = 3
	for bname in ["bosque", "nieve", "playa"]:
		var spot := find_spot(w.wg, bname)
		p.teleport(spot.x, spot.y)
		p.facing = 0.0
		await settle()
		await shot("paisaje_" + bname)
	quit()

func settle() -> void:
	var t0 := Time.get_ticks_msec()
	while w.chunks.size() < 40 and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	for i in 90:
		await process_frame

## Sitio del bioma con varios niveles cerca y pocos árboles (igual que en capturas.gd).
func find_spot(wg: WorldGen, bname: String) -> Vector2:
	var want: int = wg.biome_ids.find(bname)
	var best := Vector2(0.5, 0.5)
	var best_score := -1000
	var found := 0
	for k in 20000:
		var tx := int(cos(k * 0.71) * (40.0 + k * 0.6))
		var tz := int(sin(k * 0.71) * (40.0 + k * 0.6))
		var bi: int = wg.art_of(wg.sample2(tx, tz)) if wg.gen >= 2 else wg.biome_index(tx, tz)
		if bi != want or wg.is_water_tile(tx, tz, wg.level(tx, tz)):
			continue
		found += 1
		if found > 150:
			break
		var lv := {}
		var trees := 0
		for dx in range(-7, 8):
			for dz in range(-6, 7):
				lv[wg.level(tx + dx, tz + dz)] = true
				var pr: Dictionary = wg.prop_at(tx + dx, tz + dz)
				if not pr.is_empty() and pr["kind"] == "tree":
					trees += 1
		var sc: int = mini(lv.size(), 4) * 8 - trees
		if sc > best_score:
			best_score = sc
			best = Vector2(tx + 0.5, tz + 0.5)
	return best
