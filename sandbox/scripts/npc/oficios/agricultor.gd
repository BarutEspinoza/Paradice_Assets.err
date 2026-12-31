# © 2026 Byleem Codex.
extends NpcJob
## Cosecha lo que den los huertos e invernaderos de su zona y los cuida (crecen antes, según la estación).

func tarea(n: NPC) -> Dictionary:
	var list := en_zona(n, "huerto") + en_zona(n, "invernadero")
	if list.is_empty():
		return falta("un huerto en su zona")
	for t in list:
		var b := w.get_bld(t)
		if Eco.total(b.get("buf", {})) >= 3:
			return hacer(t, 20.0, func():
				var bb := w.get_bld(t)
				if bb.is_empty():
					return
				for k in bb.get("buf", {}):
					gana(n, k, int(bb["buf"][k]))
				bb["buf"] = {}
				bb["stock"] = 0.0
				w._bc("cl_bld", [t.x, t.y, bb]), "pick_up", "cosechando")
	var t2: Vector2i = list[randi() % list.size()]
	return hacer(t2, 40.0, func():
		var b := w.get_bld(t2)
		if b.is_empty():
			return
		# regar y escardar: un cuarto de ciclo extra
		var l: Dictionary = Eco.levels_of(b["type"])[int(b["level"]) - 1]
		b["t"] = float(b.get("t", 0.0)) + 0.25 * float(l["ciclo"]) * w.sky.crop_mult(b["type"], t2)
		d.gastar(n), "use_tool", "cuidando el huerto")
