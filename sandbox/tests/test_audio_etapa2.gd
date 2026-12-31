# © 2026 Byleem Codex.
# Sonido de la etapa 2: recetas exportadas, lluvia y viento según el cielo, bajo techo, estaciones, músicas,
# avisos de enemigos por encima del clima, y truenos y fuego con un doble de world.fire.
#   godot --headless --path . -s tests/test_audio_etapa2.gd
extends SceneTree

class Falso extends Node:
	var kind := "lobo"
	var state := "idle"
	var pos := Vector2.ZERO
	func combat_pos() -> Vector2:
		return pos

## world.fire de mentira: las dos señales y burning().
class FuegoDoble extends Node:
	signal lightning(pos: Vector2)
	signal fire_changed()
	var casillas := {}
	func burning(tile: Vector2i) -> bool:
		return casillas.has(tile)

## Cielo con la zona elegida (el real la saca del bioma).
class Cielo extends Climate:
	var zona := "templada"
	var brisa := 0
	func zone(_x: float, _z: float) -> String:
		return zona
	func wind(_x: float, _z: float) -> int:
		return brisa

const ESTACIONES := ["primavera", "verano", "otono", "invierno"]
const NUEVOS := ["lluvia_suave", "lluvia_fuerte", "lluvia_tejado", "trueno_cercano", "trueno_lejano", "viento_brisa",
	"viento_fuerte", "viento_vendaval", "ventisca", "paso_nieve_profunda", "hielo_cruje", "fuego_grande", "apagar_agua"]

var fails := 0
var s: Node
var w: World
var p: Player
var cielo: Cielo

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

func limpia() -> void:
	s.historial.clear()
	s.callar()

func tiempo(estado: String, estacion: int, viento: int = 0) -> void:
	cielo.forced_state = estado
	cielo.forced_season = estacion
	cielo.brisa = viento
	s._t_entorno = 0.0
	await wait(3)

func capa(c: String) -> String:
	return s.ambiente_actual(c)

## Volumen al que suena ahora la capa.
func db(c: String) -> float:
	var d: Dictionary = s._capas[c]
	return d["p"][d["i"]].volume_db

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	var k: Dictionary = s.get_script().get_script_constant_map()
	var ids: Array = NUEVOS.duplicate()
	for e in ESTACIONES:
		ids.append_array(["ambiente_%s_dia" % e, "ambiente_%s_noche" % e, "musica_" + e])
	var faltan: Array = []
	for id in ids:
		if not s.existe(id) or not (k["EFECTOS"].has(id) or k["BUCLES"].has(id) or k["MUSICA"].has(id)):
			faltan.append(id)
			continue
		for i in s._meta[id].size():
			var st: AudioStream = s.stream(id, i)
			if st == null or st.get_length() < 0.05:
				faltan.append(id + " #%d" % i)
			elif st is AudioStreamOggVorbis and st.loop == k["MUSICA"].has(id):
				faltan.append(id + " (bucle mal)")
	check(faltan.is_empty(), "los %d sonidos nuevos están configurados y cargan %s" % [ids.size(), faltan])

	s.mudo = false
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 62500.0, "Oido", Color.RED)
	w = main.world
	await hasta(func(): return w.chunks.size() >= 9 and main.local_player != null, 20.0)
	p = main.local_player
	await wait(20)
	check(w.get("fire") != null or (s._fuego == null and s._fuego_bucle == null), "sin world.fire no hay fuego ni errores")
	cielo = Cielo.new()
	cielo.world = w
	w.add_child(cielo)
	w.sky = cielo
	w.clock.zero = w.game_time - fposmod(12.0 - Clock.START_H, 24.0) * Clock.DAY_S / 24.0

	# estaciones: ambiente y música
	var reg: int = s._region(w.wg, floori(p.px), floori(p.pz))
	check(s.ambiente_para(reg, false) == "ambiente_bosque_dia", "el inicio de la semilla 1234 es prado o bosque")
	for i in 4:
		await tiempo("despejado", i)
		check(capa("base") == "ambiente_%s_dia" % ESTACIONES[i], "de día en %s: %s" % [ESTACIONES[i], capa("base")])
		s.noche_forzada = true
		await tiempo("despejado", i)
		check(capa("base") == "ambiente_%s_noche" % ESTACIONES[i], "de noche en %s: %s" % [ESTACIONES[i], capa("base")])
		check((capa("bichos") == "grillos") == (i < 2), "grillos solo en primavera y verano (%s)" % ESTACIONES[i])
		s.noche_forzada = false
		check(s.lista_de_dia(w).count("musica_" + ESTACIONES[i]) == 2, "la música de %s entra en la rotación" % ESTACIONES[i])
	check(s.ambiente_estacion("ambiente_playa_olas", "otono") == "ambiente_playa_olas", "la playa conserva su ambiente")
	s.musica_id = ""
	s._musica.stop()
	s._turno = 0
	s._musica_espera = 0.0
	await tiempo("despejado", 2)
	check(await hasta(func(): return s.musica_id != "", 4.0) and s.musica_id == "musica_otono", "de día suena la de otoño: " + s.musica_id)

	# lluvia, viento y ventisca
	await tiempo("despejado", 0, 0)
	check(capa("clima") == "" and capa("viento") == "", "despejado y en calma: ni lluvia ni viento")
	for c in [["lluvia", 0, "lluvia_suave", ""], ["lluvia", 1, "lluvia_suave", "viento_brisa"],
			["lluvia", 2, "lluvia_fuerte", "viento_fuerte"], ["tormenta", 3, "lluvia_fuerte", "viento_vendaval"],
			["ventisca", 1, "", "ventisca"], ["nieve", 0, "", ""]]:
		await tiempo(c[0], 0, c[1])
		check(capa("clima") == c[2] and capa("viento") == c[3], "%s, viento %d: '%s' + '%s'" % [c[0], c[1], capa("clima"), capa("viento")])

	# bajo techo
	var t := Vector2i(floori(p.px), floori(p.pz))
	await tiempo("lluvia", 0, 2)
	var viento_fuera: float = s._capas["viento"]["vol"]
	var techo := Vector3i(t.x, 3, t.y)
	w.cl_blk(techo, {"p": "tejado", "m": "madera", "r": 0})
	await tiempo("lluvia", 0, 2)
	check(s.bajo_techo and capa("clima") == "lluvia_tejado", "bajo techo, la lluvia suena en el tejado: " + capa("clima"))
	check(s._capas["viento"]["vol"] <= viento_fuera - 10.0, "bajo techo el viento llega apagado")
	w.cl_blk(techo, {})
	await tiempo("lluvia", 0, 2)
	check(not s.bajo_techo and capa("clima") == "lluvia_fuerte", "al salir vuelve la lluvia de fuera")

	# los avisos de enemigos apartan el clima
	s._combate_hasta = 0.0
	s._aviso_hasta = 0.0
	var normal: float = s._capas["clima"]["vol"]
	await hasta(func(): return absf(db("clima") - normal) < 0.5, 8.0)
	check(absf(db("clima") - normal) < 0.5, "la lluvia llega a su volumen: %.1f dB" % db("clima"))
	var lobo := Falso.new()
	lobo.pos = s.oyente + Vector2(6, 0)
	lobo.add_to_group("enemy")
	w.add_child(lobo)
	await wait(3)
	limpia()
	lobo.state = "windup"
	await hasta(func(): return db("clima") <= normal - 7.0, 1.0)
	check(veces("lobo_aviso") == 1 and db("clima") <= normal - 7.0, "con un aviso, la lluvia se aparta: %.1f dB" % db("clima"))
	lobo.queue_free()
	await wait(2)
	s._aviso_hasta = 0.0
	s._combate_hasta = 0.0
	check(await hasta(func(): return db("clima") >= normal - 0.5, 4.0), "y luego vuelve")

	# nieve: pasos
	await tiempo("despejado", 1)
	check(s._con_nieve(w, "paso_hierba", s.oyente) == "paso_hierba", "en verano la hierba suena a hierba")
	await tiempo("nieve", 3)
	check(s._con_nieve(w, "paso_hierba", s.oyente) == "paso_nieve", "nevando, la hierba suena a nieve")
	check(s._con_nieve(w, "paso_nieve", s.oyente) == "paso_nieve_profunda", "y la nieve se hunde")
	check(s._con_nieve(w, "paso_madera", s.oyente) == "paso_madera", "la madera no cambia")

	# hielo: zona fría junto al agua
	var agua := Vector2(INF, INF)
	for r in range(5, 300):
		for a in 90:
			var q := Vector2.from_angle(TAU * a / 90.0) * r
			if agua.x == INF and w.wg.tile_is_water(q.x, q.y):
				agua = q
	var falso_lp := {"px": agua.x, "pz": agua.y, "dy": 0.0}
	cielo.zona = "fria"
	cielo.forced_season = 3
	limpia()
	s._hielo_t = 0.0
	s.oyente = agua
	s._tiempo(w, _Punto.new(falso_lp))
	check(veces("hielo_cruje") == 1, "en zona fría junto al agua cruje el hielo")
	cielo.zona = "templada"
	await tiempo("despejado", 0)

	check(s._fuego == w.fire, "se engancha solo al fuego del mundo")
	# tormenta sin world.fire: truenos lejanos
	s.fuego_auto = false
	s._soltar_fuego()
	s._trueno_t = 0.0
	limpia()
	await tiempo("tormenta", 1, 1)
	check(veces("trueno_lejano") == 1, "sin world.fire la tormenta truena a lo lejos")

	# con el doble de world.fire
	var f := FuegoDoble.new()
	w.add_child(f)
	s.conectar_fuego(f)
	await tiempo("despejado", 1)
	s._trueno_t = 0.0
	limpia()
	await tiempo("tormenta", 1)
	check(veces("trueno_lejano") == 0, "con world.fire no se inventan truenos")
	limpia()
	f.lightning.emit(s.oyente + Vector2(10, 0))
	check(await hasta(func(): return veces("trueno_cercano") == 1, 3.0), "rayo cerca: trueno cercano")
	f.lightning.emit(s.oyente + Vector2(300, 0))
	check(veces("trueno_lejano") == 0, "el trueno lejano tarda en llegar")
	check(await hasta(func(): return veces("trueno_lejano") == 1, 4.0), "rayo lejos: trueno lejano")

	await tiempo("despejado", 1)
	t = Vector2i(floori(s.oyente.x), floori(s.oyente.y))
	f.casillas = {t + Vector2i(2, 0): true, t + Vector2i(10, 0): true}
	f.fire_changed.emit()
	await wait(3)
	check(s._ardiendo.size() == 2 and s._fuego_bucle != null, "con fuego cerca suena el incendio")
	limpia()
	f.casillas.erase(t + Vector2i(10, 0))
	f.fire_changed.emit()
	await wait(3)
	check(veces("apagar_agua") == 0, "lo que se consume solo, lejos, no sisea")
	f.casillas.clear()
	f.fire_changed.emit()
	await wait(3)
	check(veces("apagar_agua") == 1 and s._fuego_bucle == null, "apagado junto al jugador: sisea y calla")
	f.free()
	await wait(3)
	check(s._fuego_bucle == null and s._ardiendo.is_empty(), "si world.fire desaparece no pasa nada")

	main.back_to_menu()
	await wait(30)
	s.callar()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	await wait(3)
	quit(fails)

## Jugador mínimo para mirar el tiempo en otro punto.
class _Punto extends Node:
	var px := 0.0
	var pz := 0.0
	var dy := 0.0
	func _init(d: Dictionary) -> void:
		px = d["px"]
		pz = d["pz"]
		dy = d["dy"]
