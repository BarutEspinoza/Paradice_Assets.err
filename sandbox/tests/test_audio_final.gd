# © 2026 Byleem Codex.
# Mezcla final (etapa 10-E): mide el pico y el volumen de TODOS los sonidos (archivo y con su ganancia en el juego),
# comprueba que nada recorta ni queda mudo, que el tema principal existe y suena en el menú, y las vistas a 45 grados.
#   godot --headless --path . -s tests/test_audio_final.gd      (con "-- --tabla" imprime cada medida)
extends SceneTree

const VENTANA_S := 0.4
## clase -> [sonoridad efectiva mínima, máxima] en dB: ventana de 0,4 s más fuerte + ganancia del juego
const RANGOS := {"efecto": [-52.0, -12.0], "bucle": [-50.0, -25.0], "musica": [-36.0, -26.0]}
const PICO_ARCHIVO := -3.0    # dBFS: margen dentro de cada archivo
const PICO_JUEGO := -3.0      # dBFS: ya con la ganancia (y su variación al azar de +1,2 dB)

var fails := 0
var s: Node

func check(ok: bool, msg: String) -> void:
	print("  ok   " if ok else "  FALLO ", msg)
	if not ok:
		fails += 1

func hasta(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call() and Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
	return cond.call()

## [pico, sonoridad de la ventana más fuerte, muestras al tope], en dB. La música y los ambientes (OGG) se
## recorren una de cada 3 muestras: son millones y el resultado varía menos de 0,3 dB.
func medir(st: AudioStream) -> Array:
	var pico := 0.0
	var tope := 0
	var ventanas: Array[float] = []    # energía media de cada trozo de 0,1 s
	var suma := 0.0
	var n := 0
	var trozo := 0
	if st is AudioStreamWAV:
		var d: PackedByteArray = st.data
		trozo = int(st.mix_rate * 0.1) * (2 if st.stereo else 1)
		for i in range(0, d.size() - 1, 2):
			var v := d.decode_s16(i) / 32768.0
			pico = maxf(pico, absf(v))
			tope += int(absf(v) >= 0.999)
			suma += v * v
			n += 1
			if n == trozo:
				ventanas.append(suma / n)
				suma = 0.0
				n = 0
	else:
		var p: AudioStreamPlayback = st.instantiate_playback()
		p.start()
		var total := int(st.get_length() * AudioServer.get_mix_rate())
		var leidas := 0
		trozo = int(AudioServer.get_mix_rate() * 0.1 / 3.0) * 2
		while leidas < total:
			var bloque: PackedVector2Array = p.mix_audio(1.0, 4096)
			if bloque.is_empty():
				break
			for i in range(0, mini(bloque.size(), total - leidas), 3):
				var v := bloque[i]
				var m := maxf(absf(v.x), absf(v.y))
				pico = maxf(pico, m)
				tope += int(m >= 0.999)
				suma += v.x * v.x + v.y * v.y
				n += 2
				if n >= trozo:
					ventanas.append(suma / n)
					suma = 0.0
					n = 0
			leidas += bloque.size()
	var cola := suma
	var k := int(VENTANA_S / 0.1)
	var mayor := 0.0
	if ventanas.size() < k:     # más corto que la ventana: el resto cuenta como silencio
		for e in ventanas:
			cola += e * trozo
		mayor = cola / (trozo * k)
	else:
		for i in ventanas.size() - k + 1:
			var e := 0.0
			for j in k:
				e += ventanas[i + j]
			mayor = maxf(mayor, e / k)
	return [linear_to_db(maxf(pico, 1e-6)), 0.5 * linear_to_db(maxf(mayor, 1e-12)), tope]

func mezcla() -> void:
	var k: Dictionary = s.get_script().get_script_constant_map()
	var tabla := "--tabla" in OS.get_cmdline_user_args()
	var sin_ganancia: Array = []
	var mal: Dictionary = {"recortado": [], "pico": [], "volumen": [], "mudo": []}
	var resumen: Dictionary = {}     # clase -> [sonoridades, pico efectivo mayor]
	var n := 0
	for id in s._meta:
		var clase := "efecto"
		var db := 0.0
		if k["EFECTOS"].has(id):
			db = float(k["EFECTOS"][id][0])
		elif k["BUCLES"].has(id):
			clase = "bucle"
			db = float(k["BUCLES"][id])
		elif k["MUSICA"].has(id):
			clase = "musica"
			db = float(k["MUSICA"][id])
		else:
			sin_ganancia.append(id)
			continue
		for i in s._meta[id].size():
			var st: AudioStream = s.stream(id, i)
			if st == null:
				mal["mudo"].append(id + " (no carga)")
				continue
			n += 1
			var m := medir(st)
			var pico: float = m[0] + db + (1.2 if clase == "efecto" else 0.0)
			var volumen: float = m[1] + db
			if tabla:
				print("    %-32s %s pico %.1f volumen %.1f | juego %.1f / %.1f" % [s._meta[id][i], clase, m[0], m[1], pico, volumen])
			if m[2] > 2 or m[0] > PICO_ARCHIVO:
				mal["recortado"].append("%s %.1f dB" % [s._meta[id][i], m[0]])
			if pico > PICO_JUEGO:
				mal["pico"].append("%s %.1f dB" % [s._meta[id][i], pico])
			if m[0] < -30.0:
				mal["mudo"].append("%s %.1f dB" % [s._meta[id][i], m[0]])
			if volumen < RANGOS[clase][0] or volumen > RANGOS[clase][1]:
				mal["volumen"].append("%s %.1f dB" % [s._meta[id][i], volumen])
			if not resumen.has(clase):
				resumen[clase] = [[], -99.0]
			resumen[clase][0].append(volumen)
			resumen[clase][1] = maxf(resumen[clase][1], pico)
	for clase in resumen:
		var l: Array = resumen[clase][0]
		l.sort()
		print("  %s: %d archivos; volumen en juego mín %.1f, mediana %.1f, máx %.1f dB; pico mayor %.1f dB" %
			[clase, l.size(), l[0], l[l.size() / 2], l[-1], resumen[clase][1]])
	check(sin_ganancia.is_empty(), "todos los sonidos tienen su ganancia %s" % [sin_ganancia])
	check(n > 800, "medidos %d archivos" % n)
	check(mal["recortado"].is_empty(), "ningún archivo recortado %s" % [mal["recortado"]])
	check(mal["mudo"].is_empty(), "ninguno mudo %s" % [mal["mudo"]])
	check(mal["pico"].is_empty(), "ningún pico en juego pasa de %d dB %s" % [PICO_JUEGO, mal["pico"]])
	check(mal["volumen"].is_empty(), "todo dentro del rango de volumen de su clase %s" % [mal["volumen"]])
	var topes := 0
	for i in AudioServer.get_bus_effect_count(0):
		topes += int(AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter)
	check(topes == 1, "un solo limitador en Master para cuando suenan muchas voces a la vez")

func menu() -> void:
	check(s.existe("musica_menu") and s.get_script().get_script_constant_map()["MUSICA"].has("musica_menu"), "existe el tema principal")
	var st: AudioStream = s.stream("musica_menu")
	check(st is AudioStreamOggVorbis and st.loop and st.get_length() > 40.0, "dura %.0f s y va en bucle" % st.get_length())
	var m: Node = load("res://main.tscn").instantiate()
	m.render_enabled = false
	root.add_child(m)
	s.mudo = false     # el controlador de prueba recorre también la reproducción
	check(await hasta(func(): return s.musica_id == "musica_menu" and s._musica.playing, 5.0), "suena en el menú: '%s'" % s.musica_id)
	check(s._musica.bus == "Musica", "por el bus de música")
	check(await hasta(func(): return s._musica_vol >= 1.0, 5.0), "entra a su volumen: %.1f dB" % s._musica.volume_db)
	s._musica_fin = s.reloj - 1.0
	await hasta(func(): return false, 0.3)
	check(s.musica_id == "musica_menu" and s._musica.playing, "al acabar la vuelta sigue")
	m.start_solo(1234, 250000.0, "Audio", Color.RED)
	check(await hasta(func(): return m.playing and s.musica_id != "musica_menu", 20.0), "al entrar en la partida se retira: '%s'" % s.musica_id)
	m.back_to_menu()
	check(await hasta(func(): return s.musica_id == "musica_menu" and s._musica.playing, 10.0), "y vuelve al salir al menú")
	s.mudo = true
	m.queue_free()
	await process_frame
	check(await hasta(func(): return s.musica_id == "", 6.0), "sin menú ni partida se calla")

## Con la cámara girando de 45 en 45 grados cada sprite enseña la fila que el pack dice.
func vistas() -> void:
	var pack := PackDB.get_instance()
	var mal: Array = []
	for id in pack.sprites:
		var info: Dictionary = pack.sprites[id]
		if not info.has("view_map"):
			continue
		var a := SpriteActor.new()
		a.info = info
		for k in 8:
			if a.view_index(-k * PI / 4.0) != int(info["view_map"][k]):
				mal.append("%s k=%d" % [id, k])
				break
		a.free()
	check(mal.is_empty(), "cada giro de 45 grados usa su vista %s" % [mal])
	for id in ["nat_palm_coconut", "nat_palm_short"]:
		var info: Dictionary = pack.sprites[id]
		var img: Image = info["tex"].get_image()
		var filas := {}
		for v in 4:
			filas[hash(img.get_region(Rect2i(0, v * int(info["frame_h"]), info["frame_w"], info["frame_h"])).get_data())] = true
		check(info["views"] == 4 and filas.size() == 4, "%s: 4 vistas distintas (%d)" % [id, filas.size()])

func _initialize() -> void:
	SaveStore.root = "user://pruebas_audio_final_%d" % Time.get_ticks_usec()
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	mezcla()
	vistas()
	await menu()
	print("test_audio_final: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	quit(1 if fails > 0 else 0)
