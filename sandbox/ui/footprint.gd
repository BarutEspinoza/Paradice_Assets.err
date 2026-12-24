# © 2026 Byleem Codex.
class_name Footprint
extends Node3D
## Huella al colocar (boceto 16): casilla rellena verde o roja, rejilla alrededor y rótulo con el tamaño.

var _fill: MeshInstance3D
var _grid: MeshInstance3D
var _label: Label3D

func _init() -> void:
	_fill = _mesh()
	_grid = _mesh()
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font = UIKit.font()
	_label.font_size = 24
	_label.pixel_size = 0.02
	_label.outline_size = 8
	_label.position = Vector3(0, 0.1, 1.2)
	add_child(_label)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(-2, 4):
		var c := i - 0.5
		_quad(st, c - 0.02, -2.5, c + 0.02, 2.5, 0.02)
		_quad(st, -2.5, c - 0.02, 2.5, c + 0.02, 0.02)
	_grid.mesh = st.commit()
	_paint(_grid, Color(1, 1, 1, 0.35))

func _mesh() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	add_child(m)
	return m

static func _quad(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	for v in [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]:
		st.add_vertex(v)

static func _paint(m: MeshInstance3D, col: Color) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = col
	mat.render_priority = 1
	mat.no_depth_test = true
	m.material_override = mat

func show_at(pos: Vector3, label: String, ok: bool) -> void:
	position = pos + Vector3(0, 0.03, 0)
	var col := Color("7ce060") if ok else Color("ff5040")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, -0.5, -0.5, 0.5, 0.5, 0.03)
	_fill.mesh = st.commit()
	_paint(_fill, Color(col, 0.4))
	var edge := SurfaceTool.new()
	edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e in [[-0.56, -0.56, 0.56, -0.46], [-0.56, 0.46, 0.56, 0.56], [-0.56, -0.46, -0.46, 0.46], [0.46, -0.46, 0.56, 0.46]]:
		_quad(edge, e[0], e[1], e[2], e[3], 0.05)
	if _fill.get_child_count() == 0:
		_fill.add_child(MeshInstance3D.new())
	var border: MeshInstance3D = _fill.get_child(0)
	border.mesh = edge.commit()
	_paint(border, col)
	_label.text = "%s 1 × 1 m%s" % [label, "" if ok else " (no cabe)"]
	_label.modulate = Color.WHITE if ok else Color(1, 0.6, 0.55)
