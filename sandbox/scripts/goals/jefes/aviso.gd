# © 2026 Byleem Codex.
extends MeshInstance3D
## Avisos en el suelo: contorno rojo de la zona que va a recibir el golpe y relleno que la va llenando.

const STEPS := 28

var boss: Node3D
var _mesh := ImmediateMesh.new()

func _ready() -> void:
	top_level = true
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	m.render_priority = -1
	material_override = m

func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	if boss.shapes.is_empty() or not boss.state in ["aviso", "golpe"]:
		return
	var done := 1.0 if boss.state == "golpe" else clampf(boss.t / maxf(boss.warn_s, 0.1), 0.0, 1.0)
	var fill := Color(1.0, 0.85, 0.2, 0.75) if boss.state == "golpe" else Color(1.0, 0.18, 0.1, 0.34)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in boss.shapes:
		var at := Vector2(s[1], s[2])
		if s[0] == "linea":
			var dir := Vector2(sin(s[4]), cos(s[4]))
			var side := dir.orthogonal() * float(s[6]) / 2.0
			var end := at + dir * float(s[5])
			_quad(at - side, at + side, end - side, end + side, Color(1.0, 0.2, 0.1, 0.16))
			var mid := at + dir * float(s[5]) * done
			_quad(at - side, at + side, mid - side, mid + side, fill)
			for k in [-1.0, 1.0]:
				_line(at + side * k, end + side * k)
			_line(end - side, end + side)
		else:
			var inner := float(s[7]) if s[0] == "anillo" else 0.0
			var outer := float(s[3])
			_ring(at, inner, outer, Color(1.0, 0.2, 0.1, 0.16))
			_ring(at, inner, lerpf(inner, outer, done), fill)
			_ring(at, outer - 0.09, outer, Color(1.0, 0.25, 0.1, 0.95))
			if inner > 0.0:
				_ring(at, inner, inner + 0.09, Color(0.45, 1.0, 0.45, 0.95))
	_mesh.surface_end()

func _v(q: Vector2, c: Color) -> void:
	var w: World = boss.bosses.world
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(Vector3(q.x - w.origin_x, w.wg.ground_h(boss.pos.x, boss.pos.y) + 0.08, q.y - w.origin_z))

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	for q in [a, b, c, b, d, c]:
		_v(q, col)

func _line(a: Vector2, b: Vector2) -> void:
	var side := (b - a).normalized().orthogonal() * 0.05
	_quad(a - side, a + side, b - side, b + side, Color(1.0, 0.25, 0.1, 0.95))

func _ring(at: Vector2, inner: float, outer: float, col: Color) -> void:
	if outer - inner < 0.02:
		return
	for i in STEPS:
		var a := Vector2.from_angle(TAU * i / STEPS)
		var b := Vector2.from_angle(TAU * (i + 1) / STEPS)
		_quad(at + a * inner, at + a * outer, at + b * inner, at + b * outer, col)
