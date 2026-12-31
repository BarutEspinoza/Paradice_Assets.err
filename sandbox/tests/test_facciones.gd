# © 2026 Byleem Codex.
# Facciones (etapa 7, carril 7-A/B): metas sin objetos de la nada, actitud y memoria, asaltos entre ellas y a ti,
# gaceta, un año, guardado, red y límites.
#   godot --headless --path . -s tests/test_facciones.gd
extends SceneTree

const PORT := 17831

var fails := 0
var srv: Node
var cli: Node
var w: World
var f: Factions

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

func set_time(day: int, h: float) -> void:
	var hours := (day - 1) * 24.0 + (h + 24.0 if h < 6.0 else h) - Clock.START_H
	w.clock.zero = w.game_time - hours * Clock.DAY_S / 24.0

func fresh() -> void:
	w.raids.load_state({})
	w.squads.clear()
	for id in w.enemies.list.keys():
		w.enemies.remove(id)
	w.villages.states.clear()
	w.villages.rep.clear()
	w.building.homes.clear()
	w.difficulty = "normal"
	set_time(1, 9.0)
	f.load_state({})
	f.ensure()

## Lo que hay en la despensa es justo lo que entró menos lo que salió, y lo recogido salió de la tierra.
func books() -> bool:
	for id in f.groups:
		var g: Dictionary = f.groups[id]
		var items := {}
		for d in [g["stock"], g["got"], g["spent"]]:
			for k in d:
				items[k] = true
		for k in items:
			if int(g["stock"].get(k, 0)) != int(g["got"].get(k, 0)) - int(g["spent"].get(k, 0)) or int(g["stock"].get(k, 0)) < 0:
				return false
	return true

## Lo recogido de la tierra no pasa de lo que había más lo que rebrotó.
func from_land() -> bool:
	var ok := true
	for id in f.groups:
		var g: Dictionary = f.groups[id]
		var d := Factions.def_of(id)
		for k in d["tierra"]:
			var taken := int(d["tierra"][k]) + int(g["grown"].get(k, 0)) - int(g["land"][k])
			ok = ok and taken >= 0 and int(g["land"][k]) >= 0
	return ok

func _initialize() -> void:
	_run()

func _run() -> void:
	SaveStore.root = "user://pruebas_facciones_%d" % Time.get_ticks_usec()
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	seed(11)
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Facciones")
	await wait_until(func(): return false, 0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 20.0), "anfitrión y cliente dentro")
	w = srv.world
	f = w.factions
	f.frozen = true
	w.raids.frozen = true
	w.squads.frozen = true
	w.enemies.frozen = true
	w.enemies.auto_spawn = false

	goals()
	attitude_table()
	war()
	year()
	raids_on_you()
	save_load()
	await network()

	print("fallos: %d" % fails)
	for x in [cli, srv]:
		x._stop_net()
		x.queue_free()
	await wait_until(func(): return false, 0.2)
	quit(1 if fails > 0 else 0)

func goals() -> void:
	print("diez días solos")
	var t0 := Time.get_ticks_usec()
	fresh()
	print("     montaje: %.1f ms, %d pueblos vecinos" % [(Time.get_ticks_usec() - t0) / 1000.0, f.towns.size()])
	check(f.list() == ["rastrojeros", "rio", "grises"] and f.camps().size() == 3, "tres facciones con campamento")
	check(f.camps().all(func(c): return c["stock"].is_empty() and c["people"] > 0), "empiezan sin nada en la despensa")
	var apart := true
	for a in f.camps():
		for b in f.camps():
			apart = apart and (a["faction"] == b["faction"] or a["pos"].distance_to(b["pos"]) > 50.0)
	check(apart, "campamentos separados")
	t0 = Time.get_ticks_usec()
	var ok := true
	var land := true
	for day in range(2, 12):
		set_time(day, 9.0)
		f.tick_day(day)
		ok = ok and books()
		land = land and from_land()
	var ms := (Time.get_ticks_usec() - t0) / 10000.0
	print("     un día de todas las facciones: %.2f ms" % ms)
	check(ok and land, "10 días: despensa == entradas - salidas, y la tierra no da más de lo que tiene")
	for id in f.groups:
		var g: Dictionary = f.groups[id]
		var d := Factions.def_of(id)
		check(int(g["got"].get(d["comida"], 0)) > 0 and int(g["spent"].get(d["comida"], 0)) > 0 and int(g["level"]) >= 1,
			"%s recogen, comen y construyen (nivel %d)" % [id, g["level"]])
	check(w.enemies.list.is_empty(), "lejos de ti no hay nodos")

func attitude_table() -> void:
	print("actitud y memoria")
	fresh()
	check(f.attitude("rastrojeros", "Anfitrion") == 0, "empieza en 0")
	f.act("rastrojeros", "Anfitrion", "regalo")
	check(f.attitude("rastrojeros", "Anfitrion") == 4, "regalo +4")
	f.act("rastrojeros", "Anfitrion", "saquear")
	check(f.attitude("rastrojeros", "Anfitrion") == -36, "saquear -40")
	for i in 10:
		f.act("rio", "Anfitrion", "comerciar")
	check(f.attitude("rio", "Anfitrion") == 9, "comerciar tiene tope diario (%d)" % f.attitude("rio", "Anfitrion"))
	f.politics.state[FactionPolitics.key("rio", "grises")] = "guerra"
	f.politics.state[FactionPolitics.key("rio", "rastrojeros")] = "alianza"
	var a := [f.attitude("grises", "Anfitrion"), f.attitude("rastrojeros", "Anfitrion")]
	f.change("rio", "Anfitrion", 20)
	check(f.attitude("grises", "Anfitrion") == a[0] - 5 and f.attitude("rastrojeros", "Anfitrion") == a[1] + 8, "lo que haces con una pesa en las otras")
	f.change("rio", "Anfitrion", 500)
	check(f.attitude("rio", "Anfitrion") == 100, "tope 100")
	f.memory.saw("grises", "Anfitrion", "arco")
	f.memory.saw("grises", "Anfitrion", "arco")
	f.change("grises", "Anfitrion", -30)
	var before := f.attitude("grises", "Anfitrion")
	var grudge: float = f.memory.record("grises", "Anfitrion")["agravios"]
	check(f.memory.tactic("grises", "Anfitrion") == "arco" and "bandido_escudo" == f.composition("grises", "Anfitrion")[0], "responden a tu táctica")
	for day in range(2, 8):
		f.memory.decay(0.7, 1)
	check(f.attitude("grises", "Anfitrion") == before + 6, "el rencor se calma")
	check(f.memory.record("grises", "Anfitrion")["agravios"] < grudge * 0.2 and f.memory.tactic("grises", "Anfitrion") == "", "la memoria decae")

func war() -> void:
	print("se asaltan sin ti")
	fresh()
	for day in range(2, 6):
		f.tick_day(day)
	var total := func():
		var n := 0
		for c in f.camps():
			for k in c["stock"]:
				n += int(c["stock"][k])
		return n
	var before: int = total.call()
	var res := f.raid("rastrojeros", "rio")
	check(res.get("winner", "") in ["rastrojeros", "rio"] and total.call() == before and books(), "el botín cambia de despensa, ni más ni menos")
	check(f.news.back()["t"].contains("asaltaron"), "queda anotado")
	check(f.lines().any(func(l): return l["t"].contains("asaltaron")), "sale en las noticias de la gaceta")
	if not f.towns.is_empty():
		var vid: Vector3i = f.towns[0]["stock"]
		check(w.villages.view_for("Anfitrion", vid)["gazette"]["lines"].any(func(l): return l["kind"] == "faccion"), "la gaceta del pueblo lo cuenta")
	w.difficulty = "tranquila"
	check(f.raid("rastrojeros", "rio").is_empty(), "en Tranquila no se asaltan")
	w.difficulty = "normal"

func year() -> void:
	print("un año")
	for s in [2024, 7, 99]:
		var real := w.seed_value
		w.seed_value = s
		fresh()
		var seen := {}
		var days := 4 * w.sky.season_days
		var ok := true
		for day in range(2, days + 2):
			set_time(day, 9.0)
			f.tick_day(day)
			ok = ok and books() and from_land()
			for k in f.politics.state:
				if f.politics.state[k] != "paz":
					seen[k] = f.politics.state[k]
		var told := f.news.size()
		check(not seen.is_empty() and told > 0 and ok, "semilla %d, %d días: %s" % [s, days, ", ".join(seen.values())])
		w.seed_value = real
	var one := func():
		fresh()
		for day in range(2, 30):
			set_time(day, 9.0)
			f.tick_day(day)
		return str([f.politics.score, f.camps()])
	check(one.call() == one.call(), "misma semilla, mismo resultado")

func raids_on_you() -> void:
	print("asaltos a ti")
	fresh()
	var p: Node = srv.local_player
	var at := Vector2(p.px, p.pz)
	w.building.homes["Anfitrion"] = Vector3i(floori(at.x), 0, floori(at.y))
	check(f.raider().is_empty(), "con actitud normal no hay quien ataque")
	f.change("rastrojeros", "Ana", -80)
	w.building.homes["Ana"] = w.building.homes["Anfitrion"]
	check(f.raider().is_empty(), "contra desconectados, nunca")
	f.change("rastrojeros", "Anfitrion", -80)
	check(f.raider() == {"faction": "rastrojeros", "player": "Anfitrion"}, "quien te odia sí")
	w.difficulty = "tranquila"
	check(f.raider().is_empty() and f.ambush("rastrojeros", 1).is_empty(), "en Tranquila ni asalto ni emboscada")
	w.difficulty = "normal"
	var band := f.ambush("rastrojeros", 1)
	check(not band.is_empty() and band.all(func(e): return e.get_meta("faccion") == "rastrojeros"), "emboscada (%d)" % band.size())
	check(f.ambush("rastrojeros", 1).is_empty(), "una vez cada varios días")
	# uno te derriba y se va vivo: rival con nombre
	var e: Enemy = band[0]
	var hp: float = p.hp
	p.hp = 0.0
	p.px = e.combat_pos().x
	p.pz = e.combat_pos().y
	f._watch(0.25)
	p.hp = hp
	f._watch(0.25)
	w.enemies.remove(e.id)
	f._watch(0.25)
	check(f.rivals.list.size() == 1 and f.rivals.list[0]["player"] == "Anfitrion", "quien te derriba y sale vivo gana apodo")
	for x in band:
		if w.enemies.list.has(x.id):
			w.enemies.remove(x.id)
	f._watch(0.25)
	w.squads.clear()
	set_time(10, 9.0)
	p.teleport(at.x, at.y)
	w.raids.warn()
	check(w.raids.faction == "rastrojeros" and w.raids.target == "Anfitrion" and w.raids.warned, "el asalto anunciado es suyo")
	var saved: Dictionary = w.raids.save_data()
	w.raids.load_state(saved)
	check(w.raids.faction == "rastrojeros" and w.raids.target == "Anfitrion", "se guarda quién viene")
	var started := w.raids.start(4)
	check(started and w.raids.raiders.values().all(func(r): return r["node"].get_meta("faccion") == "rastrojeros"), "atacan con su gente")
	check(f.marks.size() == 1, "el rival vuelve marcado")
	var id: int = f.marks.keys()[0]
	check(w.enemies.list[id].has_node("Apodo"), "la marca se ve")
	w.raids.load_state({})
	for x in w.enemies.list.keys():
		w.enemies.remove(x)
	w.squads.clear()
	f._watch(0.25)
	f.change("rastrojeros", "Anfitrion", 100)
	w.raids.warn()
	check(w.raids.faction == "", "con arreglo, ya no vienen")
	w.raids.load_state({})
	for x in w.enemies.list.keys():
		w.enemies.remove(x)

func save_load() -> void:
	print("guardado")
	fresh()
	for day in range(2, 9):
		f.tick_day(day)
	f.change("grises", "Anfitrion", 33)
	f.memory.saw("grises", "Anfitrion", "lanza")
	f.add_news("prueba")
	var data: Dictionary = bytes_to_var(var_to_bytes(w.save_dict()))
	var before := str([f.save_data()])
	f.clear()
	f.load_state(data["factions"])
	check(str([f.save_data()]) == before and f.attitude("grises", "Anfitrion") == 33, "se guarda y se recupera")
	data.erase("factions")
	f.load_state(data.get("factions", {}))
	f.ensure()
	check(f.attitude("grises", "Anfitrion") == 0 and f.camps().size() == 3, "una partida sin facciones carga")

func network() -> void:
	print("cliente y trato")
	fresh()
	for day in range(2, 8):
		set_time(day, 9.0)
		f.tick_day(day)
	f.change("rio", "Cliente", 50)
	f.add_news("prueba de red")
	f.publish()
	var c: Factions = cli.world.factions
	check(await wait_until(func(): return c.attitude("rio", "Cliente") == 50, 5.0), "llega al cliente")
	var same: bool = str(c.camps()) == str(f.camps()) and c.rank("Cliente") == f.rank("Cliente") and c.news.size() == f.news.size()
	for a in f.list():
		same = same and c.attitude(a, "Cliente") == f.attitude(a, "Cliente")
		for b in f.list():
			same = same and c.relation(a, b) == f.relation(a, b)
	check(same, "el cliente ve lo mismo que el anfitrión")
	# trato: el cliente junto al campamento
	var g: Dictionary = f.groups["rio"]
	var pos: Vector2 = g["pos"]
	var peer: int = cli.world.multiplayer.get_unique_id()
	cli.local_player.teleport(pos.x, pos.y)
	check(await wait_until(func(): return f.near_camp(Vector2(srv.players.get_node(str(peer)).px, srv.players.get_node(str(peer)).pz)) == "rio", 5.0), "el cliente llega al campamento")
	w.give(peer, "tronco", 2, true)
	var had := int(g["stock"].get("tronco", 0))
	c.ask("srv_gift", ["rio", "tronco", 1])
	check(await wait_until(func(): return int(g["stock"].get("tronco", 0)) == had + 1, 5.0) and Inv.count(w.inv[peer], "tronco") == 1, "regalar pasa el objeto, no lo copia")
	FactionGoals.gain(g, "pescado", 10)
	w.give(peer, "moneda", 50, true)
	var fish := int(g["stock"]["pescado"])
	var coins := Inv.count(w.inv[peer], "moneda")
	c.ask("srv_trade", ["rio", "pescado", 2, true])
	await wait_until(func(): return int(g["stock"]["pescado"]) != fish, 5.0)
	var paid := coins - Inv.count(w.inv[peer], "moneda")
	check(int(g["stock"]["pescado"]) == fish - 2 and paid > 0 and int(g["stock"]["moneda"]) >= paid and books(), "comprar: %d monedas cambian de manos" % paid)
	var total := int(g["stock"]["pescado"])
	var mine := Inv.count(w.inv[peer], "pescado")
	c.ask("srv_loot", ["rio"])
	await wait_until(func(): return int(g["stock"]["pescado"]) != total, 5.0)
	check(total - int(g["stock"]["pescado"]) <= total / 5 and Inv.count(w.inv[peer], "pescado") - mine == total - int(g["stock"]["pescado"]) and f.attitude("rio", "Cliente") < 20, "saquear: 20 % como mucho, y lo recuerdan")
	cli.world.get_parent().ui.open_faction("rio")
	await wait_until(func(): return false, 0.4)
	check(cli.world.get_parent().ui.faction_panel.visible, "la pantalla se abre")
	cli.world.get_parent().ui.close_all()
