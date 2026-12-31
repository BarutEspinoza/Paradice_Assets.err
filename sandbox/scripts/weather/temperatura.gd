# © 2026 Byleem Codex.
class_name Temperatura
extends Node
## Temperatura sentida del jugador local y sus efectos (hijo de World). Cada equipo calcula la suya: el aire
## sale de world.sky (ya lleva noche, lluvia, viento y nieve) y aquí se suman abrigo, fuego y techo.

const COAT := "ropa_fibra"
const WIDGET := preload("res://ui/temp_widget.gd")
const STEP := 0.25

static var data: Dictionary:       # se pide al usarlo: el orden de carga de los estáticos no está garantizado
	get:
		return Weather.data["sentida"]

var world: World
var air_override := NAN          # pruebas: temperatura al aire impuesta
var felt := 15.0
var band := "normal"             # "helado" | "frio" | "normal" | "calor"
var cold_t := 0.0                # s seguidos bajo cero
var fresh_t := 0.0               # s que dura el alivio de beber
var _hurt_t := 0.0
var _acc := 0.0

func _ready() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var w: Control = WIDGET.new()
	w.temp = self
	layer.add_child(w)

func local_player() -> Player:
	if world == null or world.players_root == null or not multiplayer.has_multiplayer_peer():
		return null
	return world.players_root.get_node_or_null(str(multiplayer.get_unique_id())) as Player

func coat() -> String:
	return String(world.my_inv.get("abrigo", ""))

## Al beber: el calor deja de afectar un rato.
func drank() -> void:
	fresh_t = float(data["beber_s"])

func _armored() -> bool:
	var arm: Array = world.my_inv.get("arm", [])
	for i in mini(arm.size(), 4):          # la casilla 4 es el escudo: no abriga
		if arm[i] != null:
			return true
	return false

## Calor del fuego más cálido al alcance (fogata o brasero; no se suman).
func _fire_heat(x: float, z: float) -> float:
	var r := maxf(float(data["fogata_m"]), float(data["brasero_m"]))
	var best := 0.0
	var base := Vector2i(floori(x), floori(z))
	for dz in range(-ceili(r), ceili(r) + 1):
		for dx in range(-ceili(r), ceili(r) + 1):
			var t := base + Vector2i(dx, dz)
			var type: String = world.get_bld(t).get("type", "")
			if type in ["fogata", "brasero"] and Vector2(t.x + 0.5, t.y + 0.5).distance_to(Vector2(x, z)) < float(data[type + "_m"]):
				best = maxf(best, float(data[type]))
	return best

func _shaded(p: Player) -> bool:
	var t := Vector2i(floori(p.px), floori(p.pz))
	if world.building._roofed(t, p.py):
		return true
	if Clock.is_night(world.hora):
		return false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if world.prop_present(t + Vector2i(dx, dz)).get("kind", "") == "tree":
				return true
	return false

## Temperatura que siente ese jugador (el inventario es el local).
func felt_at(p: Player) -> float:
	var t: float = world.sky.temperature(p.px, p.pz) if is_nan(air_override) else air_override
	if coat() != "":
		t += float(data["abrigo"])
	if _armored():
		t += float(data["armadura"])
	if Inv.selected(world.my_inv) == "antorcha":
		t += float(data["antorcha"])
	t += _fire_heat(p.px, p.pz)
	if not world.building.room_at(Vector2i(floori(p.px), floori(p.pz))).is_empty():
		# la casa calienta hasta un máximo: en verano no convierte el interior en un horno
		t += clampf(float(data["techo_hasta"]) - t, 0.0, float(data["techo"]))
	if t > float(data["calor_sobre"]) and _shaded(p):
		t -= float(data["sombra"])
	return t

static func band_of(t: float) -> String:
	if t < float(data["helado_bajo"]):
		return "helado"
	if t < float(data["frio_bajo"]):
		return "frio"
	return "calor" if t > float(data["calor_sobre"]) else "normal"

func tick(dt: float) -> void:
	var p := local_player()
	if p == null:
		return
	fresh_t = maxf(0.0, fresh_t - dt)
	if p.hp <= 0.0 or p.action == "death":
		cold_t = 0.0
		_hurt_t = 0.0
		p.weather_regen_mult = 1.0
		return
	felt = felt_at(p)
	var now := band_of(felt)
	if now != band:
		band = now
		match band:
			"helado":
				world.message.emit("Tiemblas de frío. Busca fuego, techo o abrigo.")
			"frio":
				world.message.emit("Hace frío.")
			"calor":
				world.message.emit("Hace mucho calor: bebe agua o busca sombra.")
	var mult := 1.0
	match band:
		"helado":
			mult = float(data["aguante_helado"])
		"frio":
			mult = float(data["aguante_frio"])
		"calor":
			mult = 1.0 if fresh_t > 0.0 else float(data["aguante_calor"])
	p.weather_regen_mult = mult
	if band != "helado":
		cold_t = 0.0
		_hurt_t = 0.0
		return
	var before := cold_t
	cold_t += dt
	var grace := float(data["gracia_s"])
	if cold_t <= grace or world.difficulty == "tranquila" or not p.input_enabled:
		return
	_hurt_t += cold_t - maxf(before, grace)
	while _hurt_t >= float(data["dano_cada_s"]):
		_hurt_t -= float(data["dano_cada_s"])
		p.take_damage(float(data["dano"]), Vector2.INF, true, false)

func _process(delta: float) -> void:
	if world == null or not world.started or world.wg == null:
		return
	_acc += delta
	if _acc >= STEP:
		tick(_acc)
		_acc = 0.0

## Con la ropa en la mano, la tecla de acción la pone (o la cambia).
func _unhandled_input(ev: InputEvent) -> void:
	if world == null or not world.started or not ev.is_action_pressed("accion"):
		return
	if Inv.selected(world.my_inv) == COAT:
		world.eco.ask("srv_wear", [int(world.my_inv.get("sel", 0))])
		get_viewport().set_input_as_handled()
