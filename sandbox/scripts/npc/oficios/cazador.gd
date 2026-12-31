# © 2026 Byleem Codex.
extends NpcJob
## Caza animales salvajes cerca de su zona y trae la carne y la piel.

func tarea(n: NPC) -> Dictionary:
	var at := d.centro(n)
	var z: Array = d.zona(n)
	var reach := Vector2(z[2] - z[0], z[3] - z[1]).length() * 0.5 + float(conf(n)["radio_extra"])
	var prey: Animal = null
	var bd := reach
	for id in w.animals.list:
		var a: Animal = w.animals.list[id]
		if a.tamed or a.young or a.leader != 0 or not AnimalDirector.data["sacrificio"].has(a.kind):
			continue
		var dist := a.combat_pos().distance_to(at)
		if dist < bd:
			bd = dist
			prey = a
	if prey == null:
		return falta("caza cerca de su zona")
	var pid := prey.id
	return hacer(prey.tile(), float(conf(n)["tarea_s"]), func():
		var a: Animal = w.animals.list.get(pid)
		if a == null or a.tamed or a.combat_pos().distance_to(n.combat_pos()) > 6.0:
			return
		var out: Dictionary = AnimalDirector.data["sacrificio"][a.kind]
		for k in out:
			gana(n, k, int(out[k]))
		w.animals.remove(pid)
		d.gastar(n), "attack_slash1", "cazando")
