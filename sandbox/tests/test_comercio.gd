# © 2026 Byleem Codex.
# Pueblos, comercio, reputación, encargos y gaceta (etapa 5, carril 5-C), con anfitrión y cliente a la vez.
#   godot --headless --path . -s tests/test_comercio.gd
extends SceneTree

const PORT := 17817
const SEED := 1234
var fails := 0
var srv: Node
var cli: Node
var w: World
var p: Player
var vs: Villages
var peer2 := 0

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

func secs(s: float) -> void:
	await create_timer(s).timeout

func _initialize() -> void:
	SaveStore.root = "user://pruebas_comercio_%d" % Time.get_ticks_usec()
	layouts()
	await run()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

# ------------------------------------------------------------------ trazados (sin mundo)
func layouts() -> void:
	for kind in [[WorldMacro.K_VILLAGE, 45.0, 6, 10], [WorldMacro.K_TOWN, 70.0, 15, 25]]:
		var bad: Array = []
		var houses := 0
		for rot in 4:
			var site := {"id": Vector3i(kind[0], rot, 0), "kind": kind[0], "plane": 0, "pos": Vector2.ZERO, "radius": kind[1],
				"rot": rot, "seed": 7, "kingdom": 0}
			var blocks := {}
			VillagePlan.stamp(blocks, site, Vector2i.ZERO)
			var seen := {}
			for b in VillagePlan.buildings(site, Vector2i.ZERO):
				for e in b["cells"]:
					if seen.has(e[0]):
						bad.append("se pisan en %s" % str(e[0]))
					seen[e[0]] = true
					if Vector2(e[0]).length() > kind[1] - 2.0:
						bad.append("fuera del radio %s" % str(e[0]))
			var v := VillagePlan.info(site, Vector2i.ZERO)
			houses = v["casas"].size()
			var walls := ["muro", "ventana", "murete", "cerca", "poste"]
			var reach := {v["plaza"]: true}
			var queue: Array = [v["plaza"]]
			while not queue.is_empty():
				var c: Vector2i = queue.pop_back()
				for u in Building.DIR4:
					var n: Vector2i = c + u
					if not reach.has(n) and Vector2(n).length() < kind[1] and not blocks.get(Vector3i(n.x, 0, n.y), {}).get("p", "") in walls:
						reach[n] = true
						queue.append(n)
			for h in v["casas"] + v["barracas"]:
				if h["camas"].is_empty() or not h["camas"].all(func(t): return reach.has(t)) or not reach.has(h["puerta"]):
					bad.append("cama o puerta inalcanzable %s" % str(h["centro"]))
			for t in [v["gaceta"], v["pozo"], v["cartografo"], v["taberna"]] + v["puestos"]:
				if not reach.has(t):
					bad.append("punto inalcanzable %s" % str(t))
			for d in VillagePlan.decor(site, Vector2i.ZERO):
				if float(d[2]) > 0.0 and blocks.get(Vector3i(d[1].x, 0, d[1].y), {}).get("p", "") in walls + ["puerta"]:
					bad.append("cosa dentro de un muro %s" % str(d))
		check(bad.is_empty() and houses >= kind[2] and houses <= kind[3], "%s: %d casas, sin solapes y todo alcanzable en los 4 giros %s"
			% ["aldea" if kind[0] == WorldMacro.K_VILLAGE else "pueblo", houses, str(bad.slice(0, 5))])

# ------------------------------------------------------------------ mundo
func host() -> void:
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Comercio")
	await phys(5)
	w = srv.world
	p = srv.local_player
	vs = w.villages
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false

func cw() -> World:
	return cli.world

func other() -> Player:
	return w.players_root.get_node_or_null(str(peer2))

func stand(t: Vector2i) -> void:
	p.teleport(t.x + 0.5, t.y + 1.6)
	var cp: Player = cli.local_player
	cp.teleport(t.x + 0.5, t.y - 0.6)
	await wait_until(func(): return other() != null and Vector2(other().px, other().pz).distance_to(Vector2(t.x + 0.5, t.y - 0.6)) < 0.5, 8.0)

func inv_of(id: int) -> Dictionary:
	return Inv.norm(w.inv[id])

func has(id: int, item: String) -> int:
	return Inv.count(inv_of(id), item)

func set_inv(id: int, items: Dictionary) -> void:
	w.inv[id] = {}
	for k in items:
		Inv.add(inv_of(id), k, items[k])
	w.send_inv(id)

func days(n: float) -> void:
	w.game_time += n * Clock.DAY_S
	await secs(1.3)

func run() -> void:
	SaveStore.delete_world("Comercio")
	srv = make_main("Srv")
	await process_frame
	await host()
	cli = make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and cli.local_player != null, 20.0), "entra un cliente")
	peer2 = cli.multiplayer.get_unique_id()
	w.clock.zero = w.game_time      # día 1 recién empezado

	var list := vs.near(Vector2(0.5, 0.5), 600.0).filter(func(v): return v["kind"] == "aldea")
	check(not list.is_empty(), "la primera aldea está a menos de 600 m del inicio (%s, %d m)" % [list[0]["name"] if not list.is_empty() else "-",
		int(list[0]["pos"].length()) if not list.is_empty() else -1])
	var v: Dictionary = list[0]
	var vid: Vector3i = v["id"]
	check(cw().villages.near(Vector2(0.5, 0.5), 600.0).any(func(x): return x["id"] == vid and x["name"] == v["name"]), "el cliente ve el mismo pueblo")
	check(vs.of(v["pos"])["id"] == vid and vs.of(v["pos"] + Vector2(200, 0)).is_empty(), "villages.of(pos)")
	var towns := vs.near(Vector2(0.5, 0.5), 30000.0).filter(func(x): return x["kind"] == "pueblo")
	check(not towns.is_empty(), "hay pueblos más lejos (%d en 30 km)" % towns.size())

	var stall: Vector2i = v["puestos"][1]
	await stand(stall)
	await phys(10)
	check(v["casas"].all(func(h): return not w.building.room_at(h["camas"][0]).is_empty()), "cada casa es un cuarto cerrado con techo y puerta")
	var wall := Vector3i.MAX
	for k in w.building.stamps.layout(v["site"], Vector2i.ZERO)["blocks"]:
		if k.y == 0 and Vector2(k.x + 0.5 - p.px, k.z + 0.5 - p.pz).length() < 8.0:
			wall = k
			break
	if wall != Vector3i.MAX:
		w.building_ask("srv_remove", [wall])
	check(wall == Vector3i.MAX or not w.building.get_block(wall).is_empty(), "las casas del pueblo no se desmontan")

	await trade_tests(v, stall)
	await reputation_tests(v, stall)
	await quest_tests(v)
	await gazette_tests(v, stall)
	await map_and_ui_tests(v)

	# guardar y cargar
	var rep := vs.reputation("Cliente", vid)
	var n_facts := vs.facts.size()
	var stock: Dictionary = vs.states[vid]["stock"].duplicate()
	var issue: int = vs.states[vid]["gazette"]["issue"]
	cli._stop_net()
	cli.queue_free()
	srv.save_game()
	srv.back_to_menu()
	await phys(3)
	await host()
	check(vs.reputation("Cliente", vid) == rep and vs.facts.size() == n_facts and vs.states[vid]["stock"] == stock
		and vs.states[vid]["gazette"]["issue"] == issue, "guardar y cargar conserva reputación, hechos, existencias y gaceta")
	w.start(SEED, 62500.0, {}, 0.0, {}, 2)
	check(vs.near(Vector2(0.5, 0.5), 5000.0).is_empty(), "en mundos v2 no hay pueblos")
	srv._stop_net()
	srv.queue_free()
	await phys(3)
	SaveStore.delete_world("Comercio")

# ------------------------------------------------------------------ comprar y vender
func trade_tests(v: Dictionary, stall: Vector2i) -> void:
	var vid: Vector3i = v["id"]
	var st := vs.state_of(vid)
	var res := vs.resource_of(v)
	st["sold"] = {}
	st["stock"]["pan"] = 30
	set_inv(1, {"moneda": 999})
	set_inv(peer2, {"moneda": 999})
	await secs(0.3)
	var buy := Trade.buy_price(st, "tronco", false, res, 0)
	var sell := Trade.sell_price(st, "tronco", false, res, 0)
	check(sell == floori(maxi(2, roundi(Trade.market(st, "tronco", false, res))) * 0.5), "se vende a la mitad (compra %d, venta %d)" % [buy, sell])

	# los dos a la vez contra las mismas existencias
	var cw_v := cw().villages
	for i in 25:
		vs.ask("srv_buy", [vid, "pan", 1])
		cw_v.ask("srv_buy", [vid, "pan", 1])
		if i % 5 == 0:
			await process_frame
	await secs(1.0)
	var got := has(1, "pan") + has(peer2, "pan")
	var viaja := 0        # el pan que una caravana haya cargado mientras tanto
	for c in w.caravans.list.values():
		viaja += int(c["cargo"].get("pan", 0))
	check(got + viaja + int(st["stock"]["pan"]) == 30 and got >= 20 and st["stock"]["pan"] == 0,
		"50 compras a la vez de 30 panes: salen 30 (%d+%d, %d en caravana), ni uno más" % [has(1, "pan"), has(peer2, "pan"), viaja])
	check(has(1, "moneda") >= 0 and has(peer2, "moneda") >= 0 and has(1, "moneda") < 999, "monedas cobradas y nunca negativas")

	# con lo justo
	var price := Trade.buy_price(st, "tronco", false, res, vs.reputation("Cliente", vid))
	set_inv(peer2, {"moneda": price * 2 - 1})
	var before := int(st["stock"]["tronco"])
	for i in 8:
		cw_v.ask("srv_buy", [vid, "tronco", 1])
	await secs(0.8)
	check(has(peer2, "tronco") == 1 and has(peer2, "moneda") >= 0 and int(st["stock"]["tronco"]) == before - 1,
		"con dinero para uno solo compra uno (%d monedas sobran)" % has(peer2, "moneda"))
	set_inv(peer2, {"moneda": 3})
	for bad in [["tronco", 1], ["tronco", -5], ["tronco", 100000], ["moneda", 5], ["nada", 1], ["hacha_piedra", 1]]:
		cw_v.ask("srv_buy", [vid, bad[0], bad[1]])
		cw_v.ask("srv_sell", [vid, bad[0], bad[1]])
	await secs(0.8)
	check(has(peer2, "moneda") == 3 and has(peer2, "tronco") == 0, "peticiones imposibles no tocan nada")

	# vender lo mismo desde dos sitios a la vez
	st["sold"] = {}
	set_inv(1, {"tronco": 20})
	set_inv(peer2, {"tronco": 20})
	await secs(0.3)
	before = int(st["stock"]["tronco"])
	for i in 30:
		vs.ask("srv_sell", [vid, "tronco", 1])
		cw_v.ask("srv_sell", [vid, "tronco", 1])
	await secs(1.0)
	check(has(1, "tronco") == 0 and has(peer2, "tronco") == 0 and int(st["stock"]["tronco"]) == before + 40,
		"60 ventas de 40 troncos: se venden 40")
	check(has(1, "moneda") > 0 and has(peer2, "moneda") > 0, "y se cobran (%d y %d)" % [has(1, "moneda"), has(peer2, "moneda")])
	check(int(st["sold"]["tronco"]) == 40 and Trade.sell_price(st, "tronco", false, res, 0) < sell, "vender mucho de lo mismo baja el precio")

	# ida y vuelta sin beneficio
	var gain := false
	for item in ["pan", "tronco", "tela", "queso", "forraje"]:
		for rp in [0, 25]:
			var s := st.duplicate(true)
			s["stock"][item] = 12
			s["sold"] = {item: 30}
			var purse := Inv.norm({})
			Inv.add(purse, "moneda", 999)
			Trade.buy(s, purse, item, 10, false, res, rp)
			Trade.sell(s, purse, item, 10, false, res, rp)
			gain = gain or Inv.count(purse, "moneda") > 999
	check(not gain, "comprar y revender en el mismo pueblo nunca da beneficio")

	# mochila llena y mochila puesta
	var full := Inv.norm({})
	Inv.add(full, "moneda", 500)
	for i in 40:
		Inv.add(full, "hacha_piedra", 1)
	var copy := full.duplicate(true)
	check(Trade.buy(st.duplicate(true), full, "pan", 1, false, res, 0).has("why") or int(st["stock"]["pan"]) == 0, "sin sitio no se compra")
	st["stock"]["tronco"] = 10
	check(Trade.buy(st.duplicate(true), full, "tronco", 5, false, res, 0).has("why") and full == copy, "y no se cobra")
	var bag := Inv.norm({})
	bag["bag"] = "mochila_intermedia"
	check(Trade.sell(st.duplicate(true), bag, "mochila_intermedia", 1, false, res, 0).has("why"), "la mochila puesta no se vende")
	var worn := Inv.norm({})
	Inv.add(worn, "hacha_piedra", 1, 1)
	var fresh := Trade.sell_price(st, "hacha_piedra", false, res, 0)
	var r := Trade.sell(st.duplicate(true), worn, "hacha_piedra", 1, false, res, 0)
	check(r.has("why") or int(r["total"]) < fresh, "una herramienta gastada se paga menos")

	# lejos
	set_inv(1, {"moneda": 500})
	p.teleport(stall.x + 30.0, stall.y + 0.5)
	await phys(3)
	vs.ask("srv_buy", [vid, "tronco", 1])
	check(has(1, "moneda") == 500, "lejos del puesto no se comercia")
	p.teleport(stall.x + 0.5, stall.y + 1.6)
	await phys(3)

	# invierno, reinos y reposición
	var spring := Trade.market(st, "trigo", false, res)
	check(is_equal_approx(Trade.market(st, "trigo", true, res), spring * 1.5)
		and Trade.market(st, "piedra", true, res) == Trade.market(st, "piedra", false, res), "en invierno sube la comida y solo la comida")
	var mults := {}
	for k in 8:
		mults[Trade.kingdom_mult("sal", k, "tronco")] = true
	check(mults.size() > 3 and Trade.kingdom_mult("sal", 0, "sal") < 0.8, "cada reino tiene sus precios")
	st["stock"]["tronco"] = 0
	await days(2.0)
	check(int(st["stock"]["tronco"]) > 0 and st["sold"].is_empty(), "las existencias se reponen cada 2 días (%d troncos)" % st["stock"]["tronco"])

# ------------------------------------------------------------------ reputación
func reputation_tests(v: Dictionary, stall: Vector2i) -> void:
	var vid: Vector3i = v["id"]
	var st := vs.state_of(vid)
	var res := vs.resource_of(v)
	check(vs.reputation("Anfitrion", vid) > 0, "comerciar da reputación (%d)" % vs.reputation("Anfitrion", vid))
	vs.add_reputation("Cliente", vid, -500)
	check(vs.reputation("Cliente", vid) == -100, "tope en -100")
	set_inv(peer2, {"moneda": 500})
	await stand(stall)
	cw().villages.ask("srv_buy", [vid, "tronco", 1])
	await secs(0.5)
	check(has(peer2, "moneda") == 500, "muy mal visto: no hay trato")
	vs.add_reputation("Cliente", vid, 500)
	check(vs.reputation("Cliente", vid) == 100, "tope en 100")
	vs.add_reputation("Cliente", vid, -100)
	check(Trade.buy_price(st, "mochila_intermedia", false, res, 25) < Trade.buy_price(st, "mochila_intermedia", false, res, 24),
		"25: mejores precios")
	vs.add_reputation("Cliente", vid, 49)
	var low := vs.candidates(vid, "Cliente")
	vs.add_reputation("Cliente", vid, 1)
	var high := vs.candidates(vid, "Cliente")
	check(low.all(func(c): return c["nivel"] < 3) and high.any(func(c): return c["nivel"] == 3) and high.size() == low.size() + 1,
		"50: aparece un trabajador experto")
	vs.add_reputation("Cliente", vid, 24)
	var no := vs.allies("Cliente", vid)
	vs.add_reputation("Cliente", vid, 1)
	check(not no and vs.allies("Cliente", vid), "75: aliados")
	var before := vs.reputation("Anfitrion", vid)
	vs.report("violencia", "Anfitrion", vid)
	check(vs.reputation("Anfitrion", vid) == before - 20 and vs.facts.back()["kind"] == "violencia", "la violencia la baja y queda anotada")
	var c: Dictionary = low[0]
	check(c["rasgos"].size() == 2 and c["rasgos"][0] != c["rasgos"][1] and c["sueldo"] > 0 and c.has("necesidades"), "ficha de candidato: %s, %s %d" % [c["nombre"], c["oficio"], c["nivel"]])
	check(not vs.take_candidate(vid, c["id"], "Cliente").is_empty() and vs.take_candidate(vid, c["id"], "Cliente").is_empty()
		and not vs.candidates(vid).any(func(x): return x["id"] == c["id"]), "a quien se contrata ya no se le puede contratar otra vez")

# ------------------------------------------------------------------ encargos
func quest_tests(v: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	var st := vs.state_of(vid)
	st["quests"] = []
	st["stock"] = Trade.full_stock(st["kind"])
	Quests.refresh(st, {"day": w.clock.day(), "season": 0, "wolves": false, "storm": false}, SEED)
	check(st["quests"].is_empty(), "sin motivo no hay encargos")
	st["stock"]["trigo"] = 2
	Quests.refresh(st, {"day": w.clock.day(), "season": 0, "wolves": false, "storm": false}, SEED)
	check(st["quests"].size() == 1 and st["quests"][0]["type"] == "entregar" and st["quests"][0]["item"] == "trigo", "lo que escasea se pide")
	var q: Dictionary = st["quests"][0]
	var probe := st.duplicate(true)
	probe["stock"]["trigo"] = 99
	probe["sold"] = {}
	check(int(q["reward"]) < int(q["n"]) * Trade.buy_price(probe, "trigo", false, vs.resource_of(v), 25),
		"comprarlo allí para entregarlo no da beneficio (%d por %d)" % [q["reward"], q["n"]])
	await stand(v["gaceta"])
	var cv := cw().villages
	cv.ask("srv_accept", [vid, q["id"]])
	await secs(0.5)
	vs.ask("srv_accept", [vid, q["id"]])
	check(q["by"] == "Cliente", "un encargo lo lleva una sola persona")
	set_inv(peer2, {"trigo": int(q["n"]) + 3})
	var rep := vs.reputation("Cliente", vid)
	vs.add_reputation("Cliente", vid, -30)
	rep = vs.reputation("Cliente", vid)
	vs.ask("srv_finish", [vid, q["id"]])      # el anfitrión no puede cobrar el ajeno
	for i in 6:
		cv.ask("srv_finish", [vid, q["id"]])
	await secs(0.8)
	check(has(peer2, "moneda") == int(q["reward"]) and has(peer2, "trigo") == 3 and vs.reputation("Cliente", vid) == rep + int(q["rep"]),
		"entregar paga una sola vez (%d monedas) y sube la reputación" % has(peer2, "moneda"))
	check(st["stock"]["trigo"] == 2 + int(q["n"]) and vs.facts.back()["kind"] == "encargo", "lo entregado llega al pueblo y queda anotado")

	st["quests"] = []
	Quests.refresh(st, {"day": w.clock.day(), "season": 3, "wolves": true, "storm": true}, SEED)
	var types: Array = st["quests"].map(func(x): return x["type"])
	check("cazar" in types and "reparar" in types and "medicina" in types, "lobos, tormenta e invierno dan sus encargos %s" % str(types))
	var hunt: Dictionary = st["quests"].filter(func(x): return x["type"] == "cazar")[0]
	cv.ask("srv_accept", [vid, hunt["id"]])
	await secs(0.5)
	var at: Vector2 = Vector2(other().px + 4.0, other().pz)
	for i in int(hunt["n"]):
		var e: Enemy = w.enemies.spawn("lobo", at)
		w.enemies.hurt(e, 999.0, peer2, at)
		await phys(2)
	await phys(10)
	check(int(hunt["kills"]) == int(hunt["n"]), "los lobos cazados cuentan (%d)" % hunt["kills"])
	var coins := has(peer2, "moneda")
	cv.ask("srv_finish", [vid, hunt["id"]])
	await secs(0.5)
	check(has(peer2, "moneda") == coins + int(hunt["reward"]), "y se cobran")
	st["quests"] = []

# ------------------------------------------------------------------ gaceta
func gazette_tests(v: Dictionary, stall: Vector2i) -> void:
	var vid: Vector3i = v["id"]
	var st := vs.state_of(vid)
	await stand(stall)
	set_inv(1, {"moneda": 900})
	vs.ask("srv_buy", [vid, "tronco", 15])
	var season := w.sky.season_days
	var editions := {}
	editions[st["gazette"]["issue"]] = st["gazette"].duplicate(true)
	var first: int = st["gazette"]["issue"]
	var facts_then: Array = vs.facts.filter(func(f): return f["village"] == vid and f["issue"] == first).map(func(f): return f["id"])
	check(not facts_then.is_empty(), "han pasado cosas esta estación (%d hechos)" % facts_then.size())
	var changed_within := false
	for d in season * 3:
		await days(1.0)
		var g: Dictionary = st["gazette"]
		if editions.has(g["issue"]) and editions[g["issue"]] != g:
			changed_within = true
		editions[g["issue"]] = g.duplicate(true)
	check(editions.size() == 4 and not changed_within, "una edición por estación y no cambia (%d en %d días)" % [editions.size(), season * 3])
	var ids: Array = editions[first + 1]["lines"].filter(func(l): return l["kind"] == "hecho").map(func(l): return l["fact"])
	check(not ids.is_empty() and ids.all(func(i): return i in facts_then), "la edición siguiente cuenta hechos ocurridos de verdad (%d)" % ids.size())
	var all_real := true
	for k in editions:
		for l in editions[k]["lines"]:
			if l["kind"] == "hecho":
				all_real = all_real and vs.facts.any(func(f): return f["id"] == l["fact"] and f["issue"] == k - 1 and String(l["t"]).ends_with(f["text"]))
	check(all_real, "ninguna noticia de hechos es inventada")
	check(not editions[first + 3]["lines"].any(func(l): return l["kind"] == "hecho"), "sin hechos, dice que no hay noticias")
	for line in editions[first + 1]["lines"]:
		print("       | ", line["t"])
	await stand(v["gaceta"])
	cw().villages.ask("srv_view", [vid])
	check(await wait_until(func(): return cw().villages.view.get("gazette", {}).get("issue", -1) == st["gazette"]["issue"], 5.0), "el cliente la lee")

# ------------------------------------------------------------------ cartógrafo, pantalla y tablón propio
func map_and_ui_tests(v: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	await stand(v["cartografo"])
	set_inv(peer2, {"moneda": 61})
	var far := Mapa.cell_of(w.wg, v["pos"].x + 1200.0, v["pos"].y)
	check(not Mapa.is_known(w.mapa.entry("Cliente"), far), "a 1,2 km no se conoce nada")
	var cv := cw().villages
	cv.ask("srv_map", [vid])
	cv.ask("srv_map", [vid])
	await secs(0.8)
	check(has(peer2, "moneda") == 1 and Mapa.is_known(w.mapa.entry("Cliente"), far), "el cartógrafo cobra una vez y descubre los alrededores")
	check(Mapa.is_known(cw().mapa.mine(), far) and not cw().mapa.mine()["marks"].is_empty(), "y el cliente recibe su mapa con marcas")

	# pantalla
	await stand(v["puestos"][1])
	set_inv(1, {"moneda": 200, "tronco": 30})
	var shop := vs.target(Vector2(p.px, p.pz))
	check(shop.get("tab") == "comprar" and vs.prompt(Vector2(p.px, p.pz)).contains("Comerciar"), "junto al puesto se ofrece comerciar")
	check(srv._act_nearest() and srv.ui.trade.visible, "F/X abre la pantalla")
	await secs(0.5)
	var sc: TradeScreen = srv.ui.trade
	check(sc.marks.has("one_tronco"), "lista lo que se vende")
	var n := has(1, "tronco")
	(sc.marks["one_tronco"] as Button).pressed.emit()
	await secs(0.5)
	check(has(1, "tronco") == n + 1, "el botón compra")
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	rb.pressed = true
	sc.handle(rb)
	await process_frame
	check(sc.tab == "vender" and sc.marks.has("one_tronco"), "LB/RB cambia de pestaña")
	(sc.marks["one_tronco"] as Button).pressed.emit()
	await secs(0.5)
	check(has(1, "tronco") == n, "el botón vende")
	for t in [["gaceta", "gaceta"], ["mapa", "cartografo"]]:
		p.teleport(v[t[1]].x + 0.5, v[t[1]].y + 1.6)
		await phys(3)
		srv.ui.open_trade(vid, t[0])
		await secs(0.4)
		check(sc.visible and not sc._view().is_empty(), "pantalla de %s" % t[0])
	srv.ui.close_all()

	# tablón propio
	p.teleport(0.5, 6.5)
	await phys(5)
	set_inv(1, {"gaceta": 1})
	var spot := Vector2i.MAX
	for dz in range(-4, 5):
		for dx in range(-4, 5):
			if spot == Vector2i.MAX and w.can_place("gaceta", Vector2i(floori(p.px) + dx, floori(p.pz) + dz)) == "":
				spot = Vector2i(floori(p.px) + dx, floori(p.pz) + dz)
	p.teleport(spot.x + 0.5, spot.y + 1.6)
	await phys(3)
	w.ask("srv_place", ["gaceta", spot.x, spot.y])
	srv.open_board(spot)
	await secs(0.4)
	check(w.get_bld(spot).get("type") == "gaceta" and sc.visible and not sc._view().get("gazette", {}).is_empty(),
		"un tablón propio trae las noticias del pueblo más cercano")
	srv.ui.close_all()
