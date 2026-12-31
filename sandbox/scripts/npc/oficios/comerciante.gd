# © 2026 Byleem Codex.
extends NpcJob
## Vende lo que sobra en los cofres (deja una reserva) y echa las monedas en la caja de sueldos.
## Precios propios en data/npc.json: los pueblos no intervienen todavía.

func tarea(n: NPC) -> Dictionary:
	var boxes := NpcStore.edificios(w, "caja_sueldos", d.centro(n), float(NpcDirector.mundo("caja_m")))
	if boxes.is_empty():
		return falta("una caja de sueldos donde dejar las monedas")
	var chest: Variant = d.entrega_de(n)
	if chest == null:
		return falta("un cofre con excedentes")
	var c := conf(n)
	var b := NpcStore.cofre(w, chest)
	for id in c["venta"]:
		var spare := NpcStore.contar(b, id) - int(c["reserva"])
		var lot := mini(spare, int(c["lote"]))
		if lot > 0 and int(lot * float(c["venta"][id])) >= 1:
			return hacer(boxes[0], float(c["tarea_s"]), func():
				var box: Vector2i = boxes[0]
				if not w.get_bld(box).is_empty() and NpcStore.sacar(w, chest, {id: lot}):
					NpcStore.poner_monedas(w, box, NpcStore.monedas(w.get_bld(box)) + int(lot * float(c["venta"][id]))), \
				"interact", "vendiendo %s" % Economy.name_of(id).to_lower())
	return falta("excedentes que vender")
