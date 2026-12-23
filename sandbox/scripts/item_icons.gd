# © 2026 Byleem Codex.
class_name ItemIcons
extends RefCounted
## Iconos de 32×32: el sprite del pack recortado si existe; si no, un dibujo por forma y color hecho en código.

static var _cache: Dictionary = {}

static func icon(item: String) -> Texture2D:
	if not _cache.has(item):
		_cache[item] = ImageTexture.create_from_image(_make(item))
	return _cache[item]

static func _look(item: String) -> Array:
	var o: Dictionary = Economy.data["objetos"]
	if o.has(item):
		return [o[item]["color"], o[item]["forma"], o[item].get("sprite", "")]
	if Economy.data["aspecto"].has(item):
		var a: Array = Economy.data["aspecto"][item]
		return [a[0], a[1], a[2] if a.size() > 2 else ""]
	var t: Dictionary = Economy.tool_of(item)
	var tier := {"madera": "b98a52", "piedra": "a8b0b8", "hierro": "e4eaf4"}
	if not t.is_empty():
		var col: String = "d8a040" if item == "espada_bronce" else tier[t["nivel"]]
		return [col, t["tipo"], ""]
	var r: Dictionary = Economy.made_by(item)
	var mats := {"madera": "c89058", "piedra": "aab0b6", "ladrillo": "c05038", "adobe": "c09060", "paja": "e0c050", "tejas": "d06038",
		"pizarra": "5c6878", "tablillas": "a87040", "troncos": "8a5a30", "vidrio": "a8e0f0"}
	if r.has("pieza"):
		return [mats.get(r.get("material", ""), "c89058"), "pieza_" + String(r["pieza"]), ""]
	var by_cat := {"mochilas": ["9a6a3c", "mochila"], "comida_y_remedios": ["e0a050", "comida"], "armaduras": ["b0b8c4", "armadura"],
		"armas": ["b98a52", "espada"], "muebles_y_luz": ["b07840", "mesa"]}
	var d: Array = by_cat.get(r.get("categoria", ""), ["b0a080", "monton"])
	if d[1] == "armadura" and item.ends_with("cuero"):
		d = ["9a6038", "armadura"]
	return [d[0], d[1], ""]

static func _make(item: String) -> Image:
	var look := _look(item)
	if look[2] != "":
		var img := _from_pack(look[2])
		if img != null:
			return img
	var res := _draw(look[1], Color.html(look[0]))
	res.resize(32, 32, Image.INTERPOLATE_NEAREST)
	return res

## Primer fotograma del sprite, recortado a lo dibujado y centrado en un cuadrado.
static func _from_pack(id: String) -> Image:
	var s: Dictionary = PackDB.get_instance().sprites.get(id, {})
	if s.is_empty() or s.get("tex") == null:
		return null
	var src: Image = s["tex"].get_image().get_region(Rect2i(0, 0, int(s["frame_w"]), int(s["frame_h"])))
	src.convert(Image.FORMAT_RGBA8)
	var used := src.get_used_rect()
	if used.size.x <= 0:
		return null
	src = src.get_region(used)
	var side := maxi(src.get_width(), src.get_height())
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	out.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), (Vector2i(side, side) - src.get_size()) / 2)
	out.resize(32, 32, Image.INTERPOLATE_NEAREST)
	return out

static func _r(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)

static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r + 1 and cx + x >= 0 and cx + x < 16 and cy + y >= 0 and cy + y < 16:
				img.set_pixel(cx + x, cy + y, c)

static func _line(img: Image, a: Vector2, b: Vector2, c: Color, w: int = 2) -> void:
	for i in 33:
		var p := a.lerp(b, i / 32.0)
		_r(img, int(p.x), int(p.y), w, w, c)

## Dibujo de 16×16 con contorno oscuro.
static func _draw(shape: String, c: Color) -> Image:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var d := c.darkened(0.35)
	var l := c.lightened(0.35)
	var wood := Color("8a5a30")
	match shape:
		"tronco":
			_r(img, 2, 5, 12, 7, c); _r(img, 2, 10, 12, 2, d); _disc(img, 13, 8, 2, l)
		"tabla":
			for i in 3:
				_r(img, 2, 3 + i * 4, 12, 3, c); _r(img, 2, 5 + i * 4, 12, 1, d)
		"palos":
			_line(img, Vector2(3, 12), Vector2(11, 2), c); _line(img, Vector2(5, 13), Vector2(13, 5), d); _line(img, Vector2(2, 8), Vector2(8, 3), l, 1)
		"fibra":
			for i in 5:
				_line(img, Vector2(7, 13), Vector2(2 + i * 3, 2 + absi(i - 2)), c if i % 2 == 0 else l, 1)
			_r(img, 5, 10, 6, 2, d)
		"bayas":
			for p in [Vector2i(5, 10), Vector2i(11, 9), Vector2i(8, 5)]:
				_disc(img, p.x, p.y, 3, c); img.set_pixel(p.x - 1, p.y - 1, l)
		"gota":
			_disc(img, 8, 10, 4, c); _r(img, 7, 3, 3, 4, c); img.set_pixel(6, 9, l); img.set_pixel(6, 10, l)
		"semillas":
			for p in [Vector2i(4, 5), Vector2i(10, 4), Vector2i(7, 9), Vector2i(12, 11), Vector2i(4, 12)]:
				_disc(img, p.x, p.y, 2, c); img.set_pixel(p.x, p.y - 1, l)
		"piedra":
			_disc(img, 7, 9, 5, c); _disc(img, 11, 11, 3, d); _r(img, 5, 6, 3, 2, l)
		"mineral":
			_disc(img, 8, 9, 6, Color("77787e"))
			for p in [Vector2i(5, 7), Vector2i(9, 10), Vector2i(10, 6), Vector2i(6, 11)]:
				_r(img, p.x, p.y, 2, 2, c); img.set_pixel(p.x, p.y, l)
		"monton":
			for y in 8:
				_r(img, 7 - y, 6 + y, 2 + y * 2, 1, c if y < 6 else d)
			img.set_pixel(6, 9, l); img.set_pixel(9, 8, l); img.set_pixel(5, 11, d); img.set_pixel(10, 11, d)
		"lingote":
			for y in 5:
				_r(img, 5 - y, 6 + y, 8 + y, 1, l if y < 2 else c)
			_r(img, 1, 11, 12, 1, d)
		"ladrillo":
			_r(img, 2, 3, 12, 4, c); _r(img, 2, 9, 5, 4, c); _r(img, 9, 9, 5, 4, c); _r(img, 2, 3, 12, 1, l); _r(img, 2, 12, 5, 1, d); _r(img, 9, 12, 5, 1, d)
		"cuerda":
			_disc(img, 8, 8, 6, c); _disc(img, 8, 8, 2, Color.TRANSPARENT); _line(img, Vector2(11, 11), Vector2(14, 14), d)
		"cubo":
			_r(img, 3, 6, 10, 8, c); _r(img, 3, 8, 10, 1, d); _r(img, 3, 12, 10, 1, d); _r(img, 4, 5, 8, 1, l)
			_line(img, Vector2(3, 5), Vector2(8, 1), d, 1); _line(img, Vector2(8, 1), Vector2(13, 5), d, 1)
		"hacha", "pico", "pala", "martillo", "azada", "desplantador":
			_line(img, Vector2(3, 13), Vector2(10, 5), wood)
			match shape:
				"hacha":
					_r(img, 8, 2, 5, 6, c); _r(img, 12, 3, 2, 6, l)
				"pico":
					_line(img, Vector2(4, 2), Vector2(10, 3), c); _line(img, Vector2(10, 3), Vector2(13, 10), c)
				"pala":
					_disc(img, 11, 4, 3, c); img.set_pixel(10, 3, l)
				"martillo":
					_r(img, 8, 2, 6, 5, c)
				"azada":
					_r(img, 7, 2, 7, 2, c); _r(img, 12, 4, 2, 3, c)
				"desplantador":
					_disc(img, 11, 4, 2, c); _r(img, 4, 11, 3, 3, Color("c04848"))
		"espada":
			_line(img, Vector2(5, 10), Vector2(12, 2), c, 3); _line(img, Vector2(6, 9), Vector2(12, 3), l, 1); _line(img, Vector2(3, 9), Vector2(7, 13), Color("d8b040")); _line(img, Vector2(2, 13), Vector2(4, 11), wood)
		"lanza":
			_line(img, Vector2(2, 13), Vector2(11, 4), wood); _r(img, 10, 2, 4, 4, c); img.set_pixel(13, 1, l)
		"garrote":
			_line(img, Vector2(3, 13), Vector2(9, 7), wood); _disc(img, 11, 5, 3, c)
		"mochila":
			_r(img, 3, 4, 10, 10, c); _r(img, 5, 2, 6, 2, d); _r(img, 3, 4, 10, 4, d); _r(img, 7, 7, 2, 3, Color("e8c860")); _r(img, 5, 10, 6, 3, l)
		"comida":
			_disc(img, 8, 9, 5, c); _r(img, 5, 6, 6, 2, l); _r(img, 8, 2, 1, 3, Color("4f8a3a"))
		"antorcha":
			_line(img, Vector2(7, 14), Vector2(7, 7), wood); _disc(img, 8, 5, 3, Color("f08020")); _disc(img, 8, 5, 1, Color("ffe060"))
		"horno":
			_disc(img, 8, 9, 6, c); _r(img, 2, 9, 13, 5, c); _r(img, 6, 9, 5, 5, Color("281810")); _r(img, 7, 11, 3, 2, Color("f08020")); _r(img, 10, 1, 2, 4, d)
		"mesa":
			_r(img, 1, 5, 14, 3, l); _r(img, 1, 8, 14, 2, c); _r(img, 3, 10, 2, 4, d); _r(img, 11, 10, 2, 4, d)
		"cofre":
			_r(img, 2, 5, 12, 9, c); _r(img, 2, 8, 12, 1, d); _r(img, 7, 7, 2, 4, Color("e8c860"))
		"casa":
			for y in 6:
				_r(img, 7 - y, 2 + y, 2 + y * 2, 1, d)
			_r(img, 3, 8, 10, 6, c); _r(img, 7, 10, 3, 4, Color("3a2418"))
		"armadura":
			_r(img, 3, 3, 10, 4, c); _r(img, 4, 7, 8, 7, c); _r(img, 6, 3, 4, 2, Color.TRANSPARENT); _r(img, 7, 6, 2, 7, d); _r(img, 3, 3, 3, 1, l)
		"pieza_suelo":
			for y in 4:
				_r(img, 2, 2 + y * 3, 12, 2, c); _r(img, 2 + (y % 2) * 5 + 2, 2 + y * 3, 1, 2, d)
		"pieza_tejado", "pieza_tejado_inclinado":
			for y in 7:
				_r(img, 7 - y, 3 + y, 2 + y * 2, 1, c if y % 2 == 0 else d)
		"pieza_puerta":
			_r(img, 3, 1, 10, 14, d); _r(img, 4, 2, 8, 13, c); _r(img, 10, 8, 2, 2, Color("f0d060"))
		"pieza_ventana":
			_r(img, 2, 2, 12, 12, c); _r(img, 4, 4, 8, 8, Color("8ccce8")); _r(img, 7, 4, 2, 8, c); _r(img, 4, 7, 8, 2, c)
		"pieza_cerca":
			for x in [3, 7, 11]:
				_r(img, x, 3, 2, 11, c)
			_r(img, 1, 6, 14, 2, d); _r(img, 1, 10, 14, 2, d)
		"pieza_escalera":
			for i in 4:
				_r(img, 2 + i * 3, 11 - i * 3, 3, 3 + i * 3, c if i % 2 == 0 else d)
		"pieza_poste":
			_r(img, 6, 1, 4, 14, c); _r(img, 9, 1, 1, 14, d)
		"pieza_muro", "pieza_murete":
			var y0 := 2 if shape == "pieza_muro" else 7
			_r(img, 1, y0, 14, 15 - y0, c)
			for y in range(y0 + 3, 15, 3):
				_r(img, 1, y, 14, 1, d)
		_:
			_disc(img, 8, 8, 6, c)
	# contorno
	var out := img.duplicate()
	for y in 16:
		for x in 16:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for u in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + u
				if n.x >= 0 and n.x < 16 and n.y >= 0 and n.y < 16 and img.get_pixel(n.x, n.y).a > 0.0:
					out.set_pixel(x, y, Color(0.08, 0.06, 0.04))
					break
	return out

## Sprite de mundo para estaciones sin dibujo en el pack (horno y fundición), para SpriteActor.
static func station_info(id: String, item: String) -> Dictionary:
	var img := _draw("horno", Color.html(Economy.data["aspecto"][item][0]))
	img.resize(32, 32, Image.INTERPOLATE_NEAREST)
	return {"id": id, "tex": ImageTexture.create_from_image(img), "frame_w": 32, "frame_h": 32, "anchor_px": [16, 28], "scale": 1.0,
		"views": 1, "anims": {"idle": {"row": 0, "frames": 1, "fps": 1}}, "size_m": [1.2, 1.0, 1.2], "category": "eco/estacion", "tags": []}
