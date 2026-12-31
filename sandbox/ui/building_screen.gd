# © 2026 Byleem Codex.
class_name BuildingScreen
extends GamePanel
## Aserradero, mina y huerto (bocetos 13 y 14): almacén de salida, bandera «lleno», recoger y mejorar.

const INFO := {
	"aserradero": ["Aserradero y vivero", "Un buey o una vaca mueve la máquina: planta, tala y apila.", "t_bosque_floor"],
	"mina": ["Mina y cantera", "Cantera con carretillas y montones de piedra.", "t_playa_floor"],
	"huerto": ["Huerto", "El huerto crece solo: pasa a recoger la cosecha.", "t_bosque_floor"],
	"invernadero": ["Invernadero", "Bajo vidrio crece todo el año; en invierno, a la mitad.", "t_bosque_floor"],
}

var tile := Vector2i.ZERO

func default_key() -> String:
	return "collect"

func bld() -> Dictionary:
	return ui.world.get_bld(tile)

func signature() -> String:
	var b := bld()
	var a := ui.world.animals.assigned(tile)
	var c := _candidate()
	return str([b.get("buf"), b.get("level"), _inv().get("s"), b.get("why"), b.get("feed"),
		[] if a == null else [a.id, a.health], -1 if c == null else c.id])

func _candidate() -> Animal:
	var res := ui.world.animals.candidates(tile, ui.world.multiplayer.get_unique_id())
	return null if res.is_empty() else res[0]

func _works() -> bool:
	return bld().get("type", "") in Eco.WORK

func rate(b: Dictionary) -> float:
	var l: Dictionary = Eco.levels_of(b["type"])[int(b["level"]) - 1]
	return 60.0 / float(l["ciclo"]) * float(l["n"])

func build_content() -> void:
	var b := bld()
	if b.is_empty():
		return
	var type: String = b["type"]
	var info: Array = INFO.get(type, [World.BUILD[type]["label"], "", "t_bosque_floor"])
	var levels := Eco.levels_of(type)
	var lv := int(b["level"])
	var cap := Eco.capacity_of(b)
	var buf: Dictionary = b.get("buf", {})
	var stock := Eco.total(buf)
	var full := stock >= cap
	var a := UIKit.panel(canvas, 176, 66, 520, 602, info[0])
	UIKit.label(a, info[1], 22, 28, 13, UIKit.MUTED)
	var art := UIKit.rect(a, 22, 52, 476, 178, UIKit.flat(Color("4a2a14")))
	art.clip_contents = true
	UIKit.tiled(art, info[2], 4, 4, 468, 170)
	_illustration(art, type)
	UIKit.label(a, "Almacén", 22, 252, 18)
	if full:
		var flag := UIKit.rect(a, 244, 246, 254, 30, UIKit.flat(Color("c02c22"), Color("3a0c08"), 3))
		var l := UIKit.label(flag, "¡LLENO! Producción detenida", 0, 5, 16, Color.WHITE, 254, HORIZONTAL_ALIGNMENT_CENTER)
		UIKit.shadow(l, Color("3a0c08"))
	else:
		var stopped := type in Eco.WORK and String(b.get("why", "sin_animal")) != ""
		UIKit.label(a, "PARADO" if stopped else "Produciendo", 300, 254, 16, UIKit.BAD if stopped else UIKit.OK, 198, HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := UIKit.rect(a, 22, 280, 476, 28, UIKit.flat(Color("3a2416"), Color("241409"), 3))
	var w := 470.0 * clampf(float(stock) / maxf(cap, 1), 0.0, 1.0)
	UIKit.rect(bar, 3, 3, w, 22, UIKit.flat(Color("c02c22" if full else "7ca83c")))
	UIKit.rect(bar, 3, 3, w, 3, UIKit.flat(Color("e86050" if full else "a8d060")))
	UIKit.outline(UIKit.label(bar, "%d / %d" % [stock, cap], 0, 5, 16, Color.WHITE, 476, HORIZONTAL_ALIGNMENT_CENTER))
	var stacks: Array = []
	for k in buf:
		var n := int(buf[k])
		while n > 0 and stacks.size() < 8:
			var m := mini(n, Economy.stack_of(k))
			stacks.append({"id": k, "n": m})
			n -= m
	for i in 8:
		var s := UISlot.make(a, 22 + i * 60, 318, "none", i, stacks[i] if i < stacks.size() else null)
		s.tooltip_text = "" if s.data == null else Slots.tooltip(s.data)
	var collect_b := UIKit.button(a, "Recoger todo", 22, 386, 190, 40, collect, "verde")
	marks["collect"] = collect_b
	var note := "Lleno: recoge para que siga." if full else "%d %s/min · lleno en %d min" % [roundi(rate(b)),
		Economy.name_of(Economy.data["edificios"][type]["principal"]).to_lower(), ceili((cap - stock) / maxf(rate(b), 0.01))]
	if type in Eco.WORK and String(b.get("why", "sin_animal")) != "":
		var why := String(b.get("why", "sin_animal"))
		note = "Parado: %s." % Eco.WHY[why]
		UIKit.label(a, "Lo que ya había en el almacén no se pierde.", 22, 468, 13, UIKit.MUTED)
		if why == "sin_animal":
			var help := UIKit.label(a, "Desde esta versión necesita un buey o una vaca: átalo con el lazo, tráelo cerca y asígnalo aquí.", 22, 488, 13, UIKit.MUTED, 476)
			help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UIKit.label(a, note, 22, 444, 16, UIKit.BAD)
	else:
		UIKit.label(a, note, 224, 398, 13, UIKit.MUTED)

	var r := UIKit.panel(canvas, 714, 66, 440, 602, "Nivel %d" % lv)
	UIKit.label(r, "Requisitos", 22, 34, 18)
	var reqs: Array = []
	if type in ["huerto", "invernadero"]:
		reqs = [["ic_bayas", "Cuidados", "El huerto no necesita nada más"]]
	else:
		_work_cards(r, b)
	for i in reqs.size():
		var card := UIKit.rect(r, 22, 64 + i * 72, 396, 66, UIKit.flat(Color("f5e6bd"), Color("9a7244"), 3))
		var sl := UIKit.rect(card, 8, 5, 56, 56, UIKit.box("slot", 1.5, 6))
		UIKit.picture(sl, UIKit.art(reqs[i][0]), 4, 4, 48, 48)
		UIKit.label(card, reqs[i][1], 74, 13, 16)
		UIKit.label(card, reqs[i][2], 74, 38, 13, UIKit.MUTED)
		UIKit.label(card, "Cumplido", 290, 23, 16, UIKit.OK, 94, HORIZONTAL_ALIGNMENT_RIGHT)
	var cost := ui.world.upgrade_cost(b)
	if cost.is_empty():
		UIKit.label(r, "Nivel máximo", 22, 220, 18)
	else:
		UIKit.label(r, "Mejora: nivel %d > %d" % [lv, lv + 1], 22, 220, 18)
		var next: Dictionary = levels[lv]
		UIKit.label(r, "Almacén %d > %d · %d > %d por minuto" % [cap, next["alm"], roundi(rate(b)), roundi(60.0 / float(next["ciclo"]) * float(next["n"]))], 22, 246, 13, UIKit.MUTED)
		var keys: Array = cost.keys()
		var step := minf(59.0, 176.0 / maxi(keys.size(), 1))
		for i in keys.size():
			var y := 264.0 + i * step
			var sl := UISlot.make(r, 22, y, "none", 0, {"id": keys[i], "n": 1})
			sl.scale = Vector2.ONE * minf(1.0, (step - 3) / 56.0)
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var have := Inv.count(_inv(), keys[i])
			UIKit.label(r, Economy.name_of(keys[i]), 90, y + step / 2 - 14, 16)
			UIKit.label(r, "%d / %d" % [have, cost[keys[i]]], 300, y + step / 2 - 14, 16, UIKit.OK if have >= cost[keys[i]] else UIKit.BAD, 118, HORIZONTAL_ALIGNMENT_RIGHT)
		var ok := Inv.has(_inv(), cost)
		var up := UIKit.button(r, "Mejorar" if ok else "Faltan materiales", 22, 446, 396, 40, upgrade, "verde" if ok else "no")
		up.disabled = not ok
		marks["upgrade"] = up
	var hints := [["R", "X", "Recoger todo"], ["U", "Y", "Mejorar"]]
	if type in Eco.WORK:
		hints.append_array([["T", "LB", "Poner o quitar animal"], ["G", "RB", "Meter forraje"]])
	hints.append(["Esc", "B", "Cerrar"])
	UIHints.make(canvas, hints)

## Los dos requisitos del vivero y la mina, cada uno con su botón.
func _work_cards(r: Control, b: Dictionary) -> void:
	var a := ui.world.animals.assigned(tile)
	var c := _candidate()
	var food: Dictionary = b.get("feed", {})
	var have := Inv.count(_inv(), "forraje") + Inv.count(_inv(), "forraje_rico")
	var who := "Ninguno" if a == null else "%s: %s" % [a.kind.capitalize(), a.health]
	if a == null and c != null:
		who = "Cerca: %s (%s)" % [c.kind, c.health]
	var cards := [
		["ic_buey", "Buey o vaca", who, a != null and a.health == "sano", "Quitar" if a != null else "Asignar",
			a != null or c != null, toggle_animal, "animal"],
		["ic_saco", "Forraje: %d" % Eco.total(food), "Come 20 por hora · llevas %d" % have, Eco.total(food) > 0, "Meter",
			have > 0, put_food, "feed"],
	]
	for i in cards.size():
		var d: Array = cards[i]
		var card := UIKit.rect(r, 22, 64 + i * 72, 396, 66, UIKit.flat(Color("f5e6bd"), Color("9a7244"), 3))
		var sl := UIKit.rect(card, 8, 5, 56, 56, UIKit.box("slot", 1.5, 6))
		UIKit.picture(sl, UIKit.art(d[0]), 4, 4, 48, 48)
		UIKit.label(card, d[1], 74, 13, 16)
		UIKit.label(card, d[2], 74, 38, 13, UIKit.OK if d[3] else UIKit.BAD)
		var btn := UIKit.button(card, d[4], 282, 13, 104, 40, d[6], "verde" if d[5] else "no")
		btn.disabled = not d[5]
		marks[d[7]] = btn

func _illustration(art: Control, type: String) -> void:
	if type == "mina":
		for d in [[0, -10], [96, -16], [192, -12], [40, 40]]:
			UIKit.picture(art, UIKit.art("nat_rock_big"), d[0], d[1], 126, 88)
	else:
		for i in 4:
			for j in 3:
				UIKit.picture(art, UIKit.art("nat_fir_young"), 8 + i * 46, 6 + j * 56, 44, 66)
	if not type in ["huerto", "invernadero"]:
		var ring := Control.new()
		art.add_child(ring)
		ring.draw.connect(func():
			for i in 24:
				ring.draw_arc(Vector2(278, 90), 46, i * TAU / 24, (i + 0.55) * TAU / 24, 6, Color("e8d29a"), 4.0))
		UIKit.rect(art, 268, 62, 16, 50, UIKit.flat(Color("8b5830"), Color("2a170c"), 3))
		UIKit.rect(art, 272, 76, 66, 10, UIKit.flat(Color("a56c38"), Color("2a170c"), 3))
		UIKit.picture(art, UIKit.art("buey"), 306, 54, 104, 80)
		if type == "aserradero":
			UIKit.picture(art, UIKit.art("mat_log_oak"), 396, 96, 68, 66)
			UIKit.picture(art, UIKit.art("mat_woodpile_pile"), 386, 14, 92, 82)

func collect() -> void:
	ui.world.ask("srv_interact", [tile.x, tile.y])
	want = "collect"
	rebuild()

func upgrade() -> void:
	ui.world.ask("srv_upgrade", [tile.x, tile.y])
	rebuild()

func toggle_animal() -> void:
	if not _works():
		return
	var id := -1
	if ui.world.animals.assigned(tile) == null:
		var c := _candidate()
		if c == null:
			ui.world.message.emit("No hay ningún buey o vaca tuyo cerca: tráelo con el lazo.")
			return
		id = c.id
	ui.world.eco.ask("srv_assign", [tile.x, tile.y, id])
	want = "animal"
	rebuild()

func put_food() -> void:
	if not _works():
		return
	ui.world.eco.ask("srv_feed", [tile.x, tile.y])
	want = "feed"
	rebuild()

func handle(ev: InputEvent) -> bool:
	var key: int = ev.physical_keycode if ev is InputEventKey and ev.pressed and not ev.echo else 0
	var btn: int = ev.button_index if ev is InputEventJoypadButton and ev.pressed else -1
	if key == KEY_R or btn == JOY_BUTTON_X:
		collect()
	elif key == KEY_U or btn == JOY_BUTTON_Y:
		upgrade()
	elif key == KEY_T or btn == JOY_BUTTON_LEFT_SHOULDER:
		toggle_animal()
	elif key == KEY_G or btn == JOY_BUTTON_RIGHT_SHOULDER:
		put_food()
	else:
		return false
	return true
