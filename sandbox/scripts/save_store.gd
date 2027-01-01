# © 2026 Byleem Codex.
class_name SaveStore
extends RefCounted
## Guardado por mundo en user://mundos/<nombre>/: escritura atómica (tmp + renombrar) con copias rotativas,
## firma para detectar archivos dañados, formato versionado (con migración) y exportar/importar a un .paradice (un zip).
## Las mismas copias y firma sirven para los personajes (ver Profiles).
##
## Archivo: [u32 largo][var][md5 del var (16)]["PJS1"]. La firma va dentro del largo y el lector de Godot ignora
## lo que sobra, así que no cambia la versión; los archivos sin firma se siguen leyendo.

const VERSION := 13
const FILE := "mundo.dat"
const BAK := "mundo.bak"                    # la copia más reciente; detrás van mundo.bak2 y mundo.bak3
const TMP := "mundo.tmp"
const BASE := "mundo"
## Orden en que se prueban: el principal, el temporal (corte entre renombrados) y las copias de nueva a vieja.
const SUFFIXES := [".dat", ".tmp", ".bak", ".bak2", ".bak3"]
const DAMAGED := ".danado"                  # el archivo dañado que se sustituye se aparta, no se borra
const MAGIC := "PJS1"
const EXT := "paradice"
const EXPORT_FOLDER := "mundos_exportados"
const LEGACY_WORLD := "Mi mundo"

# variables (no constantes) para que las pruebas no toquen las partidas reales
static var root := "user://mundos"
static var legacy_path := "user://guardado.dat"
static var export_override := ""

## Nombre válido como carpeta (también en Windows).
static func safe_name(t: String) -> String:
	var res := ""
	for c in t.strip_edges():
		if c.unicode_at(0) >= 32 and not c in "<>:\"/\\|?*":
			res += c
	res = res.left(32).strip_edges()
	while res.ends_with("."):
		res = res.left(-1).strip_edges()
	var up := res.get_slice(".", 0).to_upper()
	if up in ["CON", "PRN", "AUX", "NUL"] or (up.length() == 4 and up.left(3) in ["COM", "LPT"] and up.right(1).is_valid_int()):
		res = "_" + res
	return res if res != "" else LEGACY_WORLD

static func dir_of(name: String) -> String:
	return root.path_join(safe_name(name))

static func exists(name: String) -> bool:
	return has_copies(dir_of(name).path_join(BASE))

static func free_name(base: String) -> String:
	var n := safe_name(base)
	var i := 2
	while exists(n):
		n = "%s (%d)" % [safe_name(base).left(27), i]
		i += 1
	return n

static func save(name: String, data: Dictionary) -> bool:
	var d := dir_of(name)
	if DirAccess.make_dir_recursive_absolute(d) != OK:
		return false
	data["version"] = VERSION
	data["name"] = safe_name(name)
	data["saved_at"] = int(Time.get_unix_time_from_system())
	return write_safe(d.path_join(BASE), data, func(path): return not _read(path).is_empty())

# ------------------------------------------------------------------ archivos con copias (mundos y personajes)
static func has_copies(base: String) -> bool:
	return SUFFIXES.any(func(s): return FileAccess.file_exists(base + s))

static func delete_copies(base: String) -> void:
	for s in SUFFIXES + [DAMAGED]:
		if FileAccess.file_exists(base + s):
			DirAccess.remove_absolute(base + s)

## Escribe base.tmp, lo vuelve a leer y lo renombra a base.dat. `usable.call(ruta)` dice si un archivo sirve:
## solo lo que sirve pasa a las copias, para que un archivo dañado nunca desplace a uno bueno.
static func write_safe(base: String, data: Dictionary, usable: Callable) -> bool:
	var main := base + ".dat"
	var tmp := base + ".tmp"
	# tras un corte, el temporal puede ser lo más nuevo que hay: se asciende antes de escribir encima
	if FileAccess.file_exists(tmp) and not usable.call(main) and usable.call(tmp):
		_set_aside(base)
		DirAccess.rename_absolute(tmp, main)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(_pack(data))
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK or not usable.call(tmp):
		return false
	if usable.call(main):
		for p in [[".bak2", ".bak3"], [".bak", ".bak2"], [".dat", ".bak"]]:
			if FileAccess.file_exists(base + p[0]):
				DirAccess.rename_absolute(base + p[0], base + p[1])
	else:
		_set_aside(base)
	return DirAccess.rename_absolute(tmp, main) == OK

static func _set_aside(base: String) -> void:
	if FileAccess.file_exists(base + ".dat"):
		DirAccess.rename_absolute(base + ".dat", base + DAMAGED)

static func _md5(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish()

static func _pack(data: Dictionary) -> PackedByteArray:
	var body := var_to_bytes(data)
	var tail := _md5(body) + MAGIC.to_ascii_buffer()
	var out := PackedByteArray([0, 0, 0, 0])
	out.encode_u32(0, body.size() + tail.size())
	out.append_array(body)
	out.append_array(tail)
	return out

## El contenido, o null si está truncado o la firma no cuadra.
static func _unpack(bytes: PackedByteArray) -> Variant:
	if bytes.size() < 8 or bytes.decode_u32(0) != bytes.size() - 4:
		return null
	var body := bytes.slice(4)
	if body.size() > 20 and body.slice(-4) == MAGIC.to_ascii_buffer():
		var sum := body.slice(-20, -4)
		body = body.slice(0, -20)
		if _md5(body) != sum:
			return null
	return bytes_to_var(body)

## El diccionario guardado en `path`, sin interpretar, o null.
static func read_raw(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var v: Variant = _unpack(FileAccess.get_file_as_bytes(path))
	return v if v is Dictionary else null

static func _read(path: String) -> Dictionary:
	var raw: Variant = read_raw(path)
	if raw == null:
		return {}
	_keep_old(path, raw)
	return migrate(raw)

## Antes de migrar una partida de una versión anterior se guarda una copia intacta (mundo.vN.bak), una sola vez.
static func _keep_old(path: String, raw: Variant) -> void:
	if not raw is Dictionary:
		return
	var v := int(raw.get("version", 0))
	if v <= 0 or v >= VERSION:
		return
	var copy := path.get_base_dir().path_join("mundo.v%d.bak" % v)
	if not FileAccess.file_exists(copy):
		DirAccess.copy_absolute(path, copy)

## {data, recovered, newer}. `recovered`: el archivo principal no servía y los datos salen de una copia.
## `newer`: lo guardó una versión más nueva del juego; no se recurre a una copia vieja para no pisarlo.
static func load_info(name: String) -> Dictionary:
	var base := dir_of(name).path_join(BASE)
	for s in SUFFIXES:
		var raw: Variant = read_raw(base + s)
		if raw == null:
			continue
		if int(raw.get("version", 0)) > VERSION:
			return {"data": {}, "recovered": false, "newer": true}
		var d := _read(base + s)
		if not d.is_empty():
			return {"data": d, "recovered": s != ".dat", "newer": false}
	return {"data": {}, "recovered": false, "newer": false}

## Datos del mundo ya migrados, o {} si no existe o no queda ninguna copia que sirva.
static func load_world(name: String) -> Dictionary:
	return load_info(name)["data"]

## Mundos con archivos pero sin nada que se pueda abrir: [{name, newer}].
static func broken_worlds() -> Array:
	var res: Array = []
	if not DirAccess.dir_exists_absolute(root):
		return res
	for n in DirAccess.get_directories_at(root):
		var info := load_info(n)
		if info["data"].is_empty() and exists(n):
			res.append({"name": n, "newer": info["newer"]})
	return res

static func migrate(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.has("seed") or not raw.has("diffs"):
		return {}
	var d: Dictionary = raw
	var v := int(d.get("version", 0))
	if v == 1:
		var players := {}
		for n in d.get("inv", {}):
			players[n] = {"inv": d["inv"][n]}
		for cc in d["diffs"]:
			d["diffs"][cc]["hits"] = {}     # la escala de golpes cambió
		d.erase("inv")
		d["players"] = players
		d["drops"] = {}
		v = 2
	if v == 2:
		_to_v3(d)
		v = 3
	if v == 3:
		_to_v4(d)
		v = 4
	if v == 4:
		if not d.has("season_days"):
			d["season_days"] = 7
		v = 5
	if v == 5:
		if not d.has("animals"):
			d["animals"] = {}
		v = 6
	if v == 6:
		_to_v7(d)
		v = 7
	if v == 7:
		for k in ["villages", "npcs"]:
			if not d.has(k):
				d[k] = {}
		v = 8
	if v == 8:
		for k in ["militia", "raids"]:
			if not d.has(k):
				d[k] = {}
		v = 9
	if v == 9:
		for k in ["factions", "caravans"]:
			if not d.has(k):
				d[k] = {}
		v = 10
	if v == 10:
		for k in ["air", "travel"]:
			if not d.has(k):
				d[k] = {}
		v = 11
	if v == 11:
		for k in ["bosses", "project", "achievements"]:
			if not d.has(k):
				d[k] = {}
		v = 12
	# v12 -> v13 (1.0): sin claves nuevas; marca las partidas ya con la red segura
	if v == 12:
		v = 13
	if v != VERSION:
		return {}
	d["version"] = VERSION
	return d

## v6 -> v7: mundo v3 (ruinas, mapa, misiones, barcos y monturas). Solo claves vacías; el generador no cambia.
## Lo excavado y los agujeros van dentro de `diffs` y no existían antes.
static func _to_v7(d: Dictionary) -> void:
	for k in ["ruins", "maps", "quests", "boats", "mounts"]:
		if not d.has(k):
			d[k] = {}

## v3 -> v4: reloj, dificultad, camas y sacos. No se toca nada de lo que había.
static func _to_v4(d: Dictionary) -> void:
	for k in [["clock0", float(d.get("time", 0.0))], ["difficulty", "normal"], ["beds", {}], ["sacks", {}]]:
		if not d.has(k[0]):
			d[k[0]] = k[1]

## v2 -> v3: inventario de contadores a huecos, ids de la economía y edificios nuevos.
static func _to_v3(d: Dictionary) -> void:
	var ids: Dictionary = Inv.OLD_IDS
	for n in d.get("players", {}):
		d["players"][n]["inv"] = Inv.from_old(d["players"][n].get("inv", {}))
	for k in d.get("drops", {}):
		var item: String = d["drops"][k]["item"]
		d["drops"][k]["item"] = ids.get(item, item)
	var types := {"banco": "mesa_trabajo", "cantera": "mina"}
	for cc in d["diffs"]:
		for t in d["diffs"][cc].get("bld", {}):
			var b: Dictionary = d["diffs"][cc]["bld"][t]
			b["type"] = types.get(b["type"], b["type"])
			var items := {}
			for k in b.get("items", {}):
				items[ids.get(k, k)] = int(b["items"][k])
			b["items"] = items
			b["buf"] = {}
			var stock := int(b.get("stock", 0))
			if stock > 0 and Economy.data["edificios"].has(b["type"]):
				b["buf"][Economy.data["edificios"][b["type"]]["principal"]] = stock
		for k in d["diffs"][cc].get("blk", {}):
			var blk: Dictionary = d["diffs"][cc]["blk"][k]
			if blk.has("c"):
				var c := {}
				for i in blk["c"]:
					c[ids.get(i, i)] = blk["c"][i]
				blk["c"] = c

## Trae la partida antigua (user://guardado.dat) como mundo «Mi mundo». El archivo original no se toca.
static func import_legacy() -> void:
	if exists(LEGACY_WORLD):
		return
	var d := {}
	if FileAccess.file_exists(legacy_path):
		var f := FileAccess.open(legacy_path, FileAccess.READ)
		if f != null:
			d = migrate(f.get_var())
	if not d.is_empty():
		save(LEGACY_WORLD, d)

## [{name, saved_at, recovered...}] del más reciente al más antiguo.
static func list_worlds() -> Array:
	var res: Array = []
	if not DirAccess.dir_exists_absolute(root):
		return res
	for n in DirAccess.get_directories_at(root):
		var info := load_info(n)
		var d: Dictionary = info["data"]
		if not d.is_empty():
			res.append({"name": n, "recovered": info["recovered"], "saved_at": int(d.get("saved_at", 0)), "seed": int(d["seed"]), "radius": float(d.get("radius", 62500.0))})
	res.sort_custom(func(a, b): return a["saved_at"] > b["saved_at"])
	return res

## Borra la carpeta del mundo (partida, copias y temporal).
static func delete_world(name: String) -> void:
	var d := dir_of(name)
	delete_copies(d.path_join(BASE))
	for v in range(1, VERSION):
		var old := d.path_join("mundo.v%d.bak" % v)
		if FileAccess.file_exists(old):
			DirAccess.remove_absolute(old)
	DirAccess.remove_absolute(d)

static func when_text(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system()["bias"]) * 60
	return Time.get_datetime_string_from_unix_time(unix + bias, true).left(16)

## Carpeta visible junto al juego; si no se puede escribir, en Documentos.
static func export_dir() -> String:
	if export_override != "":
		DirAccess.make_dir_recursive_absolute(export_override)
		return export_override
	for base in [OS.get_executable_path().get_base_dir(), OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)]:
		if base == "":
			continue
		var d: String = base.path_join(EXPORT_FOLDER)
		if DirAccess.make_dir_recursive_absolute(d) != OK:
			continue
		var probe := d.path_join(".prueba")
		var f := FileAccess.open(probe, FileAccess.WRITE)
		if f != null:
			f.close()
			DirAccess.remove_absolute(probe)
			return d
	return ProjectSettings.globalize_path("user://" + EXPORT_FOLDER)

## Devuelve la ruta del archivo creado o "".
static func export_world(name: String) -> String:
	var src := PackedByteArray()
	for s in SUFFIXES:          # la primera copia que sirva: nunca se exporta un archivo dañado
		var path := dir_of(name).path_join(BASE + s)
		if not _read(path).is_empty():
			src = FileAccess.get_file_as_bytes(path)
			break
	if src.is_empty():
		return ""
	var dir := export_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join(safe_name(name) + "." + EXT)
	var z := ZIPPacker.new()
	if z.open(path) != OK:
		return ""
	z.start_file(FILE)
	var err := z.write_file(src)
	z.close_file()
	z.close()
	return path if err == OK else ""

## Importa un .paradice/.zip como mundo nuevo (nunca sobrescribe). Devuelve el nombre o "".
static func import_world(path: String) -> String:
	var z := ZIPReader.new()
	if z.open(path) != OK:
		return ""
	var entry := ""
	for f in z.get_files():
		if f.get_file() == FILE:
			entry = f
	var bytes := z.read_file(entry) if entry != "" else PackedByteArray()
	z.close()
	var d := migrate(_unpack(bytes))
	if d.is_empty():
		return ""
	var name := free_name(str(d.get("name", path.get_file().get_basename())))
	return name if save(name, d) else ""
