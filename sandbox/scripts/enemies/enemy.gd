# © 2026 Byleem Codex.
class_name Enemy
extends Node3D
## Un enemigo (hijo de World). En el servidor lleva la simulación (ver EnemyBrain); en todos los equipos, el dibujo.
## Contrato: grupos "enemy" y (servidor) CombatNet.TARGETS; kind, state, combat_pos().

var director: EnemyDirector
var id := 0
var kind := "limo"
var state := "idle"
var hp := 1.0
var max_hp := 1.0
var yaw := 0.0
var moving := false
var hits := 0                 # golpes recibidos (para el destello, también en clientes)
var blows := 0                # golpes dados (para el fotograma de impacto, también en clientes)
var st := Movement.State.new()
var t := 0.0                  # segundos en el estado actual (servidor)

# memoria (solo servidor)
var home := Vector2.ZERO
var goal := Vector2.ZERO
var speed := 0.0
var target := 0               # peer del jugador que persigue (0 = ninguno)
var last_pos := Vector2.ZERO  # última posición conocida: no sabe más que lo que ha percibido
var seen_at := -100.0
var provoked := false
var cool_until := 0.0
var ignore_until := 0.0
var think_t := 0.0
var wait_t := 0.0
var warned := 0.0             # segundos de aviso del golpe en curso
var hit_done := false
var aim := Vector2.ZERO       # dirección del ataque en curso
var charged := 0.0
var orbit := 1.0
var pack := 0
var squad := 0                # escuadrón de world.squads (0 = ninguno)

# dibujo
var dx := 0.0
var dy := 0.0
var dz := 0.0
var seen_hits := 0
var seen_blows := 0
var anim_t := 0.0             # segundos desde que empezó la animación del estado (dibujo)
var vel := 0.0                # velocidad real medida, m/s (elige andar o correr y el ritmo)
var _drawn_state := ""
var _last_x := INF             # float64: en Vector2 la velocidad medida saltaría lejos del origen
var _last_z := 0.0
var _strike_t := -1.0         # en "attack": momento del golpe (o del final de la embestida)
var _running := false
var _hop := 0.0               # fase del salto del limo (0..1)
var actor: SpriteActor
var mark: Label3D
var bar: Sprite3D
var _flash := 0.0
var _bar_px := -1
var _art: Dictionary = {}
var _sheet: Dictionary = {}   # ficha de la especie en anim.json
var _clock := 0.0

func setup(p_director: EnemyDirector, p_id: int, p_kind: String) -> void:
	director = p_director
	id = p_id
	kind = p_kind
	name = "Enemy%d" % id
	max_hp = float(EnemyDirector.species(kind)["vida"])
	hp = max_hp
	orbit = 1.0 if id % 2 == 0 else -1.0
	st.can_swim = false
	add_to_group(EnemyDirector.GROUP)

func _ready() -> void:
	var pk := PackDB.get_instance()
	var look: Dictionary = EnemyDirector.species(kind).get("persona", {})
	actor = SpriteActor.new()
	if look.is_empty():
		_art = EnemySheets.info(kind)
		_sheet = EnemySheets.species(kind)
		add_child(actor)
		actor.setup(_art, pk.px_per_m)
		actor.spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS     # la sombra dibujada es translúcida
	else:                      # personas: el mismo dibujo por capas que jugadores y vecinos
		_art = {"top_m": 1.9, "top_aviso_m": 1.9}
		actor.loadout = CharLayers.encode(look["equipo"])
		add_child(actor)
		actor.setup(pk.sprites[look["ropa"]], pk.px_per_m)
	mark = Label3D.new()
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.pixel_size = 0.012
	mark.font_size = 64
	mark.outline_size = 14
	mark.position = Vector3(0, _art["top_m"] + 0.55, 0)
	mark.visible = false
	add_child(mark)
	Lights.above_night(mark)
	bar = Sprite3D.new()
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.no_depth_test = true
	bar.shaded = false
	bar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bar.pixel_size = 1.0 / pk.px_per_m
	bar.position = Vector3(0, _art["top_m"] + 0.2, 0)
	bar.visible = false
	add_child(bar)
	Lights.above_night(bar)

func set_state(s: String) -> void:
	state = s
	t = 0.0
	if director != null:
		director._net_dirty = true

func combat_pos() -> Vector2:
	return Vector2(st.x, st.z)

## Ni caídos ni rendidos: a esos no se les golpea.
func targetable() -> bool:
	return not state in ["dead", "down", "surrender"]

func combat_radius() -> float:
	return float(EnemyDirector.species(kind)["radio"])

func take_hit(dmg: float, attacker: int, from: Vector2) -> void:
	director.hurt(self, dmg, attacker, from)

func sync_pos() -> void:
	dx = st.x
	dy = st.y
	dz = st.z

## Coloca y anima el dibujo (con el origen flotante y el giro de cámara, como los jugadores).
func draw(delta: float, server: bool) -> void:
	_clock += delta
	if server:
		sync_pos()
	else:
		var k := minf(1.0, delta * 14.0)
		if Vector2(st.x - dx, st.z - dz).length() > 4.0:
			k = 1.0
		dx = lerpf(dx, st.x, k)
		dy = lerpf(dy, st.y, k)
		dz = lerpf(dz, st.z, k)
	var w := director.world
	position = Vector3(dx - w.origin_x, dy, dz - w.origin_z)
	_measure(delta)
	if _sheet.is_empty():
		_animate_person(delta)
	else:
		_animate(delta)
	# aviso: rojo que late y «!» sobre la cabeza; «?» mientras sospecha
	var warn := state == "windup"
	var tint := Color.WHITE
	if warn:
		tint = Color(1.0, 0.45, 0.35).lerp(Color.WHITE, 0.5 + 0.5 * sin(_clock * 24.0))
	elif _flash > 0.0:
		tint = Color(1.0, 0.5, 0.5)
	actor.spr.modulate = tint
	var top: float = _art["top_m"]
	if warn and float(_art["top_aviso_m"]) > top + 0.4:
		top = _art["top_aviso_m"]
	mark.position.y = top + 0.55
	mark.visible = warn or state == "alert" or state == "search"
	mark.text = "!" if warn or state == "alert" else "?"
	mark.modulate = Color(1.0, 0.25, 0.15) if warn else Color(1.0, 0.8, 0.2)
	_draw_bar()

## Velocidad sobre el suelo, suavizada (vale igual en anfitrión y cliente).
func _measure(delta: float) -> void:
	if delta > 0.0 and _last_x != INF:
		var moved := Vector2(dx - _last_x, dz - _last_z).length()
		if moved < 2.0:
			vel = lerpf(vel, moved / delta, minf(1.0, delta * 8.0))
	_last_x = dx
	_last_z = dz

## Qué animación toca. Andar o correr según la velocidad, con un margen para no parpadear entre las dos.
func pick_anim() -> String:
	match state:
		"windup", "attack":
			return "atacar"
		"hurt":
			return "herido"
		"dead":
			return "morir"
	if not moving:
		return "reposo"
	return _gait()

func _gait() -> String:
	var anims: Dictionary = _sheet["animaciones"]
	if anims.has("saltar"):
		return "saltar"
	_running = vel > (2.2 if _running else 2.6)
	return "correr" if _running else "andar"

## Fotograma de "atacar" (o "correr" en plena embestida). El aviso va a su ritmo; tras el lanzamiento, el
## fotograma de impacto coincide con el golpe del servidor. La embestida corre hasta tocar o hasta acabarse.
func attack_pose(t: float) -> Array:
	var a: Dictionary = _sheet["animaciones"]["atacar"]
	var fps := float(a["fps"])
	var last := int(a["fotogramas"]) - 1
	var aviso := float(a["aviso_s"])
	var impact := float(a["impacto_s"])
	if state == "windup":
		return ["atacar", mini(int(t * fps + 0.001), int(aviso * fps + 0.001) - 1)]
	var at := aviso + t
	if EnemyDirector.species(kind).get("embiste", false):
		if _strike_t < 0.0 and t >= impact - aviso:
			if moving:
				return ["correr", -1]
			_strike_t = t                     # se acabó la carrera sin tocar a nadie
		if _strike_t >= 0.0:
			at = impact + t - _strike_t
			if at * fps >= last + 1 and moving:
				return ["correr", -1]
		else:
			at = minf(at, impact - 0.001)
	return ["atacar", clampi(int(at * fps + 0.001), 0, last)]

func _animate(delta: float) -> void:
	var fresh := state != _drawn_state
	if fresh:
		_drawn_state = state
		anim_t = 0.0
		_strike_t = -1.0
	else:
		anim_t += delta
	if hits != seen_hits:
		seen_hits = hits
		if state == "hurt":
			anim_t = 0.0          # la hoja "herido" ya trae el destello: sin otro tinte encima
		else:
			_flash = 0.12
	_flash = maxf(0.0, _flash - delta)
	# en el servidor manda el reloj de la simulación
	var t := self.t if director.multiplayer.is_server() and state in EnemyDirector.ATTACKING else anim_t
	if blows != seen_blows:
		seen_blows = blows
		if state == "attack":
			_strike_t = t
	actor.yaw = yaw
	var offset := Vector3.ZERO
	var name := pick_anim()
	var frame := -1
	if name == "atacar":
		var pose := attack_pose(t)
		name = pose[0]
		frame = pose[1]
	elif name == "herido" or name == "morir":
		var a: Dictionary = _sheet["animaciones"][name]
		frame = mini(int(anim_t * float(a["fps"]) + 0.001), int(a["fotogramas"]) - 1)
	if frame >= 0:
		actor.show_frame(name, frame)
	else:
		var a: Dictionary = _sheet["animaciones"][name]
		actor.play(name)
		actor.speed = 1.0
		if a.has("velocidad_m_s"):
			var pace := vel / float(a["velocidad_m_s"])
			# el limo va por saltos: el ritmo se limita y el cuerpo espera en el suelo y avanza en el aire
			actor.speed = clampf(pace, 0.8, 1.6) if name == "saltar" else clampf(pace, 0.5, 2.0)
			if name == "saltar":
				offset = _hop_offset(a)
	actor.position = actor.position.lerp(offset, minf(1.0, delta * 20.0))
	actor.update(delta, director.world.cam_yaw)

func _animate_person(delta: float) -> void:
	if hits != seen_hits:
		seen_hits = hits
		_flash = 0.12
	_flash = maxf(0.0, _flash - delta)
	seen_blows = blows
	actor.yaw = yaw
	if state in ["dead", "down"]:
		actor.show_frame("death", 99)
	else:
		var a := "idle"
		match state:
			"windup", "attack": a = "attack_slash1"
			"hurt": a = "hurt"
			"block": a = "block"
			"surrender": a = "crouch"
			_: a = ("run" if vel > 2.6 else "walk") if moving else "idle"
		actor.play(a if actor.has_anim(a) else "idle")
	actor.update(delta, director.world.cam_yaw)

func _hop_offset(a: Dictionary) -> Vector3:
	var move: Array = a["avance_px"]
	var n := move.size()
	var total := 0.0
	for m in move:
		total += float(m)
	_hop = actor.phase() if actor.anim == "saltar" else 0.0
	var i := int(_hop * n) % n
	var done := 0.0
	for j in i:
		done += float(move[j])
	done = (done + float(move[i]) * (_hop * n - floorf(_hop * n))) / total
	var reach := vel * n / float(a["fps"]) / actor.speed           # metros por salto a este ritmo
	return Vector3(sin(yaw), 0.0, cos(yaw)) * reach * (done - _hop)

func _draw_bar() -> void:
	bar.visible = hp < max_hp and state != "dead"
	if not bar.visible:
		return
	var w := 20
	var px := clampi(ceili(w * hp / max_hp), 0, w)
	if px == _bar_px:
		return
	_bar_px = px
	var img := Image.create_empty(w + 2, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.05, 0.05))
	img.fill_rect(Rect2i(1, 1, px, 2), Color(0.9, 0.22, 0.18))
	bar.texture = ImageTexture.create_from_image(img)
