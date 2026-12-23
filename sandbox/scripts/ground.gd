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

static func corner_h(data: Dictionary, k: int, corner: int) -> float:
	return WorldGen.corners(data["lv"][k], data["rp"][k])[corner]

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
				var mine_h := corner_h(data, me, qx + 2 * qy)
				var keys := [0, 0, 0, 0]
				var cells := [0, 0, 0, 0]
				for c in 4:
					var n2: int = (vx + CORNERS[c].x + PAD) + (vz + CORNERS[c].y + PAD) * W
					# a través de un desnivel no se mezcla: la celda cuenta como la propia
					if not is_equal_approx(corner_h(data, n2, CORNER_AT[c]), mine_h):
						n2 = me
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
	_rims(wg, data, img)
	var decals := _scatter(wg, data, img, rank)
	return {"img": img, "wet": wet, "decals": decals}

## Contorno irregular en los lados de una casilla que caen a otra más baja (el lado de delante lo cubre la cara).
func _rims(wg: WorldGen, data: Dictionary, img: Image) -> void:
	var W := WorldGen.W
	var shade := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	shade.fill(Color(0.07, 0.05, 0.12, 0.5))
	for j in WorldGen.CS:
		for i in WorldGen.CS:
			var k := (i + WorldGen.PAD) + (j + WorldGen.PAD) * W
			if data["wt"][k] == 1 or data["rp"][k] != WorldGen.NONE_RAMP:
				continue
			for side in 3:    # +x, -x, -z
				var n: int = k + [1, -1, -W][side]
				if data["lv"][n] >= data["lv"][k]:
					continue
				var tx: int = data["cx"] * WorldGen.CS + i
				var tz: int = data["cz"] * WorldGen.CS + j
				for a in tp:
					var depth := 1 + wg.hsh(tx * tp + (a / 2 if side == 2 else side), tz * tp + (a / 2 if side < 2 else 0), 51) % 3
					for b in depth:
						var p := Vector2i(tp - 1 - b, a) if side == 0 else (Vector2i(b, a) if side == 1 else Vector2i(a, b))
						img.blend_rect(shade, Rect2i(0, 0, 1, 1), Vector2i(i * tp, j * tp) + p)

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
