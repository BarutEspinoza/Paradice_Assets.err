# © 2026 Byleem Codex.
extends NpcJob
## Patrulla las esquinas de su zona. El combate lo lleva el director cuando hay un enemigo a la vista.

func tarea(n: NPC) -> Dictionary:
	var z: Array = d.zona(n)
	var corners := [Vector2i(z[0], z[1]), Vector2i(z[2], z[1]), Vector2i(z[2], z[3]), Vector2i(z[0], z[3])]
	var i := int(n.ficha.get("ronda", 0))
	return hacer(corners[i % 4], 8.0, func(): n.ficha["ronda"] = i + 1, "idle_alt", "de guardia")
