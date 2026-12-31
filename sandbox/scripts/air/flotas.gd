# © 2026 Byleem Codex.
class_name Flotas
extends Node3D
## Rivales en el aire (etapa 8, carril 8-E): globos de las ciudades, dirigibles de las facciones y piratas del
## cielo. Las rutas son funciones puras de (semilla, hora): cada equipo calcula las mismas sin red. Los piratas
## van con el paso de la nave (deterministas) y solo existen con los enemigos agresivos. No roban carga: rasgan
## tela y pinchan el gas. Se les deja atrás cambiando de altura o siendo más rápido; con tropa a bordo huyen.

var world: World
var _ships: Dictionary = {}      # id -> Sprite3D

## Naves a la vista alrededor de `center` a la hora `t`: {id, kind, tipo, pos, alt, faction, name}.
static func flights(w: World, center: Vector2, t: float) -> Array:
	var data: Dictionary = Aire.data["flotas"]
	var radius := float(data["radio_m"])
	var res: Array = []
	for v in w.villages.near(center, radius):
		var key := hash([w.seed_value, v["id"], "globo"])
		var r := 60.0 + posmod(key, 80)
		var a := posmod(key / 7, 360) * PI / 180.0 + t * float(data["globo_ms"]) / r
		res.append({"id": "c:" + str(v["id"]), "kind": "globo_" + ["pequeno", "mediano", "grande"][posmod(key / 11, 3)], "tipo": "",
			"pos": Vector2(v["pos"]) + Vector2.from_angle(a) * r, "alt": 1 + posmod(key / 13, 3), "faction": "", "name": v["name"]})
	var towns: Array = w.factions.towns
	for id in w.factions.groups:
		var g: Dictionary = w.factions.groups[id]
		var types: Array = data["facciones"].get(id, [])
		if int(g["people"]) <= 0:
			continue
		for i in types.size():
			var key := hash([w.seed_value, id, i])
			var home: Vector2 = g["pos"]
			var dest := home + Vector2.from_angle(posmod(key, 360) * PI / 180.0) * (200.0 + posmod(key / 7, 300))
			if not towns.is_empty():
				dest = towns[posmod(i + key, towns.size())]["pos"]
			var length := maxf(home.distance_to(dest), 1.0)
			var s := fposmod(t * float(data["dirigible_ms"]) + posmod(key, 4000), length * 2.0) / length
			var pos := home.lerp(dest, s if s <= 1.0 else 2.0 - s)
			if pos.distance_to(center) <= radius:
				res.append({"id": "%s:%d" % [id, i], "kind": ["dirigible_pequeno", "dirigible_mediano", "dirigible_grande"][posmod(key / 11, 3)],
					"tipo": types[i], "pos": pos, "alt": 1 + posmod(key / 13, 3), "faction": id, "name": Factions.title(id)})
	return res

## Piratas sobre una nave, en su paso `k`.
static func pirates(air: Aire, c: Dictionary, k: int, dt: float) -> void:
	var cfg: Dictionary = Aire.data["piratas"]
	if c["aboard"].is_empty() or float(c["h"]) <= 0.0 or c["moored"] or c.get("anchored", false) or not air.world.enemies.rules()["agresivos"]:
		if c.has("pir"):
			c.erase("pir")
			air.dirty = true
		return
	if not c.has("pir"):
		if k % int(float(cfg["cada_s"]) / dt) == 0 and Globo._roll(air, c, k, "pirata") < float(cfg["p"]):
			c["pir"] = {"fin": k + int(float(cfg["dura_s"]) / dt), "alt": int(c["alt"])}
			air.dirty = true
			air.tell(c, "¡Piratas del cielo! Cambia de altura, déjalos atrás o defiéndete.")
			air.stop_voyage(c, "¡Piratas del cielo!")
		return
	if k >= int(c["pir"]["fin"]):
		c.erase("pir")
		air.dirty = true
		air.tell(c, "Los piratas se quedan atrás.")
	elif k % int(float(cfg["golpe_s"]) / dt) == 0:
		if int(c.get("troop_n", 0)) > 0 and c.get("tipo", "") == "asalto":
			c.erase("pir")
			air.dirty = true
			air.tell(c, "Tu tropa asoma por la borda y los piratas huyen.")
		elif int(c["alt"]) == int(c["pir"]["alt"]) and Vector2(c["vel"]).length() <= float(cfg["ms"]):
			c["tela"] = maxf(0.0, float(c["tela"]) - float(cfg["tela"]))
			c["fuel"] = maxf(0.0, float(c["fuel"]) - float(cfg["gas"]))
			air.tell(c, "Las flechas de los piratas rasgan la tela.")

# ------------------------------------------------------------------ dibujo (cada equipo)
## El dibujo de una nave de las flotas: globo de ciudad, dirigible con su tripulación completa o piratas.
static func picture(f: Dictionary, t: int) -> Texture2D:
	if f["faction"] == "piratas":
		return AireArte.pirata(t % 4)
	if f["tipo"] == "":
		return Globo.art(f["kind"])
	return Dirigible.art(f["kind"], f["tipo"], int(Aire.data["dirigibles"][f["kind"]]["tipos"][f["tipo"]]["tripulacion"]), t % 4)

func clear() -> void:
	for id in _ships:
		_ships[id].queue_free()
	_ships.clear()

func _process(_delta: float) -> void:
	if world == null or not world.started or world.wg == null:
		return
	var here := Vector2(world.focus_x, world.focus_z)
	var seen: Array = flights(world, here, world.game_time)
	for id in world.air.list:
		var c: Dictionary = world.air.list[id]
		if c.has("pir"):
			seen.append({"id": "p:%d" % id, "kind": "dirigible_pequeno", "tipo": "asalto", "alt": int(c["pir"]["alt"]),
				"pos": Vector2(c["pos"]) + Vector2.from_angle(world.game_time * 0.4) * 14.0, "faction": "piratas"})
	var want := {}
	for f in seen:
		want[f["id"]] = f
	for id in _ships.keys():
		if not want.has(id):
			_ships[id].queue_free()
			_ships.erase(id)
	for id in want:
		var f: Dictionary = want[id]
		if not _ships.has(id):
			var n := Sprite3D.new()
			n.pixel_size = 1.0 / 16.0
			n.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			n.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			n.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			n.shaded = false
			n.layers = 1 | VistaAerea.LAYER
			_ships[id] = n
			add_child(n)
		_ships[id].texture = picture(f, Time.get_ticks_msec() / 110)
		var at: Vector2 = f["pos"]
		var y := VistaAerea._lift(f["alt"]) if world.air.view.high else world.wg.ground_h(at.x, at.y) + float(f["alt"]) * float(Aire.data["metros_por_altura"])
		_ships[id].position = Vector3(at.x - world.origin_x, y, at.y - world.origin_z)
