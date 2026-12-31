# © 2026 Byleem Codex.
class_name CaravanasVista
extends Node3D
## Lo que se ve del mundo vivo en cada equipo: carretas con su buey, mesas de fiesta en las plazas y columnas de
## humo en el horizonte. Solo dibujo, con lo que ha llegado del anfitrión y el calendario.

const FEAST := [["mob_table_rect", -2.0, -2.0], ["mob_table_rect", 2.0, -2.0], ["cnt_barrel_wood", -3.5, 0.5],
	["cnt_sack_grain", 3.5, 0.5], ["lit_lantern_iron", -3.0, 3.0], ["lit_lantern_iron", 3.0, 3.0], ["puesto", 0.0, -3.5]]

var owner_node: Caravanas
var carts: Dictionary = {}    # id -> {cart, ox, x, z}
var feasts: Dictionary = {}   # id de pueblo -> [[actor, x, z]]
var smokes: Dictionary = {}   # posición -> Node3D
var _scan := 0.0
var _t := 0.0

func clear() -> void:
	for id in carts:
		_free_cart(carts[id])
	carts.clear()
	for id in feasts:
		for e in feasts[id]:
			e[0].queue_free()
	feasts.clear()
	for k in smokes:
		smokes[k].queue_free()
	smokes.clear()

func _free_cart(e: Dictionary) -> void:
	for k in ["cart", "ox"]:
		if e[k] != null:
			e[k].queue_free()

func _actor(info: Dictionary) -> SpriteActor:
	if info.is_empty():
		return null
	var a := SpriteActor.new()
	add_child(a)
	a.setup(info, PackDB.get_instance().px_per_m)
	return a

func _place(a: Node3D, x: float, z: float) -> void:
	var w := owner_node.world
	a.position = Vector3(x - w.origin_x, w.wg.ground_h(x, z), z - w.origin_z)

func _process(delta: float) -> void:
	if owner_node == null or owner_node.world == null or not owner_node.world.started or owner_node.world.wg == null:
		return
	_t += delta
	_draw_carts(delta)
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.5
		_scan_feasts()
	for id in feasts:
		for e in feasts[id]:
			_place(e[0], e[1], e[2])
			e[0].update(delta, owner_node.world.cam_yaw)
	_draw_smoke()

func _draw_carts(delta: float) -> void:
	var want := {}
	for r in owner_node.seen:
		want[r[0]] = r
	for id in carts.keys():
		if not want.has(id):
			_free_cart(carts[id])
			carts.erase(id)
	for id in want:
		var r: Array = want[id]
		if not carts.has(id):
			carts[id] = {"cart": _actor(FactionArt.info("carreta")), "ox": _actor(AnimalArt.info("buey", false)),
				"x": float(r[1]), "z": float(r[2])}
		var e: Dictionary = carts[id]
		var k := minf(1.0, delta * 6.0)
		var moving: bool = r[3] == "viaje" and Vector2(r[1] - e["x"], r[2] - e["z"]).length() > 0.01
		e["x"] = lerpf(e["x"], r[1], k)
		e["z"] = lerpf(e["z"], r[2], k)
		var d := Vector2(r[4], r[5])
		var yaw := atan2(d.x, d.y)
		if e["cart"] != null:
			e["cart"].yaw = yaw
			e["cart"].play("vacio" if r[3] == "asaltada" else "lleno")
			e["cart"].speed = 1.0 if moving else 0.0
			_place(e["cart"], e["x"], e["z"])
			e["cart"].update(delta, owner_node.world.cam_yaw)
		if e["ox"] != null:
			e["ox"].yaw = yaw
			e["ox"].visible = r[3] != "asaltada"
			e["ox"].play("andar" if moving else "reposo")
			_place(e["ox"], e["x"] + d.x * 1.6, e["z"] + d.y * 1.6)
			e["ox"].update(delta, owner_node.world.cam_yaw)

func _scan_feasts() -> void:
	var w := owner_node.world
	var want := {}
	if owner_node.feast_today():
		for v in w.villages.near(Vector2(w.focus_x, w.focus_z), 90.0):
			want[v["id"]] = v
	for id in feasts.keys():
		if not want.has(id):
			for e in feasts[id]:
				e[0].queue_free()
			feasts.erase(id)
	for id in want:
		if feasts.has(id):
			continue
		var actors: Array = []
		for f in FEAST:
			var at: Vector2 = Vector2(want[id]["plaza"]) + Vector2(0.5 + f[1], 0.5 + f[2])
			if f[0] == "puesto":
				actors.append([_actor(FactionArt.info("puesto")), at.x, at.y])
			elif w.pack.sprites.has(f[0]):
				actors.append([w._new_actor(f[0], self), at.x, at.y])
		feasts[id] = actors

## Columna de bolas de humo. Si el campamento está lejos se dibuja hacia él, a la distancia de dibujo.
func _draw_smoke() -> void:
	var w := owner_node.world
	for k in smokes.keys():
		if not k in owner_node.smoke:
			smokes[k].queue_free()
			smokes.erase(k)
	var here := Vector2(w.focus_x, w.focus_z)
	for s: Vector2 in owner_node.smoke:
		if not smokes.has(s):
			smokes[s] = _column()
		var at: Vector2 = here + (s - here).limit_length(Caravanas.cfg("humo", "dibujo_m"))
		_place(smokes[s], at.x, at.y)
		var i := 0
		for puff: Node3D in smokes[s].get_children():
			var h := fmod(i * 1.3 + _t * 0.6, 7.8)
			puff.position = Vector3(sin(h + i) * 0.3, 1.0 + h, 0.0)
			puff.scale = Vector3.ONE * (0.5 + h * 0.15)
			i += 1

func _column() -> Node3D:
	var n := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.55, 0.55, 0.58, 0.5)
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = mat
	for i in 6:
		var puff := MeshInstance3D.new()
		puff.mesh = mesh
		n.add_child(puff)
	add_child(n)
	return n
