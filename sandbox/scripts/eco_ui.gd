# © 2026 Byleem Codex.
class_name EcoUI
extends Control
## Interfaz de la economía: barra rápida, inventario (I), fabricación (C), menú de ayudas de prueba (F3)
## y registro de hitos del «modo prueba de economía».

static var log_path := "user://economia_log.txt"
const SLOT := 56.0

var main: Node
var world: World
var log_on := false
var station := "mano"            # pestaña abierta en el panel de fabricación
var picked := -1                 # hueco elegido en el inventario
var inv_panel: PanelContainer
var debug_panel: PanelContainer
var hotbar: PanelContainer
var job_box: PanelContainer
var _hot: Array = []
var _slots: Array = []
var _bag_lbl: Label
var _bag_icon: TextureRect
var _detail: Label
var _use_btn: Button
var _quick_btn: Button
var _drop_btn: Button
var _craft_title: Label
var _tabs: HFlowContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _job_bar: ProgressBar
var _job_lbl: Label
var _cancel_btn: Button
var _locked_lbl: Label
var _rows: Dictionary = {}       # receta -> {root, one, five, ing}
var _sig := ""
var _tab_sig := ""
var _poll := 0.0
var _clock_lbl: Label
var _miles_lbl: Label
var _speed_btns: Array = []

func setup(p_main: Node) -> void:
	main = p_main
	world = main.world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_hotbar()
	_build_inventory()
	_build_craft()
	_build_debug()
	world.eco.milestone.connect(_on_milestone)

# ------------------------------------------------------------------ piezas comunes
static func _label(parent: Node, text: String, size: int = 16, alpha: float = 1.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate.a = alpha
	parent.add_child(l)
	return l

static func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL if InputHints.gamepad else Control.FOCUS_NONE
	b.pressed.connect(cb)
	# sobre los paneles oscuros el botón por defecto no se distingue del texto
	for st in [["normal", "46503a"], ["hover", "5a6848"], ["pressed", "8a6a28"], ["disabled", "24281f"]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(st[1])
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		b.add_theme_stylebox_override(st[0], sb)
	parent.add_child(b)
	return b

static func _icon_rect(size_px: float) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(size_px, size_px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## Hueco: botón con icono, cantidad, número de tecla y barra de durabilidad.
func _slot_button(parent: Node, key: String, cb: Callable) -> Dictionary:
	var b := Button.new()
	b.custom_minimum_size = Vector2(SLOT, SLOT)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.22, 0.18, 0.95)
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.4, 0.44, 0.36)
	b.add_theme_stylebox_override("normal", sb)
	var on := sb.duplicate()
	on.border_color = Color(1.0, 0.85, 0.35)
	on.set_border_width_all(3)
	var icon := _icon_rect(40)
	icon.position = Vector2(8, 6)
	icon.size = Vector2(40, 40)
	b.add_child(icon)
	var n := Label.new()
	n.position = Vector2(4, SLOT - 23)
	n.size = Vector2(SLOT - 8, 20)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.add_theme_font_size_override("font_size", 14)
	n.add_theme_color_override("font_outline_color", Color.BLACK)
	n.add_theme_constant_override("outline_size", 5)
	b.add_child(n)
	if key != "":
		var k := _label(b, key, 12, 0.7)
		k.position = Vector2(4, 1)
	var dur := ColorRect.new()
	dur.position = Vector2(6, SLOT - 7)
	dur.size = Vector2(0, 3)
	dur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(dur)
	parent.add_child(b)
	return {"b": b, "icon": icon, "n": n, "dur": dur, "off": sb, "on": on}

func _fill_slot(s: Dictionary, sl: Variant, on: bool) -> void:
	s["b"].add_theme_stylebox_override("normal", s["on"] if on else s["off"])
	s["icon"].texture = null if sl == null else ItemIcons.icon(sl["id"])
	s["n"].text = str(int(sl["n"])) if sl != null and int(sl["n"]) > 1 else ""
	s["b"].tooltip_text = "" if sl == null else describe(sl)
	var f := 0.0
	if sl != null and sl.has("d"):
		f = clampf(float(sl["d"]) / Economy.max_dur(sl["id"]), 0.0, 1.0)
	s["dur"].size.x = (SLOT - 12) * f
	s["dur"].color = Color(1, 0.35, 0.25).lerp(Color(0.4, 0.9, 0.35), f)

static func describe(sl: Dictionary) -> String:
	var id: String = sl["id"]
	var t := Economy.name_of(id)
	if int(sl["n"]) > 1:
		t += " ×%d" % sl["n"]
	if sl.has("d"):
		t += " · durabilidad %d/%d" % [sl["d"], Economy.max_dur(id)]
	if int(Economy.tool_of(id).get("dano", 0)) > 0:
		t += " · daño %d" % Economy.tool_of(id)["dano"]
	var f := Economy.food_of(id)
	if not f.is_empty():
		t += " · comida +%d" % f["hambre"]
		if f.has("salud"):
			t += " · salud +%d" % f["salud"]
	return t

# ------------------------------------------------------------------ barra rápida y progreso
func _build_hotbar() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	v.grow_horizontal = Control.GROW_DIRECTION_BOTH
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.offset_bottom = -8
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_END
	add_child(v)
	job_box = main.hud._panel(0.85)
	job_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	job_box.visible = false
	v.add_child(job_box)
	var jh := HBoxContainer.new()
	job_box.add_child(jh)
	_job_lbl = _label(jh, "", 14)
	_job_bar = ProgressBar.new()
	_job_bar.custom_minimum_size = Vector2(160, 16)
	_job_bar.max_value = 1.0
	_job_bar.step = 0.0
	_job_bar.show_percentage = false
	_job_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for st in [["background", "1a1c16"], ["fill", "e8b030"]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(st[1])
		sb.set_corner_radius_all(3)
		sb.set_border_width_all(1)
		sb.border_color = Color("6a7058")
		_job_bar.add_theme_stylebox_override(st[0], sb)
	jh.add_child(_job_bar)
	_cancel_btn = _button(jh, "Cancelar", func(): world.eco.ask("srv_cancel"))
	hotbar = main.hud._panel(0.6)
	hotbar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(hotbar)
	var h := HBoxContainer.new()
	hotbar.add_child(h)
	for i in Inv.HOTBAR:
		_hot.append(_slot_button(h, str(i + 1), func(): main.select_hot(i)))

# ------------------------------------------------------------------ inventario
func _build_inventory() -> void:
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.offset_bottom = -90
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	inv_panel = main.hud._panel(0.94)
	inv_panel.visible = false
	cc.add_child(inv_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	inv_panel.add_child(v)
	_label(v, "Inventario", 22)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	v.add_child(top)
	var hotv := VBoxContainer.new()
	top.add_child(hotv)
	_label(hotv, "Barra rápida (1-3)", 13, 0.7)
	var hot := HBoxContainer.new()
	hotv.add_child(hot)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(40, 0)
	top.add_child(gap)
	var bagv := VBoxContainer.new()
	top.add_child(bagv)
	_bag_lbl = _label(bagv, "Mochila", 13, 0.7)
	var bag := PanelContainer.new()
	bag.custom_minimum_size = Vector2(SLOT, SLOT)
	bag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bagv.add_child(bag)
	_bag_icon = _icon_rect(40)
	bag.add_child(_bag_icon)
	_label(v, "Base y mochila", 13, 0.7)
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	v.add_child(grid)
	for i in 21:
		_slots.append(_slot_button(hot if i < Inv.HOTBAR else grid, str(i + 1) if i < Inv.HOTBAR else "", _pick.bind(i)))
	_detail = _label(v, "", 15)
	_detail.custom_minimum_size = Vector2(9 * SLOT + 48, 22)
	var acts := HBoxContainer.new()
	v.add_child(acts)
	_use_btn = _button(acts, "Usar", _use)
	_quick_btn = _button(acts, "A la barra rápida", _to_quick)
	_drop_btn = _button(acts, "Tirar al suelo", _drop)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(sp)
	_button(acts, "Apariencia (Tab)", func(): main.toggle_equipment())
	_button(acts, "Cerrar", close_all)
	_label(v, "Pulsa un hueco y luego otro para moverlo. Esc cierra.", 13, 0.6)

func _sl(i: int) -> Variant:
	var s: Array = world.my_inv.get("s", [])
	return s[i] if i >= 0 and i < s.size() else null

func _pick(i: int) -> void:
	if picked >= 0 and picked != i and _sl(picked) != null:
		var from := picked
		picked = -1
		world.eco.ask("srv_slot", ["move", from, i])
	else:
		picked = -1 if picked == i or _sl(i) == null else i
	refresh()

func _use() -> void:
	var sl: Variant = _sl(picked)
	if sl == null:
		return
	var id: String = sl["id"]
	if World.BUILD.has(id):
		close_all()
		main._begin_place(id)
	elif not Economy.food_of(id).is_empty():
		close_all()
		main.eat(id)
	elif Economy.data["inventario"]["mochilas"].has(id):
		world.eco.ask("srv_slot", ["bag", picked])
		picked = -1
	else:
		main.equip_item(id)
		close_all()

func _to_quick() -> void:
	if _sl(picked) == null:
		return
	var to := int(world.my_inv.get("sel", 0))
	for i in Inv.HOTBAR:
		if _sl(i) == null:
			to = i
			break
	var from := picked
	picked = -1
	world.eco.ask("srv_slot", ["move", from, to])
	refresh()

func _drop() -> void:
	if _sl(picked) != null:
		var from := picked
		picked = -1
		world.eco.ask("srv_slot", ["drop", from])
		refresh()

# ------------------------------------------------------------------ fabricación
func _build_craft() -> void:
	var p: PanelContainer = main.hud.craft_panel
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	_craft_title = _label(v, "Fabricar", 20)
	_tabs = HFlowContainer.new()
	v.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(560, 420)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	v.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)
	_locked_lbl = _label(v, "", 13, 0.6)

func recipes_of(st: String) -> Array:
	var res: Array = []
	for id in Economy.recipes:
		if Economy.visible_recipe(id) and Economy.station_of(id) == st:
			res.append(id)
	return res

func _near_stations() -> Array:
	var lp: Player = main.local_player
	var res: Array = ["mano"]
	for t in world.eco.stations_near(Vector2(lp.px, lp.pz)):
		if not recipes_of(t).is_empty():
			res.append(t)
	return res

func open_craft(st: String = "") -> void:
	close_all()
	var near := _near_stations()
	# por defecto, la primera estación cercana
	station = st if st in near else (near[1] if near.size() > 1 else "mano")
	_sig = ""
	_tab_sig = ""
	main.hud.craft_panel.visible = true
	refresh()

func _rebuild_list(shown: Array) -> void:
	for c in _list.get_children():
		c.free()
	_rows.clear()
	for id in shown:
		var r: Dictionary = Economy.recipes[id]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		_list.add_child(h)
		var icon := _icon_rect(36)
		icon.texture = ItemIcons.icon(r["resultado"])
		h.add_child(icon)
		var mid := VBoxContainer.new()
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.add_theme_constant_override("separation", 0)
		h.add_child(mid)
		var title := _label(mid, "%s%s  · %d s" % [r["nombre"], " ×%d" % r["cantidad"] if r["cantidad"] > 1 else "", r["tiempo_s"]], 15)
		title.clip_text = true
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 10)
		mid.add_child(flow)
		var ing := {}
		for k in r["ingredientes"]:
			ing[k] = _label(flow, "", 13)
		var one := _button(h, "Fabricar", func(): world.eco.ask("srv_craft", [id, 1]))
		var five := _button(h, "×5", func(): world.eco.ask("srv_craft", [id, 5]))
		_rows[id] = {"title": title, "icon": icon, "one": one, "five": five, "ing": ing}
	if shown.is_empty():
		_label(_list, "No hay recetas descubiertas aquí.", 14, 0.7)

func _refresh_craft() -> void:
	var inv: Dictionary = world.my_inv
	var near := _near_stations()
	if not station in near:
		station = "mano"
	var tab_sig := str(near) + station
	if tab_sig != _tab_sig:
		_tab_sig = tab_sig
		for c in _tabs.get_children():
			c.free()
		for t in near:
			var b := _button(_tabs, "A mano" if t == "mano" else Economy.name_of(t), func(): station = t; refresh())
			b.toggle_mode = true
			b.button_pressed = t == station
	_craft_title.text = "%s  %s" % ["Fabricar a mano" if station == "mano" else Economy.name_of(station), InputHints.tag("C", "Y")]
	var shown: Array = []
	var locked := 0
	for id in recipes_of(station):
		if Eco.unlocked(inv, id):
			shown.append(id)
		else:
			locked += 1
	var sig := station + str(shown)
	if sig != _sig:
		_sig = sig
		_rebuild_list(shown)
	var tip := "" if near.size() > 1 else " · Junto a una estación salen más recetas."
	_locked_lbl.text = ("%d recetas por descubrir" % locked if locked > 0 else "Todo descubierto aquí") + tip
	for id in _rows:
		var row: Dictionary = _rows[id]
		var cost: Dictionary = Economy.recipes[id]["ingredientes"]
		var ok := true
		for k in cost:
			var have := Inv.count(inv, k)
			var l: Label = row["ing"][k]
			l.text = "%s %d/%d" % [Economy.name_of(k), have, cost[k]]
			l.modulate = Color(0.65, 0.95, 0.55) if have >= cost[k] else Color(1.0, 0.55, 0.45)
			ok = ok and have >= cost[k]
		for b in [row["one"], row["five"]]:
			b.disabled = not ok
		row["title"].modulate = Color.WHITE if ok else Color(0.62, 0.62, 0.62)
		row["icon"].modulate = Color.WHITE if ok else Color(0.5, 0.5, 0.5)

# ------------------------------------------------------------------ ayudas de prueba
func _build_debug() -> void:
	debug_panel = main.hud._panel(0.95)
	debug_panel.visible = false
	debug_panel.position = Vector2(230, 40)
	add_child(debug_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	debug_panel.add_child(v)
	var t := _label(v, "AYUDAS DE PRUEBA  (F3)", 22)
	t.modulate = Color(1.0, 0.75, 0.3)
	_label(v, "Sirven para probar la economía; no son parte del juego. Solo el anfitrión.", 13, 0.75)
	_button(v, "Dar material de arranque", func(): world.eco.ask("srv_debug", ["kit"]))
	var h := HBoxContainer.new()
	v.add_child(h)
	_label(h, "Recolección:", 15)
	for m in [1, 2, 5]:
		var b := _button(h, "×%d" % m, func(): world.eco.ask("srv_debug", ["speed", float(m)]); refresh())
		b.toggle_mode = true
		_speed_btns.append([b, m])
	_button(h, "Radio de mundo 300 m / normal", func(): world.ask("srv_set_radius", [300.0 if world.radius > 1000.0 else 62500.0]))
	_clock_lbl = _label(v, "", 24)
	_miles_lbl = _label(v, "", 14)
	var h2 := HBoxContainer.new()
	v.add_child(h2)
	_button(h2, "Poner cronómetro a cero", func(): world.eco.ask("srv_debug", ["reset"]); refresh())
	_button(h2, "Cerrar", close_all)

static func clock(s: float) -> String:
	var n := int(s)
	return "%d:%02d:%02d" % [n / 3600, n / 60 % 60, n % 60] if n >= 3600 else "%02d:%02d" % [n / 60, n % 60]

func _refresh_debug() -> void:
	var inv: Dictionary = world.my_inv
	_clock_lbl.text = "Cronómetro %s%s" % [clock(float(inv.get("t", 0.0))), "  (con ayudas)" if inv.get("help", false) else ""]
	var lines: Array = []
	var ms: Dictionary = inv.get("ms", {})
	for h in Economy.data["hitos"]:
		var t: float = ms.get(h["id"], -2.0)
		var when := "  ——  " if t == -2.0 else ("del kit" if t < 0.0 else clock(t))
		lines.append("%s   %s   (diseño: %d min)" % [when, h["nombre"], roundi(h["sim_min"])])
	_miles_lbl.text = "\n".join(lines)
	for b in _speed_btns:
		b[0].set_pressed_no_signal(int(world.eco.gather_mult) == b[1])

func toggle_debug() -> void:
	var on := not debug_panel.visible
	close_all()
	debug_panel.visible = on
	if on:
		world.message.emit("Ayudas de prueba: sirven para probar, no son parte del juego.")
	refresh()

# ------------------------------------------------------------------ registro (modo prueba de economía)
func set_log(on: bool) -> void:
	log_on = on
	if not on:
		return
	_log("--- Modo prueba activado: %s · mundo «%s» · semilla %d · cronómetro %s%s" % [Time.get_datetime_string_from_system(false, true),
		main.world_name, world.seed_value, clock(float(world.my_inv.get("t", 0.0))), " · con ayudas" if world.my_inv.get("help", false) else ""])
	for h in Economy.data["hitos"]:
		var t: float = world.my_inv.get("ms", {}).get(h["id"], -1.0)
		if t >= 0.0:
			_log("ya conseguido  %s  %s (diseño %s min)" % [clock(t), h["nombre"], h["sim_min"]])

func _log(line: String) -> void:
	var f := FileAccess.open(log_path, FileAccess.READ_WRITE if FileAccess.file_exists(log_path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
	f.close()

func _on_milestone(hid: String, t: float) -> void:
	for h in Economy.data["hitos"]:
		if h["id"] != hid:
			continue
		world.message.emit("Hito: %s (%s)" % [h["nombre"], clock(t)])
		if log_on:
			_log("%s  %s (diseño %s min)%s%s" % [clock(t), h["nombre"], h["sim_min"],
				" [con ayudas]" if world.my_inv.get("help", false) else "", " · %s" % main.my_name])

# ------------------------------------------------------------------ estado
func any_open() -> bool:
	return inv_panel.visible or debug_panel.visible or main.hud.craft_panel.visible

func close_all() -> void:
	picked = -1
	inv_panel.visible = false
	debug_panel.visible = false
	main.hud.craft_panel.visible = false
	main.hud.equip_panel.visible = false
	main.hud.release_focus_all()

func toggle_inventory() -> void:
	var on := not inv_panel.visible
	close_all()
	inv_panel.visible = on
	refresh()

## Primer botón del panel abierto (foco del mando).
func first_button() -> Control:
	if inv_panel.visible:
		return _slots[0]["b"]
	if debug_panel.visible:
		return _speed_btns[0][0]
	if main.hud.craft_panel.visible:
		for id in _rows:
			if not _rows[id]["one"].disabled:
				return _rows[id]["one"]
		return _tabs.get_child(0) if _tabs.get_child_count() > 0 else null
	return null

func refresh() -> void:
	if main.local_player == null:
		return
	var inv: Dictionary = world.my_inv
	var sel := int(inv.get("sel", 0))
	for i in Inv.HOTBAR:
		_fill_slot(_hot[i], _sl(i), i == sel)
	var fm := Control.FOCUS_ALL if InputHints.gamepad else Control.FOCUS_NONE
	if inv_panel.visible:
		var cap: int = inv.get("s", []).size()
		for i in _slots.size():
			_slots[i]["b"].visible = i < cap
			_slots[i]["b"].focus_mode = fm
			if i < cap:
				_fill_slot(_slots[i], _sl(i), i == picked)
		var bag: String = inv.get("bag", "")
		_bag_icon.texture = null if bag == "" else ItemIcons.icon(bag)
		_bag_lbl.text = "Mochila: sin equipar" if bag == "" else Economy.name_of(bag)
		var sl: Variant = _sl(picked)
		var res: Dictionary = inv.get("res", {})
		_detail.text = describe(sl) if sl != null else ("Sin sitio, en reserva: " + Economy.ingredients_text(res) if not res.is_empty() else "")
		for b in [_use_btn, _quick_btn, _drop_btn]:
			b.disabled = sl == null
		_use_btn.text = "Usar"
		if sl != null:
			_use_btn.text = "Colocar" if World.BUILD.has(sl["id"]) else ("Comer" if not Economy.food_of(sl["id"]).is_empty() else "Usar")
	if main.hud.craft_panel.visible:
		_refresh_craft()
	if debug_panel.visible:
		_refresh_debug()

func _process(delta: float) -> void:
	if main.local_player == null or not world.started:
		return
	hotbar.visible = not main.build.active
	var j: Dictionary = world.eco.my_job
	job_box.visible = not j.is_empty() and not main.build.active
	if job_box.visible:
		var r: Dictionary = Economy.recipes[j["r"]]
		_job_lbl.text = "Fabricando %s%s" % [r["nombre"].to_lower(), " (quedan %d)" % j["left"] if j["left"] > 1 else ""]
		_job_bar.value = 1.0 - float(j["t"]) / maxf(float(j["total"]), 0.01)
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.25
		if main.hud.craft_panel.visible:
			_refresh_craft()
		if debug_panel.visible:
			if not world.multiplayer.is_server():
				_clock_lbl.text = "Cronómetro: lo lleva el anfitrión"
			else:
				_refresh_debug()
