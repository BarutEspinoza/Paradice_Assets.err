# © 2026 Byleem Codex.
class_name Ground
extends RefCounted
## Suelo orgánico: compone por chunk, en una sola textura, las capas de rejilla dual del pack (biomes[].organic)
## y los detalles sueltos. Todo depende solo de la semilla y de las coordenadas del mundo: todos los pares ven lo mismo.
## Tras load() no tiene estado mutable: compose() se puede llamar desde hilos de trabajo.

const ROLE_OF_KIND := ["floor", "floor_alt", "path", "water"]
## prioridad entre biomas (de abajo arriba); el agua siempre queda debajo de toda la tierra
const BIOME_ORDER := ["playa", "bosque", "nieve"]
## desfases de las 4 celdas de un vértice (bits 1, 2, 4, 8) y la esquina [nw,ne,sw,se] de cada una que toca el vértice
const CORNERS := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]
const CORNER_AT := [3, 2, 1, 0]
const WATER_RANK := 0

var ok := false
var tp: int = 24
var period: int = 8
var layers: Array = [null]      # rango global -> {bi, role, base: Image, atlas: Image}
var rank_of: Array = []         # [indice de bioma][tipo de casilla] -> rango
var water: Array = []           # indice de bioma -> {frames: Array, fps, shore: Image} o null
var rules: Array = []           # indice de bioma -> [reglas de detalle]
var earth: Array = []           # indice de bioma -> textura de las caras de desnivel

func _img(rel: String) -> Image:
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(PackDB.PACK_DIR + rel)) != OK:
		push_error("No se pudo cargar " + rel)
		return null
	img.convert(Image.FORMAT_RGBA8)
	return img

func load_pack(pack: PackDB) -> void:
	var ids: Array = pack.biome_ids
	for bi in ids.size():
		var o: Dictionary = pack.biomes[ids[bi]].get("organic", {})
		if o.is_empty():
			return          # pack sin transiciones orgánicas: se usa el suelo por casillas
		tp = int(o["tile_px"])
		period = int(o["periodo"])
		rank_of.append([0, 0, 0, 0])
		water.append(null)
		rules.append([])
		earth.append(null)
		for r in o.get("detalles", []):
			var rule: Dictionary = r.duplicate()
			rule["img"] = _img(r["atlas"])
			rules[bi].append(rule)
	var order: Array = []
	for name in BIOME_ORDER:
		if ids.has(name):
			order.append(ids.find(name))
	for bi in ids.size():
		if not order.has(bi):
			order.append(bi)
	for bi in order:
		var o: Dictionary = pack.biomes[ids[bi]]["organic"]
		var by_role := {}
		for l in o["capas"]:
			var base := _img(l["superbloque"])
			if l["rol"] == "water":
				var shore: Image = _img(o["orilla"]) if o.has("orilla") else null
				water[bi] = {"base": base, "frames": int(l.get("frames", 1)), "shore": shore}
				by_role["water"] = WATER_RANK
				continue
			by_role[l["rol"]] = layers.size()
			if l["rol"] == "floor_alt":
				earth[bi] = base
			layers.append({"bi": bi, "role": l["rol"], "base": base, "atlas": _img(l["atlas"]) if l.has("atlas") else null})
		for k in ROLE_OF_KIND.size():
			rank_of[bi][k] = by_role.get(ROLE_OF_KIND[k], by_role.get("floor", 1))
	for bi in ids.size():
		if earth[bi] == null:
			earth[bi] = layers[rank_of[bi][0]]["base"]
	ok = true

## Fase del patrón periódico de variantes, sacada de la semilla.
func phase(wg: WorldGen) -> Vector2i:
	return Vector2i(wg.hsh(0, 0, 31) % period, wg.hsh(0, 0, 32) % period)

## Devuelve {"img": Image (CS*tp de lado, transparente donde se ve el agua), "wet": PackedByteArray por casilla, "decals": n}.
func compose(wg: WorldGen, data: Dictionary) -> Dictionary:
	var CS := WorldGen.CS
	var W := WorldGen.W
	var PAD := WorldGen.PAD
	var half := tp / 2
	var img := Image.create_empty(CS * tp, CS * tp, false, Image.FORMAT_RGBA8)
	var wet := PackedByteArray()
	wet.resize(CS * CS)
	var ph := phase(wg)
	var ox: int = data["cx"] * CS
	var oz: int = data["cz"] * CS
	var rank := PackedByteArray()
	rank.resize(W * W)
	for k in W * W:
		rank[k] = rank_of[data["bio"][k]][data["kind"][k]]
	for j in CS:
		for i in CS:
			var me := (i + PAD) + (j + PAD) * W
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var n := me + dx + dz * W
					if data["wt"][n] == 1 and data["lv"][me] == 0:
						wet[i + j * CS] = 1
			for q in 4:
				var qx := q & 1
				var qy := q >> 1
				var vx := i + qx
				var vz := j + qy
				var keys := [0, 0, 0, 0]
				var cells := [0, 0, 0, 0]
				for c in 4:
					var n2: int = (vx + CORNERS[c].x + PAD) + (vz + CORNERS[c].y + PAD) * W
					keys[c] = rank[n2]
					cells[c] = n2
				var low: int = mini(keys[0], mini(keys[1], mini(keys[2], keys[3])))
				var dst := Vector2i(i * tp + qx * half, j * tp + qy * half)
				var src := Vector2i((1 - qx) * half, (1 - qy) * half)
				var wx := posmod(ox + vx + ph.x, period)
				var wz := posmod(oz + vz + ph.y, period)
				var row := wz * period + wx
				if low == WATER_RANK:
					var land := 0
					var wbi := -1
					for c in 4:
						if keys[c] != WATER_RANK:
							land |= 1 << c
						elif wbi < 0:
							wbi = data["bio"][cells[c]]
					if land > 0 and land < 15 and water[wbi] != null and water[wbi]["shore"] != null:
						img.blend_rect(water[wbi]["shore"], Rect2i(land * tp + src.x, row * tp + src.y, half, half), dst)
				else:
					var bx := posmod(ox + i + ph.x, period) * tp + qx * half
					var bz := posmod(oz + j + ph.y, period) * tp + qy * half
					img.blit_rect(layers[low]["base"], Rect2i(bx, bz, half, half), dst)
				var seen := low
				while true:
					var nxt := 255
					for c in 4:
						if keys[c] > seen:
							nxt = mini(nxt, keys[c])
					if nxt == 255:
						break
					seen = nxt
					var mask := 0
					for c in 4:
						if keys[c] >= nxt:
							mask |= 1 << c
					var atlas: Image = layers[nxt]["atlas"]
					if atlas != null:
						img.blend_rect(atlas, Rect2i(mask * tp + src.x, row * tp + src.y, half, half), dst)
	_snow_relief(wg, data, img)
	var liq := _ice_edge(wg, data, img, wet)
	var decals := _scatter(wg, data, img, rank)
	return {"img": img, "wet": wet, "liq": liq, "liq_bi": maxi(wg.biome_ids.find("bosque"), 0), "decals": decals}

## Relieve de la nieve: ventisqueros suaves (sombra azulada abajo, filo claro arriba) para que no sea un plano.
func _snow_relief(wg: WorldGen, data: Dictionary, img: Image) -> void:
	var nb := -1
	for bi in data["bio"]:
		if wg.biome_ids[bi] == "nieve":
			nb = bi
			break
	if nb < 0:
		return
	var h := tp / 2
	var shade := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	shade.fill(Color(0.36, 0.5, 0.74, 0.16))
	var deep := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	deep.fill(Color(0.3, 0.42, 0.68, 0.3))
	var light := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	light.fill(Color(1, 1, 1, 0.55))
	var patch := Image.create_empty(2, 2, false, Image.FORMAT_RGBA8)
	patch.fill(Color(0.42, 0.56, 0.86, 0.17))
	var n := WorldGen.CS * tp / 2
	for j in n:
		for i in n:
			var k := (i / h + WorldGen.PAD) + (j / h + WorldGen.PAD) * WorldGen.W
			if data["bio"][k] != nb or data["wt"][k] == 1 or data["kind"][k] == WorldGen.K_PATH:
				continue
			var x: float = data["cx"] * WorldGen.CS + float(i) / h
			var z: float = data["cz"] * WorldGen.CS + float(j) / h
			# manchas cortas y alargadas (ventisqueros), con borde difuminado a cuadros
			var v := wg.n_w.get_noise_2d(x * 9.0 + 900.0, z * 20.0)
			var t: Image = null
			if v > 0.5:
				t = light if v < 0.56 else null
			elif v < -0.55:
				t = deep
			elif v < -0.32 and (v < -0.4 or (i + j) % 2 == 0):
				t = shade
			if t != null:
				img.blend_rect(t, Rect2i(0, 0, 2, 2), Vector2i(i * 2, j * 2))
			# manchas amplias de sombra azul y, muy de vez en cuando, un destello
			var w := wg.n_w.get_noise_2d(x * 2.6 - 300.0, z * 3.4 + 120.0)
			if w < -0.28 or (w < -0.2 and (i + j) % 2 == 0):
				img.blend_rect(patch, Rect2i(0, 0, 2, 2), Vector2i(i * 2, j * 2))
			var hh := wg.hsh(int(data["cx"]) * n + i, int(data["cz"]) * n + j, 57)
			if hh % 431 == 0:
				var px := Vector2i(i * 2, j * 2)
				img.set_pixelv(px, Color.WHITE)
				for off in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = px + off
					if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height():
						img.set_pixelv(q, Color(0.62, 0.76, 0.95) if hh % 3 > 0 else Color.WHITE)

## Frontera entre el hielo y el agua abierta: borde irregular con filo blanco y témpanos agrietados.
## Devuelve qué casillas mojadas llevan agua líquida debajo (el hielo se pinta entonces en la textura del chunk).
func _ice_edge(wg: WorldGen, data: Dictionary, img: Image, wet: PackedByteArray) -> PackedByteArray:
	var CS := WorldGen.CS
	var liq := PackedByteArray()
	liq.resize(CS * CS)
	var nb := wg.biome_ids.find("nieve")
	if nb < 0 or water[nb] == null:
		return liq
	var ice: Image = water[nb]["base"]
	var ph := phase(wg)
	var iw := ice.get_width()
	for j in CS:
		for i in CS:
			if wet[i + j * CS] == 0:
				continue
			var tx: int = data["cx"] * CS + i
			var tz: int = data["cz"] * CS + j
			var cx := tx + 0.5
			var cz := tz + 0.5
			var gx := (wg.n_t.get_noise_2d(cx + 2.0, cz) - wg.n_t.get_noise_2d(cx - 2.0, cz)) / 4.0
			var gz := (wg.n_t.get_noise_2d(cx, cz + 2.0) - wg.n_t.get_noise_2d(cx, cz - 2.0)) / 4.0
			var g := maxf(Vector2(gx, gz).length(), 0.0015)
			var t0 := wg.n_t.get_noise_2d(cx, cz)
			if absf((-0.2 - t0) / g) > 6.0:
				continue
			liq[i + j * CS] = 1
			for py in range(0, tp, 2):
				for px in range(0, tp, 2):
					if img.get_pixel(i * tp + px, j * tp + py).a > 0.6:
						continue
					var x := tx + (px + 1.0) / tp
					var z := tz + (py + 1.0) / tp
					# distancia con signo a la frontera (casillas, + hacia la nieve), con orilla irregular
					var s := (-0.2 - (t0 + gx * (x - cx) + gz * (z - cz))) / g
					s += wg.n_w.get_noise_2d(x * 13.0, z * 13.0) * 1.6 + wg.n_w.get_noise_2d(x * 41.0 + 7.0, z * 41.0) * 0.5
					var solid := s > 0.3
					var edge := solid and s < 0.55
					if not solid and s > -2.8:
						# témpanos: celdas irregulares; cuanto más lejos, menos y más pequeños
						var f := _floe(wg, x + wg.n_w.get_noise_2d(x * 30.0, z * 30.0) * 0.18, z + wg.n_w.get_noise_2d(z * 30.0, x * 30.0) * 0.18)
						if f.y < 0.62 + s * 0.22 and f.x > 0.09:
							solid = true
							edge = f.x < 0.19
					var c: Color
					if solid:
						c = Color(0.95, 0.98, 1.0) if edge else ice.get_pixel(posmod((tx + ph.x) * tp + px, iw), posmod((tz + ph.y) * tp + py, iw))
					elif s > -2.8 and _floe(wg, x, z - 0.17).x > 0.12 and _floe(wg, x, z - 0.17).y < 0.62 + s * 0.22:
						c = Color(0.08, 0.2, 0.45, 0.55)   # sombra del canto del témpano sobre el agua
					else:
						continue
					img.fill_rect(Rect2i(i * tp + px, j * tp + py, 2, 2), c)
	return liq

## Celda irregular de 1 m: x = distancia a la grieta vecina, y = azar de la celda.
func _floe(wg: WorldGen, x: float, z: float) -> Vector2:
	var ix := floori(x)
	var iz := floori(z)
	var f1 := 9.0
	var f2 := 9.0
	var id := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var h := wg.hsh(ix + dx, iz + dz, 61)
			var p := Vector2(ix + dx + 0.15 + float(h % 100) / 140.0, iz + dz + 0.15 + float((h >> 8) % 100) / 140.0)
			var d := p.distance_to(Vector2(x, z))
			if d < f1:
				f2 = f1
				f1 = d
				id = h
			elif d < f2:
				f2 = d
	return Vector2(f2 - f1, float((id >> 16) % 1000) / 1000.0)

## Casilla local (puede estar en el borde extra) donde puede pisar un detalle de la regla.
func _fits(data: Dictionary, i: int, j: int, bi: int, on: Array, lv: int) -> bool:
	if i < 0 or j < 0 or i >= WorldGen.CS or j >= WorldGen.CS:
		return false
	var k := (i + WorldGen.PAD) + (j + WorldGen.PAD) * WorldGen.W
	return data["bio"][k] == bi and data["wt"][k] == 0 and data["rp"][k] == WorldGen.NONE_RAMP and data["lv"][k] == lv and on.has(ROLE_OF_KIND[data["kind"][k]])

## ¿Hay algo del tipo 'near' a menos de 'reach' casillas del punto p (coordenadas locales en casillas)?
func _near(data: Dictionary, rank: PackedByteArray, what: String, p: Vector2, reach: float, i: int, j: int) -> bool:
	if what == "stump" or what == "rock":
		for a in data["anchors"]:
			if (a[1] == "tree") == (what == "stump") and p.distance_to(a[0]) <= reach:
				return true
		return false
	var W := WorldGen.W
	var PAD := WorldGen.PAD
	var me := (i + PAD) + (j + PAD) * W
	var r := int(ceil(reach))
	for tj in range(maxi(j - r, -PAD), mini(j + r, WorldGen.CS + PAD - 1) + 1):
		for ti in range(maxi(i - r, -PAD), mini(i + r, WorldGen.CS + PAD - 1) + 1):
			var k := (ti + PAD) + (tj + PAD) * W
			var hit := false
			match what:
				"edge": hit = rank[k] != rank[me]
				"water": hit = data["wt"][k] == 1
				"wall": hit = data["lv"][k] != data["lv"][me]
			if hit and p.distance_to(Vector2(clampf(p.x, ti, ti + 1), clampf(p.y, tj, tj + 1))) <= reach:
				return true
	return false

func _scatter(wg: WorldGen, data: Dictionary, img: Image, rank: PackedByteArray) -> int:
	var CS := WorldGen.CS
	var side := CS * tp
	const G := 4                    # celda de la rejilla de ocupación, en px
	var gw := side / G
	var used := PackedByteArray()
	used.resize(gw * gw)
	# los props reservan su pie
	for a in data["anchors"]:
		var c: Vector2 = a[0] * tp
		for y in range(maxi(int(c.y - 8) / G, 0), mini(int(c.y + 8) / G + 1, gw)):
			for x in range(maxi(int(c.x - 8) / G, 0), mini(int(c.x + 8) / G + 1, gw)):
				used[x + y * gw] = 1
	var rng := RandomNumberGenerator.new()
	var placed := 0
	for bi in rules.size():
		if not data["bio"].has(bi):
			continue
		for ri in rules[bi].size():
			var r: Dictionary = rules[bi][ri]
			var cw := int(r["celda_w"])
			var ch := int(r["celda_h"])
			var on: Array = r["sobre"]
			var dens := float(r["densidad"])
			var boost := float(r.get("impulso", 1.0))
			var cluster := float(r["agrupacion"])
			var reach := float(r["radio"])
			var what: String = r["cerca"]
			var only: bool = r.get("solo_cerca", false)
			for j in CS:
				for i in CS:
					var k := (i + WorldGen.PAD) + (j + WorldGen.PAD) * WorldGen.W
					var lv: int = data["lv"][k]
					if lv >= 1000 or not _fits(data, i, j, bi, on, lv):
						continue
					var tx: int = data["cx"] * CS + i
					var tz: int = data["cz"] * CS + j
					rng.seed = wg.hsh(tx, tz, 1000 + ri + 64 * bi)
					var patch := clampf((wg.n_sc.get_noise_2d(tx + ri * 41, tz - ri * 23) * 0.5 + 0.5 - 0.38) * 3.0, 0.0, 1.0)
					var d := dens * ((1.0 - cluster) + cluster * patch * 2.6)
					var tries := int(ceil(d * maxf(1.0, boost))) + 1
					for t in tries:
						var p := Vector2(i + rng.randf(), j + rng.randf())
						var roll := rng.randf()
						var variant := rng.randi() % int(r["variantes"])
						if roll >= d * maxf(1.0, boost) / tries:
							continue
						var close := what != "" and _near(data, rank, what, p, reach, i, j)
						if only and not close:
							continue
						if not close and roll >= d / tries:
							continue
						var x0 := clampi(int(p.x * tp) - cw / 2, 0, side - cw)
						var y0 := clampi(int(p.y * tp) - ch / 2, 0, side - ch)
						if not (_fits(data, x0 / tp, y0 / tp, bi, on, lv) and _fits(data, (x0 + cw - 1) / tp, y0 / tp, bi, on, lv)
								and _fits(data, x0 / tp, (y0 + ch - 1) / tp, bi, on, lv) and _fits(data, (x0 + cw - 1) / tp, (y0 + ch - 1) / tp, bi, on, lv)):
							continue
						var mid := (x0 + cw / 2) / G + ((y0 + ch / 2) / G) * gw
						if used[mid] == 1:
							continue
						img.blend_rect(r["img"], Rect2i(variant * cw, 0, cw, ch), Vector2i(x0, y0))
						for y in range((y0 + ch / 4) / G, (y0 + ch * 3 / 4) / G + 1):
							for x in range((x0 + cw / 4) / G, (x0 + cw * 3 / 4) / G + 1):
								used[mini(x, gw - 1) + mini(y, gw - 1) * gw] = 1
						placed += 1
	return placed
