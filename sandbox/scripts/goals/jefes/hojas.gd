# © 2026 Byleem Codex.
extends RefCounted
## Hojas animadas de los jefes (pack/bosses/, generadas por docs/diseno/enemigos/gen_jefes.py): un PNG por jefe,
## columnas = fotogramas, filas = animación por 8 direcciones.

const DIR := "res://pack/bosses/"

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "anim.json"))
static var _cache: Dictionary = {}

static func _tex(file: String) -> ImageTexture:
	if not _cache.has(file):
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(DIR + file)) != OK:
			push_error("No se pudo cargar " + DIR + file)
			img = Image.create_empty(1, 8, false, Image.FORMAT_RGBA8)
		_cache[file] = ImageTexture.create_from_image(img)
	return _cache[file]

static func info(id: String) -> Dictionary:
	var e: Dictionary = data["jefes"][id]
	return {"id": "jefe_" + id, "tex": _tex(e["hoja"]), "views": 8, "frame_w": e["cuadro"][0], "frame_h": e["cuadro"][1],
		"scale": PackDB.get_instance().px_per_m / float(data["px_por_m"]), "anchor_px": e["ancla"], "anims": e["anims"]}

static func brote(grown: bool) -> ImageTexture:
	return _tex("arbolito.png" if grown else "brote.png")
