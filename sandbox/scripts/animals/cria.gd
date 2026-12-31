# © 2026 Byleem Codex.
class_name Cria
extends RefCounted
## Cría: dos adultos sanos, comidos y con agua en el mismo cercado cerrado. Una vez al día de juego se sortea;
## gestación y crecimiento los cuenta AnimalDirector. Máximo por casillas: grandes y pequeños aparte.

const BOVINE := ["vaca", "buey"]

static func _group(kind: String) -> String:
	return "bovino" if kind in BOVINE else kind

static func room(d: AnimalDirector, pen: Dictionary, large: bool) -> int:
	var per := int(AnimalDirector.cfg("casillas_grande" if large else "casillas_pequeno"))
	var n := 0
	for id in d.list:
		var a: Animal = d.list[id]
		if a.tamed and pen["tiles"].has(a.tile()) and bool(AnimalDirector.species(a.kind)["grande"]) == large:
			n += 1 + (1 if a.preg >= 0.0 else 0)
	return pen["tiles"].size() / per - n

static func fit(a: Animal) -> bool:
	return a.tamed and a.kind != "zorro" and not a.young and a.health == "sano" and a.reserve > 0.0 and a.water > 0.0 \
		and a.preg < 0.0 and a.cool <= 0.0 and a.leader == 0 and a.work == null

static func daily(d: AnimalDirector) -> void:
	var ids: Array = d.list.keys()
	ids.sort()
	var used := {}
	for id in ids:
		var a: Animal = d.list[id]
		if used.has(id) or not fit(a):
			continue
		var pen := d.pens.at(a.tile())
		if not pen["closed"]:
			continue
		var p := d.breed_prob
		if p < 0.0:      # primavera la del hemisferio del cercado
			var at := a.combat_pos()
			p = AnimalDirector.cfg("cria_prob_primavera" if d.world.sky.season_at(at.x, at.y) == 0 else "cria_prob_fuera")
		for other in ids:
			var b: Animal = d.list[other]
			if other == id or used.has(other) or not fit(b) or _group(b.kind) != _group(a.kind) or not pen["tiles"].has(b.tile()):
				continue
			var mother := a if a.kind != "buey" else b
			if mother.kind == "buey":
				continue          # dos bueyes no crían
			used[id] = true
			used[other] = true
			if randf() >= p or room(d, pen, bool(AnimalDirector.species(mother.kind)["grande"])) < 1 \
					or d.tamed_count() >= int(AnimalDirector.cfg("cupo_domesticos")):
				break
			mother.preg = AnimalDirector.cfg("gestacion_d")
			mother.preg_kind = BOVINE[randi() % 2] if mother.kind == "vaca" else mother.kind
			a.cool = AnimalDirector.cfg("descanso_cria_d")
			b.cool = a.cool
			break
