# © 2026 Byleem Codex.
class_name EnemySheets
extends RefCounted
## Hojas animadas de los enemigos (pack/enemies/, generadas por docs/diseno/enemigos/gen_anim.py). Cada animación
## es un PNG de fotogramas (columnas) por 8 direcciones (filas); aquí se juntan en una sola textura por especie,
## con un ancla común, en la ficha que entiende SpriteActor. anim.json manda también en los tiempos del golpe.

const DIR := "res://pack/enemies/"
const FOLDER := {"limo": "limo_bosque", "jabali": "jabali", "lobo": "lobo", "oso": "oso"}

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "anim.json"))
static var _cache: Dictionary = {}

static func species(kind: String) -> Dictionary:
	return data["especies"][FOLDER[kind]]

## Segundos de aviso dibujados (hasta el lanzamiento).
static func warn_s(kind: String) -> float:
	return float(species(kind)["animaciones"]["atacar"]["aviso_s"])

## Segundos del lanzamiento al fotograma de impacto.
static func hit_delay_s(kind: String) -> float:
	var a: Dictionary = species(kind)["animaciones"]["atacar"]
	return float(a["impacto_s"]) - float(a["aviso_s"])

static func preload_all() -> void:
	for kind in FOLDER:
		info(kind)

static func info(kind: String) -> Dictionary:
	if _cache.has(kind):
		return _cache[kind]
	var pack := PackDB.get_instance()
	var sp := species(kind)
	var anims: Dictionary = sp["animaciones"]
	var sheets := {}
	var anchor := Vector2i.ZERO
	var rest := Vector2i.ZERO      # lo que sobresale a la derecha y debajo del ancla
	var cols := 0
	for name in anims:
		var a: Dictionary = anims[name]
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(DIR + a["hoja"])) != OK:
			push_error("No se pudo cargar " + DIR + a["hoja"])
			img = Image.create_empty(1, 8, false, Image.FORMAT_RGBA8)
		img.convert(Image.FORMAT_RGBA8)
		var size := _v(a.get("cuadro", sp["cuadro"]))
		var at := _v(a.get("ancla", sp["ancla"]))
		sheets[name] = [img, size, at]
		anchor = anchor.max(at)
		rest = rest.max(size - at)
		cols = maxi(cols, int(a["fotogramas"]))
	var cell := anchor + rest
	var atlas := Image.create_empty(cell.x * cols, cell.y * 8 * anims.size(), false, Image.FORMAT_RGBA8)
	var rows := {}
	var row := 0
	for name in anims:
		var a: Dictionary = anims[name]
		var img: Image = sheets[name][0]
		var size: Vector2i = sheets[name][1]
		for view in 8:
			for f in int(a["fotogramas"]):
				atlas.blit_rect(img, Rect2i(Vector2i(f, view) * size, size), Vector2i(f * cell.x, (row + view) * cell.y) + anchor - sheets[name][2])
		rows[name] = {"row": row, "frames": int(a["fotogramas"]), "fps": float(a["fps"])}
		row += 8
	# altura del dibujo en reposo (para el «!» y la barra de vida)
	var idle: Image = sheets["reposo"][0]
	var used := idle.get_region(Rect2i(Vector2i(0, 2) * sheets["reposo"][1], sheets["reposo"][1])).get_used_rect()
	var tall: int = sheets["reposo"][2].y - used.position.y
	# y la del final del aviso (el oso se pone de pie: el «!» sube con él)
	var warn: Array = sheets["atacar"]
	var last := int(float(anims["atacar"]["aviso_s"]) * float(anims["atacar"]["fps"]) + 0.001) - 1
	var high := (warn[0] as Image).get_region(Rect2i(Vector2i(last, 0) * warn[1], warn[1])).get_used_rect()
	var tall_warn: int = warn[2].y - high.position.y
	var ppm := float(data["px_por_m"])
	var res := {"id": "enemigo_" + kind, "tex": ImageTexture.create_from_image(atlas), "views": 8,
		"frame_w": cell.x, "frame_h": cell.y, "scale": pack.px_per_m / ppm, "anchor_px": [anchor.x, anchor.y],
		"anims": rows, "top_m": tall / ppm / cos(deg_to_rad(pack.pitch_deg)),
		"top_aviso_m": maxf(tall, tall_warn) / ppm / cos(deg_to_rad(pack.pitch_deg))}
	_cache[kind] = res
	return res

static func _v(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))
