# © 2026 Byleem Codex.
class_name BuildingMode
extends Node3D
## Modo construcción del jugador local: barra de piezas, fantasma ajustado a la rejilla, colocar y quitar.
## La barra va por páginas de 10: construcción y defensas (G cambia; con mando, seguir con el D-pad).
## Teclado/ratón: B entra y sale · 1-9 y 0 pieza · M material · T gira la pieza · V capa · clic (o J) coloca ·
## clic derecho (o K) mantenido quita. Mando: Y mantenido entra y sale · D-pad izq./der. pieza · arriba/abajo
## material · R3 gira · X capa (o puerta) · RT coloca · LT mantenido quita · B sale.

const HOLD_REMOVE := 0.3
const HOLD_Y := 0.4

var main: Node
var active := false
var piece := 1                    # índice en Building.ALL_PIECES
var mat := 0
var rot := 0
var layer := -2                   # -2 = automática
var target := Vector3i.ZERO
var has_target := false
var why := ""
var remove_key: Variant = null
var _remove_t := 0.0
var _place_t := 0.0
var _y_t := -1.0
var _ghost: Node3D
var _ghost_sig := ""
var _bar: PanelContainer
var _buttons: Array[Button] = []
var _info: Label
var _hint: Label

func setup(p_main: Node) -> void:
	main = p_main
	_bar = main.hud._panel(0.85)
	_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_bar.offset_bottom = -8
	_bar.visible = false
	main.hud.game.add_child(_bar)
	var v := VBoxContainer.new()
	_bar.add_child(v)
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_info)
	var row := HBoxContainer.new()
	v.add_child(row)
	for i in Building.ALL_PIECES.size():
		var b := Button.new()
		b.text = "%d %s" % [(i + 1) % 10, Building.name_of_piece(Building.ALL_PIECES[i]).replace(" ", "\n")]
		b.custom_minimum_size = Vector2(76, 48)
		b.add_theme_font_size_override("font_size", 13)
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): piece = i)
		row.add_child(b)
		_buttons.append(b)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.modulate = Color(1, 1, 1, 0.7)
	v.add_child(_hint)

func set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	_bar.visible = on
	has_target = false
	remove_key = null
	_drop_ghost()
	var p: Player = main.local_player
	if p != null:
		p.build_mode = on
	if on:
		main.cancel_place()
		main.hud.craft_panel.visible = false
		main.hud.equip_panel.visible = false
		main.hud.help_lbl.visible = false
	else:      # los avisos vuelven a su sitio, abajo a la izquierda
		main.hud.msg_lbl.position.y = main.hud.game.size.y - 110.0

func _drop_ghost() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_ghost_sig = ""

## Entrada del modo (y del atajo que lo abre). true = evento consumido.
func handle(ev: InputEvent) -> bool:
	if main.hud.pause_box.visible or main.local_player == null:
		return false
	# Y del mando: pulsación corta = panel de fabricación (al soltar); mantenida = modo construcción
	if ev is InputEventJoypadButton and ev.is_action("panel"):
		if ev.pressed:
			_y_t = 0.0
		elif _y_t >= 0.0:
			_y_t = -1.0
			if active:
				set_active(false)
			else:
				main.toggle_craft()
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_B:
		set_active(not active)
		return true
	if not active:
		return false
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var code: int = ev.physical_keycode
		if code >= KEY_0 and code <= KEY_9:
			piece = piece / 10 * 10 + posmod(code - KEY_1, 10)
		elif code == KEY_G:
			piece = posmod(piece + 10, Building.ALL_PIECES.size())
		elif code == KEY_M:
			mat = (mat + 1) % Building.MATERIALS.size()
		elif code == KEY_T:
			rot = (rot + 1) % 4
		elif code == KEY_V:
			_cycle_layer()
		elif code == KEY_ESCAPE:
			set_active(false)
		else:
			return ev.is_action("rodar") or ev.is_action("atacar") or ev.is_action("bloquear")
		return true
	if ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT:
				piece = posmod(piece - 1, Building.ALL_PIECES.size())
			JOY_BUTTON_DPAD_RIGHT:
				piece = posmod(piece + 1, Building.ALL_PIECES.size())
			JOY_BUTTON_DPAD_UP:
				mat = posmod(mat + 1, Building.MATERIALS.size())
			JOY_BUTTON_DPAD_DOWN:
				mat = posmod(mat - 1, Building.MATERIALS.size())
			JOY_BUTTON_RIGHT_STICK:
				rot = (rot + 1) % 4
			JOY_BUTTON_X:
				if not main.try_door():
					_cycle_layer()
			JOY_BUTTON_B:
				main.local_player.b_blocked = true
				set_active(false)
			_:
				return false
		return true
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		return true      # quitar se hace manteniendo (ver update)
	return false

func _cycle_layer() -> void:
	layer = -2 if layer >= Building.MAX_H else (0 if layer == -2 else layer + 1)

func piece_id() -> String:
	return Building.ALL_PIECES[piece]

## Material con el que se construye la pieza elegida.
func mat_id() -> String:
	return Building.mat_of(piece_id(), Building.MATERIALS[mat])

## Casilla delante del jugador (mando).
func facing_cell() -> Vector2i:
	var p: Player = main.local_player
	return Vector2i(floori(p.px + sin(p.facing) * 1.1), floori(p.pz + cos(p.facing) * 1.1))

func _ray() -> Dictionary:
	var w: World = main.world
	var cam: Camera3D = main.cam
	var mp := get_viewport().get_mouse_position()
	var o := cam.project_ray_origin(mp) + Vector3(w.origin_x, 0, w.origin_z)
	return w.building.pick(o, cam.project_ray_normal(mp), main.local_player.py)

## Celda donde se colocaría la pieza según el ratón (o la casilla de delante con mando).
func pick_target() -> Variant:
	var b: Building = main.world.building
	var id := piece_id()
	var t: Vector2i
	var h := -9
	if InputHints.gamepad:
		t = facing_cell()
	else:
		var hit := _ray()
		if hit.is_empty():
			return null
		if hit.has("ground"):
			t = hit["ground"]
		else:
			var k: Vector3i = hit["key"]
			var n: Vector3i = hit["n"]
			if k.y == Building.FLOOR_H and n.y > 0:
				t = Vector2i(k.x, k.z)
			else:
				t = Vector2i(k.x + n.x, k.z + n.z)
				h = maxi(k.y + n.y, 0)
	if id == "suelo":
		return Vector3i(t.x, Building.FLOOR_H, t.y)
	if Building.DEF.has(id):      # la torre se apunta sobre el campanario, por donde sea
		if id == "torre_piedra" and not InputHints.gamepad:
			var on := _ray()
			if on.has("key") and b.get_block(on["key"]).get("d", "") == "campanario":
				t = Vector2i(on["key"].x, on["key"].z)
		return Vector3i(t.x, 0, t.y)
	if layer >= 0:
		h = layer
	elif h == -9:
		h = b.free_layer(t, b.roof_layer(t) if id in Building.ROOFS else 0)
	return Vector3i(t.x, h, t.y)

## Bloque que se quitaría.
func pick_remove() -> Variant:
	var b: Building = main.world.building
	if InputHints.gamepad:
		return b.top_block(facing_cell())
	var hit := _ray()
	return hit.get("key", null)

func place() -> void:
	if has_target and _place_t <= 0.0:
		_place_t = 0.15
		if why != "":       # que el clic nunca falle en silencio
			main.world.message.emit(why)
			return
		main.world.building_ask("srv_place", [piece_id(), mat_id(), target, rot])
		main.local_player.face_to(target.x + 0.5, target.z + 0.5)

func _check() -> String:
	var w: World = main.world
	var p: Player = main.local_player
	if Vector2(target.x + 0.5 - p.px, target.z + 0.5 - p.pz).length() > Building.REACH - 1.0:
		return "Demasiado lejos"
	var r: String = w.building.can_place(piece_id(), target, rot)
	if r == "" and Building.payment(w.my_inv, piece_id(), mat_id()).is_empty():
		r = Building.shortfall(w.my_inv, piece_id(), mat_id())
	return r

func _update_ghost() -> void:
	var w: World = main.world
	var removing := remove_key != null
	if not has_target and not removing:
		_drop_ghost()
		return
	var k: Vector3i = remove_key if removing else target
	var t := Vector2i(k.x, k.z)
	var data: Dictionary = w.building.get_block(k) if removing else Building.block_data(piece_id(), mat_id(), rot)
	if data.is_empty():
		_drop_ghost()
		return
	var mask: int = w.building.mask_of(k, data)
	var ok := why == ""
	var sig := "%s|%s|%d|%s|%s|%s" % [k, Building.id_of(data), mask, data["m"], data.get("r", 0), [ok, removing]]
	if sig != _ghost_sig:
		_drop_ghost()
		_ghost_sig = sig
		_ghost = Node3D.new()
		add_child(_ghost)
		var tint := Color(1.0, 0.35, 0.3) if removing or not ok else Color(0.55, 1.0, 0.55)
		var mesh := BuildingMesh.new()
		mesh.add(data, mask, Vector3.ZERO, 0.6, tint)
		if not removing:
			for i in range(1, Building.height_of(data)):
				var top := data.duplicate()
				top["top"] = i
				mesh.add(top, mask, Vector3(0, i, 0), 0.6, tint)
		mesh.commit(_ghost)
		# marco en el suelo de la casilla
		var frame := BuildingMesh.new()
		for e in [[-0.5, -0.5, 0.5, -0.44], [-0.5, 0.44, 0.5, 0.5], [-0.5, -0.44, -0.44, 0.44], [0.44, -0.44, 0.5, 0.44]]:
			frame._o = Vector3(0, -float(maxi(k.y, 0)) + 0.01, 0)
			frame._alpha = 0.9
			frame._tint = tint
			frame.box("adobe", Vector3(e[0], 0.0, e[1]), Vector3(e[2], 0.02, e[3]), 1.0)
		frame.commit(_ghost)
	_ghost.position = Vector3(t.x + 0.5 - w.origin_x, w.building.base_y(t) + maxi(k.y, 0) + 0.005, t.y + 0.5 - w.origin_z)

func update(delta: float) -> void:
	_place_t -= delta
	if _y_t >= 0.0:
		_y_t += delta
		if _y_t >= HOLD_Y:
			_y_t = -1.0
			set_active(not active)
	if not active or main.local_player == null:
		return
	var paused: bool = main.hud.pause_box.visible
	var over: bool = not InputHints.gamepad and _bar.get_global_rect().has_point(_bar.get_global_mouse_position())
	var t: Variant = null if over else pick_target()
	has_target = t != null
	if has_target:
		target = t
		why = _check()
	# quitar: mantener clic derecho / K / LT sobre el bloque
	remove_key = null
	if not paused and Input.is_action_pressed("bloquear"):
		var k: Variant = pick_remove()
		if k != null:
			remove_key = k
			_remove_t += delta
			if _remove_t >= HOLD_REMOVE:
				_remove_t = 0.0
				main.world.building_ask("srv_remove", [k])
	else:
		_remove_t = 0.0
	if not paused and Input.is_action_just_pressed("atacar"):
		place()
	_update_ghost()
	_update_bar()
	# la barra de piezas tapaba los avisos: mientras se construye van justo encima de ella
	var msg: Label = main.hud.msg_lbl
	msg.position.y = _bar.position.y - msg.get_minimum_size().y - 6.0

func _update_bar() -> void:
	for i in _buttons.size():
		_buttons[i].set_pressed_no_signal(i == piece)
		_buttons[i].visible = i / 10 == piece / 10
	var m := mat_id()
	var rid := Economy.block_recipe(piece_id(), m)
	var inv: Dictionary = main.world.my_inv
	var parts: Array = []
	var cost := Building.cost_of(piece_id(), m)
	for k in cost:
		parts.append("%d %s (tienes %d)" % [cost[k], Economy.name_of(k).to_lower(), Inv.count(inv, k)])
	var lay := "auto" if layer < 0 else str(layer + 1)
	var made := Inv.count(inv, Economy.recipes[rid]["resultado"])
	var n: int = Economy.recipes[rid]["cantidad"]
	var price := "tienes %d piezas" % made if made > 0 else "cuesta %s%s" % [", ".join(parts), " (da %d)" % n if n > 1 else ""]
	_info.text = "%s · %s · capa %s%s" % [Economy.recipes[rid]["nombre"], price, lay,
		"" if why == "" or not has_target else "\n" + why]
	_hint.text = InputHints.pick("1-0 pieza · G defensas · M material · T girar · V capa · clic colocar · mantener clic der. quitar · %s puerta · B salir" % InputHints.kb("F"),
		"D-pad pieza/material · R3 girar · X capa/puerta · RT colocar · mantener LT quitar · B salir")
