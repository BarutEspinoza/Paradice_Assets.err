# © 2026 Byleem Codex.
extends NpcJob
## Repara: vuelve a poner lo que falte del plano guardado de su zona, gastando materiales de los cofres.

func tarea(n: NPC) -> Dictionary:
	var plan: Dictionary = n.ficha.get("plano", {})
	if plan.is_empty():
		return falta("un plano (guárdalo desde su ficha)")
	var keys: Array = plan.keys()
	keys.sort_custom(func(a, b): return a.y < b.y)
	var short := ""
	for k in keys:
		if not w.building.get_block(k).is_empty():
			continue
		var b: Dictionary = plan[k]
		var cost: Dictionary = b.get("c", {})
		if cost.is_empty():
			cost = Building.cost_of(b["p"], b["m"])
		var chest: Variant = null
		for c in d.cofres(n):
			var box := NpcStore.cofre(w, c)
			if cost.keys().all(func(i): return NpcStore.contar(box, i) >= int(cost[i])):
				chest = c
				break
		if chest == null:
			short = Economy.ingredients_text(cost)
			continue
		var t := Vector2i(k.x, k.z)
		if n.vetada(t):
			continue
		return hacer(t, float(conf(n)["tarea_s"]), func():
			# can_place protege de levantar un muro encima de un jugador o de un obstáculo nuevo
			if not w.building.get_block(k).is_empty() or w.building._player_overlap(w.building.boxes_of(k, b)) \
					or not NpcStore.sacar(w, chest, cost):
				return
			w._bc_blk(k, b.duplicate())
			if b["p"] == "puerta":
				for i in range(1, Building.DOOR_H):
					var top := b.duplicate()
					top.erase("c")
					top["top"] = i
					w._bc_blk(k + Vector3i(0, i, 0), top)
			d.gastar(n), "use_tool", "reparando")
	return falta("materiales: %s" % short) if short != "" else {}
