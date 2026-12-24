# © 2026 Byleem Codex.
class_name Profiles
extends RefCounted
## Personajes guardados en user://personajes/<nombre>.dat: aspecto, tiempo jugado e inventario (viaja entre mundos).

static var root := "user://personajes"     # variable para que las pruebas no toquen los reales

static func path_of(name: String) -> String:
	return root.path_join(SaveStore.safe_name(name) + ".dat")

static func exists(name: String) -> bool:
	return FileAccess.file_exists(path_of(name))

static func save(p: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(root) != OK:
		return false
	var f := FileAccess.open(path_of(p["name"]) + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_var(p)
	f.close()
	return DirAccess.rename_absolute(path_of(p["name"]) + ".tmp", path_of(p["name"])) == OK

static func load_profile(name: String) -> Dictionary:
	var f := FileAccess.open(path_of(name), FileAccess.READ)
	if f == null or f.get_length() < 8:
		return {}
	var v: Variant = f.get_var()
	return v if v is Dictionary and v.has("name") else {}

static func delete(name: String) -> void:
	DirAccess.remove_absolute(path_of(name))

## Del usado más recientemente al más antiguo.
static func list() -> Array:
	var res: Array = []
	if not DirAccess.dir_exists_absolute(root):
		return res
	for f in DirAccess.get_files_at(root):
		if f.ends_with(".dat"):
			var p := load_profile(f.get_basename())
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
