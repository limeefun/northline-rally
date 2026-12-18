extends Control

signal command(action: StringName)

const COVER := preload("res://assets/high-pass-cover.jpg")
const INK := Color("#121917")
const PAPER := Color("#f4f0de")
const SUBTLE := Color("#bfc9be")
const GOLD := Color("#f7d451")
const HAIRLINE := Color(0.92, 0.95, 0.88, 0.22)
const PANEL := Color(0.05, 0.08, 0.07, 0.88)
const UI_HEIGHT := 720.0

enum Phase { MENU, COUNTDOWN, RACING, PAUSED, FINISHED }

class DisplayState:
	var phase := Phase.MENU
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
	var has_split_delta := false
	var split_delta := 0.0
	var checkpoint := 0

var _display: DisplayState
var _phase := -1
var _muted := false
var headlights := false
var delta_selected := true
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
	button.pressed.connect(func() -> void: command.emit(action))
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
	var layout_changed := _phase != display.phase or _muted != display.muted
	var headlights_changed := headlights != display.headlights
	_display = display
	_phase = display.phase
	_muted = display.muted
	headlights = display.headlights
	if layout_changed:
		_layout_buttons()
	if layout_changed or headlights_changed or _phase == Phase.COUNTDOWN or _phase == Phase.RACING:
		queue_redraw()


func set_vehicle(use_delta: bool) -> void:
	delta_selected = use_delta
	_layout_buttons()
	queue_redraw()


func _ui_scale() -> float:
	return minf(size.y / UI_HEIGHT, size.x / 970.0)


func _layout_buttons() -> void:
	if buttons.is_empty():
		return
	for button: Button in buttons.values():
		button.hide()
	var ui_scale := _ui_scale()
	if ui_scale <= 0.0:
		return
	var view := size / ui_scale
	var menu_top := (view.y - UI_HEIGHT) * 0.5
	var y := menu_top + 464.0
	var center := view * 0.5
	match _phase:
		Phase.MENU:
			var model_name := "LANCIA DELTA HF INTEGRALE EVO 2" if delta_selected else "NORTHLINE COUPÉ"
			_position_button(&"vehicle", "V    %s    ›" % model_name,
				Rect2(62.0, y - 46.0, 370.0, 36.0), 13)
			_position_button(&"primary", "НАЧАТЬ ЗАЕЗД   ›", Rect2(62.0, y, 259.0, 55.0))
			_position_button(&"quit", "ВЫХОД", Rect2(330.0, y, 102.0, 55.0))
		Phase.PAUSED:
			_position_button(&"primary", "ПРОДОЛЖИТЬ", Rect2(center.x - 190.0, center.y + 53.0, 380.0, 53.0))
			_position_button(&"restart", "ЗАНОВО", Rect2(center.x - 190.0, center.y + 116.0, 185.0, 45.0))
			_position_button(&"menu", "В МЕНЮ", Rect2(center.x + 5.0, center.y + 116.0, 185.0, 45.0))
			_position_button(&"mute", "ВКЛЮЧИТЬ ЗВУК" if _muted else "ОТКЛЮЧИТЬ ЗВУК",
				Rect2(center.x - 190.0, center.y + 171.0, 380.0, 41.0))
		Phase.FINISHED:
			_position_button(&"primary", "ПОВТОРИТЬ ЗАЕЗД", Rect2(center.x - 194.0, center.y + 131.0, 246.0, 52.0))
			_position_button(&"menu", "В МЕНЮ", Rect2(center.x + 62.0, center.y + 131.0, 132.0, 52.0))
		Phase.COUNTDOWN, Phase.RACING:
			_position_button(&"pause", "Ⅱ", Rect2(view.x - 79.0, 27.0, 47.0, 43.0), 22)


func _position_button(action: StringName, label: String, rect: Rect2, font_size := 14) -> void:
	var button := buttons[action]
	var ui_scale := _ui_scale()
	button.text = label
	button.add_theme_font_size_override("font_size", roundi(font_size * ui_scale))
	button.position = rect.position * ui_scale
	button.size = rect.size * ui_scale
	button.show()


func _draw() -> void:
	var ui_scale := _ui_scale()
	if ui_scale <= 0.0 or _display == null:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * ui_scale)
	var view := size / ui_scale
	if _phase == Phase.MENU:
		_draw_title(view)
	else:
		_draw_instruments(view)
		match _phase:
			Phase.PAUSED:
				_draw_pause(view)
			Phase.FINISHED:
				_draw_results(view)


func _draw_title(view: Vector2) -> void:
	var source := COVER.get_size()
	var cover_scale := maxf(view.x / source.x, view.y / source.y)
	var source_size := view / cover_scale
	var crop := Rect2((source - source_size) * Vector2(0.62, 0.5), source_size)
	draw_texture_rect_region(COVER, Rect2(Vector2.ZERO, view), crop)
	draw_texture_rect(dimmer, Rect2(Vector2.ZERO, view), false)
	_panel(Rect2(0.0, view.y - 65.0, view.x, 65.0), Color(0.035, 0.047, 0.039, 0.93))
	draw_line(Vector2(0, view.y - 65.0), Vector2(view.x, view.y - 65.0), HAIRLINE)

	var top := (view.y - UI_HEIGHT) * 0.5
	_panel(Rect2(62, top + 71, 30, 3), GOLD)
	_text(Vector2(104, top + 77), "ГРАВИЙНОЕ РАЛЛИ", 14, GOLD, bold_font)
	_text(Vector2(56, top + 192), "NORTHLINE", 126, PAPER, title_font)
	_text(Vector2(56, top + 295), "RALLY", 126, GOLD, title_font)
	draw_line(Vector2(62, top + 325), Vector2(411, top + 325), HAIRLINE)
	_text(Vector2(62, top + 367), "Высокий перевал", 31, PAPER, bold_font)
	_text(Vector2(63, top + 402), "ГРАВИЙ  /  %.2f КМ  /  ЗАЕЗД НА ВРЕМЯ" % (route_length / 1000.0),
		13, SUBTLE, bold_font)
	var best_label := "ENTER  ·  СТАРТ"
	if _display.best_time > 0.0:
		best_label = "ЛУЧШЕЕ ВРЕМЯ   " + format_time(_display.best_time)
	_text(Vector2(63, top + 552), best_label, 13, PAPER, mono_font)
	if delta_selected:
		_text(Vector2(63, top + 576), "3D-МОДЕЛЬ  TARANTULA  ·  CC BY 4.0", 11, SUBTLE, bold_font)
	if _display.has_ghost:
		_text(Vector2(63, top + 600), "ПРИЗРАК РЕКОРДА", 12, Color("#a3dce1"), bold_font)
	_text(Vector2(62, view.y - 26), "WASD / СТРЕЛКИ   УПРАВЛЕНИЕ", 13, PAPER, bold_font)
	_text(Vector2(369, view.y - 26), "SPACE   РУЧНИК", 13, SUBTLE, bold_font)
	_text(Vector2(558, view.y - 26), "C   КАМЕРА", 13, SUBTLE, bold_font)
	_text(Vector2(694, view.y - 26), "BACKSPACE   ВОЗВРАТ", 13, SUBTLE, bold_font)
	_text(Vector2(894, view.y - 26), "H   ФАРЫ", 13, SUBTLE, bold_font)


func _draw_instruments(view: Vector2) -> void:
	var top := Vector2(32, 27)
	_panel(Rect2(top, Vector2(216, 84)), PANEL)
	_panel(Rect2(top, Vector2(3, 84)), GOLD)
	_text(top + Vector2(15, 24), "ВЫСОКИЙ ПЕРЕВАЛ", 12, GOLD, bold_font)
	_text(top + Vector2(12, 58), format_time(_display.total_time), 28, PAPER, mono_font)
	_panel(Rect2(top + Vector2(13, 71), Vector2(190, 3)), HAIRLINE)
	var progress_width := 190.0 * clampf(_display.stage_progress, 0.0, 1.0)
	_panel(Rect2(top + Vector2(13, 71), Vector2(progress_width, 3)), GOLD)
	if _display.has_split_delta:
		_panel(Rect2(top + Vector2(0, 92), Vector2(216, 58)), PANEL)
		var split_label := "К РЕКОРДУ  %d/4" % _display.checkpoint if _display.checkpoint <= 4 else "К РЕКОРДУ  ·  ФИНИШ"
		_text(top + Vector2(15, 110), split_label, 12, SUBTLE, bold_font)
		_text(top + Vector2(12, 138), format_delta(_display.split_delta), 20,
			_delta_color(_display.split_delta), mono_font)
	elif _display.has_ghost and (_phase == Phase.RACING or _phase == Phase.COUNTDOWN):
		_panel(Rect2(top + Vector2(0, 92), Vector2(216, 26)), PANEL)
		_text(top + Vector2(12, 110), "ПРИЗРАК РЕКОРДА", 12, Color("#a3dce1"), bold_font)
	if headlights:
		var lamp := Vector2(view.x - 170.0, 27.0)
		_panel(Rect2(lamp, Vector2(82.0, 43.0)), PANEL)
		_text(lamp + Vector2(11.0, 27.0), "H  ФАРЫ", 13, Color("#b9dba7"), bold_font)
	var counting_down := _phase == Phase.COUNTDOWN
	var racing := _phase == Phase.RACING
	if counting_down or (_display.show_start_signal and racing):
		var start_text := str(_display.countdown_number) if counting_down else "СТАРТ!"
		_center(view * Vector2(0.5, 0.443), start_text,
			101 if counting_down else 55, GOLD, title_font if counting_down else bold_font, true)
	elif racing and _display.pace_note_level > 0:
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
	var direction := "ЛЕВЫЙ" if left else "ПРАВЫЙ"
	var rounded_distance := maxi(0, roundi(_display.pace_note_distance / 10.0)) * 10
	_text(start + Vector2(65, 25), "%s %d" % [direction, _display.pace_note_level], 13, PAPER, bold_font)
	_text(start + Vector2(65, 48), "%d М" % rounded_distance, 16, GOLD, mono_font)


func _draw_map(position: Vector2) -> void:
	if route.size() < 2:
		return
	_panel(Rect2(position, Vector2(157, 106)), PANEL)
	var origin := position + Vector2(78.5, 48.0)
	var progress := _display.stage_progress
	var current_distance := progress * route_length
	for i in range(1, route.size()):
		var road_color := GOLD if route_distances[i] <= current_distance else Color("#aab9ae")
		draw_line(origin + route[i - 1], origin + route[i], road_color, 2.2, true)
	var cursor := clampi(route_distances.bsearch(current_distance), 1, route_distances.size() - 1)
	var fraction := inverse_lerp(route_distances[cursor - 1], route_distances[cursor], current_distance)
	var point := route[cursor - 1].lerp(route[cursor], clampf(fraction, 0.0, 1.0))
	draw_circle(origin + route[0], 2.8, SUBTLE, true, -1, true)
	draw_circle(origin + route[-1], 2.8, PAPER, true, -1, true)
	draw_circle(origin + point, 4.1, GOLD, true, -1, true)
	_text(position + Vector2(9, 98), "%d%%" % clampi(roundi(progress * 100.0), 0, 100), 12, PAPER, mono_font)


func _draw_speed(position: Vector2) -> void:
	_panel(Rect2(position, Vector2(190, 106)), PANEL)
	var speed := _display.speed_kph
	var speed_text := "%03d" % roundi(speed)
	_text(position + Vector2(11, 60), speed_text, 49, PAPER, title_font)
	_text(position + Vector2(12, 80), "КМ/Ч", 12, SUBTLE, bold_font)
	var gear := _display.gear
	var gear_text := "R" if gear < 0 else ("N" if gear == 0 else str(gear))
	_center(position + Vector2(151, 63), gear_text, 36, GOLD, title_font)
	_center(position + Vector2(151, 80), "ПЕР.", 11, SUBTLE, bold_font)
	for i in 12:
		var active := i < clampi(ceili(speed / 14.0), 0, 12)
		_panel(Rect2(position + Vector2(12 + i * 14, 93), Vector2(11, 3)), GOLD if active else HAIRLINE)


func _draw_pause(view: Vector2) -> void:
	_panel(Rect2(Vector2.ZERO, view), Color(0.025, 0.035, 0.03, 0.67))
	var center := view * 0.5
	_panel(Rect2(center - Vector2(219, 156), Vector2(438, 397)), INK)
	_panel(Rect2(center - Vector2(219, 156), Vector2(438, 3)), GOLD)
	_center(center + Vector2(0, -111), "ВЫСОКИЙ ПЕРЕВАЛ", 13, GOLD, bold_font)
	_center(center + Vector2(0, -41), "Пауза", 53, PAPER, bold_font)
	_center(center + Vector2(0, 9), "R  заново   ·   C  камера   ·   H  фары   ·   M  звук", 15, SUBTLE, normal_font)


func _draw_results(view: Vector2) -> void:
	_panel(Rect2(Vector2.ZERO, view), Color(0.025, 0.035, 0.03, 0.72))
	var center := view * 0.5
	_panel(Rect2(center - Vector2(226, 175), Vector2(452, 386)), INK)
	_panel(Rect2(center - Vector2(226, 175), Vector2(452, 3)), GOLD)
	var heading := "НОВЫЙ РЕКОРД" if _display.new_record else "ВЫСОКИЙ ПЕРЕВАЛ"
	_center(center + Vector2(0, -130), heading, 14, GOLD, bold_font)
	_center(center + Vector2(0, -68), "Финиш", 49, PAPER, bold_font)
	_center(center + Vector2(0, 8), format_time(_display.total_time), 56, PAPER, mono_font)
	_center(center + Vector2(0, 48), "ЛУЧШЕЕ   " + format_time(_display.best_time), 15, GOLD, mono_font)
	var penalty_y := 82.0
	if _display.has_split_delta:
		var comparison := "К ПРЕЖНЕМУ РЕКОРДУ" if _display.new_record else "К РЕКОРДУ"
		_center(center + Vector2(0, 78), comparison + "   " + format_delta(_display.split_delta), 14,
			_delta_color(_display.split_delta), mono_font)
		penalty_y = 101.0
	if _display.penalty > 0.0:
		_center(center + Vector2(0, penalty_y), "ШТРАФ   +%.0f С" % _display.penalty, 13, SUBTLE, bold_font)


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
