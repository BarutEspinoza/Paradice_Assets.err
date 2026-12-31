# © 2026 Byleem Codex.
# Sonido y arte de la etapa 7: que los sonidos nuevos existen y no están mudos ni recortados, que cada cosa que
# pasa (diplomacia, emboscada, rival, trato, caravana, campamento, fiesta) toca el suyo, también en el cliente, que
# cada facción tiene su tema y que campamentos, carreta y puesto de fiesta tienen dibujo.
#   godot --headless --path . -s tests/test_audio_etapa7.gd
extends SceneTree

const PORT := 17890
const SEED := 1234
const FACCIONES := ["rastrojeros", "rio", "grises"]
const EFECTOS7 := ["cuerno_rastrojeros", "cuerno_rio", "cuerno_grises", "silbido_rastrojeros", "silbido_rio",
	"silbido_grises", "hacha_lejana", "pico_lejano", "remos_lejanos", "campamento_rastrojeros", "campamento_rio",
	"campamento_grises", "carreta_rueda", "carreta_sale", "carreta_llega", "carreta_emboscada", "carreta_asaltada",
	"fiesta_vitores", "fiesta_palmas", "fiesta_brindis", "faccion_trato", "faccion_regalo", "faccion_saqueo",
	"faccion_tregua", "rival_nombre", "rival_vuelve", "guerra_tambores", "alianza_sellada", "paz_vuelve",
	"asalto_lejano", "vasallo_jura", "tributo_entrega", "manada_paso"]
const MUSICA7 := ["musica_rastrojeros", "musica_rio", "musica_grises"]

var fails := 0
var s: Node
var srv: Node
var cli: Node
var w: World
var f: Factions
var cv: Caravanas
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
	for id in EFECTOS7 + MUSICA7:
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
	var total := EFECTOS7.size() + MUSICA7.size()
	check(faltan.is_empty(), "los %d sonidos nuevos están y cargan %s" % [total, faltan])
	check(mudos.is_empty(), "ninguno mudo %s" % [mudos])
	check(rotos.is_empty(), "ninguno recortado %s" % [rotos])
	check(bytes > 0 and bytes < 12 * 1024 * 1024, "pesan %.1f MB (menos de 12)" % (bytes / 1048576.0))

func _initialize() -> void:
	SaveStore.root = "user://pruebas_audio7_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	archivos()
	srv = make_main("Srv")
	await process_frame
	srv.host_game(PORT, SEED, 250000.0, "Anfitrion", Color.RED, "Audio7")
	await wait(0.3)
	w = srv.world
	f = w.factions
	cv = w.caravans
	f.frozen = true
	cv.auto = false
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false
	w.npcs.frozen = true
	w.squads.frozen = true
	w.raids.frozen = true
	w.alarm.frozen = true
	w.sky.forced_state = "despejado"
	cli = make_main("Cli")
	await process_frame
	cli.join_game("127.0.0.1", PORT, "Cliente", Color.BLUE)
	check(await hasta(func(): return cli.playing and cli.local_player != null, 20.0), "entra un cliente")
	f.ensure()
	f.publish()
	await wait(0.5)

	await diplomacia()
	await campamentos()
	await tratos()
	await rivales()
	await caravanas()
	await fiesta()
	await en_el_cliente()

	var sin_oir: Array = EFECTOS7.filter(func(i): return not oidos.has(i))
	check(sin_oir.is_empty(), "cada sonido nuevo tiene quien lo dispare %s" % [sin_oir])
	print("test_audio_etapa7: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	for m in [cli, srv]:
		m._stop_net()
		m.queue_free()
	await wait(0.2)
	quit(1 if fails > 0 else 0)

func ir(pos: Vector2) -> void:
	srv.local_player.teleport(pos.x, pos.y)
	cli.local_player.teleport(pos.x + 1.0, pos.y)

func actitud(id: String, v: int) -> void:
	f.change(id, "Anfitrion", v - f.attitude(id, "Anfitrion"))

func diplomacia() -> void:
	print("diplomacia")
	ir(Vector2(0.5, 0.5))
	await wait(0.5)
	for id in FACCIONES:
		f.memory.att.clear()
		await suena(id + " te tienen por enemigo", ["cuerno_" + id], func(): f.change(id, "Anfitrion", -80))
		f.memory.att.clear()
		await suena(id + " ya tratan contigo", ["silbido_" + id], func(): f.change(id, "Anfitrion", 60))
	f.memory.att.clear()
	f.politics.clear()
	await suena("entran en guerra", ["guerra_tambores"], func(): f._relate("rastrojeros", "rio", -90.0))
	await suena("vuelve la paz", ["paz_vuelve"], func(): f._relate("rastrojeros", "rio", 90.0))
	await suena("se alían", ["alianza_sellada"], func(): f._relate("rastrojeros", "rio", 90.0))
	await suena("asalto entre ellas", ["asalto_lejano"], func(): f.raid("rastrojeros", "grises"))
	actitud("rio", 60)
	await suena("una aliada echa una mano", ["cuerno_rio"], func(): f.helped(3, "Anfitrion", "grises"))
	f.memory.att.clear()

func campamentos() -> void:
	print("campamentos: sonidos, tema y dibujo")
	var labor := {"rastrojeros": "hacha_lejana", "rio": "remos_lejanos", "grises": "pico_lejano"}
	w.clock.zero = w.game_time - 3.0 * Clock.DAY_S / 24.0      # media mañana
	for id in FACCIONES:
		var at: Vector2 = f.groups[id]["pos"]
		ir(at + Vector2(60.0, 0.0))
		await wait(0.6)
		limpia()
		s._lejos_t = 0.0
		var ok: bool = await hasta(func(): return veces(labor[id]) > 0, 4.0)
		if ok:
			oidos[labor[id]] = true
		check(ok, "a lo lejos, %s -> %s %s" % [id, labor[id], "" if ok else str(s.historial)])
		ir(at + Vector2(6.0, 4.0))
		await suena("en el campamento de " + id, ["campamento_" + id], func(): pass, 4.0)
		check(await hasta(func(): return s.musica_id == "musica_" + id, 12.0), "con su tema: %s" % s.musica_id)
		for m in [srv, cli]:
			var v: FactionView = m.world.factions.view
			var hay: bool = await hasta(func(): return v.camps.has(id), 4.0)
			var que: Array = [] if not hay else v.camps[id]["actors"].map(func(e): return e[3])
			check(hay and que.has("estandarte") and que.has("tienda") and que.has("enseres") and que.count("figura") >= 2,
				"%s: estandarte, tiendas, enseres y gente %s" % [m.name, que.size()])
	var texturas := {}
	for id in FACCIONES:
		for que in ["estandarte", "tienda", "figura_1", "enseres", "banderin"]:
			var img: Image = FactionArt.info(que, id)["tex"].get_image()
			check_dibujo(que + " " + id, img)
			texturas[que + str(hash(img.get_data()))] = true
	check(texturas.size() == 15, "cada facción se distingue (%d dibujos distintos)" % texturas.size())
	ir(Vector2(0.5, 0.5))

func check_dibujo(que: String, img: Image) -> void:
	var r := img.get_used_rect()
	if r.size.x < 8 or r.size.y < 8:
		check(false, "dibujo de %s" % que)

func tratos() -> void:
	print("regalo, trato, saqueo, tributo y vasallo")
	var at: Vector2 = f.groups["rio"]["pos"]
	ir(at + Vector2(2.0, 2.0))
	await wait(0.5)
	var peer := 1
	var inv := Inv.norm(w.inv[peer])
	Inv.add(inv, "bayas", 5)
	Inv.add(inv, Trade.COIN, 50)
	await suena("regalo", ["faccion_regalo"], func(): f.srv_gift("rio", "bayas", 2))
	actitud("rio", 70)
	FactionGoals.gain(f.groups["rio"], "pescado", 20)
	await suena("trato", ["faccion_trato"], func(): f.srv_trade("rio", "pescado", 2, true))
	await suena("saqueo", ["faccion_saqueo"], func(): f.srv_loot("rio"))
	f.tribute["Anfitrion"] = {"bayas": 2}
	await suena("tributo", ["tributo_entrega"], func(): f.srv_tribute())
	var vid: Vector3i = w.villages.near(Vector2(0.5, 0.5), 900.0)[0]["id"]
	var rangos: Array = Factions.data["rangos"].duplicate(true)
	Factions.data["rangos"] = [["asentamiento", 0, 0, 0], ["ciudad", 0, 0, 0]]
	w.villages.add_reputation("Anfitrion", vid, 1000)
	await suena("vasallo", ["vasallo_jura"], func(): f.make_vassal(vid, "Anfitrion"))
	Factions.data["rangos"] = rangos

func rivales() -> void:
	print("emboscada, banderín, tregua y rivales")
	var at: Vector2 = f.groups["grises"]["pos"]
	ir(at + Vector2(12.0, 0.0))
	await wait(0.5)
	f.memory.att.clear()
	actitud("grises", -90)
	await suena("emboscada", ["silbido_grises"], func(): f.ambush("grises", 1))
	check(not f.tracked.is_empty(), "salen a por ti")
	check(await hasta(func(): return cli.world.factions.view.flags.size() > 0 and srv.world.factions.view.flags.size() > 0, 4.0),
		"con su banderín en los dos equipos")
	var ids: Array = f.tracked.keys()
	var r: Dictionary = f.tracked[ids[0]]
	r["state"] = "surrender"
	await suena("se rinde: tregua", ["faccion_tregua"], func(): f._gone(r, ids[0]))
	await suena("derriba a alguien y gana apodo", ["rival_nombre"],
		func(): f._gone({"state": "chase", "faction": "grises", "player": "Anfitrion", "downed": "Anfitrion", "rival": {}}, -1))
	f.rivals.list[0]["last_day"] = -10
	var e: Enemy = w.enemies.spawn("bandido", at + Vector2(10.0, 3.0))
	await suena("el rival vuelve", ["rival_vuelve"], func(): f.track(e, "grises", "Anfitrion", "emboscada", true))
	for id in w.enemies.list.keys():
		w.enemies.remove(id)
	f.tracked.clear()
	var a: Enemy = w.enemies.spawn("bandido", at + Vector2(10.0, 3.0))
	await suena("su asalto suena a su cuerno", ["cuerno_grises"], func(): f.track(a, "grises", "Anfitrion", "asalto"))
	w.enemies.remove(a.id)
	f.tracked.clear()
	f.memory.att.clear()
	w.squads.clear()

func caravanas() -> void:
	print("caravanas y manadas")
	var vs := w.villages
	var v: Dictionary = {}
	for o in vs.near(Vector2(0.5, 0.5), 600.0):
		if not cv._neighbour(o).is_empty():
			v = o
			break
	check(not v.is_empty(), "hay dos pueblos para una caravana")
	if v.is_empty():
		return
	var nueva := func() -> Dictionary:
		cv.list.clear()
		var st := vs.state_of(v["id"])
		st["quests"] = []
		st["stock"] = Trade.full_stock(st["kind"])
		return cv.list.get(cv.depart(v["id"]), {})
	var c: Dictionary = nueva.call()
	check(not c.is_empty(), "sale una")
	ir(cv.pos_of(c) + Vector2(8.0, 0.0))
	await wait(0.6)
	c["amb"] = -1.0
	await suena("arranca", ["carreta_sale"], func(): c["wait"] = 0.0)
	await suena("rueda por el camino", ["carreta_rueda"], func(): pass, 5.0)
	check(await hasta(func(): return cv.view.carts.size() == 1 and cli.world.caravans.view.carts.size() == 1, 4.0), "la carreta se dibuja en los dos")
	var carro: Image = FactionArt.info("carreta")["tex"].get_image()
	check_dibujo("carreta", carro)
	check(cv.view.carts.values()[0]["cart"].sprite_id == "faccion_carreta_", "con la carreta nueva")
	await suena("la emboscan", ["carreta_emboscada"], func(): cv._ambush(c))
	cv._clear_foes(c)
	await suena("la asaltan", ["carreta_asaltada"], func(): cv._raided(c))
	c = nueva.call()
	ir(cv.pos_of(c) + Vector2(8.0, 0.0))
	await wait(0.6)
	await suena("llega", ["carreta_llega"], func(): cv._arrive(c))
	# manada: el primer día de una estación en la que migran
	for d in range(1, 200):
		w.clock.zero = w.game_time - (d - 1) * Clock.DAY_S
		if cv.migration().get("animal", "") != "":
			break
	await suena("pasa una manada", ["manada_paso"], func(): cv.migrate())

func fiesta() -> void:
	print("fiesta")
	w.clock.zero = w.game_time - int(Caravanas.cfg("fiestas", "dia")) * Clock.DAY_S - 2.0 * Clock.DAY_S / 24.0
	cli.world.clock.zero = w.clock.zero
	var v: Dictionary = w.villages.near(Vector2(0.5, 0.5), 900.0)[0]
	var plaza: Vector2 = Vector2(v["plaza"]) + Vector2(0.5, 0.5)
	check(cv.feast_today(), "hoy hay fiesta")
	ir(plaza)
	await suena("vítores y palmas en la plaza", ["fiesta_vitores", "fiesta_palmas"], func(): pass, 16.0)
	var st := w.villages.state_of(v["id"])
	st["stock"] = Trade.full_stock(st["kind"])
	cv.fed.clear()
	await suena("comer con el pueblo", ["fiesta_brindis"], func(): cv.srv_feast())
	for m in [srv, cli]:
		var vista: CaravanasVista = m.world.caravans.view
		check(await hasta(func(): return vista.feasts.has(v["id"]) and vista.feasts[v["id"]].any(
			func(e): return e[0].sprite_id == "faccion_puesto_"), 4.0), "%s: puesto de fiesta en la plaza" % m.name)
	check_dibujo("puesto", FactionArt.info("puesto")["tex"].get_image())

## Sin el anfitrión escuchando: el cliente solo, con lo que le llega por la red.
func en_el_cliente() -> void:
	print("en el cliente")
	srv.set_process(false)
	var at: Vector2 = f.groups["rastrojeros"]["pos"]
	ir(at + Vector2(6.0, 4.0))
	await wait(1.5)
	check(s._main == cli, "escucha el cliente")
	await suena("campamento (cliente)", ["campamento_rastrojeros"], func(): s._campo_t = 0.0, 3.0)
	check(await hasta(func(): return s.musica_id == "musica_rastrojeros", 14.0), "con su tema: %s" % s.musica_id)
	f.memory.att.clear()
	f.politics.clear()
	limpia()
	f.change("rio", "Cliente", -80)
	check(await hasta(func(): return veces("cuerno_rio") == 1, 3.0), "aviso solo al que toca (%d)" % veces("cuerno_rio"))
	limpia()
	f._relate("rastrojeros", "grises", -90.0)
	check(await hasta(func(): return veces("guerra_tambores") == 2, 3.0), "y la guerra la oyen los dos")
	srv.set_process(true)
