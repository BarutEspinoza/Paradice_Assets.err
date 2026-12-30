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

# dibujo
var dx := 0.0
var dy := 0.0
var dz := 0.0
var seen_hits := 0
var actor: SpriteActor
var mark: Label3D
var bar: Sprite3D
var shadow: MeshInstance3D
var _flash := 0.0
var _bar_px := -1
var _art: Dictionary = {}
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
	_art = EnemyArt.info(kind, pk.px_per_m, pk.pitch_deg)
	actor = SpriteActor.new()
	add_child(actor)
	actor.setup(_art, pk.px_per_m)
	shadow = EnemyArt.shadow(float(EnemyDirector.species(kind)["radio"]))
	add_child(shadow)
	mark = Label3D.new()
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.pixel_size = 0.012
	mark.font_size = 64
	mark.outline_size = 14
	mark.position = Vector3(0, _art["top_m"] + 0.55, 0)
	mark.visible = false
	add_child(mark)
	bar = Sprite3D.new()
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.no_depth_test = true
	bar.shaded = false
	bar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bar.pixel_size = 1.0 / pk.px_per_m
	bar.position = Vector3(0, _art["top_m"] + 0.2, 0)
	bar.visible = false
	add_child(bar)

func set_state(s: String) -> void:
	state = s
	t = 0.0
	if director != null:
		director._net_dirty = true

func combat_pos() -> Vector2:
	return Vector2(st.x, st.z)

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
	if hits != seen_hits:
		seen_hits = hits
		_flash = 0.14
	_flash = maxf(0.0, _flash - delta)
	var anim := "idle"
	match state:
		"windup":
			anim = "windup"
		"attack":
			anim = "attack"
		"hurt":
			anim = "hurt"
		"dead":
			anim = "dead"
		_:
			if moving:
				anim = "walk"
	actor.yaw = yaw
	actor.speed = 1.6 if state in ["chase", "flee"] else 1.0
	actor.play(anim)
	actor.update(delta, w.cam_yaw)
	var tex: Texture2D = _art["flash"] if _flash > 0.0 else _art["tex"]
	if actor.spr.texture != tex:
		actor.spr.texture = tex
	# aviso: rojo que late y «!» sobre la cabeza; «?» mientras sospecha
	var warn := state == "windup"
	actor.spr.modulate = Color(1.0, 0.45, 0.35).lerp(Color.WHITE, 0.5 + 0.5 * sin(_clock * 24.0)) if warn else Color.WHITE
	mark.visible = warn or state == "alert" or state == "search"
	mark.text = "!" if warn or state == "alert" else "?"
	mark.modulate = Color(1.0, 0.25, 0.15) if warn else Color(1.0, 0.8, 0.2)
	shadow.visible = state != "dead"
	_draw_bar()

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
