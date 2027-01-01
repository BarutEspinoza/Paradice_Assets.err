# © 2026 Byleem Codex.
class_name CraftScreen
extends GamePanel
## Fabricación (boceto 12): categorías, recetas y detalle. La lógica (estación, desbloqueo, cola) es la de Eco.

const GROUPS := [["Herramientas", ["herramientas", "agricultura_y_ganaderia"], "ic_pico"], ["Armas", ["armas"], "ic_espada"],
	["Armaduras", ["armaduras", "mochilas"], "ic_casco"], ["Materiales", ["materiales"], "ic_tablas"],
	["Construcción", ["construccion", "estaciones", "edificios"], "ic_mesa"], ["Comida", ["comida_y_remedios"], "ic_pan"],
	["Muebles", ["muebles_y_luz"], "ic_silla"]]

var category := ""
var recipe := ""
var _scroll_pos := 0
var _scroll: ScrollContainer

func default_key() -> String:
	return "r" + recipe

func _shown() -> Array:
	var res: Array = []
	for id in ui.recipes_of(ui.station):
		if Eco.unlocked(_inv(), id):
			res.append(id)
	return res

func _groups() -> Array:
	var shown := _shown()
	return GROUPS.filter(func(g): return shown.any(func(i): return Economy.recipes[i]["categoria"] in g[1]))

func signature() -> String:
	var near: Array = ui._near_stations()
	if not ui.station in near:
		ui.station = "mano"
	var j: Dictionary = ui.world.eco.my_job
	return str([near, ui.station, _shown(), category, recipe, _inv().get("s"), j.get("r", ""), j.get("left", 0)])

## Cuántas veces se puede fabricar con lo que se lleva.
func times(id: String) -> int:
	var n := 999
	var cost: Dictionary = Economy.recipes[id]["ingredientes"]
	for k in cost:
		n = mini(n, Inv.count(_inv(), k) / int(cost[k]))
	return n

func select_category(c: String) -> void:
	category = c
	recipe = ""
	_scroll_pos = 0
	want = "c" + c
	rebuild()

func build_content() -> void:
	var near: Array = ui._near_stations()
	var shown := _shown()
	var groups := _groups()
	if not groups.any(func(g): return g[0] == category):
		category = groups[0][0] if not groups.is_empty() else ""
	var x := 640.0 - near.size() * 85.0
	for t in near:
		var on: bool = t == ui.station
		var b := UIKit.button(canvas, "A mano" if t == "mano" else Economy.name_of(t), x, 14, 164, 34, func():
			ui.station = t
			recipe = ""
			want = "s" + t
			rebuild(), "verde" if on else "", 14)
		marks["s" + t] = b
		x += 170
	var a := UIKit.panel(canvas, 130, 82, 240, 546, "Categoría")
	for i in groups.size():
		var g: Array = groups[i]
		var card := UIKit.card(a, 22, 32 + i * 70, 196, 64, select_category.bind(g[0]), g[0] == category)
		var sl := UIKit.rect(card, 6, 4, 56, 56, UIKit.box("slot", 1.5, 6))
		UIKit.picture(sl, UIKit.art(g[2]), 4, 4, 48, 48)
		UIKit.label(card, g[0], 68, 21, 17)
		marks["c" + g[0]] = card
	var p := UIKit.panel(canvas, 382, 82, 340, 546, "Recetas")
	var list: Array = []
	for g in groups:
		if g[0] == category:
			list = shown.filter(func(i): return Economy.recipes[i]["categoria"] in g[1])
	# primero lo que se puede hacer
	var ordered: Array = list.filter(func(i): return times(i) > 0)
	ordered.append_array(list.filter(func(i): return times(i) == 0))
	if not recipe in ordered:
		recipe = ordered[0] if not ordered.is_empty() else ""
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	p.add_child(_scroll)
	UIKit.at(_scroll, 16, 28, 312, 480)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_scroll.add_child(v)
	for id in ordered:
		var r: Dictionary = Economy.recipes[id]
		var row := Control.new()
		row.custom_minimum_size = Vector2(300, 68)
		v.add_child(row)
		var card := UIKit.card(row, 6, 2, 290, 64, func():
			_scroll_pos = _scroll.scroll_vertical
			recipe = id
			want = "r" + id
			rebuild(), id == recipe)
		marks["r" + id] = card
		card.focus_entered.connect(func(): _scroll_pos = _scroll.scroll_vertical)
		var icon := UISlot.make(card, 6, 4, "none", 0, {"id": r["resultado"], "n": 1})
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIKit.label(card, r["nombre"], 70, 12, 16)
		var n := times(id)
		var lacking: Array = []
		for k in r["ingredientes"]:
			if Inv.count(_inv(), k) < int(r["ingredientes"][k]):
				lacking.append(Economy.name_of(k).to_lower())
		UIKit.label(card, "Puedes hacer %d" % n if n > 0 else "Falta: " + ", ".join(lacking), 70, 36, 13, UIKit.MUTED)
		if n == 0:
			card.modulate.a = 0.6
	_scroll.set_deferred("scroll_vertical", _scroll_pos)
	var d := UIKit.panel(canvas, 734, 82, 416, 546, "Detalle")
	var locked: int = ui.recipes_of(ui.station).size() - shown.size()
	if recipe == "":
		UIKit.label(d, "No hay recetas descubiertas aquí.", 22, 60, 16, UIKit.MUTED, 372)
	else:
		var r: Dictionary = Economy.recipes[recipe]
		var frame := UIKit.rect(d, 22, 34, 104, 104, UIKit.flat(Color("d8bd86"), Color("7a5230"), 4))
		UIKit.picture(frame, UIKit.icon(r["resultado"]), 4, 4, 96, 96)
		UIKit.label(d, "%s%s" % [r["nombre"], " × %d" % r["cantidad"] if r["cantidad"] > 1 else ""], 140, 46, 24 if r["nombre"].length() < 18 else 18)
		var desc := Slots.describe({"id": r["resultado"], "n": 1}).split("\n")
		var dl := UIKit.label(d, "%s\n%s\nTarda %d s" % [desc[0], desc[1] if desc.size() > 1 and not desc[1].begins_with("Sirve") else "", r["tiempo_s"]], 140, 80, 13, UIKit.MUTED, 254)
		if Settings.text_scale() > 1.0:
			UIKit.fit_height(dl, 68.0, 13)
		UIKit.label(d, "Ingredientes (tienes / necesitas)", 22, 150, 18)
		var keys: Array = r["ingredientes"].keys()
		var step := minf(60.0, 236.0 / maxi(keys.size(), 1))
		for i in keys.size():
			var k: String = keys[i]
			var y := 178.0 + i * step
			var sl := UISlot.make(d, 22, y, "none", 0, {"id": k, "n": 1})
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sl.scale = Vector2.ONE * minf(1.0, (step - 4) / 56.0)
			var have := Inv.count(_inv(), k)
			UIKit.label(d, Economy.name_of(k), 90, y + step / 2 - 14, 16)
			UIKit.label(d, "%d / %d" % [have, r["ingredientes"][k]], 294, y + step / 2 - 14, 18,
				UIKit.OK if have >= int(r["ingredientes"][k]) else UIKit.BAD, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		var n := times(recipe)
		var one := UIKit.button(d, "Fabricar ×1", 22, 420, 172, 46, craft.bind(1), "verde")
		var five := UIKit.button(d, "×5" if n >= 5 else ("×5 (hay para %d)" % n), 204, 420, 190, 46, craft.bind(5), "" if n >= 5 else "no", 16)
		one.disabled = n < 1
		five.disabled = n < 1
		marks["one"] = one
		marks["five"] = five
	var j: Dictionary = ui.world.eco.my_job
	if not j.is_empty():
		var jr: Dictionary = Economy.recipes[j["r"]]
		UIKit.label(d, "Fabricando %s (quedan %d)" % [jr["nombre"].to_lower(), j["left"]], 22, 478, 13, UIKit.OK)
		marks["cancel"] = UIKit.button(d, "Cancelar", 284, 474, 110, 34, func():
			ui.world.eco.ask("srv_cancel")
			rebuild(), "rojo", 14)
	elif locked > 0:
		UIKit.label(d, "%d recetas por descubrir" % locked, 22, 500, 13, UIKit.MUTED)
	UIHints.make(canvas, [["Enter", "A", "Elegir / fabricar"], ["R", "X", "Fabricar ×5"], ["Q E", "LB RB", "Categoría"], [InputHints.kb("C").replace(" ", "_") + " Esc", InputHints.btn("Y").replace(" ", "_") + " B", "Cerrar"]])

func craft(n: int) -> void:
	if recipe != "":
		ui.world.eco.ask("srv_craft", [recipe, n])
		rebuild()

func handle(ev: InputEvent) -> bool:
	var key: int = ev.physical_keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	var btn: int = ev.button_index if ev is InputEventJoypadButton and ev.pressed else -1
	var d := 0
	if key == KEY_Q or btn == JOY_BUTTON_LEFT_SHOULDER:
		d = -1
	elif key == KEY_E or btn == JOY_BUTTON_RIGHT_SHOULDER:
		d = 1
	if d != 0:
		var groups := _groups()
		for i in groups.size():
			if groups[i][0] == category:
				select_category(groups[posmod(i + d, groups.size())][0])
				break
		return true
	if key == KEY_R or btn == JOY_BUTTON_X:
		craft(5)
		return true
	return false
