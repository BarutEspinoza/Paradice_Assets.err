# © 2026 Byleem Codex.
# Integración de la etapa 4 (carril 4-I): los mundos nuevos son v3, partida v6 real migrada a la 7, anfitrión y
# cliente bajan y suben, oscuridad y capas coherentes, guardar y cargar.
#   godot --headless --path . -s tests/test_v3.gd
extends SceneTree

const PORT := 17815
const SEED := 2026
const V6 := "res://tests/fixtures/mundo_v6.dat"   # guardada por el juego de la versión 6 (cofre, antorcha, cama y oveja)

var fails := 0
var srv: Node
var cli: Node
var w: World
var cw: World
var p: Player
var cp: Player
var sp: Player
var cid := 0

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

func phys(n: int) -> void:
	for i in n:
		await physics_frame

func _initialize() -> void:
	SaveStore.root = "user://pruebas_v3_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	check(World.new_gen == 3 and World.new_radius() == 250000.0, "los mundos nuevos son v3 de 250 km de radio")
	await old_save()
	await net_setup()
	await down_and_up()
	await layers_rules()
	hemispheres()
	await home_from_the_sea()
	await persistence()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

# ------------------------------------------------------------------ partida v6 real
func old_save() -> void:
	var f := FileAccess.open(V6, FileAccess.READ)
	f.get_32()
	f.seek(0)
	var raw: Dictionary = f.get_var()
	f.close()
	check(int(raw["version"]) == 6 and int(raw["gen"]) == 2, "la partida de ejemplo es de la versión 6, generador v2")
	DirAccess.make_dir_recursive_absolute(SaveStore.dir_of("Seis"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(V6), ProjectSettings.globalize_path(SaveStore.dir_of("Seis") + "/mundo.dat"))
	var d := SaveStore.load_world("Seis")
	var same := true
	for k in raw:
		same = same and (k == "version" or d.get(k) == raw[k])
	check(int(d.get("version", 0)) == SaveStore.VERSION and same, "se abre en la versión actual sin cambiar nada de lo que había")
	check(FileAccess.file_exists(SaveStore.dir_of("Seis") + "/mundo.v6.bak"), "queda copia intacta de la v6")
	# una v6 sin las claves nuevas: solo se añaden vacías
	var bare := raw.duplicate(true)
	for k in ["ruins", "maps", "quests", "boats", "mounts"]:
		bare.erase(k)
	var m7 := SaveStore.migrate(bare.duplicate(true))
	var added: Array = m7.keys().filter(func(k): return not bare.has(k))
	added.sort()
	check(added == ["achievements", "air", "boats", "bosses", "caravans", "factions", "maps", "militia", "mounts", "npcs", "project", "quests", "raids", "ruins", "travel", "villages"] and added.all(func(k): return m7[k].is_empty()), "la migración solo añade claves vacías %s" % [added])
	var m := make_main("Viejo")
	await process_frame
	m.start_solo(1, 250000.0, "Ana", Color.RED, "Seis")
	await phys(10)
	var ow: World = m.world
	var types: Array = ow.all_buildings().map(func(e): return e[1]["type"])
	types.sort()
	check(ow.gen == 2 and ow.radius == 62500.0 and ow.seed_value == 1234 and not ow.wg is WorldGen3, "carga con su generador v2 y su radio")
	check(types == ["antorcha", "cama", "cofre"] and ow.animals.save_data()["list"].size() == 1, "cofre, antorcha, cama y oveja siguen")
	m.save_game()
	var again := SaveStore.load_world("Seis")
	check(int(again["gen"]) == 2 and int(again["version"]) == SaveStore.VERSION, "se guarda como v2 en el formato actual")
	m.back_to_menu()
	m.queue_free()
	await phys(3)

# ------------------------------------------------------------------ mundo nuevo, anfitrión y cliente
func net_setup() -> void:
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	var t0 := Time.get_ticks_msec()
	srv.host_game(PORT, SEED, World.new_radius(), "Anfitrion", Color.RED, "Grande")
	print("  dato crear el mundo v3 en el anfitrión: %d ms" % (Time.get_ticks_msec() - t0))
	await phys(5)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and cli.local_player != null and srv.players.get_child_count() == 2, 20.0), "anfitrión y cliente dentro")
	w = srv.world
	cw = cli.world
	p = srv.local_player
	cp = cli.local_player
	cid = cp.peer_id
	sp = srv.players.get_node(str(cid))
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false
	check(w.wg is WorldGen3 and cw.wg is WorldGen3 and w.radius == 250000.0 and cw.radius == 250000.0, "mundo nuevo v3 en los dos")
	check(SaveStore.load_world("Grande").get("gen", 0) == 3, "se guarda como v3")

# ------------------------------------------------------------------ bajar y subir
var hole := Vector2i.ZERO
var top := Vector2.ZERO
var rock := Vector2i.ZERO

func use(plane: int) -> bool:
	cw.layers.ask("srv_use_hole", [hole.x, hole.y])
	return await wait_until(func(): return w.wg.plane_of(sp.px, sp.pz) == plane and cw.wg.plane_of(cp.px, cp.pz) == plane, 6.0)

func cgo(at: Vector2) -> void:
	cp.teleport(at.x, at.y)
	await wait_until(func(): return Vector2(sp.px, sp.pz).distance_to(at) < 0.6, 5.0)

func down_and_up() -> void:
	var sink: Dictionary = (w.wg as WorldGen3).planos.sink()
	hole = sink["t"]
	top = Vector2(hole) + Vector2(-0.6, 1.0)
	await cgo(top)
	w.give(cid, "cuerda", 1, true)
	w.give(cid, "anclaje", 1, true)
	cw.layers.ask("srv_equip", [hole.x, hole.y, "cuerda"])
	check(await wait_until(func(): return cw.layers.hole_near(cp.px, cp.pz).get("eq", "") == "cuerda", 4.0), "el cliente pone la cuerda en la sima")
	w.inv[cid]["bag"] = ""
	check(await use(1), "el cliente baja al Subsuelo")
	check(cp.hp == 100.0, "sin daño")

# ------------------------------------------------------------------ coherencia de las capas
func layers_rules() -> void:
	var at := Vector2(cp.px, cp.pz)
	var lum := func(c: Color) -> float: return c.get_luminance()
	var noon: Color = cw.lights.ambient_at(top.x, top.y, 12.0)
	check(noon == cw.lights.sky_color(12.0) and lum.call(cw.lights.ambient_at(at.x, at.y, 12.0)) < 0.2, "arriba es de día y abajo está oscuro a mediodía")
	var deep: Array = w.wg.to_plane(0.0, 0.0, 3)
	var sea: Array = w.wg.to_plane(0.0, 0.0, 7)
	check(lum.call(cw.lights.ambient_at(deep[0], deep[1], 12.0)) < 0.05, "el Profundo, casi negro")
	check(lum.call(cw.lights.ambient_at(sea[0], sea[1], 12.0)) < 0.35 and lum.call(cw.lights.ambient_at(sea[0], sea[1], 0.0)) < lum.call(cw.lights.ambient_at(sea[0], sea[1], 12.0)),
		"el fondo está oscuro, y más de noche")
	check(not w.sky.outdoors(at.x, at.y) and w.sky.state(at.x, at.y) == "despejado" and w.get_node("Birds").current(at).is_empty()
		and w.get_node("Birds").current(Vector2(sea[0], sea[1])).is_empty(), "abajo ni clima ni aves")
	# rocas: ni construir, ni cavar, ni aparecer encima
	var wall := Vector2i.MAX
	var floor_t := Vector2i.MAX
	var c := Vector2i(floori(at.x), floori(at.y))
	for r in range(1, 40):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := c + Vector2i(dx, dz)
				if wall == Vector2i.MAX and w.wg.is_rock(t.x, t.y):
					wall = t
				elif floor_t == Vector2i.MAX and r > 3 and not w.wg.solid_tile(t.x, t.y) and w.can_place("antorcha", t) == "":
					floor_t = t
		if wall != Vector2i.MAX and floor_t != Vector2i.MAX:
			break
	rock = wall
	check(w.can_place("antorcha", wall) == "Es roca maciza" and w.eco.can_dig(wall) == "Es roca maciza"
		and w.building.can_place("muro", Vector3i(wall.x, 0, wall.y)) == "Es roca maciza", "sobre la roca no se construye ni se cava")
	check(floor_t != Vector2i.MAX, "en el suelo de la capa sí se pone una antorcha")
	check(w.enemies.can_spawn_at("lobo", Vector2(floor_t) + Vector2(0.5, 0.5)) == "capa" and w.enemies.can_spawn_at("limo", Vector2(floor_t) + Vector2(0.5, 0.5)) != "capa",
		"abajo no aparecen lobos; limos sí pueden")
	check(w.enemies.can_spawn_at("limo", Vector2(sea[0], sea[1])) == "capa", "en el fondo del mar no aparece nada de tierra")
	check(not w.animals._free_spot(Vector2(wall) + Vector2(0.5, 0.5)) and w.animals.kinds_for(w.animals.pens.region(floor_t)).is_empty(), "no salen animales salvajes abajo")
	w.give(cid, "pico_piedra", 1, true)
	await cgo(Vector2(floor_t) + Vector2(0.5, 0.5))
	w.layers.carve([rock])
	check(await wait_until(func(): return cw.layers.is_carved(rock), 5.0), "lo excavado lo ven los dos")

# ------------------------------------------------------------------ hemisferios
func hemispheres() -> void:
	var c: Vector2i = (w.wg as WorldGen3).center
	var north := Vector2(c.x, c.y - 100000)
	var south := Vector2(c.x, c.y + 100000)
	w.sky.forced_season = -1
	var sn: int = w.sky.season_at(north.x, north.y)
	check(w.sky.season_at(south.x, south.y) == (sn + 2) % 4 and w.sky.season_at(c.x, c.y) == 0, "norte y sur al revés, centro en primavera")
	# en el invierno de calendario (día 22 con estaciones de 7) el oso hiberna al norte y no al sur
	var zero := w.clock.zero
	w.clock.zero -= 22 * Clock.DAY_S
	var day := w.clock.day()
	check(w.sky.season() == 3 and day >= 3, "invierno en el norte (día %d)" % day)
	check(w.enemies.can_spawn_at("oso", north) == "hiberna" and w.enemies.can_spawn_at("oso", south) != "hiberna", "el oso hiberna según su hemisferio")
	w.clock.zero = zero

# ------------------------------------------------------------------ «Volver a mi cama» desde el fondo
func home_from_the_sea() -> void:
	var bed: Variant = null
	for a in 64:
		for r in range(200, 8000, 40):
			var q := Vector2.from_angle(TAU * a / 64.0) * r
			if w.wg.sample2(floori(q.x), floori(q.y)).y == WorldGen.W_SEA:
				bed = Diving.seabed(w.wg, q, 1)
				break
		if bed != null:
			break
	var back := Vector2(p.px, p.pz)
	p.teleport(bed.x, bed.y)
	check(await wait_until(func(): return w.diving.divers.has(1), 6.0), "en el fondo se está buceando")
	srv.go_home()
	await phys(30)
	check(w.wg.plane_of(p.px, p.pz) == 0 and not w.diving.divers.has(1) and w.diving.mine.is_empty(), "al volver a casa ya no se bucea ni falta aire")
	p.teleport(back.x, back.y)

# ------------------------------------------------------------------ guardar y cargar
func persistence() -> void:
	var at := Vector2(cp.px, cp.pz)
	await wait_until(func(): return Vector2(sp.px, sp.pz).distance_to(at) < 0.3, 5.0)
	srv.save_game()
	var data := SaveStore.load_world("Grande")
	check(int(data["version"]) == SaveStore.VERSION and int(data["gen"]) == 3 and data["radius"] == 250000.0, "guardado en la versión actual, gen 3")
	cli.back_to_menu()
	srv.back_to_menu()
	await phys(10)
	srv.host_game(PORT, 1, 250000.0, "Anfitrion", Color.RED, "Grande")
	await phys(5)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and cli.local_player != null and srv.players.get_child_count() == 2, 20.0), "se vuelve a entrar")
	w = srv.world
	cw = cli.world
	cp = cli.local_player
	cid = cp.peer_id
	sp = srv.players.get_node(str(cid))
	w.enemies.auto_spawn = false
	w.animals.auto_spawn = false
	check(w.wg is WorldGen3 and cw.wg is WorldGen3 and w.seed_value == SEED, "mismo mundo v3")
	check(cw.wg.plane_of(cp.px, cp.pz) == 1 and Vector2(cp.px, cp.pz).distance_to(at) < 1.0, "el cliente reaparece abajo, donde estaba")
	check(w.layers.is_carved(rock) and cw.layers.is_carved(rock) and w.layers.hole_near(top.x, top.y).get("eq", "") == "cuerda", "siguen lo excavado y la cuerda")
	await wait_until(func(): return Vector2(sp.px, sp.pz).distance_to(at) < 0.6, 5.0)
	var exit_at := Vector2(hole + Capas.offset(1)) + Vector2.ONE
	await cgo(exit_at)
	check(await use(0), "y sube")
	cli.back_to_menu()
	srv.back_to_menu()
	await phys(5)
