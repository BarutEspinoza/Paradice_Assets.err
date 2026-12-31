# © 2026 Byleem Codex.
# Sonido de la etapa 9: que los sonidos de los jefes, el Gran Faro y los logros existen y no están mudos ni
# recortados, que cada cosa que pasa toca el suyo (con el anfitrión y con el cliente), que la música de cada jefe
# empieza al luchar, cambia con la fase y para al acabar, y que la del final suena en la fiesta.
#   godot --headless --path . -s tests/test_audio_etapa9.gd
extends SceneTree

const PORT := 17909
const SEED := 1234
const IDS := ["bosque", "montana", "cuevas", "nieve", "pantano", "mar"]
const FARO := ["pieza_faro", "faro_primera_piedra", "faro_entrega", "faro_cimientos", "faro_fuste", "faro_reinos",
	"faro_encendido", "faro_fiesta", "faro_cohete", "logro"]

var fails := 0
var s: Node
var srv: Node
var cli: Node
var w: World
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
	for id in efectos() + musicas():
		if not s.existe(id) or not (k["EFECTOS"].has(id) or k["MUSICA"].has(id) or k["BUCLES"].has(id)):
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
	var total := efectos().size() + musicas().size()
	check(faltan.is_empty(), "los %d sonidos nuevos están y cargan %s" % [total, faltan])
	check(mudos.is_empty(), "ninguno mudo %s" % [mudos])
	check(rotos.is_empty(), "ninguno recortado %s" % [rotos])
	check(bytes > 0 and bytes < 16 * 1024 * 1024, "pesan %.1f MB (menos de 16)" % (bytes / 1048576.0))
	var huellas := {}
	for id in efectos() + musicas():
		huellas[hash(FileAccess.get_file_as_bytes("res://audio/" + s._meta[id][0]))] = true
	check(huellas.size() == total, "todos distintos entre sí")

func ataques(id: String) -> Array:
	return load("res://scripts/goals/jefes/jefes.gd").info(id)["ataques"].keys()

func efectos() -> Array:
	var res: Array = FARO.duplicate()
	for id in IDS:
		for k in ["voz", "fase", "caida"] + ataques(id):
			res.append("jefe_%s_%s" % [id, k])
	return res

func musicas() -> Array:
	var res: Array = ["musica_final"]
	for id in IDS:
		for f in [1, 2, 3]:
			res.append("musica_jefe_%s_%d" % [id, f])
	return res

func _initialize() -> void:
	SaveStore.root = "user://pruebas_audio9_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	archivos()
	srv = make_main("Srv")
	await process_frame
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Audio9")
	await wait(0.3)
	w = srv.world
	w.air.frozen = true
	w.factions.frozen = true
	w.caravans.auto = false
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false
	w.npcs.frozen = true
	w.raids.frozen = true
	w.alarm.frozen = true
	w.bosses.frozen = true
	w.project.frozen = true
	w.achievements.frozen = true
	w.clock.zero = w.game_time - 3.0 * Clock.DAY_S / 24.0      # media mañana
	cli = make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await hasta(func(): return cli.playing and cli.local_player != null, 20.0), "entra un cliente")

	print("== escucha el anfitrión")
	await todo(srv)
	print("== escucha el cliente")
	w.project.state = {}
	w.project._share()
	srv.set_process(false)
	await wait(1.0)
	check(s._main == cli, "escucha el cliente")
	await todo(cli)
	srv.set_process(true)

	print("test_audio_etapa9: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	for m in [cli, srv]:
		m._stop_net()
		m.queue_free()
	await wait(0.2)
	quit(1 if fails > 0 else 0)

func todo(m: Node) -> void:
	oidos.clear()
	for id in IDS:
		await jefe(m, id)
	await combate_de_verdad(m)
	await faro(m)
	await logro(m)
	var sin_oir: Array = efectos().filter(func(i): return not oidos.has(i))
	check(sin_oir.is_empty(), "cada sonido nuevo tiene quien lo dispare %s" % [sin_oir])

func cura() -> void:
	for p in [srv, cli]:
		var lp: Player = p.local_player
		lp.st.hp = 100.0
		lp.hp = 100.0
		lp.food = 100.0

func ir(at: Vector2) -> void:
	for p in [srv, cli]:
		p.local_player.teleport(at.x, at.y)
	cura()
	await wait(0.6)

## Los dos junto a la guarida, con el jefe a la vista y en reposo.
func llegar(m: Node, id: String) -> Node:
	w.bosses.states.erase(id)
	if w.bosses.live.has(id):
		w.bosses._drop_node(id)
	w.bosses._share()
	await ir(w.bosses.where(id) + Vector2(3.0, 3.0))
	check(await hasta(func(): return w.bosses.live.has(id) and m.world.bosses.live.has(id) \
		and s._jefes.has(id), 6.0), "%s a la vista" % id)
	return w.bosses.live.get(id)

func pon(b: Node, estado: String, cambios: Dictionary = {}) -> void:
	for k in cambios:
		b.set(k, cambios[k])
	b.set_state(estado)

func suena_musica(id: String, secs: float = 8.0) -> void:
	var ok: bool = await hasta(func(): return s.musica_id == id, secs)
	check(ok, "suena %s %s" % [id, "" if ok else "(%s)" % s.musica_id])

func jefe(m: Node, id: String) -> void:
	var b: Node = await llegar(m, id)
	var p := "jefe_%s_" % id
	await wait(0.3)
	check(s.combate_jefe == "" and not s.musica_id.begins_with("musica_jefe_"), "en reposo no hay voz ni música de jefe")
	await suena("despierta", [p + "voz"], func(): pon(b, "lucha"))
	await suena_musica("musica_jefe_%s_1" % id)
	var fase := 1
	for a in ataques(id):
		await suena("avisa " + a, [p + "voz"], func(): pon(b, "aviso", {"attack": a, "warn_s": 1.0}))
		await suena("golpea " + a, [p + a], func(): pon(b, "golpe"))
		check(veces(p + a) == 1, "una sola vez")
		pon(b, "lucha")
		await wait(0.2)
		if fase < 3:
			fase += 1
			await suena("cambia a fase %d" % fase, [p + "fase"], func(): pon(b, "cambio", {"phase": fase}))
			await suena_musica("musica_jefe_%s_%d" % [id, fase])
			pon(b, "lucha")
			await wait(0.2)
	await suena("cae", [p + "caida"], func(): pon(b, "calma" if id == "bosque" else "muerto"))
	check(await hasta(func(): return not s.musica_id.begins_with("musica_jefe_"), 6.0), "al acabar para la música: %s" % s.musica_id)
	await wait(0.3)
	check(veces(p + "caida") == 1, "la caída suena una vez")

## Sin forzar estados: el jefe despierta, avisa y golpea solo; al vencerlo suena la pieza, y al alejarse calla.
func combate_de_verdad(m: Node) -> void:
	var id := "montana"
	await llegar(m, id)
	limpia()
	w.bosses.frozen = false
	var ok: bool = await hasta(func():
		cura()
		return veces("jefe_montana_voz") > 0 and veces("jefe_montana_punetazo") > 0, 10.0)
	check(ok, "combate real: voz y golpe %s" % ["" if ok else str(s.historial)])
	await suena_musica("musica_jefe_montana_1")
	w.bosses.frozen = true
	await ir(w.bosses.where(id) + Vector2(60.0, 0.0))
	check(await hasta(func(): return not s.musica_id.begins_with("musica_jefe_"), 6.0), "lejos de la arena calla")
	await ir(w.bosses.where(id) + Vector2(3.0, 3.0))
	await suena_musica("musica_jefe_montana_1", 12.0)
	var b: Node = w.bosses.live[id]
	b.fighters = {w.bosses.pname(m.local_player.peer_id): true}
	await suena("vencido: la pieza", ["jefe_montana_caida", "pieza_faro"], func(): w.bosses.fall(b, false))
	await ir(w.bosses.where(id) + Vector2(60.0, 0.0))

func obra(fase: int, dado: Dictionary, lit: bool = false) -> void:
	w.project.state["phase"] = fase
	w.project.state["given"] = dado
	w.project.state["lit"] = lit
	w.project._share()

func faro(m: Node) -> void:
	print("faro")
	var lp: Player = srv.local_player
	await wait(2.5)     # pasado el asiento
	await suena("primera piedra", ["faro_primera_piedra"], func():
		w.project.state = {"pos": Vector3i(floori(lp.px), 0, floori(lp.pz)), "founder": "Anfitrion", "phase": 0,
			"given": {}, "work": 0.0, "donors": {}, "lit": false}
		w.project._share())
	await suena("entregar material", ["faro_entrega"], func(): obra(0, {"tronco": 10}))
	await suena("terminan los cimientos", ["faro_cimientos"], func(): obra(1, {}))
	await suena("termina el fuste", ["faro_fuste"], func(): obra(2, {}))
	await suena("termina el salón", ["faro_reinos"], func(): obra(3, {}))
	await suena("se enciende y hay fiesta", ["faro_encendido", "faro_fiesta", "faro_cohete"], func():
		obra(4, {}, true)
		w._bc_node(w.project, "cl_party", []), 6.0)
	await suena_musica("musica_final")
	for p in [srv, cli]:
		p.world.project._party_t = 0.0
	check(await hasta(func(): return s.musica_id != "musica_final", 8.0), "acabada la fiesta calla: %s" % s.musica_id)

func logro(m: Node) -> void:
	var a: String = Logros.data[0]["id"]
	m.world.achievements.mine.erase(a)
	await suena("logro", ["logro"], func(): w._to_node(w.achievements, m.local_player.peer_id, "cl_unlock", [a, 1]))
