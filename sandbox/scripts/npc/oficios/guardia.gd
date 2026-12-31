# © 2026 Byleem Codex.
extends NpcJob
## Patrulla las esquinas de su zona. El combate lo lleva el director cuando hay un enemigo a la vista.

func tarea(n: NPC) -> Dictionary:
	if n.ficha.get("rol", "") == "vigia":       # su puesto es el campanario o la torre
		var towers: Array = w.defense.watchtowers().filter(func(p): return p["pos"].distance_to(d.centro(n)) < 60.0)
		if not towers.is_empty():
			var k: Vector3i = towers[0]["key"]
			return hacer(Vector2i(k.x, k.z), 30.0, func(): pass, "idle", "de vigía")
	var z: Array = d.zona(n)
	var corners := [Vector2i(z[0], z[1]), Vector2i(z[2], z[1]), Vector2i(z[2], z[3]), Vector2i(z[0], z[3])]
	var i := int(n.ficha.get("ronda", 0))
	return hacer(corners[i % 4], 8.0, func(): n.ficha["ronda"] = i + 1, "idle_alt", "de guardia")
