# © 2026 Byleem Codex.
extends NpcJob
## Cura con vendas a los heridos y levanta a los caídos.

func tarea(n: NPC) -> Dictionary:
	var worst: NPC = null
	var hp := 70.0
	for id in d.list:
		var o: NPC = d.list[id]
		var s := float(o.ficha["necesidades"]["salud"])
		if o != n and s < hp and o.combat_pos().distance_to(n.combat_pos()) < float(NpcDirector.mundo("cofre_m")):
			hp = s
			worst = o
	if worst == null:
		return {}
	var chest: Variant = d.cofre_con(n, "vendaje")
	if chest == null:
		return falta("vendas en los cofres")
	var c := conf(n)
	var target := worst.npc_id
	return hacer(Vector2i(floori(worst.st.x), floori(worst.st.z)), float(c["tarea_s"]), func():
		var o: NPC = d.list.get(target)
		if o != null and o.combat_pos().distance_to(n.combat_pos()) < 3.0 and NpcStore.sacar(w, chest, {"vendaje": 1}):
			d.curar(o, float(c["cura"])), "interact", "curando")
