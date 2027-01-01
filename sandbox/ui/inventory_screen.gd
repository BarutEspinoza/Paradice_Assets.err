# © 2026 Byleem Codex.
class_name InventoryScreen
extends GamePanel
## Inventario (bocetos 09 y 10): equipo, casillas, mochila, barra rápida y fabricación cercana.

var recipe := ""

const ARM_LABELS := ["Cabeza", "Torso", "Piernas", "Botas"]
const ARM_GHOST := ["ic_casco", "ic_peto", "ic_placas", "ic_saco"]

func default_key() -> String:
	return "inv%d" % Inv.HOTBAR

func _station() -> String:
	var near: Array = ui._near_stations()
	return near[1] if near.size() > 1 else "mano"

func _recipes() -> Array:
	var res: Array = []
	for id in ui.recipes_of(_station()):
		if Eco.unlocked(_inv(), id):
			res.append(id)
	# primero lo que se puede hacer ya
	var can: Array = res.filter(func(i): return Inv.has(_inv(), Economy.recipes[i]["ingredientes"]))
	for i in res:
		if not i in can:
			can.append(i)
	return can.slice(0, 4)

func signature() -> String:
	var inv := _inv()
	var lp: Player = ui.main.local_player
	return str([inv.get("s"), inv.get("arm"), inv.get("bag"), inv.get("res"), _station(), _recipes(), int(lp.hp), int(lp.food), recipe, held, lp.loadout])

func build_content() -> void:
	var inv := _inv()
	var lp: Player = ui.main.local_player
	var eq := UIKit.panel(canvas, 62, 72, 370, 560, "Equipo")
	var arm := Slots.armor_of(inv)
	for i in 4:
		var y := 34.0 + i * 81
		var s := slot(eq, 22, y, "arm", i, arm[i])
		s.ghost = ARM_GHOST[i]
		UIKit.label(eq, ARM_LABELS[i], 6, y + 58, 13, UIKit.MUTED, 88, HORIZONTAL_ALIGNMENT_CENTER)
	var view := UIKit.rect(eq, 85, 34, 200, 232, UIKit.flat(Color("d8bd86"), Color("7a5230"), 4))
	view.clip_contents = true
	var tex := Profiles.portrait(lp.info.get("id", ""), 0, lp.loadout)
	if tex != null:
		var sz := tex.get_size() * 4.0
		UIKit.picture(view, tex, 100 - sz.x / 2, 232 - sz.y + 8, sz.x, sz.y)
	var bag_id: String = inv.get("bag", "")
	var right := [["bag", 0, "Mochila", null if bag_id == "" else {"id": bag_id, "n": 1}, "ic_mochila"], ["arm", 4, "Izquierda", arm[4], "ic_escudo"]]
	for i in right.size():
		var y := 34.0 + i * 81
		var s := slot(eq, 292, y, right[i][0], right[i][1], right[i][3])
		s.ghost = right[i][4]
		UIKit.label(eq, right[i][2], 276, y + 58, 13, UIKit.MUTED, 88, HORIZONTAL_ALIGNMENT_CENTER)
	UIKit.button(eq, "Apariencia (Tab)", 85, 280, 200, 34, func(): ui.main.toggle_equipment(), "", 14)
	UIKit.label(eq, "Armadura %d      Vida %d/100      Comida %d/100" % [Slots.armor_points(inv), ceili(lp.hp), ceili(lp.food)], 16, 372, 13, UIKit.MUTED, 338, HORIZONTAL_ALIGNMENT_CENTER)

	var p := UIKit.panel(canvas, 444, 72, 420, 560, "Inventario")
	draw_bags(p, 22, 32, 296, "Barra rápida (teclas 1 a 3)")
	var total: int = inv["s"].size() - Inv.HOTBAR
	var note := "Sin mochila: %d huecos, %d con la barra." % [total, total + Inv.HOTBAR] if bag_id == "" else \
		"%s equipada: %d huecos, %d con la barra." % [Economy.name_of(bag_id), total, total + Inv.HOTBAR]
	var res: Dictionary = inv.get("res", {})
	if not res.is_empty():
		note = "Sin sitio, en reserva: " + Economy.ingredients_text(res)
	UIKit.label(p, note, 22, 248, 13, UIKit.MUTED, 376)
	var hint := Control.new()
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(hint)
	UIKit.at(hint, 22, 394, 376, 50)
	hint.draw.connect(func():
		var m := UIKit.MUTED
		if InputHints.gamepad:
			UIKit.draw_parts(hint, [["gp", "X"], ["t", "usar ·"], ["gp", "Y"], ["t", "soltar ·"], ["gp", "R3"], ["t", "mover rápido"]], 0, 0, 13, m, true, Color.TRANSPARENT)
		else:
			UIKit.draw_parts(hint, [["k", "Shift"], ["t", "+clic mover rápido · clic der. separar mitad"]], 0, 0, 13, m, true, Color.TRANSPARENT)
			UIKit.draw_parts(hint, [["k", "U"], ["t", "usar ·"], ["k", "Supr"], ["t", "soltar"]], 0, 26, 13, m, true, Color.TRANSPARENT))
	var sel: Variant = null
	if not held.is_empty():
		sel = Slots.get_at(inv, {}, held[0], held[1])
	if sel != null:
		UIKit.label(p, "%s\n%s" % [Slots.title(sel["id"]), Slots.describe(sel)], 22, 446, 13, UIKit.INK, 376)
	marks["usar"] = UIKit.button(p, _use_text(sel), 22, 514, 118, 34, use, "", 14)
	marks["rapida"] = UIKit.button(p, "Mover rápido", 146, 514, 128, 34, func():
		if not held.is_empty():
			quick_move(held)
			held = []
			rebuild(), "", 14)
	marks["soltar"] = UIKit.button(p, "Tirar al suelo", 280, 514, 118, 34, drop_held, "", 14)
	for k in ["usar", "rapida", "soltar"]:
		marks[k].disabled = sel == null

	var f := UIKit.panel(canvas, 876, 72, 342, 560, "Fabricar")
	var st := _station()
	UIKit.label(f, "A mano" if st == "mano" else "%s cerca" % Economy.name_of(st), 22, 32, 16, UIKit.INK if st == "mano" else UIKit.OK)
	var list := _recipes()
	if not recipe in list:
		recipe = list[0] if not list.is_empty() else ""
	for i in list.size():
		var id: String = list[i]
		var r: Dictionary = Economy.recipes[id]
		var y := 56.0 + i * 71
		var card := UIKit.card(f, 22, y, 298, 66, func():
			recipe = id
			want = "r" + id
			rebuild(), id == recipe)
		marks["r" + id] = card
		var icon := UISlot.make(card, 6, 5, "none", 0, {"id": r["resultado"], "n": 1})
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UIKit.label(card, "%s%s" % [r["nombre"], " × %d" % r["cantidad"] if r["cantidad"] > 1 else ""], 74, 13, 16)
		UIKit.label(card, Economy.ingredients_text(r["ingredientes"]), 74, 38, 13, UIKit.MUTED)
		if not Inv.has(inv, r["ingredientes"]):
			card.modulate.a = 0.6
	var make := UIKit.button(f, "Fabricar", 22, 342, 298, 40, func(): ui.world.eco.ask("srv_craft", [recipe, 1]), "verde")
	make.disabled = recipe == "" or not Inv.has(inv, Economy.recipes[recipe]["ingredientes"])
	marks["fabricar"] = make
	if st == "mano":
		dashed(f, 22, 392, 298, 66)
		UIKit.label(f, "Sin mesa cerca solo se ve lo que se hace a mano. Para lo demás necesitas una mesa de trabajo.", 30, 398, 13, UIKit.MUTED, 282)
	UIHints.make(canvas, [[InputHints.kb("I").replace(" ", "_") + " Esc", InputHints.btn("View").replace(" ", "_") + " B", "Cerrar"], ["Enter", "A", "Coger / dejar"], [InputHints.kb("C").replace(" ", "_"), "Y", "Fabricar" if not InputHints.gamepad else "Soltar"]])

func _use_text(sl: Variant) -> String:
	if sl == null:
		return "Usar"
	if World.BUILD.has(sl["id"]):
		return "Colocar"
	if not Economy.food_of(sl["id"]).is_empty():
		return "Comer"
	if Slots.arm_slot_of(sl["id"]) >= 0 or Slots.is_bag(sl["id"]):
		return "Equipar"
	return "Usar"

func _target() -> Array:
	if not held.is_empty():
		return held
	var f := focused_slot()
	return f.ref() if f != null and f.data != null else []

func use() -> void:
	var t := _target()
	if t.is_empty() or t[0] == "none":
		return
	var sl: Variant = Slots.get_at(_inv(), {}, t[0], t[1])
	if sl == null:
		return
	var id: String = sl["id"]
	held = []
	if World.BUILD.has(id):
		ui.close_all()
		ui.main._begin_place(id)
	elif not Economy.food_of(id).is_empty():
		ui.close_all()
		ui.main.eat(id)
	elif Slots.arm_slot_of(id) >= 0 and t[0] == "inv":
		transfer(t, ["arm", Slots.arm_slot_of(id)], false)
		rebuild()
	elif Slots.is_bag(id) and t[0] == "inv":
		transfer(t, ["bag", 0], false)
		rebuild()
	elif not Economy.tool_of(id).is_empty():
		ui.main.equip_item(id)
		ui.close_all()

func drop_held() -> void:
	var t := _target()
	held = []
	if not t.is_empty() and t[0] == "inv":
		ui.world.eco.ask("srv_slot", ["drop", t[1]])
		rebuild()

func handle(ev: InputEvent) -> bool:
	if ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_X:
				use()
			JOY_BUTTON_Y:
				drop_held()
			JOY_BUTTON_RIGHT_STICK:
				var t := _target()
				held = []
				if not t.is_empty():
					quick_move(t)
					rebuild()
			_:
				return false
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode == KEY_U:
			use()
		elif ev.physical_keycode == KEY_DELETE:
			drop_held()
		else:
			return false
		return true
	return false
