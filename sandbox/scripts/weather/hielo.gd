# © 2026 Byleem Codex.
class_name Hielo
extends Node3D
## Ríos, lagos y charcas helados (hijo de World como «Ice»). No manda nada por red: sale de estación, día, hora y zona,
## así que anfitrión y clientes ven lo mismo. El terreno de la semilla no cambia: solo se puede pisar el agua.
## Helado todo el invierno; el primer día de primavera cruje (grietas) y se rompe por trozos.

signal broke(pos: Vector2)

const AGUA := 0
const FIRME := 1
const CRUJE := 2
const Y := -0.02              # entre el agua (-0,03) y el suelo (-0,01): la orilla se dibuja encima

static var data: Dictionary:
	get:
		return Weather.data["hielo"]

var world: World
var _zones: Dictionary = {}    # casilla -> zona si es agua dulce, "" si no
var _t := 0.0
var _creak_t := 2.0
var _told_day := -1
var _mats: Array = []

func clear() -> void:
	_zones = {}
	_told_day = -1

## Primer día de primavera (tras un invierno) donde está quien mira.
func thawing() -> bool:
	return thawing_at(world.focus_x, world.focus_z)

## En la franja central y bajo tierra no hay invierno, así que tampoco deshielo.
func thawing_at(x: float, z: float) -> bool:
	if world.sky.season_at(x, z) != 0 or not world.sky.outdoors(x, z):
		return false
	var wg := world.wg
	if wg != null and wg.gen >= 3 and absf(world.sky.latitude_at(x, z)) < float(Weather.data["hemisferios"]["central_m"]):
		return false
		return false
	var day := world.clock.day()
	return day > 1 and posmod(day - 1, world.sky.season_days) == 0

func active_at(x: float, z: float) -> bool:
	return world.sky.outdoors(x, z) and (world.sky.season_at(x, z) == 3 or thawing_at(x, z))

## Agua dulce en zona que se hiela (el mar no).
func freezable(tx: int, tz: int) -> bool:
	var t := Vector2i(tx, tz)
	if not _zones.has(t):
		if _zones.size() > 60000:
			_zones.clear()
		var wg := world.wg
		var fresh := wg.is_water_tile(tx, tz, wg.level(tx, tz)) and (wg.gen < 2 or wg.sample2(tx, tz).y != WorldGen.W_SEA)
		_zones[t] = world.sky.zone(tx + 0.5, tz + 0.5) if fresh else ""
	return _zones[t] in data["zonas"]

## Horas desde las 06:00 del día del deshielo a las que se rompe el trozo de esa casilla.
func break_hour(tx: int, tz: int) -> float:
	var b := float(data["bloque_m"])
	var r := Weather._rand([world.seed_value, world.clock.day(), floori(tx / b), floori(tz / b), "hielo"])
	return lerpf(float(data["rompe_desde_h"]), float(data["rompe_hasta_h"]), r)

func state_at(tx: int, tz: int) -> int:
	if world.wg == null or not active_at(tx + 0.5, tz + 0.5) or not freezable(tx, tz):
		return AGUA
	if world.sky.season_at(tx + 0.5, tz + 0.5) == 3:
		return FIRME
	return CRUJE if fposmod(world.hora - Clock.DAWN, 24.0) < break_hour(tx, tz) else AGUA

## Se puede pisar (lo consulta WorldGen.frozen).
func solid_tile(tx: int, tz: int) -> bool:
	return state_at(tx, tz) != AGUA

# ------------------------------------------------------------------ dibujo y sonido
func _process(delta: float) -> void:
	if world == null or not world.started or world.wg == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.3
	refresh()
	_creak(0.3)

## Rehace el hielo de los chunks cargados que hayan cambiado. `budget`: chunks nuevos que se examinan de una vez.
func refresh(budget: int = 8) -> void:
	var focus := Vector2(world.focus_x, world.focus_z)
	var crash := Vector2.INF
	for cc in world.chunks:
		var e: Dictionary = world.chunks[cc]
		# se miran los dos bordes del chunk: la franja central puede partirlo
		var cx: float = (e["data"]["cx"] + 0.5) * WorldGen.CS
		var cz: float = e["data"]["cz"] * WorldGen.CS
		if not (active_at(cx, cz + 0.5) or active_at(cx, cz + WorldGen.CS - 0.5)):
			if e.has("ice_s"):
				_draw(e, [], PackedByteArray())
				e.erase("ice_s")
			continue
		if not e.has("ice_c"):
			if budget <= 0:
				continue
			budget -= 1
			e["ice_c"] = _candidates(e["data"])
		var list: Array = e["ice_c"]
		var s := PackedByteArray()
		for c in list:
			s.append(state_at(c.x, c.y))
		var old: PackedByteArray = e.get("ice_s", PackedByteArray())
		if e.has("ice_s") and old == s:
			continue
		for i in old.size():
			var at := Vector2(list[i].x + 0.5, list[i].y + 0.5)
			if old[i] != AGUA and s[i] == AGUA and at.distance_to(focus) < 30.0 and at.distance_to(focus) < crash.distance_to(focus):
				crash = at
		e["ice_s"] = s
		_draw(e, list, s)
	if crash != Vector2.INF:
		_sound(crash)
		broke.emit(crash)

func _candidates(d: Dictionary) -> Array:
	var res: Array = []
	for j in WorldGen.CS:
		for i in WorldGen.CS:
			var k := (i + WorldGen.PAD) + (j + WorldGen.PAD) * WorldGen.W
			var tx: int = d["cx"] * WorldGen.CS + i
			var tz: int = d["cz"] * WorldGen.CS + j
			# atajo: en la v2 solo las regiones de nieve y montaña se hielan
			if d["wt"][k] == 1 and (not d.has("reg") or d["reg"][k] in [WorldGen.R_SNOW, WorldGen.R_MOUNTAIN, 10]) and freezable(tx, tz):
				res.append(Vector2i(tx, tz))
	return res

func _sound(pos: Vector2) -> void:
	var s: Node = Sfx.n()
	if s.has_method("hielo"):
		s.hielo(pos)

## Crujidos cerca del jugador mientras dura el deshielo.
func _creak(dt: float) -> void:
	if not thawing():
		return
	var focus := Vector2(world.focus_x, world.focus_z)
	var near: Array = []
	for dz in range(-12, 13, 2):
		for dx in range(-12, 13, 2):
			var t := Vector2i(floori(focus.x) + dx, floori(focus.y) + dz)
			if state_at(t.x, t.y) == CRUJE:
				near.append(t)
	if near.is_empty():
		return
	if _told_day != world.clock.day():
		_told_day = world.clock.day()
		world.message.emit("El hielo cruje: ha empezado el deshielo. Sal de ahí.")
	_creak_t -= dt
	if _creak_t <= 0.0:
		_creak_t = randf_range(3.0, 7.0)
		var t: Vector2i = near.pick_random()
		_sound(Vector2(t.x + 0.5, t.y + 0.5))

## Malla del hielo de un chunk: una superficie lisa y otra agrietada.
func _draw(e: Dictionary, list: Array, s: PackedByteArray) -> void:
	if e.has("ice_n"):
		e["ice_n"].queue_free()
		e.erase("ice_n")
	var v := [PackedVector3Array(), PackedVector3Array()]
	var uv := [PackedVector2Array(), PackedVector2Array()]
	for n in list.size():
		if s[n] == AGUA:
			continue
		var t: Vector2i = list[n]
		var k: int = s[n] - 1
		var at := Vector2(posmod(t.x, WorldGen.CS), posmod(t.y, WorldGen.CS))
		var cell := Vector2(posmod(t.x, 4), posmod(t.y, 4))
		for c in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			v[k].append(Vector3(at.x + c.x, Y, at.y + c.y))
			uv[k].append((cell + c) / 4.0)
	if v[0].is_empty() and v[1].is_empty():
		return
	if _mats.is_empty():
		_mats = [_material(false), _material(true)]
	var mesh := ArrayMesh.new()
	for k in 2:
		if v[k].is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v[k]
		arrays[Mesh.ARRAY_TEX_UV] = uv[k]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[k])
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e["node"].add_child(mi)
	e["ice_n"] = mi

## Textura de 4×4 m a 24 px por metro, hecha en código (repetible).
static func _material(cracked: bool) -> StandardMaterial3D:
	const S := 96
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var img := Image.create_empty(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color("a4cbe4"))
	var put := func(x: int, y: int, c: Color): img.set_pixel(posmod(x, S), posmod(y, S), c)
	for i in 60:      # manchas de escarcha
		var p := Vector2i(rng.randi() % S, rng.randi() % S)
		for y in rng.randi_range(2, 5):
			for x in rng.randi_range(5, 14):
				put.call(p.x + x + y, p.y + y, Color("bcdcee"))
	for i in 26:      # reflejos en diagonal
		var p := Vector2i(rng.randi() % S, rng.randi() % S)
		for n in rng.randi_range(5, 12):
			put.call(p.x + n, p.y - n / 2, Color("e6f4fc"))
	if cracked:
		for i in 14:
			var p := Vector2(rng.randf() * S, rng.randf() * S)
			var a := rng.randf() * TAU
			for n in rng.randi_range(14, 34):
				a += rng.randf_range(-0.7, 0.7)
				p += Vector2.from_angle(a)
				put.call(int(p.x), int(p.y), Color("24486e"))
				put.call(int(p.x) + 1, int(p.y), Color("e6f4fc"))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_texture = ImageTexture.create_from_image(img)
	return m
