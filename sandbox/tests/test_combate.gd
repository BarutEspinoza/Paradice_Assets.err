# © 2026 Byleem Codex.
# Combate: rodar, escudo, bloqueo, guardia rota, armadura, daño por arma, arco y anfitrión + cliente.
#   godot --headless --path . -s tests/test_combate.gd
extends SceneTree

const PORT := 17791
var fails := 0

## Muñeco de pruebas: lo que un enemigo tiene que ofrecer para recibir golpes.
class Dummy extends Node:
	var pos := Vector2.ZERO
	var hits: Array = []     # [daño, atacante]
	func _init() -> void:
		add_to_group(CombatNet.TARGETS)
	func combat_pos() -> Vector2:
		return pos
	func combat_radius() -> float:
		return 0.3
	func take_hit(dmg: float, who: int, _from: Vector2) -> void:
		hits.append([dmg, who])

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func near(a: float, b: float) -> bool:
	return absf(a - b) < 0.01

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

func rules() -> void:
	var arm := func(set_name: Array) -> Array:
		var a: Array = [null, null, null, null, null]
		for i in set_name.size():
			a[i] = {"id": set_name[i], "n": 1}
		return a
	check(near(Combat.armor_fraction(arm.call(["gorro_cuero", "peto_cuero", "piernas_cuero"])), 0.22), "armadura de cuero completa: 22 %")
	check(near(Combat.armor_fraction(arm.call(["casco_bronce", "peto_bronce", "grebas_bronce"])), 0.38), "armadura de bronce completa: 38 %")
	check(near(Combat.armor_fraction(arm.call(["casco_hierro", "peto_hierro", "grebas_hierro"])), 0.53), "armadura de hierro completa: 53 %")
	check(near(Combat.block_fraction("escudo_madera", ""), 0.5) and near(Combat.block_fraction("escudo_hierro", ""), 0.75), "escudos: 50 % y 75 %")
	check(near(Combat.block_fraction("", "garrote"), 0.25) and near(Combat.block_fraction("", ""), 0.0), "sin escudo el arma quita 25 %; la mano, nada")
	check(near(Combat.final_damage(20.0, 0.5, 0.5), 5.0) and near(Combat.final_damage(2.0, 0.75, 0.53), 1.0), "daño final: menos escudo, menos armadura, mínimo 1")
	var want := {"": 5.0, "garrote": 9.0, "lanza_piedra": 16.0, "espada_bronce": 22.0, "espada_hierro": 30.0}
	for k in want:
		check(near(Combat.melee(k)["dano"], want[k]), "daño de %s = %d" % [k if k != "" else "la mano", want[k]])
	check(near(float(Economy.tool_of("arco")["dano"]), 14.0) and near(Combat.melee("lanza_piedra")["alcance"], 2.0), "arco 14 de daño; lanza 2 m de alcance")
	var piece: Array = arm.call(["gorro_cuero"])
	piece[0]["d"] = 1
	check(Combat.wear_piece(piece, 0) == "gorro_cuero" and piece[0] == null, "una pieza sin durabilidad se rompe")

func _run() -> void:
	rules()
	var srv := make_main("Srv")
	var cli := make_main("Cli")
	await process_frame
	SaveStore.root = "user://pruebas_combate_%d" % Time.get_ticks_usec()
	srv.host_game(PORT, 2024, 62500.0, "Anfitrion", Color.RED, "Combate")
	await wait_secs(0.3)
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await wait_until(func(): return cli.playing and srv.players.get_child_count() == 2 and cli.players.get_child_count() == 2, 10.0), "anfitrión y cliente dentro")
	var w: World = srv.world
	await wait_secs(1.0)
	await one(w, srv.local_player, srv, "anfitrión", 1)
	await one(w, cli.local_player, cli, "cliente", cli.local_player.peer_id)
	print("fallos: ", fails)
	srv._stop_net()
	cli._stop_net()
	quit(1 if fails > 0 else 0)

## Deja al jugador quieto, sano y con ese equipo (el inventario lo manda el servidor).
func equip(w: World, p: Player, id: int, held: String, shield: String, armor: Array = [], arrows: int = 0) -> void:
	var inv := Inv.norm(w.inv.get_or_add(id, {}))
	inv["s"].fill(null)
	inv["sel"] = 0
	inv["res"] = {}
	if held != "":
		inv["s"][0] = {"id": held, "n": 1, "d": 50}
	if arrows > 0:
		inv["s"][1] = {"id": "flechas", "n": arrows}
	var arm: Array = [null, null, null, null, null]
	for i in armor.size():
		arm[i] = {"id": armor[i], "n": 1}
	if shield != "":
		arm[4] = {"id": shield, "n": 1}
	inv["arm"] = arm
	w.send_inv(id)
	p.st.hp = 100.0
	p.hp = 100.0
	p.stamina = Player.STAMINA_MAX
	p.exhausted = false
	w.combat.fighter(id)["st"] = Player.STAMINA_MAX

func one(w: World, p: Player, m: Node, who: String, id: int) -> void:
	print("— ", who)
	var sp: Player = w.players_root.get_node(str(id))
	var front := func(d: float) -> Vector2:
		return Vector2(sp.px, sp.pz) + Vector2(sin(sp.facing), cos(sp.facing)) * d
	var back := func() -> Vector2:
		return Vector2(sp.px, sp.pz) - Vector2(sin(sp.facing), cos(sp.facing)) * 1.0

	# sin nada
	equip(w, p, id, "", "")
	await wait_secs(0.6)
	check(near(w.combat.hit_player(id, 20.0, front.call(1.0)), 20.0), "%s: sin protección recibe 20" % who)
	check(await wait_until(func(): return near(p.hp, 80.0), 3.0), "%s: su vida baja a 80 (%.0f)" % [who, p.hp])

	# rodar
	equip(w, p, id, "", "")
	await wait_secs(1.0)
	p.injected["rodar"] = true
	await wait_until(func(): return p.action == "roll", 1.0)
	p.injected["rodar"] = false
	check(await wait_until(func(): return float(w.combat.fighter(id)["roll_until"]) > 0.0 and w.combat._now() < float(w.combat.fighter(id)["roll_until"]), 0.25), "%s: el servidor abre la ventana al rodar" % who)
	check(w.combat.hit_player(id, 20.0, front.call(1.0)) == 0.0, "%s: rodar en los primeros 0,35 s no recibe daño" % who)
	await wait_secs(0.45)
	check(w.combat.hit_player(id, 20.0, front.call(1.0)) == 20.0, "%s: rodar tarde sí recibe daño" % who)
	await wait_secs(1.0)

	# armadura
	equip(w, p, id, "", "", ["casco_hierro", "peto_hierro", "grebas_hierro"])
	await wait_secs(0.5)
	check(near(w.combat.hit_player(id, 20.0, front.call(1.0)), 9.4), "%s: armadura de hierro deja 9,4 de 20" % who)
	var worn: Dictionary = Slots.armor_of(w.inv[id])[1]
	check(int(worn.get("d", 999)) == int(Combat.data["armadura"]["peto_hierro"]["durabilidad"]) - 1, "%s: el golpe desgasta la armadura" % who)
	await wait_secs(0.8)

	# bloqueo con escudo
	equip(w, p, id, "", "escudo_madera")
	p.injected["bloquear"] = true
	await wait_secs(0.8)
	check(sp.anim == "block", "%s: el servidor ve que bloquea (%s)" % [who, sp.anim])
	check(near(w.combat.hit_player(id, 20.0, front.call(1.0)), 10.0), "%s: escudo de madera deja 10 de 20" % who)
	check(await wait_until(func(): return p.stamina < 90.0, 2.0), "%s: cada golpe parado gasta aguante (%.0f)" % [who, p.stamina])
	check(near(w.combat.hit_player(id, 20.0, back.call()), 20.0), "%s: por la espalda no se bloquea" % who)
	await wait_secs(0.7)      # el golpe por la espalda interrumpe la guardia: se vuelve a levantar
	check(sp.anim == "block", "%s: vuelve a bloquear" % who)
	var breaks := 0
	for i in 8:
		if float(w.combat.fighter(id)["broken_until"]) > w.combat._now():
			break
		w.combat.hit_player(id, 4.0, front.call(1.0))
		breaks += 1
		await wait_secs(0.05)
	check(float(w.combat.fighter(id)["broken_until"]) > w.combat._now(), "%s: sin aguante se rompe la guardia (%d golpes)" % [who, breaks])
	check(await wait_until(func(): return p.action == "hurt_front" and p._stun_t > 0.0, 0.4), "%s: queda sin poder actuar" % who)
	check(near(w.combat.hit_player(id, 20.0, front.call(1.0)), 20.0), "%s: con la guardia rota el golpe entra entero" % who)
	p.injected["bloquear"] = false
	await wait_secs(1.0)
	check(p._stun_t <= 0.0, "%s: a los 0,6 s vuelve a actuar" % who)

	# golpe: el servidor pone el daño según lo que hay en su inventario
	var dummy := Dummy.new()
	w.add_child(dummy)
	for weapon in [["", 5.0], ["garrote", 9.0], ["espada_hierro", 30.0]]:
		equip(w, p, id, weapon[0], "")
		await wait_secs(0.7)
		dummy.hits.clear()
		dummy.pos = front.call(1.2)
		p.request_attack()
		check(await wait_until(func(): return not dummy.hits.is_empty(), 2.0) and near(dummy.hits[0][0], weapon[1]) and dummy.hits[0][1] == id,
			"%s: golpe con %s quita %d (%s)" % [who, weapon[0] if weapon[0] != "" else "la mano", weapon[1], dummy.hits])
	await wait_secs(0.7)
	check(int(w.inv[id]["s"][0]["d"]) == 49, "%s: el arma que acierta se desgasta" % who)
	dummy.hits.clear()
	dummy.pos = front.call(-1.2)
	p.request_attack()
	await wait_secs(0.7)
	check(dummy.hits.is_empty(), "%s: lo que está detrás no recibe el golpe" % who)

	# arco
	equip(w, p, id, "arco", "", [], 2)
	await wait_secs(0.7)
	dummy.hits.clear()
	dummy.pos = front.call(8.0)
	w.combat.ask("srv_shoot", [sp.facing])
	check(dummy.hits.is_empty() and Inv.count(w.inv[id], "flechas") == 2, "%s: no se dispara sin tensar" % who)
	p.request_attack()
	await wait_secs(0.3)
	check(dummy.hits.is_empty(), "%s: a los 0,3 s todavía tensa" % who)
	check(await wait_until(func(): return not dummy.hits.is_empty(), 2.0) and near(dummy.hits[0][0], 14.0), "%s: la flecha llega a 8 m y quita 14" % who)
	check(Inv.count(w.inv[id], "flechas") == 1, "%s: gasta una flecha" % who)
	await wait_secs(1.0)
	dummy.hits.clear()
	dummy.pos = front.call(13.0)
	p.request_attack()
	await wait_secs(1.5)
	check(dummy.hits.is_empty() and Inv.count(w.inv[id], "flechas") == 0, "%s: a 13 m no llega" % who)
	# un muro entre los dos para el golpe (a 1,5 m siempre cae en otra casilla)
	equip(w, p, id, "lanza_piedra", "")
	await wait_secs(0.7)
	var mid: Vector2 = front.call(1.5)
	var k := Vector3i(floori(mid.x), 0, floori(mid.y))
	var prev: Dictionary = w.building.get_block(k).duplicate()
	dummy.pos = front.call(2.2)
	dummy.hits.clear()
	w._bc_blk(k, {"p": "muro", "m": "madera", "r": 0})
	p.request_attack()
	await wait_secs(0.7)
	check(dummy.hits.is_empty(), "%s: un muro detiene el golpe" % who)
	w._bc_blk(k, prev)
	p.request_attack()
	check(await wait_until(func(): return not dummy.hits.is_empty(), 2.0), "%s: sin el muro el mismo golpe llega" % who)
	dummy.queue_free()
