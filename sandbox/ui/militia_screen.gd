# © 2026 Byleem Codex.
class_name MilitiaScreen
extends GamePanel
## Cuartel y armero: tropa, armería, órdenes de grupo y asaltos. Ratón: clic. Mando: cruceta y A, B cierra.
## Los datos los manda el anfitrión (world.militia).

var tab := "tropa"
var chosen: Dictionary = {}      # id -> false si se deja en casa (por defecto van todos)
var _ask_t := 0.0

func open() -> void:
	_ask_t = 0.0
	ui.world.militia.view = {}
	open_panel()
	_ask("srv_view")

func _ask(m: String, args: Array = []) -> void:
	ui.world.militia.ask(m, args)

func _do(m: String, args: Array = []) -> void:
	UIKit.sound("inventario_mover")
	_ask(m, args)
	rebuild()

func default_key() -> String:
	return "tab_" + tab

func signature() -> String:
	return str([tab, ui.world.militia.view, chosen])

func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	_ask_t -= delta
	if _ask_t <= 0.0:
		_ask_t = 1.0
		_ask("srv_view")

func _go(id: String) -> void:
	_do("srv_raid", [ui.world.militia.view["troop"].filter(func(s): return s["ready"] and chosen.get(s["id"], true)).map(func(s): return s["id"]), id])

func build_content() -> void:
	var v: Dictionary = ui.world.militia.view
	var a := UIKit.panel(canvas, 140, 70, 1000, 580, "Milicia")
	var x := 30
	for t in [["tropa", "Tropa"], ["asaltos", "Asaltos"]]:
		marks["tab_" + t[0]] = UIKit.button(a, t[1], x, 34, 140, 36, func():
			tab = t[0]
			rebuild(), "verde" if tab == t[0] else "")
		x += 150
	if v.is_empty():
		UIKit.label(a, "Esperando al anfitrión…", 30, 90, 16)
		return
	if int(v["wanted"]) > 0:
		UIKit.label(a, "Proscrito hasta el día %d" % v["wanted"], 640, 42, 16, UIKit.BAD)
	if tab == "tropa":
		_troop(a, v)
	else:
		_raids(a, v)
	UIHints.make(canvas, [["Enter", "A", "Elegir"], ["Esc", "B", "Cerrar"]])

func _list(p: Control, x: float, y: float, w: float, h: float) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.follow_focus = true
	p.add_child(s)
	UIKit.at(s, x, y, w, h)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(box)
	return box

func _row(list: VBoxContainer, h: float) -> Control:
	var r := Control.new()
	r.custom_minimum_size = Vector2(0, h)
	list.add_child(r)
	return r

func _troop(a: Control, v: Dictionary) -> void:
	UIKit.label(a, "Soldados %d de %d" % [v["troop"].size(), v["max"]], 30, 82, 18)
	var list := _list(a, 30, 110, 590, 340)
	for s in v["troop"]:
		var r := _row(list, 46)
		var gear: Array = s["gear"].map(func(id): return Economy.name_of(id).to_lower())
		UIKit.label(r, "%s · %s%s · salud %d" % [s["name"], s["rol"], "" if s["ready"] else " (no disponible)", s["hp"]], 0, 0, 15)
		UIKit.label(r, "sin equipo" if gear.is_empty() else ", ".join(gear), 0, 22, 12, UIKit.MUTED, 440)
		marks["out_" + s["id"]] = UIKit.button(r, "Baja", 460, 4, 100, 34, _do.bind("srv_discharge", [s["id"]]))
	for n in v["recruits"]:
		var r := _row(list, 42)
		UIKit.label(r, "%s · %s" % [n["name"], NpcDirector.oficio(n["job"])["nombre"].to_lower()], 0, 8, 15, UIKit.MUTED)
		marks["in_" + n["id"]] = UIKit.button(r, "Alistar", 460, 2, 100, 34, _do.bind("srv_enlist", [n["id"]]), "verde")
	UIKit.label(a, "Armería", 650, 82, 18)
	var stock: Array = []
	for id in v["armory"]:
		stock.append("%d %s" % [v["armory"][id], Economy.name_of(id).to_lower()])
	UIKit.label(a, "vacía" if stock.is_empty() else "\n".join(stock), 650, 110, 13, UIKit.MUTED, 320)
	marks["equip"] = UIKit.button(a, "Equipar tropa", 650, 350, 150, 38, _do.bind("srv_equip", [true]), "verde")
	marks["unequip"] = UIKit.button(a, "Devolver equipo", 810, 350, 160, 38, _do.bind("srv_equip", [false]))
	marks["put"] = UIKit.button(a, "Dejar mis armas", 650, 396, 150, 38, _do.bind("srv_rack", [true]))
	marks["take"] = UIKit.button(a, "Sacar todo", 810, 396, 160, 38, _do.bind("srv_rack", [false]))
	UIKit.label(a, "Órdenes de grupo (en tu posición)", 30, 470, 16)
	var x := 30
	for o in ["reunir", "mantener", "replegar", "atacar", "disolver"]:
		marks["ord_" + o] = UIKit.button(a, o.capitalize(), x, 498, 150, 38, _do.bind("srv_order", [o]))
		x += 160

func _raids(a: Control, v: Dictionary) -> void:
	var e: Dictionary = v["exp"]
	if not e.is_empty():
		var what: String = {"ida": "De camino a %s", "combate": "Combatiendo en %s", "vuelta": "Volviendo de %s"}[e["phase"]] % e["name"]
		UIKit.label(a, "%s · %d soldados · %d s" % [what, e["troop"], e["t"]], 30, 90, 18)
		marks["retreat"] = UIKit.button(a, "Retirada", 30, 130, 160, 40, _do.bind("srv_retreat"), "rojo")
		return
	UIKit.label(a, "¿Quién va?", 30, 82, 18)
	var troop := _list(a, 30, 110, 260, 430)
	for s in v["troop"]:
		if not s["ready"]:
			continue
		var id: String = s["id"]
		var on: bool = chosen.get(id, true)
		marks["go_" + id] = UIKit.button(_row(troop, 40), "%s %s" % ["[x]" if on else "[ ]", s["name"]], 0, 2, 230, 34, func():
			chosen[id] = not on
			rebuild(), "verde" if on else "")
	UIKit.label(a, "¿Adónde?", 320, 82, 18)
	var places := _list(a, 320, 110, 650, 430)
	if v["targets"].is_empty():
		UIKit.label(_row(places, 40), "No hay nada a tiro.", 0, 8, 15)
	for t in v["targets"]:
		var r := _row(places, 52)
		UIKit.label(r, t["name"], 0, 2, 16)
		UIKit.label(r, "%d m · %d s de ida · %s" % [t["dist"], t["secs"], "proscrito: hay recompensa" if t["outlaw"] else "inocente: te marcarán"],
			0, 26, 12, UIKit.MUTED if t["outlaw"] else UIKit.BAD)
		marks["raid_" + t["id"]] = UIKit.button(r, "Asaltar", 500, 6, 120, 36, func():
			if t["outlaw"]:
				_go(t["id"])
			else:
				confirm("¿Asaltar a gente inocente?", _go.bind(t["id"])), "rojo")
