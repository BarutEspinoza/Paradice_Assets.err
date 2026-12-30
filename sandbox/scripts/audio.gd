# © 2026 Byleem Codex.
extends Node
## Autoload "Sonido": efectos posicionales, ambientes, bucles de estaciones y música adaptativa.
## El juego solo llama ganchos de una línea; el resto se deduce del estado ya replicado (animaciones, vida,
## bloques...), así que las acciones de otros jugadores también se oyen en su sitio.
## Los sonidos salen de catalog/sonidos/recetas y están en res://audio (ver sonidos.json).

const DIR := "res://audio/"
const PPM := 24.0            # px por metro del panorama 2D
const VOCES := 24
const BUSES := ["Musica", "Efectos", "Ambiente"]
const MAX_M := 22.0          # alcance por defecto
## id -> [volumen dB, polifonía, alcance m]. Los ambientes, bucles y música se listan aparte.
const EFECTOS := {
	"paso_hierba": [-9, 4, 14], "paso_piedra": [-7, 4, 16], "paso_nieve": [-8, 4, 14], "paso_tierra": [-8, 4, 14],
	"paso_arena": [-8, 4, 14], "paso_madera": [-8, 4, 16], "paso_agua_vadeo": [-9, 4, 16], "nado_braza": [-9, 3, 16],
	"chapoteo": [-7, 2, 20], "salto": [-8, 3, 14], "aterrizaje": [-6, 3, 16], "voltereta": [-7, 3, 16], "trepar": [-6, 3, 16],
	"espada_swing": [-7, 3, 18], "espada_impacto": [-5, 3, 20], "escudo_bloqueo": [-5, 3, 20],
	"herido": [-6, 2, 18], "herido_fuerte": [-4, 2, 20], "muerte": [-5, 2, 24], "hambre_aviso": [-8, 1, 8],
	"comer": [-7, 2, 14], "beber": [-7, 2, 14],
	"golpe_madera": [-4, 4, 30], "golpe_piedra": [-4, 4, 30], "mineral_golpe": [-4, 4, 30], "arbol_cae": [-3, 2, 40],
	"roca_rompe": [-4, 2, 34], "arbusto_recoger": [-7, 3, 18], "pala_tierra": [-5, 3, 22], "recoger_objeto": [-9, 4, 16],
	"construir_colocar": [-5, 4, 26], "construir_quitar": [-6, 4, 26], "puerta_abrir": [-6, 2, 22], "puerta_cerrar": [-6, 2, 22],
	"cofre_abrir": [-7, 2, 16], "cofre_cerrar": [-7, 2, 16], "herramienta_rompe": [-5, 2, 18],
	"fabricar_listo": [-6, 1, 14], "hogar_construido": [-4, 1, 0], "nivel_mejora": [-6, 1, 0],
	"ui_abrir": [-9, 2, 0], "ui_atras": [-9, 2, 0], "ui_click": [-9, 3, 0], "ui_error": [-8, 1, 0], "inventario_mover": [-7, 3, 0],
	# enemigos: <kind>_<aviso|ataque|herido|muerte|alerta|reposo>
	"limo_aviso": [-4, 2, 24], "limo_ataque": [-5, 2, 22], "limo_herido": [-5, 3, 22], "limo_muerte": [-5, 2, 24],
	"limo_alerta": [-7, 2, 20], "limo_reposo": [-10, 2, 12],
	"jabali_aviso": [-3, 2, 26], "jabali_ataque": [-4, 2, 26], "jabali_herido": [-5, 3, 24], "jabali_muerte": [-4, 2, 28],
	"jabali_alerta": [-6, 2, 24], "jabali_reposo": [-10, 2, 14],
	"lobo_aviso": [-3, 2, 26], "lobo_ataque": [-4, 2, 26], "lobo_herido": [-5, 3, 24], "lobo_muerte": [-4, 2, 28],
	"lobo_alerta": [-6, 2, 30], "lobo_reposo": [-10, 2, 14], "aullido": [-7, 1, 70],
	# combate
	"flecha_disparo": [-6, 3, 24], "flecha_impacto": [-7, 3, 22], "arco_tensar": [-8, 2, 14],
	"guardia_rota": [-3, 2, 22], "golpe_armadura": [-6, 3, 20],
	# noche, amanecer y cama (alcance 0 = aviso sin posición)
	"buho": [-9, 1, 30], "gallo_amanecer": [-8, 1, 0], "aviso_atardecer": [-7, 1, 0], "dormir": [-7, 1, 0],
}
## bucles: id -> volumen dB
const BUCLES := {"fuego_loop": -10.0, "horno_loop": -9.0, "aserradero_loop": -10.0, "mina_loop": -9.0, "fabricar_trabajo": -8.0,
	"ambiente_bosque_dia": -9.0, "ambiente_noche": -8.0, "ambiente_playa_olas": -7.0, "ambiente_viento_nieve": -9.0,
	"ambiente_rio": -8.0, "grillos": -13.0}
const MUSICA := {"musica_exploracion_dia": -11.0, "musica_exploracion_tarde": -13.0, "musica_noche": -13.0,
	"musica_noche_tensa": -13.0, "musica_combate": -12.0}
const CLASES_ENEMIGO := ["limo", "jabali", "lobo"]
## estado del enemigo -> sufijo del sonido que se toca al entrar en él
const ESTADO_SONIDO := {"windup": "aviso", "attack": "ataque", "hurt": "herido", "dead": "muerte", "alert": "alerta"}
const PERSIGUEN := ["chase", "windup", "attack"]
const COMBATE_M := 18.0      # enemigo persiguiendo a esta distancia: música de combate
const AMENAZA_M := 30.0      # de noche, enemigo vivo a esta distancia: música tensa
const EDIFICIO_BUCLE := {"fogata": "fuego_loop", "horno": "horno_loop", "fundicion": "horno_loop",
	"aserradero": "aserradero_loop", "mina": "mina_loop"}
const AMBIENTES := ["ambiente_bosque_dia", "ambiente_noche", "ambiente_playa_olas", "ambiente_viento_nieve", "ambiente_rio"]
## fragmento del mensaje del servidor -> sonido (el primero que aparezca)
const MENSAJES := [["Se ha roto:", "herramienta_rompe"], ["Hogar construido", "hogar_construido"],
	["mejorado al nivel", "nivel_mejora"], ["Has fabricado", "fabricar_listo"], ["Sacado del cofre", "cofre_abrir"],
	["Guardado en el cofre", "cofre_cerrar"], ["Recogido:", "recoger_objeto"], ["altan", "ui_error"], ["No tienes", "ui_error"],
	["Necesitas", "ui_error"], ["necesitas", "ui_error"], ["Inventario lleno", "ui_error"], ["No se puede", "ui_error"],
	["Casilla ocupada", "ui_error"], ["Demasiado", "ui_error"], ["Hay un", "ui_error"], ["Hay alguien", "ui_error"]]
const SIN_TONO := ["hogar_construido", "nivel_mejora", "fabricar_listo", "ui_error", "ui_atras", "ui_abrir", "hambre_aviso",
	"gallo_amanecer", "aviso_atardecer", "dormir"]

var mudo := false                 # sin salida de audio (pruebas sin cabeza); la lógica sigue igual
var noche_forzada := false
var reloj := 0.0                  # segundos propios (caducidad de voces y esperas)
var oyente := Vector2.ZERO
var hay_oyente := false
var cam_yaw := 0.0
var historial: Array[String] = [] # últimos sonidos pedidos (depuración y pruebas)

var _meta: Dictionary = {}        # id -> [archivos]
var _streams: Dictionary = {}
var _voces: Array = []            # {p, id, hasta, desde}
var _ultima: Dictionary = {}      # id -> variante anterior
var _main: Node = null
var _visto := -10.0
var _jugadores: Dictionary = {}   # instance_id -> estado observado
var _bucles: Dictionary = {}      # id de bucle posicional -> AudioStreamPlayer2D
var _trabajo: AudioStreamPlayer
var _capas: Dictionary = {}       # "base" / "agua" -> {id, p: [a, b], i}
var _musica: AudioStreamPlayer
var musica_id := ""
var _musica_espera := 8.0
var _musica_vol := 0.0            # 0..1, fundido
var _turno := 0
var _t_entorno := 0.0
var _panel := false
var _pausa := false
var _hambre_t := 0.0
var _pendientes: Array = []      # [instante, id, posición]: sonidos a mitad de una animación
var _musica_fin := 0.0
var _clase_antes := ""
var _enemigos: Dictionary = {}    # instance_id -> {estado, reposo, aullido}
var _combate_hasta := 0.0
var _amenaza_hasta := 0.0
var _hora_antes := -1.0
var _sonado: Dictionary = {}      # aviso -> instante en que sonó (para no repetirlo)
var _guardia := [-10.0, Vector2.ZERO]   # último bloqueo oído por la señal de combate
var _buho_t := 12.0
var _aullido_libre := 0.0

func _ready() -> void:
	mudo = DisplayServer.get_name() == "headless" or "--sin-sonido" in OS.get_cmdline_user_args()
	process_mode = Node.PROCESS_MODE_ALWAYS
	_asegurar_buses()
	var f := FileAccess.open(DIR + "sonidos.json", FileAccess.READ)
	if f != null:
		for e in JSON.parse_string(f.get_as_text())["sonidos"]:
			_meta[e["id"]] = e["archivos"]
	else:
		push_warning("Sonido: falta " + DIR + "sonidos.json")
	for i in VOCES:
		var p := AudioStreamPlayer2D.new()
		p.bus = "Efectos"
		p.attenuation = 1.2
		add_child(p)
		_voces.append({"p": p, "id": "", "hasta": 0.0, "desde": 0.0})
	_trabajo = _plano("Efectos")
	_musica = _plano("Musica")
	for c in ["base", "agua", "bichos"]:
		_capas[c] = {"id": "", "i": 0, "p": [_plano("Ambiente"), _plano("Ambiente")]}
	get_tree().node_added.connect(_on_node)

func _plano(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.volume_db = -60.0
	add_child(p)
	return p

func _asegurar_buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")

func _on_node(n: Node) -> void:
	if n is BaseButton and not n.pressed.is_connected(_clic):
		n.pressed.connect(_clic)

func _clic() -> void:
	play("ui_click")

# ------------------------------------------------------------------ reproducción
func existe(id: String) -> bool:
	return _meta.has(id)

func stream(id: String, variante: int = 0) -> AudioStream:
	var lista: Array = _meta.get(id, [])
	if lista.is_empty():
		return null
	var ruta: String = DIR + String(lista[variante % lista.size()])
	if not _streams.has(ruta):
		var s: AudioStream
		var abs_ruta := ProjectSettings.globalize_path(ruta)
		if ruta.ends_with(".ogg"):
			var o := AudioStreamOggVorbis.load_from_file(abs_ruta)
			if o != null:
				o.loop = not MUSICA.has(id)
			s = o
		else:
			s = AudioStreamWAV.load_from_file(abs_ruta)
		if s == null:
			push_warning("Sonido: no se pudo cargar " + ruta)
		_streams[ruta] = s
	return _streams[ruta]

func activas(id: String) -> int:
	var n := 0
	for v in _voces:
		if v["id"] == id and v["hasta"] > reloj:
			n += 1
	return n

func callar() -> void:
	for v in _voces:
		v["p"].stop()
		v["id"] = ""
		v["hasta"] = 0.0

## Toca `id`. `pos` = Vector2(x, z) en metros del mundo, o null (sin posición: interfaz y avisos propios).
## Devuelve el número de voz usada, o -1 si no suena (fuera de alcance o id desconocido).
func play(id: String, pos: Variant = null, vol_db: float = 0.0) -> int:
	if not EFECTOS.has(id) or not _meta.has(id):
		push_warning("Sonido desconocido: " + id)
		return -1
	var cfg: Array = EFECTOS[id]
	var alcance := float(cfg[2]) if cfg[2] > 0 else MAX_M
	var rel := Vector2.ZERO
	if pos != null and hay_oyente and cfg[2] > 0:
		rel = Vector2(pos) - oyente
		if rel.length() > alcance:
			return -1
	var libre := -1
	var misma := -1
	var vieja := 0
	var n := 0
	for i in _voces.size():
		var v: Dictionary = _voces[i]
		if v["hasta"] <= reloj:
			if libre < 0:
				libre = i
			continue
		if v["id"] == id:
			n += 1
			if misma < 0 or v["desde"] < _voces[misma]["desde"]:
				misma = i
		if v["desde"] < _voces[vieja]["desde"]:
			vieja = i
	var k := misma if n >= int(cfg[1]) else (libre if libre >= 0 else vieja)
	var total: int = _meta[id].size()
	var var_i := randi() % total
	if total > 1 and var_i == int(_ultima.get(id, -1)):
		var_i = (var_i + 1) % total
	_ultima[id] = var_i
	var s := stream(id, var_i)
	if s == null:
		return -1
	var voz: Dictionary = _voces[k]
	var tono := 1.0 if id in SIN_TONO else randf_range(0.95, 1.05)
	voz["id"] = id
	voz["desde"] = reloj
	voz["hasta"] = reloj + s.get_length() / tono
	historial.append(id)
	if historial.size() > 200:
		historial.pop_front()
	var p: AudioStreamPlayer2D = voz["p"]
	p.stop()
	p.stream = s
	p.pitch_scale = tono
	p.volume_db = float(cfg[0]) + vol_db + (0.0 if id in SIN_TONO else randf_range(-1.2, 1.2))
	p.max_distance = alcance * PPM * 1.25
	p.position = _pantalla(rel)
	if not mudo:
		p.play()
	return k

func _pantalla(rel: Vector2) -> Vector2:
	var c := get_viewport().get_visible_rect().size * 0.5
	# derecha y abajo de la cámara (ver Player._read_dir)
	return c + Vector2(rel.x * cos(cam_yaw) - rel.y * sin(cam_yaw), rel.x * sin(cam_yaw) + rel.y * cos(cam_yaw)) * PPM

# ------------------------------------------------------------------ ganchos del juego
## Mensaje del servidor al jugador (faltan materiales, fabricado, hogar...).
func mensaje(texto: String) -> void:
	for m in MENSAJES:
		if texto.contains(m[0]):
			play(m[1])
			return

## Petición de inventario o fabricación del jugador local.
func pedido(m: String, args: Array) -> void:
	if m == "srv_slot" and not args.is_empty():
		play("ui_click" if args[0] == "sel" else "inventario_mover")
	elif m == "srv_cancel":
		play("ui_atras")

## Golpe a un recurso (llamar antes de que el mundo quite el objeto de la vista).
func golpe(world: Node, t: Vector2i, roto: bool) -> void:
	var e: Dictionary = world._prop_entry(t)
	if e.is_empty() or not e["props"].has(t):
		return
	var kind: String = e["props"][t].get_meta("kind")
	var pos := Vector2(t.x + 0.5, t.y + 0.5)
	match kind:
		"tree":
			play("golpe_madera", pos)
			if roto:
				play("arbol_cae", pos)
		"rock", "ore":
			play("mineral_golpe" if kind == "ore" else "golpe_piedra", pos)
			if roto:
				play("roca_rompe", pos)
		"pebble":
			play("golpe_piedra", pos, -8.0)
		"twig":
			play("golpe_madera", pos, -8.0)
		_:
			play("arbusto_recoger", pos)

## Cambio de edificio o estación (antes de aplicarlo a la vista).
func edificio(world: Node, t: Vector2i, b: Dictionary) -> void:
	var e: Dictionary = world._prop_entry(t)
	if e.is_empty():
		return
	var pos := Vector2(t.x + 0.5, t.y + 0.5)
	if b.is_empty():
		if e["blds"].has(t):
			play("construir_quitar", pos)
	elif not e["blds"].has(t):
		play("construir_colocar", pos)

## Cambio de un bloque o puerta (antes de aplicarlo).
func bloque(world: Node, k: Vector3i, b: Dictionary) -> void:
	if b.has("top") or world.building == null:
		return
	var old: Dictionary = world.building.get_block(k)
	var pos := Vector2(k.x + 0.5, k.z + 0.5)
	if b.is_empty():
		if not old.is_empty() and not old.has("top"):
			play("construir_quitar", pos)
	elif old.is_empty():
		play("construir_colocar", pos)
	elif b.get("p", "") == "puerta" and b.get("o", false) != old.get("o", false):
		play("puerta_abrir" if b.get("o", false) else "puerta_cerrar", pos)

## Un objeto del suelo desaparece (taker = 0: caducó).
func recogida(world: Node, id: int, taker: int) -> void:
	if taker != 0 and world.drops.has(id):
		var d: Dictionary = world.drops[id]
		play("recoger_objeto", Vector2(d["x"], d["z"]))

## Una vez por fotograma desde Main: oyente, jugadores, bucles, ambiente, música e interfaz.
func frame(main: Node, delta: float) -> void:
	if _main != main:
		if is_instance_valid(_main) and reloj - _visto < 0.5:
			return
		_main = main
		_jugadores.clear()
		_olvidar()
	_visto = reloj
	var lp: Node = main.local_player
	if not main.playing or lp == null or main.world == null or not main.world.started:
		hay_oyente = false
		_olvidar()
		return
	var world: Node = main.world
	oyente = Vector2(lp.dx, lp.dz)
	hay_oyente = true
	cam_yaw = main.cam_yaw
	for p in main.players.get_children():
		observar(world, p, delta)
	_conectar(world)
	_observar_enemigos(world, delta)
	_reloj_paso(world)
	_interfaz(main)
	_hambre(lp, delta)
	_t_entorno -= delta
	if _t_entorno <= 0.0:
		_t_entorno = 0.5
		_entorno(world, lp)
	_trabajo_fabricar(world)

func _interfaz(main: Node) -> void:
	var ui: Variant = main.get("ui")
	var hud: Variant = main.get("hud")
	var panel: bool = ui != null and ui.has_method("any_open") and ui.any_open()
	var box: Variant = hud.get("pause_box") if hud != null else null
	var pausa: bool = box != null and box.visible
	if panel != _panel or pausa != _pausa:
		play("ui_abrir" if (panel and not _panel) or (pausa and not _pausa) else "ui_atras")
	_panel = panel
	_pausa = pausa

func _hambre(lp: Node, delta: float) -> void:
	_hambre_t = maxf(0.0, _hambre_t - delta)
	if lp.food < float(Economy.data["hambre"]["sin_aguante_bajo"]) and lp.hp > 0.0 and _hambre_t <= 0.0:
		_hambre_t = 45.0
		play("hambre_aviso")

func _trabajo_fabricar(world: Node) -> void:
	var on: bool = not world.eco.my_job.is_empty()
	if on and _trabajo.stream == null:
		_trabajo.stream = stream("fabricar_trabajo")
		_trabajo.volume_db = BUCLES["fabricar_trabajo"]
		if not mudo:
			_trabajo.play()
	elif not on and _trabajo.stream != null:
		_trabajo.stop()
		_trabajo.stream = null

# ------------------------------------------------------------------ jugadores (propio y ajenos)
## Deduce los sonidos de un jugador de su estado replicado.
func observar(world: Node, p: Node, _delta: float) -> void:
	var key := p.get_instance_id()
	var anim: String = p.anim
	if not _jugadores.has(key):
		_jugadores[key] = {"anim": anim, "seq": p.anim_seq, "hp": p.hp, "fase": -1, "agua": false, "herido_t": 0.0}
		return
	var o: Dictionary = _jugadores[key]
	var pos := Vector2(p.dx, p.dz)
	var en_agua: bool = p.dy < 0.3 and world.wg.tile_is_water(pos.x, pos.y)
	if en_agua and not o["agua"]:
		play("chapoteo", pos, 0.0 if anim.begins_with("swim") else -6.0)
	o["agua"] = en_agua
	if anim != o["anim"] or p.anim_seq != o["seq"]:
		_al_empezar(p, anim, o["anim"], pos)
	if p.hp < float(o["hp"]) - 0.5 and p.hp > 0.0 and reloj >= o["herido_t"]:
		o["herido_t"] = reloj + 0.4
		if anim.begins_with("block"):
			# si la señal de combate ya lo contó (bloqueo o guardia rota), no suena dos veces
			if not (reloj - float(_guardia[0]) < 0.6 and pos.distance_to(_guardia[1]) < 3.0):
				play("escudo_bloqueo", pos)
		else:
			play("herido_fuerte" if float(o["hp"]) - p.hp >= 8.0 else "herido", pos)
	o["hp"] = p.hp
	o["anim"] = anim
	o["seq"] = p.anim_seq
	# pasos y brazadas al ritmo de los fotogramas
	var actor: Variant = p.actor
	if actor == null:
		return
	var nada: bool = actor.anim == "swim"
	var anda: bool = p.moving and (actor.anim in ["walk", "run", "sprint", "walk_hurt", "crouch_walk", "block_walk"] or "_attack_" in actor.anim)
	if not nada and not anda:
		o["fase"] = -1
		return
	var fase := int(actor.phase() * (1.0 if nada else 2.0))   # dos apoyos por ciclo; una brazada
	if fase != o["fase"]:
		if o["fase"] >= 0:
			if nada:
				play("nado_braza", pos)
			else:
				var vol := -6.0 if actor.anim == "crouch_walk" else (1.5 if actor.anim in ["run", "sprint"] else 0.0)
				play(superficie(world, pos.x, pos.y, p.dy), pos, vol)
		o["fase"] = fase

func _al_empezar(p: Node, anim: String, antes: String, pos: Vector2) -> void:
	if anim.begins_with("attack_") or "_attack_" in anim:
		# pasar el mismo tajo de parado a andando no lo repite
		var mismo := ("_attack_" in anim or "_slash" in anim) and ("_attack_" in antes or "_slash" in antes) \
			and anim.right(1) == antes.right(1) and anim != antes
		if p.get("_bow") == true:      # solo se sabe del jugador propio
			play("arco_tensar", pos)
		elif not mismo:
			play("espada_swing", pos, 2.0 if anim == "attack_heavy" else 0.0)
		return
	if anim == antes and not anim in ["roll", "jump_start", "climb_ledge", "eat", "drink"]:
		return
	match anim:
		"roll":
			play("voltereta", pos)
		"climb_ledge":
			play("trepar", pos)
		"jump_start":
			play("salto", pos)
		"land":
			play("aterrizaje", pos)
		"death":
			play("muerte", pos)
		"sleep":
			dormir()
		"eat":
			play("comer", pos)
		"drink":
			play("beber", pos)
		"use_tool":
			if p.equipped("main_hand") == "hoe":
				_pendientes.append([reloj + 0.25, "pala_tierra", pos])   # cuando entra la hoja

# ------------------------------------------------------------------ combate y enemigos
func _conectar(world: Node) -> void:
	var c: Variant = world.get("combat")
	if c == null:
		return
	if not c.fx.is_connected(_on_fx):
		c.fx.connect(_on_fx)
	if not c.arrow_fired.is_connected(_on_flecha):
		c.arrow_fired.connect(_on_flecha)

func _on_fx(kind: String, pos: Vector2) -> void:
	match kind:
		"bloqueo":
			_guardia = [reloj, pos]
			play("escudo_bloqueo", pos)
		"guardia_rota":
			_guardia = [reloj, pos]
			play("guardia_rota", pos)
		"armadura":
			play("golpe_armadura", pos)

func _on_flecha(desde: Vector2, hasta: Vector2) -> void:
	play("flecha_disparo", desde)
	_pendientes.append([reloj + desde.distance_to(hasta) / 35.0, "flecha_impacto", hasta])

## Los enemigos no llaman al audio: se deduce de `kind` y `state`, que son iguales en anfitrión y cliente.
func _observar_enemigos(world: Node, delta: float) -> void:
	var vistos: Dictionary = {}
	var noche := es_noche(world)
	for n in get_tree().get_nodes_in_group("enemy"):
		if not world.is_ancestor_of(n):
			continue
		var kind := String(n.get("kind"))
		if not kind in CLASES_ENEMIGO:
			continue
		var estado := String(n.get("state"))
		var pos: Vector2 = n.combat_pos()
		var key: int = n.get_instance_id()
		var o: Dictionary = _enemigos.get(key, {})
		if o.is_empty():          # recién aparecido: sin ruido hasta que cambie
			o = {"estado": estado, "reposo": randf_range(3.0, 10.0), "aullido": randf_range(8.0, 30.0)}
		elif estado != o["estado"]:
			var sufijo: String = ESTADO_SONIDO.get(estado, "")
			if sufijo != "" and (estado != "alert" or o["estado"] in ["idle", "patrol", "return"]):
				play(kind + "_" + sufijo, pos)
			o["estado"] = estado
		vistos[key] = o
		if estado == "dead":
			continue
		var d := pos.distance_to(oyente)
		if d <= COMBATE_M and estado in PERSIGUEN:
			_combate_hasta = reloj + 6.0
		if d <= AMENAZA_M:
			_amenaza_hasta = reloj + 10.0
		if estado in ["idle", "patrol"]:
			o["reposo"] -= delta
			if o["reposo"] <= 0.0:
				o["reposo"] = randf_range(6.0, 14.0)
				play(kind + "_reposo", pos)
		if kind == "lobo" and noche and estado in ["idle", "patrol", "alert", "chase", "search"]:
			o["aullido"] -= delta
			if o["aullido"] <= 0.0:
				o["aullido"] = randf_range(25.0, 60.0)
				if reloj >= _aullido_libre:       # la manada no aúlla toda a la vez
					_aullido_libre = reloj + 15.0
					play("aullido", pos)
	_enemigos = vistos

func _olvidar() -> void:
	_enemigos.clear()
	_hora_antes = -1.0
	_combate_hasta = 0.0
	_amenaza_hasta = 0.0

# ------------------------------------------------------------------ reloj y cama
## Sonido de acostarse. Lo dispara la animación "sleep" o el salto de la noche; la cama puede llamarlo.
func dormir() -> void:
	_una_vez("dormir", 20.0)

func _una_vez(id: String, espera: float, retraso: float = 0.0) -> void:
	if reloj - float(_sonado.get(id, -1e9)) < espera:
		return
	_sonado[id] = reloj
	if retraso > 0.0:
		_pendientes.append([reloj + retraso, id, null])
	else:
		play(id)

## Atardecer a las 18:00 y gallo a las 06:00; si la noche se salta (todos duermen), suenan cama y gallo.
func _reloj_paso(world: Node) -> void:
	var v: Variant = world.get("hora")
	if v == null:
		return
	var h := float(v)
	var antes := _hora_antes
	_hora_antes = h
	if antes < 0.0:
		return
	var paso := fposmod(h - antes, 24.0)
	if paso > 0.0 and paso < 1.0:
		if _cruza(antes, paso, Clock.DUSK):
			_una_vez("aviso_atardecer", 60.0)
		if _cruza(antes, paso, Clock.DAWN):
			_una_vez("gallo_amanecer", 60.0)
	elif paso >= 1.0 and paso < 14.0 and (antes >= Clock.NIGHT or antes < Clock.DAWN) and h >= Clock.DAWN and h < Clock.DAWN + 2.0:
		dormir()
		_una_vez("gallo_amanecer", 60.0, 3.0)

static func _cruza(antes: float, paso: float, marca: float) -> bool:
	var d := fposmod(marca - antes, 24.0)
	return d > 0.0 and d <= paso

# ------------------------------------------------------------------ superficie
## Sonido de paso según el agua, el bloque pisado o el suelo del bioma.
func superficie(world: Node, x: float, z: float, y: float) -> String:
	var tx := floori(x)
	var tz := floori(z)
	if world.building != null:
		for h in range(Building.MAX_H, Building.FLOOR_H - 1, -1):
			var k := Vector3i(tx, h, tz)
			var b: Dictionary = world.building.get_block(k)
			if not b.is_empty() and absf(y - world.building.top_at(k, b, x, z)) < 0.3:
				return "paso_madera" if b.get("m", "madera") == "madera" else "paso_piedra"
	var wg: WorldGen = world.wg
	if y < 0.3 and wg.tile_is_water(x, z):
		return "paso_agua_vadeo"
	if wg.gen >= 2:
		var s := wg.sample2(tx, tz)
		var soil := wg.soil_of(tx, tz, s)
		return superficie_de(wg.biome_ids[wg.art_of(s)], soil, wg._kind2(tx, tz, s, soil), s.w == WorldGen.R_MOUNTAIN)
	var bioma: String = wg.biome_ids[wg.biome_index(tx, tz)]
	var suelo := WorldGen.S_SAND if bioma == "playa" else WorldGen.S_EARTH
	return superficie_de(bioma, suelo, wg.surface_kind(tx, tz, false), false)

static func superficie_de(bioma: String, suelo: int, kind: int, montana: bool) -> String:
	if bioma == "nieve":
		return "paso_nieve"
	if suelo == WorldGen.S_SAND:
		return "paso_arena"
	if suelo == WorldGen.S_GRAVEL:
		return "paso_piedra"
	if kind == WorldGen.K_PATH:
		return "paso_piedra" if montana else "paso_tierra"
	return "paso_tierra" if suelo == WorldGen.S_CLAY else "paso_hierba"

# ------------------------------------------------------------------ ambiente, bucles y música
## La partida aún no tiene ciclo de día y noche: si el mundo llega a tener `hora` (0-24), se usa.
func es_noche(world: Node) -> bool:
	var h: Variant = world.get("hora") if world != null else null
	return noche_forzada or (h != null and (float(h) < 6.0 or float(h) >= 20.0))

static func ambiente_para(region: int, noche: bool) -> String:
	if region == WorldGen.R_SNOW or region == WorldGen.R_MOUNTAIN:
		return "ambiente_viento_nieve"
	if region == WorldGen.R_BEACH or region == WorldGen.R_SEA:
		return "ambiente_playa_olas"
	if region == WorldGen.R_DESERT:
		return "ambiente_viento_nieve"
	return "ambiente_noche" if noche else "ambiente_bosque_dia"

func _region(wg: WorldGen, tx: int, tz: int) -> int:
	if wg.gen >= 2:
		return wg.sample2(tx, tz).w
	match String(wg.biome_ids[wg.biome_index(tx, tz)]):
		"nieve":
			return WorldGen.R_SNOW
		"playa":
			return WorldGen.R_BEACH
	return WorldGen.R_FOREST

## Agua más cercana: [id de ambiente, volumen relativo dB] o ["", 0].
func agua_cerca(wg: WorldGen, x: float, z: float) -> Array:
	for r: float in [2.0, 5.0, 9.0, 14.0]:
		for i in 12:
			var u := Vector2.from_angle(TAU * i / 12.0) * r
			if wg.tile_is_water(x + u.x, z + u.y):
				var mar: bool = wg.gen >= 2 and wg.sample2(floori(x + u.x), floori(z + u.y)).y == WorldGen.W_SEA
				return ["ambiente_playa_olas" if mar else "ambiente_rio", -r * 0.8]
	return ["", 0.0]

func _entorno(world: Node, lp: Node) -> void:
	var wg: WorldGen = world.wg
	var base := ambiente_para(_region(wg, floori(lp.px), floori(lp.pz)), es_noche(world))
	var agua := agua_cerca(wg, lp.px, lp.pz)
	_capa("base", base, 0.0)
	_capa("agua", "" if agua[0] == base else agua[0], agua[1])
	# de noche, grillos en prado y bosque, y algún búho alrededor
	var noche := es_noche(world)
	var monte := noche and ambiente_para(_region(wg, floori(lp.px), floori(lp.pz)), true) == "ambiente_noche"
	_capa("bichos", "grillos" if monte else "", 0.0)
	if monte:
		_buho_t -= 0.5
		if _buho_t <= 0.0:
			_buho_t = randf_range(30.0, 75.0)
			play("buho", oyente + Vector2.from_angle(randf() * TAU) * randf_range(8.0, 18.0))
	# un bucle posicional por tipo, en el edificio más cercano
	var cerca: Dictionary = {}
	for e in world.all_buildings():
		var id: String = EDIFICIO_BUCLE.get(e[1]["type"], "")
		if id == "" or (e[1]["type"] in ["mina", "aserradero"] and int(e[1].get("stock", 0)) >= Eco.capacity_of(e[1])):
			continue
		var pos := Vector2(e[0].x + 0.5, e[0].y + 0.5)
		var d := pos.distance_to(oyente)
		if d < 16.0 and (not cerca.has(id) or d < cerca[id][0]):
			cerca[id] = [d, pos]
	for id in _bucles.keys():
		if not cerca.has(id):
			_bucles[id].queue_free()
			_bucles.erase(id)
	for id in cerca:
		if not _bucles.has(id):
			var p := AudioStreamPlayer2D.new()
			p.bus = "Efectos"
			p.stream = stream(id, randi() % 4)
			p.volume_db = BUCLES[id]
			p.max_distance = 18.0 * PPM
			p.attenuation = 1.5
			add_child(p)
			_bucles[id] = p
			if not mudo:
				p.play()
		_bucles[id].position = _pantalla(cerca[id][1] - oyente)

## Ambiente de la capa con fundido cruzado (el volumen se mueve en _process).
func _capa(capa: String, id: String, vol: float) -> void:
	var c: Dictionary = _capas[capa]
	if id != c["id"]:
		c["id"] = id
		c["i"] = 1 - int(c["i"])
		var p: AudioStreamPlayer = c["p"][c["i"]]
		p.stop()
		p.stream = stream(id) if id != "" else null
		p.volume_db = -50.0
		if p.stream != null and not mudo:
			p.play()
	c["vol"] = float(BUCLES.get(id, -60.0)) + vol

func ambiente_actual(capa: String = "base") -> String:
	return _capas[capa]["id"]

## Qué toca sonar: combate > noche con amenaza > noche > día (dos piezas que se turnan).
func _clase_pedida(activa: bool) -> String:
	if not activa:
		return ""
	if reloj < _combate_hasta:
		return "combate"
	if es_noche(_main.world):
		return "tensa" if reloj < _amenaza_hasta else "noche"
	return "dia"

static func _clase(id: String) -> String:
	match id:
		"musica_combate":
			return "combate"
		"musica_noche_tensa":
			return "tensa"
		"musica_noche":
			return "noche"
	return "dia"

func _musica_paso(delta: float, activa: bool) -> void:
	var clase := _clase_pedida(activa)
	if musica_id != "":
		var fuera := clase != _clase(musica_id)
		# el combate entra y corta deprisa; lo demás, con calma
		var fundido := 1.0 if clase == "combate" else 4.0
		_musica_vol = move_toward(_musica_vol, 0.0 if fuera else 1.0, delta / fundido)
		_musica.volume_db = float(MUSICA[musica_id]) + linear_to_db(maxf(_musica_vol, 0.001))
		var fin := reloj >= _musica_fin
		if fin or (fuera and _musica_vol <= 0.0):
			_musica.stop()
			musica_id = ""
			_musica_espera = randf_range(45.0, 110.0) if fin else 10.0
			if clase == "combate" or (clase == "tensa" and fuera):
				_musica_espera = 0.0      # la tensión no espera
			elif clase == "tensa":
				_musica_espera = randf_range(8.0, 20.0)
		return
	if not activa:
		_musica_espera = 8.0
		return
	_musica_espera -= delta
	if clase == "tensa" and _clase_antes != "tensa":
		_musica_espera = minf(_musica_espera, 0.0)
	_clase_antes = clase
	if clase == "combate":
		_musica_espera = 0.0
	if _musica_espera <= 0.0:
		match clase:
			"combate":
				empezar_musica("musica_combate")
				_musica_vol = 0.5
			"tensa":
				empezar_musica("musica_noche_tensa")
			"noche":
				empezar_musica("musica_noche")
			_:
				empezar_musica(["musica_exploracion_dia", "musica_exploracion_tarde"][_turno % 2])
		_turno += 1

func empezar_musica(id: String) -> void:
	var s := stream(id)
	if s == null:
		return
	musica_id = id
	_musica.stream = s
	_musica_vol = 0.0
	_musica.volume_db = -60.0
	_musica_fin = reloj + s.get_length()
	if not mudo:
		_musica.play()

func _process(delta: float) -> void:
	reloj += delta
	for s in _pendientes.duplicate():
		if reloj >= s[0]:
			_pendientes.erase(s)
			play(s[1], s[2])
	var activa := is_instance_valid(_main) and reloj - _visto < 0.5 and hay_oyente
	_musica_paso(delta, activa)
	for c in _capas.values():
		for i in 2:
			var p: AudioStreamPlayer = c["p"][i]
			if p.stream == null:
				continue
			var meta: float = c.get("vol", -60.0) if activa and i == c["i"] else -60.0
			p.volume_db = move_toward(p.volume_db, meta, delta * 18.0)
			if p.volume_db <= -59.0 and meta <= -59.0:
				p.stop()
				p.stream = null
				if i == c["i"]:
					c["id"] = ""
	if not activa:
		for id in _bucles:
			_bucles[id].queue_free()
		_bucles.clear()
		_trabajo.stop()
		_trabajo.stream = null
		if not is_instance_valid(_main):
			_jugadores.clear()
