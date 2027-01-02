# © 2026 Byleem Codex.
class_name SettingsMenu
extends UIScreen
## Ajustes: vídeo, audio, controles e idioma (bocetos 05, 06 y 07). Se usa en el título y en la pausa.

const TABS := [["Vídeo", 68], ["Audio", 68], ["Controles", 104], ["Accesibilidad", 134], ["Idioma", 76]]
const VIDEO_ROWS := ["modo", "resolucion", "vsync", "fps", "escala", "entera", "efectos", "destello"]
const AUDIO_ROWS := [["Volumen general", "general"], ["Música", "musica"], ["Efectos", "efectos"], ["Ambiente", "ambiente"]]

var main: Node
var tab := 0
var done: Callable
var _bg := ""
var _before: Dictionary = {}
var _marks: Dictionary = {}
var _focus := "tab0"
var controls: ControlsScreen

func open(p_main: Node, bg: String, on_back: Callable) -> void:
	main = p_main
	done = on_back
	_bg = bg
	_before = Settings.data["video"].duplicate()
	_build()

func _build() -> void:
	clear()
	_marks = {}
	backdrop(_bg, 0.55)
	var h := 530.0 if tab == 2 else 560.0
	var p := UIKit.panel(canvas, 240, 74, 800, h, "Ajustes")
	UIKit.rect(p, 22, 69, 756, 3, UIKit.flat(Color("6d4526")))
	var x := 22.0
	for i in TABS.size():
		var b := UIKit.button(p, TABS[i][0], x, 32, TABS[i][1], 38, _set_tab.bind(i))
		var sb := UIKit.flat(Color("fbf0cf") if i == tab else Color("c9a671"), Color("6d4526"), 3)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			b.add_theme_color_override(k, UIKit.INK)
		b.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
		_marks["tab%d" % i] = b
		x += TABS[i][1] + 5
	UIHints.make(p, [["Q E", "LB RB", "pestaña"]], 36, 280).position = Vector2(505, 38)
	p.get_child(p.get_child_count() - 1).modulate = Color(0.75, 0.62, 0.45)
	match tab:
		0: _video(p)
		1: _audio(p)
		2: _controls(p)
		3: _access(p)
		4:
			UIKit.label(p, "Idioma", 30, 100, 18)
			UIKit.button(p, "Español", 368, 94, 400, 36, Callable(), "verde", 14)
			UIKit.label(p, "De momento el juego solo está en español.", 30, 148, 13, UIKit.MUTED)
	var fy := h - 57.0
	_marks["volver"] = UIKit.button(p, "Volver", 22, fy, 130, 38, back)
	if tab == 0:
		UIKit.label(p, "Al cambiar la pantalla: ¿Conservar? (10 s, vuelve solo)", 162, fy + 12, 12, UIKit.MUTED, 340, HORIZONTAL_ALIGNMENT_CENTER)
	if tab != 4:
		_marks["reset"] = UIKit.button(p, "Restablecer", 508, fy, 130, 38, _reset)
		_marks["aplicar"] = UIKit.button(p, "Aplicar", 648, fy, 130, 38, apply, "verde")
	UIHints.make(canvas, [["Enter", "A", "Cambiar"], ["Esc", "B", "Volver"], ["F11", "", "Ventana / completa"]])
	first = _marks.get(_focus, _marks["tab%d" % tab])
	focus_first.call_deferred()

func _set_tab(i: int) -> void:
	tab = i
	_focus = "tab%d" % i
	_build()

func _row(p: Control, i: int, text: String, y0: float, step: float) -> float:
	var y := y0 + i * step
	UIKit.label(p, text, 30, y - 11, 18)
	return y

func _video(p: Control) -> void:
	var v: Dictionary = Settings.data["video"]
	var names := ["Modo de pantalla", "Resolución", "Sincronización vertical", "Límite de FPS", "Escala de la interfaz", "Píxel perfecto (escala entera)", "Efectos de luz y hierba", "Brillo de las luces"]
	for i in names.size():
		var y := _row(p, i, names[i], 105, 44)
		var key: String = VIDEO_ROWS[i]
		match key:
			"modo":
				var labels := ["Ventana", "Pantalla completa", "Sin bordes"]
				var bx := 368.0
				for j in 3:
					var w: float = [120.0, 152.0, 120.0][j]
					_choice(p, "modo%d" % j, labels[j], bx, y, w, v["modo"] == Settings.MODES[j], _set_video.bind("modo", Settings.MODES[j], "modo%d" % j))
					bx += w + 4
			"destello":
				for j in 2:
					_choice(p, "destello%d" % j, ["Redondo", "Anamórfico"][j], 368.0 + j * 202, y, 198,
						v[key] == ["redondo", "anamorfico"][j], _set_video.bind(key, ["redondo", "anamorfico"][j], "destello%d" % j))
			"vsync", "entera", "efectos":
				for j in 2:
					_choice(p, "%s%d" % [key, j], ["Sí", "No"][j], 368.0 + j * 202, y, 198, v[key] == (j == 0), _set_video.bind(key, j == 0, "%s%d" % [key, j]))
			_:
				var view: Vector2 = get_viewport().get_visible_rect().size
				var text := ""
				if key == "resolucion":
					text = String(v[key]).replace("x", " × ")
				elif key == "fps":
					text = "Sin límite" if int(v[key]) == 0 else str(v[key])
				else:
					text = "%d %% (auto: %d %% en %dp)" % [v[key], roundi(Settings.auto_scale(view) * 100), int(view.y)]
				_stepper(p, key, text, y, _step_video.bind(key))

func _choice(p: Control, id: String, text: String, x: float, y: float, w: float, on: bool, cb: Callable) -> void:
	_marks[id] = UIKit.button(p, text, x, y - 18, w, 36, cb, "verde" if on else "no", 14)

func _stepper(p: Control, id: String, text: String, y: float, cb: Callable) -> void:
	_marks[id + "<"] = UIKit.button(p, "<", 368, y - 18, 34, 36, cb.bind(-1), "", 14)
	var box := UIKit.rect(p, 410, y - 19, 316, 38, UIKit.flat(Color("fbf0cf"), Color("6d4526"), 3))
	UIKit.label(box, text, 0, 9, 14, Color("2c1a0e"), 316, HORIZONTAL_ALIGNMENT_CENTER)
	_marks[id + ">"] = UIKit.button(p, ">", 734, y - 18, 34, 36, cb.bind(1), "", 14)

func _set_video(key: String, value: Variant, focus: String) -> void:
	Settings.data["video"][key] = value
	_focus = focus
	_build()

func _step_video(d: int, key: String) -> void:
	var list: Array = {"resolucion": Settings.RESOLUTIONS, "fps": Settings.FPS, "escala": Settings.SCALES}[key]
	var v: Dictionary = Settings.data["video"]
	var i := maxi(list.find(v[key]), 0)
	_set_video(key, list[posmod(i + d, list.size())], key + (">" if d > 0 else "<"))

func _audio(p: Control) -> void:
	var a: Dictionary = Settings.data["audio"]
	for i in AUDIO_ROWS.size():
		var y := _row(p, i, AUDIO_ROWS[i][0], 109, 51)
		var key: String = AUDIO_ROWS[i][1]
		_marks[key + "<"] = UIKit.button(p, "<", 368, y - 17, 34, 34, step_volume.bind(key, -10), "", 14)
		var bar := UIKit.rect(p, 410, y - 12, 316, 24, UIKit.flat(Color("3a2416"), Color("241409"), 3))
		var w := 310.0 * int(a[key]) / 100.0
		UIKit.rect(bar, 3, 3, w, 18, UIKit.flat(Color("7ca83c")))
		UIKit.rect(bar, 3, 3, w, 3, UIKit.flat(Color("a8d060")))
		var l := UIKit.label(bar, "%d %%" % a[key], 0, 4, 13, Color.WHITE, 316, HORIZONTAL_ALIGNMENT_CENTER)
		UIKit.outline(l)
		_marks[key + ">"] = UIKit.button(p, ">", 734, y - 17, 34, 34, step_volume.bind(key, 10), "", 14)
	var y2 := _row(p, 4, "Silenciar al perder el foco", 109, 51)
	for j in 2:
		_choice(p, "foco%d" % j, ["Sí", "No"][j], 368.0 + j * 202, y2, 198, a["silenciar_sin_foco"] == (j == 0), func():
			a["silenciar_sin_foco"] = j == 0
			_focus = "foco%d" % j
			_build())

func step_volume(key: String, d: int) -> void:
	var a: Dictionary = Settings.data["audio"]
	a[key] = clampi(int(a[key]) + d, 0, 100)
	Settings.apply_audio()
	_focus = key + (">" if d > 0 else "<")
	_build()

func _controls(p: Control) -> void:
	controls = ControlsScreen.new()
	p.add_child(controls)
	controls.open(self)
	controls.changed.connect(_refresh_hud)

func _access(p: Control) -> void:
	var a: Dictionary = Settings.data["accesibilidad"]
	var rows := [["texto", "Tamaño del texto"], ["contraste", "Alto contraste"], ["sin_destellos", "Rayos sin destellos"],
		["subtitulos", "Subtítulos de sonidos"], ["ayuda_apuntado", "Ayuda de apuntado"]]
	for i in rows.size():
		var y := _row(p, i, rows[i][1], 109, 60)
		var key: String = rows[i][0]
		if key == "texto":
			_stepper(p, key, "%d %%" % a[key], y, func(d):
				var list := Settings.TEXT_SIZES
				set_access(key, list[clampi(list.find(a[key]) + d, 0, list.size() - 1)], key + (">" if d > 0 else "<")))
		else:
			for j in 2:
				_choice(p, "%s%d" % [key, j], ["Sí", "No"][j], 368.0 + j * 202, y, 198, a[key] == (j == 0), set_access.bind(key, j == 0, "%s%d" % [key, j]))
	_tutorial_row(p, _row(p, rows.size(), "Tutorial", 109, 60))

## Ver o no el tutorial, y empezarlo de nuevo.
func _tutorial_row(p: Control, y: float) -> void:
	var on: bool = Settings.data["tutorial"]["activo"]
	for j in 2:
		_choice(p, "tutorial%d" % j, ["Sí", "No"][j], 368.0 + j * 100, y, 96, on == (j == 0), func():
			if main != null:
				main.tutorial.set_enabled(j == 0)
				_focus = "tutorial%d" % j
				_build())
	_choice(p, "repetir", "Repetir", 572.0, y, 196, false, func():
		if main != null:
			main.tutorial.restart()
			_focus = "repetir"
			_build())

func set_access(key: String, value: Variant, focus: String = "") -> void:
	Settings.data["accesibilidad"][key] = value
	Settings.save_file()
	UIKit.refresh_theme()
	_refresh_hud()
	_focus = focus
	_build()

func _refresh_hud() -> void:
	if main != null:
		main.hud.apply_access()

func _reset() -> void:
	match tab:
		2:
			Bindings.reset()
			Settings.save_file()
		3:
			Settings.data["accesibilidad"] = Settings.DEFAULTS["accesibilidad"].duplicate(true)
			Settings.save_file()
			UIKit.refresh_theme()
		_:
			var sec := "video" if tab == 0 else "audio"
			Settings.data[sec] = Settings.DEFAULTS[sec].duplicate(true)
			Settings.apply_audio()
	_refresh_hud()
	_focus = "reset"
	_build()

## Aplica y guarda. Si cambia la ventana pide confirmar (10 s).
func apply() -> void:
	var v: Dictionary = Settings.data["video"]
	var window_changed: bool = v["modo"] != _before["modo"] or v["resolucion"] != _before["resolucion"]
	var old := _before.duplicate()
	Settings.apply_video()
	Settings.apply_audio()
	Settings.save_file()
	_before = v.duplicate()
	if main != null:
		main.hud.apply_scale()
	if window_changed and DisplayServer.get_name() != "headless":
		confirm("¿Conservar la pantalla? Vuelve sola en 10 segundos.", func(): pass, 10.0, func():
			Settings.data["video"] = old
			_before = old.duplicate()
			Settings.apply_video()
			Settings.save_file()
			main.hud.apply_scale()
			_build())

func back() -> void:
	if dismiss_confirm():
		return
	# los cambios de vídeo sin aplicar se descartan; el audio se oye al momento y se conserva
	Settings.data["video"] = _before.duplicate()
	Settings.save_file()
	done.call()

func handle(ev: InputEvent) -> bool:
	var key: int = ev.physical_keycode if ev is InputEventKey else 0
	var btn: int = ev.button_index if ev is InputEventJoypadButton else -1
	if key == KEY_Q or btn == JOY_BUTTON_LEFT_SHOULDER:
		_set_tab(posmod(tab - 1, TABS.size()))
	elif key == KEY_E or btn == JOY_BUTTON_RIGHT_SHOULDER:
		_set_tab(posmod(tab + 1, TABS.size()))
	else:
		return false
	return true
