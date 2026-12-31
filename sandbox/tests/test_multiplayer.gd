# © 2026 Byleem Codex.
# Servidor + clientes ENet en localhost dentro de un mismo proceso (cada Main usa su propia API multijugador):
#   godot --headless --path . -s tests/test_multiplayer.gd
extends SceneTree

const PORT := 17777
var fails := 0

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
	World.new_gen = 2
	_run()

func _run() -> void:
	var srv := make_main("Srv")
	var c1 := make_main("Cli1")
	var c2 := make_main("Cli2")
	await process_frame
	var sw: World = srv.world
	SaveStore.root = "user://pruebas_lan_%d" % Time.get_ticks_usec()
	srv.host_game(PORT, 99, 62500.0, "Anfitrion", Color.RED, "Prueba LAN")
	await wait_secs(0.3)
	c1.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	c2.join_game("127.0.0.1", PORT, "Observador", Color.GREEN)
	check(await wait_until(func(): return c1.playing and c2.playing, 10.0), "los clientes reciben la semilla y entran")
	check(await wait_until(func(): return srv.players.get_child_count() == 3 and c1.players.get_child_count() == 3 and c2.players.get_child_count() == 3, 10.0),
		"3 jugadores visibles en cada peer (servidor %d, cliente1 %d, cliente2 %d)" % [srv.players.get_child_count(), c1.players.get_child_count(), c2.players.get_child_count()])
	check(c1.world.seed_value == 99 and c2.world.seed_value == 99, "la semilla del servidor llega a los clientes")
	check(c1.local_player != null and c1.local_player.peer_id != 1, "el cliente tiene su jugador con id propio")
	var cid: int = c1.local_player.peer_id
	# los datos de terreno son locales pero identicos
	check(sw.wg.gen_chunk(3, 4) == c1.world.wg.gen_chunk(3, 4), "terreno generado localmente identico en servidor y cliente")
	# arbol cercano
	var tree := {}
	for r in range(6, 150):
		for k in 360:
			var a := k * PI / 180.0
			var pr := sw.wg.prop_at(int(r * cos(a)), int(r * sin(a)))
			if not pr.is_empty() and pr["kind"] == "tree":
				tree = pr
				break
		if not tree.is_empty():
			break
	var t: Vector2i = tree["t"]
	sw.hit_cooldown = 0.05
	c1.local_player.teleport(t.x + 0.5, t.y + 2.0)
	var sp: Player = srv.players.get_node(str(cid))
	check(await wait_until(func(): return absf(sp.px - (t.x + 0.5)) < 1.0 and absf(sp.pz - (t.y + 2.0)) < 1.0, 5.0), "la posicion del cliente se replica al servidor")
	var o2: Player = c2.players.get_node(str(cid))
	check(await wait_until(func(): return absf(o2.px - (t.x + 0.5)) < 1.0, 5.0), "y al otro cliente")
	var n := 0
	while not sw.is_removed(t) and n < 30:
		c1.world.ask("srv_harvest", [t.x, t.y])
		await wait_secs(0.12)
		n += 1
	check(sw.is_removed(t), "el servidor registra el arbol talado tras %d golpes" % n)
	check(await wait_until(func(): return c2.world.is_removed(t) and c1.world.is_removed(t), 5.0), "el otro cliente y el propio ven el diff")
	check(await wait_until(func(): return not sw.drops.is_empty() and c2.world.drops.size() == sw.drops.size(), 5.0), "los objetos tirados se ven en los otros pares")
	var t1 := Time.get_ticks_msec()
	while not sw.drops.is_empty() and Time.get_ticks_msec() - t1 < 10000:
		var dd: Dictionary = sw.drops.values()[0]
		c1.local_player.teleport(dd["x"], dd["z"])
		await wait_secs(0.4)
	check(await wait_until(func(): return c2.world.drops.is_empty(), 5.0), "al recogerlos desaparecen en todos")
	check(Inv.count(sw.inv[cid], "tronco") >= 4, "troncos en el inventario del servidor (%d)" % Inv.count(sw.inv[cid], "tronco"))
	check(await wait_until(func(): return Inv.count(c1.world.my_inv, "tronco") >= 4, 5.0), "el cliente recibe su inventario")
	# fuera de alcance: no debe poder recoger
	var far_tree := {}
	for r in range(40, 200):
		var pr2 := sw.wg.prop_at(r, 3)
		if not pr2.is_empty() and pr2["kind"] == "tree" and pr2["t"] != t:
			far_tree = pr2
			break
	if not far_tree.is_empty():
		for i in 10:
			c1.world.ask("srv_harvest", [far_tree["t"].x, far_tree["t"].y])
			await wait_secs(0.1)
		check(not sw.is_removed(far_tree["t"]), "el servidor rechaza recoger fuera de alcance")
	# construir
	for item in ["mesa_trabajo", "aserradero"]:
		sw.give(cid, item, 1, true)
	var pp := Vector2(sp.px, sp.pz)
	var free := []
	for dx in range(-4, 5):
		for dz in range(-4, 5):
			var tt := Vector2i(floori(pp.x) + dx, floori(pp.y) + dz)
			if sw.can_place("mesa_trabajo", tt) == "" and Vector2(tt.x + 0.5, tt.y + 0.5).distance_to(pp) < 4.0:
				free.append(tt)
	check(free.size() >= 2, "hay casillas libres para construir")
	var bt: Vector2i = free[0]
	c1.world.ask("srv_place", ["mesa_trabajo", bt.x, bt.y])
	check(await wait_until(func(): return not sw.get_bld(bt).is_empty(), 5.0), "el servidor registra el banco de trabajo")
	check(await wait_until(func(): return c2.world.get_bld(bt).get("type", "") == "mesa_trabajo" and c1.world.get_bld(bt).get("type", "") == "mesa_trabajo", 5.0), "los clientes ven el edificio")
	var st: Vector2i = free[free.size() - 1]
	if st == bt:
		st = free[1]
	c1.world.ask("srv_place", ["aserradero", st.x, st.y])
	check(await wait_until(func(): return not sw.get_bld(st).is_empty(), 5.0), "coloca el aserradero")
	sw.animals.assign(sw.animals.spawn("buey", Vector2(st.x + 0.5, st.y + 1.5), false, true), st)
	sw.get_bld(st)["feed"] = {"forraje": 20}
	sw.eco.produce(60.0)
	check(await wait_until(func(): return float(sw.get_bld(st).get("stock", 0.0)) > 1.0, 12.0), "el aserradero produce solo (stock %.1f)" % float(sw.get_bld(st).get("stock", 0.0)))
	var wood0 := Inv.count(sw.inv[cid], "tronco")
	c1.world.ask("srv_interact", [st.x, st.y])
	check(await wait_until(func(): return Inv.count(sw.inv[cid], "tronco") > wood0, 5.0), "recoger produccion")
	for k in sw.upgrade_cost(sw.get_bld(st)):
		sw.give(cid, k, sw.upgrade_cost(sw.get_bld(st))[k], true)
	c1.world.ask("srv_upgrade", [st.x, st.y])
	check(await wait_until(func(): return sw.get_bld(st).get("level", 1) == 2 and c2.world.get_bld(st).get("level", 1) == 2, 5.0), "mejora a nivel 2 visible en todos")
	# cliente tardio recibe los diffs en cl_init
	var c3 := make_main("Cli3")
	await process_frame
	c3.join_game("127.0.0.1", PORT, "Tardio", Color.YELLOW)
	check(await wait_until(func(): return c3.playing, 10.0), "cliente tardio entra")
	check(await wait_until(func(): return c3.players.has_node(str(cid)), 5.0), "el tardio ve al cliente")
	check(c3.world.is_removed(t) and c3.world.get_bld(bt).get("type", "") == "mesa_trabajo" and c3.world.get_bld(st).get("level", 1) == 2, "el cliente tardio recibe todos los diffs de chunk")
	# los chunks se cargan localmente alrededor del jugador y el edificio aparece en su chunk
	c1.local_player.teleport(bt.x + 0.5, bt.y + 2.0)
	check(await wait_until(func(): return c1.world.chunks.has(c1.world.chunk_of(bt)) and c1.world.chunks[c1.world.chunk_of(bt)]["blds"].has(bt), 15.0), "el edificio se instancia en el chunk del cliente")
	# equipo y animacion replicados
	var me: Player = c1.local_player
	me.equip("main_hand", "spear")
	me.equip("off_hand", "shield_tower")
	me.equip("head", "wizard")
	var want := me.loadout
	check(await wait_until(func(): return o2.loadout == want and sp.loadout == want, 5.0), "el equipo del cliente se ve en servidor y otro cliente")
	check(await wait_until(func(): return o2.actor.loadout == want, 2.0), "el otro cliente compone el mismo equipo")
	me.injected["bloquear"] = true
	check(await wait_until(func(): return o2.anim == "block" and o2.actor.anim == "block", 5.0), "el bloqueo se replica")
	me.injected.clear()
	await wait_secs(0.4)
	var seq := o2.anim_seq
	me.request_attack()
	check(await wait_until(func(): return o2.anim == "attack_slash1" and o2.anim_seq != seq, 5.0), "el ataque se replica")
	check(await wait_until(func(): return (c3.players.get_node(str(cid)) as Player).loadout == want, 5.0), "el cliente tardio recibe el equipo")
	# estados nuevos: ataque en marcha, comer y heridas
	await wait_secs(0.8)
	me.teleport(0.5, 3.5)
	await wait_secs(0.5)
	me.injected_dir = Vector2(1, 0)
	await wait_secs(0.4)
	me.request_attack()
	check(await wait_until(func(): return "_attack_" in o2.anim and o2.actor.anim == o2.anim, 5.0), "el ataque en marcha se replica")
	me.injected_dir = Vector2.ZERO
	await wait_secs(0.8)
	sw.give(cid, "bayas", 2, true)
	me.food = 50.0
	await wait_secs(0.3)
	me.hp = 50.0
	me.request_eat()
	check(await wait_until(func(): return o2.anim == "eat", 3.0), "comer se replica")
	check(await wait_until(func(): return Inv.count(sw.inv[cid], "bayas") == 1 and me.food > 53.0 and sp.food > 53.0, 5.0), "el servidor gasta la baya y alimenta al cliente")
	await wait_secs(0.8)
	sp.rpc_id(cid, "net_damage", 12.0, sp.px, sp.pz + 2.0)
	check(await wait_until(func(): return o2.anim in ["hurt_front", "hurt_back"], 3.0), "daño enviado por el servidor, visible en otros pares")
	# radio de prueba global
	sw.ask("srv_set_radius", [300.0])
	check(await wait_until(func(): return int(c1.world.radius) == 300 and int(c2.world.radius) == 300, 5.0), "radio de prueba propagado")
	srv.save_game()
	var saved := SaveStore.load_world("Prueba LAN")
	check(saved.get("players", {}).has("Cliente") and saved["players"]["Cliente"].get("loadout", "") == want, "guardado con los datos del cliente")
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	for m in [c3, c2, c1, srv]:
		m._stop_net()
		m.queue_free()
	for i in 5:
		await process_frame
	quit(fails)
