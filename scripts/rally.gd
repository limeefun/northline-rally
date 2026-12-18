extends Node3D

const Stage := preload("res://scripts/rally_stage.gd")
const Car := preload("res://scripts/rally_car.gd")
const HUD := preload("res://scripts/rally_hud.gd")
const Sound := preload("res://scripts/rally_sound.gd")
const Ghost := preload("res://scripts/rally_ghost.gd")
const SKY_PANORAMA := preload("res://assets/high-pass-sky.hdr")
const Phase := HUD.Phase

const SPAWN_DISTANCE := 4.0
const FINISH_OFFSET := 12.0
const COUNTDOWN_SECONDS := 3.0
const COUNTDOWN_EPSILON := 0.0001
const RECOVERY_PENALTY := 3.0
const GATE_WINDOW := 7.0
const PACE_NOTE_LOOKAHEAD := 150.0
const RECORD_PATH := "user://high-pass.cfg"
const SETTINGS_PATH := "user://settings.cfg"
const INPUT_KEYS := {
	&"throttle": [KEY_W, KEY_UP],
	&"brake": [KEY_S, KEY_DOWN],
	&"steer_left": [KEY_A, KEY_LEFT],
	&"steer_right": [KEY_D, KEY_RIGHT],
	&"handbrake": [KEY_SPACE],
	&"stage_accept": [KEY_ENTER, KEY_KP_ENTER],
	&"stage_pause": [KEY_ESCAPE],
	&"stage_restart": [KEY_R],
	&"stage_recover": [KEY_BACKSPACE],
	&"stage_camera": [KEY_C],
	&"stage_mute": [KEY_M],
	&"stage_headlights": [KEY_H],
	&"stage_vehicle": [KEY_V],
	&"stage_settings": [KEY_F1],
}
const INPUT_COMMANDS := {
	&"stage_accept": &"primary",
	&"stage_pause": &"pause",
	&"stage_restart": &"restart",
	&"stage_recover": &"recover",
	&"stage_camera": &"camera",
	&"stage_mute": &"mute",
	&"stage_headlights": &"headlights",
	&"stage_vehicle": &"vehicle",
	&"stage_settings": &"settings",
}

class PaceNote:
	var distance: float
	var is_left: bool
	var level: int

	func _init(at_distance: float, left_turn: bool, turn_level: int) -> void:
		distance = at_distance
		is_left = left_turn
		level = turn_level

var stage: Stage
var car: Car
var hud: HUD
var sound: Sound
var ghost: Ghost
var camera: Camera3D
var phase := Phase.MENU
var resume_phase := Phase.RACING
var countdown := COUNTDOWN_SECONDS
var elapsed := 0.0
var penalty := 0.0
var best_time := 0.0
var new_record := false
var record_path := RECORD_PATH
var settings_path := SETTINGS_PATH
var interface_language := "en"
var codriver_language := "en"
var finish_distance := 0.0
var distance_along := 0.0
var lateral_distance := 0.0
var gates := PackedFloat32Array()
var next_gate := 0
var recovery_distance := SPAWN_DISTANCE
var alert := ""
var alert_seconds := 0.0
var go_seconds := 0.0
var off_route_seconds := 0.0
var bumper_camera := false
var frame_forward := Vector3.FORWARD
var frame_target := Vector3.ZERO
var pace_notes: Array[PaceNote] = []
var next_note := 0
var spoken_notes := PackedByteArray()
var has_split_delta := false
var last_split_delta := 0.0
var ghost_progress := 0.0
var ghost_progress_visible := false
var dust: GPUParticles3D
var quit_requested := false
var _hud_display := HUD.DisplayState.new()


func _ready() -> void:
	process_physics_priority = 10
	_register_input()
	# Alternate record paths are used by isolated sessions and tests.
	if settings_path == SETTINGS_PATH and record_path != RECORD_PATH:
		settings_path = record_path + ".settings.cfg"
	_load_settings()
	if DisplayServer.get_name() != "headless":
		get_window().min_size = Vector2i(800, 450)
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_quit_game)
	_build_lighting()
	stage = Stage.new()
	stage.name = "HighPass"
	add_child(stage)
	finish_distance = stage.length - FINISH_OFFSET
	for fraction in [0.22, 0.45, 0.68, 0.86, 1.0]:
		gates.append(finish_distance * float(fraction))
	_build_notes()
	car = Car.new()
	car.name = "RallyCar"
	add_child(car)
	car.drive_enabled = false
	camera = Camera3D.new()
	camera.name = "ChaseCamera"
	camera.current = true
	camera.far = 2700.0
	camera.near = 0.15
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(camera)
	sound = Sound.new()
	add_child(sound)
	sound.codriver_language = codriver_language
	sound.set_menu_active(true)
	ghost = Ghost.new()
	add_child(ghost)
	_build_dust()
	_place_car(SPAWN_DISTANCE)
	_load_record()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	hud = HUD.new()
	canvas.add_child(hud)
	hud.command.connect(_command)
	hud.set_route(stage.points, stage.length)
	hud.set_vehicle(car.vehicle == Car.Vehicle.DELTA)


func _register_input() -> void:
	for action: StringName in INPUT_KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in INPUT_KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


func _input(event: InputEvent) -> void:
	if phase == Phase.SETTINGS:
		if event.is_action_pressed(&"stage_mute"):
			_command(&"mute")
			get_viewport().set_input_as_handled()
		elif hud.handle_settings_input(event):
			get_viewport().set_input_as_handled()
		return
	for action: StringName in INPUT_COMMANDS:
		if not event.is_action_pressed(action):
			continue
		_command(INPUT_COMMANDS[action])
		get_viewport().set_input_as_handled()
		return


func _command(command: StringName) -> void:
	if quit_requested:
		return
	match command:
		&"settings":
			if phase == Phase.MENU:
				phase = Phase.SETTINGS
				_update_hud()
		&"back":
			if phase == Phase.SETTINGS:
				_go_to_menu()
		&"interface_en", &"interface_ru", &"codriver_en", &"codriver_ru":
			if phase == Phase.SETTINGS:
				_change_language(command)
		&"primary":
			match phase:
				Phase.MENU, Phase.FINISHED:
					_start()
				Phase.PAUSED:
					_resume()
		&"pause":
			match phase:
				Phase.RACING, Phase.COUNTDOWN:
					_pause()
				Phase.PAUSED:
					_resume()
				Phase.FINISHED:
					_go_to_menu()
		&"restart":
			if phase != Phase.MENU and phase != Phase.SETTINGS:
				_start()
		&"recover":
			if phase == Phase.RACING:
				_recover()
		&"menu":
			_go_to_menu()
		&"camera":
			bumper_camera = not bumper_camera
		&"mute":
			sound.muted = not sound.muted
		&"headlights":
			car.headlights_on = not car.headlights_on
		&"vehicle":
			if phase == Phase.MENU:
				var next := Car.Vehicle.NORTHLINE if car.vehicle == Car.Vehicle.DELTA else Car.Vehicle.DELTA
				car.select_vehicle(next)
				_place_car(SPAWN_DISTANCE)
				hud.set_vehicle(car.vehicle == Car.Vehicle.DELTA)
		&"quit":
			_quit_game()


func _quit_game(exit_status := 0) -> void:
	if quit_requested:
		return
	quit_requested = true
	set_process_input(false)
	set_process(false)
	set_physics_process(false)
	car.drive_enabled = false
	await sound.drain_before_exit()
	get_tree().quit(exit_status)


func _start() -> void:
	phase = Phase.COUNTDOWN
	sound.set_menu_active(false)
	countdown = COUNTDOWN_SECONDS
	elapsed = 0.0
	penalty = 0.0
	new_record = false
	distance_along = SPAWN_DISTANCE
	lateral_distance = 0.0
	recovery_distance = SPAWN_DISTANCE
	off_route_seconds = 0.0
	next_gate = 0
	next_note = 0
	spoken_notes.resize(pace_notes.size())
	spoken_notes.fill(0)
	has_split_delta = false
	last_split_delta = 0.0
	ghost_progress_visible = false
	alert = ""
	alert_seconds = 0.0
	go_seconds = 0.0
	car.process_mode = Node.PROCESS_MODE_INHERIT
	car.drive_enabled = false
	dust.speed_scale = 1.0
	_place_car(SPAWN_DISTANCE)
	ghost.begin_run(car)
	sound.stop_note()
	sound.count(false)


func _pause() -> void:
	resume_phase = phase
	phase = Phase.PAUSED
	car.process_mode = Node.PROCESS_MODE_DISABLED
	dust.speed_scale = 0.0
	sound.pause_note(true)


func _resume() -> void:
	phase = resume_phase
	car.reset_physics_interpolation()
	car.process_mode = Node.PROCESS_MODE_INHERIT
	dust.speed_scale = 1.0
	sound.pause_note(false)


func _go_to_menu() -> void:
	phase = Phase.MENU
	sound.set_menu_active(true)
	car.process_mode = Node.PROCESS_MODE_INHERIT
	car.drive_enabled = false
	dust.speed_scale = 1.0
	ghost.hide()
	ghost_progress_visible = false
	sound.stop_note()
	_place_car(SPAWN_DISTANCE)


func _place_car(distance: float) -> void:
	var forward := stage.tangent_at(distance)
	car.on_gravel = true
	car.reset_at(stage.sample_at(distance), forward)
	frame_forward = Vector3(forward.x, 0.0, forward.z).normalized()
	_update_camera(1.0, true)
	dust.emitting = false


func _recover() -> void:
	ghost.capture(car, elapsed + penalty)
	penalty += RECOVERY_PENALTY
	_place_car(recovery_distance)
	ghost.capture(car, elapsed + penalty, true)
	ghost.advance(elapsed + penalty, true)
	distance_along = recovery_distance
	lateral_distance = 0.0
	off_route_seconds = 0.0
	next_note = 0
	sound.stop_note()
	# Approaching a bend again from outside its call zone warrants another cue.
	for index in pace_notes.size():
		if pace_notes[index].distance - distance_along > PACE_NOTE_LOOKAHEAD:
			spoken_notes[index] = 0
	_notify(_localized("RECOVERED TO ROAD  +3 S", "ВОЗВРАТ НА ТРАССУ  +3 С"), 2.5)


func _physics_process(delta: float) -> void:
	match phase:
		Phase.COUNTDOWN:
			_tick_countdown(delta)
		Phase.RACING:
			elapsed += delta
			ghost.capture(car, elapsed + penalty)
			go_seconds = maxf(0.0, go_seconds - delta)
			alert_seconds = maxf(0.0, alert_seconds - delta)
			_update_stage(delta)
			if phase == Phase.RACING:
				ghost.advance(elapsed + penalty)
				ghost_progress_visible = ghost.visible
				if ghost_progress_visible:
					ghost_progress = stage.project(ghost.replay_position()).x / finish_distance
				_update_codriver()


func _tick_countdown(delta: float) -> void:
	var previous_count := ceili(countdown - COUNTDOWN_EPSILON)
	countdown = maxf(0.0, countdown - delta)
	if countdown <= COUNTDOWN_EPSILON:
		phase = Phase.RACING
		car.drive_enabled = true
		ghost.capture(car, 0.0)
		ghost.advance(0.0, true)
		go_seconds = 0.85
		sound.count(true)
	elif ceili(countdown - COUNTDOWN_EPSILON) < previous_count:
		sound.count(false)


func _update_stage(delta: float) -> void:
	var projection := stage.project(car.global_position)
	distance_along = projection.x
	lateral_distance = projection.y
	car.on_gravel = lateral_distance <= stage.road_half_width
	if lateral_distance > 38.0 or car.global_position.y < -65.0:
		off_route_seconds += delta
		if off_route_seconds > 2.0:
			_recover()
			return
	else:
		off_route_seconds = 0.0

	var gate_distance := gates[next_gate]
	var in_corridor := lateral_distance <= stage.road_half_width + 2.1
	if in_corridor and distance_along < gate_distance:
		recovery_distance = maxf(SPAWN_DISTANCE, distance_along - 7.0)
	var in_gate_window := distance_along >= gate_distance and distance_along <= gate_distance + GATE_WINDOW
	if not in_corridor or not in_gate_window:
		return
	var result := elapsed + penalty
	ghost.checkpoint(result)
	has_split_delta = ghost.is_comparable(next_gate)
	if has_split_delta:
		last_split_delta = ghost.split_delta(next_gate, result)
	next_gate += 1
	if next_gate == gates.size():
		_finish()
	else:
		var split := "%d/%d" % [next_gate, gates.size() - 1]
		_notify(_localized("CHECKPOINT  %s   %s", "ОТСЕЧКА  %s   %s")
			% [split, HUD.format_time(elapsed + penalty)], 1.9)


func _finish() -> void:
	phase = Phase.FINISHED
	car.drive_enabled = false
	ghost.hide()
	sound.stop_note()
	var result := elapsed + penalty
	new_record = best_time <= 0.0 or result < best_time
	var new_replay := not ghost.has_replay() or result + 0.0005 < ghost.best_replay_time()
	if new_record:
		best_time = result
	if new_replay:
		ghost.set_best(result)
	if new_record or new_replay:
		var record := ConfigFile.new()
		record.set_value("high_pass", "best_seconds", best_time)
		ghost.write_replay(record)
		var temporary_path := "%s.%d.tmp" % [record_path, OS.get_process_id()]
		var status := record.save(temporary_path)
		if status == OK:
			status = DirAccess.rename_absolute(temporary_path, record_path)
		if status != OK:
			if FileAccess.file_exists(temporary_path):
				DirAccess.remove_absolute(temporary_path)
			push_warning("Could not save the High Pass record: " + error_string(status))
	sound.count(true)


func _load_record() -> void:
	var record := ConfigFile.new()
	if record.load(record_path) == OK:
		var seconds: Variant = record.get_value("high_pass", "best_seconds", 0.0)
		if (seconds is float or seconds is int) and is_finite(float(seconds)):
			best_time = maxf(0.0, float(seconds))
		ghost.load_replay(record, best_time, gates.size())
		if ghost.has_replay() and (best_time <= 0.0 or ghost.best_replay_time() < best_time):
			best_time = ghost.best_replay_time()


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(settings_path) != OK:
		return
	var interface_value: Variant = config.get_value("language", "interface", "en")
	var codriver_value: Variant = config.get_value("language", "codriver", "en")
	if interface_value is String and interface_value in ["en", "ru"]:
		interface_language = interface_value
	if codriver_value is String and codriver_value in ["en", "ru"]:
		codriver_language = codriver_value


func _change_language(command: StringName) -> void:
	var interface_choice := command == &"interface_en" or command == &"interface_ru"
	var language := "ru" if command == &"interface_ru" or command == &"codriver_ru" else "en"
	if interface_choice:
		if interface_language == language:
			return
		interface_language = language
	else:
		if codriver_language == language:
			return
		codriver_language = language
		sound.codriver_language = codriver_language
	_update_hud()
	_save_settings()


func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("language", "interface", interface_language)
	config.set_value("language", "codriver", codriver_language)
	var temporary_path := "%s.%d.tmp" % [settings_path, OS.get_process_id()]
	var status := config.save(temporary_path)
	if status == OK:
		status = DirAccess.rename_absolute(temporary_path, settings_path)
	if status != OK:
		if FileAccess.file_exists(temporary_path):
			DirAccess.remove_absolute(temporary_path)
		push_warning("Could not save language settings: " + error_string(status))


func _localized(english: String, russian: String) -> String:
	return russian if interface_language == "ru" else english


func _notify(message: String, seconds: float) -> void:
	alert = message
	alert_seconds = seconds


func _build_notes() -> void:
	var peak_distance := 0.0
	var peak_turn := 0.0
	for cursor in range(36, floori(finish_distance) - 25, 8):
		var before := stage.tangent_at(cursor - 20.0)
		var after := stage.tangent_at(cursor + 20.0)
		var turn := rad_to_deg(before.signed_angle_to(after, Vector3.UP))
		if peak_turn != 0.0 and (absf(turn) < 15.0 or signf(turn) != signf(peak_turn)):
			_append_note(peak_distance, peak_turn)
			peak_turn = 0.0
		if absf(turn) >= 15.0 and absf(turn) > absf(peak_turn):
			peak_distance = cursor - 10.0
			peak_turn = turn
	if peak_turn != 0.0:
		_append_note(peak_distance, peak_turn)


func _append_note(distance: float, turn: float) -> void:
	var level := clampi(6 - floori((absf(turn) - 15.0) / 11.0), 1, 6)
	pace_notes.append(PaceNote.new(distance, turn > 0.0, level))


func _current_pace_note() -> PaceNote:
	while next_note < pace_notes.size() and pace_notes[next_note].distance < distance_along - 9.0:
		next_note += 1
	if next_note >= pace_notes.size():
		return null
	var note := pace_notes[next_note]
	return note if note.distance - distance_along <= PACE_NOTE_LOOKAHEAD else null


func _update_codriver() -> void:
	var note := _current_pace_note()
	if note == null or note.distance < distance_along or spoken_notes[next_note] != 0:
		return
	if sound.speak_note(note.is_left, note.level):
		spoken_notes[next_note] = 1


func _process(delta: float) -> void:
	if phase != Phase.MENU and phase != Phase.SETTINGS and phase != Phase.PAUSED:
		_update_camera(delta)
	var driving := phase == Phase.RACING or phase == Phase.FINISHED
	dust.emitting = driving and car.speed_kph > 20.0
	var car_pose := car.get_global_transform_interpolated()
	ghost.update_opacity(car_pose.origin, camera.global_position)
	dust.global_position = car_pose * Vector3(0.0, 0.27, 1.65)
	stage.update_car_contact(car_pose)
	var load_amount := Input.get_action_strength(&"throttle") if phase == Phase.RACING else 0.0
	sound.update_car(delta, car.speed_kph, car.gear, load_amount, car.on_gravel,
			phase != Phase.PAUSED and phase != Phase.MENU and phase != Phase.SETTINGS)
	_update_hud()


func _update_hud() -> void:
	_hud_display.phase = phase
	_hud_display.interface_language = interface_language
	_hud_display.codriver_language = codriver_language
	_hud_display.total_time = maxf(0.0, elapsed + penalty)
	_hud_display.best_time = best_time
	_hud_display.penalty = penalty
	_hud_display.new_record = new_record
	_hud_display.countdown_number = maxi(1, ceili(countdown - COUNTDOWN_EPSILON))
	_hud_display.show_start_signal = go_seconds > 0.0
	_hud_display.speed_kph = car.speed_kph
	_hud_display.gear = car.gear
	_hud_display.stage_progress = distance_along / finish_distance
	_hud_display.notice = _hud_notice()
	_hud_display.muted = sound.muted
	_hud_display.headlights = car.headlights_on
	_hud_display.has_ghost = ghost.has_replay()
	_hud_display.ghost_time = ghost.best_replay_time()
	_hud_display.ghost_progress = ghost_progress
	_hud_display.show_ghost_progress = ghost_progress_visible and (phase == Phase.RACING or phase == Phase.PAUSED)
	_hud_display.has_split_delta = has_split_delta
	_hud_display.split_delta = last_split_delta
	_hud_display.checkpoint = next_gate

	var note := _current_pace_note() if phase == Phase.RACING else null
	if note == null:
		_hud_display.pace_note_level = 0
	else:
		_hud_display.pace_note_level = note.level
		_hud_display.pace_note_is_left = note.is_left
		_hud_display.pace_note_distance = note.distance - distance_along
	hud.present(_hud_display)


func _hud_notice() -> String:
	if alert_seconds > 0.0:
		return alert
	if phase != Phase.RACING:
		return ""
	if distance_along > gates[next_gate] + GATE_WINDOW:
		return _localized("MISSED CHECKPOINT  ·  BACKSPACE", "ПРОПУЩЕНА ОТСЕЧКА  ·  BACKSPACE")
	if lateral_distance > stage.road_half_width + 5.0:
		return _localized("RETURN TO THE ROAD  ·  BACKSPACE", "ВЕРНИТЕСЬ НА ТРАССУ  ·  BACKSPACE")
	return ""


func _update_camera(delta: float, snap := false) -> void:
	var pose := car.global_transform if snap else car.get_global_transform_interpolated()
	var forward := -pose.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	frame_forward = forward if snap else frame_forward.slerp(forward, 1.0 - exp(-5.0 * delta))
	var travel_speed := clampf(car.speed_kph / 150.0, 0.0, 1.0)
	var camera_back := 5.45 + travel_speed * 1.13
	var target_position := pose.origin - frame_forward * camera_back + Vector3.UP * 2.46
	var look_position := pose.origin + frame_forward * (9.5 + travel_speed * 5.0)
	look_position.y = stage.ground_height(look_position.x, look_position.z) + 1.45
	var desired_fov := 63.0 + travel_speed * 5.5
	if bumper_camera:
		target_position = pose.origin + forward * 1.75 + Vector3.UP * 1.08
		look_position = target_position + forward * 18.0
		look_position.y = stage.ground_height(look_position.x, look_position.z) + 1.5
		desired_fov = 75.0
	var blend := 1.0 if snap else 1.0 - exp(-10.0 * delta)
	camera.position = camera.position.lerp(target_position, blend)
	camera.position.y = maxf(camera.position.y,
			stage.ground_height(camera.position.x, camera.position.z) + 0.85)
	frame_target = frame_target.lerp(look_position, blend)
	camera.look_at(frame_target)
	camera.fov = lerpf(camera.fov, desired_fov, blend)


func _build_lighting() -> void:
	var sky_material := PanoramaSkyMaterial.new()
	sky_material.panorama = SKY_PANORAMA
	sky_material.energy_multiplier = 1.15
	var sky := Sky.new()
	sky.sky_material = sky_material
	var atmosphere := Environment.new()
	atmosphere.background_mode = Environment.BG_SKY
	atmosphere.sky = sky
	atmosphere.sky_rotation.y = deg_to_rad(192.0)
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#cadcf2")
	atmosphere.ambient_light_energy = 0.53
	atmosphere.ambient_light_sky_contribution = 0.0
	atmosphere.fog_enabled = true
	atmosphere.fog_light_color = Color("#a7bdc2")
	atmosphere.fog_light_energy = 0.85
	atmosphere.fog_density = 0.00068
	atmosphere.fog_sky_affect = 0.18
	var world := WorldEnvironment.new()
	world.environment = atmosphere
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.name = "AfternoonSun"
	sun.rotation_degrees = Vector3(-27.0, -55.0, 0.0)
	sun.light_color = Color("#ffead1")
	sun.light_energy = 0.94
	sun.shadow_enabled = true
	sun.shadow_bias = 0.065
	sun.shadow_normal_bias = 1.25
	sun.shadow_opacity = 0.88
	sun.directional_shadow_max_distance = 125.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.14
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.62
	add_child(sun)


func _build_dust() -> void:
	dust = GPUParticles3D.new()
	dust.amount = 34
	dust.lifetime = 0.68
	dust.emitting = false
	dust.visibility_aabb = AABB(Vector3(-15.0, -3.0, -40.0), Vector3(30.0, 14.0, 80.0))
	var motion := ParticleProcessMaterial.new()
	motion.direction = Vector3.UP
	motion.spread = 76.0
	motion.gravity = Vector3(0.0, 0.7, 0.0)
	motion.initial_velocity_min = 0.45
	motion.initial_velocity_max = 1.7
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(0.67, 0.08, 0.28)
	motion.scale_min = 0.48
	motion.scale_max = 1.35
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.14, 0.55, 1.0])
	fade.colors = PackedColorArray([
		Color(0.76, 0.6, 0.44, 0.0), Color(0.74, 0.61, 0.49, 0.36),
		Color(0.68, 0.57, 0.46, 0.19), Color(0.68, 0.57, 0.46, 0.0),
	])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	motion.color_ramp = fade_texture
	dust.process_material = motion

	var softness := Gradient.new()
	softness.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	softness.offsets = PackedFloat32Array([0.0, 0.52])
	var texture := GradientTexture2D.new()
	texture.gradient = softness
	texture.width = 32
	texture.height = 32
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 1.0)
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1.65, 1.65)
	quad.material = material
	dust.draw_pass_1 = quad
	add_child(dust)
