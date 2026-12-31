# © 2026 Byleem Codex.
# Mundo vivo (etapa 7, carril 7-C): caravanas, escolta, rescate, fiestas, sequía, migraciones, humo, gaceta y
# guardado, con anfitrión y cliente a la vez.
#   godot --headless --path . -s tests/test_caravanas.gd
extends SceneTree

const PORT := 17873
const SEED := 1234
var fails := 0
var srv: Node
var cli: Node
var w: World
var p: Player
var vs: Villages
var cv: Caravanas
var peer2 := 0

## Facciones de mentira: solo lo que este carril lee.
class FaccionesDoble extends RefCounted:
	var list: Array = []
	var rel := "paz"
	func camps() -> Array:
		return list
	func relation(_a: String, _b: String) -> String:
		return rel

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
	SaveStore.root = "user://pruebas_caravanas_%d" % Time.get_ticks_usec()
	await run()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(fails)

func host() -> void:
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Caravanas")
	await phys(5)
	w = srv.world
	p = srv.local_player
	vs = w.villages
	cv = w.caravans
	cv.auto = false
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false

func ccv() -> Caravanas:
	return cli.world.caravans

func other() -> Player:
	return w.players_root.get_node_or_null(str(peer2))

## Pone al cliente en ese punto y al anfitrión donde se diga (lejos por defecto).
func client_at(at: Vector2) -> void:
	cli.local_player.teleport(at.x, at.y)
	await wait_until(func(): return other() != null and Vector2(other().px, other().pz).distance_to(at) < 0.6, 8.0)

func has(id: int, item: String) -> int:
	return Inv.count(Inv.norm(w.inv[id]), item)

func day_of_season(d: int, season: int) -> void:
	var days := w.sky.season_days
	w.clock.zero = w.game_time - (season * days + d) * Clock.DAY_S
	cli.world.clock.zero = w.clock.zero
	cli.world.game_time = w.game_time

func total(vid: Vector3i, item: String) -> int:
	return int(vs.state_of(vid)["stock"].get(item, 0))

func kill_foes(c: Dictionary) -> void:
	for id in c["foes"].duplicate():
		var e: Enemy = w.enemies.list[id]
		w.enemies.hurt(e, 999.0, peer2, e.combat_pos())

func run() -> void:
	SaveStore.delete_world("Caravanas")
	srv = make_main("Srv")
	await process_frame
	await host()
	cli = make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and cli.local_player != null, 20.0), "entra un cliente")
	peer2 = cli.multiplayer.get_unique_id()
	w.clock.zero = w.game_time

	var list := vs.near(Vector2(0.5, 0.5), 600.0).filter(func(v): return v["kind"] == "aldea")
	var v: Dictionary = list[0]
	var vid: Vector3i = v["id"]
	vs.state_of(vid)
	var b := cv._neighbour(v)
	check(not b.is_empty(), "hay un pueblo vecino al que comerciar (%s, %d m)" % [b.get("name", "-"), int(v["pos"].distance_to(b.get("pos", v["pos"])))])
	if b.is_empty():
		return

	await caravan_tests(v, b)
	await escort_tests(v, b)
	await raid_tests(v, b)
	await feast_tests(v)
	drought_tests(v)
	await migration_tests(v)
	await smoke_tests(v, b)
	await save_tests(v)

# ------------------------------------------------------------------ salida, réplica y resumen
func start_caravan(v: Dictionary) -> Dictionary:
	cv.list.clear()
	var st := vs.state_of(v["id"])
	st["quests"] = []
	st["stock"] = Trade.full_stock(st["kind"])
	var id := cv.depart(v["id"])
	return cv.list.get(id, {})

func caravan_tests(v: Dictionary, b: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	var full := Trade.full_stock(vs.state_of(vid)["kind"])
	var c := start_caravan(v)
	check(not c.is_empty() and not c["cargo"].is_empty(), "sale una caravana con lo que sobra (%s)" % str(c.get("cargo")))
	check(c["cargo"].keys().all(func(i): return total(vid, i) + int(c["cargo"][i]) == full[i]), "la carga sale de las existencias del pueblo")
	check(cv.depart(vid) == 0, "una sola por pueblo")
	var q: Dictionary = cv._quest_of(c)
	check(q.get("type") == "escolta" and Quests.text(q).begins_with("Escolta") and q["reward"] > 0, "con su encargo de escolta (%s)" % Quests.pay(q))
	await client_at(cv.pos_of(c) + Vector2(3, 0))
	p.teleport(v["pos"].x + 800.0, v["pos"].y)
	check(await wait_until(func(): return ccv().seen.size() == 1, 5.0), "el cliente cercano la recibe")
	await secs(0.3)
	check(ccv().view.carts.size() == 1, "y la dibuja")
	check(cv.seen.is_empty(), "el anfitrión, lejos, no la ve")
	await client_at(v["pos"] + Vector2(900, 900))
	check(await wait_until(func(): return ccv().seen.is_empty(), 5.0), "al alejarse deja de recibirla")

	# lejos: avanza resumida y entrega
	c["amb"] = -1.0
	c["state"] = "viaje"
	var have := {}
	for i in c["cargo"]:
		have[i] = total(b["id"], i)
	var cargo: Dictionary = c["cargo"].duplicate()
	var s := float(c["s"])
	var t0 := w.enemies.list.size()
	w.game_time += 10.0
	await phys(3)
	check(float(c["s"]) > s + 10.0, "lejos avanza resumida (%d m)" % int(c["s"]))
	c["t"] = w.game_time - 100000.0
	await phys(3)
	check(cv.list.is_empty() and cargo.keys().all(func(i): return total(b["id"], i) == have[i] + int(cargo[i])), "llega y deja la carga en el destino")
	check(w.enemies.list.size() == t0 and vs.state_of(vid)["quests"].is_empty(), "sin nodos ni encargo colgando")
	await secs(0.3)
	check(cv.lines(b["id"]).any(func(l): return String(l["t"]).contains("Llegó una caravana")), "y sale en la gaceta del destino")

# ------------------------------------------------------------------ escolta
func escort_tests(v: Dictionary, b: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	var c := start_caravan(v)
	var q: Dictionary = cv._quest_of(c)
	await client_at(Vector2(v["gaceta"]) + Vector2(0.5, 1.6))
	cli.world.villages.ask("srv_view", [vid])
	check(await wait_until(func(): return cli.world.villages.view.get("quests", []).any(func(x): return x["type"] == "escolta"), 5.0), "el cliente ve el encargo")
	check(cli.world.villages.view["gazette"]["lines"].any(func(l): return l["kind"] == "noticia" and String(l["t"]).contains("Sale una caravana")), "y la noticia en la gaceta")
	cli.world.villages.ask("srv_accept", [vid, q["id"]])
	check(await wait_until(func(): return q["by"] == "Cliente", 5.0), "y lo acepta")
	var coins := has(peer2, "moneda")
	cli.world.villages.ask("srv_finish", [vid, q["id"]])
	await secs(0.4)
	check(has(peer2, "moneda") == coins and vs.state_of(vid)["quests"].size() == 1, "no se cobra antes de llegar")

	c["amb"] = 0.5
	c["luck"] = 0.0
	await client_at(cv.pos_of(c) + Vector2(2, 0))
	check(await wait_until(func(): return c["state"] == "viaje", 3.0), "arranca al llegar la escolta")
	var total_m: float = c["from"].distance_to(c["to"])
	c["s"] = total_m * 0.5 - 5.0
	c["with"] = float(c["s"])
	await client_at(cv.pos_of(c) + Vector2(2, 0))
	c["t"] = w.game_time - 20.0
	await phys(3)
	check(c["state"] == "emboscada" and c["foes"].size() > 0, "con gente cerca la emboscada es de verdad (%d)" % c["foes"].size())
	kill_foes(c)
	check(await wait_until(func(): return c["state"] == "viaje", 3.0), "vencidos, sigue")

	var cargo: Dictionary = c["cargo"].duplicate()
	var share := cv._share(cargo)
	var have := {}
	var mine := {}
	for i in cargo:
		have[i] = total(b["id"], i)
		mine[i] = has(peer2, i)
	var rep := vs.reputation("Cliente", vid)
	c["s"] = total_m - 5.0
	c["with"] = total_m - 5.0
	await client_at(c["to"] + Vector2(2, 0))
	c["t"] = w.game_time - 20.0
	await phys(5)
	check(cv.list.is_empty() and share.keys().all(func(i): return has(peer2, i) == mine[i] + share[i]), "al llegar cobra en género %s" % str(share))
	check(cargo.keys().all(func(i): return total(b["id"], i) == have[i] + cargo[i] - share.get(i, 0)), "la paga sale de la carga: nada de la nada")
	check(vs.reputation("Cliente", vid) > rep and vs.facts.back()["kind"] == "escolta", "sube la reputación y queda anotado")

# ------------------------------------------------------------------ asalto y rescate
func raid_tests(v: Dictionary, b: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	await client_at(v["pos"] + Vector2(900, 900))
	p.teleport(v["pos"].x + 800.0, v["pos"].y)
	w.difficulty = "tranquila"
	check(cv.ambush_prob(v, b) == 0.0, "en Tranquila nadie asalta")
	w.difficulty = "normal"

	var c := start_caravan(v)
	c["state"] = "viaje"
	c["amb"] = 0.5
	c["luck"] = 1.0
	c["t"] = w.game_time - 100000.0
	await phys(3)
	check(c["state"] == "viaje" and w.enemies.list.values().all(func(e): return e.state == "dead"), "lejos, con suerte, pasa sin crear a nadie")

	c = start_caravan(v)
	c["state"] = "viaje"
	c["amb"] = 0.5
	c["luck"] = 0.0
	c["t"] = w.game_time - float(c["from"].distance_to(c["to"])) * 0.5 / Caravanas.cfg("caravanas", "vel_m_s") - 1.0
	await phys(3)
	var q: Dictionary = cv._quest_of(c)
	check(c["state"] == "asaltada" and q.get("type") == "rescate", "lejos, sin suerte, la asaltan y sale el encargo de rescate")

	await client_at(Vector2(v["gaceta"]) + Vector2(0.5, 1.6))
	cli.world.villages.ask("srv_accept", [vid, q["id"]])
	check(await wait_until(func(): return q["by"] == "Cliente", 5.0), "el cliente acepta el rescate")
	var cargo: Dictionary = c["cargo"].duplicate()
	var share := cv._share(cargo)
	var mine := {}
	var have := {}
	for i in cargo:
		mine[i] = has(peer2, i)
		have[i] = total(b["id"], i)
	await client_at(cv.pos_of(c) + Vector2(3, 0))
	check(await wait_until(func(): return not c["foes"].is_empty(), 5.0), "al llegar están quienes la retienen")
	check(await wait_until(func(): return ccv().seen.any(func(r): return r[3] == "asaltada"), 5.0), "el cliente ve la carreta parada")
	kill_foes(c)
	check(await wait_until(func(): return cv.list.is_empty(), 5.0), "vencidos, se rescata")
	check(share.keys().all(func(i): return has(peer2, i) == mine[i] + share[i])
		and cargo.keys().all(func(i): return total(b["id"], i) == have[i] + cargo[i] - share.get(i, 0)), "paga de la carga y el resto llega")

	# emboscada que gana: se quedan con la carreta; vencido el plazo, la carga se pierde
	c = start_caravan(v)
	await client_at(cv.pos_of(c) + Vector2(2, 0))
	c["state"] = "viaje"
	c["amb"] = 0.5
	c["s"] = c["from"].distance_to(c["to"]) * 0.5
	await client_at(cv.pos_of(c) + Vector2(2, 0))
	c["t"] = w.game_time - 1.0
	await phys(3)
	c["hp"] = 0.01
	for id in c["foes"]:
		var e: Enemy = w.enemies.list[id]
		e.st.x = cv.pos_of(c).x
		e.st.z = cv.pos_of(c).y
		e.sync_pos()
	check(await wait_until(func(): return c["state"] == "asaltada", 3.0), "si no la defiendes, la pierden")
	var before := {}
	for i in c["cargo"]:
		before[i] = total(b["id"], i)
	c["until"] = w.clock.day() - 1
	await phys(3)
	check(cv.list.is_empty() and before.keys().all(func(i): return total(b["id"], i) == before[i]), "sin rescate la carga no aparece en ningún sitio")

# ------------------------------------------------------------------ fiestas
func feast_tests(v: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	var plaza: Vector2 = Vector2(v["plaza"]) + Vector2(0.5, 0.5)
	day_of_season(0, 0)
	check(not cv.feast_today() and cv.lines(vid).any(func(l): return String(l["t"]).begins_with("Fiesta de las flores")), "la gaceta anuncia la fiesta")
	day_of_season(int(Caravanas.cfg("fiestas", "dia")), 0)
	await client_at(plaza)
	p.teleport(plaza.x, plaza.y)
	await secs(0.8)
	check(cv.feast_today() and ccv().feast_today() and ccv().view.feasts.has(vid), "hay mesas puestas en la plaza, también en el cliente")
	check(ccv().prompt(plaza).contains("comer con el pueblo") and vs.target(plaza).is_empty(), "se ofrece comer")
	var st := vs.state_of(vid)
	st["stock"] = Trade.full_stock(st["kind"])
	var food := 0
	for i in Caravanas.data["fiestas"]["comida"]:
		food += total(vid, i)
	var item := ""
	for i in Caravanas.data["fiestas"]["comida"]:
		if total(vid, i) > 0:
			item = i
			break
	var mine := has(peer2, item)
	var rep := vs.reputation("Cliente", vid)
	ccv().act(cli.local_player)
	ccv().act(cli.local_player)
	await secs(0.6)
	var after := 0
	for i in Caravanas.data["fiestas"]["comida"]:
		after += total(vid, i)
	check(has(peer2, item) == mine + 1 and after == food - 1 and vs.reputation("Cliente", vid) > rep, "una ración por fiesta, de las existencias (%s)" % item)

# ------------------------------------------------------------------ sequía
func drought_tests(v: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	var res := vs.resource_of(v)
	day_of_season(0, 1)
	w.sky.forced_events = []
	var st := vs.state_of(vid)
	st["stock"] = Trade.full_stock(st["kind"])
	st["sold"] = {}
	var trigo := total(vid, "trigo")
	var price := Trade.market(st, "trigo", false, res)
	var wood := Trade.market(st, "piedra", false, res)
	w.sky.forced_events = ["sequia"]
	vs.state_of(vid)
	check(total(vid, "trigo") < trigo and Trade.market(st, "trigo", false, res) >= price * 1.5, "la sequía deja menos comida y más cara")
	check(is_equal_approx(Trade.market(st, "piedra", false, res), wood), "lo que no es comida no cambia")
	var cut := total(vid, "trigo")
	vs.state_of(vid)
	check(total(vid, "trigo") == cut, "el recorte se aplica una vez")
	check(cv.lines(vid).any(func(l): return String(l["t"]).contains("sequía")), "y la gaceta lo cuenta")
	w.sky.forced_events = []
	w.game_time += 2.0 * Clock.DAY_S
	vs.state_of(vid)
	check(st.has("sequia"), "sigue caro unos días después")
	w.game_time += 4.0 * Clock.DAY_S
	vs.state_of(vid)
	check(not st.has("sequia"), "y luego vuelve a su precio")
	w.sky.forced_events = null

# ------------------------------------------------------------------ migraciones
func migration_tests(v: Dictionary) -> void:
	day_of_season(0, 0)
	var m := cv.migration()
	check(m.get("animal", "") != "" and m["rio"] != "" and ccv().migration() == m, "migran %s y %s, igual en cada equipo" % [m.get("animal"), m.get("rio")])
	check(cv.lines(v["id"]).any(func(l): return String(l["t"]).contains("manadas")), "la gaceta lo cuenta")
	check(cv.fish_table(["carpa"], false).count(m["rio"]) == 2 and cv.fish_table([], true).count(m["mar"]) == 2, "los peces que migran pican")
	for id in w.animals.list.keys():
		w.animals.remove(id)
	var herd := cv.migrate()
	check(herd.size() >= 2 and herd.all(func(id): return w.animals.list[id].kind == m["animal"] and not w.animals.list[id].tamed),
		"junto a ti pasa una manada (%d)" % herd.size())
	check(w.animals._wild() <= int(AnimalDirector.cfg("cupo_salvajes")), "sin pasar del cupo de salvajes")
	var a: Animal = w.animals.list[herd[0]]
	var home: Vector2 = a.home
	await secs(1.0)
	check((a.home - home).dot(m["dir"]) > 0.3, "y avanza en su rumbo")
	check(await wait_until(func(): return cli.world.animals.list.has(herd[0]), 5.0), "el cliente la ve")
	day_of_season(int(Caravanas.cfg("migracion", "dias")), 0)
	check(cv.migration().is_empty(), "pasados los días se acaba")
	for id in w.animals.list.keys():
		w.animals.remove(id)

# ------------------------------------------------------------------ humo
func smoke_tests(v: Dictionary, b: Dictionary) -> void:
	var fake := FaccionesDoble.new()
	var mid: Vector2 = (v["pos"] + b["pos"]) * 0.5
	fake.list = [{"faction": "rio", "pos": v["pos"] + Vector2(0, -400), "stock": {}, "people": 3}, {"faction": "grises"}]
	var host_world := World.new()
	var probe := Caravanas.new()
	probe.world = host_world
	probe.factions_override = fake
	check(probe.camp_positions() == [v["pos"] + Vector2(0, -400)], "lee los campamentos y salta los incompletos")
	host_world.difficulty = "normal"
	fake.list = [{"faction": "rio", "pos": mid}]
	fake.rel = "guerra"
	check(probe.ambush_prob(v, b) == Caravanas.cfg("emboscada", "prob_guerra"), "con guerra cerca del camino, más emboscadas")
	fake.rel = "alianza"
	check(probe.ambush_prob(v, b) == 0.0, "con alianza, ninguna")
	probe.free()
	check(cv.relation("rio", "x") == w.factions.relation("rio", "x"), "lee las facciones reales del mundo")
	host_world.free()
	# réplica y dibujo del humo
	await client_at(v["pos"])
	ccv()._smoke_told.clear()
	var told := []
	var hear := func(t: String): told.append(t)
	cli.world.message.connect(hear)
	cv._sent.clear()
	cv.world._to_node(cv, peer2, "cl_state", [[], [v["pos"] + Vector2(0, -400)]])
	cv._net_t = -5.0
	await secs(0.6)
	check(ccv().smoke.size() == 1 and ccv().view.smokes.size() == 1, "el cliente dibuja el humo a lo lejos")
	check(told.any(func(t): return t.contains("humo") and t.contains("norte")), "y se avisa por dónde")
	cli.world.message.disconnect(hear)
	cv._net_t = 0.0

# ------------------------------------------------------------------ guardado
func save_tests(v: Dictionary) -> void:
	var vid: Vector3i = v["id"]
	day_of_season(0, 0)
	var c := start_caravan(v)
	c["state"] = "viaje"
	c["s"] = 120.0
	c["amb"] = -1.0
	var id: int = c["id"]
	var cargo: Dictionary = c["cargo"].duplicate()
	var fed := cv.fed.duplicate()
	var n := cv.news.size()
	cli._stop_net()
	cli.queue_free()
	srv.save_game()
	var d := w.save_dict()
	check(d.has("caravans"), "el guardado lleva la clave caravans")
	srv.back_to_menu()
	await phys(3)
	await host()
	var got: Dictionary = cv.list.get(id, {})
	check(not got.is_empty() and got["cargo"] == cargo and float(got["s"]) >= 120.0 and cv.fed == fed and cv.news.size() >= n,
		"guardar y cargar conserva caravanas, fiestas y noticias")
	check(cv._quest_of(got).get("type") == "escolta", "con su encargo")
	d.erase("caravans")
	w.load_state(d)
	check(cv.list.is_empty() and cv.news.is_empty(), "una partida sin la clave carga vacía")
	srv._stop_net()
	srv.queue_free()
	await phys(3)
	SaveStore.delete_world("Caravanas")
