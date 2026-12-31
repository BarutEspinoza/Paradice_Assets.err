# © 2026 Byleem Codex.
# Sonido y arte de la etapa 8: que los sonidos del cielo existen y no están mudos ni recortados, que cada cosa que
# le pasa a un globo o a un dirigible toca el suyo (con el anfitrión y con el cliente), que se oyen las dos músicas
# y que cada nave tiene su dibujo.
#   godot --headless --path . -s tests/test_audio_etapa8.gd
extends SceneTree

const PORT := 17891
const SEED := 1234
const AT := Vector2(40.5, 40.5)
const EFECTOS8 := ["quemador_encender", "quemador_llama", "quemador_apagado", "carbon_echar", "tela_inflar",
	"tela_desinflar", "tela_flamea", "tela_rasga", "tela_remendar", "cuerda_embarcar", "cuerda_bajar", "cuerda_cruje",
	"amarre_mastil", "amarre_soltar", "ancla_echar", "ancla_subir", "helices_arranca", "helices_para",
	"helices_pedaleo", "timon_vira", "casco_aire_cruje", "cesta_cruje", "gas_alarma", "gas_cargar", "gas_barril",
	"lastre_soltar", "toma_tierra", "golpe_tierra", "rayo_aire", "racha_tormenta", "piratas_cuerno",
	"piratas_flecha", "piratas_gritos", "piratas_huyen"]
const BUCLES8 := ["viento_altura_loop", "helices_loop"]
const MUSICA8 := ["musica_vuelo", "musica_tormenta_aire"]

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
	for id in EFECTOS8 + BUCLES8 + MUSICA8:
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
	var total := EFECTOS8.size() + BUCLES8.size() + MUSICA8.size()
	check(faltan.is_empty(), "los %d sonidos nuevos están y cargan %s" % [total, faltan])
	check(mudos.is_empty(), "ninguno mudo %s" % [mudos])
	check(rotos.is_empty(), "ninguno recortado %s" % [rotos])
	check(bytes > 0 and bytes < 12 * 1024 * 1024, "pesan %.1f MB (menos de 12)" % (bytes / 1048576.0))

func _initialize() -> void:
	SaveStore.root = "user://pruebas_audio8_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	archivos()
	dibujos()
	srv = make_main("Srv")
	await process_frame
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Audio8")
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
	w.clock.zero = w.game_time - 3.0 * Clock.DAY_S / 24.0      # media mañana
	cli = make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await hasta(func(): return cli.playing and cli.local_player != null, 20.0), "entra un cliente")
	cli.world.clock.zero = w.clock.zero

	print("== escucha el anfitrión")
	await cielo(srv)
	print("== escucha el cliente")
	srv.set_process(false)
	await wait(1.0)
	check(s._main == cli, "escucha el cliente")
	await cielo(cli)
	srv.set_process(true)

	print("test_audio_etapa8: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	for m in [cli, srv]:
		m._stop_net()
		m.queue_free()
	await wait(0.2)
	quit(1 if fails > 0 else 0)

func tiempo(estado: String) -> void:
	w.sky.forced_state = estado
	cli.world.sky.forced_state = estado

## Cambia la nave en el anfitrión y la reparte.
func pon(id: int, cambios: Dictionary) -> void:
	var c: Dictionary = w.air.list[id]
	for k in cambios:
		if cambios[k] == null:
			c.erase(k)
		else:
			c[k] = cambios[k]
	w.air.share()

func nave(kind: String, m: Node) -> int:
	var id := w.air.spawn(kind, AT)
	pon(id, {"moored": false, "pos": AT})
	check(await hasta(func(): return s._naves.has(id) and m.world.air.list.has(id), 4.0), "%s a la vista" % kind)
	await wait(0.3)
	return id

func cielo(m: Node) -> void:
	oidos.clear()
	tiempo("despejado")
	for p in [srv, cli]:
		p.local_player.teleport(AT.x + 1.0, AT.y)
	await wait(0.8)
	var yo: int = m.local_player.peer_id
	await globo(m, yo)
	await dirigible(m, yo)
	var sin_oir: Array = EFECTOS8.filter(func(i): return not oidos.has(i))
	check(sin_oir.is_empty(), "cada sonido nuevo tiene quien lo dispare %s" % [sin_oir])

func globo(m: Node, yo: int) -> void:
	print("globo")
	var id: int = await nave("globo_mediano", m)
	await suena("subir a la cesta", ["cuerda_embarcar"], func(): pon(id, {"aboard": [yo]}))
	await suena("echar carbón", ["carbon_echar"], func(): pon(id, {"fuel": 20.0}))
	await suena("despegar", ["tela_inflar", "quemador_encender", "quemador_llama"], func(): pon(id, {"h": 1.0, "vh": 0.05, "goal": 2}), 4.0)
	check(Aire.art(m.world.air.list[id]) != Globo.art("globo_mediano"), "se ve la llama del quemador")
	pon(id, {"vh": 0.0})
	await suena("en el aire la tela y la cesta se oyen", ["tela_flamea", "cesta_cruje"], func(): s._naves[id]["esperas"].clear(), 4.0)	# son de vez en cuando: que toque ya
	check(await hasta(func(): return s.ambiente_actual("altura") == "viento_altura_loop", 3.0), "viento en altura")
	check(await hasta(func(): return s.musica_id == "musica_vuelo", 30.0), "con música de vuelo: %s" % s.musica_id)
	await suena("racha de tormenta", ["racha_tormenta"], func(): tiempo("tormenta"), 6.0)
	check(await hasta(func(): return s.musica_id == "musica_tormenta_aire", 30.0), "con música de tormenta: %s" % s.musica_id)
	await suena("la tormenta rasga", ["tela_rasga"], func(): pon(id, {"tela": 94.0}))
	await suena("cae un rayo", ["rayo_aire"], func(): pon(id, {"tela": 69.0}))
	tiempo("despejado")
	await suena("remendar", ["tela_remendar"], func(): pon(id, {"tela": 100.0}))
	await suena("soltar lastre", ["lastre_soltar"], func(): pon(id, {"lastre": 2}))
	await suena("llegan los piratas", ["piratas_cuerno", "piratas_gritos"], func(): pon(id, {"pir": {"fin": 9999999, "alt": 1}}), 4.0)
	await suena("sus flechas", ["piratas_flecha"], func(): pon(id, {"tela": 95.0}))
	await suena("se quedan atrás", ["piratas_huyen"], func(): pon(id, {"pir": null}))
	await suena("sin carbón", ["quemador_apagado"], func(): pon(id, {"fuel": 0.0}))
	await suena("tomar tierra", ["toma_tierra", "tela_desinflar"], func(): pon(id, {"h": 0.0, "goal": 0}))
	check(await hasta(func(): return s.ambiente_actual("altura") == "", 6.0), "en tierra ya no sopla")
	pon(id, {"h": 1.0})
	await wait(0.5)
	await suena("mal aterrizaje", ["golpe_tierra"], func(): pon(id, {"h": 0.0, "tela": 80.0}))
	await suena("amarrar", ["amarre_mastil", "cuerda_cruje"], func(): pon(id, {"moored": true}), 4.0)
	await suena("soltar amarras", ["amarre_soltar"], func(): pon(id, {"moored": false}))
	await suena("bajar", ["cuerda_bajar"], func(): pon(id, {"aboard": []}))
	w.air.list.erase(id)
	w.air.share()
	await wait(0.5)

func dirigible(m: Node, yo: int) -> void:
	print("dirigible")
	var id: int = await nave("dirigible_mediano", m)
	await suena("cargar gas", ["gas_cargar"], func(): pon(id, {"fuel": 200.0}))
	await suena("llenar un barril", ["gas_barril"], func(): w.air.msg(yo, "Las burbujas del pantano llenan el barril."))
	await suena("embarca la tripulación", ["cuerda_embarcar"], func(): pon(id, {"npc_n": 3, "aboard": [yo]}))
	await suena("en marcha", ["helices_arranca", "helices_pedaleo", "casco_aire_cruje"],
		func(): pon(id, {"marcha": true, "h": 1.0, "goal": 1}), 4.0)
	check(await hasta(func(): return s._bucles.has("helices_loop"), 3.0), "bucle de las hélices")
	var c: Dictionary = m.world.air.list[id]
	var vistos := {}
	for i in 12:
		vistos[Aire.art(c)] = true
		await wait(0.07)
	check(vistos.size() > 1, "las hélices giran (%d dibujos)" % vistos.size())
	await suena("virar", ["timon_vira"], func(): pon(id, {"rumbo": 6}))
	var mira := func(): return m.world.air._nodes.has(id) and m.world.air._nodes[id].flip_h == Aire.flipped(Dirigible.heading(6), m.world.cam_yaw)
	check(await hasta(mira, 3.0), "y mira hacia donde va")
	await suena("queda poco gas", ["gas_alarma"], func(): pon(id, {"fuel": 20.0}))
	await suena("anclar", ["ancla_echar"], func(): pon(id, {"anchored": true}))
	await suena("levar", ["ancla_subir"], func(): pon(id, {"anchored": false}))
	await suena("parar", ["helices_para"], func(): pon(id, {"marcha": false}))
	check(await hasta(func(): return not s._bucles.has("helices_loop"), 3.0), "y el bucle calla")
	w.air.list.erase(id)
	w.air.share()
	await wait(0.5)

# ------------------------------------------------------------------ los dibujos
func huella(t: Texture2D) -> int:
	return hash(t.get_image().get_data())

func dibujos() -> void:
	print("dibujos")
	var vistos := {}
	var tallas := {}
	var mal: Array = []
	for kind in Aire.data["globos"]:
		var t: Texture2D = Globo.art(kind)
		vistos[huella(t)] = true
		tallas[t.get_size()] = true
		if t.get_image().get_used_rect().size.y < t.get_height() * 0.9:
			mal.append(kind)
		check(huella(t) != huella(Globo.art(kind, 1)), kind + ": con y sin llama")
	check(vistos.size() == 3 and tallas.size() == 3, "tres globos distintos y de tres tallas")
	vistos.clear()
	var anchos := {}
	for kind in Aire.data["dirigibles"]:
		for tipo in Dirigible.TYPES:
			var crew := int(Aire.data["dirigibles"][kind]["tipos"][tipo]["tripulacion"])
			var t: Texture2D = Dirigible.art(kind, tipo, crew)
			vistos[huella(t)] = true
			anchos[t.get_width()] = true
			if huella(t) == huella(Dirigible.art(kind, tipo, 0)) or huella(t) == huella(Dirigible.art(kind, tipo, crew, 1)):
				mal.append(kind + " " + tipo)
	check(vistos.size() == 12 and anchos.size() == 3, "tres cascos por cuatro repartos: %d dibujos" % vistos.size())
	check(mal.is_empty(), "con tripulantes y hélices que giran %s" % [mal])
	var pirata := huella(AireArte.pirata(0))
	check(not vistos.has(pirata) and pirata != huella(AireArte.pirata(1)), "los piratas tienen su nave")
	check(huella(Flotas.picture({"faction": "piratas", "kind": "dirigible_pequeno", "tipo": "asalto"}, 0)) == pirata, "y las flotas la usan")
	var info := Mastil.info()
	check(info["tex"].get_size() == Vector2(info["frame_w"], info["frame_h"]) and info["tex"].get_image().get_used_rect().size.y > 100,
		"mástil de amarre")
	check(Aire.flipped(Vector2.LEFT, 0.0) and not Aire.flipped(Vector2.RIGHT, 0.0), "la proa se vuelve al ir a la izquierda")

