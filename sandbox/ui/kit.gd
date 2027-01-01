# © 2026 Byleem Codex.
class_name UIKit
extends RefCounted
## Estilo pixel de los bocetos (docs/ux/bocetos, lienzo 1280×720): fuentes, marcos, botones, casillas y glifos.

const BASE := Vector2(1280, 720)
const INK := Color("3a2414")
const MUTED := Color("7a5a3a")
const LIGHT := Color("f6e3b4")
const CREAM := Color("fff3d0")
const OK := Color("3f6d1e")
const BAD := Color("a82c20")
const GOLD := Color("ffde5a")
const PAD_NAMES := ["A", "B", "X", "Y", "LB", "RB", "LT", "RT", "R3", "Start", "View", "Cruceta"]
const PAD_COLORS := {"A": Color("3f8f3a"), "B": Color("b23a32"), "X": Color("2f62b0"), "Y": Color("b58a14")}
const ICONS := {"tronco": "tronco", "piedra": "piedra", "bayas": "bayas", "tablones": "tablas", "cuerda": "cuerda", "lingote_hierro": "hierro",
	"lingote_cobre": "cobre", "carbon": "carbon", "piel": "cuero", "antorcha": "antorcha", "pan": "pan", "hacha_piedra": "hacha_p",
	"hacha_hierro": "hacha", "pico_piedra": "pico", "pala_madera": "pala", "mochila_basica": "bolsa_1", "mochila_intermedia": "bolsa_2",
	"mochila_viajero": "bolsa_3", "cofre": "cofre", "mesa_trabajo": "mesa", "casco_bronce": "casco", "casco_hierro": "casco",
	"gorro_cuero": "gorro", "peto_cuero": "peto", "peto_bronce": "peto", "peto_hierro": "placas", "espada_hierro": "espada",
	"espada_bronce": "espada", "escudo_hierro": "escudo", "escudo_madera": "escudo_r", "lanza_piedra": "lanza", "palos": "lena",
	"fogata": "fogata", "yunque": "yunque", "silla": "silla"}

## Alto contraste: marco -> [fondo, borde, grosor]
const HC := {"p_pergamino": ["ffffff", "000000", 6], "p_oscuro": ["000000", "ffffff", 4], "p_madera": ["000000", "ffffff", 4],
	"b_normal": ["000000", "ffffff", 3], "b_foco": ["003a8c", "ffde5a", 4], "b_verde": ["004d00", "ffffff", 3],
	"b_rojo": ["7a0000", "ffffff", 3], "b_no": ["333333", "ffffff", 2]}

## Tamaño de letra con el ajuste de accesibilidad.
static func ts(size: int) -> int:
	return roundi(size * Settings.text_scale())

static var _tex: Dictionary = {}
static var _font: Font
static var _theme: Theme

static func font() -> Font:
	if _font == null:
		var digits: FontFile = load("res://ui/fonts/ParadiceCifras.ttf")
		var main: FontFile = load("res://ui/fonts/PixelifySans-Medium.ttf")
		for f in [digits, main]:
			f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			f.hinting = TextServer.HINTING_NONE
			f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		digits.fallbacks = [main]
		_font = digits
	return _font

## Imagen de ui/art ampliada `scale` veces (píxeles enteros).
static func art(name: String, scale: float = 1.0) -> Texture2D:
	var key := "%s@%s" % [name, scale]
	if not _tex.has(key):
		var src: Texture2D = load("res://ui/art/%s.png" % name)
		if scale == 1.0:
			_tex[key] = src
		else:
			var img := src.get_image()
			img.decompress()
			img.resize(roundi(img.get_width() * scale), roundi(img.get_height() * scale), Image.INTERPOLATE_NEAREST)
			_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]

static func icon(item: String) -> Texture2D:
	if ICONS.has(item):
		return art("ic_" + ICONS[item])
	return ItemIcons.icon(item)

static func box(name: String, scale: float, margin: float, content := Vector2.ZERO) -> StyleBox:
	if Settings.acc("contraste") and HC.has(name):
		var h := flat(Color(HC[name][0]), Color(HC[name][1]), HC[name][2])
		h.content_margin_left = content.x
		h.content_margin_right = content.x
		h.content_margin_top = content.y
		h.content_margin_bottom = content.y
		return h
	var s := StyleBoxTexture.new()
	s.texture = art(name, scale)
	s.set_texture_margin_all(margin)
	s.content_margin_left = content.x
	s.content_margin_right = content.x
	s.content_margin_top = content.y
	s.content_margin_bottom = content.y
	return s

static func flat(bg: Color, border: Color = Color.TRANSPARENT, w: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.anti_aliasing = false
	return s

## Contorno amarillo del elemento enfocado, por fuera del control.
static func ring(grow: int = 4, width: int = 2, col: Color = GOLD) -> StyleBoxFlat:
	var s := flat(Color.TRANSPARENT, col, width)
	s.draw_center = false
	s.set_expand_margin_all(grow)
	return s

static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_fill_theme(_theme)
	return _theme

## Tras cambiar texto o contraste: el mismo tema se rellena de nuevo (los controles vivos se actualizan).
static func refresh_theme() -> void:
	if _theme != null:
		_fill_theme(_theme)

static func _fill_theme(t: Theme) -> void:
	t.default_font = font()
	t.default_font_size = ts(16)
	t.set_color("font_color", "Label", Color.BLACK if Settings.acc("contraste") else INK)
	t.set_constant("line_spacing", "Label", 1)
	for st in [["normal", "b_normal"], ["hover", "b_foco"], ["pressed", "b_foco"], ["disabled", "b_no"]]:
		t.set_stylebox(st[0], "Button", box(st[1], 2, 8, Vector2(10, 4)))
	t.set_stylebox("focus", "Button", ring())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", CREAM)
	t.set_color("font_disabled_color", "Button", Color("d9d0c2"))
	t.set_color("font_shadow_color", "Button", Color("3a2010"))
	t.set_constant("shadow_offset_x", "Button", 2)
	t.set_constant("shadow_offset_y", "Button", 2)
	var input := flat(Color("fbf0cf"), Color("6d4526"), 3)
	input.content_margin_left = 10
	input.content_margin_right = 10
	t.set_stylebox("normal", "LineEdit", input)
	t.set_stylebox("focus", "LineEdit", ring(2, 2))
	t.set_color("font_color", "LineEdit", Color("2c1a0e"))
	t.set_color("caret_color", "LineEdit", Color("2c1a0e"))
	t.set_color("font_placeholder_color", "LineEdit", Color("a08a68"))
	t.set_stylebox("panel", "TooltipPanel", box("p_oscuro", 2, 12, Vector2(14, 10)))
	t.set_color("font_color", "TooltipLabel", LIGHT)
	t.set_font_size("font_size", "TooltipLabel", ts(15))
	var bar := flat(Color("3a2416"), Color("241409"), 3)
	t.set_stylebox("scroll", "VScrollBar", flat(Color(0.23, 0.14, 0.09, 0.25)))
	for g in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(g, "VScrollBar", flat(Color("9a7244")))
	t.set_stylebox("panel", "PopupMenu", bar)

## A = aceptar y B = cancelar en la interfaz (Godot no los trae de serie).
static func ensure_actions() -> void:
	for d in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = d[1]
		if not InputMap.action_has_event(d[0], ev):
			InputMap.action_add_event(d[0], ev)

# ------------------------------------------------------------------ piezas
static func at(c: Control, x: float, y: float, w: float = 0.0, h: float = 0.0) -> Control:
	c.position = Vector2(x, y)
	if w > 0.0 or h > 0.0:
		c.size = Vector2(w, h)
	return c

static func rect(parent: Node, x: float, y: float, w: float, h: float, style: StyleBox) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	at(p, x, y, w, h)
	return p

## Panel con marco (pergamino, madera u oscuro) y placa de título opcional.
static func panel(parent: Node, x: float, y: float, w: float, h: float, title: String = "", kind: String = "pergamino", title_x: float = -1.0) -> Panel:
	var p := rect(parent, x, y, w, h, box("p_" + kind, 2, 12))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	if title != "":
		var tw := font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts(24)).x + 68.0
		var plate := rect(p, roundf((w - tw) / 2.0) if title_x < 0.0 else title_x, -26, tw, 54, box("p_madera", 2, 12))
		var l := label(plate, title, 0, 0, 24, Color("ffe39a"))
		at(l, 0, 10, tw, 32)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shadow(l, Color("2a170c"))
		p.set_meta("title", l)
	return p

static func shadow(l: Control, col: Color, off: int = 2) -> void:
	l.add_theme_color_override("font_shadow_color", col)
	l.add_theme_constant_override("shadow_offset_x", off)
	l.add_theme_constant_override("shadow_offset_y", off)

static func outline(l: Control, size: int = 4, col: Color = Color.BLACK) -> void:
	l.add_theme_color_override("font_outline_color", col)
	l.add_theme_constant_override("outline_size", size)

static func label(parent: Node, text: String, x: float, y: float, size: int = 16, color: Color = INK, width: float = 0.0, align: int = 0) -> Label:
	var l := Label.new()
	if width > 0.0:        # el ajuste de línea va antes del texto: si no, la etiqueta crece y no se puede encoger
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = width
		l.size.x = width
		l.horizontal_alignment = align
	l.text = text
	# con texto grande, lo que cabía en una línea sigue en una línea (nunca más pequeño que de serie)
	var fs := ts(size)
	var room := width
	if room <= 0.0 and parent is Control and (parent as Control).size.x > 0.0:
		room = (parent as Control).size.x - x - 6.0
	if fs > size and room > 0.0 and _wide(text, size) <= room:
		while fs > size and _wide(text, fs) > room:
			fs -= 1
	l.add_theme_font_size_override("font_size", fs)
	if Settings.acc("contraste"):
		if color.get_luminance() >= 0.55:
			outline(l)
		else:
			color = color.darkened(0.35) if color == BAD or color == OK else Color.BLACK
	l.add_theme_color_override("font_color", color)
	l.position = Vector2(x, y)
	parent.add_child(l)
	if width > 0.0:
		l.size.x = width
	return l

static func _wide(text: String, size: int) -> float:
	var w := 0.0
	for line in text.split("\n"):
		w = maxf(w, font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	return w

## Encoge la letra de una etiqueta de varias líneas hasta que quepa en `h` de alto.
static func fit_height(l: Label, h: float, min_size: int) -> void:
	var fs := l.get_theme_font_size("font_size")
	while fs > min_size and font().get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, fs).y > h:
		fs -= 1
		l.add_theme_font_size_override("font_size", fs)

## kind: "" marrón, "verde", "rojo", "no" (gris, pero pulsable).
static func button(parent: Node, text: String, x: float, y: float, w: float, h: float, cb: Callable = Callable(), kind: String = "", size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.theme = theme()
	b.focus_mode = Control.FOCUS_ALL
	var fs := ts(size)      # texto grande sin salirse del botón
	while fs > size and font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w - 14.0:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)
	if kind != "":
		var tex := "b_" + kind
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, box(tex, 2, 8, Vector2(6, 2)))
	elif h < 40:
		for st in ["normal", "hover", "pressed", "disabled"]:
			var tn: String = {"normal": "b_normal", "hover": "b_foco", "pressed": "b_foco", "disabled": "b_no"}[st]
			b.add_theme_stylebox_override(st, box(tn, 2, 8, Vector2(4, 0)))
	b.clip_text = true
	parent.add_child(b)
	at(b, x, y, w, h)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

## Tarjeta seleccionable (personajes, mundos, recetas).
static func card(parent: Node, x: float, y: float, w: float, h: float, cb: Callable, selected: bool = false) -> Button:
	var b := Button.new()
	b.theme = theme()
	var sb := flat(Color("ffefb0") if selected else Color("f5e6bd"), Color("4a2a12") if selected else Color("9a7244"), 3)
	for st in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_stylebox_override("focus", ring(3, 3, Color("e2a51c")))
	if selected:
		var r := ring(3, 3, Color("e2a51c"))
		var mark := rect(b, 0, 0, w, h, r)
		mark.show_behind_parent = false
	parent.add_child(b)
	at(b, x, y, w, h)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

static func picture(parent: Node, tex: Texture2D, x: float, y: float, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	at(t, x, y, w, h)
	return t

static func tiled(parent: Node, name: String, x: float, y: float, w: float, h: float) -> TextureRect:
	var t := picture(parent, art(name, 2), x, y, w, h)
	t.stretch_mode = TextureRect.STRETCH_TILE
	return t

static func full(parent: Node, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	parent.add_child(r)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r

# ------------------------------------------------------------------ glifos
## Partes: ["gp", "A"] botón de mando, ["k", "Esc"] tecla, ["t", "Elegir"] texto. Devuelve el ancho.
static func draw_parts(ci: CanvasItem, parts: Array, x: float, y: float, size: int = 14, color: Color = Color.WHITE, draw: bool = true, shade: Color = Color.BLACK) -> float:
	var f := font()
	var cx := x
	for p in parts:
		var s: String = p[1]
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		match p[0]:
			"gp":
				var w := maxf(22.0, tw + 8.0)
				if draw:
					ci.draw_circle(Vector2(cx + w / 2.0, y + 11), 11, Color.BLACK)
					ci.draw_circle(Vector2(cx + w / 2.0, y + 11), 9, PAD_COLORS.get(s, Color("222222")))
					if w > 22.0:
						ci.draw_rect(Rect2(cx + 4, y, w - 8, 22), Color.BLACK)
						ci.draw_rect(Rect2(cx + 4, y + 2, w - 8, 18), Color("222222"))
					ci.draw_string(f, Vector2(cx + (w - tw) / 2.0, y + 16), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
				cx += w + 5.0
			"k":
				var w := maxf(22.0, tw + 14.0)
				if draw:
					ci.draw_rect(Rect2(cx, y, w, 22), Color("2c1a0e"))
					ci.draw_rect(Rect2(cx + 2, y + 2, w - 4, 16), Color("f6e9c6"))
					ci.draw_string(f, Vector2(cx + (w - tw) / 2.0, y + 15), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("2c1a0e"))
				cx += w + 5.0
			_:
				var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
				if draw:
					if shade.a > 0.0:
						ci.draw_string(f, Vector2(cx + 2, y + 18), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, shade)
					ci.draw_string(f, Vector2(cx, y + 16), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
				cx += w + 5.0
	return cx - x - 5.0

## Glifo de la tecla o del botón según el último dispositivo usado.
static func glyph(kb: String, pad: String) -> Array:
	if InputHints.gamepad:
		return ["gp", pad] if pad != "" else []
	return ["k", kb] if kb != "" else []

## Sonido opcional: usa el autoload "Sonido" solo si existe.
static func sound(id: String) -> void:
	var n := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sonido")
	if n != null:
		n.play(id)
