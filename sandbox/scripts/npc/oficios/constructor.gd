# © 2026 Byleem Codex.
extends NpcJob
## Repara: vuelve a poner lo que falte del plano guardado de su zona, gastando materiales de los cofres.

func tarea(n: NPC) -> Dictionary:
	var fix := _reparar(n)
	if fix.has("t"):
		return fix
	var plan: Dictionary = n.ficha.get("plano", {})
	if plan.is_empty():
		return fix if not fix.is_empty() else falta("un plano (guárdalo desde su ficha)")
	var keys: Array = plan.keys()
	keys.sort_custom(func(a, b): return a.y < b.y)
	var short := ""
	for k in keys:
		var b: Dictionary = plan[k]
		# las celdas de arriba van con su base: contarlas aparte cobraría la pieza varias veces
		if b.has("top") or not w.building.get_block(k).is_empty():
			continue
		var cost: Dictionary = b.get("c", {})
		if cost.is_empty():
			cost = Building.cost_of(Building.id_of(b), b["m"])
		var chest: Variant = _cofre_con(n, cost)
		if chest == null:
			short = Economy.ingredients_text(cost)
			continue
		var t := Vector2i(k.x, k.z)
		if n.vetada(t):
			continue
		return hacer(t, float(conf(n)["tarea_s"]), func():
			# can_place protege de levantar un muro encima de un jugador o de un obstáculo nuevo
			var tall := Building.height_of(b)
			for i in tall:
				if not w.building.get_block(k + Vector3i(0, i, 0)).is_empty():
					return
			if w.building._player_overlap(w.building.boxes_of(k, b)) or not NpcStore.sacar(w, chest, cost):
				return
			var base := b.duplicate()
			base.erase("dmg")
			w._bc_blk(k, base)
			for i in range(1, tall):
				var top := base.duplicate()
				top.erase("c")
				top["top"] = i
				w._bc_blk(k + Vector3i(0, i, 0), top)
			d.gastar(n), "use_tool", "reparando")
	if short != "":
		return falta("materiales: %s" % short)
	return fix

func _cofre_con(n: NPC, cost: Dictionary) -> Variant:
	for c in d.cofres(n):
		var box := NpcStore.cofre(w, c)
		if cost.keys().all(func(i): return NpcStore.contar(box, i) >= int(cost[i])):
			return c
	return null

## Lo dañado (no roto) de la finca: se arregla por lo mismo que con el martillo, sacado de los cofres.
func _reparar(n: NPC) -> Dictionary:
	var at := d.centro(n)
	var short := ""
	for k in w.defense.damaged():
		var t := Vector2i(k.x, k.z)
		if n.vetada(t) or at.distance_to(Vector2(t.x + 0.5, t.y + 0.5)) > float(NpcDirector.mundo("cofre_m")) or w.villages.protects(k):
			continue
		var cost := Estructuras.repair_cost(w.building.get_block(k))
		var chest: Variant = _cofre_con(n, cost)
		if chest == null:
			short = Economy.ingredients_text(cost)
			continue
		return hacer(t, float(conf(n)["tarea_s"]), func():
			if float(w.building.get_block(k).get("dmg", 0.0)) > 0.0 and NpcStore.sacar(w, chest, cost):
				w.defense.restore(k)
				d.gastar(n), "use_tool", "reparando")
	return falta("materiales: %s" % short) if short != "" else {}
