# © 2026 Byleem Codex.
class_name Trampas
extends RefCounted
## Foso, estacas, lazo y cepo (solo en el anfitrión). Atrapan a lo hostil: los enemigos y cualquier nodo del
## grupo HOSTILES (asaltantes) que tenga `st` y `take_hit`. Nunca a jugadores, aliados ni animales.

signal sprung(key: Vector3i, piece: String, actor: Node)

const HOSTILES := "defense_hostile"

var world: World
var dirty := true
var _tiles: Dictionary = {}     # Vector2i -> Vector3i
var _seen: Dictionary = {}      # id de instancia -> {pos, tile}
var _held: Dictionary = {}      # id de instancia -> {pos, left}

func _index() -> void:
	dirty = false
	_tiles.clear()
	var cfg: Dictionary = Estructuras.data()["trampas"]
	for cc in world.diffs:
		var blk: Dictionary = world.diffs[cc].get("blk", {})
		for k in blk:
			if cfg.has(blk[k].get("d", "")):
				_tiles[Vector2i(k.x, k.z)] = k

func _hostiles() -> Array:
	var res: Array = []
	for e in world.enemies.list.values():
		if e.state != "dead":
			res.append(e)
	for n in world.get_tree().get_nodes_in_group(HOSTILES):
		if world.is_ancestor_of(n) and not n in res:
			res.append(n)
	return res

## ¿Sigue atrapado por un lazo?
func held(actor: Node) -> bool:
	return _held.has(actor.get_instance_id())

func tick(dt: float) -> void:
	if dirty:
		_index()
	if _tiles.is_empty() and _held.is_empty():
		_seen.clear()
		return
	var cfg: Dictionary = Estructuras.data()["trampas"]
	var alive := {}
	for e in _hostiles():
		var id: int = e.get_instance_id()
		alive[id] = true
		if _held.has(id):
			var h: Dictionary = _held[id]
			h["left"] = float(h["left"]) - dt
			e.st.x = h["pos"].x
			e.st.z = h["pos"].y
			if h["left"] <= 0.0:
				_held.erase(id)
			continue
		var pos := Vector2(e.st.x, e.st.z)
		var t := Vector2i(floori(pos.x), floori(pos.y))
		var before: Dictionary = _seen.get(id, {"pos": pos, "tile": null})
		if _tiles.has(t):
			var k: Vector3i = _tiles[t]
			var piece: String = world.building.get_block(k).get("d", "")
			var c: Dictionary = cfg.get(piece, {})
			if c.has("frena"):      # avanza solo una parte de lo que ha andado
				pos = before["pos"] + (pos - before["pos"]) * float(c["frena"])
				e.st.x = pos.x
				e.st.z = pos.y
			var entered: bool = before["tile"] != t
			if not c.is_empty() and (entered or c.get("un_uso", false)):
				if c.has("inmoviliza_s"):
					_held[id] = {"pos": pos, "left": float(c["inmoviliza_s"])}
				world.alarm.suena({"cepo": "trampa_cepo", "trampa_lazo": "trampa_lazo"}.get(piece, "estacas_pincha"), pos)
				if c.has("dano"):
					e.take_hit(float(c["dano"]), 0, Vector2(t.x + 0.5, t.y + 0.5))
				if c.get("un_uso", false):
					world._bc_blk(k, {})
					_tiles.erase(t)
				sprung.emit(k, piece, e)
		_seen[id] = {"pos": pos, "tile": t}
	for id in _seen.keys():
		if not alive.has(id):
			_seen.erase(id)
			_held.erase(id)
