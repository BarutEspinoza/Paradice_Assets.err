# © 2026 Byleem Codex.
class_name Animal
extends Node3D
## Un animal (hijo de World, grupo "animal"). El servidor lleva su vida (AnimalDirector); todos lo dibujan.
## Contrato: kind, young, state, health, combat_pos().

var director: AnimalDirector
var id := 0
var kind := "vaca"
var young := false
var state := "idle"           # idle, walk, eat, sleep, follow, flee
var health := "sano"          # sano, hambre, enfermo, moribundo
var yaw := 0.0
var moving := false
var st := Movement.State.new()

# vida (solo servidor; se guarda)
var tamed := false
var reserve := 0.0            # días de comida en el cuerpo
var starve := 0.0             # días sin comer
var sick := false
var care := -1.0              # días de cuidado desde el forraje enriquecido (-1 = sin cuidar)
var water := 0.0              # días de agua en el cuerpo
var age_d := 0.0              # días de la cría
var preg := -1.0              # días que faltan para el parto (-1 = no)
var preg_kind := ""
var cool := 0.0               # descanso antes de volver a criar
var prod: Dictionary = {}     # producto -> días acumulados
var ready_items: Dictionary = {}  # producto -> cantidad lista
var work: Variant = null      # Vector2i del edificio al que está asignado
var leader := 0               # peer que lo lleva con lazo (también en clientes)

# comportamiento (solo servidor)
var home := Vector2.ZERO
var goal := Vector2.ZERO
var path: Array = []
var think_t := 0.0
var wait_t := 0.0
var t := 0.0
var scared_from := Vector2.INF

# dibujo
var actor: SpriteActor
var mark: Label3D             # nombre y estado, al lado
var badge: Sprite3D            # icono de hambre o enfermedad, desde más lejos
static var _badges: Dictionary = {}
var _drawn_young := false
var _ax := INF                # posición dibujada, en float64
var _ay := 0.0
var _az := 0.0

func setup(p_director: AnimalDirector, p_id: int, p_kind: String, p_young: bool) -> void:
	director = p_director
	id = p_id
	kind = p_kind
	young = p_young
	name = "Animal%d" % id
	st.can_swim = false
	add_to_group(AnimalDirector.GROUP)

func _ready() -> void:
	mark = Label3D.new()
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.pixel_size = 0.01
	mark.font_size = 28
	mark.outline_size = 12
	mark.visible = false
	add_child(mark)
	Lights.above_night(mark)
	badge = Sprite3D.new()
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.no_depth_test = true
	badge.shaded = false
	badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	badge.pixel_size = 1.0 / PackDB.get_instance().px_per_m
	badge.visible = false
	add_child(badge)
	Lights.above_night(badge)
	_dress()

func _dress() -> void:
	if actor != null:
		actor.queue_free()
	_drawn_young = young
	actor = SpriteActor.new()
	add_child(actor)
	var info := AnimalArt.info(kind, young)
	actor.setup(info, PackDB.get_instance().px_per_m)
	mark.position = Vector3(0, float(info.get("top_m", 1.0)) + 1.05, 0)
	badge.position = Vector3(0, float(info.get("top_m", 1.0)) + 0.45, 0)

## Lo pone de golpe en otro sitio (traslado con su dueño): allí queda su casa.
func move_to(x: float, z: float) -> void:
	Movement.place(director.world.wg, st, x, z)
	home = Vector2(x, z)
	goal = home
	path = []
	moving = false

func combat_pos() -> Vector2:
	return Vector2(st.x, st.z)

func combat_radius() -> float:
	return float(AnimalDirector.species(kind)["radio"])

## Solo el zorro está en los objetivos de combate: un golpe lo espanta.
func take_hit(_dmg: float, _attacker: int, from: Vector2) -> void:
	scared_from = from

func tile() -> Vector2i:
	return Vector2i(floori(st.x), floori(st.z))

func anim_name() -> String:
	if moving:
		return "andar"
	if health in ["enfermo", "moribundo"]:
		return "enfermo"
	if state == "eat":
		return "comer"
	return "dormir" if state == "sleep" else "reposo"

func draw(delta: float, server: bool) -> void:
	if young != _drawn_young:
		_dress()
	if server or _ax == INF or Vector3(st.x - _ax, st.y - _ay, st.z - _az).length() > 4.0:
		_ax = st.x
		_ay = st.y
		_az = st.z
	else:
		var k := minf(1.0, delta * 10.0)
		_ax = lerpf(_ax, st.x, k)
		_ay = lerpf(_ay, st.y, k)
		_az = lerpf(_az, st.z, k)
	var w := director.world
	position = Vector3(_ax - w.origin_x, _ay, _az - w.origin_z)
	actor.yaw = yaw
	actor.play(anim_name())
	actor.update(delta, w.cam_yaw)
	var far := combat_pos().distance_to(Vector2(w.focus_x, w.focus_z))
	var bad := health != "sano"
	badge.visible = bad and far < AnimalDirector.cfg("aviso_icono_m")
	if badge.visible:
		badge.texture = badge_of(health)
	mark.visible = bad and far < 4.0
	mark.text = "%s: %s" % [kind, health]
	mark.modulate = Color(1.0, 0.85, 0.3) if health == "hambre" else Color(1.0, 0.5, 0.4)

## Iconos de 13 × 13: mata de forraje (hambre), cruz (enfermo) y exclamaciones (moribundo).
static func badge_of(state: String) -> Texture2D:
	if _badges.has(state):
		return _badges[state]
	var img := Image.create_empty(13, 13, false, Image.FORMAT_RGBA8)
	var back := Color({"hambre": "ffd23a", "enfermo": "f4f0e4", "moribundo": "c02c22"}[state])
	for y in 13:
		for x in 13:
			var r := Vector2(x - 6, y - 6).length()
			if r <= 6.4:
				img.set_pixel(x, y, Color("2a170c") if r > 5.4 else back)
	match state:
		"hambre":
			for d in [[3, 5], [6, 3], [9, 5]]:
				img.fill_rect(Rect2i(d[0], d[1], 1, 9 - d[1]), Color("4a6a18"))
			img.fill_rect(Rect2i(3, 9, 7, 1), Color("7a4a18"))
		"enfermo":
			img.fill_rect(Rect2i(5, 2, 3, 9), Color("c02c22"))
			img.fill_rect(Rect2i(2, 5, 9, 3), Color("c02c22"))
		_:
			for x in [4, 7]:
				img.fill_rect(Rect2i(x, 2, 2, 6), Color.WHITE)
				img.fill_rect(Rect2i(x, 9, 2, 2), Color.WHITE)
	_badges[state] = ImageTexture.create_from_image(img)
	return _badges[state]
