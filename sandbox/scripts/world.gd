# © 2026 Byleem Codex.
class_name World
extends Node3D
## Mundo: chunks en streaming (generacion en hilos), diffs autoritativos del servidor, recursos, edificios y red.
## El servidor valida y emite diffs; los clientes generan el terreno localmente a partir de la semilla.

const CS := WorldGen.CS
const LOAD_R := 3
const UNLOAD_R := 5
const ANIM_R := 2
const MAX_JOBS := 3
const ACTIVE_CHUNK_LIMIT := 1
const REBASE_DIST := 160.0

const ITEM_NAMES := {"madera": "Madera", "piedra": "Piedra", "bayas": "Bayas", "metal": "Metal", "hacha": "Hacha", "pico": "Pico"}
const HARV := {
	"tree": {"hp": 6, "item": "madera", "n": [4, 6], "tool": "hacha", "need": false, "regrow": 240.0, "label": "árbol"},
	"rock": {"hp": 8, "item": "piedra", "n": [2, 4], "tool": "pico", "need": false, "regrow": 300.0, "label": "roca"},
	"bush": {"hp": 1, "item": "bayas", "n": [2, 4], "tool": "", "need": false, "regrow": 120.0, "label": "arbusto"},
	"ore": {"hp": 8, "item": "metal", "n": [1, 3], "tool": "pico", "need": true, "regrow": 420.0, "label": "mena"},
}
const TOOLS := {
	"hacha": {"cost": {"madera": 3, "piedra": 2}, "desc": "Corta madera 3 veces más rápido"},
	"pico": {"cost": {"madera": 3, "piedra": 3}, "desc": "Necesario para menas; pica piedra más rápido"},
}
const BUILD := {
	"fogata": {"label": "Fogata", "sprite": "edif_fogata", "cost": {"madera": 4, "piedra": 2}, "req": "", "desc": "Punto de reaparición"},
	"cofre": {"label": "Cofre", "sprite": "edif_cofre", "cost": {"madera": 8}, "req": "", "desc": "E: guardar/sacar recursos"},
	"banco": {"label": "Banco de trabajo", "sprite": "edif_banco", "cost": {"madera": 10, "piedra": 4}, "req": "", "desc": "Desbloquea los edificios automáticos"},
	"aserradero": {"label": "Aserradero", "sprite": "edif_aserradero", "cost": {"madera": 20, "piedra": 10}, "req": "banco",
		"prod": {"item": "madera", "rate": 0.25, "cap": 30}, "desc": "Produce madera sola"},
	"cantera": {"label": "Cantera", "sprite": "edif_cantera", "cost": {"madera": 30, "piedra": 15}, "req": "banco",
		"prod": {"item": "piedra", "rate": 0.18, "cap": 30}, "desc": "Produce piedra sola"},
	"huerto": {"label": "Huerto", "sprite": "edif_huerto", "cost": {"madera": 15, "bayas": 5}, "req": "banco",
		"prod": {"item": "bayas", "rate": 0.12, "cap": 30}, "desc": "Cultiva bayas"},
}
const MAX_LEVEL := 5

signal inventory_changed(inv: Dictionary)
signal message(text: String)
signal init_received
signal join_done(peer_id: int)
signal buildings_changed

var pack: PackDB
var ground: Ground               # suelo orgánico (null si el pack no lo trae)
var wg: WorldGen
var started := false
var seed_value := 1
var radius := 62500.0
var game_time := 0.0
var diffs: Dictionary = {}
var inv: Dictionary = {}          # servidor: peer -> inventario
var saved_inv: Dictionary = {}    # nombre -> inventario (guardado)
var my_inv: Dictionary = {}       # copia local del inventario propio
var names: Dictionary = {}
var colors: Dictionary = {}
var players_root: Node
var local_id := 1
var chunks: Dictionary = {}
var origin_x := 0.0
var origin_z := 0.0
var cam_yaw := 0.0
var focus_x := 0.0
var focus_z := 0.0
var hit_cooldown := 0.3
var load_budget := 1

var _mats: Dictionary = {}
var _water_mats: Array = []
var _mutex := Mutex.new()
var _done: Array = []
var _pending: Dictionary = {}
var _gen_id := 0
var _last_hit: Dictionary = {}
var _dying: Array = []
var _acc_prod := 0.0
var _acc_regrow := 0.0
var _clock := 0.0
var _tasks: Array = []

func _exit_tree() -> void:
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()

func _ready() -> void:
	pack = PackDB.get_instance()

# ------------------------------------------------------------------ inicio / estado
func start(p_seed: int, p_radius: float, p_diffs: Dictionary = {}, p_time: float = 0.0) -> void:
	_clear()
	pack = PackDB.get_instance()
	if ground == null:
		var g := Ground.new()
		g.load_pack(pack)
		ground = g if g.ok else null
	_water_mats.clear()
	_mats.clear()
	wg = WorldGen.new()
	wg.setup(p_seed, p_radius, pack)
	seed_value = p_seed
	radius = p_radius
	diffs = p_diffs
	game_time = p_time
	origin_x = 0.0
	origin_z = 0.0
	_gen_id += 1
	started = true

func _clear() -> void:
	for cc in chunks:
		chunks[cc]["node"].queue_free()
	chunks.clear()
	_pending.clear()
	_mutex.lock()
	_done.clear()
	_mutex.unlock()
	for a in _dying:
		if is_instance_valid(a):
			a.queue_free()
	_dying.clear()

func apply_radius(r: float) -> void:
	radius = r
	if wg != null:
		wg.set_radius(r)
		var gid := _gen_id + 1
		var s := seed_value
		var df := diffs
		var gt := game_time
		start(s, r, df, gt)
		_gen_id = gid

func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(floori(float(t.x) / CS), floori(float(t.y) / CS))

func save_dict() -> Dictionary:
	var by_name := saved_inv.duplicate(true)
	for id in inv:
		by_name[names.get(id, "?")] = inv[id].duplicate(true)
	return {"version": 1, "seed": seed_value, "radius": radius, "time": game_time, "diffs": diffs.duplicate(true), "inv": by_name}

# ------------------------------------------------------------------ diffs
func _d(cc: Vector2i, create: bool = false) -> Variant:
	if diffs.has(cc):
		return diffs[cc]
	if not create:
		return null
	diffs[cc] = {"rm": {}, "hits": {}, "bld": {}}
	return diffs[cc]

func is_removed(t: Vector2i) -> bool:
	var d: Variant = _d(chunk_of(t))
	return d != null and d["rm"].has(t)

func get_hits(t: Vector2i) -> int:
	var d: Variant = _d(chunk_of(t))
	return 0 if d == null else int(d["hits"].get(t, 0))

func get_bld(t: Vector2i) -> Dictionary:
	var d: Variant = _d(chunk_of(t))
	if d == null:
		return {}
	return d["bld"].get(t, {})

func all_buildings() -> Array:
	var res: Array = []
	for cc in diffs:
		for t in diffs[cc]["bld"]:
			res.append([t, diffs[cc]["bld"][t]])
	return res

func count_buildings(type: String) -> int:
	var n := 0
	for e in all_buildings():
		if e[1]["type"] == type:
			n += 1
	return n

# ------------------------------------------------------------------ streaming de chunks
func _job(gid: int, p_seed: int, p_radius: float, p_pools: Dictionary, p_ids: Array, cx: int, cz: int) -> void:
	# cada tarea usa su propia instancia (los generadores de ruido no se comparten entre hilos)
	var w := WorldGen.new()
	w.setup(p_seed, p_radius, null)
	w.pools = p_pools
	w.biome_ids = p_ids
	var data := w.gen_chunk(cx, cz)
	var built := _build_ground(w, data)
	_mutex.lock()
	_done.append({"gid": gid, "cc": Vector2i(cx, cz), "data": data, "surfs": built[0], "img": built[1]})
	_mutex.unlock()

## Mallas y textura de suelo de un chunk (ejecutable en hilo).
func _build_ground(w: WorldGen, data: Dictionary) -> Array:
	if ground == null:
		return [ChunkBuilder.build(w, data), null]
	var res := ground.compose(w, data)
	return [ChunkBuilder.build(w, data, res, ground, ground.phase(w)), res["img"]]

func update_streaming(fx: float, fz: float) -> void:
	focus_x = fx
	focus_z = fz
	if not started:
		return
	var ccx := floori(fx / CS)
	var ccz := floori(fz / CS)
	if absf(fx - origin_x) > REBASE_DIST or absf(fz - origin_z) > REBASE_DIST:
		_rebase(ccx * CS, ccz * CS)
	# resultados
	var budget := load_budget
	while budget > 0:
		_mutex.lock()
		var res: Variant = null
		if not _done.is_empty():
			res = _done.pop_front()
		_mutex.unlock()
		if res == null:
			break
		_pending.erase(res["cc"])
		if res["gid"] != _gen_id:
			continue
		var cc: Vector2i = res["cc"]
		if maxi(absi(cc.x - ccx), absi(cc.y - ccz)) <= UNLOAD_R and not chunks.has(cc):
			_instantiate(res["data"], res["surfs"], res["img"])
			budget -= 1
	# peticiones
	_tasks = _tasks.filter(func(id): return not WorkerThreadPool.is_task_completed(id))
	if _pending.size() < MAX_JOBS:
		var want: Array = []
		for dz in range(-LOAD_R, LOAD_R + 1):
			for dx in range(-LOAD_R, LOAD_R + 1):
				var cc := Vector2i(ccx + dx, ccz + dz)
				if not chunks.has(cc) and not _pending.has(cc):
					want.append([dx * dx + dz * dz, cc])
		want.sort_custom(func(a, b): return a[0] < b[0])
		for w in want:
			if _pending.size() >= MAX_JOBS:
				break
			_pending[w[1]] = true
			_tasks.append(WorkerThreadPool.add_task(_job.bind(_gen_id, seed_value, radius, wg.pools.duplicate(true), wg.biome_ids.duplicate(), w[1].x, w[1].y)))
	# descarga
	for cc in chunks.keys():
		if maxi(absi(cc.x - ccx), absi(cc.y - ccz)) > UNLOAD_R:
			_unload(cc)

func load_around_sync(fx: float, fz: float, r: int) -> void:
	var ccx := floori(fx / CS)
	var ccz := floori(fz / CS)
	focus_x = fx
	focus_z = fz
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var cc := Vector2i(ccx + dx, ccz + dz)
			if not chunks.has(cc):
				var data := wg.gen_chunk(cc.x, cc.y)
				var built := _build_ground(wg, data)
				_instantiate(data, built[0], built[1])

func _rebase(nx: float, nz: float) -> void:
	origin_x = nx
	origin_z = nz
	for cc in chunks:
		chunks[cc]["node"].position = Vector3(cc.x * CS - origin_x, 0, cc.y * CS - origin_z)

func _unload(cc: Vector2i) -> void:
	chunks[cc]["node"].queue_free()
	chunks.erase(cc)

func _material(bi: int, role: String) -> StandardMaterial3D:
	var key := "%d|%s" % [bi, role]
	if _mats.has(key):
		return _mats[key]
	var biome: String = wg.biome_ids[bi]
	var tid := pack.role_tile(biome, role)
	var tile: Dictionary = pack.tiles.get(tid, {})
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	if not tile.is_empty():
		m.albedo_texture = tile["tex"]
		var n: int = tile["frames"]
		if n > 1:
			m.uv1_scale = Vector3(1.0 / n, 1, 1)
			_water_mats.append([m, n, tile["fps"]])
	_mats[key] = m
	return m

func _flat_material(tex: Texture2D, alpha: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.texture_repeat = false
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = tex
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _ground_material(key: String, img: Image, alpha: bool, repeat: bool) -> StandardMaterial3D:
	if not _mats.has(key):
		var m := _flat_material(ImageTexture.create_from_image(img), alpha)
		m.texture_repeat = repeat
		_mats[key] = m
	return _mats[key]

## Sombra de contacto al pie de los acantilados (solo color de vértice).
func _ao_material() -> StandardMaterial3D:
	if not _mats.has("ao"):
		var m := _flat_material(null, true)
		_mats["ao"] = m
	return _mats["ao"]

## Acantilados: bi >= 0 estilo del bioma; -1 roca de montaña; -2 montaña nevada.
func _cliff_material(bi: int, part: String) -> StandardMaterial3D:
	var key := "cl|%d|%s" % [bi, part]
	if not _mats.has(key):
		if part == "slope":   # ladera nevada: la misma textura del suelo del bioma
			for c in pack.biomes[wg.biome_ids[bi]].get("organic", {}).get("capas", []):
				if c["rol"] == "floor":
					var ms := _flat_material(pack._load_tex(c["superbloque"]), false)
					ms.texture_repeat = true
					_mats[key] = ms
					return ms
			return _material(bi, "floor")
		var d: Dictionary = {}
		if bi >= 0:
			d = pack.biomes[wg.biome_ids[bi]].get("cliff", {})
		else:
			d = pack.manifest.get("montana", {}).get("roca" if bi == -1 else "nieve", {})
		if not d.has(part):
			return _material(maxi(bi, 0), "cliff")
		var m := _flat_material(pack._load_tex(d[part]), part != "body" and part != "top")
		m.texture_repeat = true
		if part != "body" and part != "top":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if part != "foot" and not (part == "lip" and bi >= 0 and wg.biome_ids[bi] == "nieve") else BaseMaterial3D.TRANSPARENCY_ALPHA
			m.alpha_scissor_threshold = 0.45
		_mats[key] = m
	return _mats[key]

## Agua animada del superbloque del bioma (debajo de la textura del chunk).
func _water_material(bi: int) -> StandardMaterial3D:
	var key := "%d|agua" % bi
	if not _mats.has(key):
		var w: Dictionary = ground.water[bi]
		var m := _flat_material(ImageTexture.create_from_image(w["base"]), false)
		var n: int = w["frames"]
		m.texture_repeat = true
		m.uv1_scale = Vector3(1.0 / n, 1, 1)
		if n > 1:
			_water_mats.append([m, n, pack.tiles.get(pack.role_tile(wg.biome_ids[bi], "water"), {}).get("fps", 6.0)])
		_mats[key] = m
	return _mats[key]

func _instantiate(data: Dictionary, surfs: Array, img: Image = null) -> void:
	var cc := Vector2i(data["cx"], data["cz"])
	if chunks.has(cc):
		return
	var node := Node3D.new()
	node.name = "Chunk_%d_%d" % [cc.x, cc.y]
	node.position = Vector3(cc.x * CS - origin_x, 0, cc.y * CS - origin_z)
	var mesh := ArrayMesh.new()
	var tex: ImageTexture = ImageTexture.create_from_image(img) if img != null else null
	for s in surfs:
		if s["v"].is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s["v"]
		arrays[Mesh.ARRAY_TEX_UV] = s["uv"]
		arrays[Mesh.ARRAY_COLOR] = s["c"]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat: StandardMaterial3D
		var role: String = s["role"]
		if role.begins_with("ground"):
			mat = _flat_material(tex, role == "ground_alpha")
		elif role == "ao":
			mat = _ao_material()
		elif role.begins_with("cl:"):
			mat = _cliff_material(s["bi"], role.substr(3))
		elif ground != null and role == "water":
			mat = _water_material(s["bi"])
		else:
			mat = _material(s["bi"], role)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mi)
	add_child(node)
	var entry := {"node": node, "props": {}, "blds": {}, "data": data}
	chunks[cc] = entry
	for p in data["props"]:
		if not is_removed(p["t"]):
			_spawn_prop(entry, p)
	var d: Variant = _d(cc)
	if d != null:
		for t in d["bld"]:
			_spawn_bld(entry, t, d["bld"][t])

func _tile_h(_entry: Dictionary, t: Vector2i) -> float:
	return wg.ground_h(t.x + 0.5, t.y + 0.5)

func _new_actor(id: String, parent: Node3D) -> SpriteActor:
	var a := SpriteActor.new()
	parent.add_child(a)
	a.setup(pack.sprites[id], pack.px_per_m)
	return a

func _spawn_prop(entry: Dictionary, p: Dictionary) -> void:
	var t: Vector2i = p["t"]
	if not pack.sprites.has(p["id"]):
		return
	var cc := chunk_of(t)
	var a := _new_actor(p["id"], entry["node"])
	var y: float = p["y"] if p.has("y") else wg.ground_h(t.x + 0.5 + p["off"].x, t.y + 0.5 + p["off"].y)
	a.position = Vector3(t.x - cc.x * CS + 0.5 + p["off"].x, y, t.y - cc.y * CS + 0.5 + p["off"].y)
	a.yaw = float(wg.hsh(t.x, t.y, 23) % 8) * PI / 4.0
	a.set_meta("kind", p["kind"])
	a.set_meta("tile", t)
	entry["props"][t] = a
	_settle(a, get_hits(t))

func _spawn_bld(entry: Dictionary, t: Vector2i, b: Dictionary) -> void:
	var def: Dictionary = BUILD.get(b["type"], {})
	if def.is_empty() or not pack.sprites.has(def["sprite"]):
		return
	if entry["blds"].has(t):
		return
	var cc := chunk_of(t)
	var a := _new_actor(def["sprite"], entry["node"])
	a.position = Vector3(t.x - cc.x * CS + 0.5, _tile_h(entry, t), t.y - cc.y * CS + 0.5)
	a.set_meta("tile", t)
	entry["blds"][t] = a

## Estado visual estatico de un prop segun los golpes recibidos.
func _settle(a: SpriteActor, hits: int) -> void:
	var kind: String = a.get_meta("kind")
	var hp: int = HARV[kind]["hp"] if HARV.has(kind) else 1
	if hits > 0 and a.has_anim("cracking") and float(hits) / hp >= 0.4:
		a.show_frame("cracking", clampi(int(float(hits) / hp * 4.0), 0, 3))
	else:
		a.play("idle", true, true)

func _prop_entry(t: Vector2i) -> Dictionary:
	var cc := chunk_of(t)
	return chunks.get(cc, {})

func _visual_hit(t: Vector2i, hits: int, removed: bool) -> void:
	var e := _prop_entry(t)
	if e.is_empty() or not e["props"].has(t):
		return
	var a: SpriteActor = e["props"][t]
	if removed:
		e["props"].erase(t)
		var anim := "break" if a.has_anim("break") else ("fall" if a.has_anim("fall") else "")
		if anim != "":
			a.play(anim, false, true)
		else:
			a.fade = 0.4
		a.set_meta("dying", true)
		_dying.append(a)
		return
	var hitanim := "hit" if a.has_anim("hit") else ("shake" if a.has_anim("shake") else "")
	if hitanim != "":
		a.play(hitanim, false, true)
		a.set_meta("settle_hits", hits)
	else:
		_settle(a, hits)

# ------------------------------------------------------------------ bucle
func _process(delta: float) -> void:
	if not started:
		return
	_clock += delta
	for wm in _water_mats:
		var f := int(_clock * float(wm[2])) % int(wm[1])
		wm[0].uv1_offset = Vector3(float(f) / float(wm[1]), 0, 0)
	var ccx := floori(focus_x / CS)
	var ccz := floori(focus_z / CS)
	for cc in chunks:
		if maxi(absi(cc.x - ccx), absi(cc.y - ccz)) > ANIM_R:
			continue
		var e: Dictionary = chunks[cc]
		for t in e["props"]:
			var a: SpriteActor = e["props"][t]
			a.update(delta, cam_yaw)
			if a.finished and a.has_meta("settle_hits"):
				var h: int = a.get_meta("settle_hits")
				a.remove_meta("settle_hits")
				_settle(a, h)
		for t in e["blds"]:
			e["blds"][t].update(delta, cam_yaw)
	for a in _dying.duplicate():
		if not is_instance_valid(a):
			_dying.erase(a)
			continue
		if a.is_queued_for_deletion():
			_dying.erase(a)
			continue
		a.update(delta, cam_yaw)
		if a.fade < 0.0 and a.finished:
			a.fade = 0.4
	if multiplayer.is_server():
		game_time += delta
		_acc_prod += delta
		_acc_regrow += delta
		if _acc_prod >= 1.0:
			_tick_production(_acc_prod)
			_acc_prod = 0.0
		if _acc_regrow >= 5.0:
			_tick_regrow()
			_acc_regrow = 0.0

# ------------------------------------------------------------------ consultas para el cliente
func props_near(x: float, z: float, r: float) -> Array:
	var res: Array = []
	var ccx := floori(x / CS)
	var ccz := floori(z / CS)
	var rc := int(ceil(r / CS))
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			var e: Dictionary = chunks.get(Vector2i(ccx + dx, ccz + dz), {})
			for t in e.get("props", {}):
				var a: SpriteActor = e["props"][t]
				var kind: String = a.get_meta("kind")
				if not HARV.has(kind):
					continue
				var d := Vector2(t.x + 0.5 - x, t.y + 0.5 - z).length()
				if d <= r:
					res.append({"tile": t, "kind": kind, "dist": d, "actor": a, "type": "prop"})
			for t in e.get("blds", {}):
				var d2 := Vector2(t.x + 0.5 - x, t.y + 0.5 - z).length()
				if d2 <= r:
					res.append({"tile": t, "kind": get_bld(t).get("type", ""), "dist": d2, "actor": e["blds"][t], "type": "bld"})
	res.sort_custom(func(a, b): return a["dist"] < b["dist"])
	return res

## Rayo -> punto del terreno. Devuelve [wx, wz, y] en float64 o [] si falla.
func pick_ground(o: Vector3, d: Vector3, ref_y: float) -> Array:
	if wg == null or absf(d.y) < 0.001:
		return []
	var t := (ref_y + 8.0 - o.y) / d.y
	var last_t := t
	for i in 260:
		var p := o + d * t
		var gh := wg.ground_h(p.x + origin_x, p.z + origin_z)
		if p.y <= gh:
			var lo := last_t
			var hi := t
			for k in 6:
				var mid := (lo + hi) * 0.5
				var pm := o + d * mid
				if pm.y <= wg.ground_h(pm.x + origin_x, pm.z + origin_z):
					hi = mid
				else:
					lo = mid
			var pf := o + d * hi
			return [pf.x + origin_x, pf.z + origin_z, pf.y]
		last_t = t
		t += 0.25
	return []

func can_place(type: String, t: Vector2i) -> String:
	if not BUILD.has(type):
		return "Edificio desconocido"
	var lv := wg.level(t.x, t.y)
	if lv >= 1000 or wg.dist0(t.x, t.y) >= wg.d0:
		return "Fuera de zona"
	if wg.is_water_tile(t.x, t.y, lv):
		return "No se puede construir en el agua"
	if wg.ramp_at(t.x, t.y, lv) != WorldGen.NONE_RAMP:
		return "Terreno inclinado"
	if not get_bld(t).is_empty():
		return "Casilla ocupada"
	var p := wg.prop_at(t.x, t.y)
	if not p.is_empty() and not is_removed(t) and HARV.has(p["kind"]):
		return "Hay un recurso en la casilla"
	if wg.dist0(t.x, t.y) < 2.0:
		return "Demasiado cerca del inicio"
	return ""

func has_items(peer_inv: Dictionary, cost: Dictionary) -> bool:
	for k in cost:
		if int(peer_inv.get(k, 0)) < int(cost[k]):
			return false
	return true

func upgrade_cost(b: Dictionary) -> Dictionary:
	var def: Dictionary = BUILD[b["type"]]
	var res := {}
	for k in def["cost"]:
		res[k] = int(ceil(float(def["cost"][k]) * 0.8 * pow(1.7, float(b["level"]))))
	return res

func respawn_point(id: int) -> Vector2:
	for e in all_buildings():
		if e[1]["type"] == "fogata" and e[1]["owner"] == id:
			return Vector2(e[0].x + 0.5, e[0].y + 1.6)
	return Vector2(0.5, 0.5)

# ------------------------------------------------------------------ red: utilidades
func _sender() -> int:
	var s := multiplayer.get_remote_sender_id()
	return 1 if s == 0 else s

func _has_remote() -> bool:
	return multiplayer.has_multiplayer_peer() and not multiplayer.get_peers().is_empty()

## Ejecuta localmente (servidor) y envia a todos los clientes.
func _bc(m: String, args: Array) -> void:
	callv(m, args)
	if _has_remote():
		callv("rpc", [m] + args)

func _to(peer: int, m: String, args: Array) -> void:
	if peer == multiplayer.get_unique_id():
		callv(m, args)
	else:
		callv("rpc_id", [peer, m] + args)

## Peticion cliente -> servidor.
func ask(m: String, args: Array = []) -> void:
	if multiplayer.is_server():
		callv(m, args)
	else:
		callv("rpc_id", [1, m] + args)

func _player_pos(id: int) -> Variant:
	if players_root == null:
		return null
	var p := players_root.get_node_or_null(str(id))
	if p == null:
		return null
	return Vector2(p.px, p.pz)

func _in_range(id: int, tx: int, tz: int, r: float) -> bool:
	var pp: Variant = _player_pos(id)
	if pp == null:
		return false
	return Vector2(tx + 0.5 - pp.x, tz + 0.5 - pp.y).length() <= r

func give(id: int, item: String, n: int, silent: bool = false) -> void:
	var i: Dictionary = inv.get(id, {})
	i[item] = int(i.get(item, 0)) + n
	inv[id] = i
	_to(id, "cl_inv", [i])
	if not silent and n > 0:
		_to(id, "cl_msg", ["+%d %s" % [n, ITEM_NAMES.get(item, item)]])

func take(id: int, cost: Dictionary) -> void:
	var i: Dictionary = inv[id]
	for k in cost:
		i[k] = int(i.get(k, 0)) - int(cost[k])
	_to(id, "cl_inv", [i])

# ------------------------------------------------------------------ red: servidor
@rpc("any_peer", "call_remote", "reliable")
func srv_join(pname: String, color_html: String) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	names[id] = pname
	colors[id] = Color.html(color_html)
	if not inv.has(id):
		inv[id] = saved_inv.get(pname, {}).duplicate(true)
	_to(id, "cl_init", [seed_value, radius, diffs, game_time])
	_to(id, "cl_inv", [inv[id]])
	join_done.emit(id)

@rpc("any_peer", "call_remote", "reliable")
func srv_harvest(tx: int, tz: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_hit.get(id, -10.0)) < hit_cooldown:
		return
	if not _in_range(id, tx, tz, 4.5):
		return
	var t := Vector2i(tx, tz)
	if is_removed(t):
		return
	var p := wg.prop_at(tx, tz)
	if p.is_empty() or not HARV.has(p["kind"]):
		return
	_last_hit[id] = now
	var h: Dictionary = HARV[p["kind"]]
	var pinv: Dictionary = inv.get(id, {})
	var has_tool: bool = h["tool"] != "" and int(pinv.get(h["tool"], 0)) > 0
	if h["need"] and not has_tool:
		_to(id, "cl_msg", ["Necesitas un %s." % ITEM_NAMES[h["tool"]].to_lower()])
		return
	var hits := get_hits(t) + (3 if has_tool else 1)
	var cc := chunk_of(t)
	var d: Dictionary = _d(cc, true)
	if hits >= int(h["hp"]):
		d["rm"][t] = game_time
		d["hits"].erase(t)
		_bc("cl_hit", [tx, tz, hits, true])
		give(id, h["item"], randi_range(h["n"][0], h["n"][1]))
	else:
		d["hits"][t] = hits
		_bc("cl_hit", [tx, tz, hits, false])

@rpc("any_peer", "call_remote", "reliable")
func srv_craft(item: String) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if not TOOLS.has(item):
		return
	var pinv: Dictionary = inv.get(id, {})
	if int(pinv.get(item, 0)) > 0:
		_to(id, "cl_msg", ["Ya tienes %s." % ITEM_NAMES[item].to_lower()])
		return
	if not has_items(pinv, TOOLS[item]["cost"]):
		_to(id, "cl_msg", ["Faltan materiales."])
		return
	take(id, TOOLS[item]["cost"])
	give(id, item, 1, true)
	_to(id, "cl_msg", ["Has fabricado: %s" % ITEM_NAMES[item]])

@rpc("any_peer", "call_remote", "reliable")
func srv_place(type: String, tx: int, tz: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	if not BUILD.has(type):
		return
	var def: Dictionary = BUILD[type]
	var t := Vector2i(tx, tz)
	if not _in_range(id, tx, tz, 10.0):
		_to(id, "cl_msg", ["Demasiado lejos."])
		return
	var why := can_place(type, t)
	if why != "":
		_to(id, "cl_msg", [why])
		return
	if def["req"] != "" and count_buildings(def["req"]) == 0:
		_to(id, "cl_msg", ["Necesitas un %s." % BUILD[def["req"]]["label"].to_lower()])
		return
	if not has_items(inv.get(id, {}), def["cost"]):
		_to(id, "cl_msg", ["Faltan materiales."])
		return
	take(id, def["cost"])
	var b := {"type": type, "level": 1, "owner": id, "stock": 0.0, "items": {}}
	_d(chunk_of(t), true)["bld"][t] = b
	_bc("cl_bld", [tx, tz, b])
	_to(id, "cl_msg", ["Construido: %s" % def["label"]])

@rpc("any_peer", "call_remote", "reliable")
func srv_upgrade(tx: int, tz: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var t := Vector2i(tx, tz)
	var b := get_bld(t)
	if b.is_empty() or not BUILD[b["type"]].has("prod") or not _in_range(id, tx, tz, 6.0):
		return
	if b["level"] >= MAX_LEVEL:
		_to(id, "cl_msg", ["Nivel máximo."])
		return
	var cost := upgrade_cost(b)
	if not has_items(inv.get(id, {}), cost):
		_to(id, "cl_msg", ["Faltan materiales para mejorar."])
		return
	take(id, cost)
	b["level"] += 1
	_bc("cl_bld", [tx, tz, b])
	_to(id, "cl_msg", ["%s mejorado al nivel %d" % [BUILD[b["type"]]["label"], b["level"]]])

@rpc("any_peer", "call_remote", "reliable")
func srv_interact(tx: int, tz: int) -> void:
	if not multiplayer.is_server():
		return
	var id := _sender()
	var t := Vector2i(tx, tz)
	var b := get_bld(t)
	if b.is_empty() or not _in_range(id, tx, tz, 4.5):
		return
	var def: Dictionary = BUILD[b["type"]]
	if def.has("prod"):
		var n := int(b["stock"])
		if n <= 0:
			_to(id, "cl_msg", ["Aún no hay nada que recoger."])
			return
		b["stock"] = float(b["stock"]) - n
		give(id, def["prod"]["item"], n)
		_bc("cl_bld", [tx, tz, b])
	elif b["type"] == "cofre":
		var pinv: Dictionary = inv[id]
		var moved := 0
		var chest: Dictionary = b["items"]
		var has_res := false
		for k in ["madera", "piedra", "bayas", "metal"]:
			if int(pinv.get(k, 0)) > 0:
				has_res = true
		if has_res:
			for k in ["madera", "piedra", "bayas", "metal"]:
				var n2 := int(pinv.get(k, 0))
				if n2 > 0:
					chest[k] = int(chest.get(k, 0)) + n2
					pinv[k] = 0
					moved += n2
			_to(id, "cl_inv", [pinv])
			_to(id, "cl_msg", ["Guardado en el cofre: %d" % moved])
		else:
			for k in chest:
				pinv[k] = int(pinv.get(k, 0)) + int(chest[k])
				moved += int(chest[k])
			b["items"] = {}
			_to(id, "cl_inv", [pinv])
			_to(id, "cl_msg", ["Sacado del cofre: %d" % moved])
		_bc("cl_bld", [tx, tz, b])

@rpc("any_peer", "call_remote", "reliable")
func srv_set_radius(r: float) -> void:
	if not multiplayer.is_server() or _sender() != 1:
		return
	_bc("cl_radius", [r])

func _tick_production(dt: float) -> void:
	for e in all_buildings():
		var b: Dictionary = e[1]
		var def: Dictionary = BUILD.get(b["type"], {})
		if not def.has("prod"):
			continue
		var cap := float(def["prod"]["cap"]) * int(b["level"])
		var before := int(b["stock"])
		b["stock"] = minf(cap, float(b["stock"]) + float(def["prod"]["rate"]) * int(b["level"]) * dt)
		if int(b["stock"]) != before:
			_bc("cl_bld", [e[0].x, e[0].y, b])

func _tick_regrow() -> void:
	for cc in diffs.keys():
		var rm: Dictionary = diffs[cc]["rm"]
		for t in rm.keys():
			var p := wg.prop_at(t.x, t.y)
			var rg: float = 240.0
			if not p.is_empty() and HARV.has(p["kind"]):
				rg = HARV[p["kind"]]["regrow"]
			if game_time - float(rm[t]) >= rg:
				rm.erase(t)
				diffs[cc]["hits"].erase(t)
				_bc("cl_regrow", [t.x, t.y])

# ------------------------------------------------------------------ red: clientes
@rpc("authority", "call_remote", "reliable")
func cl_init(p_seed: int, p_radius: float, p_diffs: Dictionary, p_time: float) -> void:
	if multiplayer.is_server():
		init_received.emit()
		return
	start(p_seed, p_radius, p_diffs, p_time)
	init_received.emit()

@rpc("authority", "call_remote", "reliable")
func cl_hit(tx: int, tz: int, hits: int, removed: bool) -> void:
	var t := Vector2i(tx, tz)
	if not multiplayer.is_server():
		var d: Dictionary = _d(chunk_of(t), true)
		if removed:
			d["rm"][t] = game_time
			d["hits"].erase(t)
		else:
			d["hits"][t] = hits
	_visual_hit(t, hits, removed)

@rpc("authority", "call_remote", "reliable")
func cl_regrow(tx: int, tz: int) -> void:
	var t := Vector2i(tx, tz)
	if not multiplayer.is_server():
		var d: Variant = _d(chunk_of(t))
		if d != null:
			d["rm"].erase(t)
			d["hits"].erase(t)
	var e := _prop_entry(t)
	if not e.is_empty() and not e["props"].has(t):
		var p := wg.prop_at(tx, tz)
		if not p.is_empty():
			_spawn_prop(e, p)

@rpc("authority", "call_remote", "reliable")
func cl_bld(tx: int, tz: int, b: Dictionary) -> void:
	var t := Vector2i(tx, tz)
	if not multiplayer.is_server():
		var d: Dictionary = _d(chunk_of(t), true)
		if b.is_empty():
			d["bld"].erase(t)
		else:
			d["bld"][t] = b
	var e := _prop_entry(t)
	if not e.is_empty() and not b.is_empty():
		_spawn_bld(e, t, b)
	buildings_changed.emit()

@rpc("authority", "call_remote", "reliable")
func cl_inv(i: Dictionary) -> void:
	my_inv = i
	inventory_changed.emit(i)

@rpc("authority", "call_remote", "reliable")
func cl_msg(text: String) -> void:
	message.emit(text)

@rpc("authority", "call_remote", "reliable")
func cl_radius(r: float) -> void:
	apply_radius(r)
	message.emit("Radio del mundo: %d m" % int(r))
