# © 2026 Byleem Codex.
extends Control
## Reloj junto al minimapa: sol o luna, hora y día. Lo crea Lights (scripts/light.gd); se coloca solo a la izquierda del mapa.

const SIZE := Vector2(124, 76)
const SEASONS := ["Primav.", "Verano", "Otoño", "Invierno"]
const SEASON_COL := [Color("ff9cc4"), Color("ffd84a"), Color("e8761f"), Color("bfe0ff")]
## iconos de 7×7 (estación: flor, sol, hoja, copo); "o" color principal, "x" secundario
const SEASON_ICON := [
	[".oo.oo.", "ooooooo", "ooxxxoo", ".oxxxo.", "ooxxxoo", "ooooooo", ".oo.oo."],
	["o..o..o", ".o.o.o.", "..ooo..", "ooooooo", "..ooo..", ".o.o.o.", "o..o..o"],
	["....ooo", "..ooooo", ".oooxoo", ".ooxooo", "ooxooo.", ".xooo..", "x......"],
	["...o...", ".o.o.o.", "..ooo..", "ooooooo", "..ooo..", ".o.o.o.", "...o..."],
]
## tiempo: "o" nube o sol, "x" lo que cae o sopla
const WEATHER_ICON := {
	"despejado": ["..ooo..", ".ooooo.", "ooooooo", "ooooooo", "ooooooo", ".ooooo.", "..ooo.."],
	"nublado": [".......", "..ooo..", ".ooooo.", "ooooooo", "ooooooo", ".......", "......."],
	"lluvia": ["..ooo..", ".ooooo.", "ooooooo", ".......", "x..x..x", ".x..x..", "......."],
	"tormenta": ["..ooo..", "ooooooo", "ooooooo", "...xx..", "..xx...", "...xx..", "..x...."],
	"niebla": [".......", "ooooo..", ".......", "..ooooo", ".......", "ooooo..", "......."],
	"nieve": ["..ooo..", ".ooooo.", "ooooooo", ".......", ".x...x.", "...x...", ".x...x."],
	"ventisca": ["xxxxx..", "......x", ".o.xxx.", ".......", "xxxxxx.", "..o...o", "xxx...."],
}
const SUN := [
	"....o....",
	".o..o..o.",
	"..o...o..",
	"...ooo...",
	"oo.ooo.oo",
	"...ooo...",
	"..o...o..",
	".o..o..o.",
	"....o....",
]
const MOON := [
	"...ooo...",
	".ooo.....",
	".oo......",
	"ooo......",
	"ooo......",
	"oooo.....",
	".oooo..o.",
	".ooooooo.",
	"...oooo..",
]

var world: World
var minimap: Control
var _shown := ""

func _init() -> void:
	name = "ClockWidget"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SIZE

static func time_text(h: float) -> String:
	var mins := int(h * 60.0) % 1440
	return "%02d:%02d" % [mins / 60, mins % 60]

func _process(_d: float) -> void:
	if world == null or minimap == null:
		return
	visible = world.started and minimap.visible
	# el marco del mapa sobresale 7 px
	position = minimap.position + Vector2(-SIZE.x - 15.0, -7.0)
	var t := "%s|%d|%s|%d|%s" % [time_text(world.hora), world.clock.day(), Clock.is_dusk(world.hora), season(), weather()]
	if t != _shown:
		_shown = t
		queue_redraw()

## Estación donde está quien mira; -1 si ahí no hay (bajo tierra e interiores).
func season() -> int:
	return world.sky.season_at(world.focus_x, world.focus_z) if world.sky.has_season(world.focus_x, world.focus_z) else -1

func weather() -> String:
	return world.sky.state(world.focus_x, world.focus_z)

func _icon(art: Array, at: Vector2, col: Color, col2: Color) -> void:
	for y in art.size():
		for x in art[y].length():
			if art[y][x] != ".":
				draw_rect(Rect2(at + Vector2(x, y) * 2.0, Vector2(2, 2)), col if art[y][x] == "o" else col2)

func _draw() -> void:
	if world == null:
		return
	var h := world.hora
	var night := Clock.is_night(h)
	var dusk := Clock.is_dusk(h)
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("8b5830"))
	draw_rect(Rect2(Vector2(3, 3), SIZE - Vector2(6, 6)), Color("3a2416"))
	draw_rect(Rect2(8, 9, 34, 34), Color("1c2546") if night else (Color("8a3f24") if dusk else Color("3c7cc4")))
	var icon: Array = MOON if night else SUN
	var col := Color("dfe8ff") if night else (Color("ffac4a") if dusk else UIKit.GOLD)
	for y in icon.size():
		for x in icon[y].length():
			if icon[y][x] == "o":
				draw_rect(Rect2(11.5 + x * 3, 12.5 + y * 3, 3, 3), col)
	var f := UIKit.font()
	draw_string(f, Vector2(50, 26), time_text(h), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UIKit.CREAM)
	draw_string(f, Vector2(50, 43), "Día %d" % world.clock.day(), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("ffac4a") if dusk else UIKit.LIGHT)
	# estación (icono y nombre) y tiempo (icono)
	var se := season()
	if se < 0:
		return
	_icon(SEASON_ICON[se], Vector2(12, 53), SEASON_COL[se], Color("ffe27a") if se == 0 else Color("7a4a1c"))
	draw_string(f, Vector2(31, 65), SEASONS[se], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, SEASON_COL[se])
	if not world.sky.outdoors(world.focus_x, world.focus_z):
		return
	var st := weather()
	draw_rect(Rect2(97, 49, 20, 20), Color("1c2546"))
	var cloud := Color(UIKit.GOLD) if st == "despejado" else Color("c8d2e4")
	var falls := Color("ffd84a") if st == "tormenta" else (Color("6cb4ff") if st == "lluvia" else Color.WHITE)
	_icon(WEATHER_ICON.get(st, WEATHER_ICON["despejado"]), Vector2(100, 52), cloud, falls)
