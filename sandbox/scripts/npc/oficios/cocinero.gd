# © 2026 Byleem Codex.
extends NpcJob
## Cocina para todos en la cocina de leña con lo que haya en los cofres.

func tarea(n: NPC) -> Dictionary:
	var stoves := NpcStore.edificios(w, "cocina", d.centro(n), float(NpcDirector.mundo("cofre_m")))
	if stoves.is_empty():
		return falta("una cocina de leña")
	var chest: Variant = d.cofre_de(n)
	if chest == null:
		return falta("un cofre con ingredientes")
	var b := NpcStore.cofre(w, chest)
	for id in Economy.recipes:
		if Economy.station_of(id) != "cocina" or not Economy.visible_recipe(id):
			continue
		var r: Dictionary = Economy.recipes[id]
		var out: String = r["resultado"]
		var f := Economy.food_of(out)
		if float(f.get("hambre", 0)) <= 0.0 or out == "pocion_salud" or NpcStore.contar(b, out) >= int(conf(n)["reserva"]):
			continue
		if r["ingredientes"].keys().all(func(k): return NpcStore.contar(b, k) >= int(r["ingredientes"][k])):
			return hacer(stoves[0], maxf(float(r["tiempo_s"]), 10.0), func():
				if NpcStore.sacar(w, chest, r["ingredientes"]):
					var made := {out: int(r["cantidad"])}
					NpcStore.meter(w, chest, made)
					for k in made:
						gana(n, k, made[k]), "interact", "cocinando %s" % Economy.name_of(out).to_lower())
	return falta("ingredientes para cocinar")
