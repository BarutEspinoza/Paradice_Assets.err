# © 2026 Byleem Codex.
extends NpcJob
## Pica las rocas y vetas de su zona (las vetas no vuelven) o trabaja la mina que haya en ella.

func tarea(n: NPC) -> Dictionary:
	var c := conf(n)
	var t: Variant = mas_cercano(n, recursos(n, ["rock", "ore"]))
	if t != null:
		return hacer(t, float(c["tarea_s"]), func():
			var p := w.prop_present(t)
			if p.is_empty() or not quitar(t):
				return
			var table: Array = Economy.data["recursos"].get(p["id"] if p["kind"] == "ore" else p["kind"], Economy.data["recursos"].get(p["kind"], []))
			for e in table:
				if randf() < float(e["p"]):
					gana(n, e["id"], randi_range(int(e["min"]), int(e["max"])))
			d.gastar(n), String(c["anim"]), "picando")
	var minas := en_zona(n, "mina")
	if minas.is_empty():
		return falta("rocas o una mina en su zona")
	return hacer(minas[0], float(c["tarea_s"]), func():
		for id in c["mina"]:
			var e: Array = c["mina"][id]
			if randf() < float(e[2]):
				gana(n, id, randi_range(int(e[0]), int(e[1])))
		d.gastar(n), String(c["anim"]), "en la mina")
