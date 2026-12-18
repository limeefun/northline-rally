extends Control

signal command(action: StringName)

const COVER := preload("res://assets/high-pass-cover.jpg")
const INK := Color("#121917")
const PAPER := Color("#f4f0de")
const SUBTLE := Color("#bfc9be")
const GOLD := Color("#f7d451")
const HAIRLINE := Color(0.92, 0.95, 0.88, 0.22)
const PANEL := Color(0.05, 0.08, 0.07, 0.88)
const GHOST_CYAN := Color("#a3dce1")
const UI_HEIGHT := 720.0
const SETTINGS_TABS: Array[StringName] = [&"tab_language", &"tab_screen", &"tab_controls"]
const LANGUAGE_BUTTONS: Array[StringName] = [&"interface_en", &"interface_ru", &"codriver_en", &"codriver_ru", &"back"]
const SCREEN_BUTTONS: Array[StringName] = [&"screen_fullscreen", &"screen_windowed", &"resolution_prev", &"resolution_next", &"back"]
const CONTROLS_BUTTONS: Array[StringName] = [&"input_keyboard", &"input_gamepad", &"back"]
const GAMEPAD_BUTTONS: Array[StringName] = [&"input_keyboard", &"input_gamepad", &"vibration", &"back"]
const MENU_BUTTONS: Array[StringName] = [&"primary", &"stage_prev", &"stage_next", &"vehicle", &"settings", &"quit"]

enum Phase { MENU, COUNTDOWN, RACING, PAUSED, FINISHED, SETTINGS }

class DisplayState:
	var phase := Phase.MENU
	var interface_language := "en"
	var codriver_language := "en"
	var total_time := 0.0
	var best_time := 0.0
	var penalty := 0.0
	var new_record := false
	var countdown_number := 3
	var show_start_signal := false
	var speed_kph := 0.0
	var gear := 1
	var stage_progress := 0.0
	var pace_note_level := 0
	var pace_note_is_left := false
	var pace_note_distance := 0.0
	var notice := ""
	var muted := false
	var headlights := false
	var has_ghost := false
	var ghost_time := 0.0
	var ghost_progress := 0.0
	var show_ghost_progress := false
	var has_split_delta := false
	var split_delta := 0.0
	var checkpoint := 0
	var stage_index := 0
	var stage_names: Array[String] = ["High Pass"]
	var stage_length := 0.0
	var stage_loading := false
	var pace_note_kind := ""
	var screen_mode := "windowed"
	var screen_resolution := Vector2i(1280, 720)
	var screen_resolutions: Array[Vector2i] = []
	var input_mode := "keyboard"
	var vibration_enabled := true

var _display: DisplayState
var _phase := -1
var _muted := false
var _interface_language := "en"
var _codriver_language := "en"
var _stage_index := 0
var _stage_loading := false
var _screen_mode := "windowed"
var _screen_resolution := Vector2i.ZERO
var _input_mode := "keyboard"
var _vibration_enabled := true
var _settings_tab := 0
var _stick_navigation := Vector2i.ZERO
var headlights := false
var vehicle_name := ""
var vehicle_credit := ""
var title_font: Font
var normal_font: Font
var bold_font: Font
var mono_font: Font
var dimmer: GradientTexture2D
var route := PackedVector2Array()
var route_distances := PackedFloat32Array()
var route_length := 1.0
var buttons: Dictionary[StringName, Button] = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	normal_font = ThemeDB.fallback_font
	var bold := SystemFont.new()
	bold.font_names = PackedStringArray(["Arial", "Liberation Sans", "Noto Sans"])
	bold.font_weight = 700
	bold_font = bold
	var title := SystemFont.new()
	title.font_names = PackedStringArray(["DIN Condensed", "Arial Narrow", "Liberation Sans Narrow"])
	title.font_weight = 800
	title_font = title
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Menlo", "Consolas", "DejaVu Sans Mono"])
	mono_font = mono

	var scrim := Gradient.new()
	scrim.offsets = PackedFloat32Array([0.0, 0.36, 0.68, 1.0])
	scrim.colors = PackedColorArray([
		Color(0.025, 0.034, 0.03, 0.94), Color(0.025, 0.034, 0.03, 0.83),
		Color(0.025, 0.034, 0.03, 0.13), Color(0.025, 0.034, 0.03, 0.0),
	])
	dimmer = GradientTexture2D.new()
	dimmer.gradient = scrim
	dimmer.width = 256
	dimmer.height = 2
	_create_button(&"primary", true)
	_create_button(&"pause", false)
	_create_button(&"mute", false)
	_create_button(&"menu", false)
	_create_button(&"quit", false)
	_create_button(&"restart", false)
	_create_button(&"vehicle", false)
	_create_button(&"settings", false)
	for action: StringName in [&"interface_en", &"interface_ru", &"codriver_en", &"codriver_ru", &"back",
		&"screen_fullscreen", &"screen_windowed", &"resolution_prev", &"resolution_next",
		&"input_keyboard", &"input_gamepad", &"vibration", &"stage_prev", &"stage_next"] + SETTINGS_TABS:
		_create_button(action, false)
	resized.connect(_layout_buttons)


func _create_button(action: StringName, primary: bool) -> void:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", bold_font)
	button.add_theme_color_override("font_color", INK if primary else PAPER)
	button.add_theme_color_override("font_hover_color", INK if primary else PAPER)
	button.add_theme_color_override("font_pressed_color", INK if primary else GOLD)
	button.add_theme_stylebox_override("normal", _button_style(GOLD if primary else PANEL))
	button.add_theme_stylebox_override("hover", _button_style(
		Color("#fff09a") if primary else Color(0.15, 0.20, 0.17, 0.97)))
	button.add_theme_stylebox_override("pressed", _button_style(
		Color("#d4ad32") if primary else Color(0.08, 0.12, 0.10, 0.97)))
	var focus := _button_style(Color.TRANSPARENT)
	focus.border_color = PAPER
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.pressed.connect(func() -> void: _press(action))
	button.hide()
	buttons[action] = button
	add_child(button)


func _button_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(3)
	style.set_border_width_all(1)
	style.border_color = Color(0.96, 0.98, 0.88, 0.22)
	return style


func set_route(points: PackedVector3Array, metres: float) -> void:
	route_length = metres
	route.clear()
	route_distances.clear()
	if points.is_empty():
		queue_redraw()
		return
	# Keep the plan view oriented consistently with the world, including roads
	# that return south or traverse east/west between adjacent valleys.
	var bounds := Rect2(Vector2(points[0].x, points[0].z), Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(Vector2(point.x, point.z))
	var scale_to_fit := minf(132.0 / maxf(bounds.size.x, 1.0), 81.0 / maxf(bounds.size.y, 1.0))
	var cumulative := 0.0
	for i in points.size():
		if i > 0:
			cumulative += points[i].distance_to(points[i - 1])
		if i % 3 == 0 or i == points.size() - 1:
			route.append((Vector2(points[i].x, points[i].z) - bounds.get_center()) * scale_to_fit)
			route_distances.append(cumulative)
	queue_redraw()


func present(display: DisplayState) -> void:
	# The caller reuses the snapshot, so keep the last values that affect the layout.
	var phase_changed := _phase != display.phase
	var layout_changed := phase_changed or _muted != display.muted \
		or _interface_language != display.interface_language or _codriver_language != display.codriver_language \
		or _stage_index != display.stage_index or _stage_loading != display.stage_loading or _screen_mode != display.screen_mode \
		or _screen_resolution != display.screen_resolution or _input_mode != display.input_mode \
		or _vibration_enabled != display.vibration_enabled
	var headlights_changed := headlights != display.headlights
	_display = display
	_phase = display.phase
	_muted = display.muted
	_interface_language = display.interface_language
	_codriver_language = display.codriver_language
	_stage_index = display.stage_index
	_stage_loading = display.stage_loading
	_screen_mode = display.screen_mode
	_screen_resolution = display.screen_resolution
	_input_mode = display.input_mode
	_vibration_enabled = display.vibration_enabled
	if phase_changed and _phase == Phase.SETTINGS:
		_settings_tab = 0
	if phase_changed:
		_stick_navigation = Vector2i.ZERO
	headlights = display.headlights
	if layout_changed:
		_layout_buttons()
	if layout_changed or headlights_changed or _phase == Phase.COUNTDOWN or _phase == Phase.RACING:
		queue_redraw()


func set_vehicle(model_name: String, credit: String) -> void:
	vehicle_name = model_name
	vehicle_credit = credit
	_layout_buttons()
	queue_redraw()


func _ui_scale() -> float:
	return minf(size.y / UI_HEIGHT, size.x / 970.0)


func _layout_buttons() -> void:
	if buttons.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner()
	for button: Button in buttons.values():
		button.hide()
	buttons[&"primary"].disabled = _phase == Phase.MENU and _stage_loading
	var ui_scale := _ui_scale()
	if ui_scale <= 0.0:
		return
	var view := size / ui_scale
	var menu_top := (view.y - UI_HEIGHT) * 0.5
	var y := menu_top + 464.0
	var center := view * 0.5
	match _phase:
		Phase.MENU:
			_position_button(&"stage_prev", "‹", Rect2(62, menu_top + 347, 39, 56), 26)
			_position_button(&"stage_next", "›", Rect2(393, menu_top + 347, 39, 56), 26)
			_position_button(&"vehicle", "V    %s    ›" % vehicle_name,
				Rect2(62.0, y - 46.0, 370.0, 36.0), 13)
			var start_label := _localized("PREPARING…", "ПОДГОТОВКА…") if _stage_loading else _localized("START STAGE   ›", "НАЧАТЬ ЗАЕЗД   ›")
			_position_button(&"primary", start_label, Rect2(62.0, y, 166.0, 55.0), 13)
			_position_button(&"settings", _localized("F1  SETTINGS", "F1  НАСТРОЙКИ"), Rect2(236.0, y, 117.0, 55.0), 13)
			_position_button(&"quit", _localized("EXIT", "ВЫХОД"), Rect2(361.0, y, 71.0, 55.0), 13)
		Phase.SETTINGS:
			_layout_settings(center)
		Phase.PAUSED:
			_position_button(&"primary", _localized("RESUME", "ПРОДОЛЖИТЬ"), Rect2(center.x - 190.0, center.y + 53.0, 380.0, 53.0))
			_position_button(&"restart", _localized("RESTART", "ЗАНОВО"), Rect2(center.x - 190.0, center.y + 116.0, 185.0, 45.0))
			_position_button(&"menu", _localized("MAIN MENU", "В МЕНЮ"), Rect2(center.x + 5.0, center.y + 116.0, 185.0, 45.0))
			_position_button(&"mute", _localized("UNMUTE", "ВКЛЮЧИТЬ ЗВУК") if _muted else _localized("MUTE", "ОТКЛЮЧИТЬ ЗВУК"),
				Rect2(center.x - 190.0, center.y + 171.0, 380.0, 41.0))
		Phase.FINISHED:
			_position_button(&"primary", _localized("RETRY STAGE", "ПОВТОРИТЬ ЗАЕЗД"), Rect2(center.x - 194.0, center.y + 131.0, 246.0, 52.0))
			_position_button(&"menu", _localized("MAIN MENU", "В МЕНЮ"), Rect2(center.x + 62.0, center.y + 131.0, 132.0, 52.0))
		Phase.COUNTDOWN, Phase.RACING:
			_position_button(&"pause", "Ⅱ", Rect2(view.x - 79.0, 27.0, 47.0, 43.0), 22)
	var active := _focus_actions()
	for action: StringName in active:
		buttons[action].focus_mode = Control.FOCUS_ALL
	if focused is Button and focused.visible and not focused.disabled and focused.focus_mode == Control.FOCUS_ALL:
		focused.grab_focus()
	elif not active.is_empty():
		var first := &"interface_ru" if _phase == Phase.SETTINGS and _settings_tab == 0 and _interface_language == "ru" else active[0]
		# Keyboard still uses direct menu shortcuts; show a selection in settings or when a gamepad is active.
		if _phase == Phase.SETTINGS or _input_mode == "gamepad":
			buttons[first].grab_focus()


func _layout_settings(center: Vector2) -> void:
	var labels := [_localized("LANGUAGE", "ЯЗЫК"), _localized("SCREEN", "ЭКРАН"), _localized("CONTROLS", "УПРАВЛЕНИЕ")]
	for index in SETTINGS_TABS.size():
		_position_choice(SETTINGS_TABS[index], labels[index], Rect2(center.x - 402 + 272 * index, center.y - 203, 260, 44), index == _settings_tab, 15)
	var left := center.x - 224.0
	var right := center.x + 8.0
	match _settings_tab:
		0:
			_position_choice(&"interface_en", "English", Rect2(left, center.y - 64, 216, 49), _interface_language == "en")
			_position_choice(&"interface_ru", "Русский", Rect2(right, center.y - 64, 216, 49), _interface_language == "ru")
			_position_choice(&"codriver_en", "English", Rect2(left, center.y + 67, 216, 49), _codriver_language == "en")
			_position_choice(&"codriver_ru", "Русский", Rect2(right, center.y + 67, 216, 49), _codriver_language == "ru")
		1:
			_position_choice(&"screen_fullscreen", _localized("Fullscreen", "Полный экран"), Rect2(left, center.y - 64, 216, 49), _screen_mode == "fullscreen")
			_position_choice(&"screen_windowed", _localized("Windowed", "В окне"), Rect2(right, center.y - 64, 216, 49), _screen_mode == "windowed")
			_position_button(&"resolution_prev", "‹", Rect2(left, center.y + 67, 62, 49), 23)
			_position_button(&"resolution_next", "›", Rect2(center.x + 162, center.y + 67, 62, 49), 23)
		2:
			_position_choice(&"input_keyboard", _localized("Keyboard", "Клавиатура"), Rect2(left, center.y - 127, 216, 44), _input_mode == "keyboard")
			_position_choice(&"input_gamepad", _localized("Gamepad", "Геймпад"), Rect2(right, center.y - 127, 216, 44), _input_mode == "gamepad")
			if _input_mode == "gamepad":
				var label := _localized("Rumble: on", "Вибрация: вкл.") if _vibration_enabled else _localized("Rumble: off", "Вибрация: выкл.")
				_position_choice(&"vibration", label, Rect2(center.x + 237, center.y - 127, 165, 44), _vibration_enabled, 14)
	_position_button(&"back", _localized("‹  BACK (ESC)", "‹  НАЗАД (ESC)"), Rect2(center.x - 402, center.y + 237, 200, 42), 14)


func _position_button(action: StringName, label: String, rect: Rect2, font_size := 14) -> void:
	var button := buttons[action]
	var ui_scale := _ui_scale()
	button.text = label
	button.add_theme_font_size_override("font_size", roundi(font_size * ui_scale))
	button.position = rect.position * ui_scale
	button.size = rect.size * ui_scale
	button.show()


func _position_choice(action: StringName, label: String, rect: Rect2, selected: bool, font_size := 17) -> void:
	var button := buttons[action]
	button.add_theme_color_override("font_color", INK if selected else PAPER)
	button.add_theme_color_override("font_hover_color", INK if selected else PAPER)
	button.add_theme_color_override("font_focus_color", INK if selected else PAPER)
	button.add_theme_color_override("font_pressed_color", INK if selected else GOLD)
	button.add_theme_stylebox_override("normal", _button_style(GOLD if selected else PANEL))
	button.add_theme_stylebox_override("hover", _button_style(
		Color("#fff09a") if selected else Color(0.15, 0.20, 0.17, 0.97)))
	button.add_theme_stylebox_override("pressed", _button_style(
		Color("#d4ad32") if selected else Color(0.08, 0.12, 0.10, 0.97)))
	_position_button(action, label, rect, font_size)


func _settings_focus_index() -> int:
	return _focus_index(_focus_actions())


func _focus_actions() -> Array[StringName]:
	match _phase:
		Phase.MENU:
			return MENU_BUTTONS.slice(1) if _stage_loading else MENU_BUTTONS
		Phase.SETTINGS:
			match _settings_tab:
				1: return SCREEN_BUTTONS + SETTINGS_TABS
				2:
					return (GAMEPAD_BUTTONS if _input_mode == "gamepad" else CONTROLS_BUTTONS) + SETTINGS_TABS
			return LANGUAGE_BUTTONS + SETTINGS_TABS
		Phase.PAUSED:
			return [&"primary", &"restart", &"menu", &"mute"]
		Phase.FINISHED:
			return [&"primary", &"menu"]
	return []


func _focus_index(actions: Array[StringName]) -> int:
	var owner := get_viewport().gui_get_focus_owner()
	for index in actions.size():
		if buttons[actions[index]] == owner:
			return index
	return -1


func _press(action: StringName) -> void:
	var tab := SETTINGS_TABS.find(action)
	if tab >= 0:
		_settings_tab = tab
		_layout_buttons()
		queue_redraw()
	else:
		command.emit(action)


func _move_focus(actions: Array[StringName], direction: Vector2) -> void:
	var focused := maxi(0, _focus_index(actions))
	var current := buttons[actions[focused]].get_rect()
	var perpendicular := Vector2(absf(direction.y), absf(direction.x))
	var nearest := focused
	var best_score := INF
	for index in actions.size():
		var candidate := buttons[actions[index]].get_rect()
		var difference := candidate.get_center() - current.get_center()
		var forward := difference.dot(direction)
		if forward <= 2.0:
			continue
		var off_axis := absf(difference.cross(direction))
		var aligned := off_axis < (current.size + candidate.size).dot(perpendicular) * 0.5
		var score := forward + off_axis * 0.15 if aligned else forward + 1000.0 + off_axis * 2.6
		if score < best_score:
			best_score = score
			nearest = index
	buttons[actions[nearest]].grab_focus()


func _handle_navigation(event: InputEvent) -> bool:
	var actions := _focus_actions()
	if actions.is_empty():
		return false
	var direction := Vector2.ZERO
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var axis_value := signi(roundi(event.axis_value)) if absf(event.axis_value) >= 0.65 else 0
		if event.axis == JOY_AXIS_LEFT_X:
			if _stick_navigation.x != axis_value:
				_stick_navigation.x = axis_value
				direction.x = float(axis_value)
		else:
			if _stick_navigation.y != axis_value:
				_stick_navigation.y = axis_value
				direction.y = float(axis_value)
		if direction != Vector2.ZERO:
			_move_focus(actions, direction)
		return true
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_DPAD_LEFT: direction = Vector2.LEFT
			JOY_BUTTON_DPAD_RIGHT: direction = Vector2.RIGHT
			JOY_BUTTON_DPAD_UP: direction = Vector2.UP
			JOY_BUTTON_DPAD_DOWN: direction = Vector2.DOWN
			JOY_BUTTON_A:
				buttons[actions[maxi(0, _focus_index(actions))]].pressed.emit()
				return true
			JOY_BUTTON_B:
				match _phase:
					Phase.SETTINGS: command.emit(&"back")
					Phase.PAUSED: command.emit(&"primary")
					Phase.FINISHED: command.emit(&"menu")
				return true
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
				if _phase != Phase.SETTINGS:
					return false
				var step := -1 if event.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
				_press(SETTINGS_TABS[posmod(_settings_tab + step, SETTINGS_TABS.size())])
				buttons[SETTINGS_TABS[_settings_tab]].grab_focus()
				return true
			_:
				return false
		_move_focus(actions, direction)
		return true
	return false


func handle_menu_input(event: InputEvent) -> bool:
	if _phase == Phase.MENU and event is InputEventKey and event.pressed:
		var key: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if key in [KEY_LEFT, KEY_RIGHT]:
			if not event.echo:
				command.emit(&"stage_prev" if key == KEY_LEFT else &"stage_next")
			return true
	return _handle_navigation(event)


func handle_settings_input(event: InputEvent) -> bool:
	if _handle_navigation(event):
		return true
	if not event is InputEventKey or not event.pressed:
		return false
	var key: Key = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	var actions := _focus_actions()
	var focused := maxi(0, _focus_index(actions))
	match key:
		KEY_ESCAPE, KEY_F1:
			if not event.echo:
				command.emit(&"back")
			return true
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not event.echo:
				buttons[actions[focused]].pressed.emit()
			return true
		KEY_TAB:
			focused = posmod(focused + (-1 if event.shift_pressed else 1), actions.size())
			buttons[actions[focused]].grab_focus()
		KEY_LEFT:
			_move_focus(actions, Vector2.LEFT)
		KEY_RIGHT:
			_move_focus(actions, Vector2.RIGHT)
		KEY_UP:
			_move_focus(actions, Vector2.UP)
		KEY_DOWN:
			_move_focus(actions, Vector2.DOWN)
		_:
			return false
	return true


func _localized(english: String, russian: String) -> String:
	return russian if _interface_language == "ru" else english


func _draw() -> void:
	var ui_scale := _ui_scale()
	if ui_scale <= 0.0 or _display == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ui_scale)
	var view := size / ui_scale
	if _phase == Phase.MENU:
		_draw_title(view)
	elif _phase == Phase.SETTINGS:
		_draw_settings(view)
	else:
		_draw_instruments(view)
		match _phase:
			Phase.PAUSED:
				_draw_pause(view)
			Phase.FINISHED:
				_draw_results(view)


func _draw_cover(view: Vector2) -> void:
	var source := COVER.get_size()
	var cover_scale := maxf(view.x / source.x, view.y / source.y)
	var source_size := view / cover_scale
	var crop := Rect2((source - source_size) * Vector2(0.62, 0.5), source_size)
	draw_texture_rect_region(COVER, Rect2(Vector2.ZERO, view), crop)
	draw_texture_rect(dimmer, Rect2(Vector2.ZERO, view), false)


func _draw_settings(view: Vector2) -> void:
	_draw_cover(view)
	_panel(Rect2(Vector2.ZERO, view), Color(0.025, 0.035, 0.03, 0.62))
	var center := view * 0.5
	_panel(Rect2(center - Vector2(438, 310), Vector2(876, 620)), INK)
	_panel(Rect2(center - Vector2(438, 310), Vector2(876, 3)), GOLD)
	_text(center + Vector2(-402, -249), _localized("Settings", "Настройки"), 38, PAPER, bold_font)
	draw_line(center + Vector2(-402, -144), center + Vector2(402, -144), HAIRLINE)
	draw_line(center + Vector2(-402, 220), center + Vector2(402, 220), HAIRLINE)
	match _settings_tab:
		0:
			_text(center + Vector2(-224, -84), _localized("INTERFACE LANGUAGE", "ЯЗЫК ИНТЕРФЕЙСА"), 14, SUBTLE, bold_font)
			_text(center + Vector2(-224, 47), _localized("CO-DRIVER LANGUAGE", "ЯЗЫК ШТУРМАНА"), 14, SUBTLE, bold_font)
		1:
			_text(center + Vector2(-224, -84), _localized("DISPLAY MODE", "РЕЖИМ ЭКРАНА"), 14, SUBTLE, bold_font)
			_text(center + Vector2(-224, 47), _localized("RESOLUTION", "РАЗРЕШЕНИЕ"), 14, SUBTLE, bold_font)
			_panel(Rect2(center + Vector2(-150, 67), Vector2(300, 49)), Color("#202a25"))
			_center(center + Vector2(0, 98), "%d × %d" % [_screen_resolution.x, _screen_resolution.y], 22, PAPER, mono_font)
			if not _display.screen_resolutions.is_empty():
				var resolution_index := _display.screen_resolutions.find(_screen_resolution)
				_center(center + Vector2(0, 145), "%d / %d" % [resolution_index + 1, _display.screen_resolutions.size()], 12, SUBTLE, mono_font)
		2:
			if _input_mode == "gamepad":
				_draw_controller_scheme(center + Vector2(0, 45))
			else:
				_draw_keyboard_scheme(center + Vector2(0, 45))
	var sound_label := _localized("M  ·  SOUND OFF", "M  ·  ЗВУК ВЫКЛ.") if _muted else _localized("M  ·  SOUND ON", "M  ·  ЗВУК ВКЛ.")
	var nav_label := _localized("ARROWS / D-PAD   ·   ENTER / A   ·   ESC / B", "СТРЕЛКИ / D-PAD   ·   ENTER / A   ·   ESC / B")
	if _input_mode == "gamepad":
		nav_label = _localized("D-PAD   ·   A SELECT   ·   B BACK   ·   LB/RB TABS", "D-PAD   ·   A ВЫБОР   ·   B НАЗАД   ·   LB/RB ВКЛАДКИ")
		sound_label = sound_label.replace("M  ·", "R3  ·")
	_text(center + Vector2(-182, 262), nav_label, 12, SUBTLE, bold_font)
	var sound_width := bold_font.get_string_size(sound_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_text(center + Vector2(402 - sound_width, 262), sound_label, 12, SUBTLE, bold_font)


func _diagram_part(rect: Rect2, fill: Color, radius: int, border := HAIRLINE) -> void:
	var part := StyleBoxFlat.new()
	part.bg_color = fill
	part.set_corner_radius_all(radius)
	part.set_border_width_all(1)
	part.border_color = border
	draw_style_box(part, rect)


func _keycap(origin: Vector2, position: Vector2, width: float, label: String, active := false) -> void:
	var fill := Color("#293a32") if active else Color("#202a25")
	_diagram_part(Rect2(origin + position, Vector2(width, 29)), fill, 4, GOLD if active else HAIRLINE)
	_center(origin + position + Vector2(width * 0.5, 19), label, 12, GOLD if active else PAPER, bold_font)


func _callout(origin: Vector2, target: Vector2, y: float, left: bool, title: String, binding: String) -> void:
	var side := -1.0 if left else 1.0
	var edge := Vector2(side * 215, y)
	var start := Vector2(side * 186, y)
	draw_polyline(PackedVector2Array([origin + target, origin + start, origin + edge]), Color("#8c9b90"), 1.15, true)
	draw_circle(origin + target, 3, GOLD, true, -1, true)
	var label_x := -402.0 if left else 230.0
	_text(origin + Vector2(label_x, y - 3), title, 14, PAPER, bold_font)
	_text(origin + Vector2(label_x, y + 15), binding, 12, GOLD, mono_font)


func _draw_controller_scheme(origin: Vector2) -> void:
	# Shoulder controls are drawn behind the front shell, as on a standard dual-stick controller.
	for side in [-1.0, 1.0]:
		var shoulder_x: float = -130 if side < 0 else 55
		_diagram_part(Rect2(origin + Vector2(shoulder_x, -81), Vector2(75, 29)), Color("#26382e"), 9, HAIRLINE)
		_center(origin + Vector2(shoulder_x + 37.5, -63), "LT" if side < 0 else "RT", 11, GOLD, bold_font)
		_diagram_part(Rect2(origin + Vector2(shoulder_x, -52), Vector2(75, 24)), Color("#35463c"), 5, HAIRLINE)
		_center(origin + Vector2(shoulder_x + 37.5, -36), "LB" if side < 0 else "RB", 11, SUBTLE, bold_font)
	var shell := PackedVector2Array([
		Vector2(-130, -30), Vector2(-112, -43), Vector2(-58, -43), Vector2(-33, -34),
		Vector2(33, -34), Vector2(58, -43), Vector2(112, -43), Vector2(130, -30),
		Vector2(147, 6), Vector2(166, 65), Vector2(165, 91), Vector2(151, 107),
		Vector2(134, 109), Vector2(117, 96), Vector2(84, 55), Vector2(42, 54),
		Vector2(-42, 54), Vector2(-84, 55), Vector2(-117, 96), Vector2(-134, 109),
		Vector2(-151, 107), Vector2(-165, 91), Vector2(-166, 65), Vector2(-147, 6),
	])
	for i in shell.size():
		shell[i] += origin
	draw_colored_polygon(shell, Color("#28382e"))
	shell.append(shell[0])
	draw_polyline(shell, Color("#9ca99c"), 2.0, true)
	for stick in [Vector2(-89, -5), Vector2(48, 28)]:
		draw_circle(origin + stick, 22, Color("#0b110e"), true, -1, true)
		draw_circle(origin + stick, 16, Color("#42534a"), true, -1, true)
		draw_circle(origin + stick, 12, HAIRLINE, false, 1.1, true)
	var dpad := origin + Vector2(-48, 29)
	_diagram_part(Rect2(dpad - Vector2(7, 20), Vector2(14, 40)), Color("#101813"), 3)
	_diagram_part(Rect2(dpad - Vector2(20, 7), Vector2(40, 14)), Color("#101813"), 3)
	for i in 2:
		var utility_x := -28.0 + 56 * i
		_diagram_part(Rect2(origin + Vector2(utility_x - 15, -25), Vector2(30, 16)), INK, 6)
		_center(origin + Vector2(utility_x, -13), "◀" if i == 0 else "▶", 9, SUBTLE, bold_font)
	var face_buttons := [Vector2(95, -24), Vector2(72, -1), Vector2(118, -1), Vector2(95, 22)]
	var face_labels := ["Y", "X", "B", "A"]
	for i in face_buttons.size():
		var face: Vector2 = origin + face_buttons[i]
		draw_circle(face, 11, INK, true, -1, true)
		draw_circle(face, 11, HAIRLINE, false, 1.3, true)
		_center(face + Vector2(0, 4), face_labels[i], 12, GOLD if i < 2 else PAPER, bold_font)
	_callout(origin, Vector2(-125, -67), -76, true, _localized("Brake / reverse", "Тормоз / назад"), "LT")
	_callout(origin, Vector2(-125, -45), -23, true, _localized("Headlights", "Фары"), "LB")
	_callout(origin, Vector2(-105, -5), 30, true, _localized("Steering", "Руль"), "LEFT STICK")
	_callout(origin, Vector2(-43, -17), 83, true, _localized("Restart", "Перезапуск"), "SELECT")
	_callout(origin, Vector2(125, -67), -76, false, _localized("Throttle", "Газ"), "RT")
	_callout(origin, Vector2(125, -45), -23, false, _localized("Recover", "Возврат на трассу"), "RB")
	_callout(origin, Vector2(105, -24), 30, false, _localized("Camera", "Камера"), "Y")
	_callout(origin, Vector2(76, -2), 83, false, _localized("Handbrake", "Ручник"), "X")
	_callout(origin, Vector2(63, 29), 136, false, _localized("Mute / unmute", "Вкл. / выкл. звук"), "R STICK PRESS")
	draw_polyline(PackedVector2Array([origin + Vector2(28, -9), origin + Vector2(16, 65), origin + Vector2(16, 112)]), SUBTLE, 1.1, true)
	draw_circle(origin + Vector2(28, -9), 3, GOLD, true, -1, true)
	_center(origin + Vector2(16, 132), _localized("START   ·   Pause", "START   ·   Пауза"), 13, PAPER, bold_font)


func _draw_keyboard_scheme(origin: Vector2) -> void:
	_diagram_part(Rect2(origin + Vector2(-176, -90), Vector2(352, 208)), Color("#26322a"), 9, Color("#87958a"))
	_keycap(origin, Vector2(-125, -72), 34, "W", true)
	_keycap(origin, Vector2(-163, -38), 34, "A", true)
	_keycap(origin, Vector2(-125, -38), 34, "S", true)
	_keycap(origin, Vector2(-87, -38), 34, "D", true)
	_keycap(origin, Vector2(-37, -21), 30, "↑", true)
	_keycap(origin, Vector2(-71, 13), 30, "←", true)
	_keycap(origin, Vector2(-37, 13), 30, "↓", true)
	_keycap(origin, Vector2(-3, 13), 30, "→", true)
	_keycap(origin, Vector2(-163, 54), 190, "SPACE", true)
	_keycap(origin, Vector2(-37, 88), 64, "R")
	_keycap(origin, Vector2(69, -74), 94, "ESC")
	_keycap(origin, Vector2(69, -40), 94, "BACKSPACE")
	_keycap(origin, Vector2(69, -6), 94, "C")
	_keycap(origin, Vector2(69, 28), 94, "H")
	_keycap(origin, Vector2(69, 62), 94, "M")
	_callout(origin, Vector2(-125, -57), -76, true, _localized("Throttle", "Газ"), "W / ↑")
	_callout(origin, Vector2(-163, -23), -23, true, _localized("Steering", "Руль"), "A / D  ·  ← / →")
	_callout(origin, Vector2(-108, -9), 30, true, _localized("Brake / reverse", "Тормоз / назад"), "S / ↓")
	_callout(origin, Vector2(-163, 68), 83, true, _localized("Handbrake", "Ручник"), "SPACE")
	_callout(origin, Vector2(163, -59), -76, false, _localized("Pause", "Пауза"), "ESC")
	_callout(origin, Vector2(163, -25), -23, false, _localized("Recover", "Возврат на трассу"), "BACKSPACE")
	_callout(origin, Vector2(163, 9), 30, false, _localized("Camera", "Камера"), "C")
	_callout(origin, Vector2(163, 43), 83, false, _localized("Headlights", "Фары"), "H")
	_callout(origin, Vector2(163, 77), 136, false, _localized("Mute / unmute", "Вкл. / выкл. звук"), "M")
	draw_line(origin + Vector2(-5, 117), origin + Vector2(-5, 132), SUBTLE, 1.1, true)
	draw_circle(origin + Vector2(-5, 117), 3, GOLD, true, -1, true)
	_center(origin + Vector2(-5, 153), _localized("R   ·   Restart", "R   ·   Перезапуск"), 13, PAPER, bold_font)


func _draw_title(view: Vector2) -> void:
	_draw_cover(view)
	_panel(Rect2(0.0, view.y - 65.0, view.x, 65.0), Color(0.035, 0.047, 0.039, 0.93))
	draw_line(Vector2(0, view.y - 65.0), Vector2(view.x, view.y - 65.0), HAIRLINE)

	var top := (view.y - UI_HEIGHT) * 0.5
	_panel(Rect2(62, top + 71, 30, 3), GOLD)
	_text(Vector2(104, top + 77), _localized("GRAVEL RALLY", "ГРАВИЙНОЕ РАЛЛИ"), 14, GOLD, bold_font)
	_text(Vector2(56, top + 192), "NORTHLINE", 126, PAPER, title_font)
	_text(Vector2(56, top + 295), "RALLY", 126, GOLD, title_font)
	draw_line(Vector2(62, top + 325), Vector2(411, top + 325), HAIRLINE)
	_text(Vector2(62, top + 340), _localized("STAGE  %02d / %02d", "ЭТАП  %02d / %02d") % [_stage_index + 1, _display.stage_names.size()], 12, GOLD, mono_font)
	_text(Vector2(111, top + 371), _stage_name(), _fit_text(_stage_name(), 270, 25, bold_font), PAPER, bold_font)
	var stage_length := _display.stage_length if _display.stage_length > 0.0 else route_length
	var profiles := [_localized("ALPINE GRAVEL", "ГОРНЫЙ ГРАВИЙ"), _localized("FOREST ESSES", "ЛЕСНЫЕ СВЯЗКИ"),
		_localized("TIGHT GORGE", "УЗКОЕ УЩЕЛЬЕ"), _localized("WET CHICANES", "МОКРЫЕ СВЯЗКИ"),
		_localized("UPHILL SWITCHBACKS", "КРУТОЙ СЕРПАНТИН")]
	var profile: String = profiles[clampi(_stage_index, 0, profiles.size() - 1)]
	_text(Vector2(111, top + 393), profile + _localized("  /  %.2f KM", "  /  %.2f КМ") % (stage_length / 1000.0),
		12, SUBTLE, bold_font)
	_draw_map(Vector2(450, top + 347), true)
	var best_label := _localized("ENTER  ·  START", "ENTER  ·  СТАРТ")
	if _input_mode == "gamepad":
		best_label = _localized("A  ·  START", "A  ·  СТАРТ")
	if _display.best_time > 0.0:
		best_label = _localized("BEST TIME   ", "ЛУЧШЕЕ ВРЕМЯ   ") + format_time(_display.best_time)
	if not _stage_loading:
		_text(Vector2(63, top + 552), best_label, 13, PAPER, mono_font)
	if not vehicle_credit.is_empty():
		_text(Vector2(63, top + 576), _localized("3D MODEL  ", "3D-МОДЕЛЬ  ") + vehicle_credit, 11, SUBTLE, bold_font)
	if not _stage_loading and _display.has_ghost:
		_text(Vector2(63, top + 600), _localized("GHOST   ", "ПРИЗРАК   ") + format_time(_display.ghost_time), 12, GHOST_CYAN, bold_font)
	elif not _stage_loading and _display.best_time > 0.0:
		_text(Vector2(63, top + 600), _localized("FINISH TO RECORD A GHOST", "ФИНИШИРУЙТЕ ДЛЯ ЗАПИСИ ПРИЗРАКА"), 12, GHOST_CYAN, bold_font)
	if _input_mode == "gamepad":
		_text(Vector2(62, view.y - 26), _localized("D-PAD   NAVIGATE    A   SELECT", "D-PAD   ВЫБОР    A   ПРИНЯТЬ"), 12, PAPER, bold_font)
		_text(Vector2(360, view.y - 26), _localized("LT / RT   BRAKE / THROTTLE", "LT / RT   ТОРМОЗ / ГАЗ"), 12, SUBTLE, bold_font)
		_text(Vector2(600, view.y - 26), _localized("L STICK   STEER", "L STICK   РУЛЬ"), 12, SUBTLE, bold_font)
		_text(Vector2(800, view.y - 26), _localized("X   HANDBRAKE", "X   РУЧНИК"), 12, SUBTLE, bold_font)
		return
	_text(Vector2(62, view.y - 26), _localized("WASD / ARROWS   DRIVE", "WASD / СТРЕЛКИ   УПРАВЛЕНИЕ"), 12, PAPER, bold_font)
	_text(Vector2(295, view.y - 26), _localized("SPACE   HANDBRAKE", "SPACE   РУЧНИК"), 12, SUBTLE, bold_font)
	_text(Vector2(455, view.y - 26), _localized("C   CAMERA", "C   КАМЕРА"), 12, SUBTLE, bold_font)
	_text(Vector2(580, view.y - 26), _localized("BACKSPACE   RECOVER", "BACKSPACE   ВОЗВРАТ"), 12, SUBTLE, bold_font)
	_text(Vector2(775, view.y - 26), _localized("H   LIGHTS", "H   ФАРЫ"), 12, SUBTLE, bold_font)
	_text(Vector2(865, view.y - 26), _localized("M   MUTED", "M   БЕЗ ЗВУКА") if _muted else _localized("M   SOUND", "M   ЗВУК"), 12, SUBTLE, bold_font)


func _stage_name() -> String:
	if _stage_index >= 0 and _stage_index < _display.stage_names.size():
		return _display.stage_names[_stage_index]
	return _localized("High Pass", "Высокий перевал")


func _fit_text(value: String, max_width: float, points: int, font: Font) -> int:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	return floori(points * minf(1.0, max_width / maxf(width, 1.0)))


func _draw_instruments(view: Vector2) -> void:
	var top := Vector2(32, 27)
	_panel(Rect2(top, Vector2(216, 84)), PANEL)
	_panel(Rect2(top, Vector2(3, 84)), GOLD)
	_text(top + Vector2(15, 24), _stage_name().to_upper(), _fit_text(_stage_name().to_upper(), 182, 12, bold_font), GOLD, bold_font)
	_text(top + Vector2(12, 58), format_time(_display.total_time), 28, PAPER, mono_font)
	_panel(Rect2(top + Vector2(13, 71), Vector2(190, 3)), HAIRLINE)
	var progress_width := 190.0 * clampf(_display.stage_progress, 0.0, 1.0)
	_panel(Rect2(top + Vector2(13, 71), Vector2(progress_width, 3)), GOLD)
	if _display.has_split_delta:
		_panel(Rect2(top + Vector2(0, 92), Vector2(216, 58)), PANEL)
		var split_label := _localized("TO GHOST  %d/4", "К ПРИЗРАКУ  %d/4") % _display.checkpoint \
			if _display.checkpoint <= 4 else _localized("TO GHOST  ·  FINISH", "К ПРИЗРАКУ  ·  ФИНИШ")
		_text(top + Vector2(15, 110), split_label, 12, SUBTLE, bold_font)
		_text(top + Vector2(12, 138), format_delta(_display.split_delta), 20,
			_delta_color(_display.split_delta), mono_font)
	elif _display.has_ghost and (_phase == Phase.RACING or _phase == Phase.COUNTDOWN):
		_panel(Rect2(top + Vector2(0, 92), Vector2(216, 26)), PANEL)
		_text(top + Vector2(12, 110), _localized("GHOST", "ПРИЗРАК") + "   " + format_time(_display.ghost_time), 12, GHOST_CYAN, bold_font)
	if headlights:
		var lamp := Vector2(view.x - 170.0, 27.0)
		_panel(Rect2(lamp, Vector2(82.0, 43.0)), PANEL)
		var light_label := _localized("LB  LIGHTS", "LB  ФАРЫ") if _input_mode == "gamepad" else _localized("H  LIGHTS", "H  ФАРЫ")
		_text(lamp + Vector2(11.0, 27.0), light_label, 12, Color("#b9dba7"), bold_font)
	var counting_down := _phase == Phase.COUNTDOWN
	var racing := _phase == Phase.RACING
	if counting_down or (_display.show_start_signal and racing):
		var start_text := str(_display.countdown_number) if counting_down else _localized("GO!", "СТАРТ!")
		_center(view * Vector2(0.5, 0.443), start_text,
			101 if counting_down else 55, GOLD, title_font if counting_down else bold_font, true)
	elif racing and (_display.pace_note_level > 0 or _display.pace_note_kind not in ["", "turn"]):
		_draw_note(view.x * 0.5)
	var notice := _display.notice
	if racing and not notice.is_empty():
		var label_size := bold_font.get_string_size(notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var banner := Rect2(view.x * 0.5 - (label_size + 36.0) * 0.5, 102, label_size + 36.0, 31)
		_panel(banner, PANEL)
		_center(Vector2(view.x * 0.5, banner.position.y + 20), notice, 14, GOLD, bold_font)
	_draw_map(Vector2(32, view.y - 136))
	_draw_speed(Vector2(view.x - 222, view.y - 136))


func _draw_note(mid_x: float) -> void:
	if _display.pace_note_kind not in ["", "turn"]:
		_draw_hazard_note(mid_x, _display.pace_note_kind)
		return
	var left := _display.pace_note_is_left
	var start := Vector2(mid_x - 89, 26)
	_panel(Rect2(start, Vector2(178, 65)), PANEL)
	_panel(Rect2(start, Vector2(3, 65)), GOLD)
	var sign_x := -1.0 if left else 1.0
	var arrow_origin := start + Vector2(38, 37)
	var points := PackedVector2Array([
		arrow_origin + Vector2(-sign_x * 7, 12),
		arrow_origin + Vector2(-sign_x * 7, -3),
		arrow_origin + Vector2(sign_x * 8, -14),
	])
	draw_polyline(points, GOLD, 3.5, true)
	var end := points[2]
	draw_polyline(PackedVector2Array([end + Vector2(-sign_x * 10, 0), end, end + Vector2(0, 10)]),
		GOLD, 3.5, true)
	var direction := _localized("LEFT", "ЛЕВЫЙ") if left else _localized("RIGHT", "ПРАВЫЙ")
	var rounded_distance := maxi(0, roundi(_display.pace_note_distance / 10.0)) * 10
	_text(start + Vector2(65, 25), "%s %d" % [direction, _display.pace_note_level], 13, PAPER, bold_font)
	_text(start + Vector2(65, 48), _localized("%d M", "%d М") % rounded_distance, 16, GOLD, mono_font)


func _draw_hazard_note(mid_x: float, kind: String) -> void:
	var start := Vector2(mid_x - 114, 26)
	var icon := start + Vector2(35, 33)
	_panel(Rect2(start, Vector2(228, 65)), PANEL)
	_panel(Rect2(start, Vector2(3, 65)), GOLD)
	var label := ""
	var profile := PackedVector2Array()
	match kind:
		"jump":
			label = _localized("JUMP", "ПРЫЖОК")
			profile = PackedVector2Array([Vector2(-20, 12), Vector2(-8, 12), Vector2(8, -3), Vector2(20, 12)])
			draw_arc(icon + Vector2(3, 9), 22, -2.65, -0.54, 14, GOLD, 2, true)
		"pit", "water_pit":
			label = _localized("PIT", "ЯМА") if kind == "pit" else _localized("WATER PIT", "ЯМА С ВОДОЙ")
			profile = PackedVector2Array([Vector2(-22, -7), Vector2(-12, -7), Vector2(-6, 10), Vector2(6, 10), Vector2(12, -7), Vector2(22, -7)])
			if kind == "water_pit":
				_water_icon(icon + Vector2(0, 0), 12)
		"uphill", "downhill":
			label = _localized("UPHILL", "ПОДЪЁМ") if kind == "uphill" else _localized("DOWNHILL", "СПУСК")
			var sign_y := -1.0 if kind == "uphill" else 1.0
			profile = PackedVector2Array([Vector2(-21, -sign_y * 10 + 7), Vector2(21, sign_y * 10 + 7)])
			draw_polyline(PackedVector2Array([icon + Vector2(-15, -sign_y * 8 - 5), icon + Vector2(15, sign_y * 8 - 5),
				icon + Vector2(7, sign_y * 8 - 5)]), GOLD, 2.5, true)
			draw_line(icon + Vector2(15, sign_y * 8 - 5), icon + Vector2(13, sign_y * 8 - 13), GOLD, 2.5, true)
		"puddle":
			label = _localized("PUDDLE", "ЛУЖА")
			_water_icon(icon, 42)
		"keep_left", "keep_right":
			var side := -1.0 if kind == "keep_left" else 1.0
			label = _localized("ROCKS: KEEP LEFT", "КАМНИ: ЛЕВЕЕ") if side < 0.0 else _localized("ROCKS: KEEP RIGHT", "КАМНИ: ПРАВЕЕ")
			profile = PackedVector2Array([Vector2(-side * 10, 16), Vector2(side * 12, -8), Vector2(side * 12, -18)])
			draw_polyline(PackedVector2Array([icon + Vector2(side * 3, -9), icon + Vector2(side * 12, -18),
				icon + Vector2(side * 21, -9)]), GOLD, 3.0, true)
			draw_circle(icon + Vector2(-side * 10, -4), 6.0, SUBTLE, true, -1, true)
		_:
			label = _localized("CAUTION", "ВНИМАНИЕ")
			profile = PackedVector2Array([Vector2(-19, 14), Vector2(0, -18), Vector2(19, 14), Vector2(-19, 14)])
	for index in profile.size():
		profile[index] += icon
	if profile.size() >= 2:
		draw_polyline(profile, GOLD, 3.0, true)
	_text(start + Vector2(69, 25), label, _fit_text(label, 150, 14, bold_font), PAPER, bold_font)
	var rounded_distance := maxi(0, roundi(_display.pace_note_distance / 10.0)) * 10
	_text(start + Vector2(69, 48), _localized("%d M", "%d М") % rounded_distance, 16, GOLD, mono_font)


func _water_icon(origin: Vector2, width: float) -> void:
	for row in 2:
		var wave := PackedVector2Array()
		for index in 7:
			wave.append(origin + Vector2((index / 6.0 - 0.5) * width, (index % 2) * 3 + row * 6 - 3))
		draw_polyline(wave, GHOST_CYAN, 1.8, true)


func _draw_map(position: Vector2, preview := false) -> void:
	if route.size() < 2:
		return
	_panel(Rect2(position, Vector2(157, 106)), PANEL)
	var origin := position + Vector2(78.5, 48.0)
	var progress := 0.0 if preview else _display.stage_progress
	var current_distance := progress * route_length
	for i in range(1, route.size()):
		var road_color := GOLD if route_distances[i] <= current_distance else Color("#aab9ae")
		draw_line(origin + route[i - 1], origin + route[i], road_color, 2.2, true)
	var cursor := clampi(route_distances.bsearch(current_distance), 1, route_distances.size() - 1)
	var fraction := inverse_lerp(route_distances[cursor - 1], route_distances[cursor], current_distance)
	var point := route[cursor - 1].lerp(route[cursor], clampf(fraction, 0.0, 1.0))
	draw_circle(origin + route[0], 2.8, SUBTLE, true, -1, true)
	draw_circle(origin + route[-1], 2.8, PAPER, true, -1, true)
	if _display.show_ghost_progress and not preview:
		var ghost_distance := _display.ghost_progress * route_length
		var ghost_cursor := clampi(route_distances.bsearch(ghost_distance), 1, route_distances.size() - 1)
		var ghost_fraction := inverse_lerp(route_distances[ghost_cursor - 1], route_distances[ghost_cursor], ghost_distance)
		var ghost_point := route[ghost_cursor - 1].lerp(route[ghost_cursor], clampf(ghost_fraction, 0.0, 1.0))
		draw_circle(origin + ghost_point, 6.2, GHOST_CYAN, false, 1.7, true)
	draw_circle(origin + point, 4.1, GOLD, true, -1, true)
	var map_label := _localized("ROUTE", "МАРШРУТ") if preview else "%d%%" % clampi(roundi(progress * 100.0), 0, 100)
	_text(position + Vector2(9, 98), map_label, 12, PAPER, mono_font)


func _draw_speed(position: Vector2) -> void:
	_panel(Rect2(position, Vector2(190, 106)), PANEL)
	var speed := _display.speed_kph
	var speed_text := "%03d" % roundi(speed)
	_text(position + Vector2(11, 60), speed_text, 49, PAPER, title_font)
	_text(position + Vector2(12, 80), _localized("KM/H", "КМ/Ч"), 12, SUBTLE, bold_font)
	var gear := _display.gear
	var gear_text := "R" if gear < 0 else ("N" if gear == 0 else str(gear))
	_center(position + Vector2(151, 63), gear_text, 36, GOLD, title_font)
	_center(position + Vector2(151, 80), _localized("GEAR", "ПЕР."), 11, SUBTLE, bold_font)
	for i in 12:
		var active := i < clampi(ceili(speed / 14.0), 0, 12)
		_panel(Rect2(position + Vector2(12 + i * 14, 93), Vector2(11, 3)), GOLD if active else HAIRLINE)


func _draw_pause(view: Vector2) -> void:
	_panel(Rect2(Vector2.ZERO, view), Color(0.025, 0.035, 0.03, 0.67))
	var center := view * 0.5
	_panel(Rect2(center - Vector2(219, 156), Vector2(438, 397)), INK)
	_panel(Rect2(center - Vector2(219, 156), Vector2(438, 3)), GOLD)
	_center(center + Vector2(0, -111), _stage_name().to_upper(), 13, GOLD, bold_font)
	_center(center + Vector2(0, -41), _localized("Paused", "Пауза"), 53, PAPER, bold_font)
	var shortcuts := _localized("R  restart   ·   C  camera   ·   H  lights   ·   M  sound", "R  заново   ·   C  камера   ·   H  фары   ·   M  звук")
	if _input_mode == "gamepad":
		shortcuts = _localized("SELECT  restart   ·   Y  camera   ·   LB  lights", "SELECT  заново   ·   Y  камера   ·   LB  фары")
	_center(center + Vector2(0, 9), shortcuts, 15, SUBTLE, normal_font)


func _draw_results(view: Vector2) -> void:
	_panel(Rect2(Vector2.ZERO, view), Color(0.025, 0.035, 0.03, 0.72))
	var center := view * 0.5
	_panel(Rect2(center - Vector2(226, 175), Vector2(452, 386)), INK)
	_panel(Rect2(center - Vector2(226, 175), Vector2(452, 3)), GOLD)
	var heading := _localized("NEW RECORD", "НОВЫЙ РЕКОРД") if _display.new_record else _stage_name().to_upper()
	_center(center + Vector2(0, -130), heading, 14, GOLD, bold_font)
	_center(center + Vector2(0, -68), _localized("Finished", "Финиш"), 49, PAPER, bold_font)
	_center(center + Vector2(0, 8), format_time(_display.total_time), 56, PAPER, mono_font)
	_center(center + Vector2(0, 48), _localized("BEST   ", "ЛУЧШЕЕ   ") + format_time(_display.best_time), 15, GOLD, mono_font)
	var penalty_y := 82.0
	if _display.has_split_delta:
		var comparison := _localized("TO PREVIOUS GHOST", "К ПРЕЖНЕМУ ПРИЗРАКУ")
		_center(center + Vector2(0, 78), comparison + "   " + format_delta(_display.split_delta), 14,
			_delta_color(_display.split_delta), mono_font)
		penalty_y = 101.0
	if _display.penalty > 0.0:
		_center(center + Vector2(0, penalty_y), _localized("PENALTY   +%.0f S", "ШТРАФ   +%.0f С") % _display.penalty, 13, SUBTLE, bold_font)


func _panel(rect: Rect2, color: Color) -> void:
	draw_rect(rect, color)


func _text(position: Vector2, value: String, points: int, color: Color, font: Font) -> void:
	draw_string(font, position, value, HORIZONTAL_ALIGNMENT_LEFT, -1, points, color)


func _center(position: Vector2, value: String, points: int, color: Color, font: Font,
		outline := false) -> void:
	var text_size := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, points)
	var baseline := position - Vector2(text_size.x * 0.5, 0)
	if outline:
		draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 9, INK)
	_text(baseline, value, points, color, font)


static func format_time(seconds: float) -> String:
	var millis := roundi(maxf(0.0, seconds) * 1000.0)
	@warning_ignore("integer_division")
	return "%02d:%02d.%03d" % [millis / 60000, (millis / 1000) % 60, millis % 1000]


static func format_delta(seconds: float) -> String:
	var sign_text := "−" if seconds <= -0.0005 else ("+" if seconds >= 0.0005 else "±")
	return "%s%s" % [sign_text, format_time(absf(seconds))]


static func _delta_color(seconds: float) -> Color:
	if seconds < -0.0005:
		return Color("#b9dba7")
	if seconds > 0.0005:
		return Color("#f0ad8e")
	return PAPER
