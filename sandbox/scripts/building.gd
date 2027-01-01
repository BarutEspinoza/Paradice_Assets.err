# © 2026 Byleem Codex.
class_name Building
extends Node3D
## Construcción por bloques (rejilla de 1 m). Los bloques viven en los diffs de cada chunk (diffs[cc]["blk"]),
## el servidor valida y difunde los cambios, y este nodo da colisiones, suelos pisables, detección de «hogar»
## y el dibujo (mallas por chunk; ver building_mesh.gd).
## Clave de bloque: Vector3i(x, capa, z). Capa -1 = suelo; 0..MAX_H = bloques apilados de 1 m.

const MAX_H := 5                 # capas 0..5: muros de 3 y dos hileras de tejado encima
const DOOR_H := 3                # la puerta ocupa los 3 niveles de un muro
const FLOOR_H := -1
const BASE_LIFT := 0.13          # por encima de la ondulación del terreno (±0.12 m)
const REACH := 9.0               # alcance máximo de colocar/quitar (m)
const THICK := 0.25              # medio grosor de muros (0,5 m, como el arte de bloques)
const BODY := 1.7                # alto del cuerpo para colisiones con bloques
const MAX_ROOM := 80             # casillas interiores máximas de un hogar
const SITE_WHY := "Aquí hay restos de otro tiempo: no se puede construir"

const PIECES := ["suelo", "muro", "murete", "puerta", "ventana", "tejado", "tejado_inclinado", "escalera", "poste", "cerca"]
const PIECE_NAMES := {"suelo": "Suelo", "muro": "Muro", "murete": "Murete", "puerta": "Puerta", "ventana": "Ventana",
	"tejado": "Tejado plano", "tejado_inclinado": "Tejado inclinado", "escalera": "Escalera", "poste": "Poste", "cerca": "Cerca"}
## Defensas (etapa 6): no tienen variantes de material. Cada bloque guarda su pieza base en "p" (así puertas,
## caminos, vista y hogar las entienden sin saber nada más) y la defensa en "d"; "h" = niveles que ocupa.
const DEFENSES := ["empalizada", "muro_adarve", "porton", "porton_reforzado", "campanario", "torre_piedra",
	"foso", "estacas", "trampa_lazo", "cepo"]
const DEF := {"empalizada": {"p": "muro", "m": "madera", "h": 2, "n": "Empalizada"},
	"muro_adarve": {"p": "muro", "m": "piedra", "h": 2, "n": "Muro con adarve"},
	"porton": {"p": "puerta", "m": "madera", "h": 3, "n": "Portón"},
	"porton_reforzado": {"p": "puerta", "m": "madera", "h": 3, "n": "Portón reforzado"},
	"campanario": {"p": "poste", "m": "madera", "h": 3, "n": "Campanario"},
	"torre_piedra": {"p": "muro", "m": "piedra", "h": 4, "n": "Torre de piedra"},
	"foso": {"p": "foso", "m": "adobe", "h": 1, "n": "Foso"},
	"estacas": {"p": "estacas", "m": "madera", "h": 1, "n": "Estacas"},
	"trampa_lazo": {"p": "trampa", "m": "madera", "h": 1, "n": "Trampa de lazo"},
	"cepo": {"p": "trampa", "m": "madera", "h": 1, "n": "Cepo"}}
const ALL_PIECES := PIECES + DEFENSES
const NEEDS_BELFRY := "La torre de piedra se levanta sobre un campanario"
const MATERIALS := ["madera", "piedra", "ladrillo", "adobe"]
const MATERIAL_NAMES := {"madera": "Madera", "piedra": "Piedra", "ladrillo": "Ladrillo", "adobe": "Adobe"}
const ENCLOSING := ["muro", "ventana", "puerta"]
const ROOFS := ["tejado", "tejado_inclinado"]
const DIR4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]   # bits 1, 2, 4, 8
const ROT_DIR := [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]

var world: World
var homes: Dictionary = {}       # servidor: nombre -> Vector3i (casilla interior del hogar)
var my_home: Variant = null      # copia local del hogar propio
var faded: Dictionary = {}       # clave -> alfa (interiores y obstrucción de la cámara)
var _nodes: Dictionary = {}      # cc -> Node3D con las mallas/sprites de ese chunk
var _dirty: Dictionary = {}
var _levels: Dictionary = {}
var stamps := SiteStamps.new()  # bloques base de los sitios (no se guardan)
var _merged: Dictionary = {}     # cc -> base + cambios, solo bloques que existen
var _sheets: Variant = null      # arte de bloques del pack (id -> hoja); null = sin cargar
var _view := -1                  # cuarto de giro de la cámara para el arte (0..3), -1 = en diagonal
var _view_t := 0.0

func clear() -> void:
	for cc in _nodes:
		if is_instance_valid(_nodes[cc]):
			_nodes[cc].queue_free()
	_nodes.clear()
	_dirty.clear()
	_levels.clear()
	_merged.clear()
	stamps.setup(null)
	faded.clear()
	if world != null and world.defense != null:
		world.defense.invalidate()
	my_home = null

# ------------------------------------------------------------------ datos
func _blk(t: Vector2i, create: bool = false) -> Variant:
	var d: Variant = world._d(world.chunk_of(t), create)
	if d == null:
		return null
	if not d.has("blk"):          # partidas anteriores a la construcción
		if not create:
			return null
		d["blk"] = {}
	return d["blk"]

## Bloques que hay en un chunk: los base del sitio más los cambios guardados ({} = base quitado). Solo lectura.
func chunk_blocks(cc: Vector2i) -> Dictionary:
	var m: Variant = _merged.get(cc)
	if m != null:
		return m
	var base := site_stamps().blocks(cc)
	var d: Variant = world._d(cc)
	var own: Dictionary = {} if d == null else d.get("blk", {})
	if base.is_empty() and own.is_empty():
		return base
	var res := own
	if not base.is_empty() or own.values().has({}):
		res = base.duplicate()
		for k in own:
			if own[k].is_empty():
				res.erase(k)
			else:
				res[k] = own[k]
	_merged[cc] = res
	return res

func _col(t: Vector2i) -> Dictionary:
	return chunk_blocks(world.chunk_of(t))

## `stamps` puesto al día con el generador del mundo abierto.
func site_stamps() -> SiteStamps:
	if stamps.wg != world.wg:
		stamps.setup(world.wg)
	return stamps

## El sitio reservado que contiene la casilla, o {}.
func site_at(t: Vector2i) -> Dictionary:
	return site_stamps().site_over(t)

## Han llegado datos que cambian qué plantilla toca: se recalcula la base.
func restamp() -> void:
	stamps.reset()
	_merged.clear()
	for cc in world.chunks:
		_dirty[cc] = true

func get_block(k: Vector3i) -> Dictionary:
	return _col(Vector2i(k.x, k.z)).get(k, {})

func column_used(t: Vector2i) -> bool:
	var d := _col(t)
	if d.is_empty():
		return false
	for h in range(FLOOR_H, MAX_H + 1):
		if d.has(Vector3i(t.x, h, t.y)):
			return true
	return false

func block_count() -> int:
	var n := 0
	for cc in world.diffs:
		for b in world.diffs[cc].get("blk", {}).values():
			n += int(not b.is_empty())
	return n

## Altura del plano de apoyo de la capa 0 en una casilla.
func base_y(t: Vector2i) -> float:
	if not _levels.has(t):
		if _levels.size() > 20000:
			_levels.clear()
		_levels[t] = world.wg.level(t.x, t.y)
	return float(_levels[t]) + BASE_LIFT

# ------------------------------------------------------------------ piezas
## Material con el que se construye de verdad una pieza (las defensas tienen el suyo).
static func mat_of(piece: String, mat: String) -> String:
	return DEF[piece]["m"] if DEF.has(piece) else mat

## Identificador de pieza de un bloque (la defensa si lo es).
static func id_of(b: Dictionary) -> String:
	return String(b.get("d", b.get("p", "")))

static func name_of_piece(piece: String) -> String:
	return DEF[piece]["n"] if DEF.has(piece) else PIECE_NAMES[piece]

## Datos de bloque de la base de una pieza nueva.
static func block_data(piece: String, mat: String, rot: int) -> Dictionary:
	if DEF.has(piece):
		return {"p": DEF[piece]["p"], "d": piece, "m": DEF[piece]["m"], "r": rot}
	return {"p": piece, "m": mat, "r": rot}

## Niveles que ocupa la pieza de un bloque.
static func height_of(b: Dictionary) -> int:
	if b.has("d"):
		return DEF[b["d"]]["h"]
	return DOOR_H if b.get("p", "") == "puerta" else 1

# ------------------------------------------------------------------ forma
static func _links(piece: String, other: String) -> bool:
	match piece:
		"muro", "ventana", "puerta":
			return other in ["muro", "ventana", "puerta", "poste", "murete"]
		"murete":
			return other in ["murete", "muro", "poste", "ventana", "puerta"]
		"cerca":
			return other in ["cerca", "muro", "poste", "murete"]
	return false

## Máscara de vecinos conectados (+x=1, -x=2, +z=4, -z=8). Sin vecinos se usa el eje de la rotación; con uno
## solo se prolonga al lado contrario.
func mask_of(k: Vector3i, b: Dictionary) -> int:
	var p: String = b["p"]
	if not p in ["muro", "ventana", "puerta", "murete", "cerca"]:
		return 0
	var m := 0
	for i in 4:
		var o := get_block(k + Vector3i(DIR4[i].x, 0, DIR4[i].y))
		if not o.is_empty() and _links(p, o["p"]):
			m |= 1 << i
	if p == "puerta":
		# la puerta se alinea con los muros: eje X o eje Z
		if m & 3 and not m & 12:
			return 3
		if m & 12 and not m & 3:
			return 12
		return 3 if int(b.get("r", 0)) % 2 == 0 else 12
	match m:
		0:
			return 3 if int(b.get("r", 0)) % 2 == 0 else 12
		1, 2:
			return 3
		4, 8:
			return 12
	return m

static func _arm_boxes(t: Vector2i, mask: int, half: float) -> Array:
	var cx := t.x + 0.5
	var cz := t.y + 0.5
	var res: Array = [[cx, cz, half, half]]
	var l := (0.5 - half) / 2.0
	for i in 4:
		if mask & (1 << i):
			var u: Vector2i = DIR4[i]
			var c := half + l
			res.append([cx + u.x * c, cz + u.y * c, l if u.x != 0 else half, l if u.y != 0 else half])
	return res

## Cajas de colisión [cx, cz, medio_x, medio_z, radio, y0, y1] de un bloque.
func boxes_of(k: Vector3i, b: Dictionary) -> Array:
	var t := Vector2i(k.x, k.z)
	var y0 := base_y(t) + k.y
	var res: Array = []
	var rects: Array = []
	var top := 1.0
	match String(b["p"]):
		"muro", "ventana":
			rects = _arm_boxes(t, mask_of(k, b), THICK)
		"murete":
			rects = _arm_boxes(t, mask_of(k, b), THICK)
		"cerca":
			rects = _arm_boxes(t, mask_of(k, b), 0.08)
			top = 1.5
		"poste":
			rects = [[t.x + 0.5, t.y + 0.5, THICK, THICK]]
		"puerta":
			if not b.get("o", false):
				var m := mask_of(k, b)
				rects = [[t.x + 0.5, t.y + 0.5, 0.5 if m == 3 else 0.1, 0.1 if m == 3 else 0.5]]
	for r in rects:
		res.append([r[0], r[1], r[2], r[3], 0.0, y0, y0 + top])
	return res

func solids(x: float, z: float) -> Array:
	var res: Array = []
	var base := Vector2i(floori(x), floori(z))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var t := base + Vector2i(dx, dz)
			var d := _col(t)
			if d.is_empty():
				continue
			for h in range(0, MAX_H + 1):
				var k := Vector3i(t.x, h, t.y)
				if d.has(k):
					res.append_array(boxes_of(k, d[k]))
	return res

## Altura de la cara pisable de un bloque en (x, z), o -INF si no se puede pisar.
func top_at(k: Vector3i, b: Dictionary, x: float, z: float) -> float:
	var y0 := base_y(Vector2i(k.x, k.z)) + k.y
	# coronación de las defensas donde se puede subir (adarve, torre y campanario)
	if b.get("d", "") in ["muro_adarve", "torre_piedra", "campanario"] and int(b.get("top", 0)) == height_of(b) - 1:
		return y0 + 1.0
	match String(b["p"]):
		"suelo":
			return base_y(Vector2i(k.x, k.z))
		"tejado":
			return y0 + 0.18
		"tejado_inclinado", "escalera":
			var u: Vector2i = ROT_DIR[int(b.get("r", 0)) % 4]
			var f := 0.5 + (x - k.x - 0.5) * u.x + (z - k.z - 0.5) * u.y
			return y0 + clampf(f, 0.0, 1.0)
	return -INF

## Suelo efectivo para el movimiento: terreno o la cara de un bloque pisable que no quede por encima.
func floor_h(x: float, z: float, y: float, ground: float) -> float:
	var t := Vector2i(floori(x), floori(z))
	var d := _col(t)
	if d.is_empty():
		return ground
	var best := ground
	for h in range(FLOOR_H, MAX_H + 1):
		var k := Vector3i(t.x, h, t.y)
		if not d.has(k):
			continue
		var bottom := base_y(t) + maxi(h, 0)
		if bottom > y + 0.6:      # por encima de la cabeza: no es suelo
			continue
		var s := top_at(k, d[k], x, z)
		if s <= y + Movement.LEDGE_MAX:
			best = maxf(best, s)
	return best

# ------------------------------------------------------------------ validación
static func cost_of(piece: String, mat: String) -> Dictionary:
	return Economy.recipes[Economy.block_recipe(piece, mat)]["ingredientes"]

func _player_overlap(boxes: Array) -> bool:
	if world.players_root == null:
		return false
	for pl in world.players_root.get_children():
		var p := Vector2(pl.px, pl.pz)
		for o in boxes:
			if pl.py + BODY <= o[5] or pl.py >= o[6] - Movement.STEP:
				continue
			var near := p.clamp(Vector2(o[0] - o[2], o[1] - o[3]), Vector2(o[0] + o[2], o[1] + o[3]))
			if p.distance_to(near) < Movement.RAD:
				return true
	return false

func _supported(k: Vector3i, piece: String) -> bool:
	if k.y <= 0:
		return true
	var near: Array = [Vector3i(0, -1, 0), Vector3i(0, 1, 0)]
	for u in DIR4:
		near.append(Vector3i(u.x, 0, u.y))
		if piece in ROOFS:       # los tejados escalonados se apoyan en diagonal
			near.append(Vector3i(u.x, -1, u.y))
	for o in near:
		if not get_block(k + o).is_empty():
			return true
	return false

## "" si la pieza se puede colocar; si no, el motivo.
func can_place(piece: String, k: Vector3i, rot: int = 0) -> String:
	if not piece in ALL_PIECES:
		return "Pieza desconocida"
	var t := Vector2i(k.x, k.z)
	if piece == "suelo":
		if k.y != FLOOR_H:
			return "El suelo va a ras de tierra"
	elif DEF.has(piece) and k.y != 0:
		return "Las defensas van a ras de tierra"
	elif k.y < 0 or k.y > MAX_H or (piece == "puerta" and k.y > MAX_H - DOOR_H + 1):
		return "Demasiado alto"
	var wg := world.wg
	var lv := wg.level(t.x, t.y)
	if lv >= 1000 or wg.off_limits(t.x, t.y):
		return "Fuera de zona"
	if wg.solid_tile(t.x, t.y):
		return "Es roca maciza"
	if Vector2(t).length() < 2.0:
		return "Demasiado cerca del inicio"
	if wg.is_water_tile(t.x, t.y, lv):
		return "No se puede construir en el agua"
	if wg.ramp_at(t.x, t.y, lv) != WorldGen.NONE_RAMP:
		return "Terreno inclinado"
	if not site_at(t).is_empty():
		return SITE_WHY
	if not world.get_bld(t).is_empty():
		return "Casilla ocupada"
	if world.project.occupies(t):
		return "Aquí está el Gran Faro"
	var data := block_data(piece, "madera", rot)
	var cells: Array = [k]
	for i in range(1, height_of(data)):
		cells.append(k + Vector3i(0, i, 0))
	var upgrade := piece == "torre_piedra"      # segundo paso: sustituye al campanario
	if upgrade and get_block(k).get("d", "") != "campanario":
		return NEEDS_BELFRY
	for c in cells:
		var there := get_block(c)
		if not there.is_empty() and not (upgrade and there.get("d", "") == "campanario"):
			return "Casilla ocupada"
	if not _supported(k, piece):
		return "Falta apoyo (ponlo junto a otro bloque)"
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var p := world.prop_present(t + Vector2i(dx, dz))
			if p.is_empty() or world._prop_class(p) == "":
				continue
			if (dx == 0 and dz == 0) or World.rect_dist(World.prop_pos(p), t, Vector2(0.5, 0.5)) < world.prop_area_r(p):
				return "Hay un obstáculo en la casilla"
	for c in cells:
		if _player_overlap(boxes_of(c, data)):
			return "Hay un jugador en la casilla"
	return ""

## Con qué se paga una pieza: la pieza ya fabricada o, si no hay, los materiales de su receta (una tanda;
## lo que sobre queda como piezas). {take, give, refund} o {} si no alcanza.
static func payment(inv: Dictionary, piece: String, mat: String) -> Dictionary:
	var rid := Economy.block_recipe(piece, mat)
	var r: Dictionary = Economy.recipes[rid]
	var item: String = r["resultado"]
	if Inv.count(inv, item) > 0:
		return {"take": {item: 1}, "give": {}, "refund": {item: 1}}
	var ing: Dictionary = r["ingredientes"]
	if not Economy.data["construir_con_materiales"] or not Eco.unlocked(inv, rid) or not Inv.has(inv, ing):
		return {}
	if r["cantidad"] == 1:
		return {"take": ing, "give": {}, "refund": ing}
	return {"take": ing, "give": {item: r["cantidad"] - 1}, "refund": {item: 1}}

## Por qué no alcanza para pagar una pieza: qué falta y cuánto, o qué hay que descubrir antes.
static func shortfall(inv: Dictionary, piece: String, mat: String) -> String:
	var rid := Economy.block_recipe(piece, mat)
	var r: Dictionary = Economy.recipes[rid]
	if not Eco.unlocked(inv, rid):
		var key: String = r["desbloqueo"]
		var how: Dictionary = Economy.made_by(key)
		return "Antes de construir con %s necesitas: 1 %s%s" % [MATERIAL_NAMES[mat].to_lower(), Economy.name_of(key).to_lower(),
			"" if how.is_empty() else " (se hace con %s)" % Economy.ingredients_text(how["ingredientes"])]
	var parts: Array = []
	for k in r["ingredientes"]:
		var have := Inv.count(inv, k)
		var need := int(r["ingredientes"][k])
		if have < need:
			parts.append("%d %s (tienes %d de %d)" % [need - have, Economy.name_of(k).to_lower(), have, need])
	return "Te faltan: " + ", ".join(parts)

# ------------------------------------------------------------------ red
func _near(id: int, t: Vector2i) -> bool:
	return world._in_range(id, t.x, t.y, REACH)

@rpc("any_peer", "call_remote", "reliable")
func srv_place(piece: String, mat: String, k: Vector3i, rot: int) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	if not piece in ALL_PIECES or not mat in MATERIALS:
		return
	mat = mat_of(piece, mat)
	var t := Vector2i(k.x, k.z)
	if not _near(id, t):
		world._to(id, "cl_msg", ["Demasiado lejos."])
		return
	rot = posmod(rot, 4)
	var why := can_place(piece, k, rot)
	if why != "":
		world._to(id, "cl_msg", [why])
		return
	var pay := payment(world.inv.get(id, {}), piece, mat)
	if pay.is_empty():
		world._to(id, "cl_msg", [shortfall(world.inv.get(id, {}), piece, mat)])
		return
	world.take(id, pay["take"])
	for item in pay["give"]:
		world.give(id, item, pay["give"][item], true)
	var b := block_data(piece, mat, rot)
	var refund: Dictionary = pay["refund"].duplicate()
	if piece == "torre_piedra":      # lo que costó el campanario sigue contando al desmontar
		var old: Dictionary = get_block(k).get("c", {})
		for item in old:
			refund[item] = int(refund.get(item, 0)) + int(old[item])
	b["c"] = refund
	world._bc_blk(k, b)
	for i in range(1, height_of(b)):
		var top := block_data(piece, mat, rot)
		top["top"] = i
		world._bc_blk(k + Vector3i(0, i, 0), top)
	_check_home(id, t)

@rpc("any_peer", "call_remote", "reliable")
func srv_remove(k: Vector3i) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var b := get_block(k)
	if b.is_empty() or not _near(id, Vector2i(k.x, k.z)):
		return
	if world.villages.protects(k):
		world._to(id, "cl_msg", ["Es del pueblo: no se desmonta."])
		return
	if world.project.protects(k):
		world._to(id, "cl_msg", ["Sostiene el Gran Faro: no se desmonta."])
		return
	if b.has("top"):
		k.y -= int(b["top"])
		b = get_block(k)
	if float(b.get("dmg", 0.0)) > 0.0:      # si no, desmontar y volver a poner sería reparar gratis
		world._to(id, "cl_msg", ["Está dañado: repáralo con el martillo antes de desmontarlo."])
		return
	var refund: Dictionary = b.get("c", {})
	remove_piece(k, b)
	for item in refund:          # se devuelve el 100 %
		world.give(id, item, int(refund[item]), true)

## Servidor: quita una pieza entera desde su base.
func remove_piece(k: Vector3i, b: Dictionary) -> void:
	for i in height_of(b):
		world._bc_blk(k + Vector3i(0, i, 0), {})

@rpc("any_peer", "call_remote", "reliable")
func srv_toggle(k: Vector3i) -> void:
	if not world.guard.admit():
		return
	if not multiplayer.is_server():
		return
	var id := world._sender()
	var b := get_block(k)
	if b.is_empty() or b["p"] != "puerta" or not _near(id, Vector2i(k.x, k.z)):
		return
	if b.has("top"):
		k.y -= int(b["top"])
		b = get_block(k)
	var open: bool = not b.get("o", false)
	if not open:
		var closed := b.duplicate()
		closed["o"] = false
		if _player_overlap(boxes_of(k, closed)):
			world._to(id, "cl_msg", ["Hay alguien en la puerta."])
			return
	for i in DOOR_H:
		var c := k + Vector3i(0, i, 0)
		var n := get_block(c).duplicate()
		if not n.is_empty():
			n["o"] = open
			world._bc_blk(c, n)

## Aplica un cambio difundido por el servidor (b vacío = quitar).
func apply(k: Vector3i, b: Dictionary) -> void:
	var t := Vector2i(k.x, k.z)
	var cc := world.chunk_of(t)
	chunk_blocks(cc)
	if not b.is_empty():
		_blk(t, true)[k] = b
	elif stamps.blocks(cc).has(k):     # bloque base quitado: se recuerda el hueco
		_blk(t, true)[k] = {}
	else:
		var d: Variant = _blk(t)
		if d != null:
			d.erase(k)
	_merged.erase(cc)
	dirty(t)
	world.defense.invalidate()
	if not b.is_empty():
		world._hide_covered(t)

## Puerta al alcance de la mano (la de delante tiene preferencia), o null.
func door_near(x: float, z: float, facing: float) -> Variant:
	var best: Variant = null
	var score := INF
	var fw := Vector2(sin(facing), cos(facing))
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var t := Vector2i(floori(x) + dx, floori(z) + dz)
			var d := _col(t)
			if d.is_empty():
				continue
			for h in range(0, MAX_H + 1):
				var k := Vector3i(t.x, h, t.y)
				if d.has(k) and d[k]["p"] == "puerta" and not d[k].has("top"):
					var v := Vector2(t.x + 0.5 - x, t.y + 0.5 - z)
					if v.length() > 1.8:
						continue
					var s := v.length() - 0.4 * fw.dot(v.normalized())
					if s < score:
						score = s
						best = k
	return best

# ------------------------------------------------------------------ hogar
## Habitación cerrada que contiene la casilla: muros/ventanas/puertas alrededor (con esquinas), suelo y
## tejado en todo el interior y al menos una puerta. Devuelve las casillas interiores o [].
func room_at(start: Vector2i) -> Array:
	if _encloses(start):
		return []
	var seen := {start: true}
	var queue: Array = [start]
	var room: Array = []
	var door := false
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		if get_block(Vector3i(c.x, FLOOR_H, c.y)).is_empty():
			return []
		var roofed := false
		for h in range(1, MAX_H + 1):
			if get_block(Vector3i(c.x, h, c.y)).get("p", "") in ROOFS:
				roofed = true
		if not roofed:
			return []
		room.append(c)
		if room.size() > MAX_ROOM:
			return []
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var n := c + Vector2i(dx, dz)
				if (dx == 0 or dz == 0) and get_block(Vector3i(n.x, 0, n.y)).get("p", "") == "puerta":
					door = true
				if not seen.has(n):
					seen[n] = true
					if not _encloses(n):
						queue.append(n)
	return room if door else []

func _encloses(t: Vector2i) -> bool:
	return get_block(Vector3i(t.x, 0, t.y)).get("p", "") in ENCLOSING

func _check_home(id: int, t: Vector2i) -> void:
	var name: String = world.names.get(id, "")
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var room := room_at(t + Vector2i(dx, dz))
			if room.is_empty():
				continue
			if homes.has(name):
				var old: Vector3i = homes[name]
				if room.has(Vector2i(old.x, old.z)):
					return
			var c: Vector2i = room[0]
			homes[name] = Vector3i(c.x, 0, c.y)
			Inv.norm(world.inv.get_or_add(id, {}))["known"]["_hogar"] = true
			world.eco.check_milestones(id)
			world._to(id, "cl_home", [homes[name]])
			world._to(id, "cl_msg", ["Hogar construido: aquí reaparecerás."])
			return

func send_home(id: int) -> void:
	var name: String = world.names.get(id, "")
	if homes.has(name):
		world._to(id, "cl_home", [homes[name]])

## Punto de reaparición en el hogar propio, o null si ya no existe.
func home_point() -> Variant:
	if my_home == null:
		return null
	var room := room_at(Vector2i(my_home.x, my_home.z))
	if room.is_empty():
		return null
	for c in [Vector2i(my_home.x, my_home.z)] + room:
		if get_block(Vector3i(c.x, 0, c.y)).is_empty():
			return Vector2(c.x + 0.5, c.y + 0.5)
	return null

# ------------------------------------------------------------------ dibujo
func dirty(t: Vector2i) -> void:
	for d in [Vector2i.ZERO] + DIR4:     # los vecinos pueden cambiar de máscara (también entre chunks)
		_dirty[world.chunk_of(t + d)] = true

## El mundo ha creado la malla de un chunk.
func on_chunk(cc: Vector2i) -> void:
	_nodes.erase(cc)
	_dirty[cc] = true

func _process(delta: float) -> void:
	if world == null or not world.started:
		return
	var q := world.cam_yaw / (PI / 2.0)
	var view := posmod(roundi(q), 4) if absf(q - roundf(q)) < 0.02 else -1
	if view != _view:
		_view = view
		if not sheets().is_empty():
			for cc in _nodes:
				_dirty[cc] = true
	for cc in _dirty.keys():
		_rebuild(cc)
	_dirty.clear()

func _rebuild(cc: Vector2i) -> void:
	if _nodes.has(cc) and is_instance_valid(_nodes[cc]):
		_nodes[cc].free()
	_nodes.erase(cc)
	var chunk: Dictionary = world.chunks.get(cc, {})
	if chunk.is_empty():
		return
	var d := chunk_blocks(cc)
	if d.is_empty():
		return
	var node := Node3D.new()
	chunk["node"].add_child(node)
	_nodes[cc] = node
	var origin := Vector3(cc.x * World.CS, 0, cc.y * World.CS)
	var mesh := BuildingMesh.new()
	for k in d:
		var b: Dictionary = d[k]
		var t := Vector2i(k.x, k.z)
		var alpha: float = faded.get(k, 1.0)
		var cracked: int = world.defense.crack_level(k, b)
		if _view >= 0 and _draw_art(mesh, k, b, alpha, origin):
			if cracked > 0:
				_art_cracks(mesh, k, cracked, alpha, origin)
			continue
		var cap: bool = get_block(k + Vector3i(0, 1, 0)).is_empty() and k.y >= 0
		var tex: Texture2D = null
		if b["p"] == "suelo":       # textura cenital del pack sobre el suelo 3D
			tex = _floor_tex("bloque_suelo_" + b["m"], posmod(k.x * 7 + k.z * 13, 4))
		mesh.add(b, mask_of(k, b), Vector3(t.x + 0.5, base_y(t) + maxi(k.y, 0), t.y + 0.5) - origin, alpha, Color.WHITE, cap, tex)
		if cracked > 0:
			mesh.cracks(b, mask_of(k, b), cracked)
	mesh.commit(node)

## Grietas sobre el arte del pack: otro plano de cara a la cámara, justo delante del bloque.
func _art_cracks(mesh: BuildingMesh, k: Vector3i, level: int, alpha: float, origin: Vector3) -> void:
	var t := Vector2i(k.x, k.z)
	var yaw := _view * PI / 2.0
	var south := Vector3(t.x + 0.5 + sin(yaw) * 0.5, base_y(t), t.y + 0.5 + cos(yaw) * 0.5) - origin
	mesh.billboard(BuildingMesh.crack_texture(level), Rect2(0, 0, 24, 24), south, 18 * mini(k.y, 3), yaw,
		deg_to_rad(world.pack.pitch_deg), alpha, 0.06 + 0.01 * k.y)

# ------------------------------------------------------------------ arte del pack (contrato en catalog/README.md)
const ROOF_ART := {"madera": "tablilla", "piedra": "pizarra", "ladrillo": "teja", "adobe": "paja"}
const CARDINAL := ["n", "e", "s", "o"]

## Hojas de bloques del pack (lista «blocks» del manifest); vacío si el pack no las trae.
func sheets() -> Dictionary:
	if _sheets == null:
		load_sheets(world.pack.manifest.get("blocks", []), PackDB.PACK_DIR)
	return _sheets

func load_sheets(list: Array, dir: String) -> void:
	_sheets = {}
	for e in list:
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(dir.path_join(e["png"]))) != OK:
			push_warning("No se pudo cargar " + String(e["png"]))
			continue
		_sheets[e["id"]] = {"tex": ImageTexture.create_from_image(img), "img": img, "w": int(e["frame_w"]), "h": int(e["frame_h"]),
			"cols": int(e["cols"]), "frames": e["frames"], "floor": {}}
	for cc in _nodes:
		_dirty[cc] = true

func _floor_tex(id: String, variant: int) -> Texture2D:
	var s: Dictionary = sheets().get(id, {})
	var i: int = -1 if s.is_empty() else s["frames"].find("textura_%d" % variant)
	if i < 0:
		return null
	if not s["floor"].has(i):
		var r := Rect2i((i % int(s["cols"])) * int(s["w"]), (i / int(s["cols"])) * int(s["h"]), s["w"], s["h"])
		s["floor"][i] = ImageTexture.create_from_image(s["img"].get_region(r))
	return s["floor"][i]

## Máscara del contrato (N=1, E=2, S=4, O=8) vista con la cámara girada `view` cuartos.
static func art_mask(mask: int, view: int) -> int:
	var world_dirs := [mask & 8, mask & 1, mask & 4, mask & 2]      # N, E, S, O del mundo
	var res := 0
	for i in 4:
		if world_dirs[i]:
			res |= 1 << ((i + view) % 4)
	return res

## Dibuja el bloque con el arte del pack; false = no hay hoja (queda el prisma provisional).
func _draw_art(mesh: BuildingMesh, k: Vector3i, b: Dictionary, alpha: float, origin: Vector3) -> bool:
	var piece: String = b["p"]
	var mat: String = b["m"]
	if b.has("d") or piece == "suelo":      # las defensas aún no tienen arte: se dibujan en código
		return false
	var roof := piece in ROOFS
	# los tejados suben 12 px por hilera a partir del tercer nivel (54 px); el resto, 18 px por nivel
	var lift := 18 * mini(k.y, 3) + 12 * maxi(k.y - 3, 0)
	var id := "bloque_%s_%s" % [piece, mat]
	if roof:
		id = "bloque_tejado_" + String(ROOF_ART[mat])
	elif piece == "muro" and k.y >= 3:
		id = "bloque_hastial_" + mat
	var s: Dictionary = sheets().get(id, {})
	if s.is_empty():
		return false
	if b.has("top"):
		return true          # la puerta se dibuja entera desde su base
	var m := art_mask(mask_of(k, b), _view)
	# lo de encima transparentado (interior) no cuenta: así el muro cortado enseña su cara superior; si no,
	# los tramos norte-sur «apilados», que en el arte no tienen cara visible, desaparecían del todo
	var k_up := k + Vector3i(0, 1, 0)
	var above: bool = not get_block(k_up).is_empty() and float(faded.get(k_up, 1.0)) > 0.5
	var side := "s" if m & 10 or m == 0 else "e"      # puertas y ventanas: según el eje del muro en pantalla
	var frame := ""
	match piece:
		"muro":
			frame = "lleno" if k.y >= 3 else "%s_%d" % ["apilado" if above else "normal", m]
		"murete", "cerca":
			frame = "normal_%d" % m
		"poste":
			frame = "apilado" if above else "normal"
		"puerta":
			frame = ("abierta_" if b.get("o", false) else "cerrada_") + side
		"ventana":
			frame = ("apilado_" if above else "normal_") + side
		"escalera":
			var u: Vector2i = ROT_DIR[int(b.get("r", 0)) % 4]
			var d: int = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)].find(u)
			frame = "sube_" + CARDINAL[(d + _view) % 4]
		"tejado":
			frame = "plano"
		"tejado_inclinado":    # el nombre del faldón es hacia dónde baja
			var u2: Vector2i = ROT_DIR[(int(b.get("r", 0)) + 2) % 4]
			var d2: int = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)].find(u2)
			frame = ["norte", "este", "sur", "oeste"][(d2 + _view) % 4]
	var i: int = s["frames"].find(frame)
	if i < 0:
		return false
	var region := Rect2((i % int(s["cols"])) * int(s["w"]), (i / int(s["cols"])) * int(s["h"]), s["w"], s["h"])
	var t := Vector2i(k.x, k.z)
	var yaw := _view * PI / 2.0
	var south := Vector3(t.x + 0.5 + sin(yaw) * 0.5, base_y(t), t.y + 0.5 + cos(yaw) * 0.5) - origin
	# misma profundidad que la base de su casilla: se apila sin tapar las filas de delante
	mesh.billboard(s["tex"], region, south, lift, yaw, deg_to_rad(world.pack.pitch_deg), alpha, 0.05 + 0.01 * k.y + (0.3 if roof else 0.0))
	return true

func _roofed(t: Vector2i, y: float) -> bool:
	for h in range(1, MAX_H + 1):
		var k := Vector3i(t.x, h, t.y)
		if get_block(k).get("p", "") in ROOFS and base_y(t) + h > y + 0.9:
			return true
	return false

## Calcula qué bloques se transparentan según el jugador y la cámara.
func compute_faded(x: float, z: float, y: float, yaw: float) -> Dictionary:
	var res := {}
	var me := Vector2i(floori(x), floori(z))
	var front := Vector2(sin(yaw), cos(yaw))     # hacia la cámara
	var p := Vector2(x, z)
	var slope := tan(deg_to_rad(world.pack.pitch_deg))
	# interior: casillas techadas conectadas con la del jugador, y su borde
	var area := {}
	if _roofed(me, y):
		var queue: Array = [me]
		var seen := {me: true}
		while not queue.is_empty() and seen.size() < 200:
			var c: Vector2i = queue.pop_back()
			area[c] = true
			for u in DIR4:
				var n: Vector2i = c + u
				if not seen.has(n) and _roofed(n, y) and not _encloses(n):
					seen[n] = true
					queue.append(n)
		for c in area.keys():
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var n2: Vector2i = c + Vector2i(dx, dz)
					if not area.has(n2):
						area[n2] = false
	for dz in range(-7, 8):
		for dx in range(-7, 8):
			var t := me + Vector2i(dx, dz)
			var d := _col(t)
			if d.is_empty():
				continue
			var v := Vector2(t.x + 0.5, t.y + 0.5) - p
			var ahead := v.dot(front)
			var side := absf(v.dot(Vector2(front.y, -front.x)))
			for h in range(0, MAX_H + 1):
				var k := Vector3i(t.x, h, t.y)
				if not d.has(k):
					continue
				var piece: String = d[k]["p"]
				var rise := base_y(t) + h + 1.0 - y
				if area.has(t) and piece in ROOFS and base_y(t) + h > y + 0.9:
					res[k] = 0.16
				elif area.has(t) and ahead > 0.3 and not piece in ["escalera", "murete", "cerca"]:
					res[k] = 0.45 if h == 0 else 0.08
				elif ahead > 0.3 and side < 1.3 and rise > ahead * slope + 0.6:
					res[k] = 0.3
	return res

func update_view(delta: float, x: float, z: float, y: float, yaw: float) -> void:
	_view_t -= delta
	if _view_t > 0.0:
		return
	_view_t = 0.1
	var res := compute_faded(x, z, y, yaw)
	if res == faded:
		return
	for k in res.keys() + faded.keys():
		if res.get(k, 1.0) != faded.get(k, 1.0):
			_dirty[world.chunk_of(Vector2i(k.x, k.z))] = true
	faded = res

# ------------------------------------------------------------------ apuntado
static func _in_box(p: Vector3, o: Array, y0: float, y1: float) -> bool:
	return absf(p.x - o[0]) <= o[2] and absf(p.z - o[1]) <= o[3] and p.y >= y0 and p.y <= y1

func _volume(k: Vector3i, b: Dictionary) -> Array:
	var t := Vector2i(k.x, k.z)
	var y0 := base_y(t) + maxi(k.y, 0)
	match String(b["p"]):
		"suelo":
			return [[t.x + 0.5, t.y + 0.5, 0.5, 0.5, y0 - 0.2, y0]]
		"tejado":
			return [[t.x + 0.5, t.y + 0.5, 0.5, 0.5, y0, y0 + 0.18]]
		"escalera", "tejado_inclinado":
			return [[t.x + 0.5, t.y + 0.5, 0.5, 0.5, y0, y0 + 0.6]]
		"puerta":
			return [[t.x + 0.5, t.y + 0.5, 0.45, 0.45, y0, y0 + 1.0]]
		"foso", "estacas", "trampa":      # sin colisión, pero se pueden apuntar para quitarlas
			return [[t.x + 0.5, t.y + 0.5, 0.45, 0.45, y0 - 0.2, y0 + 0.2]]
	var res: Array = []
	for o in boxes_of(k, b):
		res.append([o[0], o[1], o[2], o[3], y0, y0 + (0.5 if b["p"] == "murete" else 1.0)])
	return res

## Rayo de la cámara contra bloques y terreno (coordenadas del mundo). Devuelve
## {key, n (cara: Vector3i)} si toca un bloque (no transparentado), {ground: Vector2i} si toca tierra, o {}.
func pick(o: Vector3, d: Vector3, ref_y: float) -> Dictionary:
	if d.y > -0.001:
		return {}
	var t := (ref_y + 7.0 - o.y) / d.y
	var prev := o + d * t
	for i in 500:
		t += 0.04
		var p := o + d * t
		var c := Vector2i(floori(p.x), floori(p.z))
		var col := _col(c)
		if not col.is_empty():
			for h in range(MAX_H, FLOOR_H - 1, -1):
				var k := Vector3i(c.x, h, c.y)
				if not col.has(k) or faded.has(k):
					continue
				for v in _volume(k, col[k]):
					if _in_box(p, v, v[4], v[5]):
						var n := Vector3i(0, 1, 0)
						if prev.y <= v[5]:
							if absf(prev.x - v[0]) > v[2]:
								n = Vector3i(int(signf(prev.x - v[0])), 0, 0)
							elif absf(prev.z - v[1]) > v[3]:
								n = Vector3i(0, 0, int(signf(prev.z - v[1])))
						return {"key": k, "n": n}
		if p.y <= world.wg.ground_h(p.x, p.z):
			return {"ground": c}
		prev = p
	return {}

## Capa por defecto para un tejado en la casilla: a la altura de los muros cercanos.
func roof_layer(t: Vector2i) -> int:
	var h := 0
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			for y in range(MAX_H - 1, -1, -1):
				if get_block(Vector3i(t.x + dx, y, t.y + dz)).get("p", "") in ENCLOSING + ["poste"]:
					h = maxi(h, y + 1)
					break
	return mini(h if h > 0 else 3, MAX_H)

## Primera capa libre de una columna a partir de `from`.
func free_layer(t: Vector2i, from: int = 0) -> int:
	for h in range(from, MAX_H + 1):
		if get_block(Vector3i(t.x, h, t.y)).is_empty():
			return h
	return MAX_H

## Bloque más alto de una columna que no esté transparentado, o null.
func top_block(t: Vector2i) -> Variant:
	for h in range(MAX_H, FLOOR_H - 1, -1):
		var k := Vector3i(t.x, h, t.y)
		if not get_block(k).is_empty() and not faded.has(k):
			return k
	return null
