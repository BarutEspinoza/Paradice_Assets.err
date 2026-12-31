# © 2026 Byleem Codex.
class_name FactionView
extends Node3D
## Lo que se ve de las facciones en cada equipo: su campamento (estandarte, tiendas, enseres, gente y fuego) y el
## banderín de sus atacantes. Solo dibujo, con lo que ya hay replicado en world.factions.

const DIBUJO_M := 90.0
## [qué, dx, dz] alrededor de la fogata
const PLANTA := [["estandarte", -2.6, -1.8], ["tienda", 2.8, -2.4], ["tienda", -3.6, 1.6], ["enseres", 3.2, 1.2]]
const GENTE := [[1.5, 0.3], [-1.3, 0.9], [0.3, -1.6], [-0.6, 2.3]]

var owner_node: Factions
var camps: Dictionary = {}     # id -> {pos, people, actors: [[actor, x, z, qué]]}
var flags: Dictionary = {}     # id de enemigo -> [actor, facción]

func clear() -> void:
	for id in camps:
		_drop(id)
	camps.clear()
	for id in flags:
		flags[id][0].queue_free()
	flags.clear()

func _drop(id: String) -> void:
	for e in camps[id]["actors"]:
		e[0].queue_free()

func _actor(info: Dictionary) -> SpriteActor:
	var a := SpriteActor.new()
	add_child(a)
	a.setup(info, PackDB.get_instance().px_per_m)
	return a

func _place(a: Node3D, x: float, z: float, up: float = 0.0) -> void:
	var w := owner_node.world
	a.position = Vector3(x - w.origin_x, w.wg.ground_h(x, z) + up, z - w.origin_z)

## Los dibujos se hacen de uno en uno, uno por fotograma, para no dar un tirón al llegar. true = ya están todos.
func _draw_one(id: String, people: int) -> bool:
	var want: Array = ["estandarte", "tienda", "enseres"]
	for i in clampi(people, 1, GENTE.size()):
		want.append("figura_%d" % i)
	for what in want:
		if not FactionArt.ready(what, id):
			FactionArt.info(what, id)
			return false
	return true

func _build(id: String, pos: Vector2, people: int) -> Dictionary:
	var actors: Array = []
	for p in PLANTA:
		var a := _actor(FactionArt.info(p[0], id))
		a.yaw = {"estandarte": 0.0, "enseres": 0.8}.get(p[0], atan2(-p[1], -p[2]))
		actors.append([a, pos.x + p[1], pos.y + p[2], p[0]])
	for i in clampi(people, 1, GENTE.size()):
		var a := _actor(FactionArt.info("figura_%d" % i, id))
		a.yaw = atan2(-GENTE[i][0], -GENTE[i][1])
		a.t = i * 0.37
		actors.append([a, pos.x + GENTE[i][0], pos.y + GENTE[i][1], "figura"])
	var w := owner_node.world
	if w.pack.sprites.has("lit_campfire"):
		actors.append([w._new_actor("lit_campfire", self), pos.x, pos.y, "fuego"])
	return {"pos": pos, "people": people, "actors": actors}

func _process(delta: float) -> void:
	if owner_node == null or owner_node.world == null or not owner_node.world.started or owner_node.world.wg == null:
		return
	var w := owner_node.world
	var here := Vector2(w.focus_x, w.focus_z)
	for id in camps.keys():
		var g: Dictionary = owner_node.groups.get(id, {})
		if g.is_empty() or g["pos"] != camps[id]["pos"] or int(g["people"]) != camps[id]["people"] or here.distance_to(g["pos"]) > DIBUJO_M:
			_drop(id)
			camps.erase(id)
	for id in owner_node.groups:
		var g: Dictionary = owner_node.groups[id]
		if not camps.has(id) and here.distance_to(g["pos"]) <= DIBUJO_M:
			if not _draw_one(id, int(g["people"])):
				break
			camps[id] = _build(id, g["pos"], int(g["people"]))
	for id in camps:
		var built := not w.get_bld(Vector2i(floori(camps[id]["pos"].x), floori(camps[id]["pos"].y))).is_empty()
		for e in camps[id]["actors"]:
			if e[3] == "fuego":
				e[0].visible = not built       # la fogata de verdad ya se dibuja sola
			_place(e[0], e[1], e[2])
			e[0].update(delta, w.cam_yaw)
	_draw_flags(delta)

## Banderín del color de su facción a la espalda de cada atacante.
func _draw_flags(delta: float) -> void:
	var w := owner_node.world
	var want: Dictionary = owner_node.troops()
	for id in flags.keys():
		if not want.has(id) or not w.enemies.list.has(id) or flags[id][1] != want[id]:
			flags[id][0].queue_free()
			flags.erase(id)
	for id in want:
		var e: Variant = w.enemies.list.get(id)
		if e == null:
			continue
		if not flags.has(id):
			flags[id] = [_actor(FactionArt.info("banderin", want[id])), want[id]]
		var a: SpriteActor = flags[id][0]
		var at: Vector3 = e.position
		a.visible = e.visible and not e.state in ["dead", "down"]
		a.position = at + Vector3(-cos(w.cam_yaw) * 0.25, 0.95, sin(w.cam_yaw) * 0.25)
		a.yaw = w.cam_yaw
		a.update(delta, w.cam_yaw)
