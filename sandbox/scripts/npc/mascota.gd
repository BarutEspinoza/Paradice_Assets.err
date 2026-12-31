# © 2026 Byleem Codex.
class_name NpcPet
extends Node3D
## Perro o gato del pack: ronda su sitio o sigue a quien lo llame. Grupo "pet".

var director: NpcDirector
var id := 0
var kind := "dog"
var owner_name := ""          # a quién sigue ("" = en casa)
var home := Vector2.ZERO
var goal := Vector2.ZERO
var wait_t := 0.0
var yaw := 0.0
var moving := false
var st := Movement.State.new()
var actor: SpriteActor

func setup(p_director: NpcDirector, p_id: int, p_kind: String) -> void:
	director = p_director
	id = p_id
	kind = p_kind
	name = "Pet%d" % id
	add_to_group("pet")

func combat_pos() -> Vector2:
	return Vector2(st.x, st.z)

func _ready() -> void:
	var pk := director.world.pack
	if pk.sprites.has(kind):
		actor = SpriteActor.new()
		add_child(actor)
		actor.setup(pk.sprites[kind], pk.px_per_m)

## Anfitrión.
func step(dt: float) -> void:
	var w := director.world
	var target := goal
	var speed := 1.2
	var p: Player = null
	if owner_name != "":
		for q in w.players_root.get_children():
			if w.names.get(q.peer_id, "") == owner_name:
				p = q
	if p != null:
		target = Vector2(p.px, p.pz)
		speed = 6.0
		if combat_pos().distance_to(target) > 30.0:
			Movement.place(w.wg, st, target.x, target.y)
	else:
		wait_t -= dt
		if wait_t <= 0.0:
			wait_t = randf_range(3.0, 9.0)
			goal = home + Vector2.from_angle(randf() * TAU) * randf_range(0.0, 3.0)
			target = goal
	var v := target - combat_pos()
	moving = v.length() > (1.8 if p != null else 0.3)
	if moving:
		Movement.step(w.wg, st, v.normalized(), false, dt, speed, w.solids_near)
		yaw = atan2(v.x, v.y)

func draw(delta: float) -> void:
	var w := director.world
	visible = Vector2(st.x - w.focus_x, st.z - w.focus_z).length() < 48.0
	if not visible or actor == null:
		return
	position = Vector3(st.x - w.origin_x, st.y, st.z - w.origin_z)
	actor.yaw = yaw
	actor.play("run" if moving and owner_name != "" else ("walk" if moving else "idle"))
	actor.update(delta, w.cam_yaw)

func row() -> Array:
	return [id, kind, st.x, st.y, st.z, yaw, moving, owner_name]
