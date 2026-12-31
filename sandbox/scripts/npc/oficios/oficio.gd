# © 2026 Byleem Codex.
class_name NpcJob
extends RefCounted
## Base de los oficios. `tarea` devuelve el siguiente trabajo:
##   {t: casilla, s: segundos, anim, texto, fn: Callable}  o  {falta: "qué le falta"}
## La persona camina hasta `t` (o a su lado), trabaja `s` segundos y se llama a `fn`.

var d: NpcDirector
var w: World

func setup(p_d: NpcDirector) -> void:
	d = p_d
	w = d.world

func tarea(_n: NPC) -> Dictionary:
	return {}

func conf(n: NPC) -> Dictionary:
	return NpcDirector.oficio(n.job)

static func falta(que: String) -> Dictionary:
	return {"falta": que}

static func hacer(t: Vector2i, s: float, fn: Callable, anim: String = "use_tool", texto: String = "") -> Dictionary:
	return {"t": t, "s": s, "fn": fn, "anim": anim, "texto": texto}

static func gana(n: NPC, id: String, cuantos: int) -> void:
	if cuantos > 0:
		var b: Dictionary = n.ficha["bolsa"]
		b[id] = int(b.get(id, 0)) + cuantos

## Recursos generados de unas clases dentro de la zona (se recorre una vez por minuto).
func recursos(n: NPC, clases: Array) -> Array:
	var z: Array = d.zona(n)
	var key := str(z, clases)
	if n.cache.get("key", "") != key or w.game_time - float(n.cache.get("at", -INF)) > 60.0:
		var res: Array = []
		for x in range(int(z[0]), int(z[2]) + 1):
			for y in range(int(z[1]), int(z[3]) + 1):
				var t := Vector2i(x, y)
				var p := w.prop_info(t)
				if not p.is_empty() and p["kind"] in clases:
					res.append(t)
		n.cache = {"key": key, "at": w.game_time, "list": res}
	return n.cache["list"]

## El más cercano que siga en pie, o null.
func mas_cercano(n: NPC, tiles: Array) -> Variant:
	var at := n.combat_pos()
	var best: Variant = null
	var bd := INF
	for t in tiles:
		var dist := at.distance_squared_to(Vector2(t.x + 0.5, t.y + 0.5))
		if dist < bd and not n.vetada(t) and not w.prop_present(t).is_empty():
			bd = dist
			best = t
	return best

## Quita un recurso del mundo, como al recogerlo un jugador.
func quitar(t: Vector2i) -> bool:
	if w.prop_present(t).is_empty():
		return false
	var dd: Dictionary = w._d(w.chunk_of(t), true)
	dd["rm"][t] = w.game_time
	dd["hits"].erase(t)
	w._bc("cl_hit", [t.x, t.y, ToolTiers.HP, true])
	return true

## Edificios de un tipo dentro de la zona.
func en_zona(n: NPC, type: String) -> Array:
	var z: Array = d.zona(n)
	var c := Vector2((z[0] + z[2]) * 0.5, (z[1] + z[3]) * 0.5)
	var r := c.distance_to(Vector2(z[2], z[3])) + 1.5
	return NpcStore.edificios(w, type, c, r).filter(func(t):
		return t.x >= z[0] - 1 and t.x <= z[2] + 1 and t.y >= z[1] - 1 and t.y <= z[3] + 1)
