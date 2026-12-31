# © 2026 Byleem Codex.
class_name NPC
extends Node3D
## Una persona (hijo de World, grupo "npc"). El anfitrión la mueve y decide (NpcDirector); todos la dibujan.
## `ficha` es lo que se guarda y lo que ven los clientes.

var director: NpcDirector
var npc_id := ""
var ficha: Dictionary = {}
var display_name: String:
	get: return String(ficha.get("nombre", ""))
var job: String:
	get: return String(ficha.get("oficio", "vecino"))
var state := "ocio"           # dormir, ir, comer, trabajar, ocio, refugiarse, pelear, herido, caido
var yaw := 0.0
var moving := false
var anim := "idle"
var st := Movement.State.new()

# solo anfitrión
var actividad := "ocio"
var near := true
var think_t := 0.0
var far_t := 0.0
var last_t := 0.0
var path: Array = []
var path_to: Variant = null   # casilla destino de `path`
var tarea: Dictionary = {}
var dest: Variant = null      # adónde va cuando no trabaja (se mira al pensar)
var work_t := 0.0
var retry_t := 0.0
var strike_t := 0.0
var down_t := 0.0
var door: Variant = null      # puerta abierta por esta persona, pendiente de cerrar
var cache: Dictionary = {}
var atascos := 0              # veces que no encontró camino
var squad := 0                # escuadrón de world.squads (0 = ninguno)
var _veto: Dictionary = {}    # casilla -> game_time hasta el que no se intenta

# dibujo
var actor: SpriteActor
var label: Label3D
var sub: Label3D              # oficio, lo que hace o lo que le falta
var _x := INF
var _z := 0.0
var _y := 0.0
var _look := ""

func setup(p_director: NpcDirector, p_ficha: Dictionary) -> void:
	director = p_director
	ficha = p_ficha
	npc_id = String(ficha["id"])
	name = "Npc_" + npc_id
	add_to_group(NpcDirector.GROUP)

func _ready() -> void:
	label = _tag(2.45)
	sub = _tag(2.1)

## Los rótulos se dibujan de una sola línea sobre la noche (scripts/light.gd): uno por línea.
func _tag(y: float) -> Label3D:
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.01
	l.font_size = 22
	l.outline_size = 10
	l.position = Vector3(0, y, 0)
	add_child(l)
	Lights.above_night(l)
	return l

func combat_pos() -> Vector2:
	return Vector2(st.x, st.z)

func es_nino() -> bool:
	return ficha.get("nino", false)

func targetable() -> bool:
	return not es_nino() and not state in ["caido", "rendido"]

func combat_radius() -> float:
	return 0.35

func take_hit(dmg: float, _attacker: int, from: Vector2) -> void:
	director.golpear(self, dmg, from)

func vetada(t: Vector2i) -> bool:
	return director.world.game_time < float(_veto.get(t, -INF))

func vetar(t: Vector2i) -> void:
	atascos += 1
	_veto[t] = director.world.game_time + 120.0

func problema(que: String) -> void:
	if ficha.get("problema", "") == que:
		return
	ficha["problema"] = que
	director.cambiada(self)
	if que != "":
		director.avisar("%s: %s." % [display_name, que], npc_id + que)

## Ropa del oficio; en invierno, capa.
func _dress() -> void:
	var job_data := NpcDirector.oficio(job)
	var w := director.world
	var winter := w.sky.season_at(st.x, st.z) == 3
	var look := "%s|%s|%s" % [job, winter, ficha.get("ropa", "")]
	if look == _look:
		return
	_look = look
	var id := String(ficha.get("ropa", ""))
	if not w.pack.sprites.has(id):
		id = String(job_data["ropa"])
	if not w.pack.sprites.has(id):
		return
	if actor != null:
		actor.queue_free()
	var lo: Dictionary = job_data["equipo"].duplicate()
	if winter:
		lo["back"] = "cape"
	actor = SpriteActor.new()
	actor.loadout = CharLayers.encode(lo)
	add_child(actor)
	actor.setup(w.pack.sprites[id], w.pack.px_per_m)

func draw(delta: float, server: bool) -> void:
	var w := director.world
	var far := Vector2(st.x - w.focus_x, st.z - w.focus_z).length() > 48.0
	visible = server == false or not far
	if far:
		visible = false
		return
	visible = true
	if _x == INF or absf(st.x - _x) + absf(st.z - _z) > 6.0:
		_x = st.x
		_z = st.z
		_y = st.y
	var k := 1.0 if server else minf(1.0, delta * 12.0)
	_x = lerpf(_x, st.x, k)
	_z = lerpf(_z, st.z, k)
	_y = lerpf(_y, st.y, k)
	position = Vector3(_x - w.origin_x, _y, _z - w.origin_z)
	_dress()
	if actor != null:
		actor.yaw = yaw
		var a := anim
		if state in ["dormir", "caido"] and not moving:
			actor.show_frame("death", 99)
		else:
			if state == "rendido":
				a = "crouch"
			actor.play(a if actor.has_anim(a) else "idle")
		actor.update(delta, w.cam_yaw)
	var close := Vector2(st.x - w.focus_x, st.z - w.focus_z).length() < 12.0
	label.visible = close
	sub.visible = close
	if close:
		label.text = display_name
		var p := String(ficha.get("problema", ""))
		var doing := String(ficha.get("haciendo", ""))
		sub.text = "¡%s!" % p if p != "" else (doing if doing != "" else String(NpcDirector.oficio(job)["nombre"]))
		sub.modulate = Color(1, 0.75, 0.55) if p != "" else Color(1, 0.92, 0.7)
