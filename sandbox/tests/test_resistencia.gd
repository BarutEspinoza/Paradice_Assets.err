# © 2026 Byleem Codex.
# Resistencia corta (menos de 3 min): la misma partida de tools/soak.gd, comprimida y con umbrales.
#   godot --headless --path . -s tests/test_resistencia.gd
extends "res://tools/soak.gd"

var fails := 0

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func _read_args() -> void:
	port = 17960
	minutes = 110.0 / 60.0
	sample_s = 35.0
	sleep_every = 60.0        # la primera a los 30 s
	travel_every = 70.0       # a los 42 s
	rejoin_s = 75.0           # a los 60 s
	voyage_every = 140.0      # a los 49 s
	super._read_args()

func _nodes_now() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))

## La cama se usa desde hasta 3,5 m: quien se acuesta así sigue en la cama.
func _bed_reach() -> void:
	held = true
	await wait_secs(2.0)
	clear_enemies()
	var m: Node = mains[1]
	var w := sw()
	w.game_time += fposmod(22.0 - w.hora, 24.0) * Clock.DAY_S / 24.0
	supply(m, "cama", 1)
	await wait_secs(0.5)
	var p: Player = m.local_player
	var base := Vector2i(floori(p.px), floori(p.pz))
	var bed: Variant = null
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var t := base + Vector2i(dx, dz)
			var d := Vector2(t.x + 0.5 - p.px, t.y + 0.5 - p.pz).length()
			if bed == null and d > 2.4 and d < 3.3 and m.world.can_place("cama", t) == "":
				bed = t
	check(bed != null, "hay sitio para una cama a unos 3 m")
	if bed != null:
		m.world.ask("srv_place", ["cama", bed.x, bed.y])
		await wait_until(func(): return m.world.get_bld(bed).get("type", "") == "cama", 3.0)
		clear_enemies()
		m.world.rest.ask("srv_use_bed", [bed])
		await wait_secs(1.5)
		check(w.rest.sleepers.has(pid(m)), "acostado desde 3 m, sigue en la cama")
	held = false

func _run() -> void:
	var nodes0 := _nodes_now()
	var t_all := Time.get_ticks_msec()
	if not await setup():
		check(false, "anfitrión y 3 invitados dentro")
		quit(1)
		return
	check(sw().guard.enabled, "la revisión antitrampas va encendida")
	await drive(minutes * 60.0)
	var sum := {}
	for s in samples:
		for k in s:
			if k.begins_with("d_"):
				sum[k] = int(sum.get(k, 0)) + int(s[k])
	check(samples.size() >= 3, "hay muestras (%d)" % samples.size())
	for k in ["d_terreno", "d_inventario", "d_sacos", "d_npc"]:
		check(int(sum.get(k, 1)) == 0, "sin diferencias anfitrión/invitado en %s (%d)" % [k, sum.get(k, -1)])
	var soft := 0          # lo que puede pillar un mensaje todavía en camino
	for k in ["d_suelo", "d_posicion", "d_vida", "d_reloj", "d_enemigos", "d_animales"]:
		soft += int(sum.get(k, 0))
	check(soft <= 2, "sin desincronización en suelo, posiciones, vida, reloj y bichos (%d)" % soft)
	check(counters["correcciones"] == 0, "el anfitrión no corrige a quien juega limpio (%d)" % counters["correcciones"])
	check(counters["talas"] > 0 and counters["bloques"] > 0 and counters["golpes"] > 0, "han recogido, construido y peleado")
	check(counters["noches"] >= 1 and counters["traslados"] >= 4 and counters["reentradas"] >= 1 and counters["viajes"] >= 1,
		"han dormido, viajado, navegado y reentrado (%s)" % counters)
	var last: Dictionary = samples.back()
	check(last["huerfanos"] == 0, "sin nodos huérfanos (%d)" % last["huerfanos"])
	# umbrales holgados: 4 equipos en un proceso, sin GPU y con la máquina compartida
	check(last["mem_mb"] < 2000.0, "memoria de los 4 juntos %.0f MB (menos de 2000)" % last["mem_mb"])
	check(samples.all(func(s): return s["fis_p99"] < 16.6), "paso de física p99 por debajo de 16,6 ms")
	check(samples.all(func(s): return s["red_kBs_cliente"] < 50.0), "red por debajo de 50 kB/s por invitado")
	check(samples.slice(1).all(func(s): return s["host_p50"] < 50.0), "simulación del anfitrión p50 por debajo de 50 ms")
	await _bed_reach()
	await shutdown()
	mains.clear()
	await wait_secs(0.5)
	var left := _nodes_now() - nodes0
	check(left < 60, "al cerrar las 4 partidas no quedan nodos sueltos (%d de más)" % left)
	print("TIEMPO %.0f s" % ((Time.get_ticks_msec() - t_all) / 1000.0))
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	quit(1 if fails > 0 else 0)
