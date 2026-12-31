# © 2026 Byleem Codex.
extends Node
## Lo que se ve del vivero y la mina (hijo de AnimalDirector; cada equipo lo dibuja con lo replicado):
## la máquina del vivero, cuyo brazo sigue al animal que da vueltas, y el montón y el vagón de la mina.
## Sprites de pack/animals ("objetos" de anim.json). Es solo dibujo: no choca ni se guarda.

const CART_S := 6.0            # ida (lleno) y vuelta (vacío)
const CART_M := 4.0

var director: AnimalDirector
var shown: Dictionary = {}     # casilla -> {"type", "actors": {nombre -> SpriteActor}}
var _scan_t := 0.0
var _t := 0.0

func clear() -> void:
	for t in shown:
		for n in shown[t]["actors"].values():
			n.queue_free()
	shown.clear()
	_scan_t = 0.0

func _actor(name: String) -> SpriteActor:
	var info := AnimalArt.object(name)
	if info.is_empty():
		return null
	var a := SpriteActor.new()
	director.world.add_child(a)
	a.setup(info, PackDB.get_instance().px_per_m)
	return a

func _scan() -> void:
	var w := director.world
	var want := {}
	for cc in w.chunks:
		for t in w.chunks[cc]["blds"]:
			var type: String = w.get_bld(t).get("type", "")
			if type in Eco.WORK:
				want[t] = type
	for t in shown.keys():
		if want.get(t, "") != shown[t]["type"]:
			for n in shown[t]["actors"].values():
				n.queue_free()
			shown.erase(t)
	for t in want:
		if shown.has(t):
			continue
		var actors := {}
		for name in (["vivero"] if want[t] == "aserradero" else ["monton", "vagon"]):
			var a := _actor(name)
			if a != null:
				actors[name] = a
		shown[t] = {"type": want[t], "actors": actors}

func _process(delta: float) -> void:
	if director == null or director.world == null or not director.world.started:
		return
	_t += delta
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.5
		_scan()
	for t in shown:
		var w := director.world
		var b := w.get_bld(t)
		if b.is_empty():
			continue
		var stock := Eco.total(b.get("buf", {}))
		var cap := Eco.capacity_of(b)
		var running: bool = b.get("why", "x") == "" and stock < cap
		var c := Vector2(t.x + 0.5, t.y + 0.5)
		var actors: Dictionary = shown[t]["actors"]
		if actors.has("vivero"):
			var m: SpriteActor = actors["vivero"]
			var at := c + Vector2(0, AnimalDirector.cfg("vivero_dz"))
			var a := director.assigned(t)
			if a != null and running and a.health == "sano":
				var from := a.combat_pos() - at
				# el brazo va un poco detrás del animal, que tira de él
				m.show_frame("girar", posmod(roundi((atan2(from.x, from.y) - 0.35) / (PI / 4.0)), 8))
			else:
				m.show_frame("quieto", 0)
			_put(m, at, delta)
		if actors.has("monton"):
			var pile: SpriteActor = actors["monton"]
			pile.visible = stock > 0
			pile.show_frame("crece", clampi(int(3.0 * stock / maxi(cap, 1)), 0, 2))
			_put(pile, c + Vector2(-1.7, -0.6), delta)
		if actors.has("vagon"):
			var cart: SpriteActor = actors["vagon"]
			var k := fmod(_t, CART_S) / CART_S if running else 0.0
			var going := running and k < 0.5
			var along := 1.0 - absf(1.0 - 2.0 * k)
			cart.yaw = PI / 2.0 if k < 0.5 else -PI / 2.0
			cart.play("lleno" if going else "vacio")
			_put(cart, c + Vector2(0.2 + along * CART_M, 1.2), delta)

func _put(n: SpriteActor, at: Vector2, delta: float) -> void:
	var w := director.world
	n.position = Vector3(at.x - w.origin_x, w.wg.ground_h(at.x, at.y), at.y - w.origin_z)
	n.update(delta, w.cam_yaw)
