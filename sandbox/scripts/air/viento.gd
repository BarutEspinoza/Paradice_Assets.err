# © 2026 Byleem Codex.
class_name Viento
extends RefCounted
## Viento por altura y cielo en un instante dado: funciones puras de (semilla, hora, lugar), como Weather.

static func _block(w: World, t: float) -> int:
	return Weather.block_at(t - w.clock.zero)

## "despejado", "tormenta"... en ese punto a la hora `t` (game_time).
static func state(w: World, pos: Vector2, t: float) -> String:
	var sky := w.sky
	if not sky.outdoors(pos.x, pos.y):
		return "despejado"
	if sky.forced_state != "":
		return sky.forced_state
	return Weather.state_for(w.seed_value, _block(w, t), Weather.cell_of(pos.x, pos.y), sky.zone(pos.x, pos.y), sky.season_at(pos.x, pos.y))

## m/s. En cada celda y bloque, las tres alturas soplan a rumbos separados: siempre hay donde elegir.
static func at(w: World, data: Dictionary, pos: Vector2, alt: int, t: float) -> Vector2:
	if w.wg == null or not w.sky.outdoors(pos.x, pos.y):
		return Vector2.ZERO
	var v: Dictionary = data["viento"]
	var a := clampi(alt, 0, 3)
	var block := _block(w, t)
	var cell := Weather.cell_of(pos.x, pos.y)
	var base: Vector2 = w.sky.forced_wind.normalized() if w.sky.forced_wind != Vector2.ZERO else Weather.wind_dir_for(w.seed_value, block, cell)
	var side := 1.0 if Weather._rand([w.seed_value, block, cell, "giro"]) < 0.5 else -1.0
	var speed := float(v["vel_ms"][a]) * float(v["segun_clima"][clampi(Weather.wind_for(w.seed_value, block, cell), 0, 2)])
	if state(w, pos, t) == "tormenta":
		speed *= float(v["tormenta"])
	return base.rotated(side * float(v["giro_octavos"][a]) * TAU / 8.0) * speed
