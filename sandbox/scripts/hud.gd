# © 2026 Byleem Codex.
class_name HUD
extends Control
## HUD (boceto 08), menú principal (ui/front.gd), pausa (ui/pause_screen.gd) y panel de apariencia. Todo en español.

signal solo_pressed
signal host_pressed
signal join_pressed
signal exit_pressed
signal resume_pressed
signal save_pressed
signal equip_cycle(slot: String, step: int)
signal continue_pressed
signal export_pressed
signal import_pressed
signal quit_pressed
signal debug_pressed
signal log_toggled

const SLOT_NAMES := {"main_hand": "Mano principal", "off_hand": "Escudo", "head": "Cabeza", "body": "Armadura", "back": "Espalda"}
const EQUIP_NAMES := {"": "(nada)", "sword": "Espada", "pickaxe": "Pico", "axe": "Hacha", "hammer": "Martillo", "staff": "Báculo",
	"torch": "Antorcha", "hoe": "Azada", "spear": "Lanza", "shield_round": "Redondo", "shield_heater": "Heráldico", "shield_tower": "De torre",
	"helmet": "Casco", "miner": "Casco minero", "hood": "Capucha", "cap": "Gorra", "straw": "Sombrero de paja", "wizard": "Sombrero de mago",
	"bandana": "Pañuelo", "leather": "Cuero", "chain": "Cota de malla", "plate": "Placas", "cape": "Capa", "backpack": "Mochila"}

const COLORS := {"Rojo": Color(0.95, 0.35, 0.35), "Azul": Color(0.4, 0.6, 1.0), "Verde": Color(0.45, 0.9, 0.5),
	"Amarillo": Color(1.0, 0.9, 0.4), "Violeta": Color(0.75, 0.5, 0.95), "Naranja": Color(1.0, 0.65, 0.3), "Blanco": Color(1, 1, 1)}

var menu: FrontEnd
var game: Control
var hp_bar: UIPips
var food_bar: UIPips
var stamina_bar: UIBar
var name_lbl: Label
var starve_lbl: Label
var log_btn: Button
var eco_ui: EcoUI
var info_lbl: UIPrompt
var msg_lbl: Label
var dbg_lbl: Label
var help_lbl: Control
var craft_panel: CraftScreen
var pause_box: PauseScreen
var equip_panel: PanelContainer
var minimap: UIMinimap
var mapa: UIMapa                    # mapa grande a pantalla completa
var widgets: Control               # corazones, minimapa, mochila: se ocultan bajo los paneles
var overlay: Control               # banderas «lleno» sobre los edificios
var equip_labels: Dictionary = {}
var _equip_btns: Array[Button] = []
var _msgs: Array = []
var _pad_hints := false
var _bag_icon: TextureRect
var _bag_lbl: Label
var _f1: Control
var subtitles: UISubtitles

func _panel(alpha: float = 0.72) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UIKit.box("p_oscuro", 2, 12, Vector2(14, 10))
	if sb is StyleBoxTexture:
		sb.modulate_color = Color(1, 1, 1, clampf(alpha + 0.15, 0.0, 1.0))
	p.add_theme_stylebox_override("panel", sb)
	p.theme = UIKit.theme()
	p.add_theme_color_override("font_color", UIKit.LIGHT)
	return p

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIKit.theme()
	UIKit.ensure_actions()
	_build_menu()
	_build_game()
	mapa = UIMapa.new()
	add_child(mapa)
	mapa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_pause()
	get_viewport().size_changed.connect(apply_scale)
	apply_scale()
	menu.visible = false
	refresh_hints()

## Escala de la interfaz (ajustes): escala la capa y deja el lienzo al tamaño de la ventana dividido por ella.
func apply_scale() -> void:
	var view := get_viewport().get_visible_rect().size
	var k := Settings.ui_scale(view)
	var layer := get_parent() as CanvasLayer
	if layer != null:
		layer.scale = Vector2(k, k)
	position = Vector2.ZERO
	size = view / k
	_layout()

func _layout() -> void:
	if minimap == null:
		return
	minimap.position = Vector2(size.x - 168, 16)
	# el aviso de cercanía va siempre abajo, justo encima de la barra rápida: nunca tapa al personaje
	info_lbl.position = Vector2(size.x / 2 - 320, size.y - 200)
	_f1.position = Vector2(size.x - 130, size.y - 30)
	starve_lbl.position = Vector2(16, 108)
	_bag_icon.position = Vector2(size.x / 2 + 108, size.y - 76)
	_bag_lbl.position = Vector2(size.x / 2 + 150, size.y - 66)
	dbg_lbl.position = Vector2(size.x - 470, size.y - 80)
	subtitles.position = Vector2(size.x - UISubtitles.WIDTH - 16, size.y - 36 - subtitles.size.y)
	help_lbl.position = ((size - help_lbl.size) / 2).round()
	if eco_ui == null or not eco_ui.main.build.active:
		msg_lbl.reset_size()      # el fondo de alto contraste no debe ser mayor que el texto
		msg_lbl.position = Vector2(16, size.y - 14 - msg_lbl.get_minimum_size().y)

func _build_menu() -> void:
	menu = FrontEnd.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func refresh_worlds() -> void:
	if menu.page == "mundos":
		menu.show_worlds()

func _build_game() -> void:
	game = Control.new()
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_flags)
	widgets = Control.new()
	widgets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.add_child(widgets)
	widgets.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp_bar = UIPips.new()
	widgets.add_child(hp_bar)
	UIKit.at(hp_bar, 16, 14, 280, 24)
	food_bar = UIPips.new()
	food_bar.full_tex = "comida"
	food_bar.half_tex = ""
	food_bar.empty_tex = "comida_vacia"
	food_bar.pip = Vector2(27, 27)
	widgets.add_child(food_bar)
	UIKit.at(food_bar, 16, 41, 280, 27)
	stamina_bar = UIBar.new()
	widgets.add_child(stamina_bar)
	UIKit.at(stamina_bar, 16, 72, 272, 27)
	starve_lbl = UIKit.label(widgets, "¡Te mueres de hambre! Come algo.", 16, 108, 14, Color(1.0, 0.42, 0.32))
	UIKit.outline(starve_lbl)
	starve_lbl.visible = false
	name_lbl = Label.new()
	name_lbl.visible = false
	widgets.add_child(name_lbl)
	minimap = UIMinimap.new()
	widgets.add_child(minimap)
	minimap.size = Vector2(148, 176)
	_bag_icon = UIKit.picture(widgets, UIKit.art("ic_mochila"), 0, 0, 40, 40)
	_bag_lbl = UIKit.label(widgets, "", 0, 0, 14, Color.WHITE)
	UIKit.outline(_bag_lbl)
	_f1 = Control.new()
	_f1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	widgets.add_child(_f1)
	_f1.size = Vector2(130, 24)
	_f1.draw.connect(func():
		var k := ["gp", "Cruceta" if Bindings.codes("ayuda", "mando") == [JOY_BUTTON_DPAD_DOWN] else Bindings.pad_label("ayuda")] if InputHints.gamepad else ["k", Bindings.kb_label("ayuda")]
		UIKit.draw_parts(_f1, [k, ["t", "Ayuda"]], 0, 0, 14, Color.WHITE))
	subtitles = UISubtitles.new()
	game.add_child(subtitles)
	subtitles.size = Vector2(UISubtitles.WIDTH, 140)
	info_lbl = UIPrompt.new()
	game.add_child(info_lbl)
	info_lbl.size = Vector2(640, 90)
	msg_lbl = Label.new()
	msg_lbl.add_theme_font_size_override("font_size", 14)
	msg_lbl.add_theme_color_override("font_color", Color.WHITE)
	UIKit.outline(msg_lbl)
	game.add_child(msg_lbl)
	dbg_lbl = UIKit.label(game, "", 0, 0, 13, Color.WHITE)
	UIKit.outline(dbg_lbl)
	dbg_lbl.visible = false
	_build_equipment()
	_build_help()
	apply_access()

func _build_help() -> void:
	help_lbl = UIKit.panel(game, 0, 0, 760, 340, "Ayuda y controles")
	var l := UIKit.label(help_lbl, help_text(), 26, 40, 15, UIKit.INK, 708)
	l.add_theme_constant_override("line_spacing", 4)
	# con texto grande el panel crece lo que pida el texto (sin salirse de una pantalla de 720)
	var h := l.get_line_count() * (l.get_line_height() + 4.0)
	while h > 600.0 and l.get_theme_font_size("font_size") > 15:
		l.add_theme_font_size_override("font_size", l.get_theme_font_size("font_size") - 1)
		h = l.get_line_count() * (l.get_line_height() + 4.0)
	help_lbl.size.y = maxf(340.0, h + 90.0)
	UIKit.label(help_lbl, "%s cierra la ayuda" % Bindings.kb_label("ayuda"), 22, help_lbl.size.y - 34, 13, UIKit.MUTED, 716, HORIZONTAL_ALIGNMENT_CENTER)
	help_lbl.visible = false

## Aplica texto grande, contraste y teclas reasignadas a lo que el HUD ya tiene construido.
func apply_access() -> void:
	UIKit.refresh_theme()
	msg_lbl.add_theme_font_size_override("font_size", UIKit.ts(14))
	starve_lbl.add_theme_font_size_override("font_size", UIKit.ts(14))
	_bag_lbl.add_theme_font_size_override("font_size", UIKit.ts(14))
	dbg_lbl.add_theme_font_size_override("font_size", UIKit.ts(13))
	if Settings.acc("contraste"):
		msg_lbl.add_theme_stylebox_override("normal", UIKit.flat(Color.BLACK))
	else:
		msg_lbl.remove_theme_stylebox_override("normal")
	var shown := help_lbl.visible
	game.remove_child(help_lbl)
	help_lbl.queue_free()
	_build_help()
	help_lbl.visible = shown
	info_lbl.queue_redraw()
	subtitles.queue_redraw()
	_f1.queue_redraw()
	_layout()

## Bandera roja sobre los edificios cercanos con el almacén lleno.
func _draw_flags() -> void:
	if eco_ui == null or eco_ui.main.local_player == null or not eco_ui.world.started:
		return
	var main := eco_ui.main
	var w: World = eco_ui.world
	var k: float = (get_parent() as CanvasLayer).scale.x if get_parent() is CanvasLayer else 1.0
	var lp: Player = main.local_player
	for e in w.props_near(lp.px, lp.pz, 14.0):
		if e["type"] != "bld":
			continue
		var b := w.get_bld(e["tile"])
		if not World.BUILD[b["type"]].has("prod") or Eco.total(b.get("buf", {})) < Eco.capacity_of(b):
			continue
		var t: Vector2i = e["tile"]
		var at: Vector2 = main.cam.unproject_position(Vector3(t.x + 0.9 - w.origin_x, w.wg.level(t.x, t.y) + 2.0, t.y + 0.5 - w.origin_z)) / k
		overlay.draw_rect(Rect2(at.x - 8, at.y - 2, 8, 70), Color("241409"))
		overlay.draw_rect(Rect2(at.x - 6, at.y, 4, 66), Color("6d4526"))
		var pts := PackedVector2Array([at + Vector2(0, 0), at + Vector2(74, 0), at + Vector2(60, 20), at + Vector2(74, 40), at + Vector2(0, 40)])
		overlay.draw_colored_polygon(pts, Color("d42a20"))
		pts.append(pts[0])
		overlay.draw_polyline(pts, Color("3a0c08"), 3.0)
		var f := UIKit.font()
		overlay.draw_string(f, at + Vector2(10, 28), "LLENO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("3a0c08"))
		overlay.draw_string(f, at + Vector2(8, 26), "LLENO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

func _build_equipment() -> void:
	equip_panel = _panel(0.95)
	equip_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	equip_panel.position = Vector2(-30, -110)
	equip_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	equip_panel.visible = false
	game.add_child(equip_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	equip_panel.add_child(v)
	var t := Label.new()
	t.text = "Equipamiento"
	t.add_theme_font_size_override("font_size", 20)
	v.add_child(t)
	for slot in CharLayers.SLOTS:
		var h := HBoxContainer.new()
		v.add_child(h)
		var n := Label.new()
		n.text = SLOT_NAMES[slot]
		n.custom_minimum_size = Vector2(130, 0)
		h.add_child(n)
		for def in [["<", -1], ["", 0], [">", 1]]:
			if def[1] == 0:
				var l := Label.new()
				l.custom_minimum_size = Vector2(140, 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				h.add_child(l)
				equip_labels[slot] = l
				continue
			var b := Button.new()
			b.text = def[0]
			b.custom_minimum_size = Vector2(30, 0)
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func(): emit_signal("equip_cycle", slot, def[1]))
			h.add_child(b)
			_equip_btns.append(b)
	var foot := Label.new()
	foot.text = "Tab / Esc: cerrar"
	foot.modulate = Color(1, 1, 1, 0.7)
	v.add_child(foot)

func refresh_equipment(p: Player) -> void:
	if p == null:
		return
	for slot in equip_labels:
		var id := p.equipped(slot)
		equip_labels[slot].text = EQUIP_NAMES.get(id, id)

func release_focus_all() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()

func _build_pause() -> void:
	pause_box = PauseScreen.new()
	pause_box.hud = self
	pause_box.visible = false
	add_child(pause_box)
	pause_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Los glifos se redibujan solos; el panel de apariencia solo recibe foco con el mando.
func refresh_hints() -> void:
	_pad_hints = InputHints.gamepad
	var fm := Control.FOCUS_ALL if InputHints.gamepad else Control.FOCUS_NONE
	for b in _equip_btns:
		b.focus_mode = fm
	if _f1 != null:
		_f1.queue_redraw()
		info_lbl.queue_redraw()

## Da el foco a la capa visible si se usa el mando y nada lo tiene.
func focus_default() -> void:
	if not InputHints.gamepad or get_viewport().gui_get_focus_owner() != null:
		return
	if pause_box.visible:
		pause_box.focus_first()
	elif equip_panel.visible:
		_equip_btns[1].grab_focus()
	elif eco_ui != null and eco_ui.active_panel() != null:
		eco_ui.active_panel().focus_first()
	elif menu.visible and menu.screen != null:
		menu.screen.focus_first()

## Las coordenadas solo se ven con las ayudas de prueba (F3) abiertas.
func _debug_coords() -> void:
	var lp: Player = null if eco_ui == null or not eco_ui.debug_panel.visible else eco_ui.main.local_player
	dbg_lbl.visible = lp != null
	if lp != null:
		var wg: WorldGen = eco_ui.world.wg
		var s := wg.to_plane(lp.px, lp.pz, 0)
		dbg_lbl.text = "X %d · Z %d · capa %d" % [roundi(s[0]), roundi(s[1]), wg.plane_of(lp.px, lp.pz)]

func help_text() -> String:
	var k := func(a: String) -> String: return Bindings.kb_label(a)
	var p := func(a: String) -> String: return Bindings.pad_label(a)
	return "Teclado: %s%s%s%s mover · %s correr · %s andar · %s saltar y trepar · %s agacharse · %s rodar\n" % [
			k.call("mov_adelante"), k.call("mov_izq"), k.call("mov_atras"), k.call("mov_der"), k.call("correr"), k.call("andar"),
			k.call("saltar"), k.call("agacharse"), k.call("rodar")] \
		+ "Clic: recoger lo apuntado o atacar · %s atacar · clic derecho o %s bloquear · %s comer\n" % [k.call("atacar"), k.call("bloquear"), k.call("comer")] \
		+ "%s usar o recoger (puertas, cofres, edificios, agua) · %s interfaz de la estación cercana o fabricar a mano\n" % [k.call("accion"), k.call("panel")] \
		+ "%s inventario · %s mapa · %s %s %s barra rápida · B construir por bloques · %s mejorar o desmontar · %s apariencia\n" % [
			k.call("inventario"), k.call("mapa"), k.call("hot_1"), k.call("hot_2"), k.call("hot_3"), k.call("mejorar"), k.call("equipo")] \
		+ "%s/%s girar · Rueda zoom · F3 ayudas de prueba · %s guardar · Esc o P cerrar y pausa · %s ayuda\n" % [
			k.call("rot_izq"), k.call("rot_der"), k.call("guardar"), k.call("ayuda")] \
		+ "Mando: stick izq. mover · %s saltar · %s agacharse (B cierra) · %s rodar · %s usar o atacar · %s atacar · %s bloquear\n" % [
			p.call("saltar"), p.call("agacharse"), p.call("rodar"), p.call("accion"), p.call("atacar"), p.call("bloquear")] \
		+ "%s inventario (mantener: mapa) · %s fabricar (mantener: construir) · stick derecho: barra rápida · %s/%s girar · cruceta zoom, mejorar, ayuda · Start pausa" % [
			p.call("inventario"), p.call("panel"), p.call("rot_izq"), p.call("rot_der")]

func show_menu(on: bool) -> void:
	menu.visible = on
	game.visible = not on
	if on:
		pause_box.visible = false
		menu.open()
	elif menu.screen != null:
		menu.screen.queue_free()
		menu.screen = null
		menu.page = ""

func set_status(t: String) -> void:
	menu.set_status(t)

func push_message(t: String) -> void:
	_msgs.append([t, 5.0])
	while _msgs.size() > 5:
		_msgs.pop_front()

func _process(delta: float) -> void:
	if InputHints.gamepad != _pad_hints:
		refresh_hints()
	if InputHints.gamepad:
		focus_default()
	var lines: Array = []
	for m in _msgs:
		m[1] -= delta
		if m[1] > 0.0:
			lines.append(m[0])
	_msgs = _msgs.filter(func(m): return m[1] > 0.0)
	msg_lbl.text = "\n".join(lines)
	if not game.visible:
		return
	var open: bool = eco_ui != null and eco_ui.any_open()
	widgets.visible = not open or pause_box.visible
	minimap.visible = not pause_box.visible
	_f1.visible = not pause_box.visible
	_layout()
	overlay.queue_redraw()
	_debug_coords()
	if eco_ui != null and eco_ui.main.local_player != null:
		var inv: Dictionary = eco_ui.world.my_inv
		var s: Array = inv.get("s", [])
		_bag_lbl.text = "%d/%d" % [Slots.used(s), s.size()]
		var bag: String = inv.get("bag", "")
		_bag_icon.texture = UIKit.art("ic_mochila") if bag == "" else UIKit.icon(bag)
		_bag_icon.visible = not eco_ui.main.build.active and not pause_box.visible
		_bag_lbl.visible = _bag_icon.visible
