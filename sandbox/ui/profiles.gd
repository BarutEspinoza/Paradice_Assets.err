# © 2026 Byleem Codex.
class_name Profiles
extends RefCounted
## Personajes guardados en user://personajes/<nombre>.dat: aspecto, tiempo jugado e inventario (viaja entre mundos).

static var root := "user://personajes"     # variable para que las pruebas no toquen los reales

static func _base(name: String) -> String:
	return root.path_join(SaveStore.safe_name(name))

static func path_of(name: String) -> String:
	return _base(name) + ".dat"

static func exists(name: String) -> bool:
	return SaveStore.has_copies(_base(name))

static func _valid(path: String) -> bool:
	var v: Variant = SaveStore.read_raw(path)
	return v != null and v.has("name")

## Escritura atómica con copias rotativas, como los mundos.
static func save(p: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		return false
	return SaveStore.write_safe(_base(p["name"]), p, _valid)

## De dónde sale el personaje: la ruta que sirve ("" = ninguna).
static func _source(name: String) -> String:
	for s in SaveStore.SUFFIXES:
		if _valid(_base(name) + s):
			return _base(name) + s
	return ""

static func load_profile(name: String) -> Dictionary:
	var path := _source(name)
	return {} if path == "" else SaveStore.read_raw(path)

## El archivo principal estaba dañado o faltaba y se usa una copia.
static func recovered(name: String) -> bool:
	var path := _source(name)
	return path != "" and path != path_of(name)

static func delete(name: String) -> void:
	SaveStore.delete_copies(_base(name))

## Nombres de todos los personajes con algún archivo, sirva o no.
static func _names() -> Array:
	var res: Array = []
	if DirAccess.dir_exists_absolute(root):
		for f in DirAccess.get_files_at(root):
			if "." + f.get_extension() in SaveStore.SUFFIXES and not f.get_basename() in res:
				res.append(f.get_basename())
	return res

## Personajes con archivos pero sin ninguna copia que se pueda abrir.
static func broken() -> Array:
	return _names().filter(func(n): return _source(n) == "")

## Del usado más recientemente al más antiguo.
static func list() -> Array:
	var res: Array = []
	for n in _names():
		var p := load_profile(n)
		if not p.is_empty():
			res.append(p)
	res.sort_custom(func(a, b): return int(a.get("last", 0)) > int(b.get("last", 0)))
	return res

static func free_name(base: String) -> String:
	var n := SaveStore.safe_name(base).left(14)
	var i := 2
	while exists(n):
		n = "%s %d" % [SaveStore.safe_name(base).left(11), i]
		i += 1
	return n

## Atuendos del pack (ids de las personas), en el orden del creador.
static func roles() -> Array:
	var order := ["aldeano", "granjero", "herrero", "minero", "guardia", "mercader", "aventurero", "mago"]
	var res: Array = []
	var sprites: Dictionary = PackDB.get_instance().sprites
	for r in order:
		for id in sprites:
			if sprites[id].get("is_character", false) and sprites[id]["tags"].has("persona") and sprites[id]["tags"].has(r):
				res.append(id)
				break
	return res

static func role_name(id: String) -> String:
	var tags: Array = PackDB.get_instance().sprites.get(id, {}).get("tags", [])
	return String(tags[tags.size() - 1]).capitalize() if not tags.is_empty() else "Aventurero"

static func blank() -> Dictionary:
	var r := roles()
	var role: String = r[maxi(r.size() - 2, 0)] if not r.is_empty() else ""
	return {"name": free_name("Viajero"), "role": role, "color": "ffffff", "playtime": 0.0, "last": int(Time.get_unix_time_from_system())}

## Primer fotograma "idle" del atuendo visto desde la dirección k (0 = de frente).
static func portrait(role: String, k: int = 0, loadout: String = "") -> Texture2D:
	var info: Dictionary = PackDB.get_instance().sprites.get(role, {})
	if info.is_empty() or not info.has("pages"):
		return null
	if loadout == "":
		loadout = CharLayers.encode(info.get("loadout", {}))
	var map: Array = info.get("view_map", [])
	var row: int = int(map[k]) if k < map.size() else k
	var t := AtlasTexture.new()
	t.atlas = CharLayers.texture(info, loadout, "idle")
	t.region = Rect2(0, row * int(info["frame_h"]), int(info["frame_w"]), int(info["frame_h"]))
	return t

static func played_text(s: float) -> String:
	var m := int(s / 60.0)
	return "%d h %02d min" % [m / 60, m % 60] if m >= 60 else "%d min" % m
