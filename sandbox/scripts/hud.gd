# © 2026 Byleem Codex.
class_name HUD
extends Control
## Menu principal, inventario, panel de fabricación, barra de vida y mensajes. Todo el texto en español.

signal solo_pressed
signal host_pressed
signal join_pressed
signal craft_pressed(item: String)
signal build_pressed(type: String)
signal exit_pressed
signal resume_pressed
signal save_pressed
signal equip_cycle(slot: String, step: int)
signal continue_pressed
signal export_pressed
signal import_pressed
signal quit_pressed

const SLOT_NAMES := {"main_hand": "Mano principal", "off_hand": "Escudo", "head": "Cabeza", "body": "Armadura", "back": "Espalda"}
const EQUIP_NAMES := {"": "(nada)", "sword": "Espada", "pickaxe": "Pico", "axe": "Hacha", "hammer": "Martillo", "staff": "Báculo",
	"torch": "Antorcha", "hoe": "Azada", "spear": "Lanza", "shield_round": "Redondo", "shield_heater": "Heráldico", "shield_tower": "De torre",
	"helmet": "Casco", "miner": "Casco minero", "hood": "Capucha", "cap": "Gorra", "straw": "Sombrero de paja", "wizard": "Sombrero de mago",
	"bandana": "Pañuelo", "leather": "Cuero", "chain": "Cota de malla", "plate": "Placas", "cape": "Capa", "backpack": "Mochila"}

const COLORS := {"Rojo": Color(0.95, 0.35, 0.35), "Azul": Color(0.4, 0.6, 1.0), "Verde": Color(0.45, 0.9, 0.5),
	"Amarillo": Color(1.0, 0.9, 0.4), "Violeta": Color(0.75, 0.5, 0.95), "Naranja": Color(1.0, 0.65, 0.3), "Blanco": Color(1, 1, 1)}

var menu: PanelContainer
var name_edit: LineEdit
var color_opt: OptionButton
var seed_edit: LineEdit
var ip_edit: LineEdit
var world_edit: LineEdit
var world_list: ItemList
var continue_btn: Button
var status: Label
var game: Control
var hp_bar: ProgressBar
var stamina_bar: ProgressBar
var name_lbl: Label
var inv_lbl: Label
var info_lbl: Label
var msg_lbl: Label
var dbg_lbl: Label
var help_lbl: Label
var craft_box: VBoxContainer
var craft_panel: PanelContainer
var pause_box: CenterContainer
var equip_panel: PanelContainer
var equip_labels: Dictionary = {}
var _equip_btns: Array[Button] = []
var buttons: Dictionary = {}
var _msgs: Array = []
var _inv: Dictionary = {}
var _craft_btns: Array[Button] = []
var _craft_header: Label
var _menu_first: Button
var _solo_btn: Button
var _pause_first: Button
var _pad_hints := false

func _panel(alpha: float = 0.72) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.1, 0.08, alpha)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	return p

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_menu()
	_build_game()
	_build_pause()
	show_menu(true)
	refresh_hints()

func _build_menu() -> void:
	menu = _panel(0.9)
	menu.custom_minimum_size = Vector2(420, 0)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	cc.add_child(menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	menu.add_child(v)
	var t := Label.new()
	t.text = "Claro Incremental"
	t.add_theme_font_size_override("font_size", 30)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := Label.new()
	sub.text = "Boceto de sandbox incremental · por Byleem Codex"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(1, 1, 1, 0.65)
	v.add_child(sub)
	continue_btn = Button.new()
	continue_btn.pressed.connect(func(): emit_signal("continue_pressed"))
	v.add_child(continue_btn)
	_menu_first = continue_btn
	world_list = ItemList.new()
	world_list.custom_minimum_size = Vector2(0, 76)
	world_list.item_selected.connect(func(i): world_edit.text = world_list.get_item_metadata(i))
	v.add_child(world_list)
	world_edit = _row(v, "Mundo", LineEdit.new())
	world_edit.max_length = 32
	world_edit.placeholder_text = "un nombre nuevo crea otro mundo"
	world_edit.tooltip_text = "Si el mundo ya existe se carga; un nombre nuevo crea otro con la semilla indicada."
	name_edit = _row(v, "Nombre", LineEdit.new())
	name_edit.text = "Viajero"
	name_edit.max_length = 14
	color_opt = _row(v, "Color", OptionButton.new())
	for c in COLORS:
		color_opt.add_item(c)
	seed_edit = _row(v, "Semilla", LineEdit.new())
	seed_edit.text = str(randi() % 1000000)
	ip_edit = _row(v, "IP (unirse)", LineEdit.new())
	ip_edit.text = "127.0.0.1"
	for def in [["Jugar solo", "solo_pressed"], ["Crear partida (puerto 7777)", "host_pressed"], ["Unirse", "join_pressed"]]:
		var b := Button.new()
		b.text = def[0]
		b.pressed.connect(func(): emit_signal(def[1]))
		v.add_child(b)
		if _solo_btn == null:
			_solo_btn = b
	var files := HBoxContainer.new()
	v.add_child(files)
	for def in [["Exportar mundo", "export_pressed"], ["Importar mundo", "import_pressed"], ["Salir del juego", "quit_pressed"]]:
		var b := Button.new()
		b.text = def[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): emit_signal(def[1]))
		files.add_child(b)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD
	status.modulate = Color(1, 0.8, 0.5)
	v.add_child(status)

## Lista de mundos guardados (el más reciente primero) y nombre propuesto.
func refresh_worlds() -> void:
	var list := SaveStore.list_worlds()
	world_list.clear()
	for w in list:
		var i := world_list.add_item("%s  ·  %s" % [w["name"], SaveStore.when_text(w["saved_at"])])
		world_list.set_item_metadata(i, w["name"])
	continue_btn.visible = not list.is_empty()
	world_list.visible = not list.is_empty()
	if list.is_empty():
		world_edit.text = SaveStore.LEGACY_WORLD
	else:
		continue_btn.text = "Continuar «%s»" % list[0]["name"]
		world_edit.text = list[0]["name"]
		world_list.select(0)

func _row(parent: Node, text: String, ctrl: Control) -> Variant:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(110, 0)
	h.add_child(l)
	ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(ctrl)
	parent.add_child(h)
	return ctrl

func _build_game() -> void:
	game = Control.new()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(game)
	var tl := _panel()
	tl.position = Vector2(10, 10)
	game.add_child(tl)
	var v := VBoxContainer.new()
	tl.add_child(v)
	name_lbl = Label.new()
	v.add_child(name_lbl)
	hp_bar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(190, 16)
	hp_bar.max_value = 100
	hp_bar.value = 100
	hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.2, 0.2)
	hp_bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.2, 0.05, 0.05, 0.8)
	hp_bar.add_theme_stylebox_override("background", back)
	v.add_child(hp_bar)
	stamina_bar = hp_bar.duplicate()
	stamina_bar.custom_minimum_size = Vector2(190, 9)
	var green := StyleBoxFlat.new()
	green.bg_color = Color(0.3, 0.8, 0.3)
	stamina_bar.add_theme_stylebox_override("fill", green)
	v.add_child(stamina_bar)
	inv_lbl = Label.new()
	v.add_child(inv_lbl)
	help_lbl = Label.new()
	help_lbl.text = HELP_TEXT
	help_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	help_lbl.custom_minimum_size = Vector2(430, 0)
	help_lbl.modulate = Color(1, 1, 1, 0.7)
	v.add_child(help_lbl)
	craft_panel = _panel()
	craft_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	craft_panel.position = Vector2(-250, 40)
	craft_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	game.add_child(craft_panel)
	craft_box = VBoxContainer.new()
	craft_panel.add_child(craft_box)
	_craft_header = Label.new()
	craft_box.add_child(_craft_header)
	for item in World.TOOLS:
		_add_button("t:" + item, "%s  (%s)" % [World.ITEM_NAMES[item], _cost_text(World.TOOLS[item]["cost"])], World.TOOLS[item]["desc"],
			func(): emit_signal("craft_pressed", item))
	for type in World.BUILD:
		var d: Dictionary = World.BUILD[type]
		_add_button("b:" + type, "%s  (%s)" % [d["label"], _cost_text(d["cost"])], d["desc"] + ("  [requiere banco]" if d["req"] != "" else ""),
			func(): emit_signal("build_pressed", type))
	var ex := Button.new()
	ex.text = "Salir al menú"
	ex.pressed.connect(func(): emit_signal("exit_pressed"))
	craft_box.add_child(ex)
	_craft_btns.append(ex)
	_build_equipment()
	info_lbl = Label.new()
	info_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	info_lbl.position = Vector2(-300, -110)
	info_lbl.custom_minimum_size = Vector2(600, 0)
	info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	info_lbl.add_theme_constant_override("outline_size", 6)
	game.add_child(info_lbl)
	msg_lbl = Label.new()
	msg_lbl.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	msg_lbl.position = Vector2(14, -110)
	msg_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
	msg_lbl.add_theme_constant_override("outline_size", 6)
	game.add_child(msg_lbl)
	dbg_lbl = Label.new()
	dbg_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dbg_lbl.position = Vector2(-460, -56)
	dbg_lbl.modulate = Color(1, 1, 1, 0.6)
	game.add_child(dbg_lbl)

func _build_equipment() -> void:
	equip_panel = _panel(0.85)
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
	foot.text = "I / View: cerrar"
	foot.modulate = Color(1, 1, 1, 0.6)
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
	pause_box = CenterContainer.new()
	pause_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_box.visible = false
	add_child(pause_box)
	var p := _panel(0.92)
	p.custom_minimum_size = Vector2(300, 0)
	pause_box.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var t := Label.new()
	t.text = "Pausa"
	t.add_theme_font_size_override("font_size", 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	for def in [["Continuar", "resume_pressed"], ["Ajustes (próximamente)", ""], ["Guardar partida (F5)", "save_pressed"],
			["Exportar mundo", "export_pressed"], ["Importar mundo", "import_pressed"], ["Salir al menú", "exit_pressed"], ["Salir del juego", "quit_pressed"]]:
		var b := Button.new()
		b.text = def[0]
		b.disabled = def[1] == ""
		if def[1] != "":
			b.pressed.connect(func(): emit_signal(def[1]))
		v.add_child(b)
		if _pause_first == null:
			_pause_first = b

## Textos de ayuda y cabeceras con la tecla o el boton del ultimo dispositivo usado.
func refresh_hints() -> void:
	_pad_hints = InputHints.gamepad
	_craft_header.text = "Fabricar / construir %s" % InputHints.tag("C", "Y")
	# los botones solo reciben foco (mando) cuando se usa el mando; con teclado Espacio no debe pulsarlos
	var fm := Control.FOCUS_ALL if InputHints.gamepad else Control.FOCUS_NONE
	for b in _craft_btns + _equip_btns:
		b.focus_mode = fm

## Da el foco al primer boton de la capa visible si se usa el mando y nada tiene el foco.
func focus_default() -> void:
	if not InputHints.gamepad or get_viewport().gui_get_focus_owner() != null:
		return
	if pause_box.visible:
		_pause_first.grab_focus()
	elif equip_panel.visible:
		_equip_btns[1].grab_focus()
	elif craft_panel.visible:
		_craft_btns[0].grab_focus()
	elif menu.visible:
		(_menu_first if _menu_first.visible else _solo_btn).grab_focus()

const HELP_TEXT := "Teclado: WASD mover · Shift esprintar · Z andar · Espacio saltar/trepar · Ctrl agacharse · R o Alt rodar\n" \
	+ "Clic: recoger lo apuntado o atacar (mantener = golpe fuerte) · J atacar · clic der. o K bloquear · F recoger/usar/beber · G comer bayas\n" \
	+ "B construir por bloques (mando: mantener Y) · I equipo · C fabricar · U mejorar · Q/E girar · Rueda zoom · F5 guardar · Esc o P pausa · F1 ayuda\n" \
	+ "Mando: stick izq. mover (a tope = esprintar; L3 lo fija) · A saltar/trepar · B agacharse (en carrera: rodar) · R3 rodar\n" \
	+ "X recoger/usar o atacar · RT atacar · LT bloquear · View equipo · Y fabricar · LB/RB y stick der. girar · D-pad: izq./der. zoom, arriba mejorar o comer, abajo ayuda · Start pausa"

func _cost_text(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost:
		parts.append("%d %s" % [cost[k], World.ITEM_NAMES[k].to_lower()])
	return ", ".join(parts)

func _add_button(key: String, text: String, tip: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	craft_box.add_child(b)
	buttons[key] = b
	_craft_btns.append(b)

func show_menu(on: bool) -> void:
	menu.get_parent().visible = on
	menu.visible = on
	game.visible = not on
	if on:
		pause_box.visible = false

func set_status(t: String) -> void:
	status.text = t

func set_inventory(inv: Dictionary) -> void:
	_inv = inv
	var parts: Array = []
	for k in ["madera", "piedra", "bayas", "metal"]:
		parts.append("%s: %d" % [World.ITEM_NAMES[k], int(inv.get(k, 0))])
	var tools: Array = []
	for k in ["hacha", "pico"]:
		if int(inv.get(k, 0)) > 0:
			tools.append(World.ITEM_NAMES[k])
	inv_lbl.text = " · ".join(parts) + ("\nHerramientas: " + ", ".join(tools) if not tools.is_empty() else "")
	for item in World.TOOLS:
		buttons["t:" + item].disabled = int(inv.get(item, 0)) > 0 or not _afford(World.TOOLS[item]["cost"])
	for type in World.BUILD:
		buttons["b:" + type].disabled = not _afford(World.BUILD[type]["cost"])

func _afford(cost: Dictionary) -> bool:
	for k in cost:
		if int(_inv.get(k, 0)) < int(cost[k]):
			return false
	return true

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
