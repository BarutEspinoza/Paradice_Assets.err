# © 2026 Byleem Codex.
class_name PauseScreen
extends UIScreen
## Menú de pausa (boceto 15) con las ayudas de prueba y el «modo prueba de economía».

var hud: HUD
var main: Node
var log_btn: Button
var sub := ""                      # "", "ajustes" o "logros"
var _settings: SettingsMenu

func open() -> void:
	sub = ""
	_build()
	visible = true

func _build() -> void:
	clear()
	_settings = null
	backdrop("", 0.55)
	var p := UIKit.panel(canvas, 470, 118, 340, 462, "Pausa")
	first = UIKit.button(p, "Continuar", 22, 30, 296, 46, func(): hud.resume_pressed.emit(), "", 20)
	var y := 86.0
	var save := UIKit.button(p, "Guardar partida" + ("" if InputHints.gamepad else "  [%s]" % InputHints.kb("F5")), 22, y, 296, 38, func(): hud.save_pressed.emit())
	save.name = "guardar"
	UIKit.button(p, "Ajustes", 22, y + 45, 145, 38, open_settings)
	UIKit.button(p, "Logros", 173, y + 45, 145, 38, open_achievements)
	UIKit.button(p, "Ayuda y controles" + ("" if InputHints.gamepad else "  [%s]" % InputHints.kb("F1")), 22, y + 90, 296, 38, func():
		hud.resume_pressed.emit()
		hud.help_lbl.visible = true)
	var mp := UIKit.button(p, "Abrir a multijugador", 22, y + 135, 296, 38, func(): main.open_to_lan())
	mp.disabled = main != null and (main.is_host or main.world_name == "" or not main.multiplayer.is_server())
	UIKit.button(p, "Salir al título", 22, y + 180, 296, 38, func(): hud.exit_pressed.emit(), "rojo")
	var info := "En multijugador el mundo no se detiene."
	if main != null and main.world_name != "":
		info = "%s · guardado hace %d min\n%s" % [main.world_name, int(main.save_age() / 60.0), info]
	UIKit.label(p, info, 22, 306, 13, UIKit.MUTED, 296, HORIZONTAL_ALIGNMENT_CENTER)
	log_btn = UIKit.button(p, "", 22, 352, 296, 32, func(): hud.log_toggled.emit(), "", 13)
	set_log_text(main != null and main.ui.log_on)
	var dbg := UIKit.button(p, "Ayudas F3", 22, 392, 94, 32, func(): hud.debug_pressed.emit(), "", 13)
	dbg.disabled = main != null and not main.multiplayer.is_server()
	UIKit.button(p, "Exportar", 123, 392, 94, 32, func(): hud.export_pressed.emit(), "", 13)
	UIKit.button(p, "Cerrar juego", 224, 392, 94, 32, func(): hud.quit_pressed.emit(), "", 13)
	if main != null and main.invite_code != "":
		var box := UIKit.panel(canvas, 830, 118, 340, 92, "")
		UIKit.label(box, "Invitar: %s" % main.invite_code, 14, 12, 16)
		UIKit.button(box, "Copiar", 252, 8, 74, 28, func(): DisplayServer.clipboard_set(main.invite_code), "", 13)
		UIKit.label(box, main.invite_note, 14, 44, 12, UIKit.MUTED, 312)
	if main != null and main.tutorial.running():
		var t := UIKit.panel(canvas, 120, 118, 330, 130, "")
		UIKit.label(t, "Tutorial en marcha", 16, 18, 16)
		UIKit.button(t, "Saltar este paso", 14, 48, 302, 30, func():
			main.tutorial.skip_step()
			open(), "", 14)
		UIKit.button(t, "Saltar tutorial", 14, 86, 302, 30, func():
			main.tutorial.skip_all()
			open(), "", 14)
	UIHints.make(canvas, [["Esc", "Start", "Continuar"], ["Enter", "A", "Elegir"], ["", "B", "Volver"]])
	focus_first.call_deferred()

func set_log_text(on: bool) -> void:
	if log_btn != null and is_instance_valid(log_btn):
		log_btn.text = "Modo prueba de economía: " + ("SÍ" if on else "NO")

func open_settings() -> void:
	sub = "ajustes"
	clear()
	log_btn = null
	_settings = SettingsMenu.new()
	add_child(_settings)
	_settings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings.open(main, "", open)

func open_achievements() -> void:
	sub = "logros"
	clear()
	log_btn = null
	var a := AchievementsScreen.new()
	add_child(a)
	a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	a.open(main.world, open)

## Esc / B / Start: true = seguir en pausa (se cerró un submenú).
func back() -> bool:
	if sub == "ajustes" and _settings != null:
		_settings.back()
		return true
	if sub == "logros":
		open()
		return true
	return false

func _unhandled_input(ev: InputEvent) -> void:
	if visible and sub == "ajustes" and _settings != null and ev.is_pressed() and not ev.is_echo() and _settings.handle(ev):
		get_viewport().set_input_as_handled()
