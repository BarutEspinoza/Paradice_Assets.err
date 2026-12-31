# © 2026 Byleem Codex.
# Minería y capas (MUNDO_V3.md §5 y §12, carril 4A-1): picos, el suelo nunca, tamaños de paso, cuerda, escalera y
# montacargas, taladro y carga, salida segura, guardado, viejo minero y 200 semillas sin atrapados. Anfitrión y cliente.
#   godot --headless --path . -s tests/test_capas.gd
extends SceneTree

const PORT := 17810
const SEED := 1234
const SEEDS := 200

var fails := 0
var srv: Node
var cli: Node
var w: World          # anfitrión
var cw: World         # cliente
var p: Player         # anfitrión (id 1)
var cp: Player        # jugador del cliente, en el equipo del cliente
var sp: Player        # el mismo, visto por el anfitrión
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
	SaveStore.root = "user://pruebas_capas_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	seeds()
	await net_setup()
	await mining()
	sizes()
	await ropes()
	await drilling()
	await safety()
	await quest()
	await persistence()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

# ------------------------------------------------------------------ 200 semillas
func dry(wg: WorldGen3, t: Vector2i) -> bool:
	var s := wg.sample2(t.x, t.y)
	return s.y == WorldGen.W_NONE and s.x >= 1 and s.x < 1000 and (wg.plane_of(t.x, t.y) == 0 or s.x < WorldGen3.ROCK_LV)

func footprint_dry(wg: WorldGen3, t: Vector2i, size: int) -> bool:
	for dz in size:
		for dx in size:
			if not dry(wg, t + Vector2i(dx, dz)):
				return false
	return true

func seeds() -> void:
	var pack := PackDB.get_instance()
	var bad_end: Array = []
	var bad_iron: Array = []
	var checked := 0
	var t0 := Time.get_ticks_msec()
	for i in SEEDS:
		var sd := 1000 + i * 7919
		var wg: WorldGen3 = WorldGen.make(3)
		wg.setup(sd, 250000.0, pack, 3)
		var sink := wg.planos.sink()
		var list: Array = [sink]
		for level in [1, 2]:     # una sima de cada capa cerca del inicio
			var q := wg.to_plane(0.0, 0.0, level)
			var near: Array = wg.holes_near(q[0], q[1], 2500.0 * level).filter(func(h): return h["from"] == level)
			if not near.is_empty():
				var h: Dictionary = near[0].duplicate()
				h["t"] -= Capas.offset(level)
				list.append(h)
		for h in list:
			checked += 1
			for plane in [h["from"], h["to"]]:
				if not footprint_dry(wg, h["t"] + Capas.offset(plane), h["size"]):
					bad_end.append([sd, plane, h["t"]])
		# desde la sima se llega andando a la veta de hierro, y por el mismo camino se vuelve
		var iron := wg.planos.start_iron(wg) + Capas.offset(1)
		var from: Vector2i = Vector2i(sink["c"]) + Capas.offset(1)
		var seen := {from: true}
		var queue: Array = [from]
		var found := false
		var k := 0
		while k < queue.size() and not found and k < 4000:
			var t: Vector2i = queue[k]
			k += 1
			for d in WorldGen.DIRS:
				var n: Vector2i = t + d
				if n == iron:
					found = true
				elif not seen.has(n) and dry(wg, n):
					seen[n] = true
					queue.append(n)
		if not found or wg.ore_at(iron.x, iron.y) != "hierro":
			bad_iron.append(sd)
	check(bad_end.is_empty(), "%d semillas, %d simas: suelo seco en los dos extremos %s" % [SEEDS, checked, bad_end.slice(0, 4)])
	check(bad_iron.is_empty(), "%d semillas: desde la sima del inicio se llega al hierro %s (%.0f s)"
		% [SEEDS, bad_iron.slice(0, 6), (Time.get_ticks_msec() - t0) / 1000.0])
	# salas de las ruinas subterráneas excavadas
	var walls := 0
	var sites := 0
	for sd in [1234, 77, 4242, 90210]:
		var wg: WorldGen3 = WorldGen.make(3)
		wg.setup(sd, 250000.0, pack, 3)
		var q := wg.to_plane(0.0, 0.0, 1)
		for s in wg.sites_near(q[0], q[1], 3000.0, WorldMacro.K_UNDER):
			sites += 1
			var c := Vector2i(s["pos"]) + Capas.offset(1)
			var r := int(s["radius"]) - 1
			for dz in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if dx * dx + dz * dz <= r * r and not dry(wg, c + Vector2i(dx, dz)):
						walls += 1
	check(sites > 0 and walls == 0, "%d ruinas subterráneas con la sala excavada (%d casillas cerradas)" % [sites, walls])

# ------------------------------------------------------------------ red
func net_setup() -> void:
	SaveStore.save("Capas", {"seed": SEED, "gen": 3, "radius": 250000.0, "time": 0.0, "diffs": {}, "players": {}, "drops": {}})
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Capas")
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
	w.hit_cooldown = 0.0
	check(w.wg is WorldGen3 and cw.wg is WorldGen3, "mundo v3 en los dos")

## Lleva al jugador del cliente y espera a que el anfitrión lo vea allí.
func cgo(at: Vector2) -> void:
	cp.teleport(at.x, at.y)
	await wait_until(func(): return Vector2(sp.px, sp.pz).distance_to(at) < 0.6, 5.0)

func go(at: Vector2) -> void:
	p.teleport(at.x, at.y)
	await phys(4)

func give(id: int, item: String, n: int = 1) -> void:
	w.give(id, item, n, true)

func empty(id: int) -> void:
	w.inv[id] = {}
	Inv.norm(w.inv[id])
	w.send_inv(id)

func count(id: int, item: String) -> int:
	return Inv.count(w.inv[id], item)

## Pared con una sola cara libre cerca de un punto del plano: [roca, suelo de delante].
func wall_near(plane: int, around: Vector2i) -> Array:
	for r in range(0, 80):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var t := around + Vector2i(dx, dz) + Capas.offset(plane)
				if not w.wg.is_rock(t.x, t.y):
					continue
				for d in WorldGen.DIRS:
					var f: Vector2i = t + d
					if dry(w.wg, f) and not w.wg.liquid(f.x + 0.5, f.y + 0.5) and w.building.site_at(f).is_empty():
						return [t, f]
	return []

func mid(t: Vector2i) -> Vector2:
	return Vector2(t) + Vector2(0.5, 0.5)

## Golpes hasta abrir la casilla (0 = no se abre).
func dig(t: Vector2i, limit: int = 30) -> int:
	for i in limit:
		w.mining.srv_mine(t.x, t.y)
		if w.layers.is_carved(t):
			return i + 1
	return 0

func mining() -> void:
	var sink: Dictionary = (w.wg as WorldGen3).planos.sink()
	var here := Vector2i(sink["c"])
	var a := wall_near(1, here)
	var rock: Vector2i = a[0]
	var floor_t: Vector2i = a[1]
	await go(mid(floor_t))
	empty(1)
	check(dig(rock) == 0, "sin pico la pared no se abre")
	give(1, "pico_madera")
	check(dig(rock) == 0 and w.mining.can_mine(rock, w.inv[1]).contains("piedra"), "Subsuelo: el pico de madera no basta")
	give(1, "pico_piedra")
	# ningún pico abre el suelo, en ninguna capa
	var opened: Array = []
	for plane in 5:
		var around := Vector2i(sink["c"]) + Capas.offset(plane)
		for tier in ["pico_madera", "pico_piedra", "pico_hierro", "pico_acero"]:
			var inv := Inv.norm({})
			Inv.add(inv, tier, 1)
			for dz in range(-6, 7):
				for dx in range(-6, 7):
					var t := around + Vector2i(dx, dz)
					if not w.wg.is_rock(t.x, t.y) and w.mining.can_mine(t, inv) == "":
						opened.append([plane, tier, t])
	check(opened.is_empty(), "ningún pico abre suelo, agua, lava ni la superficie %s" % [opened.slice(0, 3)])
	check(dig(floor_t) == 0 and w.layers.carve([floor_t, here]).is_empty(), "ni golpeando ni excavando a mano se abre el suelo")
	var cc := w.chunk_of(rock)
	cw.preload_area(mid(rock).x, mid(rock).y)
	await cgo(mid(floor_t))
	await wait_until(func(): return w.chunks.has(cc) and cw.chunks.has(cc), 20.0)
	var rev: int = w.chunks[cc]["rev"]
	w.drops.clear()
	var ore := w.wg.ore_at(rock.x, rock.y)
	var hits := dig(rock)
	check(hits == 6, "pared del Subsuelo con pico de piedra: %d golpes" % hits)
	check(w.wg.level(rock.x, rock.y) == 1 and not w.wg.is_rock(rock.x, rock.y), "queda a la altura del suelo (veta: %s)" % ore)
	check(not w.drops.is_empty(), "suelta piedra o mineral")
	check(await wait_until(func(): return cw.layers.is_carved(rock) and cw.wg.level(rock.x, rock.y) == 1, 5.0), "el cliente la ve excavada")
	check(await wait_until(func(): return w.chunks.has(cc) and w.chunks[cc]["rev"] > rev, 20.0), "el trozo se rehace")
	# el cliente pica otra
	var b := wall_near(1, here + Vector2i(14, 9))
	await cgo(mid(b[1]))
	empty(cid)
	give(cid, "pico_piedra")
	for i in 12:
		cw.mining.ask("srv_mine", [b[0].x, b[0].y])
		await phys(2)
	check(await wait_until(func(): return w.layers.is_carved(b[0]) and cw.layers.is_carved(b[0]), 5.0), "el cliente pica y lo ven los dos")
	# capas hondas: cada una pide su pico
	for row in [[2, "pico_piedra", "pico_hierro"], [3, "pico_hierro", "pico_acero"], [4, "pico_hierro", "pico_acero"]]:
		var c := wall_near(row[0], here)
		await go(mid(c[1]))
		empty(1)
		give(1, row[1])
		var no := dig(c[0])
		give(1, row[2])
		check(no == 0 and dig(c[0]) > 0, "capa %d: %s no, %s sí" % [row[0], row[1], row[2]])

# ------------------------------------------------------------------ tamaños
func sizes() -> void:
	var bad: Array = []
	# [tamaño, equipo, lo que pasa]
	var table := [[1, "", []], [1, "cuerda", ["persona"]], [2, "cuerda", ["persona"]], [2, "escalera", ["persona", "mochila"]],
		[3, "cuerda", ["persona"]], [3, "escalera", ["persona", "mochila"]], [3, "montacargas", ["persona", "mochila", "animal", "montura", "carreta", "cofre"]],
		[2, "", []], [3, "", []]]
	for row in table:
		for what in Capas.NEED:
			var ok: bool = w.layers.can_pass({"size": row[0], "eq": row[1], "kind": "sima"}, what) == ""
			if ok != (what in row[2]):
				bad.append([row[0], row[1], what])
	check(bad.is_empty(), "tamaños de paso por agujero y equipo %s" % [bad])
	check(w.layers.can_pass({"size": 3, "eq": "", "kind": "boca"}, "animal") == "", "por una boca de cueva se pasa andando")

# ------------------------------------------------------------------ cuerda y escalera
func use(t: Vector2i, plane: int) -> bool:
	cw.layers.ask("srv_use_hole", [t.x, t.y])
	return await wait_until(func(): return w.wg.plane_of(sp.px, sp.pz) == plane and cw.wg.plane_of(cp.px, cp.pz) == plane, 4.0)

func ropes() -> void:
	var sink: Dictionary = (w.wg as WorldGen3).planos.sink()
	var t: Vector2i = sink["t"]
	var top: Vector2 = Vector2(t) + Vector2(-0.6, 1.0)
	await cgo(top)
	empty(cid)
	check(not await use(t, 1), "sin cuerda no se baja")
	give(cid, "escala_mano")
	give(cid, "cuerda")
	cw.layers.ask("srv_equip", [t.x, t.y, "cuerda"])
	await phys(20)
	check(w.layers.hole_near(sp.px, sp.pz).get("eq", "?") == "", "la cuerda sin anclaje no se pone (no se podría volver)")
	give(cid, "anclaje")
	cw.layers.ask("srv_equip", [t.x, t.y, "cuerda"])
	check(await wait_until(func(): return cw.layers.hole_near(cp.px, cp.pz).get("eq", "") == "cuerda", 4.0)
		and count(cid, "cuerda") == 0 and count(cid, "anclaje") == 0, "cuerda con anclaje puesta y gastada")
	w.inv[cid]["bag"] = "mochila_basica"
	check(not await use(t, 1), "con mochila no se baja por una cuerda")
	w.inv[cid]["bag"] = ""
	check(await use(t, 1), "sin mochila se baja")
	var down := Vector2(t + Capas.offset(1)) + Vector2.ONE
	check(Vector2(cp.px, cp.pz).distance_to(down) < 1.0 and cp.hp == 100.0, "llega al otro extremo sin daño")
	w.layers.srv_unequip(t.x, t.y)     # el anfitrión, desde arriba
	await go(top)
	w.layers.srv_unequip(t.x, t.y)
	await phys(5)
	check(w.layers.hole_near(top.x, top.y)["eq"] == "cuerda", "con alguien abajo no se recoge la cuerda")
	w.inv[cid]["bag"] = "mochila_basica"
	check(await use(t, 0), "subir se puede siempre, aun con mochila")
	w.inv[cid]["bag"] = ""
	# escalera
	await cgo(top)
	cw.layers.ask("srv_equip", [t.x, t.y, "escalera"])
	check(await wait_until(func(): return w.layers.hole_near(top.x, top.y)["eq"] == "escalera", 4.0) and count(cid, "cuerda") == 1
		and count(cid, "anclaje") == 1, "la escalera sustituye a la cuerda y la devuelve")
	w.inv[cid]["bag"] = "mochila_basica"
	check(await use(t, 1) and await use(t, 0), "con escalera baja y sube con mochila")
	w.inv[cid]["bag"] = ""
	give(cid, "montacargas")
	cw.layers.ask("srv_equip", [t.x, t.y, "montacargas"])
	await phys(20)
	check(w.layers.hole_near(top.x, top.y)["eq"] == "escalera", "el montacargas no cabe en 2 × 2")
	# precarga y agujeros demasiado lejos
	await cgo(top + Vector2(-12, 0))
	check(not await use(t, 1), "desde lejos no se baja")

# ------------------------------------------------------------------ taladro y carga
## Un sitio de la superficie donde se pueda perforar un 3 × 3.
func drill_spot(plane: int, around: Vector2i, size: int) -> Vector2i:
	for r in range(2, 90):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var t := around + Vector2i(dx, dz) + Capas.offset(plane)
				if w.wg.level(t.x, t.y) < WorldGen3.ROCK_LV and w.layers.can_drill(t, size) == "" and dry(w.wg, t + Vector2i(-1, 0)):
					return t
	return Vector2i.MAX

func bore(t: Vector2i, size: int) -> int:
	for i in 60:
		w.mining.srv_drill(t.x, t.y)
		if int(w.layers.hole_at(t).get("size", 0)) == size:
			return i + 1
	return 0

func drilling() -> void:
	var spot := drill_spot(0, Vector2i(160, 160), 3)
	check(spot != Vector2i.MAX, "hay sitio para un pozo")
	await go(mid(spot + Vector2i(-1, 0)))
	empty(1)
	w.mining.srv_drill(spot.x, spot.y)
	check(w.layers.hole_at(spot).is_empty(), "sin taladro no hay pozo")
	give(1, "taladro_tornillo")
	var turns := bore(spot, 1)
	check(turns == 12, "taladro: pozo de 1 × 1 en %d vueltas" % turns)
	var below := spot + Capas.offset(1)
	var open := true
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			open = open and not w.wg.is_rock(below.x + dx, below.y + dz)
	check(open, "el pozo abre una sala de 5 × 5 abajo")
	check(await wait_until(func(): return cw.layers.hole_at(spot).get("size", 0) == 1, 4.0), "el cliente ve el pozo")
	check(w.can_place("cofre", spot) == "Hay un agujero", "no se construye encima")
	check(w.layers.can_drill(spot + Vector2i(4, 0), 1).contains("cerca"), "no se perfora a menos de 8 m de otro")
	check(bore(spot, 2) == 18 and bore(spot, 3) == 26, "se ensancha a 2 × 2 y 3 × 3 con más trabajo")
	empty(1)
	give(1, "montacargas")
	w.layers.srv_equip(spot.x, spot.y, "montacargas")
	check(w.layers.hole_at(spot)["eq"] == "montacargas", "montacargas en 3 × 3")
	await cgo(mid(spot + Vector2i(-1, 0)))
	w.inv[cid]["bag"] = "mochila_basica"
	check(await use(spot, 1) and await use(spot, 0), "el cliente baja y sube en montacargas con mochila")
	w.inv[cid]["bag"] = ""
	# en las Cavernas el taladro no puede: carga
	var deep := drill_spot(2, Vector2i(0, 0), 1)
	check(deep != Vector2i.MAX, "hay suelo perforable en las Cavernas")
	await go(mid(deep + Vector2i(-1, 0)))
	empty(1)
	give(1, "taladro_tornillo")
	w.mining.srv_drill(deep.x, deep.y)
	check(w.layers.hole_at(deep).is_empty(), "el taladro no abre el suelo duro de las Cavernas")
	give(1, "carga_mineria")
	w.mining.srv_blast(deep.x, deep.y)
	check(w.layers.hole_at(deep).get("size", 0) == 1 and count(1, "carga_mineria") == 0 and w.layers.hole_at(deep)["to"] == 3,
		"la carga lo abre de golpe")
	check(w.layers.can_drill(drill_spot(3, Vector2i(0, 0), 1), 1) == "", "del Profundo al Corazón se llega perforando")
	var heart := wall_near(4, Vector2i(0, 0))
	check(w.layers.can_drill(heart[1], 1).contains("hondo"), "debajo del Corazón no hay nada")

# ------------------------------------------------------------------ nadie atrapado
func safety() -> void:
	# llegada tapada: se abre en espiral
	var a := wall_near(1, Vector2i((w.wg as WorldGen3).planos.sink()["c"]) + Vector2i(-25, 6))
	var out := w.layers.safe_exit(a[0].x + 0.5, a[0].y + 0.5)
	var t := Vector2i(floori(out.x), floori(out.y))
	check(dry(w.wg, t) and out.distance_to(mid(a[0])) <= 2.0, "llegada sobre roca: se sale al suelo de al lado")
	var solid := Vector2i.ZERO      # macizo sin suelo a menos de 8 casillas
	for i in 4000:
		var c: Vector2i = a[0] + Vector2i(i % 80, i / 80) * 3
		var shut := true
		for dz in range(-8, 9):
			for dx in range(-8, 9):
				shut = shut and w.wg.is_rock(c.x + dx, c.y + dz)
		if shut:
			solid = c
			break
	out = w.layers.safe_exit(solid.x + 0.5, solid.y + 0.5)
	check(solid != Vector2i.ZERO and w.layers.is_carved(solid) and out == mid(solid), "en roca cerrada se excava la casilla")
	# «Volver a mi cama»
	var at := mid(a[1])
	await cgo(at)
	empty(cid)
	give(cid, "cuerda", 3)
	give(cid, "tronco", 5)
	for i in range(Inv.HOTBAR, w.inv[cid]["s"].size()):
		if w.inv[cid]["s"][i] == null:
			w.inv[cid]["s"][i] = {"id": "piedra", "n": 7}
			break
	w.send_inv(cid)
	await phys(10)
	cli._set_pause(true)
	var btn: Node = cli.hud.pause_box.canvas.find_child("volver_cama", true, false)
	check(btn != null, "bajo tierra la pausa ofrece «Volver a mi cama»")
	cli.go_home()
	check(await wait_until(func(): return w.wg.plane_of(sp.px, sp.pz) == 0 and count(cid, "piedra") == 0, 5.0), "aparece arriba")
	check(w.rest.sacks.values().any(func(s): return Vector2(s["x"], s["z"]).distance_to(at) < 6.0), "y deja un saco donde estaba")
	cli._set_pause(true)
	check(cli.hud.pause_box.canvas.find_child("volver_cama", true, false) == null, "en la superficie no se ofrece")
	cli._set_pause(false)

# ------------------------------------------------------------------ viejo minero y vara
func quest() -> void:
	var m: Variant = w.mining.miner_pos()
	var spawn_d: float = 0.0 if m == null else (m as Vector2).length()
	check(m != null and spawn_d > 80.0 and spawn_d < 150.0, "el viejo minero acampa a %.0f m" % spawn_d)
	await cgo(m + Vector2(1.2, 0))
	empty(cid)
	cw.mining.ask("srv_talk")
	check(await wait_until(func(): return count(cid, "vara_zahori") == 1, 4.0) and count(cid, "cuerda") == 2
		and count(cid, "anclaje") == 2, "da la vara, cuerdas y anclajes")
	w.mining.quests["Cliente"]["iron"] = false
	give(cid, "mineral_hierro", 4)
	cw.mining.ask("srv_talk")
	await phys(20)
	check(int(w.mining.quests["Cliente"]["step"]) == 1 and count(cid, "mineral_hierro") == 4, "hierro que no es de la capa 1 no vale")
	empty(cid)
	give(cid, "pico_piedra")
	var iron: Vector2i = (w.wg as WorldGen3).planos.start_iron(w.wg) + Capas.offset(1)
	var front := Vector2i.MAX
	for d in WorldGen.DIRS:
		if dry(w.wg, iron + d):
			front = iron + d
	await cgo(mid(front))
	for i in 10:
		cw.mining.ask("srv_mine", [iron.x, iron.y])
		await phys(2)
	check(await wait_until(func(): return w.mining.quests["Cliente"]["iron"], 4.0), "pica el hierro de la capa 1")
	give(cid, "mineral_hierro", 4)
	await cgo(m + Vector2(1.2, 0))
	cw.mining.ask("srv_talk")
	check(await wait_until(func(): return int(w.mining.quests["Cliente"]["step"]) == 2, 4.0) and count(cid, "escala_mano") == 1
		and count(cid, "mineral_hierro") == 0, "misión cumplida y premio")
	var text: String = w.mining.rod_text(0.5, 3.0)
	check(text.contains("La vara tira") and (text.contains("pobre") or text.contains("normal") or text.contains("rico")), "vara: " + text)

# ------------------------------------------------------------------ guardado
func persistence() -> void:
	var exc: int = (w.wg as WorldGen3).exc.size()
	var holes: int = w.layers.index.size()
	check(exc > 20 and holes >= 3, "%d casillas excavadas y %d agujeros" % [exc, holes])
	check((cw.wg as WorldGen3).exc.size() == exc and cw.layers.index.size() == holes, "el cliente tiene lo mismo")
	srv.save_game()
	var data := SaveStore.load_world("Capas")
	var bits := 0
	for cc in data["diffs"]:
		for b in data["diffs"][cc].get("exc", PackedByteArray()):
			for i in 8:
				bits += (b >> i) & 1
	check(bits == exc and data["quests"]["Cliente"]["step"] == 2, "se guardan en diffs.exc, diffs.hole y quests")
	cli.back_to_menu()
	srv.back_to_menu()
	await phys(10)
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Capas")
	await phys(5)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and cli.local_player != null, 20.0), "se vuelve a entrar")
	check((w.wg as WorldGen3).exc.size() == exc and w.layers.index.size() == holes, "el anfitrión lo recupera")
	check((cw.wg as WorldGen3).exc.size() == exc and cw.layers.index.size() == holes, "y el cliente lo recibe")
