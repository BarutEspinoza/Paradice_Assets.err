# © 2026 Byleem Codex.
class_name UISubtitles
extends Control
## Subtítulos de los sonidos importantes (accesibilidad). Van abajo a la derecha, nunca en el centro.

const DURA := 3.5
const MAX := 3
const WIDTH := 300.0
## [principio y final del id de sonido, texto]; gana el primero que encaje
const TEXTS := [
	["campana_alarma", "", "Campana de alarma"], ["campana_fin", "", "Campana: pasó el peligro"], ["grito_alarma", "", "Grito de alarma"],
	["aviso_asalto", "", "Aviso de asalto"], ["cuerno_asalto", "", "Cuerno de asalto"], ["cuerno_retirada", "", "Cuerno de retirada"],
	["cuerno_", "", "Cuerno a lo lejos"], ["trueno_", "", "Trueno"], ["perro_ladra", "", "Un perro ladra"], ["perro_grune", "", "Un perro gruñe"],
	["lobo_", "_aviso", "Un lobo va a atacar"], ["lobo_", "_alerta", "Un lobo te ha visto"],
	["jabali_", "_aviso", "Una fiera va a atacar"], ["jabali_", "_alerta", "Una fiera te ha visto"],
	["limo_", "_aviso", "Un limo va a atacar"], ["limo_", "_alerta", "Un limo te ha visto"],
	["bandido_aviso", "", "Un bandido va a atacar"], ["bandido_alerta", "", "Un bandido te ha visto"], ["jefa_grito", "", "Grita la jefa"],
	["golpe_porton", "", "Golpean el portón"], ["golpe_puerta", "", "Golpean una puerta"], ["golpe_empalizada", "", "Golpean la empalizada"],
	["porton_rompe", "", "Revienta el portón"], ["empalizada_rompe", "", "Cae la empalizada"], ["madera_rompe", "", "Se rompe la madera"],
	["jefe_", "_voz", "Ruge un jefe"], ["jefe_", "_fase", "El jefe se enfurece"], ["jefe_", "_caida", "El jefe cae"], ["jefe_", "", "El jefe ataca"],
	["hambre_aviso", "", "Te suenan las tripas"], ["herramienta_rompe", "", "Se rompe tu herramienta"], ["carga_explosion", "", "Explosión"],
	["arbol_cae", "", "Cae un árbol"], ["gas_alarma", "", "Alarma de gas"], ["piratas_cuerno", "", "Cuerno pirata"],
	["tela_rasga", "", "Se rasga la tela"], ["rayo_aire", "", "Rayo en la nave"], ["carreta_emboscada", "", "Emboscada a una carreta"],
	["pez_pica", "", "Ha picado un pez"], ["losa_sello", "", "Se abre un sello"]]

var lines: Array = []      # [texto, segundos que quedan]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	var s := get_node_or_null("/root/Sonido")
	if s != null:
		s.sonando.connect(add)

static func text_for(id: String) -> String:
	for t in TEXTS:
		if id.begins_with(t[0]) and id.ends_with(t[1]):
			return t[2]
	return ""

func add(id: String, rel: Variant = null) -> void:
	var t := text_for(id)
	if t == "" or not Settings.acc("subtitulos"):
		return
	if rel != null and absf(rel.x) > 48.0:
		t = "← " + t if rel.x < 0.0 else t + " →"
	for l in lines:
		if l[0] == t:
			l[1] = DURA
			return
	lines.append([t, DURA])
	while lines.size() > MAX:
		lines.pop_front()
	queue_redraw()

func _process(delta: float) -> void:
	if lines.is_empty():
		return
	for l in lines:
		l[1] -= delta
	var n := lines.size()
	lines = lines.filter(func(l): return l[1] > 0.0 and Settings.acc("subtitulos"))
	if n != lines.size():
		queue_redraw()

func _draw() -> void:
	var fs := UIKit.ts(15)
	var h := fs + 12.0
	var y := size.y - lines.size() * (h + 4.0)
	var f := UIKit.font()
	for l in lines:
		var w := minf(f.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0, size.x)
		draw_rect(Rect2(size.x - w, y, w, h), Color(0, 0, 0, 1.0 if Settings.acc("contraste") else 0.75))
		draw_string(f, Vector2(size.x - w + 10.0, y + h / 2.0 + fs * 0.35), l[0], HORIZONTAL_ALIGNMENT_LEFT, w - 20.0, fs, Color.WHITE)
		y += h + 4.0
