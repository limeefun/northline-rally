extends RefCounted

const Car := preload("res://scripts/rally_car.gd")
const UPDATE_INTERVAL := 0.05
const EFFECT_DURATION := 0.18

enum Cue { NONE, GO, CHECKPOINT, FINISH, PERSONAL_BEST }

var _preferred_device := -1
var _active_device := -1
var _vibrating_device := -1
var _update_in := 0.0
var _refresh_now := false
var _distance := 0.0
var _bump := 0.0
var _impact := 0.0
var _splash := 0.0
var _was_wet := false
var _last_gear := 0
var _shift := 0.0
var _hard_braking := false
var _brake_hit := 0.0
var _cue := Cue.NONE
var _cue_elapsed := 0.0


func handle_input(event: InputEvent) -> void:
	# Ignore stick drift and button releases when more than one pad is connected.
	var engaged: bool = event is InputEventJoypadButton and event.pressed
	if event is InputEventJoypadMotion:
		var trigger: bool = event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]
		engaged = (event.axis_value if trigger else absf(event.axis_value)) > 0.25
	if engaged:
		if _active_device != -1 and _active_device != event.device:
			stop()
		_preferred_device = event.device


func handle_connection(device: int, connected: bool) -> void:
	if not connected:
		if _preferred_device == device:
			_preferred_device = -1
		if _active_device == device:
			stop()


func play_cue(cue: Cue) -> void:
	if _select_device() == -1:
		return
	_cue = cue
	_cue_elapsed = 0.0
	_refresh_now = true


func update(delta: float, car: Car = null) -> void:
	var device := _select_device()
	if device == -1:
		return
	var strength: Vector2
	if car != null:
		var forward_speed := car.velocity.dot(-car.basis.z)
		var brake := Input.get_action_strength(&"brake") if forward_speed > 3.0 else 0.0
		strength = sample(delta, car.speed_kph, car.is_on_floor(), car.on_gravel,
			car.in_water, car.surface_bump, car.impact_strength, car.slip_amount,
			Input.get_action_strength(&"throttle"), brake,
			Input.get_action_strength(&"handbrake"), car.gear, car.normalized_engine_rpm())
	else:
		# Only the finish cue continues on the results screen.
		strength = _sample_cue(delta)
	if strength.is_zero_approx():
		_stop_output()
		return
	_update_in -= delta
	if _vibrating_device == -1 or _update_in <= 0.0 or _refresh_now:
		_submit_vibration(device, strength)
		_vibrating_device = device
		_update_in = UPDATE_INTERVAL
		_refresh_now = false


func _select_device() -> int:
	var devices := _connected_devices()
	if _preferred_device != -1 and _preferred_device not in devices:
		_preferred_device = -1
	var device := -1
	if _preferred_device in devices:
		device = _preferred_device
	elif devices.size() == 1:
		device = devices[0]
	if _active_device != device:
		# An impulse, or the remainder of a finish sequence, belongs to the old pad.
		stop()
		_active_device = device
	return device


func sample(delta: float, speed_kph: float, grounded: bool, gravel: bool,
		wet: bool, bump: float, impact: float, slip := 0.0, throttle := 0.0,
		brake := 0.0, handbrake := 0.0, gear := 0, rpm_band := -1.0) -> Vector2:
	var road := Vector2.ZERO
	var tires := Vector2.ZERO
	var speed_factor := sqrt(clampf((speed_kph - 2.0) / 80.0, 0.0, 1.0))
	if grounded:
		_distance += speed_kph / 3.6 * delta
		# Gravel is visually textured but its collision mesh is smooth at pebble scale.
		var texture := 0.5 + 0.25 * sin(_distance * 2.1) + 0.25 * sin(_distance * 5.3)
		road = Vector2(lerpf(0.10, 0.30, texture), lerpf(0.025, 0.09, texture)) * speed_factor
		if not gravel:
			road = Vector2(lerpf(0.25, 0.47, texture), lerpf(0.17, 0.32, texture)) * speed_factor
		if wet:
			road = Vector2(lerpf(0.16, 0.29, texture), lerpf(0.24, 0.39, texture)) * speed_factor
			if not _was_wet:
				_splash = 0.3 * speed_factor
		_was_wet = wet
		_bump = maxf(bump, move_toward(_bump, 0.0, delta * 4.0))
		_splash = move_toward(_splash, 0.0, delta * 3.0)
		var scrub := clampf(slip, 0.0, 1.0) * speed_factor
		tires = Vector2(0.36, 0.23) * scrub
		var handbrake_texture := 0.75 + 0.25 * sin(_distance * 3.7)
		tires = _mix(tires, Vector2(0.48, 0.11) * handbrake * speed_factor * handbrake_texture)
	else:
		# Airborne wheels transmit no road texture, bumps, water or tire scrub.
		_bump = 0.0
		_splash = 0.0
		_was_wet = false

	# Collision impulses can also occur when airborne. Refresh immediately only
	# when a new impact is substantially stronger than the decaying envelope.
	if impact > _impact + 0.15:
		_refresh_now = true
	_impact = maxf(impact, move_toward(_impact, 0.0, delta * 3.0))
	var contact := maxf(_impact, _splash)
	var hazard := Vector2(
		clampf(_bump * 0.75 + contact * 0.35, 0.0, 1.0),
		clampf(_bump * 0.7 + contact, 0.0, 1.0))

	# Service-brake feedback follows a strong forward-braking input.
	# The pressure cue is distinct from the tire-slip feedback.
	_brake_hit = move_toward(_brake_hit, 0.0, delta / 0.20)
	if not grounded or brake < 0.55 or speed_kph < 10.0:
		_hard_braking = false
		_brake_hit = 0.0 if not grounded else _brake_hit
	elif brake > 0.72 and speed_kph > 15.0 and not _hard_braking:
		_hard_braking = true
		_brake_hit = brake * speed_factor

	_shift = move_toward(_shift, 0.0, delta / 0.13)
	if gear != 0:
		if _last_gear != 0 and gear != _last_gear and speed_kph > 4.0:
			_shift = 1.0
		_last_gear = gear
	var engine := Vector2.ZERO
	if gear != 0 and (speed_kph > 2.0 or throttle > 0.05):
		var band := rpm_band if rpm_band >= 0.0 else Car.engine_band(speed_kph, gear)
		var engine_load := clampf(maxf(speed_kph / 12.0, throttle), 0.0, 1.0)
		engine = Vector2(0.025 + 0.075 * band, 0.012 + 0.018 * band) * engine_load * lerpf(0.35, 1.0, throttle)

	var drive := _mix(tires, engine)
	drive = _mix(drive, Vector2(0.10, 0.48) * _brake_hit)
	drive = _mix(drive, Vector2(0.38, 0.21) * _shift)
	var feedback := _mix(_mix(road, drive), _sample_cue(delta))
	# Strong contact impulses take precedence over the rest of the feedback.
	return _mix(hazard, feedback * (1.0 - 0.7 * maxf(contact, _bump)))


func _sample_cue(delta: float) -> Vector2:
	var strength := Vector2.ZERO
	var duration := 0.0
	match _cue:
		Cue.GO:
			duration = 0.20
			strength = _pulse(_cue_elapsed, duration, Vector2(0.38, 0.65))
		Cue.CHECKPOINT:
			duration = 0.11
			strength = _pulse(_cue_elapsed, duration, Vector2(0.34, 0.07))
		Cue.FINISH:
			duration = 0.20
			strength = _pulse(_cue_elapsed, duration, Vector2(0.30, 0.42))
		Cue.PERSONAL_BEST:
			duration = 0.64
			if _cue_elapsed < 0.11:
				strength = _pulse(_cue_elapsed, 0.11, Vector2(0.48, 0.16))
			elif _cue_elapsed >= 0.19 and _cue_elapsed < 0.32:
				strength = _pulse(_cue_elapsed - 0.19, 0.13, Vector2(0.55, 0.32))
			elif _cue_elapsed >= 0.40:
				strength = _pulse(_cue_elapsed - 0.40, 0.24, Vector2(0.35, 0.64))
	if _cue != Cue.NONE:
		_cue_elapsed += delta
		if _cue_elapsed >= duration:
			_cue = Cue.NONE
	return strength


func _pulse(time: float, duration: float, strength: Vector2) -> Vector2:
	return strength * clampf(1.0 - time / duration, 0.0, 1.0)


func _mix(base: Vector2, extra: Vector2) -> Vector2:
	# Use the remaining motor headroom instead of clipping summed amplitudes.
	return base + (Vector2.ONE - base) * extra


func stop() -> void:
	_stop_output()
	_active_device = -1
	_distance = 0.0
	_bump = 0.0
	_impact = 0.0
	_splash = 0.0
	_was_wet = false
	_last_gear = 0
	_shift = 0.0
	_hard_braking = false
	_brake_hit = 0.0
	_cue = Cue.NONE
	_cue_elapsed = 0.0


func _stop_output() -> void:
	if _vibrating_device != -1:
		_cancel_vibration(_vibrating_device)
		_vibrating_device = -1
	_update_in = 0.0
	_refresh_now = false


func _connected_devices() -> Array[int]:
	return Input.get_connected_joypads()


func _submit_vibration(device: int, strength: Vector2) -> void:
	Input.start_joy_vibration(device, strength.x, strength.y, EFFECT_DURATION)


func _cancel_vibration(device: int) -> void:
	Input.stop_joy_vibration(device)
