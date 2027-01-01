# © 2026 Byleem Codex.
class_name TradeScreen
extends GamePanel
## Pueblo: comprar y vender en un puesto, gaceta y encargos en el tablón, mapa con el cartógrafo.
## Ratón: clic. Mando: cruceta y A, LB/RB cambia de pestaña, B cierra. Los datos los manda el anfitrión.

const TABS := {"comprar": "Comprar", "vender": "Vender", "gaceta": "Gaceta", "encargos": "Encargos", "mapa": "Mapa"}
const GROUPS := [["comprar", "vender"], ["gaceta", "encargos"], ["mapa"]]
const REFRESH_S := 1.0

var village := Vector3i.ZERO
var tab := "comprar"
var own_board := false          # abierto en un tablón propio: solo la gaceta
var _ask_t := 0.0
var _scroll: ScrollContainer
var _scroll_pos := 0

func open_on(vid: Vector3i, p_tab: String, p_own: bool = false) -> void:
	village = vid
	tab = p_tab
	own_board = p_own
	_scroll_pos = 0
	_ask_t = 0.0
	ui.world.villages.view = {}
	open_panel()
	_request()

func _request() -> void:
	_ask_t = REFRESH_S
	ui.world.villages.ask("srv_view", [village])

func _view() -> Dictionary:
	var v: Dictionary = ui.world.villages.view
	return v if v.get("id") == village else {}

func tabs() -> Array:
	if own_board:
		return ["gaceta"]
	for g in GROUPS:
		if tab in g:
			return g
	return [tab]

func coins() -> int:
	return Inv.count(_inv(), Trade.COIN)

func signature() -> String:
	return str([tab, _view(), _inv().get("s"), _inv().get("bag")])

func default_key() -> String:
	return "tab_" + tab

func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	_ask_t -= delta
	if _ask_t <= 0.0:
		_request()

func select_tab(t: String) -> void:
	tab = t
	_scroll_pos = 0
	want = "tab_" + t
	UIKit.sound("inventario_mover")
	rebuild()

func handle(ev: InputEvent) -> bool:
	var d := 0
	if ev.is_action_pressed("rot_izq"):
		d = -1
	elif ev.is_action_pressed("rot_der"):
		d = 1
	if d == 0:
		return false
	var list := tabs()
	select_tab(list[posmod(list.find(tab) + d, list.size())])
	return true

func _do(m: String, args: Array) -> void:
	if _scroll != null and is_instance_valid(_scroll):
		_scroll_pos = _scroll.scroll_vertical
	UIKit.sound("inventario_mover")
	ui.world.villages.ask(m, [village] + args)

func build_content() -> void:
	var v := _view()
	var title := "Pueblo" if v.is_empty() else "%s (%s)" % [v["name"], v["kind"]]
	var p := UIKit.panel(canvas, 230, 90, 820, 560, title)
	if v.is_empty():
		UIKit.label(p, "Esperando al pueblo…", 40, 60, 18)
		return
	var x := 30
	for t in tabs():
		marks["tab_" + t] = UIKit.button(p, TABS[t], x, 40, 130, 38, select_tab.bind(t), "verde" if t == tab else "")
		x += 140
	UIKit.label(p, "Monedas: %d" % coins(), 560, 40, 18, UIKit.INK, 230, HORIZONTAL_ALIGNMENT_RIGHT)
	UIKit.label(p, "Reputación: %d (%s)" % [v["rep"], v["rank"]], 500, 64, 14, UIKit.MUTED, 290, HORIZONTAL_ALIGNMENT_RIGHT)
	match tab:
		"comprar":
			_build_goods(p, v, true)
		"vender":
			_build_goods(p, v, false)
		"gaceta":
			_build_gazette(p, v)
		"encargos":
			_build_quests(p, v)
		"mapa":
			_build_map(p, v)
	UIHints.make(canvas, [["Enter", "A", "Elegir"], [InputHints.kb("Q/E"), InputHints.btn("LB/RB").replace(" ", "_"), "Pestaña"], ["Esc", "B", "Cerrar"]])

func _list(p: Control) -> VBoxContainer:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	p.add_child(_scroll)
	UIKit.at(_scroll, 30, 116, 760, 420)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_scroll.add_child(v)
	_scroll.set_deferred("scroll_vertical", _scroll_pos)
	return v

func _row(list: VBoxContainer, h: int) -> Panel:
	var row := Control.new()
	row.custom_minimum_size = Vector2(740, h)
	list.add_child(row)
	return UIKit.rect(row, 2, 0, 736, h, UIKit.flat(Color("f5e6bd"), Color("9a7244"), 2))

func _build_goods(p: Control, v: Dictionary, buying: bool) -> void:
	var list := _list(p)
	var goods: Dictionary = v["goods"]
	var any := false
	for item in goods:
		var g: Array = goods[item]
		var have := Inv.count(_inv(), item) - int(_inv().get("bag", "") == item)
		var price: int = g[0] if buying else g[1]
		var n := int(g[2]) if buying else have
		if n <= 0 or price <= 0:
			continue
		any = true
		var r := _row(list, 60)
		UISlot.make(r, 6, 2, "none", 0, {"id": item, "n": 1}).mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIKit.label(r, Economy.name_of(item), 72, 8, 17)
		UIKit.label(r, ("Quedan %d · llevas %d" % [n, have]) if buying else "Llevas %d" % n, 72, 33, 13, UIKit.MUTED)
		UIKit.label(r, "%d c/u" % price, 340, 18, 17, UIKit.INK, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		var verb := "Comprar" if buying else "Vender"
		var m := "srv_buy" if buying else "srv_sell"
		var one := UIKit.button(r, verb + " 1", 460, 10, 130, 38, _do.bind(m, [item, 1]), "verde")
		marks["one_" + item] = one
		one.focus_entered.connect(func(): want = "one_" + item)
		var ten := mini(n, 10)
		if ten > 1 and Economy.max_dur(item) == 0:
			var b := UIKit.button(r, "%s %d" % [verb, ten], 600, 10, 126, 38, _do.bind(m, [item, ten]))
			marks["ten_" + item] = b
			b.focus_entered.connect(func(): want = "ten_" + item)
	if not any:
		var r := _row(list, 60)
		UIKit.label(r, "No queda nada a la venta." if buying else "No llevas nada que aquí compren.", 20, 18, 17)

func _build_gazette(p: Control, v: Dictionary) -> void:
	var g: Dictionary = v["gazette"]
	UIKit.label(p, "La Gaceta de %s · %s, día %d" % [v["name"], String(g["season"]).replace("otono", "otoño"), g["day"]], 32, 90, 18)
	var list := _list(p)
	for line in g["lines"]:
		var r := _row(list, 52)
		UIKit.label(r, line["t"], 14, 6, 15, UIKit.INK, 708)

func _build_quests(p: Control, v: Dictionary) -> void:
	var list := _list(p)
	if v["quests"].is_empty():
		UIKit.label(_row(list, 60), "Hoy no hay encargos: al pueblo no le falta nada.", 20, 18, 17)
	for q in v["quests"]:
		var r := _row(list, 70)
		var qid: int = q["id"]
		UIKit.label(r, Quests.text(q), 14, 8, 16, UIKit.INK, 540)
		UIKit.label(r, "%s · reputación +%d · hasta el día %d" % [Quests.pay(q), q["rep"], q["until"]], 14, 42, 13, UIKit.MUTED)
		var mine: bool = q["by"] == v["me"]
		var b: Button
		if q["by"] == "":
			b = UIKit.button(r, "Aceptar", 580, 16, 140, 38, _do.bind("srv_accept", [qid]), "verde")
		elif mine and q.has("caravan"):
			UIKit.label(r, "En marcha", 580, 24, 14, UIKit.MUTED)
		elif mine:
			b = UIKit.button(r, "Entregar", 580, 16, 140, 38, _do.bind("srv_finish", [qid]), "verde")
		else:
			UIKit.label(r, "Lo lleva %s" % q["by"], 580, 24, 14, UIKit.MUTED)
		if b != null:
			marks["q%d" % qid] = b
			b.focus_entered.connect(func(): want = "q%d" % qid)

func _build_map(p: Control, v: Dictionary) -> void:
	UIKit.label(p, "«Te dibujo lo que hay a una buena caminata de aquí: pueblos y ruinas incluidos.»", 60, 160, 18, UIKit.INK, 700, HORIZONTAL_ALIGNMENT_CENTER)
	marks["map"] = UIKit.button(p, "Comprar el mapa (%d monedas)" % v["map_price"], 260, 280, 300, 48, _do.bind("srv_map", []), "verde")
