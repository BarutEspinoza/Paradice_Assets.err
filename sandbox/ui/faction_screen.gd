# © 2026 Byleem Codex.
class_name FactionScreen
extends GamePanel
## Trato en el campamento de una facción: actitud, relaciones, regalar, comerciar y tu asentamiento.
## Todo se pide al anfitrión (world.factions).

var faction := "rastrojeros"

func default_key() -> String:
	return "loot"

func signature() -> String:
	var f := ui.world.factions
	return str([faction, f.groups.get(faction, {}).get("stock", {}), f.memory.att, f.politics.state, f.tribute, f.vassals, ui.world.my_inv])

func _ask(m: String, args: Array = []) -> void:
	UIKit.sound("inventario_mover")
	ui.world.factions.ask(m, args)
	rebuild()

func build_content() -> void:
	var f := ui.world.factions
	var me := String(ui.world.get_parent().my_name)
	var att := f.attitude(faction, me)
	var trade := att > int(Factions.cfg("umbrales")["trato"])
	var a := UIKit.panel(canvas, 140, 70, 480, 580, Factions.title(faction))
	UIKit.label(a, "Actitud: %d%s" % [att, " · comercian contigo" if trade else ""], 30, 34, 18)
	var y := 64
	for other in f.list():
		if other != faction:
			UIKit.label(a, "%s: %s" % [Factions.title(other), f.relation(faction, other)], 30, y, 14, UIKit.MUTED)
			y += 22
	UIKit.label(a, "Tu asentamiento: %s" % f.rank(me), 30, y + 8, 16)
	y += 40
	if not f.tribute.get(me, {}).is_empty():
		marks["tribute"] = UIKit.button(a, "Cobrar tributo", 30, y, 200, 36, _ask.bind("srv_tribute"), "verde")
		y += 44
	if f.rank(me) in ["ciudad", "reino"]:
		for t in f.towns:
			if not f.vassals.has(t["id"]):
				marks["v_" + t["id"]] = UIKit.button(a, "Pedir vasallaje a %s" % t["name"], 30, y, 320, 34, _ask.bind("srv_vassal", [t["stock"]]))
				y += 40
	marks["loot"] = UIKit.button(a, "Saquear", 30, 520, 160, 38, func():
		confirm("¿Saquear su campamento?", _ask.bind("srv_loot", [faction])), "rojo")
	var b := UIKit.panel(canvas, 640, 70, 500, 580, "Trueque")
	var stock: Dictionary = f.groups.get(faction, {}).get("stock", {})
	var rows: Array = []
	for item in stock:
		if int(stock[item]) > 0 and item != Trade.COIN and trade:
			rows.append(["Comprar 1 %s (tienen %d)" % [Economy.name_of(item).to_lower(), stock[item]], "srv_trade", [faction, item, 1, true]])
	var inv := Inv.norm(ui.world.my_inv.duplicate(true)) if ui.world.my_inv.has("s") else {}
	var seen := {}
	for s in inv.get("s", []):
		if s != null and not seen.has(s["id"]) and s["id"] != Trade.COIN and Trade.base_price(s["id"]) > 0:
			seen[s["id"]] = true
			var label := Economy.name_of(s["id"]).to_lower()
			rows.append(["Regalar 1 %s" % label, "srv_gift", [faction, s["id"], 1]])
			if trade:
				rows.append(["Vender 1 %s" % label, "srv_trade", [faction, s["id"], 1, false]])
	for i in mini(rows.size(), 12):
		marks["r%d" % i] = UIKit.button(b, rows[i][0], 30, 34 + i * 42, 440, 36, _ask.bind(rows[i][1], rows[i][2]))
	if rows.is_empty():
		UIKit.label(b, "No llevas nada que les sirva.", 30, 34, 16, UIKit.MUTED)
	UIHints.make(canvas, [["Enter", "A", "Elegir"], ["Esc", "B", "Cerrar"]])
