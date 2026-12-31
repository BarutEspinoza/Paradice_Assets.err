# © 2026 Byleem Codex.
# Escalones y rampas, obstáculos, reaparición de recursos, objetos tirados, golpes por herramienta y Esc:
#   godot --headless --path . -s tests/test_fisica.gd
extends SceneTree

var fails := 0
var w: World
var p: Player
var main: Node

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func walk(dir: Vector2, n: int) -> void:
	p.injected_dir = dir
	await frames(n)
	p.injected_dir = Vector2.ZERO

func key(code: int) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		Input.parse_input_event(ev)
		await process_frame
		await process_frame

func find_prop(kind: String, skip: Array = [], from: int = 8) -> Dictionary:
	for r in range(from, 250):
		for k in 180:
			var t := Vector2i(int(r * cos(k * PI / 90.0)), int(r * sin(k * PI / 90.0)))
			var pr := w.prop_present(t)
			if not pr.is_empty() and pr["kind"] == kind and not t in skip:
				return pr
	return {}

## Cuenta rampas subidas andando en línea recta a la velocidad dada.
func ramps(speed: float) -> Vector2i:
	var total := 0
	var ok := 0
	var wg := w.wg
	var s := Movement.State.new()
	for k in 40000:
		var t := Vector2i(int(cos(k * 0.7) * (10.0 + k * 0.005)), int(sin(k * 0.7) * (10.0 + k * 0.005)))
		var lv := wg.level(t.x, t.y)
		var r := wg.ramp_at(t.x, t.y, lv)
		if r == WorldGen.NONE_RAMP:
			continue
		var d: Vector2i = WorldGen.DIRS[r]
		if wg.level(t.x - d.x, t.y - d.y) != lv or wg.ramp_at(t.x - d.x, t.y - d.y, lv) != WorldGen.NONE_RAMP:
			continue
		var c := Vector2(t.x + 0.5, t.y + 0.5)
		Movement.place(wg, s, c.x - d.x * 0.8, c.y - d.y * 0.8)
		if absf(s.y - lv) > 0.2:
			continue
		total += 1
		var i := 0
		while i < 40 and (Vector2(s.x, s.z) - c).dot(Vector2(d)) < 0.45:
			Movement.step(wg, s, Vector2(d), false, 1.0 / 60.0, speed)
			i += 1
		if i < 40:
			ok += 1
		if total >= 60:
			break
	return Vector2i(ok, total)

## Escalón de 'n' niveles desde una casilla plana: [posición de partida, dirección].
func find_ledge(n: int) -> Array:
	var wg := w.wg
	# los muros de 2 o más niveles solo existen en las montañas (acantilados): se buscan allí
	var org := Vector2i.ZERO
	if n > 1:
		for k in 20000:
			var o := Vector2i(Vector2.from_angle(k * 0.37) * (3000.0 + k))
			if wg.region_at(o.x, o.y) == WorldGen.R_MOUNTAIN and wg.in_cliff_zone(o.x, o.y):
				org = o
				break
	for x in range(org.x - 600, org.x + 600, 2):
		for z in range(org.y - 300, org.y + 300):
			var lv := wg.level(x, z)
			for dz in [-1, 1]:
				var up := wg.level(x, z + dz) - lv
				if lv < 1 or up != n or wg.level(x, z - dz) != lv:
					continue
				var clean := true
				if n > 1:     # pared recta con repisa ancha arriba (en los acantilados hay dientes de 1 casilla)
					for i in range(-1, 2):
						if wg.level(x + i, z) != lv or wg.level(x + i, z + dz) != lv + n or wg.level(x + i, z + 2 * dz) != lv + n:
							clean = false
				for j in range(-3, 4):
					for i in range(-2, 3):
						var q := Vector2i(x + i, z + j)
						var pr := w.prop_info(q)
						if wg.ramp_at(q.x, q.y, wg.level(q.x, q.y)) != WorldGen.NONE_RAMP or (not pr.is_empty() and w.prop_solid_r(pr) > 0.0):
							clean = false
				if clean and not wg.is_water_tile(x, z, lv):
					return [Vector2(x + 0.5, z + 0.5 - 0.1 * dz), Vector2(0, dz)]
	return []

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	SaveStore.root = "user://pruebas_fisica_%d" % Time.get_ticks_usec()
	main = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 62500.0, "Fisica", Color.RED)
	await frames(5)
	w = main.world
	p = main.local_player
	w.hit_cooldown = 0.0

	# ---- rampas y escalones
	for sp in [Movement.SPEED, Movement.RUN_SPEED]:
		var res := ramps(sp)
		check(res.y >= 20 and res.x >= res.y * 0.95, "rampas subidas andando a %.1f m/s: %d de %d" % [sp, res.x, res.y])
	var l1 := find_ledge(1)
	check(not l1.is_empty(), "hay un escalón de un nivel")
	p.teleport(l1[0].x, l1[0].y)
	await frames(30)
	var y0 := p.py
	await walk(l1[1], 90)
	await frames(60)
	check(p.py > y0 + 0.6, "andar contra un escalón lo sube solo (+%.2f m)" % (p.py - y0))
	var l2 := find_ledge(2)
	check(not l2.is_empty(), "hay un desnivel de dos niveles")
	if not l2.is_empty():
		p.teleport(l2[0].x, l2[0].y)
		await frames(30)
		y0 = p.py
		await walk(l2[1], 60)
		check(p.py < y0 + 0.5, "dos niveles no se suben andando")
		p.injected["saltar"] = true
		await walk(l2[1], 40)
		p.injected.clear()
		await frames(60)
		check(p.py > y0 + 1.6, "saltando contra ellos sí (+%.2f m)" % (p.py - y0))

	# ---- obstáculos
	for kind in ["tree", "rock", "bush"]:
		var pr := find_prop(kind)
		var c := World.prop_pos(pr)
		var r := w.prop_solid_r(pr)
		var s := Movement.State.new()
		var closest := INF
		for side in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
			Movement.place(w.wg, s, c.x + side.x * 1.6, c.y + side.y * 1.6)
			for i in 60:
				Movement.step(w.wg, s, -side, false, 1.0 / 60.0, Movement.RUN_SPEED, w.solids_near)
				closest = minf(closest, Vector2(s.x, s.z).distance_to(c))
		check(r > 0.0 and closest >= r + Movement.RAD - 0.02, "no se atraviesa: %s (%.2f m, radio %.2f)" % [kind, closest, r])
	var flower := find_prop("flower")
	check(not flower.is_empty() and w.prop_solid_r(flower) == 0.0, "las flores se pisan")

	# ---- construir (junto al inicio no hay recursos)
	p.teleport(0.5, 2.5)
	await frames(30)
	for item in ["cofre", "mesa_trabajo", "huerto"]:
		w.give(1, item, 1, true)
	check(w.can_place("cofre", Vector2i(0, 2)).contains("jugador"), "no se construye encima de un jugador")
	var at := Vector2i(2, 2)
	w.ask("srv_place", ["cofre", at.x, at.y])
	check(not w.get_bld(at).is_empty(), "cofre construido")
	await walk(Vector2(1, 0), 60)
	check(p.px < at.x + 0.5 - 0.45 - Movement.RAD + 0.03, "el cofre frena (x = %.2f)" % p.px)
	var crop := Vector2i(-3, 2)
	p.teleport(-1.0, 2.5)
	await frames(30)
	w.ask("srv_place", ["mesa_trabajo", -3, 0])
	w.ask("srv_place", ["huerto", crop.x, crop.y])
	check(not w.get_bld(crop).is_empty(), "huerto construido")
	await walk(Vector2(-1, 0), 60)
	check(p.px < crop.x + 0.2, "el huerto se pisa (x = %.2f)" % p.px)
	var rock := find_prop("rock", [], 30)
	check(w.can_place("huerto", rock["t"]) != "", "no se construye sobre una roca")

	# ---- reaparición: nunca dentro de una construcción ni pegado a ella
	# las rocas grandes y los árboles ya no reaparecen (ECONOMIA.md): se prueba con un arbusto
	var bush := find_prop("bush", [], 60)
	var t: Vector2i = bush["t"]
	p.teleport(t.x + 0.5, t.y + 2.0)
	await frames(10)
	w._d(w.chunk_of(t), true)["rm"][t] = -10000.0
	w._d(w.chunk_of(t), true)["bld"][t] = {"type": "huerto", "level": 1, "owner": 1, "stock": 0.0, "items": {}}
	p.teleport(t.x + 9.0, t.y + 9.0)
	await frames(10)
	w._tick_regrow()
	check(w.is_removed(t), "no reaparece sobre un cultivo")
	w._d(w.chunk_of(t))["bld"].erase(t)
	p.teleport(t.x + 0.5, t.y + 1.0)
	await frames(10)
	w._tick_regrow()
	check(w.is_removed(t), "no reaparece junto a un jugador")
	p.teleport(t.x + 9.0, t.y + 9.0)
	await frames(10)
	w._tick_regrow()
	check(not w.is_removed(t), "sin nada cerca sí reaparece")
	var big := find_prop("tree", [], 60)
	w._d(w.chunk_of(big["t"]), true)["rm"][big["t"]] = -10000.0
	p.teleport(big["t"].x + 9.0, big["t"].y + 9.0)
	await frames(10)
	w._tick_regrow()
	check(w.is_removed(big["t"]), "un árbol talado no reaparece")

	# ---- golpes según la herramienta y objetos en el suelo
	var used: Array = []
	for case in [["mano", "", 14], ["piedra", "hacha_piedra", 8]]:
		var tree := find_prop("tree", used)
		var tt: Vector2i = tree["t"]
		used.append(tt)
		p.teleport(tt.x + 0.5, tt.y + 2.6)
		await frames(10)
		w.inv[1] = {}
		if case[1] != "":
			Inv.add(w.inv[1], case[1], 1)
		w.drops.clear()
		var hits := 0
		while not w.is_removed(tt) and hits < 40:
			w.ask("srv_harvest", [tt.x, tt.y])
			hits += 1
		check(hits == case[2], "árbol con %s: %d golpes" % [case[0], hits])
	check(ceili(float(ToolTiers.HP) / ToolTiers.damage({}, "rock")) == 14 and ToolTiers.damage({}, "ore") == 0, "tabla de herramientas")
	for k in ToolTiers.HITS:
		for tier in ToolTiers.TIERS:
			var h: int = ToolTiers.HITS[k][tier]
			if h > 0 and ceili(float(ToolTiers.HP) / ceili(float(ToolTiers.HP) / h)) != h:
				check(false, "golpes inexactos %s %s" % [k, tier])
	check(Inv.count(w.inv[1], "tronco") == 0 and not w.drops.is_empty(), "la madera queda en el suelo, no en el inventario")
	p.teleport(100.5, 100.5)
	w.drops.clear()
	w.inv[1] = {}
	p.teleport(0.5, 3.5)
	await frames(30)
	var far_id := w.spawn_drop("tronco", 2, Vector2(3.0, 3.5))
	var near_id := w.spawn_drop("piedra", 3, Vector2(1.5, 3.5))
	await frames(60)
	check(w.drops.has(far_id) and not w.drops.has(near_id) and Inv.count(w.inv[1], "piedra") == 3, "se recoge solo lo cercano")
	w.game_time += World.DROP_TTL
	await frames(20)
	check(w.drops.is_empty() and Inv.count(w.inv[1], "tronco") == 0, "desaparece a los 5 minutos")

	# ---- aguante
	p.teleport(0.5, 3.5)
	p.stamina = 100.0
	await frames(30)
	p.sprint_lock = true
	await walk(Vector2(1, 0), 60)
	check(p.stamina < 95.0, "esprintar gasta aguante (%.0f)" % p.stamina)
	var s0 := p.stamina
	await frames(30)
	check(p.stamina <= s0 + 0.01, "no se recupera antes de 1 s")
	await frames(120)
	check(p.stamina > s0 + 5.0, "después se recupera (%.0f)" % p.stamina)
	p.spend(200.0)
	check(p.exhausted and p.stamina == 0.0, "a cero queda agotado")
	p.teleport(0.5, 3.5)
	await frames(20)
	p.spend(200.0)
	var x0 := p.px
	p.injected["rodar"] = true
	await walk(Vector2(1, 0), 30)
	p.injected.clear()
	p.sprint_lock = false
	check(p.anim != "roll" and p.px - x0 < Movement.SPEED * 0.5 * Player.TIRED_SPEED + 0.1, "agotado: ni esprinta ni rueda, y anda más lento (%.2f m)" % (p.px - x0))
	await frames(200)
	check(not p.exhausted, "se recupera del agotamiento")
	p.stamina = 100.0
	p.injected["rodar"] = true
	await frames(3)
	p.injected.clear()
	check(p.stamina <= 100.0 - Player.COST_ROLL + 0.5, "rodar cuesta aguante")

	# ---- Esc
	main.ui.close_all()
	await key(KEY_C)
	check(main.ui.any_open(), "C abre la estación cercana o fabricar")
	await key(KEY_ESCAPE)
	check(not main.ui.any_open() and not main.hud.pause_box.visible, "Esc cierra el panel")
	await key(KEY_ESCAPE)
	check(main.hud.pause_box.visible and not p.input_enabled, "Esc abre la pausa")
	await key(KEY_ESCAPE)
	check(not main.hud.pause_box.visible and p.input_enabled, "Esc la cierra")
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	await frames(3)
	quit(fails)
