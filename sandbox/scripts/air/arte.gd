# © 2026 Byleem Codex.
class_name AireArte
extends RefCounted
## Dibujos en código de la etapa 8: los tres globos, los tres cascos de dirigible con sus cuatro repartos,
## las hélices con quien las mueve, los piratas del cielo y el mástil de amarre. 16 px de arte por metro de alto,
## de lado y con la proa a la derecha. Cada dibujo se hace una vez y se guarda.

const BORDE := Color("26180f")
const MADERA := Color("8a5a30")
const CLARA := Color("c08f55")
const OSCURA := Color("5a3820")
const HIERRO := Color("5a5e68")
const BRILLO := Color("c8ccd6")
const PIEL := Color("d9a47a")
const CUERDA := Color("7a5a36")
const LONA := Color("e6dcc0")

## tela a gajos, adornos, ancho / alto y gente en la cesta
const GLOBOS := {
	"globo_pequeno": {"a": Color("c8482e"), "b": Color("eed9a8"), "c": Color("f0b040"), "ancho": 0.74, "gajos": 7, "gente": 1},
	"globo_mediano": {"a": Color("2e6ea8"), "b": Color("eee6d0"), "c": Color("e05a3a"), "ancho": 0.8, "gajos": 9, "gente": 2},
	"globo_grande": {"a": Color("5a8a3a"), "b": Color("e8b84a"), "c": Color("8a3a6a"), "ancho": 0.9, "gajos": 11, "gente": 4},
}
## hélices, aletas y gajos por casco
const CASCOS := {
	"dirigible_pequeno": {"helices": 1, "aletas": 1, "costillas": 5},
	"dirigible_mediano": {"helices": 2, "aletas": 2, "costillas": 7},
	"dirigible_grande": {"helices": 3, "aletas": 3, "costillas": 9},
}
## color del reparto, grosor de la bolsa (parte del alto) y color de la franja
const REPARTOS := {
	"carguero": {"tela": Color("a8743a"), "gordo": 0.33, "franja": Color("e0c080")},
	"pasaje": {"tela": Color("3a78a8"), "gordo": 0.30, "franja": Color("f4ead2")},
	"asalto": {"tela": Color("9a2e28"), "gordo": 0.30, "franja": Color("2e2a30")},
	"explorador": {"tela": Color("4a8a4a"), "gordo": 0.23, "franja": Color("e8d36a")},
}
const ROPAS := [Color("b5522a"), Color("2a7fae"), Color("6d7486"), Color("7fa348"), Color("c99a3a"), Color("8a4a7a")]

static var _cache: Dictionary = {}

# ------------------------------------------------------------------ pinceles
static func _lienzo(w: int, h: int) -> Image:
	return Image.create_empty(w, h, false, Image.FORMAT_RGBA8)

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

static func _caja(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	var r := Rect2i(x, y, w, h).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if r.has_area():
		img.fill_rect(r, c)

## Caja con luz arriba y sombra abajo.
static func _tabla(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	_caja(img, x, y, w, h, c)
	_caja(img, x, y, w, 1, c.lightened(0.25))
	if h > 2:
		_caja(img, x, y + h - 1, w, 1, c.darkened(0.3))

static func _linea(img: Image, a: Vector2, b: Vector2, c: Color, grueso: int = 1) -> void:
	var n := maxi(int(ceilf(maxf(absf(b.x - a.x), absf(b.y - a.y)))), 1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		_caja(img, roundi(p.x), roundi(p.y), grueso, grueso, c)

static func _disco(img: Image, cx: float, cy: float, rx: float, ry: float, c: Color) -> void:
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x in range(floori(cx - rx), ceili(cx + rx) + 1):
			if pow((x + 0.5 - cx) / rx, 2) + pow((y + 0.5 - cy) / ry, 2) <= 1.0:
				_px(img, x, y, c)

static func _tri(img: Image, a: Vector2, b: Vector2, d: Vector2, c: Color) -> void:
	var lo := a.min(b).min(d)
	var hi := a.max(b).max(d)
	for y in range(floori(lo.y), ceili(hi.y) + 1):
		for x in range(floori(lo.x), ceili(hi.x) + 1):
			if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, d):
				_px(img, x, y, c)

## Contorno oscuro de un píxel alrededor de todo lo dibujado.
static func _contorno(img: Image) -> Texture2D:
	var res := img.duplicate() as Image
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < w and n.y < h and img.get_pixelv(n).a > 0.0:
					res.set_pixel(x, y, BORDE)
					break
	return ImageTexture.create_from_image(res)

## Persona de cintura para arriba con los pies en `y`. `gorro`: "", "yelmo", "panuelo", "ala".
static func _persona(img: Image, x: int, y: int, ropa: Color, gorro: String = "", gesto: int = 0) -> void:
	_tabla(img, x, y - 5, 5, 5, ropa)
	_caja(img, x + 1, y - 9, 4, 4, PIEL)
	_px(img, x + 3, y - 8, BORDE)
	_caja(img, x + 4, y - 4 + gesto, 3, 1, PIEL)
	match gorro:
		"yelmo":
			_caja(img, x, y - 10, 6, 2, BRILLO)
			_caja(img, x + 2, y - 11, 2, 1, BRILLO)
		"panuelo":
			_caja(img, x + 1, y - 10, 4, 2, Color("c8362f"))
			_caja(img, x - 1, y - 9, 2, 1, Color("c8362f"))
		"ala":
			_caja(img, x, y - 10, 7, 1, Color("e0c06a"))
			_caja(img, x + 1, y - 11, 4, 1, Color("d3ad55"))
		_:
			_caja(img, x + 1, y - 10, 4, 1, OSCURA)

# ------------------------------------------------------------------ globos
## `fuego`: 0 apagado, 1 o 2 los dos parpadeos de la llama.
static func globo(kind: String, fuego: int = 0) -> Texture2D:
	var key := "%s|%d" % [kind, fuego]
	if _cache.has(key):
		return _cache[key]
	var cfg: Dictionary = GLOBOS[kind]
	var tall := int(float(Aire.data["globos"][kind]["alto_m"]) * 16.0)
	var wide := int(tall * float(cfg["ancho"]))
	var img := _lienzo(wide, tall)
	var cx := wide / 2.0
	var ry := tall * 0.33
	var fin := int(tall * 0.68)       # boca de la tela
	var medio := wide / 2.0 - 1.5
	var gajos: int = cfg["gajos"]
	for y in range(1, fin):
		var half: float
		if y <= ry:
			half = medio * sqrt(maxf(0.0, 1.0 - pow((ry - y) / (ry - 0.5), 2)))
		else:
			half = lerpf(medio, wide * 0.13, pow((y - ry) / (fin - ry), 1.5))
		for x in wide:
			var dx := x + 0.5 - cx
			if absf(dx) > half:
				continue
			var u := clampf(dx / maxf(half, 1.0), -1.0, 1.0)
			var g := (asin(u) / PI + 0.5) * gajos
			var col: Color = cfg["a"] if int(g) % 2 == 0 else cfg["b"]
			var v := float(y) / fin
			match kind:
				"globo_pequeno":        # una greca en pico
					if absf(v - 0.5 - absf(fposmod(g, 1.0) - 0.5) * 0.18) < 0.04:
						col = cfg["c"]
				"globo_mediano":        # banda ancha con festones y medallones
					if v > 0.40 and v < 0.55 + 0.05 * sin(fposmod(g, 1.0) * PI):
						col = cfg["c"]
						if Vector2(fposmod(g, 1.0) - 0.5, (v - 0.47) * 9.0).length() < 0.32:
							col = cfg["b"]
				"globo_grande":         # casquete, rombos y cenefa
					if v < 0.12:
						col = cfg["c"]
					elif absf(v - 0.45) * 9.0 + absf(fposmod(g, 1.0) - 0.5) * 2.0 < 1.0:
						col = cfg["c"] if int(g) % 2 == 0 else Color("f4ead2")
					elif absf(v - 0.66) < 0.035 or absf(v - 0.25) < 0.02:
						col = cfg["c"]
			var luz := 0.22 * sqrt(1.0 - u * u) - 0.28 * u - 0.35 * maxf(0.0, v - 0.55) - 0.1
			col = col.lightened(luz) if luz > 0.0 else col.darkened(-luz)
			if fposmod(g, 1.0) < 0.09:
				col = col.darkened(0.22)
			if fuego > 0 and y > fin - 8 and absf(u) < 0.8:
				col = col.lerp(Color("ffd070"), 0.45)
			_px(img, x, y, col)
	_disco(img, cx, 2.0, 2.5, 1.6, OSCURA)      # la válvula
	var bw := int(wide * [0.34, 0.46, 0.64][GLOBOS.keys().find(kind)])
	var bh := int(tall * (0.13 if kind != "globo_grande" else 0.14))
	var left := int(cx - bw / 2.0)
	var top := tall - bh - 1
	for s in [-1.0, 1.0]:
		_linea(img, Vector2(cx + s * wide * 0.12, fin), Vector2(cx + s * (bw / 2.0 - 1.0), top), CUERDA)
		if kind != "globo_pequeno":
			_linea(img, Vector2(cx + s * wide * 0.06, fin), Vector2(cx + s * bw * 0.18, top), CUERDA)
		if kind == "globo_grande":
			_linea(img, Vector2(cx + s * wide * 0.3, ry * 1.5), Vector2(cx + s * (bw / 2.0 + 1.0), top), CUERDA)
	# quemador, y su llama cuando tira
	_tabla(img, int(cx) - 3, fin + 2, 6, 3, HIERRO)
	if fuego > 0:
		var alto := 6 + fuego * 2
		_tri(img, Vector2(cx - 3, fin + 2), Vector2(cx + 3, fin + 2), Vector2(cx + (fuego - 1.5) * 2.0, fin + 2 - alto), Color("f08030"))
		_tri(img, Vector2(cx - 1.5, fin + 2), Vector2(cx + 1.5, fin + 2), Vector2(cx, fin + 5 - alto), Color("ffe080"))
	# la gente asoma
	var n: int = cfg["gente"]
	for i in n:
		_persona(img, left + int((i + 0.5) * bw / n) - 3, top + 1, ROPAS[i], "ala" if i == 2 else "")
	# cesta de mimbre
	for y in range(top, tall - 1):
		for x in range(left, left + bw):
			var col := CLARA if (x / 2 + y / 2) % 2 == 0 else MADERA
			if x < left + 2 or x >= left + bw - 2:
				col = col.darkened(0.25)
			_px(img, x, y, col)
	_tabla(img, left - 1, top, bw + 2, 2, OSCURA)
	_tabla(img, left, tall - 3, bw, 2, OSCURA)
	if kind != "globo_pequeno":       # sacos de lastre
		for s in ([0.0, 1.0] if kind == "globo_mediano" else [0.0, 0.2, 0.8, 1.0]):
			var sx: float = left + s * bw
			_linea(img, Vector2(sx, top + 1), Vector2(sx, top + 3), CUERDA)
			_disco(img, sx + 0.5, top + 6.0, 2.4, 3.0, Color("b59a68"))
	else:
		_disco(img, left + 0.5, top + 5.0, 2.0, 2.4, Color("b59a68"))
	if kind == "globo_grande":        # banderines y cofres a la vista
		for i in 8:
			var x := left + 2 + i * (bw - 4) / 8.0
			_tri(img, Vector2(x, top + 2), Vector2(x + 4, top + 2), Vector2(x + 2, top + 6), ROPAS[i % ROPAS.size()])
		for i in 3:
			_tabla(img, left + 5 + i * (bw - 14) / 2, tall - 8, 6, 5, Color("7a4522"))
			_px(img, left + 7 + i * (bw - 14) / 2, tall - 6, Color("f0d070"))
	_cache[key] = _contorno(img)
	return _cache[key]

# ------------------------------------------------------------------ dirigibles
## Pala girando vista de lado, con su eje en (x, y).
static func _helice(img: Image, x: float, y: float, r: float, frame: int) -> void:
	var largo: float = r * [1.0, 0.78, 0.55, 0.78][frame % 4]
	var ancho := 2.0 if frame % 4 != 2 else 3.0
	for s in [-1.0, 1.0]:
		_disco(img, x, y + s * (largo / 2.0 + 1.0), ancho + 1.0, largo / 2.0 + 1.0, BORDE)
		_disco(img, x, y + s * (largo / 2.0 + 1.0), ancho, largo / 2.0, Color("e8c080") if s < 0.0 else CLARA)
	_disco(img, x, y, 2.6, 2.6, HIERRO)
	_px(img, int(x), int(y) - 1, BRILLO)

## Un tripulante pedaleando de cara a la popa: mueve el eje de su hélice.
static func _pedales(img: Image, x: int, y: int, ropa: Color, frame: int, gorro: String) -> void:
	var paso := frame % 2
	_persona(img, x, y - 3, ropa, gorro, paso)
	_disco(img, x + 6.0, y - 1.0, 2.5, 2.5, HIERRO)
	_px(img, x + 6, y - 1, BRILLO)
	_linea(img, Vector2(x + 2, y - 3), Vector2(x + 5 + paso * 2, y - 3 + paso * 2), OSCURA, 2)
	_caja(img, x - 1, y - 3, 3, 3, OSCURA)

## `crew`: cuántos pedalean; `frame`: 0..3, giro de las hélices.
static func dirigible(kind: String, tipo: String, crew: int = 0, frame: int = 0) -> Texture2D:
	var key := "%s|%s|%d|%d" % [kind, tipo, crew, frame % 4]
	if not _cache.has(key):
		var rep: Dictionary = REPARTOS[tipo]
		_cache[key] = _nave(kind, tipo, rep["tela"], rep["franja"], float(rep["gordo"]), crew, frame % 4)
	return _cache[key]

## La nave de los piratas: bolsa remendada, calavera y gente con pañuelo.
static func pirata(frame: int = 0) -> Texture2D:
	var key := "pirata|%d" % (frame % 4)
	if not _cache.has(key):
		_cache[key] = _nave("dirigible_pequeno", "pirata", Color("4a4248"), Color("2a2428"), 0.29, 2, frame % 4)
	return _cache[key]

static func _nave(kind: String, tipo: String, tela: Color, franja: Color, gordo: float, crew: int, frame: int) -> Texture2D:
	var casco: Dictionary = CASCOS[kind]
	var tall := int(float(Aire.data["dirigibles"][kind]["alto_m"]) * 16.0)
	var wide := int(tall * 1.9)
	var img := _lienzo(wide, tall)
	var cx := wide * 0.53
	var rx := wide * 0.44
	var ry := tall * gordo
	var cy := tall * 0.66 - ry if tipo == "explorador" else ry + 2.0
	var popa := cx - rx
	# ------------------------------------------ aletas y timón (detrás de la bolsa)
	var aleta := franja if tipo != "pirata" else Color("8a2a24")
	_tri(img, Vector2(popa + rx * 0.3, cy - ry * 0.5), Vector2(popa - 6, cy - ry), Vector2(popa + 2, cy), aleta)
	_tri(img, Vector2(popa + rx * 0.3, cy + ry * 0.5), Vector2(popa - 6, cy + ry * 0.9), Vector2(popa + 2, cy), aleta.darkened(0.25))
	# ------------------------------------------ bolsa de gas
	var costillas: int = casco["costillas"]
	for y in range(floori(cy - ry), ceili(cy + ry)):
		for x in wide:
			var u := (x + 0.5 - cx) / rx
			var v := (y + 0.5 - cy) / ry
			var borde := sqrt(maxf(0.0, 1.0 - u * u))
			if tipo == "explorador" and u > 0.0:
				borde = pow(maxf(0.0, 1.0 - u), 0.7)     # proa en punta
			if absf(u) > 1.0 or absf(v) > borde:
				continue
			var w := clampf(v / maxf(borde, 0.01), -1.0, 1.0)
			var gajo := (asin(clampf(u, -1.0, 1.0)) / PI + 0.5) * costillas
			var col := tela if int(gajo) % 2 == 0 else tela.lightened(0.16)
			if absf(v - 0.12) < 0.1:
				col = franja
			var luz := 0.18 - 0.4 * w - 0.1 * u * u
			col = col.lightened(luz * 0.8) if luz > 0.0 else col.darkened(-luz)
			if fposmod(gajo, 1.0) < 0.1:
				col = col.darkened(0.25)
			if tipo == "pirata" and (Vector2(u + 0.5, v - 0.2).length() < 0.17 or Vector2((u - 0.45) * 1.6, v + 0.3).length() < 0.2):
				col = Color("8a7a5a") if (x + y) % 4 != 0 else BORDE      # remiendos cosidos
			_px(img, x, y, col)
	if tipo == "pirata":      # calavera
		var s := Vector2(cx + rx * 0.05, cy - ry * 0.1)
		_linea(img, s + Vector2(-9, 2), s + Vector2(9, 12), LONA, 2)
		_linea(img, s + Vector2(9, 2), s + Vector2(-9, 12), LONA, 2)
		_disco(img, s.x, s.y, 7.0, 6.0, LONA)
		_caja(img, int(s.x) - 3, int(s.y) + 4, 7, 4, LONA)
		for d in [-3.0, 3.0]:
			_disco(img, s.x + d, s.y, 2.0, 2.0, BORDE)
		for i in 3:
			_px(img, int(s.x) - 2 + i * 2, int(s.y) + 6, BORDE)
	# ------------------------------------------ adornos sobre la bolsa
	var cima := int(cy - ry)
	match tipo:
		"asalto":       # espolón de hierro y gallardete rojo
			_tri(img, Vector2(cx + rx - 5, cy - 6), Vector2(cx + rx + 7, cy), Vector2(cx + rx - 5, cy + 6), HIERRO)
			_linea(img, Vector2(cx + rx - 4, cy - 2), Vector2(cx + rx + 4, cy), BRILLO)
		"pasaje":       # guirnalda
			for i in 14:
				var u := -0.75 + i * 0.115
				var p := Vector2(cx + u * rx, cy + ry * sqrt(1.0 - u * u) - 5.0 + (i % 2) * 2.0)
				_disco(img, p.x, p.y, 1.6, 1.6, Color("ffd870"))
		"carguero":     # red de carga sobre la bolsa
			for i in range(-4, 5):
				var u := i * 0.18
				_linea(img, Vector2(cx + u * rx, cy - ry * 0.2), Vector2(cx + (u + 0.14) * rx, cy + ry * sqrt(maxf(0.0, 1.0 - u * u)) - 2), CUERDA)
				_linea(img, Vector2(cx + (u + 0.14) * rx, cy - ry * 0.2), Vector2(cx + u * rx, cy + ry * sqrt(maxf(0.0, 1.0 - u * u)) - 2), CUERDA)
		"explorador":   # cofa con vigía y catalejo, encima de todo
			var bx := int(cx - rx * 0.1)
			_tabla(img, bx, cima - 3, 12, 4, MADERA)
			_persona(img, bx + 2, cima - 2, ROPAS[3], "ala")
			_linea(img, Vector2(bx + 8, cima - 9), Vector2(bx + 16, cima - 11), BRILLO, 2)
	var bandera := Color("c8362f") if tipo == "asalto" else (BORDE if tipo == "pirata" else franja)
	var mx := cx - rx * 0.45
	var mb := cy - ry * sqrt(1.0 - 0.45 * 0.45)
	var mh := minf(mb, 10.0)
	if mh > 3.0 or tipo != "explorador":
		_linea(img, Vector2(mx, mb + 2), Vector2(mx, mb - mh), OSCURA)
		_tri(img, Vector2(mx, mb - mh), Vector2(mx - 14, mb - mh + 2 + frame % 2), Vector2(mx, mb - mh + 6), bandera)
		if tipo == "pirata":
			_caja(img, int(mx) - 6, int(mb - mh) + 2, 3, 2, LONA)
	# ------------------------------------------ barquilla
	var alto := int(tall * 0.25)
	var top := tall - alto - 1             # borda
	var cubierta := top + int(alto * 0.45)  # donde pisa la gente
	var gw := int(wide * 0.56)
	var left := int(cx - gw * 0.52)
	var right := left + gw
	for x in [left + 3, left + gw / 3, right - gw / 3, right - 4]:
		var u: float = (x - cx) / rx
		_linea(img, Vector2(x, cubierta), Vector2(cx + u * rx * 0.9, cy + ry * sqrt(maxf(0.0, 1.0 - u * u)) * 0.8), CUERDA)
	var n := clampi(crew, 0, 6)
	var hueco := 10
	var zona := left + 3 + 6 * hueco if kind == "dirigible_grande" else left + 3 + (4 if kind == "dirigible_mediano" else 3) * hueco
	# ------------------------------------------ la carga de cada reparto, hacia proa
	var libre := right - zona - 6
	match tipo:
		"carguero":
			for i in libre / 9:
				var x := zona + 2 + i * 9
				_tabla(img, x, cubierta - 8, 8, 9, Color("a9773f"))
				_linea(img, Vector2(x, cubierta - 8), Vector2(x + 7, cubierta), OSCURA)
				if i % 2 == 0:
					_tabla(img, x + 3, cubierta - 14, 7, 6, Color("d8c58a"))
			_linea(img, Vector2(right - 5, cubierta), Vector2(right + 5, top - 7), OSCURA, 2)     # pescante
			_linea(img, Vector2(right + 5, top - 7), Vector2(right + 5, top + 3), CUERDA)
			_tabla(img, right + 1, top + 3, 9, 7, Color("7a4522"))
		"pasaje":
			var cw := right - zona - 3
			_tabla(img, zona, top - 8, cw, cubierta - top + 9, Color("e6dcc0"))
			for i in cw / 8:
				var x := zona + 2 + i * 8
				_caja(img, x, top - 5, 6, 7, Color("3a2a1a"))
				_caja(img, x + 1, top - 4, 4, 5, Color("ffd890"))
				_disco(img, x + 3.0, top, 1.6, 1.8, ROPAS[i % ROPAS.size()])
			for i in range(0, cw, 4):
				_caja(img, zona + i, top - 11, 4, 3, Color("c8362f") if (i / 4) % 2 == 0 else Color("f4ead2"))
		"asalto":
			for i in libre / 8:
				var x := zona + 2 + i * 8
				_linea(img, Vector2(x + 6, cubierta), Vector2(x + 6, top - 11), MADERA)
				_tri(img, Vector2(x + 4.5, top - 10), Vector2(x + 8.5, top - 10), Vector2(x + 6.5, top - 15), BRILLO)
				_persona(img, x, cubierta, Color("7a2a26"), "yelmo")
		"explorador":
			_persona(img, right - 16, cubierta, ROPAS[3], "ala")
			_linea(img, Vector2(right - 11, cubierta - 7), Vector2(right - 3, cubierta - 9), BRILLO, 2)
			_linea(img, Vector2(right, cubierta), Vector2(right + 14, top - 6), MADERA)          # bauprés y foque
			_tri(img, Vector2(right + 13, top - 5), Vector2(right + 1, cubierta - 1), Vector2(right - 1, top - 9), LONA)
		"pirata":
			for i in 3:
				var x := zona + 1 + i * 9
				_persona(img, x, cubierta, Color("3a3038"), "panuelo")
				_linea(img, Vector2(x + 6, cubierta - 4), Vector2(x + 11, cubierta - 4), OSCURA)   # ballesta
				_linea(img, Vector2(x + 10, cubierta - 7), Vector2(x + 10, cubierta - 1), HIERRO)
			_linea(img, Vector2(right, cubierta), Vector2(right + 9, cubierta - 6), HIERRO, 2)    # garfio
			_linea(img, Vector2(right + 9, cubierta - 6), Vector2(right + 9, cubierta + 1), HIERRO, 2)
	# ------------------------------------------ quien pedalea, con su eje hasta la hélice
	_linea(img, Vector2(left - 6, cubierta - 2), Vector2(left + 8, cubierta - 2), HIERRO, 2)
	for i in n:
		var gorro := "panuelo" if tipo == "pirata" else ("yelmo" if tipo == "asalto" else "")
		_pedales(img, left + 3 + i * hueco, cubierta, ROPAS[i % ROPAS.size()], frame + i, gorro)
	# ------------------------------------------ casco de tablas
	for y in range(cubierta, tall - 1):
		var f := float(y - cubierta) / maxf(1.0, tall - 2 - cubierta)
		var x0 := left + int(f * f * 9.0)
		var x1 := right - int(f * f * 14.0)
		var col := MADERA if tipo != "pirata" else Color("4a3428")
		if (y - cubierta) % 4 == 3:
			col = col.darkened(0.3)
		elif (y - cubierta) % 4 == 0:
			col = col.lightened(0.15)
		_caja(img, x0, y, x1 - x0, 1, col.darkened(f * 0.2))
	_tabla(img, left - 1, cubierta, gw + 2, 2, CLARA if tipo != "pirata" else OSCURA)
	for x in range(left + 1, right - 2, 10):      # barandilla
		_caja(img, x, cubierta - 3, 1, 3, OSCURA)
	_linea(img, Vector2(left, cubierta - 3), Vector2(zona, cubierta - 3), OSCURA)
	if tipo == "asalto":
		for i in (gw - 14) / 13:
			var sx := left + 11.0 + i * 13
			_disco(img, sx, cubierta + 5.0, 4.5, 4.5, Color("9a2e28") if i % 2 == 0 else HIERRO)
			_disco(img, sx, cubierta + 5.0, 1.6, 1.6, BRILLO)
	else:
		for i in {"dirigible_pequeno": 2, "dirigible_mediano": 4, "dirigible_grande": 6}[kind]:
			var sx: int = left + 14 + i * (gw - 34) / 5
			_caja(img, sx, cubierta + 4, 3, 3, Color("f0d8a0") if tipo != "pirata" else BORDE)
	if kind == "dirigible_grande":      # quilla reforzada
		_caja(img, left + 10, tall - 3, gw - 28, 2, HIERRO)
	# ------------------------------------------ hélices: la de popa, otra alta a popa y una en barquilla a proa
	var r := tall * 0.14
	_helice(img, left - 7.0, cubierta - 1.0, r, frame)
	if int(casco["helices"]) >= 2:
		var hy := cy + ry * 0.25
		_linea(img, Vector2(popa + 5, hy), Vector2(popa + rx * 0.4, hy), OSCURA, 2)
		_tabla(img, int(popa + rx * 0.4) - 3, int(hy) - 2, 9, 5, HIERRO)
		_helice(img, popa + 5.0, hy, r * 0.8, frame + 1)
	if int(casco["helices"]) >= 3:
		var hx := cx + rx * 0.5
		var hy := cy + ry * 0.3
		_tabla(img, int(hx), int(hy) - 3, 14, 7, MADERA)
		_caja(img, int(hx) + 3, int(hy) - 1, 3, 3, Color("f0d8a0"))
		_helice(img, hx - 2.0, hy, r * 0.75, frame + 2)
	return _contorno(img)

# ------------------------------------------------------------------ mástil de amarre
static func mastil() -> Texture2D:
	if _cache.has("mastil"):
		return _cache["mastil"]
	var img := _lienzo(32, 112)
	# base de piedra y tornapuntas
	_tabla(img, 7, 105, 18, 5, Color("8a8d94"))
	for x in [10, 16, 21]:
		_caja(img, x, 106, 1, 4, HIERRO)
	for s in [-1, 1]:
		_linea(img, Vector2(15 + s * 10, 104), Vector2(15 + s * 2, 74), MADERA, 2)
	# palo, abrazaderas y travesaños para trepar
	_caja(img, 13, 14, 6, 92, MADERA)
	_caja(img, 14, 14, 2, 92, CLARA)
	_caja(img, 18, 14, 1, 92, OSCURA)
	for y in range(24, 100, 18):
		_tabla(img, 12, y, 8, 3, HIERRO)
	for y in range(34, 100, 9):
		_caja(img, 9, y, 4, 1, OSCURA)
	# plataforma con barandilla
	_tabla(img, 6, 30, 20, 3, CLARA)
	for x in [6, 12, 19, 25]:
		_caja(img, x, 24, 1, 6, OSCURA)
	_caja(img, 6, 24, 20, 1, OSCURA)
	# argolla de amarre, farol y manga de viento
	_disco(img, 16.0, 11.0, 6.0, 6.0, HIERRO)
	_disco(img, 16.0, 11.0, 3.0, 3.0, Color(0, 0, 0, 0))
	_tabla(img, 15, 1, 2, 5, HIERRO)
	_tri(img, Vector2(17, 1), Vector2(31, 4), Vector2(17, 8), Color("c8402c"))
	_caja(img, 22, 2, 3, 5, Color("f4ead2"))
	_linea(img, Vector2(8, 33), Vector2(8, 37), OSCURA)
	_tabla(img, 6, 37, 5, 6, HIERRO)
	_caja(img, 7, 38, 3, 4, Color("ffd870"))
	# cuerda enrollada al pie
	for i in 4:
		_disco(img, 16.0, 92.0 + i * 3, 6.0, 1.6, Color("c8a870") if i % 2 == 0 else CUERDA)
	_linea(img, Vector2(21, 92), Vector2(24, 33), CUERDA)
	_cache["mastil"] = _contorno(img)
	return _cache["mastil"]
