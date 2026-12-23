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
var speed: float = 1.0            # factor de velocidad de la animacion (anti deslizamiento)
var loadout: String = ""          # solo personajes por capas: ver CharLayers.encode
var layered := false
var _tex_key := ""
var _sink: float = 0.0            # metros de dibujo por debajo del punto de apoyo
var _sink_yaw: float = INF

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
	_sink = maxf(fh - float(a[1]), 0.0) * spr.pixel_size
	spr.region_rect = Rect2(0, 0, fw, fh)
	add_child(spr)

func has_anim(n: String) -> bool:
	return info.get("anims", {}).has(n)

func play(n: String, loop: bool = true, restart: bool = false) -> void:
	if not has_anim(n):
		return
	if anim == n and loop == looping and not restart:
		return
	anim = n
	looping = loop
	t = 0.0
	finished = false
	fixed_frame = -1

func show_frame(n: String, frame: int) -> void:
	if not has_anim(n):
		return
	anim = n
	fixed_frame = frame
	looping = false
	_key = -1

func view_index(cam_yaw: float) -> int:
	var views: int = info["views"]
	if views <= 1:
		return 0
	var stp := TAU / float(views)
	return posmod(int(roundf((yaw - cam_yaw) / stp)), views)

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
		t += dt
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
	var key := row * 1000 + col + f
	if key != _key:
		_key = key
		var fw: float = info["frame_w"]
		var fh: float = info["frame_h"]
		spr.region_rect = Rect2((col + f) * fw, row * fh, fw, fh)
	if fade >= 0.0:
		fade -= dt
		spr.modulate.a = clampf(fade / 0.4, 0.0, 1.0)
		if fade < 0.0:
			queue_free()
