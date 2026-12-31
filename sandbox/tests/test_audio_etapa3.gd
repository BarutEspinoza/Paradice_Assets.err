# © 2026 Byleem Codex.
# Sonido de la etapa 3: voces de la granja deducidas del grupo "animal" (con dobles), lazo, comedero, cancela,
# vagón, abejas y avispones.
#   godot --headless --path . -s tests/test_audio_etapa3.gd
extends SceneTree

class AnimalDoble extends Node:
	var kind := "vaca"
	var young := false
	var state := "idle"
	var health := "sano"
	var pos := Vector2.ZERO
	func combat_pos() -> Vector2:
		return pos

## mundo de mentira para comedero y cancela
class Obra extends Node:
	var edificios: Array = []
	var bloques := {}
	var building: Obra = self
	func all_buildings() -> Array:
		return edificios
	func get_block(k: Vector3i) -> Dictionary:
		return bloques.get(k, {})

const OFICIOS := ["ordenar", "esquilar", "lazo", "comedero", "cancela", "vagon"]
const BUCLES_NUEVOS := ["abejas_loop", "avispones_loop"]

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

func voces_oidas() -> Array:
	return s.historial.filter(func(id): return id.ends_with("_voz") or id.ends_with("_bajo") or id.ends_with("_cria"))

## Borra historial y esperas.
func limpia() -> void:
	s.historial.clear()
	s.callar()
	s._voz_libre = 0.0
	s._especie_libre.clear()
	s._comedero_libre = 0.0

func animal(kind: String, dx: float = 2.0) -> AnimalDoble:
	var a := AnimalDoble.new()
	a.kind = kind
	a.pos = s.oyente + Vector2(dx, 0)
	a.add_to_group("animal")
	w.add_child(a)
	return a

func mira(delta: float = 0.0) -> void:
	s._observar_animales(w, delta)

## Hace que al animal le toque hablar ya.
func toca(a: AnimalDoble) -> void:
	s._animales[a.get_instance_id()]["t"] = 0.0
	mira(0.01)

func fuera(a: AnimalDoble) -> void:
	w.remove_child(a)
	a.free()

func _initialize() -> void:
	World.new_gen = 2
	_run()

func _run() -> void:
	await process_frame
	s = root.get_node("Sonido")
	var k: Dictionary = s.get_script().get_script_constant_map()

	# archivos
	var ids: Array = OFICIOS + BUCLES_NUEVOS
	for e in k["CLASES_ANIMAL"]:
		ids.append_array([e + "_voz", e + "_bajo", e + "_cria"])
	var faltan: Array = []
	var bytes := 0
	for id in ids:
		if not s.existe(id) or not (k["EFECTOS"].has(id) or k["BUCLES"].has(id)):
			faltan.append(id)
			continue
		for i in s._meta[id].size():
			bytes += FileAccess.get_file_as_bytes("res://audio/" + s._meta[id][i]).size()
			var st: AudioStream = s.stream(id, i)
			if st == null or st.get_length() < 0.05:
				faltan.append(id + " #%d" % i)
			elif id in BUCLES_NUEVOS and not (st is AudioStreamOggVorbis and st.loop):
				faltan.append(id + " (no es bucle)")
	check(faltan.is_empty(), "los %d sonidos de granja están y cargan %s" % [ids.size(), faltan])
	check(bytes > 0 and bytes < 8 * 1024 * 1024, "pesan %.1f MB (menos de 8)" % (bytes / 1048576.0))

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

	# voces: calladas al aparecer, luego la suya
	limpia()
	var v := animal("vaca")
	mira()
	check(voces_oidas().is_empty(), "un animal recién visto no suena")
	seed(7)
	toca(v)
	check(voces_oidas().size() == 1 and voces_oidas()[0] in ["vaca_voz", "vaca_bajo"], "la vaca habla: %s" % [voces_oidas()])
	check(s._animales[v.get_instance_id()]["t"] >= k["VOZ_CADA"][0], "y no repite enseguida")
	var o := animal("oveja", 3.0)
	mira()
	toca(o)
	check(voces_oidas().size() == 1, "dos animales no hablan pegados")
	s._voz_libre = 0.0
	toca(o)
	check(voces_oidas().size() == 2, "pasada la pausa habla la oveja")
	s._voz_libre = 0.0
	toca(v)
	check(voces_oidas().size() == 2, "la misma especie espera más")
	for especie in k["CLASES_ANIMAL"]:
		var a := animal(especie)
		a.young = true
		mira()
		limpia()
		toca(a)
		check(voces_oidas() == [especie + "_cria"], "cría de %s: %s" % [especie, voces_oidas()])
		fuera(a)

	# estado y salud
	limpia()
	v.state = "sleep"
	mira()
	toca(v)
	check(voces_oidas().is_empty(), "dormida calla")
	v.state = "idle"
	v.health = "enfermo"
	mira()
	limpia()
	toca(v)
	check(voces_oidas() == ["vaca_bajo"], "enferma solo murmura")
	var lenta: float = s._animales[v.get_instance_id()]["t"]
	check(lenta >= k["VOZ_CADA"][0] * 1.6, "y de tarde en tarde (%.0f s)" % lenta)
	v.health = "hambre"
	limpia()
	toca(v)
	check(voces_oidas() == ["vaca_voz"], "con hambre llama fuerte")
	v.health = "sano"

	# lejos no suena ni gasta el turno
	limpia()
	var lejos := animal("cabra", 200.0)
	mira()
	toca(lejos)
	check(voces_oidas().is_empty() and s._voz_libre == 0.0, "una cabra lejana no suena ni gasta la pausa")
	fuera(lejos)

	# cambios de estado
	limpia()
	v.state = "follow"
	mira()
	check(veces("lazo") == 1, "al seguirte suena el lazo")
	v.state = "walk"
	mira()
	v.state = "follow"
	mira()
	check(veces("lazo") == 1, "sin repetirlo enseguida")
	limpia()
	s._voz_libre = s.reloj + 100.0
	v.state = "flee"
	mira()
	check(voces_oidas() == ["vaca_voz"], "al huir protesta sin esperar turno")
	check(w.all_buildings().all(func(e): return e[1]["type"] != "comedero"), "no hay comederos todavía")
	v.state = "eat"
	limpia()
	mira()
	check(veces("comedero") == 0, "pastando no suena a comedero")
	var obra := Obra.new()
	obra.edificios = [[Vector2i(floori(v.pos.x), floori(v.pos.y)), {"type": "comedero"}]]
	check(s._junto_a_comedero(obra, v.pos) and not s._junto_a_comedero(obra, v.pos + Vector2(9, 0)), "comedero solo al lado")

	# cancela: puerta pegada a una cerca
	var t := Vector3i(floori(s.oyente.x) + 2, 0, floori(s.oyente.y))
	obra.bloques = {t: {"p": "puerta", "o": false}}
	limpia()
	s.bloque(obra, t, {"p": "puerta", "o": true})
	check(veces("puerta_abrir") == 1 and veces("cancela") == 0, "puerta de casa")
	obra.bloques[t + Vector3i(1, 0, 0)] = {"p": "cerca"}
	limpia()
	s.bloque(obra, t, {"p": "puerta", "o": true})
	check(veces("cancela") == 1 and veces("puerta_abrir") == 0, "puerta en la cerca: cancela")
	obra.free()

	# vagón de la mina
	limpia()
	var mina := Vector2i(floori(s.oyente.x) + 3, floori(s.oyente.y))
	s._vagon(mina, 4)
	check(veces("vagon") == 0, "la mina recién vista no saca vagón")
	s._vagon(mina, 5)
	s._vagon(mina, 6)
	check(veces("vagon") == 1, "sale un vagón al producir, sin amontonarse")
	s._minas[mina]["libre"] = 0.0
	s._vagon(mina, 0)
	check(veces("vagon") == 1, "recoger no lo hace sonar")

	# oficios por el mensaje del servidor
	limpia()
	s.mensaje("Has ordeñado la vaca.")
	s.mensaje("Has esquilado la oveja.")
	check(veces("ordenar") == 1 and veces("esquilar") == 1, "ordeñar y esquilar")

	# enjambres
	var e := animal("abejas")
	e.remove_from_group("animal")
	e.add_to_group("enjambre")
	var av := animal("avispon", 5.0)
	s._t_entorno = 0.0
	await wait(3)
	check(s._bucles.has("abejas_loop") and s._bucles.has("avispones_loop"), "zumban abejas y avispones: %s" % [s._bucles.keys()])
	fuera(e)
	fuera(av)
	s._t_entorno = 0.0
	await wait(3)
	check(not s._bucles.has("abejas_loop") and not s._bucles.has("avispones_loop"), "y callan al irse")

	# el colmenar zumba de día; de noche calla
	var casilla := Vector2i(floori(s.oyente.x) + 2, floori(s.oyente.y))
	w.diffs[Vector2i(9999, 9999)] = {"rm": {}, "hits": {}, "bld": {casilla: {"type": "colmenar", "level": 1}}}
	w.clock.zero = w.game_time - fposmod(12.0 - Clock.START_H, 24.0) * Clock.DAY_S / 24.0
	await wait(3)
	s._t_entorno = 0.0
	await wait(3)
	var invierno: bool = w.get("sky") != null and w.sky.season() == 3
	check(s._bucles.has("abejas_loop") == not invierno, "el colmenar zumba de día")
	s.noche_forzada = true
	s._t_entorno = 0.0
	await wait(3)
	check(not s._bucles.has("abejas_loop"), "de noche calla")
	s.noche_forzada = false
	w.diffs.erase(Vector2i(9999, 9999))

	print("test_audio_etapa3: ", "OK" if fails == 0 else "%d FALLOS" % fails)
	quit(1 if fails > 0 else 0)
