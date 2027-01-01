# © 2026 Byleem Codex.
class_name EcoUI
extends Control
## Coordina los paneles de la partida (ui/): barra rápida, inventario, fabricación, cofre, edificios,
## ayudas de prueba (F3) y el registro de hitos del «modo prueba de economía».

static var log_path := "user://economia_log.txt"

var main: Node
var world: World
var log_on := false
var station := "mano"            # estación elegida en el panel de fabricación
var picked := -1                 # hueco marcado desde fuera (capturas)
var inv_panel: InventoryScreen
var chest_panel: ChestScreen
var bld_panel: BuildingScreen
var craft: CraftScreen
var trade: TradeScreen
var npc_panel: NpcScreen
var militia_panel: MilitiaScreen
var faction_panel: FactionScreen
var project_panel: ProjectScreen
var credits_panel: CreditsScreen
var debug_panel: PanelContainer
var hotbar: Control
var job_box: PanelContainer
var _hot: Array = []
var _held_lbl: Label
var _job_bar: ProgressBar
var _job_lbl: Label
var _had_arm: Array = ["", "", ""]
var _poll := 0.0
var _clock_lbl: Label
var _miles_lbl: Label
var _speed_btns: Array = []

func setup(p_main: Node) -> void:
	main = p_main
	world = main.world
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIKit.theme()
	_build_hotbar()
	inv_panel = InventoryScreen.new()
	chest_panel = ChestScreen.new()
	bld_panel = BuildingScreen.new()
	craft = CraftScreen.new()
	trade = TradeScreen.new()
	npc_panel = NpcScreen.new()
	militia_panel = MilitiaScreen.new()
	faction_panel = FactionScreen.new()
	project_panel = ProjectScreen.new()
	credits_panel = CreditsScreen.new()
	for p in panels():
		add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		p.setup(self)
	main.hud.craft_panel = craft
	_build_debug()
	world.eco.milestone.connect(_on_milestone)
	world.project.party.connect(open_credits)

func panels() -> Array:
	return [inv_panel, chest_panel, bld_panel, craft, trade, npc_panel, militia_panel, faction_panel, project_panel, credits_panel]

## Panel de partida abierto, o null.
func active_panel() -> GamePanel:
	for p in panels():
		if p.visible:
			return p
	return null

# ------------------------------------------------------------------ piezas comunes
static func _label(parent: Node, text: String, size: int = 16, alpha: float = 1.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", UIKit.LIGHT)
	l.modulate.a = alpha
	parent.add_child(l)
	return l

static func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme = UIKit.theme()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

# ------------------------------------------------------------------ barra rápida y progreso
func _build_hotbar() -> void:
	hotbar = Control.new()
	hotbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hotbar)
	for i in Inv.HOTBAR:
		var s := UISlot.make(hotbar, i * 64, 0, "inv", i, null)
		s.key = str(i + 1)
		s.pressed.connect(func(): main.select_hot(i))
		_hot.append(s)
	_held_lbl = UIKit.label(hotbar, "", 0, 58, 14, Color.WHITE, 184, HORIZONTAL_ALIGNMENT_CENTER)
	_held_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	UIKit.outline(_held_lbl)
	job_box = main.hud._panel(0.85)
	job_box.visible = false
	add_child(job_box)
	var jh := HBoxContainer.new()
	jh.add_theme_constant_override("separation", 10)
	job_box.add_child(jh)
	_job_lbl = _label(jh, "", 14)
	_job_bar = ProgressBar.new()
	_job_bar.custom_minimum_size = Vector2(160, 16)
	_job_bar.max_value = 1.0
	_job_bar.step = 0.0
	_job_bar.show_percentage = false
	_job_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_job_bar.add_theme_stylebox_override("background", UIKit.flat(Color("3a2416"), Color("241409"), 3))
	_job_bar.add_theme_stylebox_override("fill", UIKit.flat(Color("e6b92c")))
	jh.add_child(_job_bar)
	var cancel := _button(jh, "Cancelar", func(): world.eco.ask("srv_cancel"))
	cancel.focus_mode = Control.FOCUS_NONE

# ------------------------------------------------------------------ abrir y cerrar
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
	if main.local_player == null:
		return
	close_all()
	var near := _near_stations()
	# por defecto, la primera estación cercana
	station = st if st in near else (near[1] if near.size() > 1 else "mano")
	craft.category = ""
	craft.recipe = ""
	craft.open_panel()
	refresh()

func open_npc(id: String) -> void:
	close_all()
	npc_panel.npc_id = id
	npc_panel.open_panel()

func open_militia() -> void:
	close_all()
	militia_panel.open()

func open_faction(id: String) -> void:
	close_all()
	faction_panel.faction = id
	faction_panel.open_panel()

## El Gran Faro, si el jugador está junto a él (o junto a una torre de piedra donde fundarlo).
func open_project() -> bool:
	var lp: Player = main.local_player
	if lp == null or world.project.spot(Vector2(lp.px, lp.pz)) == null:
		return false
	close_all()
	project_panel.open_panel()
	return true

func open_credits() -> void:
	if main.local_player == null:
		return
	close_all()
	credits_panel.open_panel()

func open_chest(t: Vector2i) -> void:
	close_all()
	chest_panel.tile = t
	chest_panel.open_panel()

func open_building(t: Vector2i) -> void:
	close_all()
	bld_panel.tile = t
	bld_panel.open_panel()

## Puesto, tablón o cartógrafo de un pueblo. `own` = tablón construido por un jugador.
func open_trade(vid: Vector3i, tab: String, own: bool = false) -> void:
	close_all()
	trade.open_on(vid, tab, own)

# ------------------------------------------------------------------ ayudas de prueba
func _build_debug() -> void:
	debug_panel = main.hud._panel(1.0)
	debug_panel.visible = false
	debug_panel.position = Vector2(200, 40)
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
	_button(h, "Radio de mundo 300 m / normal", func(): world.ask("srv_set_radius", [300.0 if world.radius > 1000.0 else (World.NEW_RADIUS_V3 if world.gen >= 3 else 62500.0)]))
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
	if not main.multiplayer.is_server():
		debug_panel.visible = false
		main.world.message.emit("Las ayudas de prueba son solo del anfitrión.")
		return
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
	return active_panel() != null or debug_panel.visible

func close_all() -> void:
	picked = -1
	for p in panels():
		p.close_panel()
	debug_panel.visible = false
	main.hud.equip_panel.visible = false
	main.hud.release_focus_all()

func toggle_inventory() -> void:
	if main.local_player == null:
		return
	var on := not inv_panel.visible
	close_all()
	if on:
		inv_panel.open_panel()
	refresh()

func first_button() -> Control:
	if debug_panel.visible:
		return _speed_btns[0][0]
	var p := active_panel()
	return p.first if p != null else null

## Teclas y botones del panel abierto; true = consumido.
func handle(ev: InputEvent) -> bool:
	var p := active_panel()
	return p != null and p.handle(ev)

## Lo que se lleva puesto se ve en el personaje.
func _show_armor() -> void:
	var lp: Player = main.local_player
	if not world.my_inv.has("s") or lp.info.is_empty() or not lp.info.has("equipment"):
		return
	var arm := Slots.armor_of(world.my_inv)
	var base := CharLayers.decode(CharLayers.encode(lp.info.get("loadout", {})))
	for d in [[0, "head"], [1, "body"], [4, "off_hand"]]:
		var k: int = [0, 1, 4].find(d[0])
		var id: String = "" if arm[d[0]] == null else arm[d[0]]["id"]
		if id == _had_arm[k]:
			continue
		_had_arm[k] = id
		var vis: String = base.get(d[1], "")
		if id != "":
			if d[1] == "head":
				vis = "cap" if id.begins_with("gorro") else "helmet"
			elif d[1] == "body":
				vis = "leather" if id.ends_with("cuero") else "plate"
			else:
				vis = "shield_round" if id.ends_with("madera") else "shield_heater"
		if vis == "" or vis in CharLayers.options(lp.info, d[1]):
			lp.equip(d[1], vis)

func refresh() -> void:
	if main.local_player == null:
		return
	var inv: Dictionary = world.my_inv
	var sel := int(inv.get("sel", 0))
	var s: Array = inv.get("s", [])
	for i in Inv.HOTBAR:
		_hot[i].set_data(s[i] if i < s.size() else null, i == sel)
	_held_lbl.text = Economy.name_of(s[sel]["id"]) if sel < s.size() and s[sel] != null else ""
	_show_armor()
	var p := active_panel()
	if p != null:
		p.rebuild(false)
	if debug_panel.visible:
		_refresh_debug()

func _process(delta: float) -> void:
	if main.local_player == null or not world.started:
		return
	var open := active_panel() != null
	hotbar.visible = not main.build.active and not open and not main.hud.pause_box.visible
	var view: Vector2 = main.hud.size
	hotbar.position = Vector2(view.x / 2 - 92, view.y - 80)
	var j: Dictionary = world.eco.my_job
	job_box.visible = not j.is_empty() and not main.build.active and not open
	if job_box.visible:
		var r: Dictionary = Economy.recipes[j["r"]]
		_job_lbl.text = "Fabricando %s%s" % [r["nombre"].to_lower(), " (quedan %d)" % j["left"] if j["left"] > 1 else ""]
		_job_bar.value = 1.0 - float(j["t"]) / maxf(float(j["total"]), 0.01)
		job_box.position = Vector2(view.x / 2 - job_box.size.x / 2, view.y - 132)
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.25
		if debug_panel.visible:
			if not world.multiplayer.is_server():
				_clock_lbl.text = "Cronómetro: lo lleva el anfitrión"
			else:
				_refresh_debug()
