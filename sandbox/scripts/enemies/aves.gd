# © 2026 Byleem Codex.
extends Node3D
## Aves migratorias (hijo de World). Solo dibujo: no se cazan, no chocan y no mandan nada por la red. Las bandadas
## son una función pura de (semilla, hora del mundo, lugar, estación), así que todos ven las mismas.
## En el sur van al revés; en la franja central se quedan todo el año; bajo tierra y en el fondo no hay.
## Primavera: llegan hacia el norte el primer día y se quedan. Otoño: se van hacia el sur en la primera mitad.
## Invierno: no hay. De noche y con tormenta o ventisca no vuelan.

const DIR := "res://pack/enemies/"
const CELL := 32.0             # m: cada celda sortea una bandada por ventana
const WINDOW := 24.0           # s que dura el paso de una bandada
const SPEED := 5.0             # m/s
const HEIGHT := 5.5            # m sobre el suelo
const REACH := 3               # celdas alrededor del foco
const POOL := 32               # tope de aves dibujadas
const PROB := {"estancia": 0.10, "vuelven": 0.25, "se_van": 0.25}

var world: World
var force_draw := false         # pruebas y capturas; sin ello solo dibuja quien tiene pantalla
var _actors: Array = []
var _info: Dictionary = {}

## "vuelven", "estancia", "se_van" o "" (no hay aves). `day_in` cuenta desde 0 dentro de la estación.
static func mode_of(season: int, day_in: int, season_days: int) -> String:
	match season:
		0:
			return "vuelven" if day_in == 0 else "estancia"
		1:
			return "estancia"
		2:
			return "se_van" if day_in < ceili(season_days / 2.0) else ""
	return ""

## Aves cerca de `center` en el segundo `t`: [{pos, alto, yaw, fotograma, alfa, dist}], las más cercanas primero.
static func birds_at(seed_value: int, t: float, mode: String, center: Vector2, south := false) -> Array:
	var res: Array = []
	if mode == "":
		return res
	var base := Vector2i(floori(center.x / CELL), floori(center.y / CELL))
	for dz in range(-REACH, REACH + 1):
		for dx in range(-REACH, REACH + 1):
			var cell := base + Vector2i(dx, dz)
			var at := t + Weather._rand([seed_value, cell, "fase"]) * WINDOW
			var w := floori(at / WINDOW)
			if Weather._rand([seed_value, cell, w, mode]) >= float(PROB[mode]):
				continue
			# rumbo: el norte es -Z
			var a := Weather._rand([seed_value, cell, w, "rumbo"])
			var angle := a * TAU
			if mode == "vuelven":
				angle = PI + (a - 0.5) * 0.4
			elif mode == "se_van":
				angle = (a - 0.5) * 0.4
			if south and mode != "estancia":
				angle += PI
			var dir := Vector2(sin(angle), cos(angle))
			var u := at - w * WINDOW
			var head := (Vector2(cell) + Vector2(Weather._rand([seed_value, cell, w, "x"]), Weather._rand([seed_value, cell, w, "z"]))) * CELL \
					+ dir * SPEED * (u - WINDOW / 2.0)
			var n := 3 + int(Weather._rand([seed_value, cell, w, "n"]) * 3.0) + (0 if mode == "estancia" else 2)
			var alpha := clampf(minf(u, WINDOW - u) / 2.0, 0.0, 1.0)
			for i in n:
				# formación en V, con un balanceo leve
				var rank := (i + 1) / 2
				var side := (1.0 if i % 2 == 1 else -1.0) * rank
				var pos := head - dir * rank * 0.9 + dir.orthogonal() * side * 0.7
				res.append({"pos": pos, "alto": HEIGHT + 0.15 * sin(t * 2.0 + i * 1.3), "yaw": atan2(dir.x, dir.y),
						"fotograma": posmod(int(t * 8.0 + i * 1.7), 4), "alfa": alpha, "dist": pos.distance_to(center)})
	res.sort_custom(func(p, q): return p["dist"] < q["dist"])
	return res.slice(0, POOL)

## Las que se ven ahora en este equipo.
func current(center: Vector2) -> Array:
	if world == null or not world.started or Clock.is_night(world.hora) or not world.sky.outdoors(center.x, center.y):
		return []
	if world.sky.state(center.x, center.y) in ["tormenta", "ventisca"]:
		return []
	var days: int = world.sky.season_days
	var day := world.clock.day()
	var mode := mode_of(world.sky.season_at(center.x, center.y), posmod(day - 1, days), days)
	var latitude: float = world.sky.latitude_at(center.x, center.y)
	if world.wg.gen >= 3 and absf(latitude) < float(Weather.data["hemisferios"]["central_m"]):
		mode = "estancia"
	return birds_at(world.seed_value, world.game_time - world.clock.zero, mode, center, latitude > 0.0)

func _process(_delta: float) -> void:
	var main: Node = world.get_parent() if world != null else null
	if world == null or not world.started or (not force_draw and (main == null or main.get("render_enabled") != true)):
		visible = false
		return
	visible = true
	var center := Vector2(world.focus_x, world.focus_z)
	var list := current(center)
	for i in maxi(list.size(), _actors.size()):
		if i >= list.size():
			_actors[i].visible = false
			continue
		if i >= _actors.size():
			_actors.append(_make())
		var b: Dictionary = list[i]
		var a: SpriteActor = _actors[i]
		var pos: Vector2 = b["pos"]
		a.visible = true
		a.position = Vector3(pos.x - world.origin_x, world.wg.ground_h(pos.x, pos.y) + float(b["alto"]), pos.y - world.origin_z)
		a.yaw = b["yaw"]
		a.spr.modulate.a = b["alfa"]
		a.show_frame("volar", b["fotograma"])
		a.update(0.0, world.cam_yaw)

func _make() -> SpriteActor:
	var pack := PackDB.get_instance()
	if _info.is_empty():
		var sp: Dictionary = EnemySheets.data["especies"]["ave"]
		var img := Image.new()
		if img.load(ProjectSettings.globalize_path(DIR + sp["animaciones"]["volar"]["hoja"])) != OK:
			push_error("No se pudo cargar la hoja del ave")
			img = Image.create_empty(4, 8, false, Image.FORMAT_RGBA8)
		_info = {"id": "fauna_ave", "tex": ImageTexture.create_from_image(img), "views": 8,
				"frame_w": int(sp["cuadro"][0]), "frame_h": int(sp["cuadro"][1]), "anchor_px": sp["ancla"],
				"scale": pack.px_per_m / float(EnemySheets.data["px_por_m"]),
				"anims": {"volar": {"row": 0, "frames": 4, "fps": 8.0}}}
	var a := SpriteActor.new()
	add_child(a)
	a.setup(_info, pack.px_per_m)
	return a
