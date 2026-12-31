# © 2026 Byleem Codex.
# Nado, ataques en marcha, comer, beber y heridas (sin cabeza):
#   godot --headless --path . -s tests/test_movimientos.gd
extends SceneTree

var fails := 0
var p: Player
var w: World

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func until(cond: Callable, secs: float = 3.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await physics_frame
	return cond.call()

func rest(x: float = 0.5, z: float = 3.5) -> void:
	p.injected_dir = Vector2.ZERO
	p.injected.clear()
	p.sprint_lock = false
	p.walk_toggle = false
	p.hp = 100.0
	p.st.hp = 100.0
	p.stamina = 100.0
	p.exhausted = false
	p.action = ""
	p.teleport(x, z)
	await until(func(): return p.st.grounded)
	await frames(3)

## Orilla: casilla de agua profunda con tierra hacia -x en linea recta. Devuelve [x_profunda, z, casillas_hasta_tierra].
func find_shore(wg: WorldGen) -> Array:
	for r in range(30, 600):
		for k in 240:
			var tx := int(r * cos(k * TAU / 240.0))
			var tz := int(r * sin(k * TAU / 240.0))
			if not wg.deep_water(tx + 0.5, tz + 0.5):
				continue
			for d in range(1, 7):
				if not wg.tile_is_water(tx - d + 0.5, tz + 0.5):
					if wg.level(tx - d, tz) <= 1 and wg.level(tx - d - 1, tz) <= 1:
						return [tx + 0.5, tz + 0.5, d]
					break
	return []

## Agua con un escalon de un nivel hacia -x: [x, z] dentro del agua.
func find_bank(wg: WorldGen) -> Array:
	var probe := Movement.State.new()
	for r in range(30, 800):
		for k in 240:
			var tx := int(r * cos(k * TAU / 240.0))
			var tz := int(r * sin(k * TAU / 240.0))
			if wg.tile_is_water(tx + 0.5, tz + 0.5) and not wg.tile_is_water(tx - 0.5, tz + 0.5) and wg.level(tx - 1, tz) == 1:
				Movement.place(wg, probe, tx + 0.35, tz + 0.5)
				if not Movement.ledge_ahead(wg, probe, Vector2(-1, 0)).is_empty():
					return [tx + 0.6, tz + 0.5]
	return []

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 62500.0, "Prueba", Color.RED)
	w = main.world
	w.cam_yaw = 0.0
	await process_frame
	p = main.local_player
	await until(func(): return w.chunks.size() >= 20, 20.0)

	# ---- atacar en marcha
	for mode in ["walk", "run"]:
		await rest()
		p.walk_toggle = mode == "walk"
		p.injected_dir = Vector2(1, 0)
		await until(func(): return p.anim == ("walk" if mode == "walk" else "run"))
		await frames(10)
		var x0 := p.px
		p.request_attack()
		check(p.anim.begins_with(mode + "_attack_"), "%s: ataque en marcha (%s)" % [mode, p.anim])
		await frames(15)
		check(p.px - x0 > 0.3 and p.moving, "%s: sigue avanzando mientras ataca (%.2f m)" % [mode, p.px - x0])
		var first := p.anim.right(1)
		p.request_attack()
		check(await until(func(): return p.anim.begins_with(mode + "_attack_") and p.anim.right(1) != first), "%s: combo con la otra parte (%s)" % [mode, p.anim])
		var seq := p.anim_seq
		check(await until(func(): return p.action == ""), "%s: termina el ataque" % mode)
		check(p.anim == mode and p.anim_seq != seq, "%s: vuelve a la marcha" % mode)
		var want := p._end_phase(mode + "_attack_" + ("2" if first == "1" else "1"))
		check(is_equal_approx(p.anim_start, want), "%s: en la fase de piernas indicada (%.2f)" % [mode, p.anim_start])
	# parar y arrancar a mitad de golpe
	await rest()
	p.request_attack()
	await frames(8)
	check(p.anim == "attack_slash1", "parado: tajo normal")
	p.injected_dir = Vector2(1, 0)
	await frames(3)
	check(p.anim == "run_attack_1" and p.anim_start > 0.0, "al arrancar pasa a ataque en carrera sin reiniciar")
	p.injected_dir = Vector2.ZERO
	await frames(3)
	check(p.anim == "attack_slash1", "al pararse vuelve al tajo parado")
	var x1 := p.px
	await frames(6)
	check(absf(p.px - x1) < 0.02, "parado no se desliza")

	# ---- agua
	var shore := find_shore(w.wg)
	check(not shore.is_empty(), "hay una orilla con agua profunda")
	if not shore.is_empty():
		await rest(shore[0], shore[1])
		check(p.swimming and p.anim == "swim_idle", "en agua profunda flota (%s)" % p.anim)
		p.request_attack()
		check(p.action == "" and not p.request_eat() and not p.request_drink(), "nadando no se ataca, come ni bebe")
		p.injected["saltar"] = true
		await frames(10)
		check(p.st.grounded and p.py < 0.3, "nadando no se salta")
		p.injected.clear()
		var s0 := p.stamina
		p.injected_dir = Vector2(-1, 0)
		check(await until(func(): return p.anim == "swim"), "nada")
		var a := p.px
		await frames(10)
		var speed := (a - p.px) * Engine.physics_ticks_per_second / 10.0
		check(speed > 0.3 and speed <= Player.SWIM_SPEED + 0.1, "mas lento nadando (%.2f m/s)" % speed)
		check(p.stamina < s0, "nadar gasta aguante (%.0f)" % p.stamina)
		check(await until(func(): return not p.swimming and p.anim != "swim", 6.0), "en la orilla deja de nadar y vadea")
		check(await until(func(): return p.st.grounded and not w.wg.tile_is_water(p.px, p.pz) and p.action == "", 8.0),
			"sale a tierra caminando (alt %.2f)" % p.py)
		p.injected_dir = Vector2.ZERO
		await frames(20)
		var ph: Array = p.info["anims"]["swim"]["waterline_px"]
		check(ph.size() == int(p.info["anims"]["swim"]["frames"]), "linea de flotacion por fotograma")
		var full := CharLayers.compose(p.info, CharLayers.encode({"main_hand": "sword"}), "swim")
		var none := CharLayers.compose(p.info, CharLayers.encode({}), "swim")
		check(full.get_data() == none.get_data(), "nadando no se dibuja el arma")
		# beber en la orilla
		p.stamina = 20.0
		p.facing = PI / 2.0
		check(p.water_in_reach() != Vector2.ZERO and p.request_drink(), "junto al agua se puede beber")
		check(await until(func(): return p.stamina > 45.0), "beber recupera aguante (%.0f)" % p.stamina)

	# salir del agua a un terreno un nivel mas alto: se trepa solo
	var bank := find_bank(w.wg)
	check(not bank.is_empty(), "hay una orilla con escalon")
	if not bank.is_empty():
		await rest(bank[0], bank[1])
		p.injected_dir = Vector2(-1, 0)
		check(await until(func(): return p.action == "climb_ledge", 6.0), "trepa desde el agua")
		check(await until(func(): return p.action == "" and p.py > 0.6, 4.0), "acaba en tierra firme (alt %.2f)" % p.py)

	# ---- comer
	await rest()
	p.hp = 60.0
	p.food = 40.0
	main._eat()
	check(p.action == "", "sin bayas no se come")
	w.give(1, "bayas", 2, true)
	main._eat()
	check(p.anim == "eat", "comer: animacion")
	await frames(10)
	check(p.food <= 40.0 and Inv.count(w.my_inv, "bayas") == 2, "no alimenta antes del bocado")
	check(await until(func(): return p.food > 44.0), "alimenta en el fotograma de consumo (%.0f)" % p.food)
	check(Inv.count(w.my_inv, "bayas") == 1, "gasta una baya")

	# ---- heridas
	await rest()
	p.facing = 0.0
	var z0 := p.pz
	p.take_damage(15.0, Vector2(p.px, p.pz + 2.0))
	check(p.anim == "hurt_front", "golpe de frente: hurt_front")
	await frames(12)
	check(z0 - p.pz > 0.2 and z0 - p.pz < 1.0, "retroceso pequeño (%.2f m)" % (z0 - p.pz))
	p.request_attack()
	check(p.anim == "attack_slash1", "herido se puede atacar")
	await rest()
	p.facing = 0.0
	p.request_attack()
	p.take_damage(15.0, Vector2(p.px, p.pz - 2.0))
	check(p.anim == "hurt_back" and p.action == "hurt_back", "golpe por la espalda: hurt_back, corta el ataque")
	await rest()
	p.request_attack()
	p.take_damage(3.0, Vector2(p.px, p.pz + 2.0))
	check(p.anim == "attack_slash1" and p.hp == 97.0, "un golpe leve no interrumpe")
	await rest()
	p.injected_dir = Vector2(1, 0)
	await frames(20)
	var x2 := p.px
	p.take_damage(3.0)
	check(p.anim == "hurt_light", "golpe leve: hurt_light")
	await frames(30)
	check(p.px - x2 > 1.0 and p.anim == "run", "hurt_light no bloquea el movimiento")
	await rest()
	p.take_damage(80.0)
	check(await until(func(): return p.anim == "idle_hurt"), "con poca vida: idle_hurt")
	p.sprint_lock = true
	p.injected_dir = Vector2(1, 0)
	await frames(20)
	var x3 := p.px
	await frames(30)
	var limp := (p.px - x3) * Engine.physics_ticks_per_second / 30.0
	check(p.anim == "walk_hurt" and limp <= Player.LIMP_SPEED + 0.1, "cojea y no corre (%.2f m/s)" % limp)
	p.request_attack()
	check(p.anim.begins_with("walk_attack_"), "cojeando tambien se ataca")

	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	await frames(3)
	quit(fails)
