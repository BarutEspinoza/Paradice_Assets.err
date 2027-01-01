# © 2026 Byleem Codex.
class_name SpriteActor
extends Node3D
## Billboard 3D con hoja de sprites del pack: eleccion de vista segun el yaw relativo a la camara.

var info: Dictionary = {}
var spr: Sprite3D
var yaw: float = 0.0              # yaw del objeto en el mundo (0 = mira a +Z, hacia la camara por defecto)
var anim: String = "idle"
var t: float = 0.0
var looping: bool = true
var finished: bool = false
var fixed_frame: int = -1         # >= 0: congelado en ese frame de la animacion actual
var _key: int = -1
var fade: float = -1.0            # >= 0: desvanecimiento en curso (segundos restantes)
var sprite_id: String = ""
var see_alpha: float = 1.0        # < 1: se transparenta porque tapa al jugador (ver Occlusion)
var speed: float = 1.0            # factor de velocidad de la animacion (anti deslizamiento)
var loadout: String = ""          # solo personajes por capas: ver CharLayers.encode
var layered := false
var water_row: float = -1.0       # fila desde la que el sprite queda bajo el agua (vadeo); las de nado vienen en el manifest
var under: Sprite3D               # parte sumergida, teñida y translucida
var _tex_key := ""
var _sink: float = 0.0            # metros de dibujo por debajo del punto de apoyo
var _sink_yaw: float = INF
var _anchor_y: float = 0.0
var _base_off: Vector2 = Vector2.ZERO
const LOCO := ["walk", "run", "sprint"]   # comparten ciclo de piernas: al cambiar se conserva la fase
const WATER_TINT := Color(0.35, 0.6, 0.85, 0.38)

func setup(p_info: Dictionary, ppm: float, tint: Color = Color.WHITE) -> void:
	info = p_info
	sprite_id = info["id"]
	spr = Sprite3D.new()
	layered = info.has("equipment") and info.has("pages")
	if layered:
		if loadout == "":
			loadout = CharLayers.encode(info.get("loadout", {}))
	else:
		spr.texture = info["tex"]
	spr.region_enabled = true
	spr.centered = true
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.shaded = false
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# los personajes llevan estelas translucidas en los golpes: solo lo opaco escribe profundidad
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS if layered else SpriteBase3D.ALPHA_CUT_DISCARD
	spr.pixel_size = float(info["scale"]) / ppm
	var fw: float = info["frame_w"]
	var fh: float = info["frame_h"]
	var a: Array = info.get("anchor_px", [fw / 2.0, fh])
	spr.offset = Vector2(fw / 2.0 - float(a[0]), float(a[1]) - fh / 2.0)
	spr.modulate = tint
	_anchor_y = float(a[1])
	_base_off = spr.offset
	_sink = maxf(fh - float(a[1]), 0.0) * spr.pixel_size
	spr.region_rect = Rect2(0, 0, fw, fh)
	add_child(spr)

## Opacidad de un prop que tapa al jugador. El recorte por alfa se desactiva mientras está translúcido.
func set_see_alpha(a: float) -> void:
	if a == see_alpha or spr == null:
		return
	see_alpha = a
	spr.modulate.a = a
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD if a >= 1.0 else SpriteBase3D.ALPHA_CUT_DISABLED

func has_anim(n: String) -> bool:
	return info.get("anims", {}).has(n)

func play(n: String, loop: bool = true, restart: bool = false) -> void:
	if not has_anim(n):
		return
	if anim == n and loop == looping and not restart:
		return
	var keep := 0.0
	if not restart and n in LOCO and anim in LOCO:
		var old: Dictionary = info["anims"][anim]
		var new: Dictionary = info["anims"][n]
		keep = fposmod(t * float(old["fps"]) / float(old["frames"]), 1.0) * float(new["frames"]) / float(new["fps"])
	anim = n
	looping = loop
	t = keep
	finished = false
	fixed_frame = -1

func show_frame(n: String, frame: int) -> void:
	if not has_anim(n):
		return
	anim = n
	fixed_frame = frame
	looping = false
	_key = -1

## Fase (0..1) del ciclo actual.
func phase() -> float:
	var a: Dictionary = info["anims"].get(anim, {})
	if a.is_empty():
		return 0.0
	return fposmod(t * float(a["fps"]) / float(a["frames"]), 1.0)

## Coloca la animacion en la fraccion `p` (0..1) de su duracion.
func seek(p: float) -> void:
	var a: Dictionary = info["anims"].get(anim, {})
	if not a.is_empty():
		t = (p * float(a["frames"]) + 0.001) / float(a["fps"])

func view_index(cam_yaw: float) -> int:
	var views: int = info["views"]
	if views <= 1:
		return 0
	# con menos de 8 filas guardadas el pack dice en view_map qué fila toca a cada giro de 45 grados
	var vm: Array = info.get("view_map", [])
	var n := vm.size() if not vm.is_empty() else views
	var k := posmod(int(roundf((yaw - cam_yaw) / (TAU / float(n)))), n)
	return int(vm[k]) if not vm.is_empty() else k

func update(dt: float, cam_yaw: float) -> void:
	var anims: Dictionary = info["anims"]
	if not anims.has(anim):
		anim = "idle" if anims.has("idle") else anims.keys()[0]
	var a: Dictionary = anims[anim]
	var n: int = a["frames"]
	var f := 0
	if fixed_frame >= 0:
		f = mini(fixed_frame, n - 1)
	else:
		t += dt * speed
		f = int(t * float(a["fps"]))
		if looping:
			f = f % n
		elif f >= n:
			f = n - 1
			finished = true
	# en cámara ortográfica, acercar el billboard a la cámara no lo mueve en pantalla pero evita que el suelo corte su base
	if cam_yaw != _sink_yaw:
		_sink_yaw = cam_yaw
		var pitch := deg_to_rad(PackDB.get_instance().pitch_deg)
		var k := minf(_sink * 1.25 + 0.05, 0.8)
		spr.position = Vector3(sin(cam_yaw) * cos(pitch), sin(pitch), cos(cam_yaw) * cos(pitch)) * k
		if under != null:
			under.position = spr.position
	var row: int = int(a["row"]) + view_index(cam_yaw)
	var col := int(a.get("col", 0))
	if layered:
		var tk := anim + "|" + loadout
		if tk != _tex_key:
			_tex_key = tk
			spr.texture = CharLayers.texture(info, loadout, anim)
			_key = -1
		row = view_index(cam_yaw)
		col = 0
	var fw: float = info["frame_w"]
	var fh: float = info["frame_h"]
	var wl := water_row
	var rows: Array = a.get("waterline_px", [])
	if not rows.is_empty():
		wl = float(rows[mini(f, rows.size() - 1)])
	var key := (row * 1000 + col + f) * 256 + int(wl) + 1
	if key != _key:
		_key = key
		_apply_region(Rect2((col + f) * fw, row * fh, fw, fh), wl)
	if under != null and under.visible:
		under.texture = spr.texture
	if fade >= 0.0:
		fade -= dt
		spr.modulate.a = clampf(fade / 0.4, 0.0, 1.0)
		if fade < 0.0:
			queue_free()

## Sin agua se dibuja el fotograma entero; con `wl` >= 0 la fila wl se apoya en el suelo (la superficie) y lo que
## queda debajo se pinta aparte, teñido.
func _apply_region(r: Rect2, wl: float) -> void:
	if wl < 0.0 or wl >= r.size.y:
		spr.region_rect = r
		spr.offset = _base_off
		if under != null:
			under.visible = false
		return
	if under == null:
		under = spr.duplicate() as Sprite3D
		under.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		under.modulate = spr.modulate * WATER_TINT
		add_child(under)
	under.visible = true
	spr.region_rect = Rect2(r.position, Vector2(r.size.x, wl))
	spr.offset = Vector2(_base_off.x, wl / 2.0)
	under.texture = spr.texture
	under.region_rect = Rect2(r.position + Vector2(0, wl), Vector2(r.size.x, r.size.y - wl))
	under.offset = Vector2(_base_off.x, -(r.size.y - wl) / 2.0)
