# © 2026 Byleem Codex.
class_name UISlot
extends Button
## Casilla de 56 px: icono, cantidad, tecla y durabilidad. Se arrastra con el ratón o se coge y deja.

const SIZE := 56.0

var where := "inv"
var index := 0
var data: Variant = null
var key := ""
var ghost := ""                # icono apagado cuando está vacía (armadura)
var lit := false               # elegida (barra rápida o cogida)
var owner_screen: Object       # recibe press(slot, half, quick) y drop(desde, hasta)

static var _styles: Dictionary = {}

static func _style(name: String) -> StyleBoxTexture:
	if not _styles.has(name):
		_styles[name] = UIKit.box(name, 1.5, 6)
	return _styles[name]

static func make(parent: Node, x: float, y: float, p_where: String, p_index: int, p_data: Variant, p_owner: Object = null) -> UISlot:
	var s := UISlot.new()
	s.where = p_where
	s.index = p_index
	s.data = p_data
	s.owner_screen = p_owner
	s.focus_mode = Control.FOCUS_ALL if p_owner != null else Control.FOCUS_NONE
	parent.add_child(s)
	UIKit.at(s, x, y, SIZE, SIZE)
	return s

func _init() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	theme = UIKit.theme()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func ref() -> Array:
	return [where, index]

func set_data(v: Variant, p_lit: bool) -> void:
	data = v
	lit = p_lit
	tooltip_text = "" if v == null else Slots.tooltip(v)
	queue_redraw()

func _ready() -> void:
	set_data(data, lit)

static func _text(ci: CanvasItem, s: String, pos: Vector2, size_px: int) -> void:
	var f := UIKit.font()
	ci.draw_string_outline(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 3, Color.BLACK)
	ci.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color.WHITE)

func _draw() -> void:
	var on := lit or has_focus()
	draw_style_box(_style("slot_foco" if on else "slot"), Rect2(0, 0, SIZE, SIZE))
	if on:
		draw_rect(Rect2(-2, -2, SIZE + 4, SIZE + 4), UIKit.GOLD, false, 3.0)
	if data != null:
		draw_texture_rect(UIKit.icon(data["id"]), Rect2(4, 4, 48, 48), false)
		if int(data["n"]) > 1:
			var n := str(int(data["n"]))
			var w := UIKit.font().get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_text(self, n, Vector2(SIZE - 5 - w, SIZE - 5), 14)
		if data.has("d") and Economy.max_dur(data["id"]) > 0 and int(data["d"]) < Economy.max_dur(data["id"]):
			var f := clampf(float(data["d"]) / Economy.max_dur(data["id"]), 0.0, 1.0)
			draw_rect(Rect2(7, SIZE - 9, 42, 3), Color.BLACK)
			draw_rect(Rect2(7, SIZE - 9, 42 * f, 3), Color(1, 0.35, 0.25).lerp(Color(0.4, 0.9, 0.35), f))
	elif ghost != "":
		draw_texture_rect(UIKit.art(ghost), Rect2(4, 4, 48, 48), false, Color(0.45, 0.42, 0.4, 0.4))
	if key != "":
		_text(self, key, Vector2(4, 13), 12)

func _make_custom_tooltip(for_text: String) -> Object:
	var l := Label.new()
	l.theme = UIKit.theme()
	l.text = for_text
	l.add_theme_color_override("font_color", UIKit.LIGHT)
	l.add_theme_font_size_override("font_size", 14)
	return l

func _gui_input(ev: InputEvent) -> void:
	if owner_screen == null or not (ev is InputEventMouseButton) or not ev.pressed:
		return
	if ev.button_index == MOUSE_BUTTON_RIGHT:
		owner_screen.press(self, true, false)
		accept_event()
	elif ev.button_index == MOUSE_BUTTON_LEFT and ev.shift_pressed:
		owner_screen.press(self, false, true)
		accept_event()

func _pressed() -> void:
	if owner_screen != null:
		owner_screen.press(self, false, false)

func _get_drag_data(_at: Vector2) -> Variant:
	if owner_screen == null or data == null:
		return null
	var t := TextureRect.new()
	t.texture = UIKit.icon(data["id"])
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(48, 48)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_drag_preview(t)
	return {"ref": ref()}

func _can_drop_data(_at: Vector2, d: Variant) -> bool:
	return owner_screen != null and d is Dictionary and d.has("ref")

func _drop_data(_at: Vector2, d: Variant) -> void:
	owner_screen.drop(d["ref"], ref())
