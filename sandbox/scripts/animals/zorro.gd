# © 2026 Byleem Codex.
class_name Zorro
extends RefCounted
## El zorro: de noche, si una gallina domesticada no está en un cercado cerrado, va a por ella (rodeando cercas,
## así que entra por la cancela abierta). Le espantan la gente y los golpes.

static func exposed_hen(d: AnimalDirector) -> Animal:
	for id in d.list:
		var a: Animal = d.list[id]
		if a.tamed and a.kind == "gallina" and a.leader == 0 and not d.pens.at(a.tile())["closed"]:
			return a
	return null

static func maybe_spawn(d: AnimalDirector) -> Animal:
	if not Clock.is_night(d.world.hora):
		return null
	for id in d.list:
		if d.list[id].kind == "zorro":
			return null
	var hen := exposed_hen(d)
	if hen == null:
		return null
	for i in 12:
		var p := hen.combat_pos() + Vector2.from_angle(randf() * TAU) * randf_range(9.0, 14.0)
		var t := Vector2i(floori(p.x), floori(p.y))
		if d.pens.passable(t) and not d.pens.at(t)["closed"] and not d.player_near(p, 8.0):
			return d.spawn("zorro", p)
	return null

static func think(d: AnimalDirector, a: Animal) -> void:
	if a.state == "flee":
		if a.t > 6.0:
			d.remove(a.id)
		return
	var scare := a.scared_from
	if scare == Vector2.INF:
		for p in d.players():
			if a.combat_pos().distance_to(Vector2(p.px, p.pz)) < AnimalDirector.cfg("zorro_susto_m"):
				scare = Vector2(p.px, p.pz)
	var hen := exposed_hen(d)
	if scare != Vector2.INF or hen == null or not Clock.is_night(d.world.hora):
		flee(d, a, scare if scare != Vector2.INF else (hen.combat_pos() if hen != null else a.combat_pos() + Vector2.RIGHT))
		return
	if a.combat_pos().distance_to(hen.combat_pos()) < 0.9:
		d.say("Un zorro se ha llevado una gallina. Cierra el corral de noche.")
		flee(d, a, hen.combat_pos() + Vector2(0.1, 0))
		d.remove(hen.id)
		return
	a.state = "walk"
	a.goal = hen.combat_pos()
	a.path = d.pens.path(a.tile(), hen.tile())

static func flee(d: AnimalDirector, a: Animal, from: Vector2) -> void:
	var away := (a.combat_pos() - from).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT
	a.state = "flee"
	a.t = 0.0
	a.path = []
	a.goal = a.combat_pos() + away * 20.0
	d.dirty = true
