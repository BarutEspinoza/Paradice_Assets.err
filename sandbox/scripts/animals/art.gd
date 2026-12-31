# © 2026 Byleem Codex.
class_name AnimalArt
extends RefCounted
## Ficha de SpriteActor de cada animal. Si existe pack/animals/<kind>[_cria]/ (un PNG por animación, fotogramas
## en columnas y 8 direcciones en filas, con anim.json como el de pack/enemies) se usa; si no, un dibujo en código.

const DIR := "res://pack/animals/"
const ANIMS := ["reposo", "andar", "comer", "dormir", "enfermo"]
const PPM := 24.0

static var _cache: Dictionary = {}

static func info(kind: String, young: bool) -> Dictionary:
	var folder := kind + ("_cria" if young else "")
	if not _cache.has(folder):
		var res := from_pack(folder, DIR)
		if res.is_empty():
			res = drawn(kind, young)
		_cache[folder] = res
	return _cache[folder]

static func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return v if v is Dictionary else {}

## {} si no hay arte (o no se puede leer). Admite anim.json en la carpeta del animal o uno común con "especies".
static func from_pack(folder: String, dir: String) -> Dictionary:
	var base := dir + folder + "/"
	var file := _json(base + "anim.json")
	if file.is_empty():
		file = _json(dir + "anim.json")
	var sp: Dictionary = file.get("especies", {}).get(folder, file)
	var anims: Dictionary = sp.get("animaciones", {})
	if anims.is_empty() or not anims.has("reposo"):
		return {}
	var sheets := {}
	var anchor := Vector2i.ZERO
	var rest := Vector2i.ZERO
	var cols := 1
	for name in anims:
		var a: Dictionary = anims[name]
		var path := base + String(a.get("hoja", name + ".png")).get_file()
		var img := Image.new()
		if not FileAccess.file_exists(path) or img.load(ProjectSettings.globalize_path(path)) != OK:
			return {}
		img.convert(Image.FORMAT_RGBA8)
		var n := int(a.get("fotogramas", 1))
		var c: Array = a.get("cuadro", sp.get("cuadro", [img.get_width() / n, img.get_height() / 8]))
		var size := Vector2i(int(c[0]), int(c[1]))
		var p: Array = a.get("ancla", sp.get("ancla", [size.x / 2, size.y - 2]))
		var at := Vector2i(int(p[0]), int(p[1]))
		sheets[name] = [img, size, at, n, float(a.get("fps", 6.0))]
		anchor = anchor.max(at)
		rest = rest.max(size - at)
		cols = maxi(cols, n)
	var cell := anchor + rest
	var atlas := Image.create_empty(cell.x * cols, cell.y * 8 * anims.size(), false, Image.FORMAT_RGBA8)
	var rows := {}
	var row := 0
	for name in sheets:
		var s: Array = sheets[name]
		for view in 8:
			for f in int(s[3]):
				atlas.blit_rect(s[0], Rect2i(Vector2i(f, view) * s[1], s[1]), Vector2i(f * cell.x, (row + view) * cell.y) + anchor - s[2])
		rows[name] = {"row": row, "frames": s[3], "fps": s[4]}
		row += 8
	for name in ANIMS:
		if not rows.has(name):
			rows[name] = rows["reposo"]
	var ppm := float(sp.get("px_por_m", file.get("px_por_m", PPM)))
	return _info(folder, atlas, cell, anchor, rows, ppm, anchor.y / ppm)

static func _info(id: String, atlas: Image, cell: Vector2i, anchor: Vector2i, rows: Dictionary, ppm: float, top: float) -> Dictionary:
	var pack := PackDB.get_instance()
	return {"id": "animal_" + id, "tex": ImageTexture.create_from_image(atlas), "views": 8, "frame_w": cell.x, "frame_h": cell.y,
		"scale": pack.px_per_m / ppm, "anchor_px": [anchor.x, anchor.y], "anims": rows, "top_m": top / cos(deg_to_rad(pack.pitch_deg))}

## Ficha de un objeto del pack ("objetos" de anim.json: vivero, vagon, monton): 8 vistas en filas y los
## fotogramas en columnas. Las animaciones van una debajo de otra. {} si no está el arte.
static func object(name: String) -> Dictionary:
	var key := "obj_" + name
	if _cache.has(key):
		return _cache[key]
	var file := _json(DIR + "anim.json")
	var sp: Dictionary = file.get("objetos", {}).get(name, {})
	var res := {}
	if not sp.is_empty():
		var cell := Vector2i(int(sp["cuadro"][0]), int(sp["cuadro"][1]))
		var anims: Dictionary = sp["animaciones"]
		var cols := 1
		for a in anims:
			cols = maxi(cols, int(anims[a]["fotogramas"]))
		var atlas := Image.create_empty(cell.x * cols, cell.y * 8 * anims.size(), false, Image.FORMAT_RGBA8)
		var rows := {}
		var row := 0
		for a in anims:
			var path := DIR + String(anims[a]["hoja"])
			var img := Image.new()
			if not FileAccess.file_exists(path) or img.load(ProjectSettings.globalize_path(path)) != OK:
				_cache[key] = {}
				return {}
			img.convert(Image.FORMAT_RGBA8)
			atlas.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(0, row * cell.y))
			rows[a] = {"row": row, "frames": int(anims[a]["fotogramas"]), "fps": float(anims[a]["fps"])}
			row += 8
		var anchor := Vector2i(int(sp["ancla"][0]), int(sp["ancla"][1]))
		var ppm := float(file.get("px_por_m", PPM))
		res = _info(name, atlas, cell, anchor, rows, ppm, anchor.y / ppm)
	_cache[key] = res
	return res

# ------------------------------------------------------------------ dibujo provisional
static func drawn(kind: String, young: bool) -> Dictionary:
	var s := AnimalDirector.species(kind)
	var k := 0.6 if young else 1.0
	var h := maxi(int(float(s["alto"]) * PPM * k), 8)
	var w := maxi(int(float(s["largo"]) * PPM * k), 10)
	var cell := Vector2i(w + 8, h + 8)
	var anchor := Vector2i(cell.x / 2, cell.y - 3)
	var frames := {"reposo": 1, "andar": 2, "comer": 1, "dormir": 1, "enfermo": 1}
	var atlas := Image.create_empty(cell.x * 2, cell.y * 8 * ANIMS.size(), false, Image.FORMAT_RGBA8)
	var rows := {}
	var row := 0
	var body := Color(String(s["color"]))
	var spot := Color(String(s["mancha"]))
	for name in ANIMS:
		for view in 8:
			# 0 frente, 1..3 mira a la derecha, 4 espalda, 5..7 a la izquierda
			var facing := 0 if view == 0 else (2 if view == 4 else (1 if view < 4 else 3))
			for f in int(frames[name]):
				var img := Image.create_empty(cell.x, cell.y, false, Image.FORMAT_RGBA8)
				_paint(img, anchor, w, h, facing, name, f, body if name != "enfermo" else body.lerp(Color("7a9a5a"), 0.45), spot, kind)
				atlas.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i(f * cell.x, (row + view) * cell.y))
		rows[name] = {"row": row, "frames": frames[name], "fps": 5.0}
		row += 8
	return _info(kind + ("_cria" if young else ""), atlas, cell, anchor, rows, PPM, float(h) / PPM)

static func _paint(img: Image, at: Vector2i, w: int, h: int, facing: int, anim: String, f: int, body: Color, spot: Color, kind: String) -> void:
	var lying := anim in ["dormir", "enfermo"]
	var leg := 0 if lying else h / 3
	var side := facing == 1 or facing == 3
	var bw := w * 2 / 3 if side else maxi(w / 3, h / 2)
	var bh := h / 2
	var x := at.x - bw / 2
	var y := at.y - leg - bh
	if not lying:
		for i in 2:
			var lx := x + 1 + i * (bw - 4)
			var lift := 2 if anim == "andar" and f == i else 0
			img.fill_rect(Rect2i(lx, y + bh, 2, leg - lift), spot.darkened(0.3))
	img.fill_rect(Rect2i(x, y, bw, bh), body)
	img.fill_rect(Rect2i(x + bw / 4, y + 1, bw / 3, bh / 3), spot if kind in ["vaca", "buey"] else body.darkened(0.12))
	var hs := maxi(h / 3, 4)
	var head := Vector2i(at.x - hs / 2, y - hs / 2)
	if facing == 1:
		head = Vector2i(x + bw - 1, y - hs / 2)
	elif facing == 3:
		head = Vector2i(x - hs + 1, y - hs / 2)
	if anim == "comer":
		head.y = at.y - hs - 1
	elif lying:
		head.y = y + bh - hs
	if facing == 2:
		img.fill_rect(Rect2i(at.x - 1, y - 1, 3, bh / 2), spot)      # la cola
		return
	img.fill_rect(Rect2i(head, Vector2i(hs, hs)).intersection(Rect2i(Vector2i.ZERO, img.get_size())), body.darkened(0.08))
	var tall := hs if kind == "conejo" else hs / 3
	img.fill_rect(Rect2i(head.x, maxi(head.y - tall, 0), maxi(hs / 4, 1), tall), spot)
	img.fill_rect(Rect2i(head.x + hs - maxi(hs / 4, 1), maxi(head.y - tall, 0), maxi(hs / 4, 1), tall), spot)
	var eye := Color("101010")
	if facing != 3:
		img.fill_rect(Rect2i(head.x + hs * 2 / 3, head.y + hs / 3, 1, 1 if anim != "dormir" else 0), eye)
	if facing != 1:
		img.fill_rect(Rect2i(head.x + hs / 4, head.y + hs / 3, 1, 1), eye)

# ------------------------------------------------------------------ construcciones de la granja
const BUILDS := ["cancela", "comedero", "bebedero", "gallinero", "colmenar"]

static func building(kind: String) -> Dictionary:
	var img := Image.create_empty(32, 64 if kind == "cancela" else 32, false, Image.FORMAT_RGBA8)
	var anims := {"idle": {"row": 0, "frames": 1, "fps": 1}}
	var wood := Color("8a5a30")
	var light := Color("b98a52")
	match kind:
		"cancela":
			for x in [2, 27]:
				img.fill_rect(Rect2i(x, 4, 3, 26), wood)
				img.fill_rect(Rect2i(x, 36, 3, 26), wood)
			for y in [9, 16, 23]:       # cerrada
				img.fill_rect(Rect2i(5, y, 22, 3), light)
			img.fill_rect(Rect2i(15, 9, 2, 17), wood)
			for y in [41, 48, 55]:      # abierta: la hoja plegada a un lado
				img.fill_rect(Rect2i(5, y, 5, 3), light)
			anims["open"] = {"row": 1, "frames": 1, "fps": 1}
		"comedero":
			img.fill_rect(Rect2i(3, 20, 26, 7), wood)
			img.fill_rect(Rect2i(5, 17, 22, 4), Color("d8c050"))
			img.fill_rect(Rect2i(5, 27, 3, 3), wood)
			img.fill_rect(Rect2i(24, 27, 3, 3), wood)
		"bebedero":
			img.fill_rect(Rect2i(3, 19, 26, 10), Color("9aa0a6"))
			img.fill_rect(Rect2i(6, 20, 20, 4), Color("4a90d8"))
		"gallinero":
			for i in 9:
				img.fill_rect(Rect2i(14 - i, 3 + i, 4 + 2 * i, 1), Color("a04028"))
			img.fill_rect(Rect2i(6, 12, 20, 15), light)
			img.fill_rect(Rect2i(12, 18, 7, 9), Color("2a1a10"))
			img.fill_rect(Rect2i(7, 27, 2, 3), wood)
			img.fill_rect(Rect2i(23, 27, 2, 3), wood)
		_:
			img.fill_rect(Rect2i(6, 5, 20, 4), wood)
			for y in [9, 16, 23]:
				img.fill_rect(Rect2i(8, y, 16, 6), Color("d8a040"))
			img.fill_rect(Rect2i(13, 25, 6, 3), Color("2a1a10"))
	return {"id": "eco_" + kind, "tex": ImageTexture.create_from_image(img), "frame_w": 32, "frame_h": 32, "anchor_px": [16, 29],
		"scale": 1.0, "views": 1, "anims": anims, "size_m": [1.0, 1.0, 1.2], "category": "eco/estacion", "tags": []}
