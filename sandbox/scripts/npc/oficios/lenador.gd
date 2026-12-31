# © 2026 Byleem Codex.
extends NpcJob
## Tala los árboles de su zona y replanta cada uno.

func tarea(n: NPC) -> Dictionary:
	var t: Variant = mas_cercano(n, recursos(n, ["tree"]))
	if t == null:
		return falta("árboles en su zona" if d.plantones_en(d.zona(n)) == 0 else "esperar a que crezcan los plantones")
	return hacer(t, float(conf(n)["tarea_s"]), func():
		if not quitar(t):
			return
		for e in Economy.data["recursos"]["tree"]:
			if e["id"] == "tronco":
				gana(n, "tronco", randi_range(int(e["min"]), int(e["max"])))
		d.replantar(t)        # el plantón sale del mismo árbol
		d.gastar(n), String(conf(n)["anim"]), "talando")
