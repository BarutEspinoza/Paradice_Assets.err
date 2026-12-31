# © 2026 Byleem Codex.
class_name EcoSprites
extends RefCounted
## Dibujos hechos en código para construcciones que no vienen en el pack: invernadero, brasero y pozo cubierto.

static func info(kind: String) -> Dictionary:
	var img: Image
	var size_m: Array
	match kind:
		"invernadero":
			img = _greenhouse()
			size_m = [1.2, 1.0, 1.5]
		"brasero":
			img = _brazier()
			size_m = [0.6, 0.6, 1.0]
		_:
			img = _well()
			size_m = [1.1, 1.0, 1.8]
	return {"id": "eco_" + kind, "tex": ImageTexture.create_from_image(img), "frame_w": img.get_width(), "frame_h": img.get_height(),
		"anchor_px": [img.get_width() / 2, img.get_height() - 3], "scale": 1.0, "views": 1,
		"anims": {"idle": {"row": 0, "frames": 1, "fps": 1}}, "size_m": size_m, "category": "eco/estacion", "tags": []}

static func _box(img: Image, x: int, y: int, w: int, h: int, c: String) -> void:
	img.fill_rect(Rect2i(x, y, w, h), Color(c))

static func _greenhouse() -> Image:
	var img := Image.create_empty(34, 40, false, Image.FORMAT_RGBA8)
	for y in 12:      # tejado a dos aguas, de vidrio
		_box(img, 15 - y, 2 + y, 4 + 2 * y, 1, "5a3a22")
		if y > 1:
			_box(img, 17 - y, 2 + y, 2 * y, 1, "a8e0f0")
	_box(img, 3, 14, 28, 22, "5a3a22")
	_box(img, 4, 15, 26, 20, "bfe8f4")
	_box(img, 5, 27, 24, 7, "6a4428")
	for x in range(6, 28, 4):      # brotes
		_box(img, x, 23 + x % 3, 2, 5 - x % 3, "4c8c34")
		_box(img, x - 1, 23 + x % 3, 4, 2, "78b844")
	for x in [11, 17, 23]:
		_box(img, x, 15, 1, 20, "5a3a22")
	_box(img, 4, 20, 26, 1, "5a3a22")
	_box(img, 6, 16, 2, 3, "ffffff")
	_box(img, 19, 16, 2, 3, "ffffff")
	_box(img, 2, 35, 30, 4, "7a7e88")
	return img

static func _brazier() -> Image:
	var img := Image.create_empty(20, 28, false, Image.FORMAT_RGBA8)
	for f in [["c8321e", 3, 14, 12], ["f08020", 5, 10, 14], ["ffe060", 8, 4, 15]]:
		for x in int(f[2]):
			var h := int(f[3]) - absi(2 * x - int(f[2]) + 1) * int(f[3]) / (int(f[2]) + 2) - (x % 3)
			_box(img, int(f[1]) + x, 15 - h, 1, h, f[0])
	_box(img, 1, 14, 18, 3, "5a5e68")
	_box(img, 3, 17, 14, 4, "34363e")
	_box(img, 5, 18, 2, 2, "f08020")
	_box(img, 12, 18, 2, 2, "f08020")
	_box(img, 4, 21, 2, 6, "34363e")
	_box(img, 14, 21, 2, 6, "34363e")
	_box(img, 9, 21, 2, 5, "24262c")
	return img

static func _well() -> Image:
	var img := Image.create_empty(32, 46, false, Image.FORMAT_RGBA8)
	for y in 10:      # tejadillo
		_box(img, 13 - y, 2 + y, 6 + 2 * y, 1, "8a3c28" if y % 3 == 2 else "b85438")
	_box(img, 3, 12, 26, 2, "5a2a1c")
	_box(img, 5, 14, 3, 20, "6a4428")
	_box(img, 24, 14, 3, 20, "6a4428")
	_box(img, 8, 17, 16, 2, "8a5a30")
	_box(img, 15, 19, 1, 8, "d8c090")
	_box(img, 13, 26, 6, 5, "8a5a30")
	_box(img, 3, 31, 26, 4, "c4c8d0")
	_box(img, 6, 32, 20, 2, "24486e")
	_box(img, 3, 35, 26, 9, "8a8e98")
	for y in range(35, 44, 3):
		_box(img, 3, y, 26, 1, "565a64")
		for x in range(6 + (y % 2) * 3, 28, 7):
			_box(img, x, y + 1, 1, 2, "565a64")
	return img
