# © 2026 Byleem Codex.
# Milicia, expediciones y proscritos (etapa 6, carril 6-G), con anfitrión y cliente a la vez.
#   godot --headless --path . -s tests/test_milicia.gd
extends SceneTree

const PORT := 17821
const SEED := 1234
const DT := 1.0 / 30.0
var fails := 0
var srv: Node
var cli: Node
var w: World
var p: Player
var mi: Militia
var c: Vector2i
var rack: Vector2i
var peer2 := 0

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

func find_flat() -> Vector2i:
	var wg := w.wg
	for r in range(80, 3000, 7):
		for k in 90:
			var t := Vector2i(int(r * cos(k * TAU / 90.0)), int(r * sin(k * TAU / 90.0)))
			var lv := wg.level(t.x, t.y)
			var ok := lv < 1000
			for dx in range(-8, 9):
				for dz in range(-8, 9):
					var q := t + Vector2i(dx, dz)
					if ok and (wg.level(q.x, q.y) != lv or wg.is_water_tile(q.x, q.y, lv) or not w.villages.of(Vector2(q)).is_empty()):
						ok = false
			if ok:
				return t
	return Vector2i(60, 60)

func there(peer: int, at: Vector2) -> bool:
	var q: Variant = w._player_pos(peer)
	return q != null and q.distance_to(at) < 0.5

func build(t: Vector2i, type: String) -> void:
	var b := {"type": type, "level": 1, "owner": 1, "owner_name": "Anfitrion", "stock": 0.0, "items": {}, "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])

func put(t: Vector2i, items: Dictionary) -> void:
	var b := Slots.box(w.get_bld(t))
	for id in items:
		var left := int(items[id])
		while left > 0:
			var n := mini(left, Economy.stack_of(id))
			Slots.insert(b["s"], 0, b["s"].size(), {"id": id, "n": n})
			left -= n
	NpcStore._publicar(w, t, b)

func empty(t: Vector2i) -> void:
	var b := Slots.box(w.get_bld(t))
	b["s"].fill(null)
	NpcStore._publicar(w, t, b)

## Todo lo que existe de un objeto: armero, manos, equipo puesto y suelo.
func total(id: String) -> int:
	var n := NpcStore.contar(Slots.box(w.get_bld(rack)), id)
	for s: NPC in w.npcs.list.values():
		n += int(s.ficha["equipo"].get("herramienta", {}).get("id", "") == id)
	for who in mi.kit:
		for slot in mi.kit[who]:
			if mi.kit[who][slot]["id"] == id:
				n += int(mi.kit[who][slot]["n"])
	for d in w.drops.values():
		if d["item"] == id:
			n += int(d["n"])
	return n

func hand(n: NPC) -> String:
	return String(n.ficha["equipo"].get("herramienta", {}).get("id", ""))

func worker(i: int) -> NPC:
	var n := w.npcs.crear({"nombre": "Tropa%02d" % i, "oficio": "lenador", "rasgos": []}, Vector2(c.x + 0.5 + i % 6 - 3, c.y + 2.5 + i / 6))
	return n

## Pasa la expedición: viaje de golpe y combate a pasos.
func travel() -> void:
	mi.expedition.step(float(mi.expedition.state["t"]) + 0.1)

func fight(each: Callable = Callable()) -> void:
	var t := 0.0
	while t < 200.0 and mi.expedition.state.get("phase", "") == "combate":
		w.squads.step(DT)
		w.game_time += DT
		mi.expedition.step(DT)
		if each.is_valid():
			each.call()
		t += DT

func ready_troop() -> Array:
	for n in mi.soldiers():
		n.ficha["entrenado"] = 0.0
		n.ficha["necesidades"]["salud"] = 100.0
		n.ficha["estado"] = "ocio"
		n.state = "ocio"
	return mi.soldiers().map(func(n): return n.npc_id)

func _initialize() -> void:
	SaveStore.root = "user://pruebas_milicia_%d" % Time.get_ticks_usec()
	await run()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

func run() -> void:
	SaveStore.delete_world("Milicia")
	srv = make_main("Srv")
	await process_frame
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Milicia")
	for i in 5:
		await physics_frame
	w = srv.world
	p = srv.local_player
	mi = w.militia
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false
	w.squads.frozen = true
	w.npcs.frozen = true
	cli = make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and cli.local_player != null, 20.0), "entra un cliente")
	peer2 = cli.multiplayer.get_unique_id()
	var cmi: Militia = cli.world.militia
	w.clock.zero = w.game_time

	c = find_flat()
	p.teleport(c.x + 0.5, c.y + 0.5)
	cli.local_player.teleport(c.x + 1.5, c.y + 0.5)
	check(await wait_until(there.bind(peer2, Vector2(c.x + 1.5, c.y + 0.5)), 8.0),
		"los dos en la finca")
	for t in range(-8, 9):
		for u in range(-8, 9):
			var q := c + Vector2i(t, u)
			w._d(w.chunk_of(q), true)["rm"][q] = w.game_time
	check(Economy.recipes.has("cuartel") and Economy.recipes.has("armero") and World.BUILD.has("cuartel") and World.BUILD.has("armero"),
		"cuartel y armero son piezas con receta")

	# ---------------- alistar
	for i in 21:
		worker(i)
	var ids: Array = w.npcs.list.keys()
	check(mi.enlist(ids[0]) == "Hace falta un cuartel cerca.", "sin cuartel no se alista")
	build(c, "cuartel")
	rack = c + Vector2i(2, 0)
	build(rack, "armero")
	cmi.ask("srv_enlist", [ids[0]])
	check(await wait_until(func(): return w.npcs.list[ids[0]].ficha.get("milicia", false), 5.0), "el cliente alista en el cuartel")
	for i in range(1, 20):
		mi.enlist(ids[i])
	check(mi.count() == 20 and mi.enlist(ids[20]) != "", "hasta 20 soldados; el 21 no entra")

	# ---------------- armería: solo lo que hay, sin duplicar
	for n in mi.soldiers():
		mi.equip(n)
	check(mi.soldiers().all(func(n): return hand(n) == "" and not mi.kit.has(n.npc_id) and n.ficha["proteccion"] == 0.0),
		"armero vacío: nadie lleva nada")
	var stock := {"espada_hierro": 3, "lanza_piedra": 1, "arco": 2, "flechas": 10, "escudo_madera": 2, "peto_hierro": 2, "casco_hierro": 1}
	put(rack, stock)
	cmi.ask("srv_equip", [true])
	check(await wait_until(func(): return mi.soldiers().any(func(n): return hand(n) != ""), 5.0), "el cliente manda equipar")
	for n in mi.soldiers():
		mi.equip(n)
	var bad: Array = stock.keys().filter(func(id): return total(id) != stock[id])
	check(bad.is_empty(), "no se duplica ni se pierde nada (%s)" % str(bad))
	var armed := mi.soldiers().filter(func(n): return hand(n) != "")
	check(armed.size() == 5 and armed.filter(func(n): return hand(n) == "arco").size() == 1,
		"arman solo a quien alcanza; un arco porque hay flechas para uno (%d)" % armed.size())
	check(mi.soldiers().any(func(n): return n.ficha["rol"] == "escudero") and mi.soldiers().any(func(n): return n.ficha["proteccion"] > 0.2),
		"el escudo y la armadura puestos cuentan")
	var seen_by_client := func() -> bool:
		w.npcs._send_fichas()       # las personas están congeladas en la prueba
		var n: NPC = cli.world.npcs.list.get(ids[0])
		return n != null and n.ficha.get("milicia", false) and hand(n) == hand(w.npcs.list[ids[0]])
	check(await wait_until(seen_by_client, 5.0), "el cliente ve a la tropa y su arma")
	var first: NPC = armed[0]
	var weapon := hand(first)
	w.npcs.dismiss(first.npc_id, "prueba")
	mi.check()
	check(total(weapon) == stock[weapon] and stock.keys().all(func(id): return total(id) == stock[id]), "despedir no duplica su equipo")
	w.drops.clear()
	var saved := w.save_dict()
	check(saved["militia"]["kit"].size() == mi.kit.size(), "el equipo puesto se guarda")

	# ---------------- comen y cobran; órdenes
	w.npcs._pagar(w.clock.day() + 1)
	var s0: NPC = mi.soldiers()[0]
	check(int(s0.ficha["necesidades"]["paga_debida"]) >= 1 and int(s0.ficha["sueldo"]) >= 6, "los soldados cobran")
	ready_troop()
	cmi.ask("srv_order", ["reunir"])
	check(await wait_until(func(): return mi.squad != 0 and w.squads.status(mi.squad).get("order") == "reunir", 5.0),
		"orden de grupo del cliente: reunir")
	mi.order("disolver", Vector2.ZERO)
	check(s0.squad == 0, "y disolver")

	# ---------------- expedición a inocentes
	empty(rack)
	mi.kit.clear()
	for n in mi.soldiers():
		n.ficha["equipo"].erase("herramienta")
	put(rack, {"espada_hierro": 12, "escudo_hierro": 12, "peto_hierro": 12})
	for n in mi.soldiers():
		mi.equip(n)
	var from := Vector2(c.x + 0.5, c.y + 0.5)
	var list := mi.expedition.targets(from)
	var fincas := list.filter(func(t): return t["kind"] == "finca" and not t["outlaw"])
	var camps := list.filter(func(t): return t["kind"] == "campamento")
	check(not fincas.is_empty() and not camps.is_empty() and list.any(func(t): return t["kind"] == "pueblo"),
		"hay fincas, campamentos y pueblos a tiro (%d)" % list.size())
	if fincas.is_empty() or camps.is_empty():
		return
	var troop: Array = ready_troop().filter(func(id): return hand(w.npcs.list[id]) != "").slice(0, 10)
	check(mi.expedition.start(troop, "jugador:Nadie", "Cliente", from) != "", "nunca se asalta a un jugador (ni desconectado)")
	var finca: Dictionary = fincas[0]
	cmi.ask("srv_raid", [troop, finca["id"]])
	check(await wait_until(func(): return not mi.expedition.state.is_empty(), 5.0), "el cliente manda la expedición")
	check(mi.expedition.state["phase"] == "ida" and mi.expedition.state["t"] >= 20.0 and not w.npcs.list.has(troop[0]) and mi.count() == 19,
		"viajan con tiempo y no están en casa")
	mi.check()
	check(troop.all(func(id): return mi.kit.has(id)), "se llevan su equipo")
	var village: Vector3i = finca["vid"]
	var rep0 := w.villages.reputation("Cliente", village)
	travel()
	check(mi.expedition.state["phase"] == "combate" and w.squads.status(mi.expedition.squads[0])["total"] == troop.size(),
		"llegan y pelean con world.squads")
	var far := Vector3i(99, 99, 0)
	check(w.villages.reputation("Cliente", village) < rep0 and w.villages.reputation("Cliente", far) < 0, "asaltar a un inocente baja la reputación con todos")
	check(w.villages.outlaws.is_wanted("Cliente"), "y la gaceta lo marca proscrito")
	var days: int = w.villages.outlaws.until("Cliente") - w.clock.day()
	check(days >= w.sky.season_days and days <= 2 * w.sky.season_days, "por 1 o 2 estaciones (%d días)" % days)
	var kid: Array = mi.expedition.defenders.filter(func(n): return n is NPC and n.es_nino())
	check(kid.size() == 1 and kid[0].squad == 0, "hay un niño y no entra en la pelea")
	var seen := {"ok": true, "kid": 100.0}
	w.npcs.golpear(kid[0], 50.0, from)
	fight(func():
		if is_instance_valid(kid[0]):
			seen["kid"] = minf(seen["kid"], float(kid[0].ficha["necesidades"]["salud"])))
	check(seen["kid"] == 100.0, "a los niños no se les daña")
	check(mi.expedition.state["phase"] == "vuelta", "ganan o se retiran y vuelven")
	var loot: Dictionary = mi.expedition.state["loot"]
	var base: Dictionary = VillagePlan.data["expediciones"]["finca_botin"]
	var n_loot := 0
	for id in loot:
		n_loot += int(loot[id])
	check(not loot.is_empty() and loot.keys().all(func(id): return loot[id] <= floori(base[id] * 0.2)) and n_loot <= troop.size() * 12,
		"botín: como mucho el 20 %% y lo que puedan cargar (%s)" % str(loot))
	build(c + Vector2i(-2, 0), "cofre")
	travel()
	check(mi.expedition.state.is_empty() and troop.all(func(id): return w.npcs.list.has(id) and w.npcs.list[id].ficha.get("milicia", false)),
		"la tropa vuelve a casa, sin duplicarse")
	check(troop.all(func(id): return w.npcs.list[id].combat_pos().distance_to(from) < 20.0), "y vuelve a su sitio")
	check(loot.keys().all(func(id): return NpcStore.contar(Slots.box(w.get_bld(c + Vector2i(-2, 0))), id) == loot[id]), "el botín acaba en el cofre")
	check(total("espada_hierro") == 12, "siguen las mismas 12 espadas")

	# ---------------- consecuencias
	var v := w.villages.by_id(village)
	var st := w.villages.state_of(village)
	check(w.villages.candidates(village, "Cliente").is_empty() and not w.villages.candidates(village, "Anfitrion").is_empty(), "no le contratan a nadie")
	var dear: int = w.villages.view_for("Cliente", village)["goods"]["pan"][0]
	var normal: int = w.villages.view_for("Anfitrion", village)["goods"]["pan"][0]
	check(dear > normal and not st.has("recargo"), "le suben los precios (%d > %d)" % [dear, normal])
	check(w.villages.view_for("Anfitrion", village)["gazette"]["lines"].any(func(l): return l["t"].begins_with("Se busca: Cliente")),
		"la gaceta lo anuncia (%s)" % v["name"])
	p.teleport(v["gaceta"].x + 0.5, v["gaceta"].y + 1.6)
	cli.local_player.teleport(v["gaceta"].x + 0.5, v["gaceta"].y - 0.6)
	await wait_until(there.bind(peer2, Vector2(v["gaceta"]) + Vector2(0.5, -0.6)), 8.0)
	st["quests"] = [{"id": 900, "type": "entregar", "item": "tronco", "n": 1, "reward": 1, "rep": 1, "until": w.clock.day() + 3, "by": "", "kills": 0}]
	st["quest_day"] = w.clock.day()
	cli.world.villages.ask("srv_accept", [village, 900])
	await wait_until(func(): return not cli.world.villages.view.is_empty(), 5.0)
	check(st["quests"][0]["by"] == "" and cli.world.villages.view["gazette"]["lines"].any(func(l): return l["kind"] == "proscrito"),
		"sin contratos para el proscrito, y el cliente lo lee")
	w.villages.outlaws.wanted["Cliente"]["hunt"] = 0.0
	w.villages.outlaws.tick()
	var hunters: Array = w.enemies.list.values().filter(func(e): return e.has_meta("cazarrecompensas"))
	check(not hunters.is_empty(), "salen cazarrecompensas (%d)" % hunters.size())
	for e in hunters:
		w.enemies.remove(e.id)
	check(w.save_dict()["villages"]["proscritos"].has("Cliente"), "la marca se guarda")

	# ---------------- asaltar a un proscrito
	p.teleport(from.x, from.y)
	await wait_until(func(): return Vector2(p.px, p.pz).distance_to(from) < 0.5, 8.0)
	troop = ready_troop().filter(func(id): return hand(w.npcs.list[id]) != "").slice(0, 12)
	var rep_host := w.villages.reputation("Anfitrion", village)
	check(mi.expedition.start(troop, camps[0]["id"], "Anfitrion", from) == "", "expedición a un campamento proscrito")
	travel()
	check(mi.expedition.state["phase"] == "combate" and mi.expedition.defenders.all(func(n): return n is Enemy), "bandidos defendiendo")
	var gave: Enemy = mi.expedition.defenders[0]
	w.squads._give_up(w.squads.unit_of(gave))
	var hp := gave.hp
	var u := w.squads.unit_of(gave)
	w.squads.damage(u, 50.0, gave.combat_pos() + Vector2(1, 0))
	check(gave.hp == hp and not gave.is_in_group(CombatNet.TARGETS), "a quien se rinde no se le daña")
	fight()
	check(mi.expedition.state["phase"] == "vuelta" and mi.expedition.state["loot"].get("moneda", 0) >= 40,
		"ganan y hay recompensa (%s)" % str(mi.expedition.state.get("loot")))
	check(not w.villages.outlaws.is_wanted("Anfitrion") and w.villages.reputation("Anfitrion", village) >= rep_host
		and w.villages.reputation("Anfitrion", far) == 0, "asaltar a un proscrito no castiga")
	travel()

	# ---------------- guardar a medias y caducidad
	troop = ready_troop().slice(0, 3)
	check(mi.expedition.start(troop, fincas[0]["id"], "Anfitrion", from) == "Ya se ha asaltado hoy.", "una vez al día por sitio")
	w.game_time += Clock.DAY_S
	var why := mi.expedition.start(troop, fincas[0]["id"], "Anfitrion", from)
	check(why == "", "al día siguiente sí " + why)
	travel()
	var data := mi.save_data()
	data["exp"] = data["exp"].duplicate(true)
	var rep1 := w.villages.reputation("Anfitrion", village)
	mi.load_state(data)
	mi.expedition._restart()
	check(troop.all(func(id): return not w.npcs.list.has(id)) and w.npcs.list.values().all(func(n): return not n.ficha.get("exp", false)),
		"cargar a medio combate no duplica a nadie")
	mi.expedition.step(0.01)
	check(mi.expedition.state["phase"] == "combate" and w.villages.reputation("Anfitrion", village) == rep1
		and troop.all(func(id): return w.npcs.list.has(id)), "se repite el combate sin castigar dos veces")
	mi.expedition.retreat()
	travel()
	check(troop.all(func(id): return w.npcs.list.has(id)) and mi.count() == 19, "y vuelven todos")
	w.game_time += (2 * w.sky.season_days + 1) * Clock.DAY_S
	w.villages.outlaws.tick()
	check(not w.villages.outlaws.is_wanted("Cliente") and w.villages.view_for("Cliente", village)["goods"]["pan"][0] >= 2
		and not w.villages.candidates(village, "Cliente").is_empty(), "la marca caduca")

	# ---------------- pantalla
	cli.local_player.teleport(c.x + 1.5, c.y + 0.5)
	await wait_until(there.bind(peer2, Vector2(c.x + 1.5, c.y + 0.5)), 8.0)
	cli.ui.open_militia()
	check(await wait_until(func(): return not cmi.view.is_empty() and not cmi.view["troop"].is_empty(), 5.0), "el cliente ve la pantalla de la milicia")
	var panel: MilitiaScreen = cli.ui.militia_panel
	panel.rebuild()
	check(panel.marks.has("ord_reunir") and panel.marks.has("equip"), "con botones de tropa")
	panel.tab = "asaltos"
	panel.rebuild()
	check(panel.marks.keys().any(func(k): return k.begins_with("raid_")) and panel.first != null, "y de destinos, con foco para el mando")
