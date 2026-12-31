# © 2026 Byleem Codex.
# Sitios con bloques y ruinas (MUNDO_V3.md §12, carriles 4-S y 4A-2): plantillas, base + cambios, guardar/cargar,
# red, no construir en sitios, acertijo, guardián y cofre. Usa un WorldGen3 real.
#   godot --headless --path . -s tests/test_ruinas.gd
extends SceneTree

const PORT := 17809
const SEED := 1234
var fails := 0
var srv: Node
var w: World
var p: Player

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
	SaveStore.root = "user://pruebas_ruinas_%d" % Time.get_ticks_usec()
	templates()
	await world_tests()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

# ------------------------------------------------------------------ plantillas (sin mundo)
## ¿Se llega andando de `from` a alguna casilla de `goals` sin cruzar paredes ni las casillas de `avoid`?
func reach(blocks: Dictionary, from: Vector2i, goals: Array, avoid: Array) -> bool:
	var seen := {from: true}
	var queue: Array = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if c in goals:
			return true
		for u in Building.DIR4:
			var n: Vector2i = c + u
			if seen.has(n) or n in avoid or maxi(absi(n.x), absi(n.y)) > 12:
				continue
			if blocks.get(Vector3i(n.x, 0, n.y), {}).get("p", "") in ["muro", "murete", "ventana", "cerca", "poste"]:
				continue
			seen[n] = true
			queue.append(n)
	return false

func templates() -> void:
	var up := SiteStamps.ids_for(WorldMacro.K_RUIN)
	var down := SiteStamps.ids_for(WorldMacro.K_UNDER)
	check(up.size() >= 4 and down.size() >= 1, "%d plantillas de superficie y %d subterráneas" % [up.size(), down.size()])
	var bad: Array = []
	for tid in up + down:
		var tpl: Dictionary = SiteStamps.templates()[tid]
		for b in tpl["botin"]:
			if not Economy.exists(b["id"]):
				bad.append("%s: botín %s" % [tid, b["id"]])
		if not EnemyDirector.data["especies"].has(tpl["guardian"]):
			bad.append(tid + ": guardián")
		for rot in 4:
			var st := SiteStamps.new()
			st.template_of = func(_s): return tid
			var kind := WorldMacro.K_RUIN if tid in up else WorldMacro.K_UNDER
			var lay := st.layout({"id": Vector3i(kind, rot, 0), "kind": kind, "plane": 0, "pos": Vector2.ZERO, "radius": 14.0,
				"rot": rot, "seed": 1}, Vector2i.ZERO)
			if lay["chest"] == null or lay["guard"] == null or lay["runes"].size() != 3:
				bad.append("%s: faltan cofre, guardián o losas" % tid)
				continue
			for k in lay["blocks"]:
				if Vector2(k.x + 0.5, k.z + 0.5).length() > 14.0:
					bad.append("%s: se sale del radio" % tid)
					break
			var blocks: Dictionary = lay["blocks"]
			var out := Vector2i(12, 12)
			var chest: Vector2i = lay["chest"]
			var runes: Array = lay["runes"].keys()
			var near_chest: Array = Building.DIR4.map(func(u): return chest + u)
			if not reach(blocks, out, near_chest, [chest]):
				bad.append("%s r%d: cofre inalcanzable" % [tid, rot])
			if not reach(blocks, out, [lay["guard"]], [chest]):
				bad.append("%s r%d: guardián encerrado" % [tid, rot])
			if not reach(blocks, chest + Vector2i(0, 0), [out], []):
				bad.append("%s r%d: sin salida" % [tid, rot])
			# cada losa se alcanza desde fuera y desde las otras sin pisar la tercera
			for a in runes:
				for from in [out] + runes:
					if from != a and not reach(blocks, from, [a], runes.filter(func(r): return r != a and r != from) + [chest]):
						bad.append("%s r%d: losa inalcanzable" % [tid, rot])
	check(bad.is_empty(), "botín, guardianes, salidas, cofres y losas en los 4 giros %s" % str(bad.slice(0, 6)))

# ------------------------------------------------------------------ mundo
func host() -> void:
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Ruinas")
	await phys(5)
	w = srv.world
	p = srv.local_player
	w.enemies.auto_spawn = false
	w.enemies.frozen = true

func go(t: Vector2i) -> void:
	p.teleport(t.x + 0.5, t.y + 0.5)
	await phys(6)

func count(item: String) -> int:
	return Inv.count(w.inv[1], item)

## Primera casilla de un chunk base con esa pieza en la capa h.
func find_base(site: Dictionary, off: Vector2i, piece: String, h: int) -> Vector3i:
	var all: Dictionary = w.building.stamps.layout(site, off)["blocks"]
	for k in all:
		if k.y == h and all[k]["p"] == piece:
			return k
	return Vector3i.MAX

func world_tests() -> void:
	SaveStore.save("Ruinas", {"seed": SEED, "gen": 3, "radius": 250000.0, "time": 0.0, "diffs": {}, "players": {}, "drops": {}})
	srv = make_main("Srv")
	await process_frame
	await host()
	check(w.wg is WorldGen3, "mundo v3")
	var ruins: Array = w.wg.sites_near(0.0, 0.0, 1500.0, WorldMacro.K_RUIN)
	check(not ruins.is_empty(), "hay una ruina cerca del inicio")
	var site: Dictionary = ruins[0]
	var off := Vector2i.ZERO
	var c := SiteStamps.center_tile(site, off)
	var lay: Dictionary = w.building.stamps.layout(site, off)
	var cc := w.chunk_of(c)
	check(not w.building.stamps.blocks(cc).is_empty(), "la ruina tiene bloques base (%s)" % lay["tpl"])
	check(w.diffs.get(cc, {}).get("blk", {}).is_empty(), "y no se guardan")

	# quitar un bloque base
	var wall := find_base(site, off, "muro", 0)
	if wall == Vector3i.MAX:
		wall = find_base(site, off, "murete", 0)
	if wall == Vector3i.MAX:
		wall = find_base(site, off, "poste", 0)
	await go(Vector2i(wall.x + 1, wall.z + 1))
	check(not w.building.get_block(wall).is_empty(), "el bloque base está")
	var before := count("piedra")
	w.building_ask("srv_remove", [wall])
	check(w.building.get_block(wall).is_empty() and w.diffs[w.chunk_of(Vector2i(wall.x, wall.z))]["blk"][wall] == {},
		"quitarlo deja {} en los cambios")
	check(w.building.block_count() == 0 and count("piedra") == before, "no cuenta como bloque ni devuelve materiales")

	# no construir en sitios
	var free := c + Vector2i(0, 13)
	check(w.building.can_place("muro", Vector3i(free.x, 0, free.y)) == Building.SITE_WHY, "no se pueden poner bloques dentro")
	check(w.can_place("cofre", free) == Building.SITE_WHY, "ni estaciones")
	check(w.building.site_at(c + Vector2i(0, 20)).is_empty(), "fuera de la reserva sí")
	# las aldeas ya tienen casas (test_comercio); los campamentos aún no
	var villages: Array = w.wg.sites_near(0.0, 0.0, 8000.0, WorldMacro.K_CAMP)
	check(not villages.is_empty(), "hay un campamento sin contenido")
	var vc := SiteStamps.center_tile(villages[0], off)
	var found: Dictionary = w.building.stamps.layout(villages[0], off)["blocks"]
	check(not found.is_empty() and found.values().all(func(b): return b["p"] == "suelo"), "claro con cimientos (%d losas)" % found.size())
	check(w.building.can_place("muro", Vector3i(vc.x, 0, vc.y)) == Building.SITE_WHY, "y no se construye en él")

	# acertijo, cofre sellado y guardián
	var order := Ruins.order_of(site)
	var tile_of := {}
	for t in lay["runes"]:
		tile_of[lay["runes"][t]] = t
	var chest: Vector2i = lay["chest"]
	var by_chest: Vector2i = chest
	for u in Building.DIR4:
		if w.building.get_block(Vector3i(chest.x + u.x, 0, chest.y + u.y)).is_empty():
			by_chest = chest + u
			break
	await go(by_chest)
	var st: Dictionary = w.ruins.state_of(site)
	check(not st.is_empty() and st["tpl"] == lay["tpl"] and st["v"] == 1, "visitarla recuerda plantilla y versión")
	check(not st["looted"] and count("reliquia") == 0, "cofre sellado sin resolver")
	var guard: Enemy = w.ruins.guard_of(site)
	check(guard != null and guard.kind == SiteStamps.templates()[lay["tpl"]]["guardian"], "sale el guardián")
	await go(tile_of[order[0]])
	await go(tile_of[order[2]])
	check(int(st["step"]) == 0 and not st["solved"], "orden equivocado: vuelve a empezar")
	for ch in order:
		await go(tile_of[ch])
	check(st["solved"], "orden correcto: resuelto")
	await go(by_chest)
	check(not st["looted"], "con el guardián vivo no se abre")

	# retirarse no es vencer
	w.enemies.remove(guard.id)
	await go(c + Vector2i(0, 40))
	check(not st["guard_dead"], "si el guardián se retira no cuenta como vencido")
	await go(by_chest)
	guard = w.ruins.guard_of(site)
	check(guard != null, "y vuelve a salir")

	# cliente
	var cli := make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing, 15.0), "entra un cliente")
	check(await wait_until(func(): return cli.world.ruins.state_of(site).get("solved", false), 5.0), "recibe el estado de la ruina")
	check(cli.world.building.get_block(wall).is_empty() and not cli.world.building.chunk_blocks(cc).is_empty(), "ve la base y el hueco")
	var other := find_base(site, off, "suelo", Building.FLOOR_H)
	w.building_ask("srv_remove", [other])
	check(await wait_until(func(): return cli.world.building.get_block(other).is_empty(), 5.0), "quitar un bloque base se sincroniza")

	w.enemies.hurt(guard, 9999.0, 1, Vector2(p.px, p.pz))
	await phys(5)
	check(st["guard_dead"], "guardián vencido")
	await go(c + Vector2i(0, 40))
	await go(by_chest)
	check(st["looted"] and count("reliquia") == 1, "el cofre da su botín")
	check(await wait_until(func(): return cli.world.ruins.state_of(site).get("looted", false), 5.0), "y el cliente lo sabe")
	await go(c + Vector2i(0, 40))
	await go(by_chest)
	check(count("reliquia") == 1, "no se vacía dos veces")
	cli._stop_net()
	cli.queue_free()

	# guardar y cargar
	srv.save_game()
	srv.back_to_menu()
	await phys(3)
	await host()
	check(w.building.get_block(wall).is_empty() and w.building.get_block(other).is_empty(), "los bloques base quitados siguen quitados al cargar")
	st = w.ruins.state_of(site)
	check(st.get("looted", false) and st.get("solved", false) and st.get("guard_dead", false), "la ruina recuerda su estado")
	var n := count("reliquia")
	w.enemies.clear()
	await go(by_chest)
	check(count("reliquia") == n and w.ruins.guard_of(site) == null, "ni botín ni guardián otra vez")

	# ruina subterránea (plano 1)
	var under: Array = w.wg.sites_near(0.0, 0.0, 4000.0, WorldMacro.K_UNDER)
	check(not under.is_empty(), "hay ruinas subterráneas")
	if not under.is_empty():
		var u: Dictionary = under[0]
		var uoff := Vector2i(WorldGen3.PLANE_S, 0)
		var uc := SiteStamps.center_tile(u, uoff)
		var ulay: Dictionary = w.building.stamps.layout(u, uoff)
		var k: Vector2i = ulay["chest"]
		check(u["plane"] == 1 and SiteStamps.templates()[ulay["tpl"]]["plano"] == "subterranea"
			and not w.building.get_block(Vector3i(k.x, Building.FLOOR_H, k.y)).is_empty(), "con bloques en el plano 1 (%s)" % ulay["tpl"])
		check(w.building.site_at(uc).get("id") == u["id"] and w.building.site_at(uc - uoff).get("id") != u["id"],
			"reserva solo en su plano")

	# v2: igual que antes
	w.start(SEED, 62500.0)
	var key := Vector3i(30, 0, 30)
	w.building.apply(key, {"p": "muro", "m": "madera", "r": 0})
	w.building.apply(key, {})
	check(w.building.stamps.blocks(w.chunk_of(Vector2i(30, 30))).is_empty() and not w.diffs[w.chunk_of(Vector2i(30, 30))]["blk"].has(key),
		"en v2 no hay base y quitar borra la clave")
	srv._stop_net()
	srv.queue_free()
	await phys(3)
	SaveStore.delete_world("Ruinas")
