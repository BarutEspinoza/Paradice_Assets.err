# © 2026 Byleem Codex.
# Red segura (10-A): un invitado modificado no se da objetos, vida ni movimientos imposibles; uno normal no
# recibe correcciones. Anfitrión e invitados por ENet en localhost, sin UPnP ni servicios de internet:
#   godot --headless --path . -s tests/test_seguridad.gd
extends SceneTree

const PORT := 17910
const Invite := preload("res://scripts/net/invite.gd")
const Guard := preload("res://scripts/net/guard.gd")

var fails := 0
var srv: Node
var cli: Node
var w: World
var cw: World
var sp: Player        # el invitado, visto por el anfitrión
var cp: Player        # el invitado, en su equipo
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

func wait_secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await process_frame

## Como wait_secs, repitiendo una trampa en cada fotograma.
func cheat(s: float, f: Callable) -> void:
	var t0 := Time.get_ticks_msec()
	var last := t0
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		var now := Time.get_ticks_msec()
		f.call((now - last) / 1000.0)
		last = now
		await process_frame

func fixes() -> int:
	return int(w.guard.fixes.get(cid, 0))

func count(id: int, item: String) -> int:
	return Inv.count(w.inv.get(id, {}), item)

func hold(id: int, item: String) -> void:
	w.inv[id] = {}
	Inv.norm(w.inv[id])
	if item != "":
		w.inv[id]["s"][0] = {"id": item, "n": 1}
		if Economy.max_dur(item) > 0:
			w.inv[id]["s"][0]["d"] = Economy.max_dur(item)
	w.send_inv(id)

## Traslado legítimo (lo manda el anfitrión).
func move_to(at: Vector2) -> void:
	w.travel(cid, at.x, at.y)
	await wait_until(func(): return Vector2(sp.px, sp.pz).distance_to(at) < 1.0, 3.0)
	await wait_secs(0.5)

func find_clear(from: Vector2) -> Vector2:
	for r in range(0, 400, 7):
		for i in 24:
			var at := from + Vector2.from_angle(TAU * i / 24.0) * r
			var ok := true
			for off in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6), Vector2(3, 0), Vector2(0, 3)]:
				ok = ok and Boats.walkable(w, at + off) and absf(w.wg.ground_h(at.x + off.x, at.y + off.y) - w.wg.ground_h(at.x, at.y)) < 0.5
			if ok:
				return at
	return Vector2.INF

func find_sea() -> Vector2:
	var wg := w.wg
	for r in range(600, 40000, 40):
		for a in 72:
			var at := Vector2.from_angle(TAU * a / 72.0) * r
			var t := Vector2i(floori(at.x), floori(at.y))
			var s := wg.sample2(t.x, t.y)
			if s.y == WorldGen.W_SEA and s.z == 3 and wg.deep_water(t.x + 0.5, t.y + 0.5):
				return Vector2(t.x + 0.5, t.y + 0.5)
	return Vector2.INF

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	_codes()
	SaveStore.root = "user://pruebas_seguridad_%d" % Time.get_ticks_usec()
	seed(7)
	srv = make_main("Srv")
	cli = make_main("Cli")
	await process_frame
	check(not srv.use_upnp and not cli.use_upnp, "las pruebas no hablan con el router")
	srv.world.guard.enabled = true
	srv.new_difficulty = "tranquila"
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Seguridad")
	check(Invite.decode(srv.invite_code).get("port", 0) == PORT, "al abrir la partida hay código de invitación")
	srv.hud.pause_box.open()
	check(srv.hud.pause_box.canvas.find_children("*", "Label", true, false).any(func(l): return l.text.contains(srv.invite_code)), "y se ve en el menú de pausa")
	srv.hud.pause_box.visible = false
	await wait_secs(0.3)
	cli.join({"name": "Cliente", "color": "0000ff"}, "127.0.0.1:%d" % PORT)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión e invitado dentro")
	w = srv.world
	cw = cli.world
	w.animals.auto_spawn = false
	w.enemies.auto_spawn = false
	w.sky.forced_season = 2
	cw.sky.forced_season = 2
	for x in [w, cw]:
		x.sky.forced_state = "despejado"
		x.sky.forced_wind = Vector2(1, 0)
	cid = cli.local_player.peer_id
	sp = srv.players.get_node(str(cid))
	cp = cli.local_player
	await wait_secs(1.0)
	await _normal_play()
	await _cheats()
	await _requests()
	await _forged_join()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	cli._stop_net()
	srv._stop_net()
	quit(1 if fails > 0 else 0)

func _codes() -> void:
	print("-- código de invitación")
	var code := Invite.encode("203.0.113.7", 7777)
	check(code.length() == 14 and Invite.decode(code) == {"ip": "203.0.113.7", "port": 7777}, "ida y vuelta (%s)" % code)
	check(Invite.decode(code.to_lower().replace("-", " ")) == {"ip": "203.0.113.7", "port": 7777}, "da igual cómo se teclee")
	var bad := code.left(13) + ("1" if code.right(1) != "1" else "2")
	check(Invite.decode(bad).is_empty() and Invite.decode("HOLA").is_empty() and Invite.encode("999.1.1.1", 1) == "", "un código mal copiado se rechaza")
	check(Invite.parse("192.168.1.20", 7777) == {"ip": "192.168.1.20", "port": 7777} and Invite.parse("127.0.0.1:81", 7777)["port"] == 81, "la IP de siempre sigue valiendo")
	check(Invite.is_private("192.168.0.2") and Invite.is_private("100.70.0.1") and not Invite.is_private("203.0.113.7"), "distingue direcciones de casa")

# ------------------------------------------------------------------ jugar normal: cero correcciones
func _normal_play() -> void:
	print("-- juego normal")
	var home := find_clear(Vector2(12, 12))
	await move_to(home)
	check(fixes() == 0, "traslado del anfitrión")
	for d in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
		cp.injected_dir = d
		cp.sprint_lock = d.x != 0.0
		await wait_secs(0.7)
	cp.injected_dir = Vector2.ZERO
	cp.sprint_lock = false
	cp.injected["saltar"] = true
	await wait_secs(0.3)
	cp.injected.clear()
	cp.injected_dir = Vector2(1, 0)
	cp.injected["rodar"] = true
	await wait_secs(0.2)
	cp.injected.clear()
	await wait_secs(0.6)
	cp.injected_dir = Vector2.ZERO
	await wait_secs(0.5)
	check(fixes() == 0 and Vector2(sp.px, sp.pz).distance_to(Vector2(cp.px, cp.pz)) < 0.5, "andar, correr, saltar y rodar (%d)" % fixes())
	# un parón de red: llega de golpe lo andado en un segundo y medio
	var sync := cp.get_node("Sync") as MultiplayerSynchronizer
	cp.sprint_lock = true
	sync.replication_interval = 1.5
	cp.injected_dir = Vector2(-1, 0)
	await wait_secs(1.6)
	sync.replication_interval = 0.05
	cp.injected_dir = Vector2.ZERO
	cp.sprint_lock = false
	await wait_secs(1.0)
	check(fixes() == 0 and Vector2(sp.px, sp.pz).distance_to(Vector2(cp.px, cp.pz)) < 0.5, "un tirón de red no corrige (%d)" % fixes())

	print("-- montura")
	await move_to(home)
	w.animals.frozen = true
	var h := w.animals.spawn("caballo", home + Vector2(1.0, 0), false, false)
	h.tamed = true
	w.animals.dirty = true
	w.mounts.tacks[h.id] = {"bags": null}
	w.mounts.share()
	await wait_secs(0.8)
	cw.mounts.ask("srv_mount", [h.id])
	check(await wait_until(func(): return cp.ride.get("type", "") == "horse", 3.0), "monta")
	await wait_secs(0.5)
	cp.injected["correr"] = true
	var p0 := Vector2(cp.px, cp.pz)
	cp.injected_dir = Vector2(1, 0)
	await wait_secs(0.6)
	cp.injected_dir = Vector2(-1, 0)
	await wait_secs(0.6)
	cp.injected_dir = Vector2.ZERO
	cp.injected.clear()
	cw.mounts.ask("srv_dismount")
	await wait_until(func(): return cp.ride.is_empty(), 3.0)
	await wait_secs(1.0)
	check(fixes() == 0 and Vector2(sp.px, sp.pz).distance_to(p0) < 20.0, "galopar y bajar (%d)" % fixes())

	print("-- barco y tiempo acelerado")
	var deep := find_sea()
	await move_to(home)
	w.boats.boats[1] = {"k": "velero", "x": deep.x, "z": deep.y, "yaw": 0.0, "cargo": [null], "anchored": true, "riders": []}
	w.boats._next = 2
	w.boats.share()
	w._to(cid, "cl_travel", [deep.x, deep.y])
	await wait_secs(1.0)
	cw.boats.ask("srv_board", [1])
	check(await wait_until(func(): return cp.ride.get("type", "") == "boat", 3.0), "sube al barco")
	await wait_secs(0.6)
	cp.injected_dir = Vector2(1, 0)
	await wait_secs(2.0)
	cp.injected_dir = Vector2.ZERO
	await wait_secs(0.5)
	check(fixes() == 0, "navegar (%d)" % fixes())
	sp.teleport(deep.x, deep.y)     # el anfitrión, lejos o cerca, no se revisa
	var from := Vector2(w.boats.boats[1]["x"], w.boats.boats[1]["z"])
	cw.voyage.ask("srv_propose", [2, "2h"])
	await wait_until(func(): return not w.voyage.state.is_empty(), 3.0)
	w.voyage.ask("srv_vote", [true])
	await wait_secs(3.0)
	var sailed := Vector2(w.boats.boats[1]["x"], w.boats.boats[1]["z"]).distance_to(from)
	w.voyage.ask("srv_stop")
	await wait_secs(1.5)
	check(sailed > 30.0 and fixes() == 0, "viaje con el tiempo acelerado (%.0f m, %d)" % [sailed, fixes()])
	w.boats.ask("srv_leave")
	cw.boats.ask("srv_leave")
	await wait_secs(0.8)
	w.boats.leave(cid)
	await wait_secs(0.5)

	for kind in [["globo_mediano", "globo"], [Aire.data["dirigibles"].keys()[0], "dirigible"]]:
		print("-- ", kind[1])
		await move_to(home)
		var id: int = w.air.spawn(kind[0], home + Vector2(1.5, 0))
		var c: Dictionary = w.air.craft(id)
		w.air.share()
		await wait_secs(0.3)
		cw.air.ask("srv_board", [id])
		check(await wait_until(func(): return cp.ride.get("type", "") == "air", 3.0), "sube")
		c["fuel"] = 200.0
		c["moored"] = false
		c["anchored"] = false
		if kind[1] == "dirigible":
			c["npc_n"] = 4
			c["marcha"] = true
		cw.air.ask("srv_goal", [2])
		await wait_secs(5.0)
		check(fixes() == 0 and float(c["h"]) > 0.3, "%s en el aire (altura %.1f, %d)" % [kind[1], c["h"], fixes()])
		c["h"] = 0.0
		c["alt"] = 0
		c["goal"] = 0
		c["marcha"] = false
		c["vel"] = Vector2.ZERO
		c["vh"] = 0.0
		w.air.share()
		await wait_secs(0.3)
		cw.air.ask("srv_leave")
		await wait_until(func(): return cp.ride.is_empty(), 3.0)
		await wait_secs(1.0)
		check(cp.ride.is_empty() and fixes() == 0, "tomar tierra y bajar (%d)" % fixes())
		w.air.list.erase(id)
		w.air.share()

	print("-- morir, reaparecer y comer")
	await move_to(home + Vector2(150, 0) if Boats.walkable(w, home + Vector2(150, 0)) else home)
	w.combat.hit_player(cid, 30.0, Vector2(sp.px + 1.0, sp.pz))
	await wait_secs(1.0)
	var hurt := cp.hp
	check(hurt < 100.0 and fixes() == 0 and absf(sp.hp - cp.hp) < 1.5, "un golpe del anfitrión cuadra en los dos (%.0f / %.0f)" % [sp.hp, cp.hp])
	cp.food = 50.0
	await wait_secs(0.4)
	w.give(cid, "bayas", 2, true)
	await wait_secs(0.3)
	cw.ask("srv_consume", ["bayas"])
	await wait_secs(1.0)
	check(cp.food > 51.0 and absf(sp.food - cp.food) < 1.0 and fixes() == 0, "comer sube la comida en los dos (%.0f / %.0f)" % [sp.food, cp.food])
	for i in 12:
		if sp.hp <= 0.0:
			break
		w.combat.hit_player(cid, 60.0, Vector2(sp.px + 1.0, sp.pz))
		await wait_secs(0.15)
	check(await wait_until(func(): return cp.action != "death" and cp.hp == 100.0 and sp.hp == 100.0, 8.0), "muere y reaparece entero en los dos")
	await wait_secs(1.5)
	check(fixes() == 0 and Vector2(sp.px, sp.pz).distance_to(Vector2(cp.px, cp.pz)) < 0.5, "reaparecer no corrige (%d)" % fixes())
	await move_to(home + Vector2(6, 0))
	cli.go_home()
	await wait_secs(1.5)
	check(fixes() == 0, "«volver a mi cama» no corrige (%d)" % fixes())

# ------------------------------------------------------------------ invitado modificado
func _cheats() -> void:
	print("-- trampas de movimiento y vida")
	var home := find_clear(Vector2(12, 12))
	await move_to(home)
	var at := Vector2(sp.px, sp.pz)
	await cheat(1.5, func(_d): cp.teleport(home.x + 300.0, home.y))
	check(Vector2(sp.px, sp.pz).distance_to(at) < 2.0, "teletransporte: el anfitrión no se mueve de sitio")
	await wait_secs(1.5)
	check(fixes() > 0 and Vector2(cp.px, cp.pz).distance_to(at) < 3.0, "y al tramposo se le devuelve")
	await move_to(home)
	at = Vector2(sp.px, sp.pz)
	await cheat(2.0, func(d): cp.teleport(cp.px + 60.0 * d, cp.pz))
	var ran := Vector2(sp.px, sp.pz).distance_to(at)
	check(ran < Guard.FOOT_MS * 5.0, "velocidad x14: avanza como mucho lo razonable (%.0f m de 120)" % ran)
	await wait_secs(1.5)
	await move_to(home)
	var y := sp.py
	await cheat(1.0, func(_d):
		cp.st.y = y + 30.0
		cp.py = y + 30.0)
	check(sp.py < y + Guard.AIR_M + 1.0, "volar: el anfitrión no sube (%.1f)" % (sp.py - y))
	cp.teleport(home.x, home.y)     # bajarlo sin que la caída lo mate
	await wait_secs(1.5)
	await move_to(home)
	await cheat(0.15, func(_d):
		cp.px = NAN
		cp.py = INF)
	check(is_finite(sp.px) and is_finite(sp.py), "números imposibles no entran")
	cp.teleport(home.x, home.y)
	await wait_secs(1.0)
	cp.hp = 40.0
	cp.st.hp = 40.0
	cp.food = 10.0
	await wait_secs(0.5)
	await cheat(1.0, func(_d):
		cp.hp = 100.0
		cp.st.hp = 100.0
		cp.food = 100.0)
	check(sp.hp < 45.0 and sp.food < 15.0, "no se cura ni se alimenta solo (%.0f, %.0f)" % [sp.hp, sp.food])
	await wait_secs(2.0)
	var hp := sp.hp
	await cheat(3.0, func(_d):
		cp.hp = 100.0
		cp.st.hp = 100.0)
	check(sp.hp <= hp + 4.0 and cp.hp == cp.hp, "insistiendo, tampoco (%.0f)" % sp.hp)
	w.combat.hit_player(cid, 25.0, Vector2(sp.px + 1.0, sp.pz))
	var after := sp.hp
	await cheat(1.0, func(_d):
		cp.hp = 100.0
		cp.st.hp = 100.0)
	check(after < hp and sp.hp <= after + 1.5, "modo dios: el golpe cuenta en el anfitrión (%.0f -> %.0f)" % [hp, sp.hp])
	cp.died.disconnect(cli._on_died)      # el modificado no avisa de su muerte
	for i in 8:
		w.combat.hit_player(cid, 80.0, Vector2(sp.px + 1.0, sp.pz))
		await cheat(0.2, func(_d):
			cp.hp = 100.0
			cp.st.hp = 100.0)
	await cheat(0.5, func(_d):
		cp.hp = 100.0
		cp.st.hp = 100.0)
	check(sp.hp <= 0.0, "matado es matado aunque diga que no")
	cw.combat.ask("srv_swing", [0.0, false])
	w.give(cid, "bayas", 1, true)
	cw.ask("srv_consume", ["bayas"])
	await wait_secs(0.4)
	check(count(cid, "bayas") >= 1, "y un muerto no puede pedir nada")
	cp.action = ""
	cp.died.connect(cli._on_died)
	cli._on_died()         # solo al morir de verdad (y soltar el saco) vuelve a la vida
	check(await wait_until(func(): return sp.hp == 100.0, 5.0), "luego reaparece")
	await wait_secs(1.0)

func _requests() -> void:
	print("-- peticiones falsas")
	await move_to(find_clear(Vector2(12, 12)))
	hold(cid, "")
	await wait_secs(2.0)
	var me := Vector2(sp.px, sp.pz)
	var tile := Vector2i(floori(me.x) + 2, floori(me.y))
	cw.eco.ask("srv_debug", ["kit"])
	cw.eco.ask("srv_debug", ["speed", 5.0])
	cw.ask("srv_join", ["Otro", "#ffffff", {"name": "Otro", "inv": {"s": [{"id": "lingote_hierro", "n": 999}]}}])
	cw.eco.ask("srv_craft", ["no_existe", 3])
	cw.eco.ask("srv_slot", ["move", -1, 4000])
	cw.eco.ask("srv_box", [tile.x, tile.y, "box", 0, "inv", 0])
	cw.ask("srv_place", ["cofre", tile.x, tile.y])
	cw.ask("srv_consume", ["bayas"])
	cw.building.rpc_id(1, "srv_place", "muro", "madera", Vector3i(tile.x, 0, tile.y), 0)
	cw.villages.rpc_id(1, "srv_buy", Vector3i(1, 2, 3), "tronco", 999999)
	cw.villages.rpc_id(1, "srv_finish", Vector3i(1, 2, 3), 1)
	cw.factions.rpc_id(1, "srv_loot", "no_existe")
	cw.mounts.rpc_id(1, "srv_bags", 999, false, 0)
	cw.boats.rpc_id(1, "srv_cargo", 1, false, 99999)
	cw.rest.rpc_id(1, "srv_died", Vector2(NAN, INF))
	cw.combat.rpc_id(1, "srv_swing", NAN, true)
	cw.combat.rpc_id(1, "srv_shoot", INF)
	cw.rpc_id(1, "srv_set_radius", 10.0)
	cw.mapa.rpc_id(1, "srv_mark", 0, NAN, 0.0, 0)
	await wait_secs(1.0)
	var got := 0
	for sl in w.inv[cid]["s"]:
		if sl != null:
			got += 1
	check(got == 0 and w.inv[cid]["res"].is_empty(), "ningún objeto sale de la nada")
	check(w.names[cid] == "Cliente" and w.eco.gather_mult == 1.0 and w.radius == 62500.0, "ni cambia de nombre, ni ayudas de prueba, ni radio")
	check(w.get_bld(tile).is_empty() and srv.players.get_child_count() == 2, "ni coloca sin tener, ni aparece dos veces")
	cli.ui.toggle_debug()
	check(not cli.ui.debug_panel.visible, "el panel F3 no se abre para un invitado")
	w.give(cid, "cofre", 40, true)
	await wait_secs(0.3)
	var far := Vector2i(floori(me.x) + 40, floori(me.y))
	cw.ask("srv_place", ["cofre", far.x, far.y])
	await wait_secs(0.3)
	check(w.get_bld(far).is_empty(), "fuera de alcance no")
	var n0: float = w.guard._buckets[cid][0]
	for i in 400:
		cw.mapa.rpc_id(1, "srv_mark", 0, float(i), 0.0, 0)
	await wait_secs(1.0)
	var marks: int = w.mapa.entry("Cliente")["marks"].size()
	check(marks < 120, "una ráfaga de peticiones se corta (%d de 400; quedaban %.0f)" % [marks, n0])

## Un personaje retocado al entrar: se recorta a las reglas.
func _forged_join() -> void:
	print("-- personaje retocado")
	var other := make_main("Cli2")
	await process_frame
	var slots: Array = [{"id": "tronco", "n": 1000000}, {"id": "hacha_piedra", "n": 50, "d": 999999}, {"id": 7, "n": 1}, "basura"]
	for i in 100:
		slots.append({"id": "piedra", "n": 5})
	other.join({"name": "Cliente", "color": "ffffff", "inv": {"s": slots, "bag": "no_existe", "res": {"tronco": 1000000000}}}, "127.0.0.1:%d" % PORT)
	check(await wait_until(func(): return other.playing, 10.0), "entra")
	var id: int = other.multiplayer.get_unique_id()
	check(w.names[id] != "Cliente", "con un nombre distinto del que ya está (%s)" % w.names[id])
	var inv: Dictionary = w.inv[id]
	check(inv["s"].size() == Inv.capacity(inv) and int(inv["s"][0]["n"]) == Economy.stack_of("tronco"), "huecos y pilas dentro de las reglas")
	check(int(inv["s"][1]["n"]) == 1 and int(inv["s"][1]["d"]) == Economy.max_dur("hacha_piedra") and inv["s"][2] == null, "durabilidad y formas también")
	check(int(inv["res"].get("tronco", 0)) <= Economy.stack_of("tronco") * 4, "la reserva no es un saco sin fondo")
	other._stop_net()
