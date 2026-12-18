extends "res://tests/smoke.gd"

const Haptics := preload("res://scripts/rally_haptics.gd")


class FeedbackProbe extends Haptics:
	var devices: Array[int] = [11]
	var submitted: Array[Vector3] = []
	var cancelled: Array[int] = []

	func _connected_devices() -> Array[int]:
		return devices

	func _submit_vibration(device: int, strength: Vector2) -> void:
		submitted.append(Vector3(strength.x, strength.y, device))

	func _cancel_vibration(device: int) -> void:
		cancelled.append(device)


func _run() -> void:
	_check_feedback_model()
	_check_driving_model()
	_check_device_dispatch()
	game = MAIN.instantiate()
	var probe := FeedbackProbe.new()
	game._haptics = probe
	game.record_path = OS.get_temp_dir().path_join("northline-haptics-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	await _frames(4)
	await _check_settings()
	game._start()
	await _frames(185)
	_check(not probe.submitted.is_empty() and probe.submitted[0].y > 0.60,
		"Countdown GO sends a strong start impulse through race dispatch")
	await _check_live_driving(probe)
	var slow_collision := await _cross_wall(8.0, probe)
	var fast_collision := await _cross_wall(18.0, probe)
	_check(slow_collision.x > 0.1 and fast_collision.x > slow_collision.x
		and fast_collision.y > slow_collision.y,
		"Real wall collision strength grows with approach speed (%s / %s)" % [slow_collision, fast_collision])
	var pit := await _cross_feature("pit")
	_check(pit.x > 0.05, "The physical pit produces a contact bump (%.2f)" % pit.x)
	var jump := await _cross_feature("jump")
	_check(jump.y > 0.1 and jump.z > 3, "A real jump produces a landing impulse (%.2f, %.0f airborne ticks)" % [jump.y, jump.z])
	game._haptics.sample(1.0 / 60.0, 40.0, true, true, false, 0.5, 0.8)
	game._pause()
	_check(game._haptics._bump == 0.0 and game._haptics._impact == 0.0, "Pausing clears pending feedback")
	game._resume()
	game._haptics.sample(1.0 / 60.0, 40.0, true, true, false, 0.5, 0.8)
	game._recover()
	_check(game._haptics._impact == 0.0 and game.car.impact_strength == 0.0, "Recovery clears feedback and car contact state")
	game._haptics.sample(1.0 / 60.0, 40.0, true, true, false, 0.5, 0.8)
	game._start()
	_check(game._haptics._impact == 0.0, "Restarting clears pending feedback")
	game._go_to_menu()
	await _check_race_cues_and_lifecycle(probe)
	DirAccess.remove_absolute(game.settings_path)
	DirAccess.remove_absolute(game.record_path)
	print("Haptics test failures: %d" % failures)
	game._quit_game(1 if failures else 0)


func _check_feedback_model() -> void:
	var model := Haptics.new()
	var delta := 1.0 / 60.0
	_check(model.sample(delta, 0.0, true, true, false, 0.0, 0.0) == Vector2.ZERO, "Standing still is silent")
	var slow := model.sample(delta, 15.0, true, true, false, 0.0, 0.0)
	model.stop()
	var gravel := model.sample(delta, 75.0, true, true, false, 0.0, 0.0)
	_check(gravel.x > slow.x and gravel.x > gravel.y, "Gravel texture grows with speed and favors the weak motor")
	model.stop()
	var shoulder := model.sample(delta, 75.0, true, false, false, 0.0, 0.0)
	_check(shoulder.x > gravel.x and shoulder.y > gravel.y, "The rough shoulder feels stronger than gravel")
	model.stop()
	var water := model.sample(delta, 75.0, true, true, true, 0.0, 0.0)
	_check(water.y > water.x and water.y > gravel.y, "Water sends a distinct strong-motor pulse")
	model.stop()
	var bump := model.sample(delta, 75.0, true, true, false, 0.4, 0.0)
	_check(bump.x > gravel.x and bump.y > gravel.y, "Contact changes add a noticeable bump")
	_check(model.sample(delta, 75.0, false, true, false, 0.0, 0.0) == Vector2.ZERO, "Airborne wheels transmit no road texture")
	var landing := model.sample(delta, 75.0, true, true, false, 0.0, 0.8)
	_check(landing.y > bump.y and landing.y <= 1.0, "Landing produces a stronger, bounded pulse")
	for index in 60:
		model.sample(delta, 0.0, true, true, false, 0.0, 0.0)
	_check(model.sample(delta, 0.0, true, true, false, 0.0, 0.0) == Vector2.ZERO, "The impact fades even when the car stops")


func _check_driving_model() -> void:
	var model := Haptics.new()
	var delta := 1.0 / 60.0
	var normal := model.sample(delta, 75.0, true, true, false, 0.0, 0.0)
	model.stop()
	var low_slip := model.sample(delta, 75.0, true, true, false, 0.0, 0.0, 0.3)
	model.stop()
	var high_slip := model.sample(delta, 75.0, true, true, false, 0.0, 0.0, 0.9)
	_check(normal.x < low_slip.x and low_slip.x < high_slip.x
		and normal.y < low_slip.y and low_slip.y < high_slip.y,
		"Both motors respond progressively to lateral slip")
	model.stop()
	var handbrake := model.sample(delta, 75.0, true, true, false, 0.0, 0.0, 0.9, 0.0, 0.0, 1.0)
	_check(handbrake.x > high_slip.x + 0.1 and handbrake.y - high_slip.y < handbrake.x - high_slip.x,
		"Handbrake adds a distinct weak-motor scrub above normal skid")
	_check(model.sample(delta, 75.0, false, true, true, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0)
		== Vector2.ZERO, "An airborne car transmits no road, skid, handbrake or braking feedback")

	model.stop()
	var unloaded := model.sample(delta, 55.0, false, true, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 2)
	var loaded := model.sample(delta, 55.0, false, true, false, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 2)
	model.stop()
	var lower_band := model.sample(delta, 55.0, false, true, false, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 3)
	_check(loaded.x > unloaded.x and loaded.x > lower_band.x and loaded.x < 0.12
		and loaded.y < 0.04, "Engine feedback remains subtle and follows RPM band and load")
	model.stop()
	_check(model.sample(delta, 0.0, true, true, false, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1)
		== Vector2.ZERO, "Stationary engine with no input remains silent")
	var pre_shift := model.sample(delta, 55.0, false, true, false, 0.0, 0.0, 0.0, 0.6, 0.0, 0.0, 1)
	var shifted := model.sample(delta, 55.0, false, true, false, 0.0, 0.0, 0.0, 0.6, 0.0, 0.0, 2)
	var settled := Vector2.ZERO
	for index in 15:
		settled = model.sample(delta, 55.0, false, true, false, 0.0, 0.0, 0.0, 0.6, 0.0, 0.0, 2)
	_check(shifted.x > pre_shift.x + 0.20 and settled.x < 0.12 and model._shift == 0.0,
		"Gear changes produce a short pulse without repeated vibration in the same gear")

	model.stop()
	var light_brake := model.sample(delta, 75.0, true, true, false, 0.0, 0.0, 0.0, 0.0, 0.4)
	model.stop()
	var heavy_brake := model.sample(delta, 75.0, true, true, false, 0.0, 0.0, 0.0, 0.0, 1.0)
	for index in 30:
		model.sample(delta, 75.0, true, true, false, 0.0, 0.0, 0.0, 0.0, 1.0)
	_check(heavy_brake.y > light_brake.y + 0.3 and model._brake_hit == 0.0,
		"Hard forward braking creates a strong short pressure pulse without repetitive ABS")
	model.sample(delta, 75.0, true, true, false, 0.0, 0.0)
	model.sample(delta, 75.0, true, true, false, 0.0, 0.0, 0.0, 0.0, 1.0)
	_check(model._brake_hit > 0.8, "Releasing and reapplying hard braking re-arms the pulse")

	model.stop()
	var light_hit := model.sample(delta, 75.0, false, false, false, 0.0, 0.2)
	model.stop()
	var hard_hit := model.sample(delta, 75.0, false, false, false, 0.0, 0.8)
	_check(hard_hit.y > light_hit.y and hard_hit.y >= 0.8, "Airborne wall impacts remain proportional")
	model.stop()
	var mixed := model.sample(delta, 100.0, true, false, true, 0.65, 1.0, 1.0, 1.0, 1.0, 1.0, 2)
	_check(mixed.x <= 1.0 and mixed.y >= 0.95 and mixed.y <= 1.0,
		"Combined feedback stays bounded and a severe impact takes precedence")


func _check_device_dispatch() -> void:
	var probe := FeedbackProbe.new()
	probe.devices = [11, 22]
	var delta := 1.0 / 60.0
	probe.play_cue(Haptics.Cue.GO)
	probe.update(delta)
	_check(probe.submitted.is_empty(), "An ambiguous multi-pad setup does not vibrate an arbitrary controller")
	var button := InputEventJoypadButton.new()
	button.device = 11
	button.pressed = true
	probe.handle_input(button)
	probe.play_cue(Haptics.Cue.GO)
	for index in 7:
		probe.update(delta)
	_check(probe.submitted.size() >= 2 and probe.submitted.size() <= 3
		and probe.submitted.all(func(sample: Vector3) -> bool: return sample.z == 11),
		"Rumble is refreshed at intervals only on the active pad")
	var drift := InputEventJoypadMotion.new()
	drift.device = 22
	drift.axis_value = 0.1
	probe.handle_input(drift)
	button.device = 22
	button.pressed = false
	probe.handle_input(button)
	_check(probe._preferred_device == 11 and probe.cancelled.is_empty(),
		"Stick drift and button releases cannot steal active-controller feedback")
	drift.axis_value = 0.8
	probe.handle_input(drift)
	var sent := probe.submitted.size()
	probe.update(delta)
	_check(probe.cancelled == [11] and probe.submitted.size() == sent and probe._cue == Haptics.Cue.NONE,
		"Switching pads immediately stops old output and discards the stale cue")
	probe.play_cue(Haptics.Cue.PERSONAL_BEST)
	probe.update(delta)
	_check(probe.submitted.back().z == 22, "New cues use the newly active pad")
	probe.devices.erase(22)
	probe.handle_connection(22, false)
	sent = probe.submitted.size()
	for index in 45:
		probe.update(delta)
	_check(probe.cancelled.back() == 22 and probe.submitted.size() == sent and probe._cue == Haptics.Cue.NONE,
		"Disconnect during a finish cue stops output and clears the sequence")


func _check_live_driving(probe: FeedbackProbe) -> void:
	game._place_car(Rally.SPAWN_DISTANCE)
	_movement(1.0, 0.0, 0.0)
	var shift := 0.0
	for index in 210:
		await physics_frame
		shift = maxf(shift, probe._shift)
	_check(game.car.gear > 1 and shift > 0.8, "Actual automatic transmission triggers a shift pulse")
	_movement(0.0, 1.0, 0.0)
	var brake := 0.0
	for index in 20:
		await physics_frame
		brake = maxf(brake, probe._brake_hit)
	_check(brake > 0.6, "Service-brake input while driving triggers the pressure pulse")
	_movement(0.0, 0.0, 0.0)
	game._place_car(Rally.SPAWN_DISTANCE)
	_movement(1.0, 0.0, 0.0)
	await _frames(150)
	Input.action_press(&"handbrake")
	Input.action_press(&"steer_right")
	await _frames(24)
	_check(game.car.slip_amount > 0.1 and probe._vibrating_device == 11,
		"Actual car slide produces feedback through racing update")
	Input.action_release(&"handbrake")
	_movement(0.0, 0.0, 0.0)


func _cross_wall(speed: float, probe: FeedbackProbe) -> Vector2:
	game._place_car(20.0)
	await _frames(10)
	var forward := -game.car.basis.z
	var wall := StaticBody3D.new()
	wall.basis = Basis.looking_at(forward)
	wall.position = game.car.position + forward * 8.0 + Vector3.UP * 1.5
	var shape := BoxShape3D.new()
	shape.size = Vector3(12.0, 6.0, 0.5)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	game.add_child(wall)
	probe.submitted.clear()
	game.car.velocity = forward * speed
	var result := Vector2.ZERO
	for tick in 100:
		await physics_frame
		result.x = maxf(result.x, game.car.impact_strength)
	for sample in probe.submitted:
		result.y = maxf(result.y, sample.y)
	wall.free()
	return result


func _check_race_cues_and_lifecycle(probe: FeedbackProbe) -> void:
	game._start()
	await _frames(185)
	# Focus loss clears device output and prevents a cue from starting in the background.
	root.focus_exited.emit()
	var sent := probe.submitted.size()
	await _frames(12)
	_check(probe._cue == Haptics.Cue.NONE and probe._vibrating_device == -1
		and probe.submitted.size() == sent, "Focus loss stops output and blocks background feedback")
	root.focus_entered.emit()
	game._place_car(game.gates[0] + 0.3)
	probe.submitted.clear()
	await _frames(2)
	_check(game.next_gate == 1 and probe._cue == Haptics.Cue.CHECKPOINT
		and not probe.submitted.is_empty() and probe.submitted[0].x > probe.submitted[0].y,
		"Crossing a real checkpoint gate creates a small weak-motor tick")

	game.vibration_enabled = false
	await _frames(2)
	_check(probe._cue == Haptics.Cue.NONE and probe._vibrating_device == -1,
		"Disabling vibration cancels active race feedback")
	game.vibration_enabled = true
	game.input_mode = "keyboard"
	game._place_car(game.gates[1] + 0.3)
	sent = probe.submitted.size()
	await _frames(2)
	_check(game.next_gate == 2 and probe._cue == Haptics.Cue.NONE and probe.submitted.size() == sent,
		"Keyboard mode suppresses checkpoint feedback")
	game.input_mode = "gamepad"
	for index in range(2, game.gates.size() - 1):
		game._place_car(game.gates[index] + 0.3)
		await _frames(2)
	game._place_car(game.gates[-1] + 0.3)
	probe.submitted.clear()
	probe.cancelled.clear()
	await _frames(45)
	_check(game.phase == Rally.Phase.FINISHED and game.new_record and probe._cue == Haptics.Cue.NONE
		and probe._vibrating_device == -1 and probe.cancelled.size() == 3
		and probe.submitted[0].x > probe.submitted[0].y
		and probe.submitted.back().y > probe.submitted.back().x,
		"Personal-best finish plays three distinct pulses and stops at the results screen")
	var record := game.best_time
	game._start()
	await _frames(185)
	game.elapsed = record + 10.0
	for index in game.gates.size() - 1:
		game._place_car(game.gates[index] + 0.3)
		await _frames(2)
	game._place_car(game.gates[-1] + 0.3)
	probe.submitted.clear()
	probe.cancelled.clear()
	await _frames(20)
	_check(game.phase == Rally.Phase.FINISHED and not game.new_record
		and probe.cancelled.size() == 1 and probe._vibrating_device == -1,
		"An ordinary finish has one brief pulse and stops at results")
	game._go_to_menu()
	_check(probe._vibrating_device == -1 and probe._cue == Haptics.Cue.NONE,
		"Returning to the menu clears all output")


func _check_settings() -> void:
	_check(game.vibration_enabled, "Vibration defaults to enabled for new and legacy settings")
	game._command(&"settings")
	game.hud.buttons[&"tab_controls"].pressed.emit()
	_check(not game.hud.buttons[&"vibration"].visible, "Keyboard controls do not show a gamepad vibration toggle")
	game.hud.buttons[&"input_gamepad"].pressed.emit()
	var button: Button = game.hud.buttons[&"vibration"]
	_check(button.visible and button.text == "Rumble: on" and &"vibration" in game.hud._focus_actions(), "Gamepad controls expose the vibration toggle to menu navigation")
	button.pressed.emit()
	_check(not game.vibration_enabled and button.text == "Rumble: off", "The toggle disables vibration immediately")
	game.vibration_enabled = true
	game._load_settings()
	_check(not game.vibration_enabled, "The vibration choice persists in settings")
	game._command(&"interface_ru")
	_check(button.text == "Вибрация: выкл.", "Vibration controls are localized in Russian")
	for dimensions in [Vector2(800, 450), Vector2(1920, 1080), Vector2(800, 1000)]:
		game.hud.size = dimensions
		game.hud._layout_buttons()
		var bounds := Rect2(Vector2.ZERO, dimensions)
		var fits := bounds.encloses(button.get_rect()) and button.size.x >= button.get_combined_minimum_size().x
		for other: Button in game.hud.buttons.values():
			if other != button and other.visible:
				fits = fits and not button.get_rect().intersects(other.get_rect())
		_check(fits, "Vibration toggle fits %.0fx%.0f" % [dimensions.x, dimensions.y])
	game.hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.pressed.emit()
	_check(game.vibration_enabled, "The toggle enables vibration again")
	game._command(&"back")
	await _process_update()


func _cross_feature(kind: String) -> Vector3:
	var feature: Dictionary = game.stage.features.filter(func(item: Dictionary) -> bool: return item.kind == kind)[0]
	var start := float(feature.distance) - float(feature.span) - 10.0
	game._place_car(start)
	await _frames(10)
	game.car.velocity = game.stage.tangent_at(start).slide(Vector3.UP).normalized() * 24.0
	var result := Vector3.ZERO
	for tick in 150:
		var along := game.stage.project(game.car.position).x
		var ahead := game.stage.sample_at(along + 15.0) - game.car.position
		ahead.y = 0.0
		var steer := clampf(-(-game.car.basis.z).signed_angle_to(ahead.normalized(), Vector3.UP) * 2.95, -1.0, 1.0)
		var speed := game.car.speed_kph / 3.6
		_movement(clampf((24.0 - speed) * 0.3, 0.0, 1.0), 0.0, steer)
		await physics_frame
		result.x = maxf(result.x, game.car.surface_bump)
		result.y = maxf(result.y, game.car.impact_strength)
		result.z += float(not game.car.is_on_floor())
	_movement(0.0, 0.0, 0.0)
	return result
