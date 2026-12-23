# © 2026 Byleem Codex.
class_name CharLayers
extends RefCounted
## Compone cuerpo + capas de equipamiento de un personaje "persona". Las hojas vienen en páginas por grupo de
## animación (lado <= 4096 px); se decodifican bajo demanda y cada combinación se compone por animación
## (textura de `frames` x 8 vistas), así que en VRAM solo está lo que se está viendo.

const SLOTS := ["main_hand", "off_hand", "head", "body", "back"]
const PAGE_BUDGET := 192 * 1024 * 1024   # bytes de páginas decodificadas en RAM
const TEX_MAX := 120                     # texturas compuestas en caché

static var _pages: Dictionary = {}       # ruta -> Image
static var _page_use: Array = []         # rutas, la más reciente al final
static var _page_bytes := 0
static var _tex: Dictionary = {}         # clave -> ImageTexture
static var _tex_use: Array = []

## "main,off,cabeza,cuerpo,espalda" (vacío = nada en esa ranura).
static func encode(lo: Dictionary) -> String:
	var parts: PackedStringArray = []
	for s in SLOTS:
		parts.append(String(lo.get(s, "")))
	return ",".join(parts)

static func decode(t: String) -> Dictionary:
	var res := {}
	var parts := t.split(",")
	for i in mini(parts.size(), SLOTS.size()):
		if parts[i] != "":
			res[SLOTS[i]] = parts[i]
	return res

## Ids disponibles para una ranura ("" = nada).
static func options(info: Dictionary, slot: String) -> Array:
	var res: Array = [""]
	for e in info.get("equipment", []):
		if e["slot"] == slot:
			res.append(e["id"])
	return res

static func _page(rel: String) -> Image:
	if _pages.has(rel):
		_page_use.erase(rel)
		_page_use.append(rel)
		return _pages[rel]
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(PackDB.PACK_DIR + rel)) != OK:
		push_error("No se pudo cargar " + rel)
		return null
	img.convert(Image.FORMAT_RGBA8)
	_pages[rel] = img
	_page_use.append(rel)
	_page_bytes += img.get_width() * img.get_height() * 4
	while _page_bytes > PAGE_BUDGET and _page_use.size() > 8:
		var old: String = _page_use.pop_front()
		var o: Image = _pages[old]
		_page_bytes -= o.get_width() * o.get_height() * 4
		_pages.erase(old)
	return img

## Imagen compuesta de una animación: columna = fotograma, fila = vista.
static func compose(info: Dictionary, loadout: String, anim: String) -> Image:
	var a: Dictionary = info["anims"][anim]
	var page: String = a["page"]
	var fw := int(info["frame_w"])
	var fh := int(info["frame_h"])
	var views := int(info["views"])
	var w := int(a["frames"]) * fw
	var org := Vector2i(int(a["col"]) * fw, int(a["row"]) * fh)
	var out := Image.create_empty(w, views * fh, false, Image.FORMAT_RGBA8)
	var base := _page(String(info["base_png"]).replace("{p}", page))
	if base == null:
		return out
	out.blit_rect(base, Rect2i(org, Vector2i(w, views * fh)), Vector2i.ZERO)
	var lo := decode(loadout)
	for slot in ["main_hand", "off_hand"]:      # nadar, comer, beber: lo que se lleva en la mano se guarda
		if a.get("hide_" + slot, false):
			lo.erase(slot)
	var layers := {}
	for e in info["equipment"]:
		if lo.get(e["slot"], "") == e["id"]:
			var img := _page(String(e["png"]).replace("{p}", page))
			if img != null:
				layers[e["slot"]] = img
	var order: Array = info.get("draw_order", {}).get(anim, [])
	var frames := int(a["frames"])
	for v in views:
		var seq: Array = order[v] if v < order.size() else SLOTS
		# una sola lista para toda la animación, o una lista por fotograma
		var per_frame: bool = not seq.is_empty() and seq[0] is Array
		for f in (frames if per_frame else 1):
			var dx := f * fw
			var cw := fw if per_frame else w
			for slot in (seq[mini(f, seq.size() - 1)] if per_frame else seq):
				if layers.has(slot):
					out.blend_rect(layers[slot], Rect2i(org + Vector2i(dx, v * fh), Vector2i(cw, fh)), Vector2i(dx, v * fh))
	return out

static func texture(info: Dictionary, loadout: String, anim: String) -> ImageTexture:
	var key := "%s|%s|%s" % [info["id"], loadout, anim]
	if _tex.has(key):
		return _tex[key]
	var t := ImageTexture.create_from_image(compose(info, loadout, anim))
	_tex[key] = t
	_tex_use.append(key)
	if _tex_use.size() > TEX_MAX:
		_tex.erase(_tex_use.pop_front())   # quien la esté usando conserva su referencia
	return t

## Decodifica ya las páginas del equipo puesto (evita tirones en el primer golpe).
static func prewarm(info: Dictionary, loadout: String) -> void:
	var lo := decode(loadout)
	for page in info.get("pages", []):
		_page(String(info["base_png"]).replace("{p}", page))
		for e in info["equipment"]:
			if lo.get(e["slot"], "") == e["id"]:
				_page(String(e["png"]).replace("{p}", page))
