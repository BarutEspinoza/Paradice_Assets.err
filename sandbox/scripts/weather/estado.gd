# © 2026 Byleem Codex.
class_name Weather
extends RefCounted
## Calendario y clima como funciones puras de (semilla, hora del mundo, lugar): todos los equipos calculan
## lo mismo sin mandar nada por la red. Números en data/clima.json.

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/clima.json"))

const CHAIN := 12    # bloques que se miran atrás para «repite el anterior»

## Estación (0 primavera .. 3 invierno) del día 1, 2, 3...
static func season_of(day: int, days: int) -> int:
	return posmod(floori(float(day - 1) / maxi(days, 1)), 4)

static func season_name(s: int) -> String:
	return data["estaciones"][s]

## Bloque de clima: horas de juego desde las 00:00 del día en que empieza el mundo, de 4 en 4.
static func block_at(t: float) -> int:
	return floori((Clock.START_H + t * 24.0 / Clock.DAY_S) / float(data["bloque_h"]))

static func zone_of(region: int) -> String:
	match region:
		WorldGen.R_SNOW:
			return "fria"
		WorldGen.R_DRY, WorldGen.R_DESERT:
			return "seca"
		WorldGen.R_SWAMP:
			return "pantano"
		WorldGen.R_BEACH, WorldGen.R_SEA:
			return "costa"
		WorldGen.R_MOUNTAIN:
			return "montana"
	return "templada"

static func _rand(parts: Array) -> float:
	var h := hash(parts)
	return float(posmod(h * 2654435761, 1000003)) / 1000003.0

static func pick(weights: Array, r: float) -> int:
	var total := 0.0
	for w in weights:
		total += float(w)
	var x := r * total
	for i in weights.size():
		x -= float(weights[i])
		if x < 0.0:
			return i
	return 0

## Estado del cielo en una celda y bloque ("despejado", "lluvia"...). `season` es la de ese momento.
static func state_for(seed_value: int, block: int, cell: Vector2i, zone: String, season: int) -> String:
	var row: Array = data["prob"][zone][season]
	var b := block
	while b > block - CHAIN and _rand([seed_value, b, cell, "rep"]) < float(data["repite_anterior"]):
		b -= 1
	var i := pick(row, _rand([seed_value, b, cell, "est"]))
	return data["estados"][i]

static func wind_for(seed_value: int, block: int, cell: Vector2i) -> int:
	return pick(data["viento"]["prob"], _rand([seed_value, block, cell, "viento"]))

static func cell_of(x: float, z: float) -> Vector2i:
	var c := float(data["celda_m"])
	return Vector2i(floori(x / c), floori(z / c))

## Temperatura al aire libre, sin abrigo.
static func temperature(zone: String, season: int, state: String, night: bool, wind: int) -> float:
	var t: float = float(data["temperatura"][zone][season])
	var adj: Dictionary = data["ajuste_temperatura"]
	if night:
		t += float(adj["noche"])
	if adj.has(state):
		t += float(adj[state])
	if wind >= 2:
		t += float(adj["viento"])
	return t
