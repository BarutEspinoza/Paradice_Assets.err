# © 2026 Byleem Codex.
class_name FrontEnd
extends Control
## Menú principal: título, personajes, mundos, creador y ajustes (bocetos 01-07).

var main: Node
var screen: UIScreen
var page := ""
var mode := "solo"                 # "solo" o "multi"
var char_name := ""                # personaje elegido
var world_sel := ""
var message := ""
var name_edit: LineEdit
var seed_edit: LineEdit
var ip_edit: LineEdit
var draft: Dictionary = {}         # personaje en el creador
var draft_old := ""                # nombre anterior si se está editando
var view_dir := 1
var _dialog: FileDialog

const WARN := Color("a0341c")
const SEASONS := [[5, "Cortas\n5 días"], [7, "Normales\n7 días"], [10, "Largas\n10 días"]]
const DIFFICULTIES := [["tranquila", "Tranquila"], ["normal", "Normal"], ["dura", "Dura"]]
const NAME_COLORS := ["ffffff", "f25959", "66a0ff", "73e680", "ffe666", "bf80f2", "ffa64d"]

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UIKit.theme()

func setup(p_main: Node) -> void:
	main = p_main

func _new_screen(p: String, dim: float = 0.55) -> Control:
	page = p
	if screen != null:
		remove_child(screen)
		screen.queue_free()
	screen = UIScreen.new()
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.backdrop("bg_llano", dim)
	return screen.canvas

func _done() -> void:
	screen.focus_first.call_deferred()

func open() -> void:
	show_title()

func set_status(t: String) -> void:
	message = t
	if t != "" and screen != null:
		var l: Label = screen.canvas.get_node_or_null("status")
		if l == null:
			l = UIKit.label(screen.canvas, "", 0, 664, 16, Color(1, 0.85, 0.55), 1280, HORIZONTAL_ALIGNMENT_CENTER)
			l.name = "status"
			UIKit.outline(l)
		l.text = t

# ------------------------------------------------------------------ 01 título
func show_title() -> void:
	var c := _new_screen("titulo", 0.0)
	var logo := Control.new()
	c.add_child(logo)
	for d in [[Vector2(8, 8), "2a120a"], [Vector2(4, 4), "7a3b14"], [Vector2.ZERO, "ffd75e"]]:
		var l := UIKit.label(logo, "Paradice", 0, 46, 112, Color(d[1]), 1280, HORIZONTAL_ALIGNMENT_CENTER)
		l.position += d[0]
		if d[1] == "ffd75e":
			UIKit.outline(l, 8, Color("2a120a"))
	var p := UIKit.panel(c, 478, 252, 324, 240, "", "madera")
	screen.first = UIKit.button(p, "Jugar", 12, 18, 300, 52, func(): _play("solo"), "", 22)
	UIKit.button(p, "Multijugador", 12, 80, 300, 40, func(): _play("multi"))
	UIKit.button(p, "Ajustes", 12, 130, 300, 40, show_settings)
	UIKit.button(p, "Salir", 12, 180, 300, 40, main.quit_game)
	for d in [["aventurero", 1, 232], ["mago", 7, 826]]:
		for r in Profiles.roles():
			if PackDB.get_instance().sprites[r]["tags"].has(d[0]):
				var tex := Profiles.portrait(r, d[1])
				if tex != null:
					var sz := tex.get_size() * 4.0
					UIKit.picture(c, tex, d[2] + 112 - sz.x / 2, 650 - sz.y, sz.x, sz.y)
	var ver := UIKit.label(c, "Versión de prueba", 14, 688, 14, Color.WHITE)
	UIKit.outline(ver)
	UIHints.make(c, [["Enter", "A", "Elegir"], ["Esc", "B", "Atrás"], ["F11", "", "Pantalla completa"]])
	_done()

func _play(m: String) -> void:
	mode = m
	if Profiles.list().is_empty():
		show_creator("")
	else:
		show_chars()

func _steps(c: Control, on: int) -> void:
	var x := 465.0
	for d in [["1. Personaje", 132], ["2. Mundo", 100], ["3. Entrar", 108]]:
		var i: int = [132, 100, 108].find(d[1])
		var sb := UIKit.flat(Color("fbf0cf") if i == on else Color("c9a671"), Color("6d4526"), 3)
		var t := UIKit.rect(c, x, 18, d[1], 36, sb)
		var l := UIKit.label(t, d[0], 0, 7, 16, UIKit.INK, d[1], HORIZONTAL_ALIGNMENT_CENTER)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		x += d[1] + 6

## Recorta los márgenes transparentes del fotograma.
static func _tight(tex: Texture2D) -> Texture2D:
	if not (tex is AtlasTexture) or tex.atlas == null:
		return tex
	var img: Image = tex.atlas.get_image()
	if img == null:
		return tex
	var used := img.get_region(Rect2i(tex.region)).get_used_rect()
	if used.size != Vector2i.ZERO:
		tex.region = Rect2(tex.region.position + Vector2(used.position), used.size)
	return tex

# ------------------------------------------------------------------ 02 personajes
func show_chars() -> void:
	var c := _new_screen("personajes")
	var list := Profiles.list()
	if Profiles.load_profile(char_name).is_empty():
		char_name = list[0]["name"] if not list.is_empty() else ""
	_steps(c, 0)
	var p := UIKit.panel(c, 290, 92, 700, 556, "Elige personaje")
	var sc := _scroll(p, 16, 28, 668, 306)
	for d in list:
		var row := Control.new()
		row.custom_minimum_size = Vector2(656, 96)
		sc.add_child(row)
		var nm: String = d["name"]
		var card := UIKit.card(row, 6, 3, 648, 90, func(): _pick_char(nm), nm == char_name)
		card.name = "card"
		var tex := _tight(Profiles.portrait(d["role"], 1, d.get("loadout", "")))
		if tex != null:
			var clip := Control.new()
			clip.clip_contents = true
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(clip)
			UIKit.at(clip, 18, 5, 84, 80)
			var sz := tex.get_size() * minf(2.0, 78.0 / tex.get_size().y)
			UIKit.picture(clip, tex, 42 - sz.x / 2, 79 - sz.y, sz.x, sz.y)
		UIKit.label(card, nm, 122, 22, 22).add_theme_color_override("font_color", Color.html(d.get("color", "ffffff")).darkened(0.75))
		var sub := "%s · %s" % [Profiles.role_name(d["role"]), Profiles.played_text(float(d.get("playtime", 0.0)))]
		if Time.get_unix_time_from_system() - int(d.get("last", 0)) < 86400 and d.has("inv"):
			sub += " · última vez hoy"
		if Profiles.recovered(nm):
			sub = "Archivo dañado: recuperado de una copia"
		UIKit.label(card, sub, 122, 52, 13, WARN if Profiles.recovered(nm) else UIKit.MUTED)
		UIKit.button(card, "Editar", 462, 29, 74, 32, func(): show_creator(nm), "", 14)
		UIKit.button(card, "Borrar", 552, 29, 74, 32, func(): _delete_char(nm), "rojo", 14)
		if nm == char_name:
			screen.first = card
	var dashed := UIKit.button(p, "+ Crear personaje nuevo", 22, 340, 656, 64, func(): show_creator(""), "", 20)
	for st in ["normal", "hover", "pressed"]:
		dashed.add_theme_stylebox_override(st, _dashed())
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		dashed.add_theme_color_override(k, UIKit.INK)
	dashed.add_theme_constant_override("shadow_offset_x", 0)
	dashed.add_theme_constant_override("shadow_offset_y", 0)
	dashed.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	UIKit.label(p, "El inventario y el aspecto viajan con el personaje a cualquier mundo.", 22, 418, 13, UIKit.MUTED, 656, HORIZONTAL_ALIGNMENT_CENTER)
	UIKit.button(p, "Volver", 22, 447, 140, 40, show_title)
	var go := UIKit.button(p, "Elegir mundo  >", 458, 447, 220, 40, show_worlds, "verde")
	go.disabled = char_name == ""
	if screen.first == null:
		screen.first = dashed
	var broken := Profiles.broken()
	if not broken.is_empty():
		set_status("No se puede leer el personaje «%s» ni sus copias." % broken[0])
	UIHints.make(c, [["Enter", "A", "Elegir"], ["E", "X", "Editar"], ["Supr", "Y", "Borrar"], ["Esc", "B", "Atrás"]])
	_done()

func _dashed() -> StyleBoxTexture:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color("f5e6bd"))
	for i in 48:
		if (i / 6) % 2 == 0:
			for t in 3:
				for q in [Vector2i(i, t), Vector2i(i, 47 - t), Vector2i(t, i), Vector2i(47 - t, i)]:
					img.set_pixelv(q, Color("9a7244"))
	var s := StyleBoxTexture.new()
	s.texture = ImageTexture.create_from_image(img)
	s.set_texture_margin_all(3)
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return s

func _scroll(parent: Control, x: float, y: float, w: float, h: float) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	parent.add_child(s)
	UIKit.at(s, x, y, w, h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(v)
	return v

## Elegir dos veces el mismo pasa a los mundos.
func _pick_char(nm: String) -> void:
	if nm == char_name:
		show_worlds()
	else:
		char_name = nm
		show_chars()

func _delete_char(nm: String) -> void:
	screen.confirm("¿Borrar el personaje «%s»? Se pierde su inventario." % nm, func():
		Profiles.delete(nm)
		if char_name == nm:
			char_name = ""
		show_chars())

# ------------------------------------------------------------------ 04 creador
func show_creator(edit: String = "") -> void:
	draft_old = edit
	var old := Profiles.load_profile(edit)
	draft = old if not old.is_empty() else Profiles.blank()
	view_dir = 1
	_build_creator()

func _build_creator(focus: String = "guardar") -> void:
	var c := _new_screen("creador")
	var marks := {}
	var a := UIKit.panel(c, 52, 50, 320, 580, "Aspecto")
	UIKit.label(a, "Nombre", 22, 30, 13, UIKit.MUTED)
	name_edit = _edit(a, draft["name"], 22, 48, 276, 36)
	name_edit.max_length = 14
	name_edit.text_changed.connect(func(t): draft["name"] = t)
	UIKit.label(a, "Color del nombre", 22, 98, 13, UIKit.MUTED)
	for i in NAME_COLORS.size():
		var hex: String = NAME_COLORS[i]
		var sw := UIKit.button(a, "", 22 + i * 39, 118, 32, 32, func():
			draft["color"] = hex
			_build_creator("color%d" % i))
		var sb := UIKit.flat(Color(hex), Color.BLACK if draft["color"] == hex else Color("4a2a14"), 3)
		for st in ["normal", "hover", "pressed"]:
			sw.add_theme_stylebox_override(st, sb)
		if draft["color"] == hex:
			UIKit.rect(sw, 0, 0, 32, 32, UIKit.ring(3, 3, Color("e2a51c")))
		marks["color%d" % i] = sw
	UIKit.label(a, "Cuerpo, tono de piel, peinado y color de pelo necesitan arte nuevo: el pack trae un aspecto por cada atuendo.", 22, 176, 13, UIKit.MUTED, 276)
	var v := UIKit.panel(c, 384, 50, 372, 580, "Vista previa")
	var box := UIKit.rect(v, 22, 34, 328, 392, UIKit.flat(Color("4a2a14")))
	box.clip_contents = true
	UIKit.tiled(box, "t_bosque_floor", 4, 4, 320, 384)
	var tex := Profiles.portrait(draft["role"], view_dir, draft.get("loadout", ""))
	if tex != null:
		var sz := tex.get_size() * 6.0
		UIKit.picture(box, tex, 164 - sz.x / 2, 375 - sz.y, sz.x, sz.y)
	marks["izq"] = UIKit.button(v, "Girar  " + InputHints.pick("Q", "LB"), 46, 434, 96, 34, func(): _turn(-1, "izq"), "", 14)
	UIKit.label(v, "8 direcciones", 142, 442, 13, UIKit.MUTED, 92, HORIZONTAL_ALIGNMENT_CENTER)
	marks["der"] = UIKit.button(v, InputHints.pick("E", "RB") + "  Girar", 234, 434, 96, 34, func(): _turn(1, "der"), "", 14)
	for k in 8:
		var t := UIKit.rect(v, 19 + k * 42, 482, 40, 50, UIKit.flat(Color("d8bd86"), Color("e2a51c") if k == view_dir else Color("9a7244"), 3))
		t.clip_contents = true
		var tx := Profiles.portrait(draft["role"], k, draft.get("loadout", ""))
		if tx != null:
			var s := tx.get_size()
			UIKit.picture(t, tx, 20 - s.x / 2, 48 - s.y, s.x, s.y)
	var r := UIKit.panel(c, 768, 50, 450, 580, "Ropa")
	UIKit.label(r, "Ropa básica inicial (solo aspecto)", 78, 30, 13, UIKit.MUTED)
	var roles := Profiles.roles()
	for i in roles.size():
		var id: String = roles[i]
		var card := UIKit.card(r, 78 + (i % 3) * 106, 52 + (i / 3) * 118, 100, 112, func(): _set_role(id), id == draft["role"])
		marks[id] = card
		var tx := Profiles.portrait(id, 0)
		if tx != null:
			var s := tx.get_size() * 1.5
			var clip := Control.new()
			clip.clip_contents = true
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(clip)
			UIKit.at(clip, 4, 4, 92, 82)
			UIKit.picture(clip, tx, 46 - s.x / 2, 90 - s.y, s.x, s.y)
		UIKit.label(card, Profiles.role_name(id), 0, 86, 15, UIKit.INK, 100, HORIZONTAL_ALIGNMENT_CENTER)
	marks["azar"] = UIKit.button(r, "Atuendo aleatorio", 78, 444, 318, 40, _random)
	marks["cancelar"] = UIKit.button(c, "Cancelar", 412, 645, 156, 38, _creator_back)
	marks["guardar"] = UIKit.button(c, "Guardar personaje", 579, 645, 258, 38, _save_char, "verde")
	screen.first = marks.get(focus, marks["guardar"])
	UIHints.make(c, [["Enter", "A", "Elegir"], ["Z", "X", "Aleatorio"], ["Q E", "LB RB", "Girar"], ["Esc", "B", "Atrás"]])
	_done()

func _turn(d: int, focus: String = "guardar") -> void:
	view_dir = posmod(view_dir + d, 8)
	_build_creator(focus)

func _set_role(id: String) -> void:
	draft["role"] = id
	draft.erase("loadout")
	_build_creator(id)

func _random() -> void:
	var roles := Profiles.roles()
	draft["color"] = NAME_COLORS.pick_random()
	_set_role(roles.pick_random())

func _creator_back() -> void:
	if Profiles.list().is_empty():
		show_title()
	else:
		show_chars()

func _save_char() -> void:
	var nm := SaveStore.safe_name(String(draft["name"]).strip_edges()) if String(draft["name"]).strip_edges() != "" else "Viajero"
	if nm != draft_old and Profiles.exists(nm):
		set_status("Ya existe un personaje llamado «%s»." % nm)
		return
	draft["name"] = nm
	if Profiles.save(draft):
		if draft_old != "" and draft_old != nm:
			Profiles.delete(draft_old)
		char_name = nm
		show_chars()
	else:
		set_status("No se pudo guardar el personaje.")

func _edit(parent: Control, text: String, x: float, y: float, w: float, h: float) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	parent.add_child(e)
	UIKit.at(e, x, y, w, h)
	return e

# ------------------------------------------------------------------ 03 mundos
static func ago(unix: int) -> String:
	var d := int((Time.get_unix_time_from_system() - unix) / 86400.0)
	if d <= 0:
		return "Jugado hoy"
	if d == 1:
		return "Jugado ayer"
	if d < 14:
		return "Hace %d días" % d
	return "Hace %d semanas" % (d / 7)

static func km(r: float) -> String:
	return ("%.1f" % (r / 1000.0)).replace(".0", "").replace(".", ",") + " km" if r >= 1000.0 else "%d m" % int(r)

func show_worlds(focus_new: bool = false) -> void:
	var c := _new_screen("mundos")
	var list := SaveStore.list_worlds()
	if not SaveStore.exists(world_sel):
		world_sel = list[0]["name"] if not list.is_empty() else ""
	_steps(c, 1)
	var p := UIKit.panel(c, 120, 92, 640, 540, "Elige mundo", "pergamino", 222.0)
	var sc := _scroll(p, 16, 28, 610, 440)
	for w in list:
		var row := Control.new()
		row.custom_minimum_size = Vector2(596, 78)
		sc.add_child(row)
		var nm: String = w["name"]
		var card := UIKit.card(row, 6, 3, 588, 72, func(): _pick_world(nm), nm == world_sel)
		var art: String = ["t_bosque_floor", "t_nieve_floor", "t_playa_floor"][absi(int(w.get("seed", 0))) % 3]
		var frame := UIKit.rect(card, 12, 8, 56, 56, UIKit.flat(Color("4a2a14")))
		UIKit.tiled(frame, art, 3, 3, 50, 50)
		UIKit.label(card, nm, 82, 14, 20)
		UIKit.label(card, "Semilla %d · radio %s" % [w.get("seed", 0), km(float(w.get("radius", 62500.0)))], 82, 44, 13, UIKit.MUTED)
		var when: String = "Dañado: hay copia" if w["recovered"] else ago(int(w["saved_at"]))
		UIKit.label(card, when, 372, 28, 13, WARN if w["recovered"] else UIKit.MUTED, 200, HORIZONTAL_ALIGNMENT_RIGHT)
		if w["recovered"] and nm == world_sel and message == "":
			message = "«%s» estaba dañado: se usará la copia del %s." % [nm, SaveStore.when_text(int(w["saved_at"]))]
		if nm == world_sel:
			screen.first = card
	if list.is_empty():
		UIKit.label(p, "Todavía no hay mundos. Crea uno a la derecha.", 22, 200, 16, UIKit.MUTED, 596, HORIZONTAL_ALIGNMENT_CENTER)
	UIKit.button(p, "Volver", 14, 481, 100, 40, show_chars)
	var del := UIKit.button(p, "Borrar", 120, 481, 90, 40, _delete_world, "rojo")
	var exp := UIKit.button(p, "Exportar", 216, 481, 104, 40, _export_world)
	UIKit.button(p, "Importar", 326, 481, 104, 40, _open_import)
	var verb := "Jugar en " if mode == "solo" else "Abrir "
	var go := UIKit.button(p, verb + world_sel if world_sel != "" and world_sel.length() <= 11 else verb.split(" ")[0], 436, 481, 190, 40, _enter_world, "verde")
	for b in [del, exp, go]:
		b.disabled = world_sel == ""
	var n := UIKit.panel(c, 786, 92, 374, 540)
	UIKit.label(n, "Crear mundo nuevo", 22, 34, 20)
	UIKit.label(n, "Nombre", 22, 70, 13, UIKit.MUTED)
	var wname := _edit(n, SaveStore.free_name("Mi mundo"), 22, 86, 330, 36)
	wname.name = "wname"
	wname.max_length = 32
	UIKit.label(n, "Semilla (vacía = al azar)", 22, 132, 13, UIKit.MUTED)
	seed_edit = _edit(n, str(randi() % 1000000), 22, 150, 232, 36)
	UIKit.button(n, "Al azar", 262, 149, 90, 38, func(): seed_edit.text = str(randi() % 1000000))
	UIKit.label(n, "Mundo", 22, 200, 13, UIKit.MUTED)
	UIKit.label(n, "8 reinos en %s de radio,\ncon cuevas, ruinas y mar." % km(World.new_radius()), 22, 220, 14, UIKit.MUTED)
	UIKit.label(n, "Dificultad", 22, 278, 13, UIKit.MUTED)
	var levels: Array = []
	for i in DIFFICULTIES.size():
		var d: Array = DIFFICULTIES[i]
		var b := UIKit.button(n, d[1], 22 + i * 111, 300, 106, 36, Callable(), "" if d[0] == main.new_difficulty else "no", 14)
		levels.append(b)
		b.pressed.connect(func():
			main.new_difficulty = d[0]
			for j in levels.size():
				for st in ["normal", "hover", "pressed"]:
					levels[j].add_theme_stylebox_override(st, UIKit.box("b_normal" if DIFFICULTIES[j][0] == d[0] else "b_no", 2, 8)))
	UIKit.label(n, "Estaciones", 22, 346, 13, UIKit.MUTED)
	var lengths: Array = []
	for i in SEASONS.size():
		var l: Array = SEASONS[i]
		var b := UIKit.button(n, l[1], 22 + i * 111, 364, 106, 40, Callable(), "" if l[0] == main.new_season_days else "no", 12)
		lengths.append(b)
		b.pressed.connect(func():
			main.new_season_days = l[0]
			for j in lengths.size():
				for st in ["normal", "hover", "pressed"]:
					lengths[j].add_theme_stylebox_override(st, UIKit.box("b_normal" if SEASONS[j][0] == l[0] else "b_no", 2, 8)))
	var create := UIKit.button(n, "Crear y entrar" if mode == "solo" else "Crear y abrir partida", 22, 412, 330, 36, func(): _create_world(wname.text), "verde")
	if mode == "multi":
		UIKit.label(n, "Unirse: código de invitación o IP", 22, 456, 13, UIKit.MUTED)
		ip_edit = _edit(n, "127.0.0.1", 22, 472, 220, 36)
		UIKit.button(n, "Unirse", 250, 471, 102, 38, _join)
	var prof := Profiles.load_profile(char_name)
	var info := UIKit.label(c, "Personaje: %s (%s)%s" % [char_name, Profiles.role_name(prof.get("role", "")).to_lower(),
		" · puerto %d" % main.PORT if mode == "multi" else ""], 120, 645, 14, Color.WHITE)
	UIKit.outline(info)
	if screen.first == null or focus_new:
		screen.first = create
	UIHints.make(c, [["Enter", "A", "Elegir"], ["N", "Y", "Nuevo mundo"], ["Esc", "B", "Atrás"]])
	var broken := SaveStore.broken_worlds()
	if not broken.is_empty() and message == "":
		message = ("«%s» es de una versión más nueva del juego." if broken[0]["newer"] else "«%s» está dañado y no queda copia buena.") % broken[0]["name"]
	set_status(message)
	message = ""
	_done()

func _pick_world(nm: String) -> void:
	if nm == world_sel:
		_enter_world()
	else:
		world_sel = nm
		show_worlds()

func _enter_world() -> void:
	if world_sel == "":
		return
	main.play(Profiles.load_profile(char_name), world_sel, 0, World.new_radius(), mode == "multi")

func _create_world(nm: String) -> void:
	var clean := SaveStore.free_name(nm if nm.strip_edges() != "" else "Mi mundo")
	var text := seed_edit.text.strip_edges()
	var sd: int = randi() % 1000000 if text == "" else main.seed_from_text(text)
	world_sel = clean
	main.play(Profiles.load_profile(char_name), clean, sd, World.new_radius(), mode == "multi")

func _join() -> void:
	main.join(Profiles.load_profile(char_name), ip_edit.text.strip_edges())

func _delete_world() -> void:
	screen.confirm("¿Borrar el mundo «%s»? No se puede deshacer." % world_sel, func():
		SaveStore.delete_world(world_sel)
		world_sel = ""
		show_worlds())

func _export_world() -> void:
	var path := SaveStore.export_world(world_sel)
	message = "No se pudo exportar." if path == "" else "Exportado a: %s" % ProjectSettings.globalize_path(path)
	print(message)
	show_worlds()

func _open_import() -> void:
	if _dialog == null:
		_dialog = FileDialog.new()
		_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_dialog.use_native_dialog = true
		_dialog.title = "Importar mundo"
		_dialog.filters = PackedStringArray(["*.paradice, *.zip ; Mundos"])
		_dialog.file_selected.connect(import_file)
		add_child(_dialog)
	_dialog.current_dir = SaveStore.export_dir()
	_dialog.popup_centered(Vector2i(800, 500))

func import_file(path: String) -> void:
	var nm := SaveStore.import_world(path)
	if nm == "":
		message = "Ese archivo no es un mundo válido."
	else:
		world_sel = nm
		message = "Mundo importado como «%s»." % nm
	show_worlds()

# ------------------------------------------------------------------ 05-07 ajustes
func show_settings() -> void:
	page = "ajustes"
	if screen != null:
		remove_child(screen)
		screen.queue_free()
	var s := SettingsMenu.new()
	screen = s
	add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.open(main, "bg_llano", show_title)

# ------------------------------------------------------------------ entrada
func back() -> void:
	if screen != null and screen.dismiss_confirm():
		return
	match page:
		"personajes":
			show_title()
		"mundos":
			show_chars()
		"creador":
			_creator_back()
		"ajustes":
			(screen as SettingsMenu).back()

## Personaje de la tarjeta enfocada (para editar o borrar con X / Y).
func _focused_char() -> String:
	var f := get_viewport().gui_get_focus_owner()
	var list := Profiles.list()
	if f != null:
		for d in list:
			for l in f.find_children("*", "Label", true, false):
				if l.text == d["name"]:
					return d["name"]
	return char_name

func _unhandled_input(ev: InputEvent) -> void:
	if not is_visible_in_tree() or screen == null or not ev.is_pressed() or ev.is_echo():
		return
	var key: int = ev.physical_keycode if ev is InputEventKey else 0
	var btn: int = ev.button_index if ev is InputEventJoypadButton else -1
	var used := true
	if key == KEY_F11:
		var v: Dictionary = Settings.data["video"]
		v["modo"] = "ventana" if v["modo"] != "ventana" else "completa"
		Settings.apply_video()
		Settings.save_file()
	elif ev.is_action_pressed("ui_cancel") or btn == JOY_BUTTON_B:
		back()
	elif page == "ajustes":
		used = (screen as SettingsMenu).handle(ev)
	elif page == "personajes" and (key == KEY_E or btn == JOY_BUTTON_X) and char_name != "":
		show_creator(_focused_char())
	elif page == "personajes" and (key == KEY_DELETE or btn == JOY_BUTTON_Y) and char_name != "":
		_delete_char(_focused_char())
	elif page == "mundos" and (key == KEY_N or btn == JOY_BUTTON_Y):
		(screen.canvas.find_child("wname", true, false) as LineEdit).grab_focus()
	elif page == "creador" and (key == KEY_Q or btn == JOY_BUTTON_LEFT_SHOULDER):
		_turn(-1)
	elif page == "creador" and (key == KEY_E or btn == JOY_BUTTON_RIGHT_SHOULDER):
		_turn(1)
	elif page == "creador" and (key == KEY_Z or btn == JOY_BUTTON_X):
		_random()
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()
