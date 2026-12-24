# © 2026 Byleem Codex.
class_name GamePanel
extends UIScreen
## Panel dentro de la partida: se reconstruye cuando cambia lo que enseña y conserva el foco.

var ui: EcoUI
var marks: Dictionary = {}       # clave -> control (para recuperar el foco)
var want := ""                   # clave que debe quedar enfocada
var held: Array = []             # casilla cogida [lugar, índice]
var held_half := false
var _sig := ""
var _t := 0.0

func setup(p_ui: EcoUI) -> void:
	ui = p_ui
	visible = false

## Estado que, si cambia, obliga a reconstruir.
func signature() -> String:
	return ""

func build_content() -> void:
	pass

func default_key() -> String:
	return ""

func rebuild(force: bool = true) -> void:
	if ui.main.local_player == null:
		return
	var sig := signature()
	if not force and sig == _sig:
		return
	_sig = sig
	var key := want
	if key == "" and is_inside_tree():
		var f := get_viewport().gui_get_focus_owner()
		for k in marks:
			if is_instance_valid(marks[k]) and marks[k] == f:
				key = k
	want = ""
	clear()
	marks = {}
	backdrop("", 0.55)
	build_content()
	if not marks.has(key) or (marks[key] is Button and marks[key].disabled):
		key = default_key()
	first = marks.get(key, null)
	focus_first()

func open_panel() -> void:
	held = []
	_sig = ""
	marks = {}
	want = default_key()
	visible = true
	rebuild()

func close_panel() -> void:
	held = []
	visible = false

func _process(delta: float) -> void:
	if not visible:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		if not get_viewport().gui_is_dragging():
			rebuild(false)

func _world() -> World:
	return ui.world

func _inv() -> Dictionary:
	var i: Dictionary = ui.world.my_inv
	if not i.has("s"):
		return {"s": [], "bag": "", "sel": 0, "res": {}}
	return i

## Cofre abierto (casilla); Vector2i.ZERO si no hay.
func box_tile() -> Vector2i:
	return Vector2i.ZERO

func box_data() -> Dictionary:
	return {}

func press(slot: UISlot, half: bool, quick: bool) -> void:
	want = _slot_key(slot.ref())
	if quick:
		held = []
		quick_move(slot.ref())
	elif held.is_empty():
		if slot.data != null:
			held = slot.ref()
			held_half = half
	else:
		if held != slot.ref():
			transfer(held, slot.ref(), held_half or half)
		held = []
	rebuild()

func drop(from: Array, to: Array) -> void:
	held = []
	want = _slot_key(to)
	transfer(from, to, false)
	rebuild()

func transfer(from: Array, to: Array, half: bool) -> void:
	var t := box_tile()
	UIKit.sound("inventario_mover")
	ui.world.eco.ask("srv_box", [t.x, t.y, from[0], from[1], to[0], to[1], half])

func quick_move(from: Array) -> void:
	transfer(from, ["quick", 0], false)

static func _slot_key(r: Array) -> String:
	return "%s%d" % [r[0], r[1]]

func slot(parent: Node, x: float, y: float, where: String, i: int, v: Variant) -> UISlot:
	var s := UISlot.make(parent, x, y, where, i, v, self)
	s.lit = held == [where, i]
	marks[_slot_key([where, i])] = s
	return s

func focused_slot() -> UISlot:
	return get_viewport().gui_get_focus_owner() as UISlot

## Teclas y botones propios del panel; true = consumido.
func handle(_ev: InputEvent) -> bool:
	return false

## Inventario base, mochila (recuadro a trazos) y barra rápida, como en los bocetos 09 y 11.
func draw_bags(p: Control, x: float, y: float, hot_y: float, hot_title: String, gap: float = 28.0) -> void:
	var inv := _inv()
	var s: Array = inv["s"]
	var base := int(Economy.data["inventario"]["base"])
	UIKit.label(p, "Inventario (%d)" % base, x, y, 18)
	for i in base:
		var j := Inv.HOTBAR + i
		slot(p, x + (i % 3) * 60, y + 30 + (i / 3) * 60, "inv", j, s[j] if j < s.size() else null)
	var extra := s.size() - Inv.HOTBAR - base
	if extra > 0:
		var bx := x + 176 + gap
		UIKit.label(p, "Mochila (+%d)" % extra, bx, y, 18)
		dashed(p, bx - 7, y + 23, 190, ceili(extra / 3.0) * 60 + 10)
		for i in extra:
			var j := Inv.HOTBAR + base + i
			slot(p, bx + (i % 3) * 60, y + 30 + (i / 3) * 60, "inv", j, s[j])
	UIKit.label(p, hot_title, x, hot_y, 18)
	for i in Inv.HOTBAR:
		var sl := slot(p, x + i * 60, hot_y + 30, "inv", i, s[i] if i < s.size() else null)
		sl.key = str(i + 1)

static func dashed(p: Control, x: float, y: float, w: float, h: float, col := Color("9a7244")) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	UIKit.at(c, x, y, w, h)
	c.draw.connect(func():
		for e in [[Vector2(0, 0), Vector2(w, 0)], [Vector2(w, 0), Vector2(w, h)], [Vector2(w, h), Vector2(0, h)], [Vector2(0, h), Vector2(0, 0)]]:
			c.draw_dashed_line(e[0], e[1], col, 3.0, 8.0, false))
