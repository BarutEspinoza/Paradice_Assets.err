# © 2026 Byleem Codex.
class_name UIMapa
extends Control
## Mapa grande a pantalla completa: solo lo descubierto, por capas, con marcas y compañeros.
## Ratón: arrastrar, rueda (zoom), clic derecho (poner o quitar marca). Mando: stick mueve, LB/RB zoom,
## cruceta arriba/abajo capa, A marca en la cruz, Y tipo, X centrar, B cerrar. Se abre con M o manteniendo View.

const ZOOMS := [0.375, 0.75, 1.5, 3.0, 6.0, 12.0, 24.0, 48.0]     # píxeles por celda
const MARK_NAMES := ["Señal", "Refugio", "Recurso", "Peligro"]
const MARK_COLORS := [Color("e8402c"), Color("ffcc33"), Color("4fc24a"), Color("a05ad8")]
const FOG := Color("2b2118")
const PAN_PX := 600.0
const HOLD_S := 0.45
const BUDGET_US := 5000

var main: Node
var layer := 0
var zoom := 5
var center := Vector2.ZERO          # en celdas, coordenadas de superficie
var mark_type := 0
var _blocks: Dictionary = {}        # Vector3i -> {img, tex, bits}
var _wg: WorldGen
var _hold := -1.0
var _drag := false
var _bar: HBoxContainer
var _layers_shown: Array = []

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	clip_contents = true

func _ready() -> void:
	_bar = HBoxContainer.new()
	_bar.position = Vector2(16, 14)
	_bar.add_theme_constant_override("separation", 8)
	add_child(_bar)

# ------------------------------------------------------------------ abrir y cerrar
func open() -> void:
	if main == null or main.local_player == null or not main.world.started:
		return
	main.ui.close_all()
	main.hud.help_lbl.visible = false
	main.cancel_place()
	visible = true
	_drag = false
	main.local_player.input_enabled = false
	center_on_me()
	_build_bar()

func close() -> void:
	_hold = -1.0
	if not visible:
		return
	visible = false
	if main.local_player != null:
		main.local_player.input_enabled = true

## View del mando: se abre el inventario como siempre; si se mantiene, pasa al mapa.
func arm_hold() -> void:
	_hold = 0.0

func center_on_me() -> void:
	var lp: Player = main.local_player
	var wg: WorldGen = main.world.wg
	var s := wg.to_plane(lp.px, lp.pz, 0)
	center = Vector2(s[0] / Mapa.CELL, s[1] / Mapa.CELL)
	layer = wg.plane_of(lp.px, lp.pz)

## Capas con algo descubierto, más la que se pisa.
func layers() -> Array:
	var res := {main.world.wg.plane_of(main.local_player.px, main.local_player.pz): true}
	for k in main.world.mapa.mine()["blk"]:
		res[k.x] = true
	var keys := res.keys()
	keys.sort()
	return keys

func set_layer(l: int) -> void:
	layer = l
	_build_bar()

func step_layer(d: int) -> void:
	var ls := layers()
	set_layer(ls[clampi(ls.find(layer) + d, 0, ls.size() - 1)])

## Acerca o aleja dejando quieto el punto `at` de la pantalla.
func zoom_by(d: int, at: Vector2) -> void:
	var before := to_cell(at)
	zoom = clampi(zoom + d, 0, ZOOMS.size() - 1)
	center += before - to_cell(at)

func to_cell(at: Vector2) -> Vector2:
	return center + (at - size / 2.0) / ZOOMS[zoom]

func to_screen(cell: Vector2) -> Vector2:
	return size / 2.0 + (cell - center) * ZOOMS[zoom]

## Pone una marca en el punto de la pantalla, o quita la que haya ahí.
func toggle_mark(at: Vector2) -> void:
	var m := to_cell(at) * Mapa.CELL
	var mapa: Mapa = main.world.mapa
	var i := Mapa.mark_at(mapa.mine(), layer, m.x, m.y, 14.0 / ZOOMS[zoom] * Mapa.CELL)
	if i >= 0:
		var old: Dictionary = mapa.mine()["marks"][i]
		mapa.unmark(layer, old["x"], old["z"])
	else:
		mapa.mark(layer, m.x, m.y, mark_type)

func next_type() -> void:
	mark_type = (mark_type + 1) % Mapa.MARK_TYPES
	_build_bar()

func _build_bar() -> void:
	for c in _bar.get_children():
		_bar.remove_child(c)
		c.queue_free()
	_layers_shown = layers()
	if _layers_shown.size() > 1:
		for l in _layers_shown:
			_bar_button(Mapa.LAYERS[l], set_layer.bind(l), "verde" if l == layer else "")
	_bar_button("Marca: " + MARK_NAMES[mark_type], next_type, "")
	_bar_button("Cerrar", close, "rojo")

func _bar_button(text: String, cb: Callable, kind: String) -> void:
	var w := UIKit.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 30.0
	var b := UIKit.button(_bar, text, 0, 0, w, 34, cb, kind, 15)
	b.custom_minimum_size = Vector2(w, 34)
	b.focus_mode = Control.FOCUS_NONE

# ------------------------------------------------------------------ entrada
func handle(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton:
		if not ev.pressed:
			return
		match ev.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK:
				if ev.button_index == JOY_BUTTON_B:
					main.local_player.b_blocked = true
				close()
			JOY_BUTTON_A: toggle_mark(size / 2.0)
			JOY_BUTTON_Y: next_type()
			JOY_BUTTON_X: center_on_me(); _build_bar()
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT: zoom_by(-1, size / 2.0)
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT: zoom_by(1, size / 2.0)
			JOY_BUTTON_DPAD_UP: step_layer(-1)
			JOY_BUTTON_DPAD_DOWN: step_layer(1)
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.is_action_pressed("mapa") or ev.is_action_pressed("cancelar") or ev.is_action_pressed("pausa"):
			close()
		elif ev.physical_keycode == KEY_SPACE:
			center_on_me()
			_build_bar()
		elif ev.physical_keycode == KEY_F or ev.physical_keycode == KEY_ENTER:
			toggle_mark(size / 2.0)
		elif ev.physical_keycode == KEY_T:
			next_type()
		elif ev.physical_keycode == KEY_PAGEUP:
			step_layer(-1)
		elif ev.physical_keycode == KEY_PAGEDOWN:
			step_layer(1)
		elif ev.is_action_pressed("rot_izq"):
			zoom_by(-1, size / 2.0)
		elif ev.is_action_pressed("rot_der"):
			zoom_by(1, size / 2.0)

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_drag = ev.pressed
		elif ev.pressed:
			match ev.button_index:
				MOUSE_BUTTON_WHEEL_UP: zoom_by(1, ev.position)
				MOUSE_BUTTON_WHEEL_DOWN: zoom_by(-1, ev.position)
				MOUSE_BUTTON_RIGHT: toggle_mark(ev.position)
	elif ev is InputEventMouseMotion and _drag:
		center -= ev.relative / ZOOMS[zoom]
	accept_event()

func _process(delta: float) -> void:
	if _hold >= 0.0:
		if not Input.is_joy_button_pressed(0, JOY_BUTTON_BACK) and not Input.is_action_pressed("inventario"):
			_hold = -1.0
		else:
			_hold += delta
			if _hold >= HOLD_S:
				_hold = -1.0
				open()
	if not visible:
		return
	if main.local_player == null or not main.world.started:
		close()
		return
	center += Input.get_vector("mov_izq", "mov_der", "mov_adelante", "mov_atras") * PAN_PX * delta / ZOOMS[zoom]
	if layers() != _layers_shown:
		_build_bar()
	paint(BUDGET_US)
	queue_redraw()

# ------------------------------------------------------------------ dibujo
## Color de una celda descubierta: el del generador en su centro. Bajo tierra los pasillos son finos: si el
## centro es roca se prueban otros puntos de la celda.
static func cell_color(wg: WorldGen, l: int, cx: int, cz: int) -> Color:
	var first := Color()
	var tries := [Vector2(0.5, 0.5), Vector2(0.2, 0.3), Vector2(0.8, 0.2), Vector2(0.3, 0.8), Vector2(0.7, 0.7)]
	for i in (tries.size() if l > 0 else 1):
		var at: Vector2 = (Vector2(cx, cz) + tries[i]) * Mapa.CELL
		var p := wg.to_plane(at.x, at.y, l)
		var c := wg.map_color(p[0], p[1])
		if i == 0:
			first = c
		if l == 0 or not wg.has_method("is_rock") or not wg.is_rock(floori(p[0]), floori(p[1])):
			return c
	return first

## Pinta las celdas nuevas de la capa a la vista, sin pasarse del tiempo dado.
func paint(budget_us: int) -> void:
	var wg: WorldGen = main.world.wg
	if wg != _wg:
		_wg = wg
		_blocks.clear()
	var t0 := Time.get_ticks_usec()
	var blk: Dictionary = main.world.mapa.mine()["blk"]
	var view := Rect2(to_cell(Vector2.ZERO), size / ZOOMS[zoom])
	for key in blk:
		if key.x != layer or not view.intersects(Rect2(key.y * Mapa.BLK, key.z * Mapa.BLK, Mapa.BLK, Mapa.BLK)):
			continue
		var want: PackedByteArray = blk[key]
		if want.is_empty():
			want = PackedByteArray()
			want.resize(Mapa.BYTES)
			want.fill(255)
		if not _blocks.has(key):
			var img := Image.create(Mapa.BLK, Mapa.BLK, false, Image.FORMAT_RGBA8)
			var none := PackedByteArray()
			none.resize(Mapa.BYTES)
			_blocks[key] = {"img": img, "tex": ImageTexture.create_from_image(img), "bits": none}
		var b: Dictionary = _blocks[key]
		var done: PackedByteArray = b["bits"]
		if done == want:
			continue
		var img: Image = b["img"]
		var late := false
		for i in Mapa.BYTES:
			var new := want[i] & ~done[i]
			if new == 0:
				continue
			for k in 8:
				if new & (1 << k):
					var n := i * 8 + k
					var x := n % Mapa.BLK
					var z := n / Mapa.BLK
					img.set_pixel(x, z, cell_color(wg, layer, key.y * Mapa.BLK + x, key.z * Mapa.BLK + z))
			done[i] = want[i]
			if Time.get_ticks_usec() - t0 > budget_us:
				late = true
				break
		b["bits"] = done
		b["tex"].update(img)
		if late:
			return

static func draw_mark(ci: CanvasItem, at: Vector2, t: int, r: float = 8.0) -> void:
	var pts := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	ci.draw_colored_polygon(pts, MARK_COLORS[t])
	pts.append(pts[0])
	ci.draw_polyline(pts, Color.BLACK, 2.0)

func _text(t: String, at: Vector2, fs: int = 15) -> void:
	var f := UIKit.font()
	draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color.BLACK)
	draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FOG)
	if main == null or main.local_player == null or not main.world.started:
		return
	var k: float = ZOOMS[zoom]
	for key in _blocks:
		if key.x == layer:
			draw_texture_rect(_blocks[key]["tex"], Rect2(to_screen(Vector2(key.y, key.z) * Mapa.BLK), Vector2.ONE * Mapa.BLK * k), false)
	for m in main.world.mapa.mine()["marks"]:
		if m["p"] == layer:
			draw_mark(self, to_screen(Vector2(m["x"], m["z"]) / Mapa.CELL), m["t"])
	var wg: WorldGen = main.world.wg
	for p in main.players.get_children():
		var me: bool = p == main.local_player
		var here: bool = wg.plane_of(p.px, p.pz) == layer
		if not here and not me:
			continue
		var s := wg.to_plane(p.px, p.pz, 0)
		var at := to_screen(Vector2(s[0], s[1]) / Mapa.CELL)
		var fw := Vector2(sin(p.facing), cos(p.facing))
		var side := fw.orthogonal()
		var pts := PackedVector2Array([at + fw * 11.0, at - fw * 7.0 + side * 7.0, at - fw * 7.0 - side * 7.0])
		if here:
			draw_colored_polygon(pts, Color.WHITE if me else Color("4ab0ff"))
		pts.append(pts[0])
		draw_polyline(pts, Color.BLACK if here else Color.WHITE, 2.0)      # hueco: estás en otra capa
		if not me:
			_text(String(main.world.names.get(p.peer_id, "")), at + Vector2(10, -6), 13)
	if InputHints.gamepad:
		var c := size / 2.0
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + d * 5.0, c + d * 16.0, Color.BLACK, 4.0)
			draw_line(c + d * 5.0, c + d * 16.0, Color.WHITE, 2.0)
	_text("%s · norte arriba" % Mapa.LAYERS[layer], Vector2(16, 74), 18)
	# escala: una distancia redonda que mida entre 60 y 250 px
	var metres := 250.0
	while metres / Mapa.CELL * k < 60.0:
		metres *= 2.0
	var w := metres / Mapa.CELL * k
	draw_rect(Rect2(size.x - w - 22, size.y - 62, w + 4, 8), Color.BLACK)
	draw_rect(Rect2(size.x - w - 20, size.y - 60, w, 4), Color.WHITE)
	_text("%d m" % metres if metres < 1000.0 else "%s km" % str(metres / 1000.0).trim_suffix(".0"), Vector2(size.x - w - 20, size.y - 68), 13)
	var hints: Array = [["gp", "LB"], ["gp", "RB"], ["t", "Zoom  "], ["gp", "A"], ["t", "Marca  "], ["gp", "Y"], ["t", "Tipo  "],
		["gp", "X"], ["t", "Centrar  "], ["gp", "B"], ["t", "Cerrar"]] if InputHints.gamepad else \
		[["k", "Rueda"], ["t", "Zoom  "], ["k", "Clic der."], ["t", "Marca  "], ["k", "T"], ["t", "Tipo  "],
		["k", "Espacio"], ["t", "Centrar  "], ["k", "M"], ["t", "Cerrar"]]
	if InputHints.gamepad and _layers_shown.size() > 1:
		hints.append_array([["t", "  "], ["gp", "Cruceta"], ["t", "Capa"]])
	UIKit.draw_parts(self, hints, 16, size.y - 32, 14, Color.WHITE)
