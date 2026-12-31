# © 2026 Byleem Codex.
class_name Candidates
extends RefCounted
## Gente que busca trabajo en la taberna. Sale de la semilla, el pueblo y la semana; no se guarda salvo a quién
## ya se ha contratado. Fichas con el formato del plan («NPC: necesidades, oficios y rutinas»).

static func cfg() -> Dictionary:
	return VillagePlan.data["gente"]

## `expert`: la reputación del que pregunta permite ver al trabajador experto (nivel 3).
static func list(v: Dictionary, seed_value: int, day: int, taken: Array, expert: bool) -> Array:
	var week := (day - 1) / int(cfg()["cambian_dias"])
	var n := int(cfg()["cuantos"][v["kind"]])
	var res: Array = []
	for i in n + int(expert):
		var id := "c_%d_%d_%d_%d_%d" % [v["id"].x, v["id"].y, v["id"].z, week, i]
		if id in taken:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([seed_value, id])
		var level := 3 if i == n else (2 if rng.randf() < 0.3 else 1)
		var traits: Array = cfg()["rasgos"].duplicate()
		var first: String = traits.pop_at(rng.randi_range(0, traits.size() - 1))
		var second: String = traits[rng.randi_range(0, traits.size() - 1)]
		res.append({"id": id, "nombre": cfg()["nombres"][rng.randi_range(0, cfg()["nombres"].size() - 1)],
			"pueblo": v["name"], "pueblo_id": v["id"],
			"oficio": cfg()["oficios"][rng.randi_range(0, cfg()["oficios"].size() - 1)], "nivel": level,
			"rasgos": [first, second], "sueldo": int(cfg()["sueldo_base"]) + level * int(cfg()["sueldo_por_nivel"]),
			"aspecto": cfg()["aspectos"][rng.randi_range(0, cfg()["aspectos"].size() - 1)],
			"necesidades": {"hambre": 80, "descanso": 80, "animo": 60, "salud": 100, "paga_debida": 0},
			"estado": "ocio"})
	return res
