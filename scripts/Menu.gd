class_name Menu
extends Control

## Стартовое меню: киберпанк, всё в прокрутке.

signal start_training
signal start_room

const CYAN := Color(0.0, 0.9, 1.0)
const PINK := Color(1.0, 0.18, 0.58)
const INK := Color(0.02, 0.03, 0.055)
const TEXT := Color(0.85, 0.95, 1.0)

var net: Net
var weapon_index := 0
var status_label: Label
var code_input: LineEdit
var ip_input: LineEdit
var weapon_title: Label
var weapon_stats: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_fit()
	get_viewport().size_changed.connect(_fit)
	_build()

func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var glow := ColorRect.new()
	glow.color = Color(0.0, 0.9, 1.0, 0.06)
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	glow.anchor_bottom = 0.35
	add_child(glow)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 40)
	scroll.add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	margin.add_child(box)

	var title := Label.new()
	title.text = "AR STRIKE"
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", CYAN)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "КАМЕРА ТЕЛЕФОНА  ·  ДО 4 ИГРОКОВ  ·  БЕЗ СЕРВЕРА"
	sub.add_theme_font_size_override("font_size", 18)
	sub.add_theme_color_override("font_color", PINK)
	box.add_child(sub)

	box.add_child(_spacer(8))
	box.add_child(_weapon_card())
	box.add_child(_spacer(6))

	box.add_child(_button("ТРЕНИРОВКА", CYAN, func() -> void: start_training.emit()))

	var room_row := HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 12)
	code_input = _line_edit("КОД КОМНАТЫ, например 4821")
	room_row.add_child(code_input)
	room_row.add_child(_button("ИГРАТЬ ПО КОДУ", PINK, _on_room_pressed))
	box.add_child(room_row)

	var lan_row := HBoxContainer.new()
	lan_row.add_theme_constant_override("separation", 12)
	ip_input = _line_edit("IP для игры в одной Wi-Fi сети")
	lan_row.add_child(ip_input)
	lan_row.add_child(_button("ХОСТ В СЕТИ", CYAN, _on_host_lan))
	lan_row.add_child(_button("ВОЙТИ ПО IP", CYAN, _on_join_lan))
	box.add_child(lan_row)

	status_label = Label.new()
	status_label.text = "Выбери оружие и жми ТРЕНИРОВКА, чтобы проверить стрельбу одному"
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color(0.55, 0.8, 0.9))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(status_label)

	var hint := Label.new()
	hint.text = "Слева джойстик, справа свайп обзора, гироскоп работает автоматически"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.4, 0.6, 0.7))
	box.add_child(hint)

func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

func _weapon_card() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style())

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)

	row.add_child(_button("◀", CYAN, func() -> void: _cycle(-1)))

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	weapon_title = Label.new()
	weapon_title.add_theme_font_size_override("font_size", 34)
	info.add_child(weapon_title)
	weapon_stats = Label.new()
	weapon_stats.add_theme_font_size_override("font_size", 18)
	weapon_stats.add_theme_color_override("font_color", TEXT)
	info.add_child(weapon_stats)
	row.add_child(info)

	row.add_child(_button("▶", CYAN, func() -> void: _cycle(1)))
	_update_weapon()
	return panel

func _cycle(dir: int) -> void:
	weapon_index = (weapon_index + dir + Weapons.count()) % Weapons.count()
	_update_weapon()

func _update_weapon() -> void:
	var w := Weapons.get_weapon(weapon_index)
	if weapon_title == null:
		return
	weapon_title.text = w["name"]
	weapon_title.add_theme_color_override("font_color", w["color"])
	var rate := 1.0 / float(w["interval"])
	weapon_stats.text = "УРОН %d    ТЕМП %.1f/с    МАГАЗИН %d    ПЕРЕЗАРЯДКА %.1fс" % [
		int(w["damage"]), rate, int(w["mag"]), float(w["reload"])
	]

func _button(text: String, color: Color, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 62)
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _button_style(color, 0.10))
	b.add_theme_stylebox_override("hover", _button_style(color, 0.26))
	b.add_theme_stylebox_override("pressed", _button_style(color, 0.40))
	b.pressed.connect(action)
	return b

func _line_edit(placeholder: String) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(320, 62)
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 20)
	e.add_theme_color_override("font_color", TEXT)
	e.add_theme_color_override("font_placeholder_color", Color(0.35, 0.5, 0.6))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1, 1, 1, 0.05)
	st.border_color = Color(0.0, 0.9, 1.0, 0.45)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 16
	st.content_margin_right = 16
	e.add_theme_stylebox_override("normal", st)
	return e

func _button_style(color: Color, alpha: float) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(color.r, color.g, color.b, alpha)
	st.border_color = Color(color.r, color.g, color.b, 0.8)
	st.set_border_width_all(1)
	st.set_corner_radius_all(10)
	st.content_margin_left = 18
	st.content_margin_right = 18
	return st

func _panel_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.04, 0.06, 0.09, 0.9)
	st.border_color = Color(0.0, 0.9, 1.0, 0.35)
	st.set_border_width_all(1)
	st.set_corner_radius_all(12)
	st.content_margin_left = 20
	st.content_margin_right = 20
	st.content_margin_top = 16
	st.content_margin_bottom = 16
	return st

func _on_room_pressed() -> void:
	if net == null:
		return
	var code := code_input.text.strip_edges()
	if code.is_empty():
		code = net.make_code()
		code_input.text = code
	if net.join_room(code):
		_set_status("Комната " + code + ". Передай этот код друзьям")
		start_room.emit()

func _on_host_lan() -> void:
	if net == null:
		return
	if net.host_lan():
		_set_status("Локальная комната создана. Остальным нужно ввести твой IP")
		start_room.emit()

func _on_join_lan() -> void:
	if net == null:
		return
	var ip := ip_input.text.strip_edges()
	if ip.is_empty():
		_set_status("Введи IP хоста")
		return
	if net.join_lan(ip):
		start_room.emit()

func _set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text
