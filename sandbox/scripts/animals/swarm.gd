# © 2026 Byleem Codex.
class_name Swarm
extends Node3D
## Enjambre (no es un animal): "abejas" (adorno en panales y colmenares) o "avispon" (ataca; lo mueve el servidor).

var kind := "abejas"
var young := false
var state := "idle"
var health := "sano"
var x := 0.0
var z := 0.0
var y := 0.0
var id := 0
var target := 0
var t := 0.0
var sting_t := 0.0
var _clock := 0.0
var _dots: Array = []

func _ready() -> void:
	add_to_group("swarm")
	var img := Image.create_empty(3, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color("f0c020") if kind == "abejas" else Color("e06010"))
	img.set_pixel(1, 1, Color("201008"))
	var tex := ImageTexture.create_from_image(img)
	for i in (5 if kind == "abejas" else 12):
		var s := Sprite3D.new()
		s.texture = tex
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.shaded = false
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.pixel_size = 1.0 / 24.0
		add_child(s)
		_dots.append(s)

func combat_pos() -> Vector2:
	return Vector2(x, z)

func draw(delta: float, origin_x: float, origin_z: float) -> void:
	_clock += delta
	position = Vector3(x - origin_x, y, z - origin_z)
	for i in _dots.size():
		var a := _clock * (3.0 + i % 3) + i * 2.1
		_dots[i].position = Vector3(cos(a) * (0.25 + 0.05 * (i % 4)), 0.15 * sin(a * 1.7 + i), sin(a * 1.3) * 0.35)
