# © 2026 Byleem Codex.
# Sonido de la etapa 5: murmullos, oficios, pasos interiores, monedas, campana, mercado, taberna, yunque y músicas
# de pueblo. Mundo v3 de verdad con un pueblo del generador; dobles para las personas.
#   godot --headless --path . -s tests/test_audio_etapa5.gd
extends SceneTree

class Persona extends Node:
	var npc_id := "npc_001"
	var job := "vecino"
	var state := "ocio"
	var anim := "idle"
	var moving := false
	var ficha := {}
	var pos := Vector2.ZERO
	func combat_pos() -> Vector2:
		return pos

const EMOCIONES := ["saludo", "duda", "alegria", "queja", "miedo"]
const EFECTOS := ["paso_interior", "monedas", "campana_hora", "yunque_lejano", "oficio_azada", "oficio_martillo",
	"oficio_serrucho", "oficio_cocina", "oficio_vendas", "oficio_armas"]
const BUCLES := ["mercado_loop", "taberna_loop"]
const MUSICAS := ["musica_pueblo_dia", "musica_pueblo_noche", "musica_fiesta"]

var fails := 0
var s: Node
var w: World
var p: Player

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func wait(n: int) -> void:
	for i in n:
		await process_frame

func hasta(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
	return cond.call()

func veces(id: String) -> int:
	return s.historial.count(id)

func voces() -> Array:
	return s.historial.filter(func(i): return i.begins_with("voz"))

func limpia() -> void:
	s.historial.clear()
	s.callar()

func hora(h: float) -> void:
	w.game_time += fposmod(h - w.hora, 24.0) * Clock.DAY_S / 24.0

func _initialize() -> void:
	SaveStore.root = "user://pruebas_audio5_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	var k: Dictionary = s.get_script().get_script_constant_map()

	var ids: Array = EFECTOS + BUCLES + MUSICAS
	for v in range(1, 7):
		for e in EMOCIONES:
			ids.append("voz%d_%s" % [v, e])
	var faltan: Array = []
	var bytes := 0
	for id in ids:
		if not s.existe(id) or not (k["EFECTOS"].has(id) or k["BUCLES"].has(id) or k["MUSICA"].has(id)):
			faltan.append(id)
			continue
		for i in s._meta[id].size():
			bytes += FileAccess.get_file_as_bytes("res://audio/" + s._meta[id][i]).size()
			var st: AudioStream = s.stream(id, i)
			if st == null or st.get_length() < 0.05:
				faltan.append(id + " #%d" % i)
			elif st is AudioStreamOggVorbis and st.loop == k["MUSICA"].has(id):
				faltan.append(id + " (bucle mal puesto)")
	check(faltan.is_empty(), "los %d sonidos nuevos están y cargan %s" % [ids.size(), faltan])
	check(bytes > 0 and bytes < 8 * 1024 * 1024, "pesan %.1f MB (menos de 8)" % (bytes / 1048576.0))
	var oficios: Array = NpcDirector.JOBS.filter(func(j): return not k["OFICIO_SONIDO"].has(j))
	check(oficios.is_empty() and k["OFICIO_SONIDO"].values().all(func(c): return s.existe(c[0])), "cada oficio suena %s" % [oficios])
	var dadas := {}
	for i in 60:
		dadas[s.voz_de("npc_%03d" % i)[0]] = true
	check(dadas.size() == 6 and s.voz_de("npc_007") == s.voz_de("npc_007"), "6 voces y cada persona la suya")

	for m in ["Compras 2 pan por 20 monedas.", "Vendes 1 tronco por 2 monedas.", "Encargo cumplido: +9 monedas."]:
		limpia()
		s.mensaje(m)
		check(s.historial == (["monedas"] as Array[String]), "mensaje -> monedas: " + m)

	SaveStore.save("Oido5", {"seed": 1234, "gen": 3, "radius": 250000.0, "time": 0.0, "diffs": {}, "players": {}, "drops": {}})
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 250000.0, "Oido", Color.RED, "Oido5")
	w = main.world
	await hasta(func(): return w.chunks.size() >= 9 and main.local_player != null, 30.0)
	p = main.local_player
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false
	w.npcs.frozen = true
	w.sky.forced_state = "despejado"
	await wait(20)

	# personas
	s.set_process(false)
	s.callar()
	var yo := Vector2(p.px, p.pz)
	s.oyente = yo
	s.hay_oyente = true
	var a := Persona.new()
	var b := Persona.new()
	b.npc_id = "npc_002"
	for n in [a, b]:
		n.pos = yo + Vector2(8, 0)
		n.add_to_group("npc")
		w.add_child(n)
	limpia()
	s._observar_gente(w, 0.1)
	check(voces().is_empty(), "recién vistas, calladas")
	a.pos = yo + Vector2(1, 0)
	b.pos = yo + Vector2(-1, 0)
	s._observar_gente(w, 0.1)
	check(voces().size() == 1 and voces()[0].ends_with("_saludo"), "al acercarte te saluda una: %s" % [voces()])
	s._observar_gente(w, 0.1)
	check(voces().size() == 1, "no hablan pegadas")
	s.reloj += 5.0
	s._observar_gente(w, 0.1)
	check(voces().size() == 2, "pasada la pausa saluda la otra")
	s.reloj += 20.0
	limpia()
	a.ficha = {"problema": "no hay comida"}
	s._observar_gente(w, 0.1)
	check(voces().size() == 1 and voces()[0].ends_with("_queja"), "se queja: %s" % [voces()])
	s.reloj += 2.0
	limpia()
	b.state = "refugiarse"
	s._observar_gente(w, 0.1)
	check(voces().size() == 1 and voces()[0].ends_with("_miedo"), "el susto no espera: %s" % [voces()])
	s.reloj += 100.0
	limpia()
	a.state = "dormir"
	b.state = "dormir"
	for i in 5:
		s.reloj += 60.0
		s._observar_gente(w, 60.0)
	check(voces().is_empty(), "dormidas no hablan")

	# oficios
	a.ficha = {}
	b.pos = yo + Vector2(60, 0)
	for c in [["lenador", "golpe_madera"], ["minero", "mineral_golpe"], ["agricultor", "oficio_azada"], ["cocinero", "oficio_cocina"]]:
		a.job = c[0]
		a.state = "trabajar"
		a.anim = "use_tool"
		limpia()
		s._observar_gente(w, 2.0)
		check(veces(c[1]) == 1, "%s trabajando -> %s %s" % [c[0], c[1], s.historial])
	limpia()
	a.anim = "idle"
	s._observar_gente(w, 5.0)
	a.anim = "walk"
	a.moving = true
	s._observar_gente(w, 5.0)
	check(s.historial.filter(func(i): return not i.begins_with("voz")).is_empty(), "parado sin materiales o andando no golpea")
	a.free()
	b.free()

	# pueblo
	var sitios: Array = w.villages.near(yo, 1500.0)
	check(not sitios.is_empty(), "hay un pueblo cerca")
	if sitios.is_empty():
		quit(1)
		return
	var v: Dictionary = sitios[0]
	var puesto := Vector2(v["puestos"][0]) + Vector2(0.5, 1.5)
	p.teleport(puesto.x, puesto.y)
	await wait(10)
	s.oyente = puesto
	hora(11.0)
	s._entorno(w, p)
	check(s._pueblo.get("id") == v["id"] and s._bucles.has("mercado_loop") and not s._bucles.has("taberna_loop"),
		"de día suena el mercado: %s" % [s._bucles.keys()])
	s._main = main
	check(s._clase_pedida(true) == "pueblo" or s.es_fiesta(w), "música de pueblo de día")
	limpia()
	s._yunque_t = 0.0
	s._entorno(w, p)
	check(veces("yunque_lejano") == 1, "yunque a lo lejos")
	limpia()
	s._hora_antes = 11.99
	hora(12.01)
	s._reloj_paso(w)
	check(veces("campana_hora") == 1, "campana a las 12: %s" % [s.historial])
	var taberna := Vector2(v["taberna"]) + Vector2(0.5, 0.5)
	p.teleport(taberna.x, taberna.y)
	await wait(10)
	s.oyente = taberna
	hora(21.5)
	s._entorno(w, p)
	check(s._bucles.has("taberna_loop") and not s._bucles.has("mercado_loop"), "de noche, la taberna: %s" % [s._bucles.keys()])
	w.game_time += Clock.DAY_S       # día 2: sin feria
	check(s._clase_pedida(true) == "pueblo_noche", "música de pueblo de noche: " + s._clase_pedida(true))
	hora(19.0)
	while (w.clock.day() - 1) % w.sky.season_days != 0:
		w.game_time += Clock.DAY_S
	check(s.es_fiesta(w) and s._clase_pedida(true) == "fiesta", "feria al empezar la estación")
	s.empezar_musica("musica_fiesta")
	check(s.musica_id == "musica_fiesta" and s._clase(s.musica_id) == "fiesta", "suena la fiesta")

	# pasos bajo techo
	var techo := Vector2i.ZERO
	var y := 0.0
	for h in v["casas"]:
		var t: Vector2i = h["camas"][0] if not h["camas"].is_empty() else h["centro"]
		var alto: float = w.building.floor_h(t.x + 0.5, t.y + 0.5, 0.5, 0.0)
		if s._dentro(w, Vector2(t) + Vector2(0.5, 0.5), alto):
			techo = t
			y = alto
			break
	check(techo != Vector2i.ZERO, "una casa del pueblo tiene techo")
	check(not s._dentro(w, Vector2(v["plaza"]) + Vector2(0.5, 0.5), y), "la plaza está al raso")

	# fuera del pueblo, todo vuelve
	p.teleport(yo.x, yo.y)
	await wait(10)
	s.oyente = yo
	s._entorno(w, p)
	check(s._pueblo.is_empty() == w.villages.of(yo).is_empty() and not s._bucles.has("taberna_loop"), "al salir se apaga")

	print("test_audio_etapa5: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	quit(1 if fails > 0 else 0)
