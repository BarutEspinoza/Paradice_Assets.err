# © 2026 Byleem Codex.
# Sonido de la etapa 4: pared, agujeros, cambio de capa, ambiente y música bajo tierra y bajo el agua, hemisferios,
# caballo, barcos, buceo, pesca y ruinas. Mundo v3 de verdad; dobles para jinetes, remeros y ruinas.
#   godot --headless --path . -s tests/test_audio_etapa4.gd
extends SceneTree

class Jinete extends Node:
	var anim := "idle"
	var anim_seq := 0
	var hp := 100.0
	var dx := 0.0
	var dy := 1.0
	var dz := 0.0
	var moving := true
	var ride := {}
	var peer_id := 77
	var actor: Variant = null

## mundo de mentira para las ruinas
class Ruina extends Node:
	var ruins: Ruina = self
	var building: Ruina = self
	var states := {}
	var lista: Array = []
	func site_stamps() -> Ruina:
		return self
	func sites(_cc: Vector2i) -> Array:
		return lista
	func chunk_of(t: Vector2i) -> Vector2i:
		return t / 16

const NUEVOS := ["pico_pared", "excavar", "cuerda_usar", "escalera_usar", "montacargas_usar", "taladro", "carga_explosion",
	"goteo", "burbujas", "remo", "vela_flamea", "casco_cruje", "cana_lanzar", "pez_pica", "cana_recoger", "pez_sacado",
	"galope", "caballo_paso", "silbido", "losa_pisar", "losa_apaga", "losa_sello", "cofre_ruina"]
const BUCLES_NUEVOS := ["ambiente_subsuelo", "ambiente_cavernas", "ambiente_profundo", "ambiente_corazon", "ambiente_submarino"]
const MUSICAS := ["musica_cueva", "musica_mar"]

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

func limpia() -> void:
	s.historial.clear()
	s.callar()

func ve(at: Vector2) -> void:
	p.teleport(at.x, at.y)
	await wait(6)

func entorno() -> void:
	s._entorno(w, p)

## Primera pared con una sola cara libre cerca del inicio del plano: [roca, suelo de delante].
func pared(plane: int) -> Array:
	var o: Vector2i = Capas.offset(plane)
	for r in range(0, 80):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var t := o + Vector2i(dx, dz)
				if maxi(absi(dx), absi(dz)) != r or not w.wg.is_rock(t.x, t.y):
					continue
				for d in WorldGen.DIRS:
					var f: Vector2i = t + d
					if not w.wg.is_rock(f.x, f.y) and not w.wg.liquid(f.x + 0.5, f.y + 0.5):
						return [t, f]
	return []

func _initialize() -> void:
	SaveStore.root = "user://pruebas_audio4_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	var k: Dictionary = s.get_script().get_script_constant_map()

	var faltan: Array = []
	var bytes := 0
	for id in NUEVOS + BUCLES_NUEVOS + MUSICAS:
		if not s.existe(id) or not (k["EFECTOS"].has(id) or k["BUCLES"].has(id) or k["MUSICA"].has(id)):
			faltan.append(id)
			continue
		for i in s._meta[id].size():
			bytes += FileAccess.get_file_as_bytes("res://audio/" + s._meta[id][i]).size()
			var st: AudioStream = s.stream(id, i)
			if st == null or st.get_length() < 0.05:
				faltan.append(id + " #%d" % i)
			elif id in BUCLES_NUEVOS and not (st is AudioStreamOggVorbis and st.loop):
				faltan.append(id + " (no es bucle)")
	check(faltan.is_empty(), "los %d sonidos nuevos están y cargan %s" % [NUEVOS.size() + BUCLES_NUEVOS.size() + MUSICAS.size(), faltan])
	check(bytes > 0 and bytes < 10 * 1024 * 1024, "pesan %.1f MB (menos de 10)" % (bytes / 1048576.0))

	SaveStore.save("Oido4", {"seed": 1234, "gen": 3, "radius": 250000.0, "time": 0.0, "diffs": {}, "players": {}, "drops": {}})
	var main: Node = load("res://main.tscn").instantiate()
	main.show_menu = false
	main.render_enabled = false
	root.add_child(main)
	await process_frame
	main.start_solo(1234, 250000.0, "Oido", Color.RED, "Oido4")
	w = main.world
	await hasta(func(): return w.chunks.size() >= 9 and main.local_player != null, 30.0)
	p = main.local_player
	w.enemies.auto_spawn = false
	w.enemies.frozen = true
	w.animals.auto_spawn = false
	w.sky.forced_state = "despejado"
	await wait(20)
	check(w.wg is WorldGen3, "mundo v3")
	var inicio := Vector2(p.px, p.pz)

	# mensajes
	for m in [["Barrenando: 5 de 20.", "taladro"], ["Tu caballo viene.", "silbido"], ["Ningún caballo te oye.", "silbido"],
			["Has botado: canoa.", "chapoteo"], ["Has pescado: trucha (+1 pescado).", "pez_sacado"]]:
		limpia()
		s.mensaje(m[0])
		check(s.historial == ([m[1]] as Array[String]), "mensaje -> " + m[1])

	# pared del subsuelo: golpe y derrumbe, con el mismo gancho que usa la minería
	var par := pared(1)
	await ve(Vector2(par[1]) + Vector2(0.5, 0.5))
	limpia()
	s.golpe(w, par[0], false)
	check(veces("pico_pared") == 1 and veces("excavar") == 0, "picar la pared")
	w.layers.carve([par[0]])
	s.golpe(w, par[0], true)
	check(veces("excavar") == 1, "al ceder, derrumbe")

	# ambiente, música, lluvia y hielo en cada capa
	w.sky.forced_state = "tormenta"
	w.sky.forced_season = 3
	for plano in [1, 2, 3, 4]:
		var par_n := pared(plano)
		await ve(Vector2(par_n[1]) + Vector2(0.5, 0.5))
		entorno()
		check(s.ambiente_actual() == k["AMBIENTE_PLANO"][plano], "capa %d: %s" % [plano, s.ambiente_actual()])
		check(s.lugar == "cueva" and s.ambiente_actual("clima") == "" and s.ambiente_actual("viento") == ""
			and s.ambiente_actual("bichos") == "", "capa %d sin clima ni bichos" % plano)
	check(s._clase_pedida(true) == "cueva", "bajo tierra, música de cueva")
	s.empezar_musica("musica_cueva")
	check(s.musica_id == "musica_cueva" and s._clase("musica_cueva") == "cueva", "suena la de cueva")
	limpia()
	s._goteo_t = 0.0
	await ve(Vector2(pared(2)[1]) + Vector2(0.5, 0.5))
	s._goteo_t = 0.0
	entorno()
	check(veces("goteo") >= 1, "goteo en la cueva")
	check(veces("hielo_cruje") == 0 and veces("trueno_lejano") == 0, "ni hielo ni truenos")
	check(s._con_nieve(w, "paso_tierra", s.oyente) == "paso_tierra", "sin nieve bajo tierra")
	s._on_rayo(s.oyente + Vector2(3, 0))
	check(s._pendientes.filter(func(e): return String(e[1]).begins_with("trueno")).is_empty(), "un rayo de arriba no se oye")

	# fondo del mar (plano 5)
	check(s._lugar(w, p, 5) == "sumergido", "plano 5: sumergido")
	w.diving.depths[p.peer_id] = 1
	s.lugar = s._lugar(w, p, 0)
	check(s.lugar == "sumergido" and s._clase_pedida(true) == "mar", "buceando: música de mar")
	await ve(inicio)
	w.diving.depths[p.peer_id] = 1
	entorno()
	check(s.ambiente_actual() == "ambiente_submarino" and s.ambiente_actual("clima") == "", "ambiente submarino sin lluvia")
	w.diving.depths.erase(p.peer_id)
	entorno()
	check(s.lugar == "" and s.ambiente_actual() != "ambiente_submarino" and s.ambiente_actual("clima") != "",
		"arriba vuelve la tormenta")
	w.sky.forced_state = "despejado"
	w.sky.forced_season = -1

	# hemisferios: la música del día sigue la estación del sitio
	var wg := w.wg as WorldGen3
	var sur := Vector2(wg.center.x, wg.center.y + 100000.0)
	var norte := Vector2(wg.center.x, wg.center.y - 100000.0)
	var antes: Vector2 = s.oyente
	s.oyente = norte
	var mn: String = s.lista_de_dia(w)[0]
	s.oyente = sur
	var ms: String = s.lista_de_dia(w)[0]
	check(w.sky.season_at(sur.x, sur.y) != w.sky.season_at(norte.x, norte.y) and ms != mn, "norte %s, sur %s" % [mn, ms])
	s.oyente = antes

	# agujeros: abrir, equipar y bajar
	await ve(inicio)
	var t := Vector2i(floori(inicio.x) + 2, floori(inicio.y))
	limpia()
	w.layers.set_hole(t, {"s": 1, "by": "taladro", "eq": ""})
	check(veces("excavar") == 1, "el taladro abre el pozo")
	limpia()
	w.layers.set_hole(t, {"s": 3, "by": "carga", "eq": ""})
	check(veces("carga_explosion") == 1, "la carga lo ensancha")
	for eq in ["cuerda", "escalera", "montacargas"]:
		limpia()
		w.layers.set_hole(t, {"s": 3, "by": "carga", "eq": eq})
		check(veces(eq + "_usar") >= 1 and veces("carga_explosion") == 0, "poner " + eq)
	await wait(3)
	limpia()
	check(w.layers.travel(p.peer_id, t) == "", "bajar por el agujero")
	await hasta(func(): return veces("montacargas_usar") > 0, 5.0)
	check(veces("montacargas_usar") == 1, "bajar suena a montacargas: %s" % [s.historial])

	# caballo, barco y buceo de otros jugadores
	await ve(inicio)
	var j := Jinete.new()
	j.dx = s.oyente.x
	j.dz = s.oyente.y
	j.ride = {"type": "horse"}
	root.add_child(j)
	s.observar(w, j, 0.1)
	limpia()
	for i in 20:
		j.dx += 0.2          # 2 m/s
		s.observar(w, j, 0.1)
	check(veces("caballo_paso") >= 2 and veces("galope") == 0, "al paso")
	for i in 20:
		j.dx += 1.0 if i < 10 else -1.0      # 10 m/s
		s.observar(w, j, 0.1)
	check(veces("galope") >= 2, "al galope")
	limpia()
	j.moving = false
	for i in 10:
		s.observar(w, j, 0.1)
	check(veces("galope") + veces("caballo_paso") == 0, "parado calla")
	j.moving = true
	for kind in ["canoa", "velero"]:
		w.boats.boats = {1: {"k": kind, "x": j.dx, "z": j.dz, "yaw": 0.0, "cargo": [], "anchored": false, "riders": [77]}}
		j.ride = {"type": "boat"}
		s._jugadores[j.get_instance_id()]["monta"] = ""
		limpia()
		s.observar(w, j, 0.1)
		check(veces("vela_flamea" if kind == "velero" else "remo") == 1 and veces("chapoteo") == 0, "%s: %s" % [kind, s.historial])
	w.boats.boats = {}
	j.ride = {"type": "dive"}
	limpia()
	s.observar(w, j, 0.1)
	check(veces("burbujas") == 1, "burbujas al bucear")
	j.queue_free()

	# pesca propia
	limpia()
	w.fishing.casting = true
	s._pesca(w)
	w.fishing.biting = true
	s._pesca(w)
	s._pesca(w)
	w.fishing.casting = false
	w.fishing.biting = false
	s._pesca(w)
	check(s.historial == (["cana_lanzar", "pez_pica", "cana_recoger"] as Array[String]), "caña: %s" % [s.historial])

	# ruinas
	var r := Ruina.new()
	var id := Vector3i(1, 2, 3)
	r.lista = [[{"id": id, "pos": s.oyente + Vector2(4, 0)}, Vector2i.ZERO]]
	r.states = {id: {"step": 0, "solved": false, "looted": false}}
	limpia()
	s._ruinas(r)
	check(s.historial.is_empty(), "una ruina recién vista no suena")
	for c in [[1, false, false, "losa_pisar"], [0, false, false, "losa_apaga"], [3, true, false, "losa_sello"], [3, true, true, "cofre_ruina"]]:
		r.states[id] = {"step": c[0], "solved": c[1], "looted": c[2]}
		limpia()
		s._ruinas(r)
		check(s.historial == ([c[3]] as Array[String]), "ruina -> %s %s" % [c[3], s.historial])
	r.free()

	print("test_audio_etapa4: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	quit(1 if fails > 0 else 0)
