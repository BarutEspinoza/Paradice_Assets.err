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
var mark: Label3D
var _drawn_young := false
var _at := Vector3.INF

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
	mark.font_size = 48
	mark.outline_size = 12
	mark.visible = false
	add_child(mark)
	Lights.above_night(mark)
	_dress()

func _dress() -> void:
	if actor != null:
		actor.queue_free()
	_drawn_young = young
	actor = SpriteActor.new()
	add_child(actor)
	var info := AnimalArt.info(kind, young)
	actor.setup(info, PackDB.get_instance().px_per_m)
	mark.position = Vector3(0, float(info.get("top_m", 1.0)) + 0.3, 0)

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
	var want := Vector3(st.x, st.y, st.z)
	if server or _at == Vector3.INF or _at.distance_to(want) > 4.0:
		_at = want
	else:
		_at = _at.lerp(want, minf(1.0, delta * 10.0))
	var w := director.world
	position = Vector3(_at.x - w.origin_x, _at.y, _at.z - w.origin_z)
	actor.yaw = yaw
	actor.play(anim_name())
	actor.update(delta, w.cam_yaw)
	var text := {"hambre": "hambre", "enfermo": "+", "moribundo": "++"}.get(health, "") as String
	mark.visible = text != ""
	mark.text = text
	mark.modulate = Color(1.0, 0.8, 0.2) if health == "hambre" else Color(1.0, 0.3, 0.2)
