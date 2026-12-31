# © 2026 Byleem Codex.
extends Node3D
## Un jefe (hijo de World). En el anfitrión lleva el combate; en todos los equipos, el dibujo y los avisos.
## Contrato de combate (grupo CombatNet.TARGETS): combat_pos(), combat_radius(), take_hit().

const Sheets := preload("res://scripts/goals/jefes/hojas.gd")
const Aviso := preload("res://scripts/goals/jefes/aviso.gd")
const FIGHTING := ["lucha", "aviso", "golpe", "cambio"]

var bosses: Node
var id := ""
var state := "reposo"            # reposo | lucha | aviso | golpe | cambio | calma | muerto
var hp := 1.0
var max_hp := 1.0
var phase := 1
var pos := Vector2.ZERO
var yaw := 0.0
var t := 0.0                     # segundos en el estado actual
var planted := 0                 # bits de los brotes replantados
var hits := 0
var shapes: Array = []           # avisos en curso: [forma, x, z, radio, ángulo, largo, ancho, interior]
var warn_s := 1.0
var attack := ""                 # nombre del ataque en curso
var fighters: Dictionary = {}    # nombre -> true (solo anfitrión)

var actor: SpriteActor
var _aviso: Node3D
var _cool := 2.0
var _alone := 0.0
var _turn := 0
var _seen_hits := 0
var _flash := 0.0
var _y := 0.0
var _brote_nodes: Array = []
var _spots: Array = []

func setup(p_bosses: Node, p_id: String) -> void:
	bosses = p_bosses
	id = p_id
	name = "Jefe_" + id
	pos = bosses.where(id)
	max_hp = float(bosses.info(id)["vida"])
	hp = max_hp

func _ready() -> void:
	actor = SpriteActor.new()
	add_child(actor)
	actor.setup(Sheets.info(id), PackDB.get_instance().px_per_m)
	actor.spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_aviso = Aviso.new()
	_aviso.boss = self
	add_child(_aviso)

## El que ya estaba a medias (al volver a la vista) empieza de cero.
func wake_up() -> void:
	set_state("reposo")

func set_state(s: String) -> void:
	state = s
	t = 0.0
	bosses.dirty()

func combat_pos() -> Vector2:
	return pos

func combat_radius() -> float:
	return float(bosses.info(id)["radio"])

func targetable() -> bool:
	return state in FIGHTING or state == "reposo"

## Puntos de los brotes: un anillo alrededor de la guarida (solo el espíritu del bosque).
func brotes() -> Array:
	if not _spots.is_empty():
		return _spots
	var n := int(bosses.info(id).get("brotes", 0))
	var at: Vector2 = bosses.where(id)
	var ring: float = bosses.cfg("brote_anillo_m")
	for i in n:
		var q := at + Vector2.from_angle(TAU * i / n + 0.3) * ring
		var k := ring
		while k > 2.0 and not _walkable(q):
			k -= 1.0
			q = at + Vector2.from_angle(TAU * i / n + 0.3) * k
		_spots.append(q)
	return _spots

func _walkable(q: Vector2) -> bool:
	var wg: WorldGen = bosses.world.wg
	var at: Vector2 = bosses.where(id)
	if bosses.info(id).get("agua", false):
		return wg.liquid(q.x, q.y)
	return not wg.liquid(q.x, q.y) and not wg.solid_tile(floori(q.x), floori(q.y)) \
		and absf(wg.ground_h(q.x, q.y) - wg.ground_h(at.x, at.y)) < 0.8

# ------------------------------------------------------------------ anfitrión
func take_hit(dmg: float, attacker: int, _from: Vector2) -> void:
	if not multiplayer.is_server() or not targetable() or state == "cambio" or dmg <= 0.0:
		return
	if state == "reposo":
		_start_fight()
	fighters[bosses.pname(attacker)] = true
	hits += 1
	_damage(dmg)

## Nunca se salta una fase: el daño se corta en el umbral y el jefe cambia.
func _damage(dmg: float) -> void:
	var floor_hp := max_hp * (3 - phase) / 3.0
	hp = maxf(floor_hp, hp - dmg)
	bosses.dirty()
	if hp <= 0.01:
		hp = 0.0
		bosses.fall(self, false)
	elif phase < 3 and hp <= floor_hp + 0.01:
		phase += 1
		_turn = 0
		shapes.clear()
		set_state("cambio")
		_say("%s: fase %d de 3." % [bosses.info(id)["nombre"], phase])

func plant(i: int, peer: int) -> void:
	if state == "reposo":
		_start_fight()
	planted |= 1 << i
	fighters[bosses.pname(peer)] = true
	var n := int(bosses.info(id)["brotes"])
	var done := 0
	for k in n:
		done += (planted >> k) & 1
	_say("Brote replantado (%d de %d)." % [done, n])
	if done >= n:
		phase = 3
		hp = 0.0
		bosses.fall(self, true)
	else:
		_damage(max_hp / n)

func _say(text: String) -> void:
	for p in _arena(bosses._players()):
		bosses.world._to(p.peer_id, "cl_msg", [text])

func _arena(players: Array) -> Array:
	var at: Vector2 = bosses.where(id)
	var r: float = bosses.cfg("arena_m")
	return players.filter(func(p): return Vector2(p.px, p.pz).distance_to(at) <= r)

func _start_fight() -> void:
	_cool = 1.5
	_alone = 0.0
	set_state("lucha")
	var hint: String = bosses.info(id).get("pista", "")
	_say("¡%s despierta!%s" % [bosses.info(id)["nombre"], "" if hint == "" else " " + hint])

## La vida crece con cada jugador que entra (no baja si se va), manteniendo la proporción.
func _scale(n: int) -> void:
	var want: float = float(bosses.info(id)["vida"]) * (1.0 + bosses.cfg("vida_por_jugador") * (n - 1))
	if want > max_hp + 0.1:
		hp *= want / max_hp
		max_hp = want
		bosses.dirty()

func _reset() -> void:
	max_hp = float(bosses.info(id)["vida"])
	hp = max_hp
	phase = 1
	planted = 0
	shapes.clear()
	fighters.clear()
	pos = bosses.where(id)
	_turn = 0
	set_state("reposo")

func step(dt: float, players: Array) -> void:
	t += dt
	if state in ["calma", "muerto"]:
		return
	var here := _arena(players)
	if state == "reposo":
		var at: Vector2 = bosses.where(id)
		for p in here:
			if Vector2(p.px, p.pz).distance_to(at) <= bosses.cfg("despierta_m"):
				_start_fight()
				break
		if state == "reposo":
			return
	if here.is_empty():
		_alone += dt
		shapes.clear()
		if state != "lucha":
			set_state("lucha")
		if _alone >= bosses.cfg("reinicio_s"):
			_reset()
		return
	_alone = 0.0
	_scale(here.size())
	match state:
		"cambio":
			if t >= bosses.cfg("cambio_fase_s"):
				_cool = 0.8
				set_state("lucha")
		"golpe":
			if t >= 0.45:
				shapes.clear()
				set_state("lucha")
		"aviso":
			if t >= warn_s:
				_strike(here)
		"lucha":
			_chase(dt, here)
			_cool -= dt
			if _cool <= 0.0:
				_wind_up(here)

func _nearest(players: Array) -> Player:
	var best: Player = null
	for p in players:
		if best == null or pos.distance_to(Vector2(p.px, p.pz)) < pos.distance_to(Vector2(best.px, best.pz)):
			best = p
	return best

## Se mueve poco: mira y se arrima al más cercano sin alejarse de la guarida.
func _chase(dt: float, players: Array) -> void:
	var p := _nearest(players)
	var to := Vector2(p.px, p.pz) - pos
	yaw = atan2(to.x, to.y)
	if to.length() <= combat_radius() + 1.2:
		return
	var next := pos + to.normalized() * float(bosses.info(id)["velocidad"]) * dt
	if next.distance_to(bosses.where(id)) <= bosses.cfg("correa_m") and _walkable(next):
		pos = next

func _wind_up(players: Array) -> void:
	var list: Array = bosses.info(id)["fases"][phase - 1]["ataques"]
	attack = list[_turn % list.size()]
	_turn += 1
	var a: Dictionary = bosses.info(id)["ataques"][attack]
	var target: Player = players[randi() % players.size()]
	var aim := Vector2(target.px, target.pz)
	var to := aim - pos
	yaw = atan2(to.x, to.y)
	warn_s = float(a["aviso_s"])
	shapes.clear()
	match String(a["en"]):
		"jugador":      # uno sobre cada jugador de la arena
			for p in players:
				shapes.append(_shape(a, Vector2(p.px, p.pz)))
		"lluvia":
			for p in players:
				shapes.append(_shape(a, Vector2(p.px, p.pz)))
			var at: Vector2 = bosses.where(id)
			for i in int(a["n"]):
				shapes.append(_shape(a, at + Vector2.from_angle(randf() * TAU) * randf_range(2.0, bosses.cfg("arena_m") * 0.6)))
		_:
			shapes.append(_shape(a, pos))
	set_state("aviso")

func _shape(a: Dictionary, at: Vector2) -> Array:
	return [a["forma"], at.x, at.y, float(a.get("radio", 0.0)), yaw, float(a.get("largo", 0.0)), float(a.get("ancho", 0.0)),
		float(a.get("interior", 0.0))]

## ¿Está el punto dentro del aviso?
static func inside(s: Array, q: Vector2) -> bool:
	var at := Vector2(s[1], s[2])
	match String(s[0]):
		"linea":
			var dir := Vector2(sin(s[4]), cos(s[4]))
			var along := (q - at).dot(dir)
			return along >= -0.3 and along <= float(s[5]) and absf((q - at).cross(dir)) <= float(s[6]) / 2.0
		"anillo":
			var d := q.distance_to(at)
			return d >= float(s[7]) and d <= float(s[3])
	return q.distance_to(at) <= float(s[3])

func _strike(players: Array) -> void:
	var a: Dictionary = bosses.info(id)["ataques"][attack]
	var mult := float(bosses.world.enemies.rules()["dano"])
	for p in players:
		var q := Vector2(p.px, p.pz)
		if shapes.any(func(s): return inside(s, q)):
			var from := Vector2(shapes[0][1], shapes[0][2]) if String(a["en"]) == "jefe" else pos
			bosses.world.combat.hit_player(p.peer_id, float(a["dano"]) * mult, from)
	# embestida y salto: acaba donde ha golpeado, sin salirse de la correa
	if a.get("salta", false):
		var s: Array = shapes[0]
		var end := Vector2(s[1], s[2])
		if s[0] == "linea":
			end += Vector2(sin(s[4]), cos(s[4])) * float(s[5])
		var at: Vector2 = bosses.where(id)
		end = at + (end - at).limit_length(bosses.cfg("correa_m"))
		if _walkable(end):
			pos = end
	_cool = float(bosses.info(id)["fases"][phase - 1]["cada_s"])
	set_state("golpe")

# ------------------------------------------------------------------ réplica
func row() -> Array:
	return [id, pos.x, pos.y, yaw, state, t, hp, max_hp, phase, planted, hits, attack, warn_s, shapes]

func apply(r: Array) -> void:
	pos = Vector2(r[1], r[2])
	yaw = r[3]
	if state != r[4] or absf(t - float(r[5])) > 0.3:
		t = r[5]
	state = r[4]
	hp = r[6]
	max_hp = r[7]
	phase = r[8]
	planted = r[9]
	hits = r[10]
	attack = r[11]
	warn_s = r[12]
	shapes = r[13]

# ------------------------------------------------------------------ dibujo
func _process(delta: float) -> void:
	var w: World = bosses.world
	if not w.started:
		return
	if not multiplayer.is_server():
		t += delta
	_y = w.wg.ground_h(pos.x, pos.y)
	position = Vector3(pos.x - w.origin_x, _y, pos.y - w.origin_z)
	if hits != _seen_hits:
		_seen_hits = hits
		_flash = 0.15
	_flash = maxf(0.0, _flash - delta)
	actor.yaw = yaw
	var anim := "reposo"
	var fps_frame := int(t * 6.0)
	var frame := int(Time.get_ticks_msec() / 200) % 4
	match state:
		"aviso":
			anim = "aviso"
			frame = mini(int(t / maxf(warn_s, 0.1) * 3.0), 2)
		"golpe":
			anim = "golpe"
			frame = mini(fps_frame, 1)
		"cambio":
			anim = "aviso"
			frame = 1 + fps_frame % 2
		"muerto":
			anim = "caida"
			frame = mini(int(t * 3.0), 3)
		"calma":
			anim = "calma"
	if not actor.has_anim(anim):
		anim = "reposo"
		frame = 0
	actor.show_frame(anim, frame)
	actor.update(delta, w.cam_yaw)
	var tint := Color.WHITE
	if _flash > 0.0:
		tint = Color(1.0, 0.5, 0.5)
	elif state == "aviso":
		tint = Color(1.0, 0.55, 0.45).lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 20.0))
	elif state == "cambio":
		tint = Color(1.0, 0.85, 0.35).lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 14.0))
	elif phase == 3 and state in FIGHTING:
		tint = Color(1.0, 0.86, 0.82)
	actor.spr.modulate = tint
	_draw_brotes()

func _draw_brotes() -> void:
	if not bosses.info(id).has("brotes"):
		return
	var show := state in FIGHTING or state == "reposo" or state == "calma"
	if _brote_nodes.is_empty():
		for i in brotes().size():
			var s := Sprite3D.new()
			s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			s.shaded = false
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			s.pixel_size = 1.0 / PackDB.get_instance().px_per_m
			s.top_level = true
			add_child(s)
			_brote_nodes.append(s)
	var w: World = bosses.world
	for i in _brote_nodes.size():
		var q: Vector2 = brotes()[i]
		var grown: bool = state == "calma" or planted & (1 << i) != 0
		var s: Sprite3D = _brote_nodes[i]
		s.visible = show
		s.texture = Sheets.brote(grown)
		s.global_position = Vector3(q.x - w.origin_x, w.wg.ground_h(q.x, q.y) + s.texture.get_height() * s.pixel_size * 0.5, q.y - w.origin_z)
