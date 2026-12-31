# © 2026 Byleem Codex.
class_name SiteStamps
extends RefCounted
## Bloques base de los sitios (MUNDO_V3.md §6). No se guardan: salen de la semilla y de data/ruinas/; en los diffs
## solo quedan los cambios (bloque base quitado = {}). Las ruinas usan una plantilla y los pueblos su trazado
## (scripts/village/plano.gd); los sitios que aún no tienen
## contenido enseñan un claro con cimientos. En v1/v2 no hay sitios y todo sale vacío.

const DIR := "res://data/ruinas"
const REACH := 190.0          # del centro de un chunk al del sitio mayor que puede tocarlo
const RUNES := "ABC"
const RUNE_MAT := {"A": "ladrillo", "B": "adobe", "C": "madera"}

static var _templates: Dictionary = {}

var wg: WorldGen
var template_of: Callable     # (site) -> id de plantilla recordada, o "" (la de la semilla)
var _chunks: Dictionary = {}  # cc -> {"blocks": {Vector3i: bloque}, "sites": [[sitio, desfase del plano]]}
var _layouts: Dictionary = {} # id de sitio -> ver layout()

static func templates() -> Dictionary:
	if _templates.is_empty():
		for f in DirAccess.get_files_at(DIR):
			if not f.ends_with(".json"):
				continue
			var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(f)))
			if v is Dictionary:
				_templates[v["id"]] = v
			else:
				push_error("Plantilla de ruina ilegible: " + f)
	return _templates

## Ids de plantilla de una clase de sitio, en orden fijo.
static func ids_for(kind: int) -> Array:
	var where := "superficie" if kind == WorldMacro.K_RUIN else ("subterranea" if kind == WorldMacro.K_UNDER else "")
	var res: Array = templates().keys().filter(func(id): return templates()[id]["plano"] == where)
	res.sort()
	return res

static func is_ruin(site: Dictionary) -> bool:
	return site["kind"] == WorldMacro.K_RUIN or site["kind"] == WorldMacro.K_UNDER

static func turn(v: Vector2i, rot: int) -> Vector2i:
	for i in posmod(rot, 4):
		v = Vector2i(-v.y, v.x)
	return v

## Casillas de una plantilla: [[desplazamiento desde el centro, letra], ...].
static func cells(tpl: Dictionary, rot: int) -> Array:
	var res: Array = []
	var rows: Array = tpl["planta"]
	for z in rows.size():
		var row: String = rows[z]
		for x in row.length():
			if row[x] != " ":
				res.append([turn(Vector2i(x - row.length() / 2, z - rows.size() / 2), rot), row[x]])
	return res

func setup(p_wg: WorldGen) -> void:
	wg = p_wg
	reset()

func reset() -> void:
	_chunks.clear()
	_layouts.clear()

func blocks(cc: Vector2i) -> Dictionary:
	return _chunk(cc)["blocks"]

## Sitios que pueden tocar el chunk, con el desfase (en casillas) de su plano.
func sites(cc: Vector2i) -> Array:
	return _chunk(cc)["sites"]

## El sitio cuya reserva contiene la casilla (en cualquier plano), o {}.
func site_over(t: Vector2i) -> Dictionary:
	for e in sites(Vector2i(floori(float(t.x) / WorldGen.CS), floori(float(t.y) / WorldGen.CS))):
		var s: Dictionary = e[0]
		var off: Vector2i = e[1]
		var p: Vector2 = s["pos"]
		if Vector2(t.x - off.x + 0.5 - p.x, t.y - off.y + 0.5 - p.y).length() <= float(s["radius"]):
			return s
	return {}

static func center_tile(site: Dictionary, off: Vector2i) -> Vector2i:
	return Vector2i(site["pos"]) + off

func _chunk(cc: Vector2i) -> Dictionary:
	var c: Variant = _chunks.get(cc)
	if c != null:
		return c
	if _chunks.size() > 4096:
		_chunks.clear()
	var res := {"blocks": {}, "sites": []}
	if wg != null:
		var cs := WorldGen.CS
		var x := (cc.x + 0.5) * cs
		var z := (cc.y + 0.5) * cs
		var plane := wg.plane_of(x, z)
		for s in wg.sites_near(x, z, REACH):
			if int(s["plane"]) != plane:
				continue
			var off := Vector2i.ZERO
			if plane != 0:
				var at: Array = wg.to_plane(x, z, 0)
				off = Vector2i(roundi(x - at[0]), roundi(z - at[1]))
			res["sites"].append([s, off])
			var all: Dictionary = layout(s, off)["blocks"]
			for k in all:
				if floori(float(k.x) / cs) == cc.x and floori(float(k.z) / cs) == cc.y:
					res["blocks"][k] = all[k]
	_chunks[cc] = res
	return res

## {"tpl", "blocks", "runes": {casilla: letra}, "chest", "guard"}; sin plantilla solo hay "tpl": "" y "blocks".
func layout(site: Dictionary, off: Vector2i) -> Dictionary:
	var id: Vector3i = site["id"]
	if _layouts.has(id):
		return _layouts[id]
	var res := {"tpl": "", "blocks": {}, "runes": {}, "chest": null, "guard": null}
	var c := center_tile(site, off)
	if is_ruin(site):
		var ids := ids_for(site["kind"])
		var tid: String = template_of.call(site) if template_of.is_valid() else ""
		if not templates().has(tid) and not ids.is_empty():
			tid = ids[posmod(int(site["seed"]), ids.size())]
		if templates().has(tid):
			res["tpl"] = tid
			_stamp(res, templates()[tid], c, int(site["rot"]))
	elif VillagePlan.is_village(site):
		VillagePlan.stamp(res["blocks"], site, c)
	elif int(site["plane"]) == 0 and site["kind"] != WorldMacro.K_SINK:
		_foundations(res["blocks"], site, c)
	_layouts[id] = res
	return res

static func _put(out: Dictionary, t: Vector2i, h: int, piece: String, mat: String) -> void:
	out[Vector3i(t.x, h, t.y)] = {"p": piece, "m": mat, "r": 0}

func _stamp(res: Dictionary, tpl: Dictionary, c: Vector2i, rot: int) -> void:
	var out: Dictionary = res["blocks"]
	var mat: String = tpl["material"]
	for e in cells(tpl, rot):
		var t: Vector2i = c + e[0]
		var ch: String = e[1]
		_put(out, t, Building.FLOOR_H, "suelo", RUNE_MAT.get(ch, "piedra"))
		match ch:
			"#":
				for h in 3:
					_put(out, t, h, "muro", mat)
			"%":
				_put(out, t, 0, "muro", mat)
			"=":
				_put(out, t, 0, "murete", mat)
			"I":
				for h in 3:
					_put(out, t, h, "poste", mat)
			"D":
				for h in Building.DOOR_H:
					_put(out, t, h, "puerta", "madera")
					if h > 0:
						out[Vector3i(t.x, h, t.y)]["top"] = h
			"X":
				res["chest"] = t
			"G":
				res["guard"] = t
			"A", "B", "C":
				res["runes"][t] = ch

## Rectángulos de losas donde más adelante habrá edificios.
func _foundations(out: Dictionary, site: Dictionary, c: Vector2i) -> void:
	var r := float(site["radius"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(site["seed"])
	for i in clampi(int(r * r / 600.0), 1, 30):
		var w := rng.randi_range(4, 7)
		var d := rng.randi_range(4, 7)
		var at := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * maxf(0.0, r - 6.0)
		var o := c + Vector2i(roundi(at.x) - w / 2, roundi(at.y) - d / 2)
		for z in d:
			for x in w:
				if x == 0 or z == 0 or x == w - 1 or z == d - 1:
					_put(out, o + Vector2i(x, z), Building.FLOOR_H, "suelo", "piedra")
