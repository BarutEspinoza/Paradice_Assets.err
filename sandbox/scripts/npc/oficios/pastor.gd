# © 2026 Byleem Codex.
extends NpcJob
## Llena los comederos, recoge huevos, leche y lana, y de noche cierra las cancelas de su zona.

func tarea(n: NPC) -> Dictionary:
	if Clock.is_night(w.hora):
		for t in en_zona(n, "cancela"):
			if w.get_bld(t).get("o", false):
				return hacer(t, 3.0, func():
					var b := w.get_bld(t)
					b["o"] = false
					w.animals.pens.invalidate()
					w._bc("cl_bld", [t.x, t.y, b]), "interact", "encerrando")
	var z: Array = d.zona(n)
	var animals: Array = []
	for id in w.animals.list:
		var a: Animal = w.animals.list[id]
		var at := a.combat_pos()
		if a.tamed and at.x >= z[0] - 2 and at.x <= z[2] + 2 and at.y >= z[1] - 2 and at.y <= z[3] + 2:
			animals.append(a)
	var shears: bool = Economy.tool_of(n.ficha["equipo"].get("herramienta", {}).get("id", "")).get("tipo", "") == "tijeras"
	for a in animals:
		for item in a.ready_items:
			var tool := String(AnimalDirector.species(a.kind)["productos"][item].get("herramienta", ""))
			if not a.young and (tool != "tijeras" or shears):
				return hacer(a.tile(), float(conf(n)["tarea_s"]), func():
					if is_instance_valid(a) and a.ready_items.has(item):
						gana(n, item, int(a.ready_items[item]))
						a.ready_items.erase(item)
						w.animals.dirty = true, "pick_up", "atendiendo")
	for t in en_zona(n, "gallinero"):
		if Eco.total(w.get_bld(t).get("buf", {})) > 0:
			return hacer(t, 10.0, func():
				var b := w.get_bld(t)
				for k in b.get("buf", {}):
					gana(n, k, int(b["buf"][k]))
				b["buf"] = {}
				w._bc("cl_bld", [t.x, t.y, b]), "pick_up", "recogiendo huevos")
	var troughs := en_zona(n, "comedero")
	for t in troughs:
		if Eco.total(w.get_bld(t).get("feed", {})) < 10:
			var chest: Variant = d.cofre_con(n, "forraje")
			if chest == null:
				return falta("forraje en los cofres")
			return hacer(t, 8.0, func():
				var have := NpcStore.contar(NpcStore.cofre(w, chest), "forraje")
				var b := w.get_bld(t)
				var m := mini(have, 20)
				if m > 0 and not b.is_empty() and NpcStore.sacar(w, chest, {"forraje": m}):
					var food: Dictionary = b.get_or_add("feed", {})
					food["forraje"] = int(food.get("forraje", 0)) + m
					w._bc("cl_bld", [t.x, t.y, b]), "interact", "dando de comer")
	if animals.is_empty() and troughs.is_empty():
		return falta("animales o comederos en su zona")
	return {}
