# © 2026 Byleem Codex.
class_name Settings
extends RefCounted
## Ajustes en user://ajustes.cfg: vídeo, escala de la interfaz, volúmenes por bus de audio y progreso del tutorial.

const BUSES := {"general": "Master", "musica": "Musica", "efectos": "Efectos", "ambiente": "Ambiente"}
const DEFAULTS := {
	"video": {"modo": "ventana", "resolucion": "1280x720", "vsync": true, "fps": 144, "escala": 100, "entera": false,
		"efectos": true, "destello": "redondo"},
	"audio": {"general": 80, "musica": 60, "efectos": 90, "ambiente": 70, "silenciar_sin_foco": true},
	"accesibilidad": {"texto": 100, "contraste": false, "sin_destellos": false, "subtitulos": false, "ayuda_apuntado": false},
	"controles": {"teclado": {}, "mando": {}},
	"tutorial": {"activo": true, "paso": "", "terminado": false, "repetido": false},
}
const MODES := ["ventana", "completa", "sin_bordes"]
const RESOLUTIONS := ["1280x720", "1366x768", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
const FPS := [30, 60, 120, 144, 240, 0]
const SCALES := [75, 100, 125, 150, 175, 200]
const TEXT_SIZES := [100, 125, 150]

static var path := "user://ajustes.cfg"      # variable para que las pruebas no toquen los reales
static var data: Dictionary = DEFAULTS.duplicate(true)

static func load_file() -> void:
	data = DEFAULTS.duplicate(true)
	var c := ConfigFile.new()
	if c.load(path) != OK:
		return
	for s in data:
		for k in data[s]:
			var v: Variant = c.get_value(s, k, data[s][k])
			if typeof(v) == typeof(data[s][k]):
				data[s][k] = v
	for dev in ["teclado", "mando"]:
		var d: Variant = data["controles"].get(dev)
		data["controles"][dev] = d if d is Dictionary else {}

static func save_file() -> bool:
	var c := ConfigFile.new()
	for s in data:
		for k in data[s]:
			c.set_value(s, k, data[s][k])
	return c.save(path) == OK

static func ensure_buses() -> void:
	for b in BUSES.values():
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")

static func apply_audio() -> void:
	ensure_buses()
	for k in BUSES:
		var i := AudioServer.get_bus_index(BUSES[k])
		var v := clampi(int(data["audio"][k]), 0, 100) / 100.0
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.0)

static func apply_video() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var v: Dictionary = data["video"]
	var mode: String = v["modo"]
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, mode == "sin_bordes")
	if mode == "completa":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	elif mode == "sin_bordes":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var wh: PackedStringArray = String(v["resolucion"]).split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v["vsync"] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(v["fps"])

static func auto_scale(view: Vector2) -> float:
	return maxf(0.5, minf(view.x / UIKit.BASE.x, view.y / UIKit.BASE.y))

## Factor final de la interfaz para una ventana: el automático por el porcentaje elegido.
static func ui_scale(view: Vector2) -> float:
	var s := auto_scale(view) * int(data["video"]["escala"]) / 100.0
	if data["video"]["entera"]:
		s = floorf(s)
	return clampf(s, 0.5, 4.0)

## Opción de accesibilidad (sí/no).
static func acc(k: String) -> bool:
	return data["accesibilidad"][k]

static func text_scale() -> float:
	return clampi(int(data["accesibilidad"]["texto"]), 100, 150) / 100.0

## Opacidad de un fogonazo: 0 con «rayos sin destellos».
static func flash_alpha(a: float) -> float:
	return 0.0 if acc("sin_destellos") else a
