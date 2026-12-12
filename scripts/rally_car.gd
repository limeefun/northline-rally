extends CharacterBody3D

const CarModel = preload("res://scripts/rally_car_model.gd")
const DeltaModel = preload("res://scripts/rally_delta_model.gd")

const WHEELBASE := 2.52
const TOP_SPEED := 44.0
const REVERSE_LIMIT := 8.0
const REVERSE_DELAY := 0.22
const SHIFT_SPEEDS := [11.0, 19.0, 27.0, 35.0]

enum Vehicle { DELTA, NORTHLINE }

var vehicle: Vehicle = Vehicle.DELTA
var drive_enabled := false
var speed_kph := 0.0
var gear := 1
var slip_amount := 0.0
var on_gravel := true
var headlights_on := false:
	set(value):
		headlights_on = value
		if is_instance_valid(_model):
			_model.set_headlights(value)

var _model: CarModel
var _steering := 0.0
var _reverse_time := 0.0
var _ground_up := Vector3.UP
var _ground_offset := 0.0
var _ground_probe := PhysicsRayQueryParameters3D.new()


func _ready() -> void:
	name = "RallyCar"
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.50
	floor_max_angle = deg_to_rad(49.0)
	floor_constant_speed = true
	floor_stop_on_slope = true
	safe_margin = 0.012
	_ground_probe.collision_mask = 1

	var shape := CapsuleShape3D.new()
	shape.radius = 0.69
	shape.height = 3.86
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = shape.radius + 0.014
	collision.rotation.x = PI * 0.5
	add_child(collision)

	_rebuild_model()


func select_vehicle(next: Vehicle) -> void:
	if vehicle == next:
		return
	vehicle = next
	if is_instance_valid(_model):
		_rebuild_model()


func _rebuild_model() -> void:
	var pose := Transform3D.IDENTITY
	if is_instance_valid(_model):
		pose = _model.transform
		_model.free()
	_model = DeltaModel.new() if vehicle == Vehicle.DELTA else CarModel.new()
	add_child(_model)
	_model.reset_pose()
	_model.transform = pose
	_model.set_headlights(headlights_on)
	_model.reset_physics_interpolation()


func reset_at(world_position: Vector3, forward: Vector3) -> void:
	var heading := forward.slide(Vector3.UP).normalized()
	if heading.is_zero_approx():
		heading = Vector3.FORWARD
	global_transform = Transform3D(
		Basis.looking_at(heading),
		world_position + Vector3.UP * 0.12
	)
	velocity = Vector3.ZERO
	speed_kph = 0.0
	gear = 1
	slip_amount = 0.0
	_steering = 0.0
	_reverse_time = 0.0
	_ground_up = Vector3.UP
	_ground_offset = 0.0
	_model.reset_pose()
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var throttle := Input.get_action_strength(&"throttle") if drive_enabled else 0.0
	var brake := Input.get_action_strength(&"brake") if drive_enabled else 0.0
	var handbrake := Input.get_action_strength(&"handbrake") if drive_enabled else 0.0
	var steer_input := Input.get_axis(&"steer_left", &"steer_right") if drive_enabled else 0.0
	var grounded := is_on_floor()
	var flat_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var forward := -basis.z
	var forward_speed := flat_velocity.dot(forward)
	var steering_speed := absf(forward_speed)

	_steering = lerpf(_steering, steer_input, 1.0 - exp(-9.0 * delta))
	var steering_lock := lerpf(0.55, 0.095, clampf(steering_speed / 37.0, 0.0, 1.0))
	var steering_angle := _steering * steering_lock
	var yaw_rate := forward_speed * tan(steering_angle) / WHEELBASE
	var yaw_limit := lerpf(0.87, 1.34, handbrake)
	if grounded:
		rotate_y(-clampf(yaw_rate * (1.0 + 0.48 * handbrake), -yaw_limit, yaw_limit) * delta)
		forward = -basis.z

	var right := basis.x
	forward_speed = flat_velocity.dot(forward)
	var lateral_speed := flat_velocity.dot(right)
	var previous_speed := forward_speed
	var brake_lights := brake > 0.05 or handbrake > 0.05
	if grounded:
		var reversing := _update_reverse(throttle, brake, forward_speed, delta)
		forward_speed = _apply_longitudinal(forward_speed, throttle, brake, handbrake, reversing, delta)
		var side_grip := lerpf(13.6 if on_gravel else 7.8, 2.25, handbrake)
		var lateral_change := minf(absf(lateral_speed) * 6.0, side_grip) * delta
		lateral_speed = move_toward(lateral_speed, 0.0, lateral_change)
		flat_velocity = forward * forward_speed + right * lateral_speed

	velocity.x = flat_velocity.x
	velocity.z = flat_velocity.z
	if grounded:
		var floor := get_floor_normal()
		var grade_speed := -flat_velocity.dot(floor) / maxf(floor.y, 0.65)
		velocity.y = minf(-0.45, grade_speed - 0.55)
	else:
		velocity.y = maxf(velocity.y - 16.5 * delta, -38.0)
	move_and_slide()
	if grounded and not is_on_floor():
		apply_floor_snap()

	var actual_forward := velocity.dot(forward)
	var actual_side := velocity.dot(right)
	speed_kph = Vector2(velocity.x, velocity.z).length() * 3.6
	slip_amount = clampf(absf(actual_side) / 5.6, 0.0, 1.0)
	_update_gear(actual_forward)
	_update_model(delta, steering_angle, actual_forward, actual_side, previous_speed, brake_lights)


func _update_reverse(throttle: float, brake: float, forward_speed: float, delta: float) -> bool:
	if brake > 0.1 and throttle < 0.05 and forward_speed <= 0.35:
		_reverse_time = minf(_reverse_time + delta, REVERSE_DELAY)
	else:
		_reverse_time = 0.0
	return _reverse_time >= REVERSE_DELAY


func _apply_longitudinal(
	forward_speed: float,
	throttle: float,
	brake: float,
	handbrake: float,
	reversing: bool,
	delta: float
) -> float:
	var surface_factor := 1.0 if on_gravel else 0.62
	var target := forward_speed
	if throttle > 0.0:
		var torque_factor := 1.0 - 0.82 * pow(clampf(forward_speed / TOP_SPEED, 0.0, 1.0), 1.45)
		var acceleration := 10.0 * surface_factor * torque_factor
		if forward_speed < -0.1:
			acceleration = 18.0
		target = minf(target + acceleration * throttle * delta, TOP_SPEED)
	if reversing:
		target = maxf(target - 4.7 * brake * delta, -REVERSE_LIMIT)
	else:
		target = move_toward(target, 0.0, 18.8 * surface_factor * brake * delta)
	var drag := 0.37 + 0.00055 * target * target
	if not on_gravel:
		drag += 1.35 + 0.025 * absf(target)
	return move_toward(target, 0.0, (drag + 8.1 * handbrake) * delta)


func _update_gear(forward_speed: float) -> void:
	if forward_speed < -0.30:
		gear = -1
		return
	gear = maxi(gear, 1)
	if gear < SHIFT_SPEEDS.size() + 1 and forward_speed > SHIFT_SPEEDS[gear - 1]:
		gear += 1
	elif gear > 1 and forward_speed < SHIFT_SPEEDS[gear - 2] - 2.3:
		gear -= 1


func _update_model(
	delta: float,
	steering_angle: float,
	forward_speed: float,
	lateral_speed: float,
	previous_speed: float,
	brake_lights: bool
) -> void:
	var supported := is_on_floor()
	var desired_up := Vector3.UP
	var desired_offset := 0.0
	if supported:
		desired_up = get_floor_normal()
		_ground_probe.from = global_position + Vector3.UP * 0.65
		_ground_probe.to = global_position - Vector3.UP * 0.55
		var hit := get_world_3d().direct_space_state.intersect_ray(_ground_probe)
		if not hit.is_empty():
			var ground_point: Vector3 = hit.position
			desired_offset = clampf(ground_point.y - global_position.y + 0.026, -0.30, 0.12)
	var settle := 1.0 - exp(-13.0 * delta)
	_ground_up = _ground_up.lerp(desired_up, settle).normalized()
	_ground_offset = lerpf(_ground_offset, desired_offset, settle)
	var local_up := basis.transposed() * _ground_up
	var local_forward := Vector3.FORWARD.slide(local_up).normalized()
	var local_right := local_forward.cross(local_up).normalized()
	_model.basis = Basis(local_right, local_up, -local_forward)
	_model.position.y = _ground_offset

	var acceleration := clampf((forward_speed - previous_speed) / delta, -18.0, 12.0)
	var cornering := clampf(_steering * absf(forward_speed) * 0.045 - lateral_speed * 0.03, -1.0, 1.0)
	_model.update_motion(delta, forward_speed, steering_angle, acceleration, cornering, brake_lights)
