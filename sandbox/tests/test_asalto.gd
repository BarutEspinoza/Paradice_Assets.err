# © 2026 Byleem Codex.
# Asalto y campana (etapa 6, carril 6-D): cuándo hay asalto, aviso y explorador, tamaño, entrar rompiendo, robar,
# campamento, fin; campana por rol, refugio, órdenes, reparación, red y presupuesto.
#   godot --headless --path . -s tests/test_asalto.gd
# Con capturas (necesita pantalla): godot --path . -s tests/test_asalto.gd -- capturas=/ruta
extends SceneTree

const PORT := 17820
const BUDGET_MS := 4.0        # IA en el anfitrión, media en asalto (PLAN_JUEGO, presupuestos: «4 ms en asalto»)
const DT := 1.0 / 30.0

var fails := 0
var srv: Node
var cli: Node
var w: World
var c := Vector2i.ZERO        # centro de la finca: el hogar

func check(ok: bool, msg: String) -> void:
	print("  ok   " if ok else "  FALLO ", msg)
	if not ok:
		fails += 1

func wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func find_flat() -> Vector2i:
	var wg := w.wg
	for r in range(80, 3000, 7):
		for k in 90:
			var t := Vector2i(int(r * cos(k * TAU / 90.0)), int(r * sin(k * TAU / 90.0)))
			var lv := wg.level(t.x, t.y)
			var ok := lv < 1000
			for dx in range(-24, 25):
				for dz in range(-24, 25):
					var q := t + Vector2i(dx, dz)
					if ok and (wg.level(q.x, q.y) != lv or wg.is_water_tile(q.x, q.y, lv) or wg.ramp_at(q.x, q.y, lv) != WorldGen.NONE_RAMP):
						ok = false
			if ok:
				return t
	return Vector2i(60, 60)

func clear_zone(r: int = 45) -> void:
	for m in [srv, cli]:
		var world: World = m.world
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var t := c + Vector2i(dx, dz)
				world._d(world.chunk_of(t), true)["rm"][t] = world.game_time

func at(dx: float, dz: float) -> Vector2:
	return Vector2(c.x + 0.5 + dx, c.y + 0.5 + dz)

func tile(dx: int, dz: int) -> Vector2i:
	return c + Vector2i(dx, dz)

func piece(dx: int, dz: int, id: String, mat: String = "madera") -> void:
	var data := Building.block_data(id, Building.mat_of(id, mat), 0)
	for i in Building.height_of(data):
		var b := data.duplicate()
		if i > 0:
			b["top"] = i
		w._bc_blk(Vector3i(c.x + dx, i, c.y + dz), b)

func blk(dx: int, dz: int, h: int = 0) -> Dictionary:
	return w.building.get_block(Vector3i(c.x + dx, h, c.y + dz))

## Casa de 5x5 con muros de 3 y puerta al sur; su interior es el hogar y el refugio.
func house(mat: String = "piedra") -> void:
	for x in range(-2, 3):
		for z in range(-2, 3):
			if absi(x) < 2 and absi(z) < 2:
				w._bc_blk(Vector3i(c.x + x, -1, c.y + z), {"p": "suelo", "m": "madera", "r": 0})
				w._bc_blk(Vector3i(c.x + x, 3, c.y + z), {"p": "tejado", "m": "madera", "r": 0})
			if absi(x) == 2 or absi(z) == 2:
				if x == 0 and z == 2:
					piece(x, z, "puerta")
				else:
					for h in 3:
						w._bc_blk(Vector3i(c.x + x, h, c.y + z), {"p": "muro", "m": mat, "r": 0})

## Recinto de radio `r` con portón al sur.
func wall(r: int, id: String, gate: String = "porton") -> void:
	for i in range(-r, r + 1):
		for p in [Vector2i(i, -r), Vector2i(i, r), Vector2i(-r, i), Vector2i(r, i)]:
			piece(p.x, p.y, id)
	if gate != "":
		piece(0, r, gate)

func chest(dx: int, dz: int, items: Dictionary) -> Vector2i:
	var t := tile(dx, dz)
	var b := {"type": "cofre", "level": 1, "owner": 1, "owner_name": "Anfitrion", "stock": 0.0, "items": items.duplicate(), "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])
	return t

func in_chest(t: Variant, id: String) -> int:
	return int(w.get_bld(t).get("items", {}).get(id, 0)) if t != null else 0

func person(job: String, dx: float, dz: float, extra: Dictionary = {}) -> NPC:
	var f := {"nombre": "%s%d" % [job, w.npcs.list.size()], "oficio": job, "rasgos": [], "nivel": 2,
		"equipo": {"herramienta": {"id": "espada_hierro"}}}
	f.merge(extra, true)
	return w.npcs.crear(f, at(dx, dz))

func set_time(day: int, h: float) -> void:
	var hours := (day - 1) * 24.0 + (h + 24.0 if h < 6.0 else h) - Clock.START_H
	w.clock.zero = w.game_time - hours * Clock.DAY_S / 24.0

func wipe() -> void:
	w.alarm.end()
	w.squads.clear()
	w.raids.load_state({})
	for id in w.npcs.list.keys():
		w.npcs._remove(w.npcs.list[id])
	for id in w.npcs.pets.keys():
		w.npcs.pets[id].queue_free()
		w.npcs.pets.erase(id)
	for id in w.enemies.list.keys():
		w.enemies.remove(id)
	for cc in w.diffs:
		for t in w.diffs[cc]["bld"].keys():
			w._bc("cl_bld", [t.x, t.y, {}])
			w.diffs[cc]["bld"].erase(t)
		for k in w.diffs[cc].get("blk", {}).keys():
			w._bc_blk(k, {})
	w.defense.invalidate()
	set_time(3, 9.0)
	w.difficulty = "normal"

## Avanza la simulación a mano; `each` puede cortar devolviendo true.
func sim(secs: float, each: Callable = Callable()) -> bool:
	var t := 0.0
	while t < secs:
		w.npcs.step(DT)
		w.squads.step(DT)
		w.raids.step(DT)
		w.alarm.step(DT)
		w.defense.tick(DT)
		w.game_time += DT
		t += DT
		if each.is_valid() and each.call():
			return true
	return false

func freeze(on: bool) -> void:
	w.squads.frozen = on
	w.npcs.frozen = on
	w.raids.frozen = on
	w.alarm.frozen = on

func players_at(dx: float, dz: float) -> void:
	srv.local_player.teleport(c.x + 0.5 + dx, c.y + 0.5 + dz)
	cli.local_player.teleport(c.x + 1.5 + dx, c.y + 0.5 + dz)

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("capturas="):
			shots = a.trim_prefix("capturas=")
	SaveStore.root = "user://pruebas_asalto_%d" % Time.get_ticks_usec()
	if shots != "":
		await capture(shots)
		quit(0)
		return
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	seed(7)
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Asalto")
	await wait_until(func(): return false, 0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	freeze(true)
	w.enemies.frozen = true
	w.enemies.auto_spawn = false
	c = find_flat()
	clear_zone()
	players_at(0, 55)
	await wait_until(func(): return false, 0.4)

	when_()
	sizes()
	stone()
	bell()
	dog_and_orders()
	loot()
	repair()
	prepared()
	save_load()
	await client()
	budget()

	print("fallos: %d" % fails)
	for x in [cli, srv]:
		x._stop_net()
		x.queue_free()
	await wait_until(func(): return false, 0.2)
	quit(1 if fails > 0 else 0)

# ------------------------------------------------------------------ cuándo
func when_() -> void:
	print("cuándo hay asalto")
	wipe()
	w.building.homes.clear()
	var r: Asalto = w.raids
	check(r.blocked() == "sin_hogar", "sin hogar no hay asalto")
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	chest(5, 0, {"tronco": 50})
	sim(1.0)
	check(r.blocked() == "" and r.next_day == 8, "con hogar: el primero, el día 8 (%d)" % r.next_day)
	set_time(7, 9.0)
	var real := w.players_root
	var empty := Node.new()
	w.players_root = empty
	sim(1.0)
	check(r.blocked() == "nadie" and not r.warned, "sin jugadores conectados no se anuncia")
	set_time(8, 22.0)
	sim(2.0)
	check(r.phase == "" and w.enemies.list.is_empty(), "sin jugadores conectados no hay asalto")
	w.players_root = real
	empty.free()
	w.difficulty = "tranquila"
	for h in [9.0, 19.0, 23.0]:
		set_time(int(h) % 2 + 8, h)
		sim(1.0)
	check(r.phase == "" and not r.warned and w.enemies.list.is_empty(), "en Tranquila no hay asalto")
	w.difficulty = "normal"
	r.next_day = 12
	set_time(10, 9.0)
	sim(1.0)
	check(not r.warned, "dos días antes, nada")
	set_time(11, 9.0)
	sim(1.0)
	check(r.warned and r.scout != null and r.camp != null and w.get_bld(r.smoke).get("type", "") == "fogata", "un día antes: aviso, humo y explorador")
	check(r.attack_h >= 18.0 and r.attack_h <= 23.0, "atacarán al atardecer o de noche (%.1f h)" % r.attack_h)
	var scout: Enemy = r.scout
	sim(3.0)
	var p0 := scout.combat_pos()
	srv.local_player.teleport(p0.x + 4.0, p0.y)
	sim(8.0)
	check(r.scared and (not is_instance_valid(scout) or scout.combat_pos().distance_to(p0) > 5.0), "al acercarte, el explorador huye")
	sim(10.0)
	players_at(0, 55)
	check(r.scout == null, "y desaparece")
	set_time(12, r.attack_h - 0.5)
	sim(1.0)
	check(r.phase == "", "antes de su hora no atacan")
	set_time(12, r.attack_h + 0.1)
	sim(1.0)
	check(r.phase == "asalto" and r.total == 3, "a su hora atacan (%d, mínimo con el explorador espantado)" % r.total)
	for e in w.enemies.list.values():
		w.enemies.hurt(e, 999.0, 1, e.combat_pos())
		if e.state != "dead":
			w.enemies._die(e)
	sim(2.0)
	check(r.phase == "" and r.next_day >= 17 and r.next_day <= 20, "el siguiente, 5 a 8 días después (día %d)" % r.next_day)
	set_time(r.next_day - 1, 10.0)
	sim(1.0)
	set_time(r.next_day, 20.0)
	r.attack_h = 18.0
	sim(1.0)
	check(r.phase == "asalto", "y vuelve")
	set_time(w.clock.day(), 23.5)
	sim(1.0)
	check(r.phase == "asalto", "de noche siguen")
	set_time(w.clock.day() + 1, 6.2)
	var at_dawn := r.phase
	sim(1.0)
	check(at_dawn == "asalto" and r.phase != "asalto", "al amanecer se retiran")
	sim(70.0)
	check(r.phase == "" and w.enemies.list.values().filter(func(e): return e.state != "dead").is_empty(), "y se van")

func sizes() -> void:
	print("tamaño")
	var r: Asalto = w.raids
	check(r.size_for(0, 1, false, false) == 3, "pobre y solo: 3")
	check(r.size_for(600, 4, false, false) > r.size_for(100, 2, false, false), "crece con riquezas y gente")
	check(r.size_for(100000, 40, true, false) == 14 and r.size_for(100000, 40, false, true) < 14, "tope 14; espantado el explorador, menos")

# ------------------------------------------------------------------ piedra
func stone() -> void:
	print("la piedra no se rompe")
	wipe()
	house("piedra")
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	wall(8, "muro_adarve", "")
	var goods := chest(5, 0, {"tronco": 100})
	check(not w.defense.damage(tile(0, 8), 99999.0) and not blk(0, 8).has("dmg"), "el muro de piedra no recibe daño")
	set_time(3, 20.0)
	w.raids.start(6, at(0, 24))
	sim(25.0)
	var whole := true
	for i in range(-8, 9):
		for p in [Vector2i(i, -8), Vector2i(i, 8), Vector2i(-8, i), Vector2i(8, i)]:
			whole = whole and blk(p.x, p.y).get("d", "") == "muro_adarve" and not blk(p.x, p.y).has("dmg")
	var inside := w.enemies.list.values().any(func(e): return absf(e.combat_pos().x - c.x - 0.5) < 7.5 and absf(e.combat_pos().y - c.y - 0.5) < 7.5)
	check(whole and not inside and in_chest(goods, "tronco") == 100, "recinto de piedra: no entran, no dañan, no roban")

# ------------------------------------------------------------------ campana
func bell() -> void:
	print("campana: cada rol a su puesto")
	wipe()
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	wall(10, "empalizada")
	piece(-7, -7, "campanario")
	piece(5, 8, "muro_adarve")
	var armory := chest(6, 0, {"lanza_piedra": 1})
	var guard := person("guardia", 4, 3, {"rol": "escudero"})
	var archer := person("cazador", 4, 4, {"rol": "arquero", "equipo": {"herramienta": {"id": "arco"}}})
	var lancer := person("guardia", -4, 3, {"rol": "lancero"})
	var healer := person("sanador", -4, 4)
	var farmer := person("agricultor", 6, 2, {"equipo": {}})
	var cook := person("cocinero", -5, 2)
	var sick := person("lenador", -5, 4)
	sick.ficha["necesidades"]["salud"] = 35.0
	var kid := person("vecino", 5, 5, {"nino": true, "vecino": true})
	var watch := person("guardia", -6, -6, {"rol": "vigia"})
	sim(2.0)
	check(not w.alarm.active(), "sin enemigos no suena")
	var e := w.enemies.spawn("bandido", at(-4, -22))
	sim(4.0)
	check(w.alarm.active(), "el vigía en el campanario lo ve por encima del muro y toca")
	w.enemies.remove(e.id)
	var foe := w.enemies.spawn("bandido", at(0, 19))
	var keep := func():
		foe.hp = foe.max_hp
		if w.squads.unit_of(guard) != null:
			w.squads.unit_of(guard).cool = 5.0
		return false
	sim(20.0, keep)
	var room := w.building.room_at(tile(0, 0))
	for n in [kid, cook, sick]:
		var t := Vector2i(floori(n.st.x), floori(n.st.z))
		check(t in room and n.state == "refugiarse", "%s: al refugio (%s)" % [n.display_name, n.state])
	check(archer.has_meta("alto") and archer.st.y > w.building.base_y(tile(0, 0)) + 1.0, "el arquero, arriba (%.1f m)" % (archer.st.y - w.building.base_y(tile(0, 0))))
	for n in [guard, lancer, healer, farmer]:
		check(n.squad == w.alarm.squad and n.squad != 0, "%s: en el grupo de defensa" % n.display_name)
	check(w.squads.unit_of(guard).role == "escudero" and w.squads.unit_of(lancer).role == "lancero" and w.squads.unit_of(healer).role == "sanador", "con su rol")
	check(guard.combat_pos().distance_to(at(0, 10)) < 6.0, "los escudos, al portón (a %.1f m)" % guard.combat_pos().distance_to(at(0, 10)))
	check(farmer.ficha["equipo"].get("herramienta", {}).get("id", "") == "lanza_piedra" and in_chest(armory, "lanza_piedra") == 0, "el desarmado coge un arma de la armería")
	check(healer.combat_pos().y < guard.combat_pos().y, "el sanador, detrás de la línea")
	w.enemies.remove(foe.id)
	sim(50.0)
	check(w.alarm.active(), "a los 50 s sin enemigos sigue")
	sim(20.0)
	check(not w.alarm.active() and guard.squad == 0, "a los 60 s, fin de la alarma")
	check(not archer.has_meta("alto") and in_chest(armory, "lanza_piedra") == 1 and farmer.ficha["equipo"].is_empty(), "bajan y devuelven las armas")

func dog_and_orders() -> void:
	print("perro y órdenes")
	wipe()
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	var guard := person("guardia", 4, 3)
	var e := w.enemies.spawn("bandido", at(0, 30))
	sim(3.0)
	check(not w.alarm.active(), "sin vigía ni perro, nadie toca la campana")
	w.npcs.spawn_pet("dog", at(0, 16))
	sim(3.0)
	check(w.alarm.active(), "el perro huele, ladra y suena la alarma")
	w.enemies.remove(e.id)
	players_at(-12, 0)
	w.alarm.srv_order("reunir")
	sim(10.0)
	check(w.squads.list[w.alarm.squad]["order"] == "reunir" and guard.combat_pos().distance_to(at(-12, 0)) < 3.0, "reunir aquí")
	players_at(10, 0)
	w.alarm.srv_order("mantener")
	sim(10.0)
	check(w.squads.list[w.alarm.squad]["order"] == "mantener" and guard.combat_pos().distance_to(at(10, 0)) < 3.0, "mantener")
	w.alarm.srv_order("replegar")
	sim(15.0)
	check(guard.combat_pos().distance_to(at(0, 0)) < 3.0, "replegarse al refugio (a %.1f m)" % guard.combat_pos().distance_to(at(0, 0)))
	players_at(0, 55)

# ------------------------------------------------------------------ robar
func loot() -> void:
	print("sin muros: roban, se lo llevan y se recupera")
	wipe()
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	var a := chest(5, 0, {"tronco": 100})
	var b := chest(-5, 0, {"piedra": 50})
	var r: Asalto = w.raids
	set_time(3, 20.0)
	r.start(6, at(0, 28))
	var ended := sim(150.0, func(): return r.phase == "")
	var lost_a := 100 - in_chest(a, "tronco")
	var lost_b := 50 - in_chest(b, "piedra")
	check(ended and lost_a + lost_b > 0, "se llevan bienes (%d y %d)" % [lost_a, lost_b])
	check(lost_a <= 20 and lost_b <= 10, "nunca más del 20 %% de cada cofre")
	check(r.chest != null and in_chest(r.chest, "tronco") == lost_a and in_chest(r.chest, "piedra") == lost_b, "lo robado está en su campamento")
	check(Vector2(r.chest).distance_to(at(0, 0)) > 50.0, "lejos de la finca (%.0f m)" % Vector2(r.chest).distance_to(at(0, 0)))
	var camp: Vector2i = r.chest
	Inv.norm(w.inv.get_or_add(1, {}))
	srv.local_player.teleport(camp.x + 0.5, camp.y + 1.6)
	var had := Inv.count(w.inv[1], "tronco")
	w.srv_interact(camp.x, camp.y)
	sim(1.0)
	check(Inv.count(w.inv[1], "tronco") == had + lost_a and r.chest == null and w.get_bld(camp).is_empty(), "y se recupera allí")
	players_at(0, 55)

# ------------------------------------------------------------------ reparar
func repair() -> void:
	print("reparación")
	wipe()
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	piece(5, 5, "empalizada")
	piece(6, 5, "porton")
	var goods := chest(5, 0, {"tronco": 20, "cuerda": 20, "tablones": 20, "clavos": 20})
	var plan := {}
	for p in [Vector2i(5, 5), Vector2i(6, 5)]:
		for h in Building.height_of(blk(p.x, p.y)):
			plan[Vector3i(c.x + p.x, h, c.y + p.y)] = blk(p.x, p.y, h).duplicate()
	var builder := person("constructor", 3, 3, {"equipo": {"herramienta": {"id": "martillo"}}, "plano": plan})
	w.defense.damage(tile(5, 5), 120.0)
	var cost := Estructuras.repair_cost(blk(5, 5))
	var full := Building.cost_of("porton", "madera")
	w.building.remove_piece(Vector3i(c.x + 6, 0, c.y + 5), blk(6, 5))
	var job: NpcJob = w.npcs._jobs["constructor"]
	var before := {}
	for id in ["tronco", "cuerda", "tablones", "clavos"]:
		before[id] = in_chest(goods, id)
	for i in 3:
		var t: Dictionary = job.tarea(builder)
		if t.has("fn"):
			t["fn"].call()
	check(not blk(5, 5).has("dmg") and blk(6, 5, 2).get("d", "") == "porton" and blk(6, 5, 2).get("top", 0) == 2, "repara lo dañado y rehace lo roto entero")
	var right := true
	for id in before:
		right = right and before[id] - in_chest(goods, id) == int(cost.get(id, 0)) + int(full.get(id, 0))
	check(right, "cobra la pieza alta una sola vez (%s + %s)" % [cost, full])

# ------------------------------------------------------------------ finca preparada
func prepared() -> void:
	print("finca preparada, sin el jugador")
	wipe()
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	wall(9, "empalizada", "porton_reforzado")
	piece(-6, -6, "campanario")
	var goods := chest(5, 0, {"tronco": 100})
	for i in 4:
		person("guardia", -3 + i * 2, 5, {"rol": "escudero" if i < 2 else "lancero", "nivel": 3})
	for i in 3:
		piece(-3 + i * 3, 7, "muro_adarve")
		person("cazador", -3 + i * 3, 4, {"rol": "arquero", "equipo": {"herramienta": {"id": "arco"}}})
	person("sanador", 0, 3)
	person("guardia", -5, -5, {"rol": "vigia", "turno": "noche"})
	var r: Asalto = w.raids
	set_time(3, 20.0)
	r.start(5, at(0, 30))
	var rang := [false]
	var ended := sim(240.0, func():
		rang[0] = rang[0] or w.alarm.active()
		return r.phase == "")
	var taken := 100 - in_chest(goods, "tronco")
	print("  (terminado %s, robado %d)" % [ended, taken])
	check(rang[0] and ended and taken == 0, "suena la campana y rechazan el asalto sin perder nada")

func save_load() -> void:
	print("guardado")
	var r: Asalto = w.raids
	r.next_day = 33
	r.warned = true
	r.camp = tile(40, 0)
	r.loot = {"tronco": 3}
	var d: Dictionary = w.save_dict()["raids"]
	r.load_state({})
	check(r.next_day == -1, "se limpia")
	r.load_state(d)
	check(r.next_day == 33 and r.warned and r.camp == tile(40, 0) and r.loot == {"tronco": 3}, "guarda fecha, aviso, campamento y botín")
	r.load_state({})

# ------------------------------------------------------------------ red
func client() -> void:
	print("cliente")
	wipe()
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	piece(-6, 0, "campanario")
	var cw: World = cli.world
	person("guardia", 4, 3)
	var sp: Player = srv.players.get_node(str(cli.local_player.peer_id))
	cli.local_player.teleport(c.x - 4.5, c.y + 0.5)
	check(await wait_until(func(): return absf(sp.px - (c.x - 4.5)) < 0.5 and cw.building.get_block(Vector3i(c.x - 6, 0, c.y)).get("d", "") == "campanario", 5.0), "el cliente junto al campanario")
	check(cw.alarm.prompt(cli.local_player).ends_with("Tocar la campana") and cw.alarm.use(cli.local_player), "el cliente toca la campana")
	check(await wait_until(func(): return w.alarm.active() and cw.alarm.active(), 5.0), "suena en los dos")
	sim(1.0)
	cw.alarm.order("reunir")
	check(await wait_until(func(): return w.alarm.manual == "reunir", 5.0), "y da órdenes")
	set_time(3, 20.0)
	w.raids.start(4, at(0, 28))
	check(await wait_until(func(): return cw.raids.cl_phase == "asalto" and cw.raids.cl_count == 4 and cw.enemies.list.size() == 4, 5.0), "ve el asalto")
	for id in w.enemies.list.keys():
		w.enemies.remove(id)
	sim(62.0)
	check(await wait_until(func(): return not cw.alarm.active() and cw.raids.cl_phase == "", 5.0), "y el final")
	players_at(0, 55)

# ------------------------------------------------------------------ presupuesto
func budget() -> void:
	print("14 contra 12")
	wipe()
	house()
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	wall(10, "empalizada")
	chest(5, 0, {"tronco": 200})
	var roles := ["escudero", "escudero", "escudero", "escudero", "lancero", "lancero", "lancero", "arquero", "arquero", "arquero", "sanador", "apoyo"]
	for i in roles.size():
		var job: String = {"escudero": "guardia", "lancero": "guardia", "arquero": "cazador", "sanador": "sanador"}.get(roles[i], "agricultor")
		person(job, (i % 6) * 1.4 - 4.0, 4.0 + int(i / 6) * 1.5, {"rol": roles[i]})
	set_time(3, 20.0)
	w.raids.start(14, at(0, 26))
	w.alarm.ring(at(0, 0))
	check(w.raids.total == 14 and w.squads.status(w.alarm.squad).get("total", 0) == 12, "14 atacantes y 12 aliados")
	var spent := [0.0, 0, 0.0]
	for i in int(40.0 / DT):
		w.npcs.step(DT)
		var t0 := Time.get_ticks_usec()
		w.squads.step(DT)
		w.raids.step(DT)
		w.alarm.step(DT)
		w.defense.tick(DT)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		w.game_time += DT
		spent[0] += ms
		spent[1] += 1
		spent[2] = maxf(spent[2], ms)
	var mean: float = spent[0] / spent[1]
	print("  (media %.2f ms, peor %.1f ms)" % [mean, spent[2]])
	check(mean <= BUDGET_MS, "dentro del presupuesto (%.2f de %.1f ms)" % [mean, BUDGET_MS])

# ------------------------------------------------------------------ capturas
func capture(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var m: Node = load("res://main.tscn").instantiate()
	m.name = "Fotos"
	m.show_menu = false
	root.add_child(m)
	await process_frame
	seed(3)
	m.start_solo(2024, 62500.0, "Ana", Color.RED, "FotosAsalto")
	await wait_until(func(): return false, 0.3)
	srv = m
	cli = m
	w = m.world
	w.enemies.auto_spawn = false
	c = find_flat()
	clear_zone()
	freeze(true)
	w.enemies.frozen = true
	m.local_player.teleport(c.x + 0.5, c.y + 4.5)
	await wait_until(func(): return w.chunks.size() >= 40, 40.0)
	house()
	w.building.homes["Ana"] = Vector3i(c.x, 0, c.y)
	wall(9, "empalizada")
	piece(-6, -6, "campanario")
	piece(-3, 8, "muro_adarve")
	piece(3, 8, "muro_adarve")
	var goods := chest(4, 3, {"tronco": 100, "lanza_piedra": 2})
	for i in 4:
		person("guardia", -3 + i * 2, 5, {"rol": "escudero" if i < 2 else "lancero"})
	for i in 2:
		person("cazador", -3 + i * 6, 5, {"rol": "arquero", "equipo": {"herramienta": {"id": "arco"}}})
	person("guardia", -5, -5, {"rol": "vigia", "rutina": [[0, "trabajar"]]})
	set_time(3, 18.1)
	w.raids.start(9, at(0, 24))
	var shot := func(name: String, secs: float) -> void:
		sim(secs)
		m.zoom = 1
		m.local_player.hp = 100.0
		for i in 40:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir.path_join(name + ".png"))
		print("captura ", name, " · alarma ", w.alarm.active(), " · quedan ", w.raids.standing().size(), " · portón ", blk(0, 9).get("d", "roto"), " ", blk(0, 9).get("dmg", 0.0), " · cofre ", in_chest(goods, "tronco"))
	m.local_player.teleport(c.x - 5.5, c.y + 4.5)       # a un lado, sin estorbar
	await shot.call("1_llegan", 4.0)
	await shot.call("2_campana_y_defensa", 7.0)
	# la misma finca sin nadie que la defienda: rompen el portón, roban y se van
	w.alarm.end()
	for id in w.npcs.list.keys():
		w.npcs._remove(w.npcs.list[id])
	for id in w.enemies.list.keys():
		w.enemies.remove(id)
	w.squads.clear()
	w.raids.load_state({})
	set_time(3, 18.1)
	w.raids.start(7, at(0, 20))
	await shot.call("3_rompen_la_empalizada", 11.0)
	await shot.call("4_roban", 16.0)
	sim(150.0, func(): return w.raids.phase == "")
	if w.raids.chest != null:
		m.local_player.teleport(w.raids.chest.x + 0.5, w.raids.chest.y + 2.5)
		await wait_until(func(): return false, 3.0)
		await shot.call("5_campamento", 0.1)
