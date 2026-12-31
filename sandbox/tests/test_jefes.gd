# © 2026 Byleem Codex.
# Jefes: guaridas, señal en el mapa, 3 fases con avisos, vida según jugadores, solo y en grupo (anfitrión y
# cliente), brotes del espíritu, arpón desde el barco, morir sin reiniciar el mundo, pieza única y guardado.
#   godot --headless --path . -s tests/test_jefes.gd
extends SceneTree

const PORT := 17900
const Jefe := preload("res://scripts/goals/jefes/jefe.gd")
var fails := 0
var srv: Node
var cli: Node
var w: World
var falls: Array = []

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

func wait_secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await process_frame

func _initialize() -> void:
	_run()

func pid(m: Node) -> int:
	return m.local_player.peer_id

func on_srv(m: Node) -> Player:
	return w.players_root.get_node(str(pid(m)))

func heal(m: Node) -> void:
	var p: Player = m.local_player
	p.st.hp = 100.0
	p.hp = 100.0
	p.food = 100.0
	p.stamina = Player.STAMINA_MAX

func count(item: String) -> int:
	var n := 0
	for m in [srv, cli]:
		n += Inv.count(w.inv.get(pid(m), {}), item)
	for id in w.drops:
		if w.drops[id]["item"] == item:
			n += int(w.drops[id]["n"])
	return n

func equip(m: Node, held: String, extra: Array = []) -> void:
	var id := pid(m)
	var inv := Inv.norm(w.inv.get_or_add(id, {}))
	var keep: Array = inv["s"].filter(func(s): return s != null and String(s["id"]).begins_with("pieza_"))
	inv["s"].fill(null)
	inv["sel"] = 0
	inv["res"] = {}
	inv["s"][0] = {"id": held, "n": 1, "d": 999}
	var i := 1
	for s in extra + keep:
		inv["s"][i] = s
		i += 1
	w.send_inv(id)

func goto(m: Node, at: Vector2) -> void:
	m.local_player.teleport(at.x, at.y)
	await wait_until(func(): return Vector2(on_srv(m).px, on_srv(m).pz).distance_to(at) < 1.5, 4.0)

func boss(id: String) -> Node:
	return w.bosses.live.get(id)

## Deja el jefe como nuevo (para repetir el combate en el mismo mundo).
func forget(id: String) -> void:
	for m in [srv, cli]:
		var inv := Inv.norm(w.inv[pid(m)])
		Inv.remove(inv, {w.bosses.info(id)["pieza"]: Inv.count(inv, w.bosses.info(id)["pieza"])})
		w.send_inv(pid(m))
	if w.bosses.live.has(id):
		w.bosses._drop_node(id)
	w.bosses.states.erase(id)
	w.bosses._share()
	await wait_secs(0.2)

func arrive(id: String, who: Array) -> void:
	var at: Vector2 = w.bosses.where(id)
	for i in who.size():
		await goto(who[i], at + Vector2(3.0 if i == 0 else -3.0, 3.0))
		heal(who[i])
	await wait_until(func(): return boss(id) != null, 4.0)

## Cada jugador pega con su arma (petición real al anfitrión) hasta que el jefe cae.
func fight(id: String, who: Array) -> Dictionary:
	var seen := {"phases": {}, "attacks": {}, "max": 0.0, "client": false, "warned": 0.0}
	var sea: bool = w.bosses.info(id).get("agua", false)
	var next := 0
	var t0 := Time.get_ticks_msec()
	while not w.bosses.defeated(id) and Time.get_ticks_msec() - t0 < 90000:
		var b = boss(id)
		if b == null:
			await process_frame
			continue
		seen["phases"][b.phase] = true
		seen["max"] = maxf(seen["max"], b.max_hp)
		if b.state == "aviso":
			seen["attacks"][b.attack] = true
			seen["warned"] = maxf(seen["warned"], b.warn_s)
		if cli.world.bosses.live.has(id) and cli.world.bosses.live[id].phase == b.phase:
			seen["client"] = true
		if Time.get_ticks_msec() >= next:
			next = Time.get_ticks_msec() + 750
			for i in who.size():
				var m: Node = who[i]
				heal(m)
				var p := on_srv(m)
				var from := Vector2(p.px, p.pz)
				if sea:
					m.world.bosses.act(m.local_player, "espada_hierro")
					continue
				var side: Vector2 = Vector2.from_angle(PI * i + 0.6) * (b.combat_radius() + 0.7)
				if from.distance_to(b.pos + side) > 0.8:
					m.local_player.teleport(b.pos.x + side.x, b.pos.y + side.y)
					continue
				var to: Vector2 = b.pos - from
				m.world.combat.ask("srv_swing", [atan2(to.x, to.y), false])
		await process_frame
	return seen

func verify(id: String, who: Array, label: String) -> void:
	var item: String = w.bosses.info(id)["pieza"]
	var before := falls.size()
	var seen := await fight(id, who)
	var base := float(w.bosses.info(id)["vida"])
	var want: float = base * (1.0 + w.bosses.cfg("vida_por_jugador") * (who.size() - 1))
	check(w.bosses.defeated(id), "%s %s: vencido" % [id, label])
	check(seen["phases"].has(1) and seen["phases"].has(2) and seen["phases"].has(3), "%s %s: pasa por las 3 fases %s" % [id, label, seen["phases"].keys()])
	check(seen["attacks"].size() >= 2 and seen["warned"] >= 1.0, "%s %s: avisa antes de golpear %s" % [id, label, seen["attacks"].keys()])
	check(absf(seen["max"] - want) < 0.5, "%s %s: vida %d" % [id, label, int(seen["max"])])
	check(seen["client"], "%s %s: el cliente ve el jefe y su fase" % [id, label])
	check(count(item) == 1, "%s %s: una sola pieza (%d)" % [id, label, count(item)])
	check(falls.size() == before + 1 and falls[-1][0] == id and falls[-1][1].size() == who.size(), "%s %s: señal defeated_boss" % [id, label])
	if boss(id) != null:
		boss(id).take_hit(500.0, pid(who[0]), Vector2.ZERO)
		w.bosses.fall(boss(id), false)
	await wait_secs(1.2)
	check(count(item) == 1 and not w.bosses.state_of(id)["pending"], "%s %s: no se repite" % [id, label])

## Botar un barco en la guarida del mar y subir a él.
func embark(who: Array) -> void:
	var at: Vector2 = w.bosses.where("mar")
	w.boats.boats[900] = {"k": "velero", "x": at.x + 4.0, "z": at.y, "yaw": 0.0, "cargo": [], "anchored": true, "riders": []}
	w.boats.boats[900]["cargo"].resize(8)
	w.boats.share()
	for m in who:
		await goto(m, Vector2(at.x + 4.0, at.y + 0.5))
		m.world.boats.ask("srv_board", [900])
		await wait_until(func(): return w.boats.boat_of(pid(m)) == 900 and m.local_player.ride.get("type", "") == "boat", 4.0)
		heal(m)

func disembark(who: Array) -> void:
	for m in who:
		w.boats.leave(pid(m))
	w.boats.boats.erase(900)
	w.boats.share()
	await wait_secs(0.3)

func _run() -> void:
	SaveStore.root = "user://pruebas_jefes_%d" % Time.get_ticks_usec()
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	srv.host_game(PORT, 2024, 250000.0, "Anfitrion", Color.RED, "Jefes")
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 20.0), "anfitrión y cliente dentro")
	w = srv.world
	w.enemies.auto_spawn = false
	w.sky.set_process(false)
	w.bosses.defeated_boss.connect(func(id, players): falls.append([id, players]))
	await wait_secs(1.0)
	var home := Vector2(on_srv(srv).px, on_srv(srv).pz)

	print("— guaridas")
	check(w.bosses.list() == ["bosque", "montana", "cuevas", "nieve", "pantano", "mar"], "list() da los seis")
	for id in w.bosses.list():
		var at: Vector2 = w.bosses.where(id)
		var sea: bool = w.bosses.info(id).get("agua", false)
		check(w.wg.tile_is_water(at.x, at.y) == sea and w.wg.ground_h(at.x, at.y) < 1000.0 and not w.wg.solid_tile(floori(at.x), floori(at.y)),
			"%s: guarida en sitio válido (%d m, plano %d)" % [id, int(w.bosses.surface_dist(home, at)), w.bosses.plane(id)])
		check(cli.world.bosses.where(id) == at, "%s: el cliente calcula la misma guarida" % id)
		check(Economy.name_of(w.bosses.info(id)["pieza"]) != w.bosses.info(id)["pieza"], "%s: su pieza está en la economía" % id)

	print("— señal en el mapa")
	var far: Vector2 = w.bosses.where("montana") + Vector2(2500, 0)
	await goto(cli, far)
	check(await wait_until(func(): return Mapa.mark_at(cli.world.mapa.mine(), 0, w.bosses.where("montana").x, w.bosses.where("montana").y, 5.0) >= 0, 4.0), "al acercarte, el cliente recibe la marca")
	check(await wait_until(func(): return Mapa.mark_at(w.mapa.entry("Cliente"), 0, w.bosses.where("montana").x, w.bosses.where("montana").y, 5.0) >= 0, 3.0), "y el anfitrión la guarda")
	check(w.mapa.entry("Anfitrion")["marks"].is_empty(), "quien no se ha acercado no la tiene")

	# tiempos cortos para la prueba
	w.bosses.data["ajustes"]["reinicio_s"] = 2

	print("— morir no reinicia el mundo")
	await arrive("montana", [cli])
	equip(cli, "espada_hierro")
	await wait_until(func(): return boss("montana") != null and boss("montana").state in Jefe.FIGHTING, 6.0)
	check(await wait_until(func(): return boss("montana").state == "aviso", 8.0), "avisa")
	var hp0: float = cli.local_player.hp
	var target: Array = boss("montana").shapes[0]
	await goto(cli, Vector2(target[1], target[2]))
	check(await wait_until(func(): return cli.local_player.hp < hp0, 5.0), "el golpe avisado quita vida a quien no se aparta")
	boss("montana").take_hit(100.0, pid(cli), Vector2.ZERO)
	var hurt_hp: float = boss("montana").hp
	w.spawn_drop("piedra", 3, home + Vector2(30, 30))
	var drops := w.drops.size()
	var clock := w.game_time
	cli.local_player.take_damage(1000.0)
	check(await wait_until(func(): return on_srv(cli).hp <= 0.0, 3.0), "el cliente cae")
	check(hurt_hp < float(w.bosses.info("montana")["vida"]) and w.started and w.drops.size() == drops and w.game_time >= clock and w.players_root.get_child_count() == 2,
		"el mundo sigue igual")
	check(await wait_until(func(): return boss("montana") == null or boss("montana").hp == float(w.bosses.info("montana")["vida"]), 8.0), "solo el jefe se recupera")
	await wait_until(func(): return cli.local_player.hp > 0.0 and on_srv(cli).hp > 0.0, 10.0)
	await forget("montana")

	for id in w.bosses.list():
		var sea: bool = w.bosses.info(id).get("agua", false)
		for group in [[cli], [srv], [srv, cli]]:
			if group == [srv] and id != "bosque":
				continue          # el anfitrión solo ya está cubierto con el primero
			var label := "en grupo" if group.size() == 2 else ("solo (anfitrión)" if group == [srv] else "solo (cliente)")
			print("— ", id, " ", label)
			await forget(id)
			await goto(srv, home)
			await goto(cli, home)
			await wait_secs(1.1)
			for m in group:
				equip(m, "espada_hierro")
			if sea:
				await goto(group[0], w.bosses.where(id) + Vector2(0, 3))
				await embark(group)
				if group == [cli]:
					await goto(srv, w.bosses.where(id) + Vector2(40, 0))     # el anfitrión mira sin entrar
			else:
				await arrive(id, group)
			await verify(id, group, label)
			if sea:
				await disembark(group)

	print("— brotes del espíritu")
	await forget("bosque")
	await goto(srv, home)
	await goto(cli, home)
	await wait_secs(1.1)
	equip(cli, "espada_hierro")
	await arrive("bosque", [cli])
	await wait_until(func(): return boss("bosque") != null and boss("bosque").state in Jefe.FIGHTING, 6.0)
	var spots: Array = boss("bosque").brotes()
	await goto(cli, spots[0])
	check(not cli.world.bosses.prompt(cli.local_player, "") == "", "junto al brote sale la ayuda")
	cli.world.bosses.act(cli.local_player, "")
	await wait_secs(0.3)
	check(boss("bosque").planted == 0, "sin semillas no se planta")
	equip(cli, "espada_hierro", [{"id": "semilla_arbol", "n": 8}])
	await wait_secs(0.3)
	var phases := {}
	for i in spots.size():
		if not w.bosses.defeated("bosque"):
			await wait_until(func(): return boss("bosque").state != "cambio", 6.0)
			heal(cli)
			await goto(cli, spots[i])
			await wait_secs(0.2)
			cli.world.bosses.act(cli.local_player, "")
			await wait_until(func(): return boss("bosque").planted & (1 << i) != 0, 3.0)
			phases[boss("bosque").phase] = true
	check(w.bosses.defeated("bosque") and boss("bosque").state == "calma", "replantando los seis se calma")
	check(phases.size() == 3, "y pasa por las 3 fases")
	check(Inv.count(w.inv[pid(cli)], "semilla_arbol") == 2 and count("pieza_bosque") == 1, "gasta 6 semillas y da una pieza")
	check(await wait_until(func(): return cli.world.bosses.live.has("bosque") and cli.world.bosses.live["bosque"].state == "calma", 3.0), "el cliente lo ve calmado")

	print("— inventario lleno")
	await forget("montana")
	await goto(cli, home)
	await wait_secs(1.1)
	await arrive("montana", [cli])
	for m in [srv, cli]:
		var inv := Inv.norm(w.inv[pid(m)])
		for i in inv["s"].size():
			inv["s"][i] = {"id": "espada_hierro", "n": 1, "d": 9}
	w.bosses.fall(boss("montana"), false)
	await wait_secs(1.2)
	check(w.bosses.state_of("montana")["pending"] and count("pieza_montana") == 0, "sin hueco, la pieza espera")
	Inv.norm(w.inv[pid(cli)])["s"][3] = null
	await wait_secs(1.5)
	check(not w.bosses.state_of("montana")["pending"] and count("pieza_montana") == 1, "con hueco, llega una vez")

	print("— guardado")
	check(SaveStore.save("Jefes", w.save_dict()), "guarda")
	var d := SaveStore.load_world("Jefes")
	check(d.has("bosses") and d["bosses"]["montana"]["defeated"] and not d["bosses"]["montana"]["pending"], "clave bosses con lo vencido")
	w.bosses.load_state(d["bosses"])
	check(w.bosses.defeated("montana") and w.bosses.defeated("mar"), "al cargar siguen vencidos")
	await wait_secs(1.5)
	check(count("pieza_montana") == 1 and (boss("montana") == null or not boss("montana").targetable()), "no reaparece ni repite la pieza")
	var saved_inv := 0
	for n in d["players"]:
		saved_inv += Inv.count(d["players"][n]["inv"], "pieza_montana")
	check(saved_inv == 1, "la pieza queda guardada en el inventario")
	d.erase("bosses")
	w.load_state(d)
	check(not w.bosses.defeated("montana") and w.bosses.save_data().is_empty(), "un guardado sin bosses carga")

	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	srv._stop_net()
	cli._stop_net()
	quit(1 if fails > 0 else 0)
