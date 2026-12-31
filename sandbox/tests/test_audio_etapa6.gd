# © 2026 Byleem Codex.
# Sonido de la etapa 6: que los sonidos nuevos existen y no están mudos ni recortados, que cada cosa que pasa en
# el juego (alarma, órdenes, portón, golpes, roturas, bandidos, perro, trampas, asalto, milicia, expedición) toca
# el suyo, también en el cliente, y que la música de asalto pasa por sus tres fases.
#   godot --headless --path . -s tests/test_audio_etapa6.gd
extends SceneTree

const PORT := 17860
const SEED := 2024
const EFECTOS6 := ["campana_alarma", "campana_fin", "grito_alarma", "grito_milicia", "orden_reunir", "orden_mantener",
	"orden_replegar", "orden_atacar", "porton_abrir", "porton_cerrar", "porton_tranca", "golpe_porton", "golpe_puerta",
	"golpe_empalizada", "golpe_fuerte", "porton_rompe", "madera_rompe", "empalizada_rompe", "reparar_pieza",
	"bandido_alerta", "bandido_aviso", "bandido_ataque", "bandido_herido", "bandido_muerte", "bandido_rendido",
	"jefa_grito", "cuerno_asalto", "cuerno_retirada", "aviso_asalto", "explorador_huye", "saqueo", "botin_recuperado",
	"celebracion", "derrota", "perro_ladra", "perro_grune", "trampa_lazo", "trampa_cepo", "estacas_pincha",
	"armar_equipo", "alistar", "marcha_salida", "expedicion_llega"]
const MUSICA6 := ["musica_asalto_aviso", "musica_asalto_combate", "musica_asalto_fin"]

var fails := 0
var s: Node
var srv: Node
var cli: Node
var w: World
var c := Vector2i.ZERO
var oidos: Dictionary = {}

func check(ok: bool, msg: String) -> void:
	print("  ok   " if ok else "  FALLO ", msg)
	if not ok:
		fails += 1

func hasta(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
	return cond.call()

func wait(secs: float) -> void:
	await hasta(func(): return false, secs)

func make_main(nm: String) -> Node:
	var m: Node = load("res://main.tscn").instantiate()
	m.name = nm
	m.show_menu = false
	m.render_enabled = false
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + nm))
	root.add_child(m)
	return m

func find_flat() -> Vector2i:
	var wg := w.wg
	for r in range(80, 3000, 7):
		for k in 90:
			var t := Vector2i(int(r * cos(k * TAU / 90.0)), int(r * sin(k * TAU / 90.0)))
			var lv := wg.level(t.x, t.y)
			var ok := lv < 1000
			for dx in range(-14, 15):
				for dz in range(-14, 15):
					var q := t + Vector2i(dx, dz)
					if ok and (wg.level(q.x, q.y) != lv or wg.is_water_tile(q.x, q.y, lv) or not w.villages.of(Vector2(q)).is_empty()):
						ok = false
			if ok:
				return t
	return Vector2i(60, 60)

func at(dx: float, dz: float) -> Vector2:
	return Vector2(c.x + 0.5 + dx, c.y + 0.5 + dz)

func piece(dx: int, dz: int, id: String) -> Vector3i:
	var data := Building.block_data(id, Building.mat_of(id, "madera"), 0)
	for i in Building.height_of(data):
		var b := data.duplicate()
		if i > 0:
			b["top"] = i
		w._bc_blk(Vector3i(c.x + dx, i, c.y + dz), b)
	return Vector3i(c.x + dx, 0, c.y + dz)

func build(dx: int, dz: int, type: String, items: Dictionary = {}) -> Vector2i:
	var t := c + Vector2i(dx, dz)
	var b := {"type": type, "level": 1, "owner": 1, "owner_name": "Anfitrion", "stock": 0.0, "items": items.duplicate(), "buf": {}}
	w._d(w.chunk_of(t), true)["bld"][t] = b
	w._bc("cl_bld", [t.x, t.y, b])
	return t

func person(job: String, dx: float, dz: float, extra: Dictionary = {}) -> NPC:
	var f := {"nombre": "%s%d" % [job, w.npcs.list.size()], "oficio": job, "rasgos": [], "nivel": 2,
		"equipo": {"herramienta": {"id": "espada_hierro"}}}
	f.merge(extra, true)
	return w.npcs.crear(f, at(dx, dz))

func limpia() -> void:
	s.historial.clear()
	s.callar()

func veces(id: String) -> int:
	return s.historial.count(id)

## El evento `hace` debe tocar cada uno de `ids`.
func suena(que: String, ids: Array, hace: Callable, secs: float = 2.0) -> void:
	limpia()
	hace.call()
	var ok: bool = await hasta(func(): return ids.all(func(i): return veces(i) > 0), secs)
	for i in ids:
		if veces(i) > 0:
			oidos[i] = true
	check(ok, "%s -> %s %s" % [que, ids, "" if ok else str(s.historial)])

# ------------------------------------------------------------------ los archivos
func muestras(st: AudioStream) -> PackedFloat32Array:
	var res := PackedFloat32Array()
	if st is AudioStreamWAV:
		var d: PackedByteArray = st.data
		for i in range(0, d.size() - 1, 2):
			res.append(d.decode_s16(i) / 32768.0)
	else:
		var p: AudioStreamPlayback = st.instantiate_playback()
		p.start()
		var total := int(st.get_length() * AudioServer.get_mix_rate())
		while res.size() < total * 2:
			var bloque: PackedVector2Array = p.mix_audio(1.0, 4096)
			if bloque.is_empty():
				break
			for v in bloque:
				res.append(v.x)
				res.append(v.y)
	return res

func archivos() -> void:
	var k: Dictionary = s.get_script().get_script_constant_map()
	var faltan: Array = []
	var mudos: Array = []
	var rotos: Array = []
	var bytes := 0
	for id in EFECTOS6 + MUSICA6:
		if not s.existe(id) or not (k["EFECTOS"].has(id) or k["MUSICA"].has(id)):
			faltan.append(id)
			continue
		for i in s._meta[id].size():
			bytes += FileAccess.get_file_as_bytes("res://audio/" + s._meta[id][i]).size()
			var st: AudioStream = s.stream(id, i)
			if st == null or st.get_length() < 0.2:
				faltan.append(id + " #%d" % i)
				continue
			var m := muestras(st)
			var pico := 0.0
			var suma := 0.0
			var tope := 0
			for v in m:
				pico = maxf(pico, absf(v))
				suma += v * v
				tope += int(absf(v) >= 0.999)
			if pico < 0.05 or sqrt(suma / maxi(m.size(), 1)) < 0.004:
				mudos.append("%s #%d pico %.3f" % [id, i, pico])
			if tope > 2:
				rotos.append("%s #%d (%d)" % [id, i, tope])
	var total := EFECTOS6.size() + MUSICA6.size()
	check(faltan.is_empty(), "los %d sonidos nuevos están y cargan %s" % [total, faltan])
	check(mudos.is_empty(), "ninguno mudo %s" % [mudos])
	check(rotos.is_empty(), "ninguno recortado %s" % [rotos])
	check(bytes > 0 and bytes < 12 * 1024 * 1024, "pesan %.1f MB (menos de 12)" % (bytes / 1048576.0))

func _initialize() -> void:
	SaveStore.root = "user://pruebas_audio6_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	archivos()
	srv = make_main("Srv")
	await process_frame
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Audio6")
	await wait(0.3)
	w = srv.world
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false
	w.npcs.frozen = true
	w.squads.frozen = true
	w.raids.frozen = true
	w.alarm.frozen = true
	w.sky.forced_state = "despejado"
	c = find_flat()
	cli = make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await hasta(func(): return cli.playing and cli.local_player != null, 20.0), "entra un cliente")
	srv.local_player.teleport(c.x + 0.5, c.y + 3.5)
	cli.local_player.teleport(c.x + 1.5, c.y + 3.5)
	for dx in range(-14, 15):
		for dz in range(-14, 15):
			var q := c + Vector2i(dx, dz)
			for m in [srv, cli]:
				m.world._d(m.world.chunk_of(q), true)["rm"][q] = w.game_time
	w.building.homes["Anfitrion"] = Vector3i(c.x, 0, c.y)
	await wait(1.0)

	await alarma_y_ordenes()
	await piezas()
	await bandidos()
	await perro_y_trampas()
	await asalto_y_musica()
	await milicia_y_expedicion()
	await en_el_cliente()

	var sin_oir: Array = EFECTOS6.filter(func(i): return not oidos.has(i))
	check(sin_oir.is_empty(), "cada sonido nuevo tiene quien lo dispare %s" % [sin_oir])
	print("test_audio_etapa6: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	for m in [cli, srv]:
		m._stop_net()
		m.queue_free()
	await wait(0.2)
	quit(1 if fails > 0 else 0)

func alarma_y_ordenes() -> void:
	print("alarma, órdenes y armería")
	build(6, 0, "cofre", {"lanza_piedra": 1})
	var guardia := person("guardia", 4, 2, {"equipo": {}})
	await suena("tocar la campana", ["campana_alarma", "grito_alarma", "armar_equipo"], func(): w.alarm.ring(at(0, 0)))
	await hasta(func(): return veces("campana_alarma") == 2, 2.0)
	check(veces("campana_alarma") == 2, "la campana suena en anfitrión y cliente (%d)" % veces("campana_alarma"))
	for orden in ["reunir", "mantener", "replegar"]:
		await suena("orden " + orden, ["orden_" + orden], func(): w.alarm.srv_order(orden))
	await suena("fin de la alarma", ["campana_fin"], func(): w.alarm.end())
	w.npcs._remove(guardia)

func piezas() -> void:
	print("portón, golpes, roturas y reparación")
	var porton := piece(0, 6, "porton")
	var puerta := piece(3, 6, "puerta")
	var cerca := piece(-3, 6, "empalizada")
	await wait(0.3)
	var abrir := func(abierto: bool):
		var b := w.building.get_block(porton).duplicate()
		b["o"] = abierto
		w._bc_blk(porton, b)
	await suena("abrir el portón", ["porton_abrir"], abrir.bind(true))
	await suena("cerrarlo", ["porton_cerrar", "porton_tranca"], abrir.bind(false))
	await suena("golpe en el portón", ["golpe_porton"], func(): w.defense.damage(porton, 15.0))
	await suena("golpe de la jefa", ["golpe_fuerte"], func(): w.defense.damage(porton, 30.0))
	await suena("golpe en la puerta", ["golpe_puerta"], func(): w.defense.damage(puerta, 15.0))
	await suena("golpe en la empalizada", ["golpe_empalizada"], func(): w.defense.damage(cerca, 15.0))
	await suena("reparar", ["reparar_pieza"], func(): w.defense.restore(porton))
	for e in [[porton, "porton_rompe", 290.0], [puerta, "madera_rompe", 130.0], [cerca, "empalizada_rompe", 180.0]]:
		w.defense.damage(e[0], e[2])
		await suena("se rompe", [e[1]], func(): w.defense.damage(e[0], 25.0))
		check(veces("construir_quitar") == 0, "sin el ruido de desmontar %s" % [s.historial])

func bandido(kind: String, pos: Vector2) -> Enemy:
	var e: Enemy = w.enemies.spawn(kind, pos)
	e.set_state("idle")
	w.enemies._net_dirty = true
	return e

func estado(e: Enemy, nuevo: String) -> void:
	e.set_state(nuevo)
	w.enemies._net_dirty = true

func bandidos() -> void:
	print("bandidos")
	var e := bandido("bandido", at(-4, 1))
	var jefa := bandido("jefa", at(-5, 1))
	await wait(0.6)
	for paso in [["chase", "bandido_alerta"], ["windup", "bandido_aviso"], ["attack", "bandido_ataque"],
			["hurt", "bandido_herido"], ["surrender", "bandido_rendido"], ["dead", "bandido_muerte"]]:
		await suena("bandido en " + paso[0], [paso[1]], estado.bind(e, paso[0]))
		await wait(0.2)
	await suena("la jefa se lanza", ["jefa_grito"], estado.bind(jefa, "chase"))
	for x in [e, jefa]:
		w.enemies.remove(x.id)
	await wait(0.3)

func perro_y_trampas() -> void:
	print("perro y trampas")
	w.npcs.spawn_pet("dog", at(0, 8))
	var e := bandido("bandido", at(0, 14))
	await suena("el perro huele y ladra", ["perro_grune", "perro_ladra"], func():
		for i in 4:
			w.alarm.step(0.5))
	w.alarm.end()
	for id in w.npcs.pets.keys():
		w.npcs.pets[id].queue_free()
		w.npcs.pets.erase(id)
	var x := 2
	for t in [["cepo", "trampa_cepo"], ["trampa_lazo", "trampa_lazo"], ["estacas", "estacas_pincha"]]:
		e.st.x = at(x, 9).x
		e.st.z = at(x, 9).y
		piece(x, 10, t[0])
		await wait(0.3)
		await suena("pisar " + t[0], [t[1]], func():
			e.st.z = at(x, 10).y
			w.defense.tick(0.1), 1.0)
		e.hp = e.max_hp
		e.st.z = at(x, 13).y
		w.defense.tick(5.0)
		x += 2
	w.enemies.remove(e.id)
	w.alarm.end()
	await wait(0.3)

func pieza_musical(id: String) -> bool:
	return await hasta(func(): return s.musica_id == id, 4.0)

func quitar_asaltantes() -> void:
	for id in w.enemies.list.keys():
		w.enemies.remove(id)

func asalto_y_musica() -> void:
	print("asalto: aviso, explorador, ataque, saqueo, retirada y música en tres fases")
	var r: Asalto = w.raids
	var cofre := build(-6, 0, "cofre", {"tronco": 100})
	s._fin_hasta = s.reloj      # el final de las alarmas de antes ya sonó
	await hasta(func(): return s.fase_asalto == "", 3.0)
	await suena("aviso del asalto", ["aviso_asalto"], func(): r.warn())
	var explorador: Enemy = r.scout
	check(explorador != null, "hay explorador")
	if explorador != null:
		await suena("espantar al explorador", ["explorador_huye"], func():
			explorador.hits += 1
			r._scout_step(0.1))
	await wait(0.3)
	check(s.fase_asalto == "", "antes del asalto no hay música de asalto")
	await suena("empieza el asalto", ["cuerno_asalto"], func(): r.start(3, at(0, 34)))
	check(s.fase_asalto == "llegada" and await pieza_musical("musica_asalto_aviso"), "llegada: %s %s" % [s.fase_asalto, s.musica_id])
	var porton := piece(0, 6, "porton")
	await wait(0.3)
	w.defense.damage(porton, 15.0)
	check(await pieza_musical("musica_asalto_combate") and s.fase_asalto == "combate", "al primer golpe, combate: %s" % s.musica_id)
	await wait(0.3)
	await suena("saqueo del cofre", ["saqueo"], func(): r._steal(r.raiders.values()[0], cofre))
	await suena("se retiran", ["cuerno_retirada"], func(): r._retreat("Se van."))
	check(await pieza_musical("musica_asalto_fin") and s.fase_asalto == "fin", "retirada: %s" % s.musica_id)
	r.loot = {"tronco": 3}
	await suena("se llevan botín", ["derrota"], func():
		quitar_asaltantes()
		r._finish())
	check(s.fase_asalto == "fin" and s.musica_id == "musica_asalto_fin", "el final suena entero")
	await suena("recuperar lo robado", ["botin_recuperado"], func():
		var b := w.get_bld(r.chest)
		b["items"] = {}
		r._tidy_camp())
	s._fin_hasta = s.reloj
	check(await hasta(func(): return s.fase_asalto == "" and not s.musica_id.begins_with("musica_asalto"), 8.0),
		"después, se acaba la música de asalto: %s" % s.musica_id)
	r.start(3, at(0, 34))
	await wait(0.3)
	check(s.fase_asalto == "llegada", "otro asalto vuelve a empezar por la llegada")
	await suena("rechazado sin pérdidas", ["celebracion"], func():
		quitar_asaltantes()
		r._finish())
	check(await hasta(func(): return s.fase_asalto == "fin", 2.0), "rematada: fase %s" % s.fase_asalto)
	s._fin_hasta = s.reloj
	await wait(0.3)

func milicia_y_expedicion() -> void:
	print("milicia y expedición")
	var mi: Militia = w.militia
	var expe := mi.expedition
	build(-8, 2, "cuartel")
	var armero := build(-8, 4, "armero")
	srv.local_player.teleport(c.x - 6.5, c.y + 3.5)
	cli.local_player.teleport(c.x - 5.5, c.y + 3.5)
	await wait(0.5)
	var n := person("lenador", -6, 2)
	await suena("alistar", ["alistar"], func(): mi.enlist(n.npc_id))
	await suena("equipar a la tropa", ["armar_equipo"], func(): mi.srv_equip(true))
	check(w.get_bld(armero).get("type", "") == "armero", "con su armero")
	n.ficha["entrenado"] = 0.0
	await wait(0.3)
	await suena("la milicia entra en combate", ["grito_milicia"], func(): w.npcs._estado(n, "pelear"))
	w.npcs._estado(n, "ocio")
	await suena("orden de atacar", ["orden_atacar"], func(): mi.order("atacar", at(-6, 2)))
	mi.order("disolver", at(-6, 2))
	var from := at(-6, 3)
	var campos := expe.targets(from).filter(func(t): return t["kind"] == "campamento")
	check(not campos.is_empty(), "hay un campamento a tiro")
	if campos.is_empty():
		return
	await suena("sale la expedición", ["marcha_salida"], func(): expe.start([n.npc_id], campos[0]["id"], "Anfitrion", from))
	expe.step(float(expe.state["t"]) + 0.1)
	await suena("retirada en combate", ["cuerno_retirada"], func(): expe.retreat())
	await suena("vuelve a casa", ["expedicion_llega"], func(): expe.step(float(expe.state["t"]) + 0.1))

## Sin el anfitrión escuchando: el cliente solo, con lo que le llega por la red.
func en_el_cliente() -> void:
	print("en el cliente")
	srv.set_process(false)
	srv.local_player.teleport(c.x + 0.5, c.y + 3.5)
	cli.local_player.teleport(c.x + 1.5, c.y + 3.5)
	await wait(1.2)
	check(s._main == cli, "escucha el cliente")
	var porton := piece(1, 5, "porton")
	var e := bandido("bandido", at(-2, 3))
	await wait(1.0)
	await suena("golpe (cliente)", ["golpe_porton"], func(): w.defense.damage(porton, 15.0))
	await suena("bandido (cliente)", ["bandido_aviso"], estado.bind(e, "windup"))
	await suena("anfitrión avisa (cliente)", ["perro_ladra"], func(): w.alarm.suena("perro_ladra", at(0, 3)))
	w.enemies.remove(e.id)
	await wait(0.3)
	s.callar()
	limpia()
	w.raids.start(3, at(0, 34))
	check(await hasta(func(): return veces("cuerno_asalto") == 1 and s.fase_asalto == "llegada", 3.0),
		"el cliente oye llegar el asalto: %s %s" % [s.fase_asalto, s.historial])
	w.raids._retreat("Se van.")
	check(await hasta(func(): return veces("cuerno_retirada") == 1 and s.fase_asalto == "fin", 3.0),
		"y retirarse: %s" % s.fase_asalto)
	check(await pieza_musical("musica_asalto_fin"), "con su música: %s" % s.musica_id)
	quitar_asaltantes()
	srv.set_process(true)
