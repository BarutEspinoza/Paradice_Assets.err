# © 2026 Byleem Codex.
# Mapa del mundo en PNG (solo lee WorldGen; no toca el juego). Salida: docs/ux/png/mapa_mundo_v2.png y mapa_zona.png
#   godot --headless --path sandbox --import
#   godot --headless --path sandbox -s tools/mapa_mundo.gd [-- semilla=2024 radio=62500 zx=0 zz=0]
# Mundo v3 (WorldGen3): un mapa del disco y otro del inicio por semilla, y una hoja con todos.
#   godot --headless --path sandbox -s tools/mapa_mundo.gd -- v3=CARPETA_DE_SALIDA [semillas=20 desde=1]
extends SceneTree

## colores por región (mismo orden que WorldGen.REGION_NAMES)
const REGION_COL := [Color("8fbb4e"), Color("3f7a34"), Color("dce8ee"), Color("c9a455"), Color("e8cf88"),
	Color("647a52"), Color("f3e3a6"), Color("958a7c"), Color("1f5590")]
const REGION_LABEL := ["Pradera", "Bosque", "Nieve / taiga", "Sabana", "Desierto", "Pantano", "Playa", "Montaña", "Mar (hondo)"]
const WATER := Color("3a8fd4")
const SEA_DEPTH := [Color("6fc0e0"), Color("6fc0e0"), Color("3a80c0"), Color("1f5590")]
const PATH := Color("9a7048")
const INK := Color("2a1a0e")
const PAPER := Color("eeddb0")
const ROCK := Color("7d726c")

var wg: WorldGen
var font: Font

func _initialize() -> void:
	var opt := {"semilla": 2024, "radio": 62500.0, "zx": 0, "zz": 0}
	var v3 := {}
	for a in OS.get_cmdline_user_args():
		var p := a.split("=")
		if p.size() == 2 and p[0] in ["v3", "semillas", "desde"]:
			v3[p[0]] = p[1]
	if v3.has("v3"):
		font = ThemeDB.fallback_font
		maps_v3(v3["v3"], int(v3.get("semillas", 20)), int(v3.get("desde", 1)))
		quit()
		return
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = float(kv[1]) if kv[0] == "radio" else int(kv[1])
	font = ThemeDB.fallback_font
	wg = WorldGen.new()
	wg.setup(opt["semilla"], opt["radio"], PackDB.get_instance())
	var out := ProjectSettings.globalize_path("res://").path_join("../docs/ux/png").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	world_map().save_png(out.path_join("mapa_mundo_v2.png"))
	print("mapa_mundo_v2.png")
	zone_map(opt["zx"], opt["zz"]).save_png(out.path_join("mapa_zona.png"))
	print("mapa_zona.png")
	quit()

# ---------------------------------------------------------------- muestreo

func col_at(tx: int, tz: int, paths: bool) -> Color:
	var smp := wg.sample2(tx, tz)
	var lv := smp.x
	if lv >= 1000:
		return PAPER
	var rise := wg.mount_rise(tx, tz, wg.dist0(tx, tz))
	if rise > 0:
		return ROCK.lerp(Color.WHITE, clampf((rise - 5) / 60.0, 0.0, 0.7))
	if smp.y == WorldGen.W_SEA:
		return SEA_DEPTH[smp.z]
	if smp.y != WorldGen.W_NONE:
		return WATER
	var c: Color = REGION_COL[smp.w]
	if paths and absf(wg.n_p.get_noise_2d(tx, tz)) < 0.022:
		c = c.lerp(PATH, 0.65)
	# sombra por nivel: 1 oscuro, 16 claro
	return c.darkened(maxf(0.0, 0.22 - lv * 0.05)).lightened(clampf((lv - 5) / 22.0, 0.0, 0.45))

## Terreno: centro (cx, cz) en metros, `m` metros por píxel, `n` píxeles de lado.
func terrain(cx: float, cz: float, m: float, n: int, contours: bool, paths: bool, clip_disc: bool = false) -> Image:
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var lv := PackedInt32Array()
	lv.resize(n * n)
	for j in n:
		for i in n:
			var tx := floori(cx + (i + 0.5 - n * 0.5) * m)
			var tz := floori(cz + (j + 0.5 - n * 0.5) * m)
			if clip_disc and wg.dist0(tx, tz) > wg.radius:
				img.set_pixel(i, j, PAPER)
				lv[i + j * n] = 1000
				continue
			lv[i + j * n] = wg.level(tx, tz)
			img.set_pixel(i, j, col_at(tx, tz, paths))
	if contours:
		for j in range(1, n):
			for i in range(1, n):
				var a := lv[i + j * n]
				var b := mini(lv[i - 1 + j * n], lv[i + (j - 1) * n])
				var c := maxi(lv[i - 1 + j * n], lv[i + (j - 1) * n])
				if a < 1000 and (a > b or a < c):
					img.set_pixel(i, j, img.get_pixel(i, j).darkened(0.45 if a > b else 0.28))
	return img

# ---------------------------------------------------------------- dibujo

func rect(img: Image, r: Rect2i, c: Color) -> void:
	img.fill_rect(r, c)

func frame(img: Image, r: Rect2i, c: Color, w: int = 2) -> void:
	img.fill_rect(Rect2i(r.position, Vector2i(r.size.x, w)), c)
	img.fill_rect(Rect2i(r.position + Vector2i(0, r.size.y - w), Vector2i(r.size.x, w)), c)
	img.fill_rect(Rect2i(r.position, Vector2i(w, r.size.y)), c)
	img.fill_rect(Rect2i(r.position + Vector2i(r.size.x - w, 0), Vector2i(w, r.size.y)), c)

func circle(img: Image, c: Vector2, r: float, col: Color, w: float = 2.0) -> void:
	var steps := int(r * 8)
	for k in steps:
		var a := TAU * k / steps
		var p := c + Vector2(cos(a), sin(a)) * r
		img.fill_rect(Rect2i(Vector2i(p - Vector2(w, w) * 0.5), Vector2i(ceili(w), ceili(w))), col)

## Texto rasterizado por CPU (sirve en --headless). (x, y) = esquina superior izquierda.
func text(img: Image, x: int, y: int, s: String, size: int = 16, col: Color = INK) -> void:
	var ts := TextServerManager.get_primary_interface()
	var rid: RID = font.get_rids()[0]
	var pen := float(x)
	var base := y + size
	var key := Vector2i(size, 0)
	for ch in s:
		var g := ts.font_get_glyph_index(rid, size, ch.unicode_at(0), 0)
		ts.font_render_glyph(rid, key, g)
		var tex := ts.font_get_glyph_texture_idx(rid, key, g)
		var uv := ts.font_get_glyph_uv_rect(rid, key, g)
		if tex >= 0 and uv.size.x > 0:
			var page: Image = ts.font_get_texture_image(rid, key, tex)
			var off := ts.font_get_glyph_offset(rid, key, g)
			for j in int(uv.size.y):
				for i in int(uv.size.x):
					var a: float = page.get_pixel(int(uv.position.x) + i, int(uv.position.y) + j).a
					var p := Vector2i(int(pen + off.x) + i, int(base + off.y) + j)
					if a > 0.02 and p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height():
						img.set_pixelv(p, img.get_pixelv(p).lerp(col, a))
		pen += ts.font_get_glyph_advance(rid, size, g).x

func legend_items() -> Array:
	var items := []
	for k in 9:
		items.append([REGION_LABEL[k], REGION_COL[k]])
	items.append_array([["Río, lago", WATER], ["Mar poco hondo", SEA_DEPTH[1]], ["Mar medio", SEA_DEPTH[2]]])
	return items

func legend(img: Image, x: int, y: int) -> void:
	var items := legend_items()
	for k in items.size():
		var px := x + (k % 4) * 190
		var py := y + (k / 4) * 28
		rect(img, Rect2i(px, py, 20, 20), items[k][1])
		frame(img, Rect2i(px, py, 20, 20), INK)
		text(img, px + 28, py, items[k][0], 16)
	text(img, x, y + 90, "Más claro = más alto. Línea oscura (en las zonas pequeñas) = escalón de 1 m o más.", 15)

func paste(img: Image, src: Image, x: int, y: int) -> void:
	img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i(x, y))
	frame(img, Rect2i(x - 3, y - 3, src.get_width() + 6, src.get_height() + 6), INK, 3)

# ---------------------------------------------------------------- láminas

func world_map() -> Image:
	var img := Image.create_empty(1600, 1100, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	var km := wg.radius / 1000.0
	text(img, 24, 10, "Paradice: mapa del mundo (semilla %d)" % wg.seed_value, 30)
	text(img, 24, 50, "Disco de %.1f km de radio, generador v2. Cada punto = una muestra cada %d m (ríos y lagos casi no se ven a esta escala)." % [km, int(wg.radius * 2.0 / 870.0)], 15)
	var n := 870
	var m := wg.radius * 2.0 / n
	var disc := terrain(0, 0, m, n, false, false, true)
	var c := Vector2(n, n) * 0.5
	circle(disc, c, wg.d0 / m, Color("c0261c"), 2)
	circle(disc, c, wg.radius / m - 1.0, INK, 3)
	circle(disc, c, 5, Color.WHITE, 4)
	paste(img, disc, 24, 80)
	rect(img, Rect2i(24 + 446, 80 + 423, 100, 26), PAPER)
	text(img, 24 + 452, 80 + 425, "Inicio (0, 0)", 16, INK)
	text(img, 24, 960, "Anillo rojo: empieza la montaña (%.1f km). Línea negra: radio (%.1f km). Banda de %.0f km." % [wg.d0 / 1000.0, km, wg.band / 1000.0], 16)
	legend(img, 24, 986)

	var x := 980
	text(img, x, 80, "Región de 20 x 20 km alrededor del inicio", 18)
	var reg := terrain(0, 0, 20000.0 / 280.0, 280, false, false)
	frame(reg, Rect2i(140 - 4, 140 - 4, 8, 8), Color("c0261c"), 2)
	paste(img, reg, x, 110)
	text(img, x + 292, 250, "rojo: zona", 14)
	text(img, x + 292, 268, "de 512 m (inicio)", 14)

	text(img, x, 408, "Borde del mundo: 192 x 192 m (hacia el este)", 18)
	var edge := terrain(wg.d0 + 40.0, 0, 192.0 / 280.0, 280, true, false)
	paste(img, edge, x, 438)
	var notes := ["Repisas cada ~7 m:", "suben 5, 6, 7, 8, 9 m.", "El primer escalón", "no se puede trepar.", "Coníferas y rocas", "solo abajo."]
	for k in notes.size():
		text(img, x + 292, 450 + k * 20, notes[k], 14)

	text(img, x, 736, "Rejilla de chunks: 128 x 128 m (8 x 8 chunks de 16 m)", 18)
	var g := terrain(64, 64, 0.5, 256, true, true)
	for k in range(0, 9):
		rect(g, Rect2i(mini(k * 32, 255), 0, 1, 256), Color(0, 0, 0, 1))
		rect(g, Rect2i(0, mini(k * 32, 255), 256, 1), Color(0, 0, 0, 1))
	paste(img, g, x, 766)
	for k in 8:
		text(img, x + k * 32 + 9, 1026, str(k), 13)
		text(img, x + 262, 766 + k * 32 + 7, str(k), 13)
	text(img, x, 1050, "1 chunk = 16 x 16 casillas de 1 m. Se generan al acercarse.", 15)
	return img

func zone_map(cx: int, cz: int) -> Image:
	var img := Image.create_empty(1400, 1120, false, Image.FORMAT_RGBA8)
	img.fill(PAPER)
	text(img, 24, 10, "Zona de 512 x 512 m con terrazas (semilla %d, centro %d, %d)" % [wg.seed_value, cx, cz], 26)
	var n := 1024
	var z := terrain(cx, cz, 0.5, n, true, true)
	# árboles, rocas y rampas
	for tz in range(cz - 256, cz + 256):
		for tx in range(cx - 256, cx + 256):
			var p := Vector2i((tx - cx + 256) * 2, (tz - cz + 256) * 2)
			var lv := wg.level(tx, tz)
			if lv < 1000 and wg.ramp_at(tx, tz, lv) != WorldGen.NONE_RAMP:
				rect(z, Rect2i(p, Vector2i(2, 2)), Color("ffe27a"))
				continue
			var pr := wg.prop_at(tx, tz)
			if pr.is_empty():
				continue
			if pr["kind"] == "tree":
				rect(z, Rect2i(p - Vector2i(1, 1), Vector2i(3, 3)).intersection(Rect2i(0, 0, n, n)), Color("1f4a26"))
			elif pr["kind"] == "rock" or pr["kind"] == "ore":
				rect(z, Rect2i(p, Vector2i(2, 2)), Color("5a5560") if pr["kind"] == "rock" else Color("d0621f"))
	for k in range(0, n + 1, 128):   # cada 64 m
		for j in range(0, n, 6):
			rect(z, Rect2i(mini(k, n - 1), j, 1, 2), Color(0, 0, 0, 0.6))
			rect(z, Rect2i(j, mini(k, n - 1), 2, 1), Color(0, 0, 0, 0.6))
		text(img, 24 + k - 14, 1076, "%d" % (cx - 256 + k / 2), 13)
	circle(z, Vector2((-cx + 256) * 2, (-cz + 256) * 2), 16.0 * 2, Color.WHITE, 2)
	paste(img, z, 24, 48)

	var x := 1068
	text(img, x, 48, "Leyenda", 22)
	var items := legend_items()
	items.append_array([["Camino", PATH], ["Rampa (sube 1 m)", Color("ffe27a")], ["Árbol", Color("1f4a26")], ["Roca / piedra", Color("5a5560")], ["Mineral", Color("d0621f")]])
	for k in items.size():
		rect(img, Rect2i(x, 90 + k * 28, 20, 20), items[k][1])
		frame(img, Rect2i(x, 90 + k * 28, 20, 20), INK)
		text(img, x + 30, 90 + k * 28, items[k][0], 16)
	var notes := ["Círculo blanco: zona de", "inicio (radio 16 m, plana", "a nivel 1). Alrededor:", "bosque, laguna y pedregal.", "", "Línea oscura: cambio de", "nivel (terraza).", "",
		"Líneas de puntos: cada", "64 m (4 chunks).", "", "Norte (-Z) arriba.", "", "1 m = 2 px"]
	for k in notes.size():
		text(img, x, 600 + k * 22, notes[k], 15)
	return img

# ---------------------------------------------------------------- mundo v3

const SITE_MARK := {WorldMacro.K_CAPITAL: [Color.WHITE, 7], WorldMacro.K_CITY: [Color("202020"), 5], WorldMacro.K_LAIR: [Color("e0201a"), 7]}

func dot(img: Image, p: Vector2, side: int, col: Color) -> void:
	var r := Rect2i(Vector2i(p) - Vector2i(side, side) / 2, Vector2i(side, side))
	img.fill_rect(r.grow(1), INK)
	img.fill_rect(r, col)

## Disco entero, n píxeles de lado.
func disc_v3(w: WorldGen3, n: int) -> Image:
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var m := w.radius * 2.0 / n
	for j in n:
		for i in n:
			var x := w.center.x + (i + 0.5 - n * 0.5) * m
			var z := w.center.y + (j + 0.5 - n * 0.5) * m
			var rx := x - w.center.x
			var rz := z - w.center.y
			img.set_pixel(i, j, PAPER if rx * rx + rz * rz > w.radius * w.radius else w.map_color(x, z))
	var at := func(p: Vector2) -> Vector2:
		return (p - Vector2(w.center)) / m + Vector2(n, n) * 0.5
	circle(img, Vector2(n, n) * 0.5, w.d0 / m, Color("c0261c"), 1)
	for s in w.macro.fixed:
		if SITE_MARK.has(s["kind"]):
			dot(img, at.call(s["pos"]), SITE_MARK[s["kind"]][1], SITE_MARK[s["kind"]][0])
	var st: Vector2 = at.call(Vector2.ZERO)
	circle(img, st, 9.0, Color("ffe000"), 3)
	for k in 8:
		var info: Dictionary = w.kingdom(k)
		var p: Vector2 = at.call(info["pos"])
		var label := "%d %s%s" % [k, info["resource"], " (inicio)" if info["start"] else ""]
		text(img, int(p.x) - label.length() * 3, int(p.y) + 8, label, 13, Color.BLACK)
	return img

## Inicio de verdad (casillas): `m` metros por píxel.
func start_v3(w: WorldGen3, m: float, n: int, props: bool) -> Image:
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var lv := PackedInt32Array()
	lv.resize(n * n)
	for j in n:
		for i in n:
			var tx := floori((i + 0.5 - n * 0.5) * m)
			var tz := floori((j + 0.5 - n * 0.5) * m)
			var s := w.sample2(tx, tz)
			lv[i + j * n] = s.x
			var c: Color
			if s.y == WorldGen.W_SEA:
				c = SEA_DEPTH[mini(s.z, 3)]
			elif s.y != WorldGen.W_NONE:
				c = WATER
			else:
				c = WorldGen3.MAP3[s.w]
				c = c.darkened(maxf(0.0, 0.22 - s.x * 0.05)).lightened(clampf((s.x - 5) / 22.0, 0.0, 0.45))
				if props and not w.prop_at(tx, tz).is_empty() and w.prop_at(tx, tz)["kind"] in ["tree", "rock", "ore"]:
					c = c.darkened(0.45)
			img.set_pixel(i, j, c)
	if m <= 4.0:
		for j in range(1, n):
			for i in range(1, n):
				if lv[i + j * n] != lv[i - 1 + j * n] or lv[i + j * n] != lv[i + (j - 1) * n]:
					img.set_pixel(i, j, img.get_pixel(i, j).darkened(0.3))
	for s in w.sites_near(0, 0, m * n):
		if s["plane"] == 0 and s["kind"] != WorldMacro.K_MAST:
			var p: Vector2 = s["pos"] / m + Vector2(n, n) * 0.5
			var r: float = maxf(3.0, s["radius"] / m)
			if p.x > r and p.y > r and p.x < n - r and p.y < n - r:
				circle(img, p, r, Color("c0261c") if s["kind"] != WorldMacro.K_MINER else Color.WHITE, 2)
	circle(img, Vector2(n, n) * 0.5, 4.0, Color("ffe000"), 3)
	return img

func maps_v3(out: String, count: int, first: int) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var pack := PackDB.get_instance()
	var cols := 5
	var thumb := 500
	var sheet := Image.create_empty(cols * thumb, ceili(float(count) / cols) * thumb, false, Image.FORMAT_RGBA8)
	var starts := Image.create_empty(cols * thumb, ceili(float(count) / cols) * thumb, false, Image.FORMAT_RGBA8)
	for k in count:
		var w := WorldGen3.new()
		w.setup(first + k, WorldMacro.RADIUS, pack)
		var disc := disc_v3(w, thumb)
		text(disc, 8, 4, "semilla %d" % (first + k), 18)
		disc.save_png(out.path_join("mundo_%03d.png" % (first + k)))
		sheet.blit_rect(disc, Rect2i(0, 0, thumb, thumb), Vector2i(k % cols, k / cols) * thumb)
		var near := start_v3(w, 12.0, thumb, false)       # 6 x 6 km
		text(near, 8, 4, "inicio %d (6 km)" % (first + k), 16)
		near.save_png(out.path_join("inicio_%03d.png" % (first + k)))
		starts.blit_rect(near, Rect2i(0, 0, thumb, thumb), Vector2i(k % cols, k / cols) * thumb)
		if k < 3:
			start_v3(w, 1.0, 1000, true).save_png(out.path_join("comarca_%03d.png" % (first + k)))
		print("semilla ", first + k)
	sheet.save_png(out.path_join("hoja_mundos.png"))
	starts.save_png(out.path_join("hoja_inicios.png"))
