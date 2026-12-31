# © 2026 Byleem Codex.
# Sonido de la etapa 1: recetas exportadas, enemigos (con nodos falsos), señales de combate, reloj, noche y músicas.
#   godot --headless --path . -s tests/test_audio_etapa1.gd
extends SceneTree

class Falso extends Node:
	var kind := "limo"
	var state := "idle"
	var pos := Vector2.ZERO
	func combat_pos() -> Vector2:
		return pos

const NUEVOS := ["aullido", "flecha_disparo", "flecha_impacto", "arco_tensar", "guardia_rota", "golpe_armadura",
	"grillos", "buho", "gallo_amanecer", "dormir", "aviso_atardecer", "musica_noche_tensa", "musica_combate"]

var fails := 0
var s: Node
var w: World

func check(c: bool, msg: String) -> void:
	if c:
		print("  ok   ", msg)
	else:
		print("  FALLO ", msg)
		fails += 1

func wait(n: int) -> void:
	for i in n:
		await process_frame

func veces(id: String) -> int:
	return s.historial.count(id)

func limpia() -> void:
	s.historial.clear()
	s.callar()

## Pone la hora del mundo moviendo el cero del reloj.
func poner_hora(h: float) -> void:
	w.clock.zero = w.game_time - fposmod(h - Clock.START_H, 24.0) * Clock.DAY_S / 24.0

func enemigo(kind: String, pos: Vector2) -> Falso:
	var e := Falso.new()
	e.kind = kind
	e.pos = pos
	e.add_to_group("enemy")
	w.add_child(e)
	return e

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	var k: Dictionary = s.get_script().get_script_constant_map()
	var ids: Array = NUEVOS.duplicate()
	for kind in ["limo", "jabali", "lobo"]:
		for suf in ["aviso", "ataque", "herido", "muerte", "alerta", "reposo"]:
			ids.append(kind + "_" + suf)
	var faltan: Array = []
	for id in ids:
		if not s.existe(id) or not (k["EFECTOS"].has(id) or k["BUCLES"].has(id) or k["MUSICA"].has(id)):
			faltan.append(id)
			continue
		for i in s._meta[id].size():
			var st: AudioStream = s.stream(id, i)
			if st == null or st.get_length() < 0.05:
				faltan.append(id + " #%d" % i)
	check(faltan.is_empty(), "los %d sonidos nuevos están configurados y cargan %s" % [ids.size(), faltan])

	s.mudo = false
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 62500.0, "Oido", Color.RED)
	w = main.world
	var t0 := Time.get_ticks_msec()
	while (w.chunks.size() < 9 or main.local_player == null) and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	await wait(20)
	var yo: Vector2 = s.oyente

	# enemigos: cada estado suena una vez
	for kind in ["limo", "jabali", "lobo"]:
		var e := enemigo(kind, yo + Vector2(5, 0))
		limpia()
		await wait(3)
		check(veces(kind + "_aviso") + veces(kind + "_herido") == 0, kind + ": al aparecer no suena")
		for par in [["alert", "alerta"], ["windup", "aviso"], ["attack", "ataque"], ["hurt", "herido"], ["dead", "muerte"]]:
			e.state = par[0]
			await wait(3)
			check(veces(kind + "_" + par[1]) == 1, "%s %s -> %s_%s (una vez)" % [kind, par[0], kind, par[1]])
		e.queue_free()
		await wait(2)
	var lejos := enemigo("lobo", yo + Vector2(200, 0))
	await wait(3)
	limpia()
	lejos.state = "windup"
	await wait(3)
	check(veces("lobo_aviso") == 0, "un enemigo lejano no se oye")
	lejos.queue_free()
	var reposa := enemigo("jabali", yo + Vector2(3, 0))
	await wait(3)
	limpia()
	s._enemigos[reposa.get_instance_id()]["reposo"] = 0.0
	await wait(2)
	check(veces("jabali_reposo") == 1, "en reposo se le oye de vez en cuando")
	reposa.queue_free()
	await wait(2)
	check(s._enemigos.is_empty(), "los enemigos que desaparecen se olvidan")

	# señales de combate
	limpia()
	w.combat.cl_fx("bloqueo", yo)
	w.combat.cl_fx("armadura", yo)
	w.combat.cl_fx("guardia_rota", yo)
	check(veces("escudo_bloqueo") == 1 and veces("golpe_armadura") == 1 and veces("guardia_rota") == 1, "fx: bloqueo, armadura, guardia rota")
	var p: Player = main.local_player
	limpia()
	w.combat.cl_arrow(yo, yo + Vector2(8, 0))
	await wait(1)
	check(veces("flecha_disparo") == 1, "flecha: disparo")
	t0 = Time.get_ticks_msec()
	while veces("flecha_impacto") == 0 and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	check(veces("flecha_impacto") == 1, "flecha: se clava después")

	# reloj: atardecer, gallo y noche saltada
	for c in [[17.9, 18.1, "aviso_atardecer"], [5.9, 6.1, "gallo_amanecer"]]:
		s._sonado.clear()
		poner_hora(c[0])
		await wait(3)
		limpia()
		poner_hora(c[1])
		await wait(3)
		check(veces(c[2]) == 1, "%.1f -> %.1f: %s" % [c[0], c[1], c[2]])
		poner_hora(c[0])
		await wait(2)
		poner_hora(c[1])
		await wait(2)
		check(veces(c[2]) == 1, "una corrección del reloj no lo repite: " + c[2])
	s._sonado.clear()
	s._hora_antes = -1.0
	poner_hora(22.0)
	await wait(3)
	limpia()
	poner_hora(6.2)
	await wait(2)
	check(veces("dormir") == 1, "saltar la noche: suena la cama")
	t0 = Time.get_ticks_msec()
	while veces("gallo_amanecer") == 0 and Time.get_ticks_msec() - t0 < 6000:
		await process_frame
	check(veces("gallo_amanecer") == 1, "y después el gallo")

	# noche: grillos y búho
	poner_hora(23.0)
	s._t_entorno = 0.0
	s._buho_t = 0.0
	limpia()
	await wait(3)
	var reg: int = s._region(w.wg, floori(p.px), floori(p.pz))
	if s.ambiente_para(reg, true) == "ambiente_noche":
		check(s.ambiente_actual("bichos") == "grillos", "de noche hay grillos")
		check(veces("buho") == 1, "de noche canta el búho")
	else:
		check(false, "el inicio de la semilla 1234 debería ser prado o bosque")
	poner_hora(12.0)
	s._t_entorno = 0.0
	await wait(3)
	check(s.ambiente_actual("bichos") == "", "de día no hay grillos")

	# músicas
	s.musica_id = ""
	s._musica.stop()
	poner_hora(23.0)
	s._combate_hasta = 0.0     # el aviso y el ataque de antes aún contaban
	s._amenaza_hasta = 0.0
	s._musica_espera = 0.0
	await wait(3)
	check(s.musica_id == "musica_noche", "noche tranquila: " + s.musica_id)
	var lobo := enemigo("lobo", yo + Vector2(25, 0))
	t0 = Time.get_ticks_msec()
	while s.musica_id != "musica_noche_tensa" and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	check(s.musica_id == "musica_noche_tensa", "noche con un lobo rondando: " + s.musica_id)
	lobo.pos = yo + Vector2(6, 0)
	lobo.state = "chase"
	t0 = Time.get_ticks_msec()
	while s.musica_id != "musica_combate" and Time.get_ticks_msec() - t0 < 4000:
		await process_frame
	check(s.musica_id == "musica_combate", "persiguiendo cerca: " + s.musica_id)
	lobo.state = "dead"
	await wait(3)
	check(s._combate_hasta > s.reloj, "el combate no se corta de golpe")
	s._combate_hasta = 0.0
	s._amenaza_hasta = 0.0
	t0 = Time.get_ticks_msec()
	while s.musica_id == "musica_combate" and Time.get_ticks_msec() - t0 < 4000:
		await process_frame
	check(s.musica_id != "musica_combate", "sin enemigos se apaga el combate")
	poner_hora(12.0)
	lobo.state = "chase"
	t0 = Time.get_ticks_msec()
	while s.musica_id != "musica_combate" and Time.get_ticks_msec() - t0 < 8000:
		await process_frame
	check(s.musica_id == "musica_combate", "de día también hay música de combate")
	lobo.queue_free()

	main.back_to_menu()
	await wait(30)
	check(s._enemigos.is_empty() and s._hora_antes < 0.0, "al salir al menú se olvida el estado")
	s.callar()
	print("RESULTADO: ", "OK" if fails == 0 else "FALLOS=%d" % fails)
	main.queue_free()
	await wait(3)
	quit(fails)
