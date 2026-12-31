# © 2026 Byleem Codex.
# Personas: contratar, horario de un día entero con puertas, avisos de falta, ánimo y marcha, oficios, caja de
# sueldos, resumidas, guardado, anfitrión + cliente y rendimiento (12 cerca y 60 lejos).
#   godot --headless --path . -s tests/test_npc.gd
extends SceneTree

const PORT := 17816
const BUDGET_MS := 2.0        # IA en el anfitrión, media (PLAN_JUEGO, presupuestos)
var fails := 0
var srv: Node
var cli: Node
var w: World
var d: NpcDirector
var p: Player
var c: Vector2i              # centro de la zona de pruebas
var said: Array = []
var tree_id := ""
var rock_id := ""

func check(ok: bool, msg: String) -> void:
	print("  ok   " if ok else "  FALLO ", msg)
	fails += int(not ok)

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

func set_time(day: int, h: float) -> void:
	w.clock.zero = w.game_time - (fposmod(h - Clock.DAWN, 24.0) + Clock.DAWN - Clock.START_H + 24.0 * (day - 1)) * 60.0

## Avanza la simulación `secs` segundos en pasos de `dt`; `each` se llama tras cada paso.
func sim(secs: float, dt: float = 0.1, each: Callable = Callable()) -> void:
	var t := 0.0
	while t < secs:
		w.game_time += dt
		t += dt
		d.step(dt)
		w.eco.produce(0.0)
		if each.is_valid():
			each.call()

func find_flat(from: int) -> Vector2i:
	var wg := w.wg
	for r in range(from, 3000, 7):
		for k in 90:
			var t := Vector2i(int(r * cos(k * TAU / 90.0)), int(r * sin(k * TAU / 90.0)))
			var lv := wg.level(t.x, t.y)
			var ok := lv < 1000
			for dx in range(-14, 15):
				for dz in range(-14, 15):
					var q := t + Vector2i(dx, dz)
					if ok and (wg.level(q.x, q.y) != lv or wg.is_water_tile(q.x, q.y, lv) or wg.ramp_at(q.x, q.y, lv) != WorldGen.NONE_RAMP):
						ok = false
			if ok:
				return t
	return Vector2i(60, 60)

func clear_zone(at: Vector2i, r: int = 18) -> void:
	for m in [srv, cli]:
		var world: World = m.world
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var t := at + Vector2i(dx, dz)
				world._d(world.chunk_of(t), true)["rm"][t] = world.game_time

func block(t: Vector2i, piece: String, h: int = 0) -> void:
	w._bc_blk(Vector3i(t.x, h, t.y), {"p": piece, "m": "madera", "r": 0} if piece != "" else {})

## Casa de 4×4 por dentro con puerta al sur; devuelve la casilla de la puerta.
func house(at: Vector2i) -> Vector2i:
	var door := at + Vector2i(1, 4)
	for x in range(-1, 5):
		for z in range(-1, 5):
			var t := at + Vector2i(x, z)
			var edge := x == -1 or x == 4 or z == -1 or z == 4
			if edge:
				if t == door:
					for h in 3:
						block(t, "puerta", h)
				else:
					block(t, "muro")
			else:
				block(t, "suelo", Building.FLOOR_H)
				block(t, "tejado", 3)
	return door

func build(t: Vector2i, type: String, extra: Dictionary = {}) -> Dictionary:
	var b := {"type": type, "level": 1, "owner": 1, "owner_name": "Anfitrion", "stock": 0.0, "items": {}, "buf": {}}
	b.merge(extra, true)
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])
	return b

func chest(t: Vector2i, items: Dictionary) -> Dictionary:
	var b := build(t, "cofre")
	Slots.box(b)
	for id in items:
		Slots.insert(b["s"], 0, Slots.BOX_SIZE, {"id": id, "n": int(items[id])})
		if Economy.max_dur(id) > 0:
			for sl in b["s"]:
				if sl != null and sl["id"] == id:
					sl["d"] = Economy.max_dur(id)
	Slots.sync(b)
	return b

func has(t: Vector2i, id: String) -> int:
	return NpcStore.contar(NpcStore.cofre(w, t), id)

func prop(t: Vector2i, kind: String, id: String) -> void:
	w._d(w.chunk_of(t), true)["rm"].erase(t)
	w._prop_cache[t] = {"t": t, "kind": kind, "id": id, "off": Vector2.ZERO}

func coins(t: Vector2i) -> int:
	return NpcStore.monedas(w.get_bld(t))

func person(job: String, at: Vector2i, extra: Dictionary = {}) -> NPC:
	var f := {"nombre": job.capitalize(), "oficio": job, "rasgos": [], "nivel": 1}
	f.merge(extra, true)
	return d.crear(f, Vector2(at.x + 0.5, at.y + 0.5))

func wipe() -> void:
	for id in d.list.keys():
		d._remove(d.list[id])
	for id in w.enemies.list.keys():
		w.enemies.remove(id)
	said.clear()
	d._said.clear()

## Juega hasta que `cond`, como mucho `secs` segundos simulados.
func until(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		sim(1.0)
		t += 1.0
	return cond.call()

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	SaveStore.root = "user://pruebas_npc_%d" % Time.get_ticks_usec()
	seed(11)
	if not Economy.data["objetos"].has("moneda"):        # la define el comercio (otro carril)
		Economy.data["objetos"]["moneda"] = {"nombre": "Moneda", "color": "ffde5a", "forma": "mineral", "pila": 999}
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "NPC")
	await wait_until(func(): return false, 0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	w = srv.world
	d = w.npcs
	d.frozen = true
	w.enemies.auto_spawn = false
	w.message.connect(func(t): said.append(t))
	p = w.players_root.get_node("1")
	tree_id = w.pack.sprites_of("naturaleza/arboles")[0]
	rock_id = w.pack.sprites_of("naturaleza/rocas")[0]
	c = find_flat(80)
	clear_zone(c)
	srv.local_player.teleport(c.x + 0.5, c.y - 8.5)
	cli.local_player.teleport(c.x + 3.5, c.y - 8.5)
	await wait_until(func(): return false, 0.4)

	await day_and_hire()
	lacks()
	morale()
	jobs()
	pay_box_and_save()
	await network()
	performance()

	print("fallos: ", fails)
	quit(1 if fails > 0 else 0)

func day_and_hire() -> void:
	print("-- contratar y un día entero")
	set_time(2, 6.0)
	var ficha := {"nombre": "Bruno", "oficio": "lenador", "nivel": 1, "rasgos": ["ordenado", "charlatan"], "sueldo": 4}
	check(d.hire(ficha, 1) == "Necesitas una cama libre bajo techo", "sin cama no se contrata")
	var home := c + Vector2i(-6, -2)
	var door := house(home)
	build(home, "cama")
	check(d.hire(ficha, 1) == "", "con cama libre se contrata")
	var n: NPC = d.list.values()[0]
	check(n.is_in_group("npc") and n.npc_id != "" and n.display_name == "Bruno" and n.job == "lenador" and n.get_parent() == w
		and n.combat_pos().distance_to(Vector2(p.px, p.pz)) < 2.0, "persona en el grupo npc, junto a quien contrata")
	check(n.ficha["cama"] == home, "tiene su cama")
	check(d.hire({"oficio": "minero"}, 1) == "Necesitas una cama libre bajo techo", "una cama, una persona")
	var box := c + Vector2i(2, -2)
	chest(box, {"hacha_hierro": 1, "pan": 10})
	var pay := c + Vector2i(2, 0)
	build(pay, "caja_sueldos", {"items": {"moneda": 100}})
	var trees: Array = []
	for i in 14:
		var t := c + Vector2i(5 + i % 4, -4 + (i / 4) * 3)
		prop(t, "tree", tree_id)
		trees.append(t)
	n.ficha["zona"] = [c.x + 4, c.y - 6, c.x + 10, c.y + 8]
	var seen := {}
	var door_opened := [false]
	var at_night := [false, false]
	sim(1440.0, 0.1, func():
		var h := int(w.hora)
		seen.get_or_add(h, {})[n.state] = true
		if w.building.get_block(Vector3i(door.x, 0, door.y)).get("o", false):
			door_opened[0] = true
		if h == 23 and n.state == "dormir" and Vector2i(floori(n.st.x), floori(n.st.z)).distance_to(home) < 2.0:
			at_night[0] = true
		if h == 3 and n.state == "dormir":
			at_night[1] = true)
	check(d.list.has(n.npc_id), "sigue tras un día")
	check(at_night[0] and at_night[1], "duerme en su cama de noche")
	check(seen.get(9, {}).has("trabajar") and seen.get(15, {}).has("trabajar"), "trabaja por la mañana y por la tarde")
	check(seen.get(12, {}).has("comer") and seen.get(19, {}).has("ocio"), "come al mediodía y descansa por la tarde")
	check(int(n.ficha.get("comidas", 0)) >= 2 and has(box, "pan") <= 8, "come de los cofres (%d comidas en el día y la tarde siguiente)" % n.ficha.get("comidas", 0))
	check(n.atascos == 0 and String(n.ficha.get("problema", "")) == "", "sin atascos ni quejas (%d, '%s')" % [n.atascos, n.ficha.get("problema", "")])
	check(door_opened[0] and not w.building.get_block(Vector3i(door.x, 0, door.y)).get("o", false), "abre la puerta y la cierra")
	check(n.ficha["equipo"].get("herramienta", {}).get("id", "") == "hacha_hierro", "cogió el hacha del cofre")
	var wood: int = has(box, "tronco") + int(n.ficha["bolsa"].get("tronco", 0))
	check(wood >= 10 and has(box, "tronco") > 0, "dejó troncos en el cofre (%d en total, %.1f por minuto real de jornada)" % [wood, wood / 11.0])
	check(d.plantones.size() + trees.filter(func(t): return not w.prop_present(t).is_empty()).size() == trees.size(), "cada árbol talado queda replantado")
	var first: Vector2i = d.plantones.keys()[0]
	sim(float(NpcDirector.mundo("rebrote_s")) + 5.0, 1.0)
	check(not w.prop_present(first).is_empty() or d.plantones.has(first) and float(d.plantones[first]) > w.game_time, "el plantón vuelve a ser árbol")
	check(coins(pay) == 96, "cobró un día de la caja (quedan %d)" % coins(pay))
	wipe()

func lacks() -> void:
	print("-- lo que falta, lo dice")
	for t in [c + Vector2i(2, -2), c + Vector2i(2, 0)]:
		w._d(w.chunk_of(t))["bld"].erase(t)
	set_time(2, 8.0)
	var n := person("lenador", c, {"cama": c + Vector2i(-6, -2)})
	sim(12.0)
	check(n.ficha.get("problema", "") == "falta herramienta: hacha" and said.any(func(t): return "herramienta" in t), "sin herramienta avisa (%s)" % n.ficha.get("problema", ""))
	n.ficha["necesidades"]["hambre"] = 10.0
	check(until(func(): return n.ficha.get("problema", "") == "no hay comida", 60.0) and said.any(func(t): return "comida" in t), "sin comida avisa")
	wipe()

func morale() -> void:
	print("-- ánimo y marcha (resumidas, lejos)")
	set_time(2, 6.0)
	var spots: Array = []
	for i in 4:
		spots.append(c + Vector2i(400 + i * 150, 0))
	var people: Array = []
	var kinds := ["todo", "sin paga", "sin comida", "sin cama"]
	for i in 4:
		var at: Vector2i = spots[i]
		var bed: Variant = null
		if kinds[i] != "sin cama":
			house(at)
			build(at, "cama")
			bed = at
		chest(at + Vector2i(7, 0), {} if kinds[i] == "sin comida" else {"pan": 99})
		build(at + Vector2i(7, 2), "caja_sueldos", {} if kinds[i] == "sin paga" else {"items": {"moneda": 200}})
		people.append(person("vecino" if false else "sanador", at + Vector2i(2, 7), {"cama": bed, "nombre": kinds[i]}).npc_id)
	d.gone.clear()
	sim(1440.0 * 6, 10.0)
	check(d.list.has(people[0]), "con casa, comida y paga se queda (ánimo %d)" % (d.list[people[0]].ficha["necesidades"]["animo"] if d.list.has(people[0]) else -1))
	for i in range(1, 4):
		var why := ""
		for g in d.gone:
			if g[0] == kinds[i]:
				why = g[1]
		check(not d.list.has(people[i]) and why != "", "%s: se marcha (%s)" % [kinds[i], why])
	wipe()

func jobs() -> void:
	print("-- oficios")
	set_time(2, 8.0)
	var bed := c + Vector2i(-6, -2)
	var box := c + Vector2i(2, -2)
	var pay := c + Vector2i(2, 0)
	chest(box, {"pico_hierro": 1, "azada": 1, "martillo": 1, "lanza_piedra": 2, "forraje": 30, "harina": 8, "cubo_agua": 4, "vendaje": 3, "tablones": 40, "tronco": 60})
	build(pay, "caja_sueldos", {"items": {"moneda": 50}})
	var base := {"cama": bed, "cofre": box, "entrega": box, "zona": [c.x + 3, c.y - 6, c.x + 11, c.y + 8]}
	var run := func(job: String, cond: Callable, msg: String, secs: float) -> NPC:
		set_time(2, 8.0)
		var n := person(job, c, base.duplicate(true))
		var done := until(func(): return cond.call(n), secs)
		check(done, "%s: %s%s" % [job, msg, "" if done else " (problema: %s, estado %s, haciendo %s)" % [n.ficha.get("problema", ""), n.state, n.ficha.get("haciendo", "")]])
		return n
	var rock := c + Vector2i(6, 2)
	prop(rock, "rock", rock_id)
	run.call("minero", func(n): return w.prop_present(rock).is_empty() and Eco.total(n.ficha["bolsa"]) > 0, "pica la roca de su zona", 200.0)
	wipe()
	var farm := c + Vector2i(6, 4)
	build(farm, "huerto", {"buf": {"verdura": 5}})
	run.call("agricultor", func(n): return int(n.ficha["bolsa"].get("verdura", 0)) >= 5, "cosecha el huerto", 60.0)
	wipe()
	var trough := c + Vector2i(8, 4)
	build(trough, "comedero")
	run.call("pastor", func(_n): return int(w.get_bld(trough).get("feed", {}).get("forraje", 0)) > 0, "llena el comedero con forraje del cofre", 60.0)
	wipe()
	build(c + Vector2i(8, -4), "cocina")
	run.call("cocinero", func(_n): return has(box, "pan") > 0, "cocina pan", 120.0)
	wipe()
	var wall := c + Vector2i(7, 6)
	block(wall, "muro")
	var builder := person("constructor", c, base.duplicate(true))
	d.srv_config(builder.npc_id, "plano")
	block(wall, "")
	check(until(func(): return w.building.get_block(Vector3i(wall.x, 0, wall.y)).get("p", "") == "muro", 60.0), "constructor: vuelve a levantar el muro del plano")
	wipe()
	var foe: Enemy = null
	w.enemies.frozen = true
	foe = w.enemies.spawn("limo", Vector2(c.x + 4.5, c.y + 0.5))
	var hp := foe.hp
	run.call("guardia", func(n): return n.state == "pelear" and (not is_instance_valid(foe) or foe.hp < hp), "pelea con el enemigo que ve", 30.0)
	var shy := person("minero", c, base.duplicate(true))
	sim(3.0)
	check(shy.state == "refugiarse", "los demás se refugian (%s)" % shy.state)
	wipe()
	w.enemies.frozen = false
	var deer := w.animals.spawn("oveja", Vector2(c.x + 9.5, c.y + 0.5))
	var aid := deer.id
	run.call("cazador", func(n): return not w.animals.list.has(aid) and Eco.total(n.ficha["bolsa"]) > 0, "caza y trae la carne", 90.0)
	wipe()
	var before := coins(pay)
	run.call("comerciante", func(_n): return coins(pay) > before, "vende el excedente y deja monedas", 300.0)
	wipe()
	var hurt := person("vecino", c + Vector2i(1, 3), {"vecino": false, "cama": bed})
	hurt.ficha["necesidades"]["salud"] = 20.0
	hurt.ficha["rutina"] = [[0.0, "ocio"]]
	run.call("sanador", func(_n): return float(hurt.ficha["necesidades"]["salud"]) > 45.0, "cura con vendas", 60.0)
	wipe()
	w.difficulty = "dura"
	var fallen := person("minero", c, base.duplicate(true))
	d.herir(fallen, 100.0)
	sim(3.0)
	check(fallen.state == "caido", "sin salud cae")
	sim(70.0)
	check(not d.list.has(fallen.npc_id), "en Dura muere si nadie lo rescata en 60 s")
	w.difficulty = "normal"
	fallen = person("minero", c + Vector2i(0, -7), base.duplicate(true))
	d.herir(fallen, 100.0)
	sim(3.0)
	srv.local_player.teleport(fallen.st.x, fallen.st.z)
	d.srv_config(fallen.npc_id, "ayudar")
	check(fallen.state != "caido" and fallen.ficha["necesidades"]["salud"] > 0.0, "un jugador lo pone en pie")
	var villagers := d.residents("vado", [c + Vector2i(-10, 8), c + Vector2i(-10, 11)])
	check(villagers.size() == 2 and d.residents("vado", [c]).size() == 2 and d.pets.size() >= 1, "vecinos de un pueblo (una vez) y mascota")
	var pet: NpcPet = d.pets.values()[0]
	srv.local_player.teleport(pet.st.x + 0.5, pet.st.z)
	d.srv_pet(pet.id)
	check(pet.owner_name == "Anfitrion", "la mascota te sigue")
	wipe()

func pay_box_and_save() -> void:
	print("-- caja de sueldos y guardado")
	var pay := c + Vector2i(2, 0)
	build(pay, "caja_sueldos")
	srv.local_player.teleport(pay.x + 0.5, pay.y + 1.5)
	w.inv[1] = {}
	w.give(1, "moneda", 30, true)
	w.srv_interact(pay.x, pay.y)
	check(coins(pay) == 30 and Inv.count(w.inv[1], "moneda") == 0, "deja las monedas en la caja")
	w.srv_interact(pay.x, pay.y)
	check(coins(pay) == 0 and Inv.count(w.inv[1], "moneda") == 30, "y las recupera, sin duplicar")
	var n := person("guardia", c, {"sueldo": 7, "nivel": 2, "zona": [c.x, c.y, c.x + 5, c.y + 5]})
	var id := n.npc_id
	var data := w.save_dict()
	check(data["npcs"]["list"].size() == 1, "se guarda")
	check(SaveStore.save("P", data), "escribe el mundo")
	var back := SaveStore.load_world("P")
	d.load_state(back["npcs"])
	d._check_world()
	var m: NPC = d.list.get(id)
	check(m != null and m.ficha["sueldo"] == 7 and m.ficha["zona"] == [c.x, c.y, c.x + 5, c.y + 5] and m.job == "guardia"
		and m.combat_pos().distance_to(Vector2(c.x + 0.5, c.y + 0.5)) < 0.1, "y vuelve igual")
	for i in 2:
		build(c + Vector2i(3 + i * 2, 10), "estaca")
	srv.local_player.teleport(c.x + 4.5, c.y + 10.5)
	d.srv_config(id, "zona")
	check(m.ficha["zona"] == [c.x + 3, c.y + 10, c.x + 5, c.y + 10], "la zona sale de las estacas")
	wipe()

func network() -> void:
	print("-- cliente")
	set_time(2, 9.0)
	var cd: NpcDirector = cli.world.npcs
	var n := person("minero", c + Vector2i(0, -5), {"cama": c + Vector2i(-6, -2), "nombre": "Rita"})
	d.frozen = false
	check(await wait_until(func(): return cd.list.has(n.npc_id), 5.0), "el cliente ve a la persona")
	var m: NPC = cd.list.get(n.npc_id)
	check(m != null and m.display_name == "Rita" and m.job == "minero" and m.is_in_group("npc"), "con su ficha")
	check(await wait_until(func(): return m != null and m.combat_pos().distance_to(n.combat_pos()) < 0.6 and m.state == n.state, 5.0), "posición y estado replicados")
	cd.ask("srv_config", [n.npc_id, "oficio", "lenador"])
	check(await wait_until(func(): return n.job == "lenador" and m.job == "lenador", 5.0), "el cliente le cambia el oficio")
	cli.ui.open_npc(n.npc_id)
	await wait_until(func(): return false, 0.3)
	check(cli.ui.npc_panel.visible and cli.ui.npc_panel.marks.has("turno_noche"), "la ficha se abre en el cliente")
	cli.ui.npc_panel.marks["turno_noche"].pressed.emit()
	check(await wait_until(func(): return n.ficha["turno"] == "noche" and m.ficha["turno"] == "noche", 5.0), "y cambia el horario con el botón")
	cli.ui.close_all()
	cd.ask("srv_config", [n.npc_id, "despedir"])
	check(await wait_until(func(): return not cd.list.has(n.npc_id) and not d.list.has(n.npc_id), 5.0), "despedida en los dos")
	d.frozen = true

func performance() -> void:
	print("-- rendimiento: 12 cerca y 60 lejos")
	wipe()
	set_time(2, 8.0)
	srv.local_player.teleport(c.x + 0.5, c.y - 8.5)
	cli.local_player.teleport(c.x + 3.5, c.y - 8.5)
	var jobs_list := NpcDirector.JOBS
	var box := c + Vector2i(2, -2)
	chest(box, {"pico_hierro": 4, "azada": 4, "martillo": 4, "lanza_piedra": 4, "hacha_hierro": 4, "pan": 99, "tronco": 90})
	for i in 14:
		prop(c + Vector2i(5 + i % 4, -4 + (i / 4) * 3), "tree", tree_id)
	for i in 12:
		person(jobs_list[i % jobs_list.size()], c + Vector2i(-2 + i % 6, 2 + i / 6), {"cofre": box, "cama": c + Vector2i(-6, -2)})
	for i in 60:
		var at := c + Vector2i(500 + (i % 10) * 45, (i / 10) * 45)
		chest(at + Vector2i(2, 0), {"pico_hierro": 1, "azada": 1, "martillo": 1, "lanza_piedra": 1, "hacha_hierro": 1, "pan": 40})
		person(jobs_list[i % jobs_list.size()], at, {})
	var total := 0
	var times: Array = []
	var worst_at := 0
	var steps := 3600        # un minuto a 60 pasos por segundo
	for i in steps:
		w.game_time += 1.0 / 60.0
		var t0 := Time.get_ticks_usec()
		d.step(1.0 / 60.0)
		var us := Time.get_ticks_usec() - t0
		total += us
		if times.is_empty() or us > times.max():
			worst_at = i
		times.append(us)
	var avg := total / float(steps) / 1000.0
	times.sort()
	print("  medido: media %.3f ms por paso, p99 %.1f ms, peor %.1f ms en el paso %d (12 cerca, 60 lejos, %d pasos)" % [avg, times[int(steps * 0.99)] / 1000.0, times[-1] / 1000.0, worst_at, steps])
	var close := d.list.values().filter(func(n): return n.near).size()
	check(close == 12 and d.list.size() == 72, "12 cerca y 60 resumidos (%d, %d)" % [close, d.list.size()])
	check(avg < BUDGET_MS, "media por debajo de %.0f ms" % BUDGET_MS)
