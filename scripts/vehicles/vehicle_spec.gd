extends Resource

# All distances, masses, forces and torques are in SI units. Runtime state belongs
# to the car, never to this resource.
enum Surface { GRAVEL, GRASS, WATER, ASPHALT }

@export var id := 0
@export var display_name := ""
@export var model_script: Script
@export var model_credit := ""
@export var mass_kg := 1340.0
@export var wheelbase := 2.479
@export var track_front := 1.506
@export var track_rear := 1.504
@export var wheel_radius := 0.295
@export var body_length := 3.898
@export var body_width := 1.767
@export var center_of_mass_height := 0.55
@export var front_weight_fraction := 0.637
@export var inertia_kg_m2 := Vector3(1500.0, 1700.0, 470.0)
@export var front_spring_rate := 19900.0
@export var rear_spring_rate := 21300.0
@export var front_damping := 3500.0
@export var rear_damping := 2700.0
@export var bump_travel := 0.15
@export var droop_travel := 0.16
@export var anti_roll_rate := 12500.0
@export var wheel_inertia := 1.25
@export var max_steering_angle := 0.55
@export var steering_response := 9.0
@export var high_speed_steering_angle := 0.095
@export var front_cornering_stiffness := 8.3
@export var rear_cornering_stiffness := 9.0
# Order must match Surface. These are rally tire/terrain calibration values.
@export var surface_grip := Vector4(0.88, 0.52, 0.43, 1.13)
@export var rolling_resistance := Vector4(0.035, 0.085, 0.13, 0.015)
@export var drag_area := 0.82
@export var front_torque_fraction := 0.47
@export var rear_torque_bias := 2.2
@export var drivetrain_efficiency := 0.87
@export var forward_ratios := PackedFloat32Array([3.50, 2.176, 1.524, 1.156, 0.917])
@export var reverse_ratio := 3.545
@export var final_drive := 3.111
@export var idle_rpm := 850.0
@export var redline_rpm := 6200.0
@export var upshift_rpm := 6000.0
@export var downshift_rpm := 2850.0
@export var launch_rpm := 2450.0
@export var shift_duration := 0.16
# Torque at full load vs rpm, interpolated between points.
@export var torque_curve := PackedVector2Array([Vector2(850, 90), Vector2(1500, 165), Vector2(2000, 260), Vector2(2500, 308), Vector2(3500, 300), Vector2(4500, 283), Vector2(5750, 257), Vector2(6200, 215)])
@export var turbo_response := 5.0
@export var brake_torque := 5200.0
@export var front_brake_fraction := 0.67
@export var handbrake_torque := 3600.0
@export var abs_enabled := true
@export var reverse_speed_limit := 8.0


func gear_ratio(gear: int) -> float:
	return reverse_ratio if gear < 0 else forward_ratios[clampi(gear - 1, 0, forward_ratios.size() - 1)]


func engine_torque(rpm: float) -> float:
	for index in range(1, torque_curve.size()):
		var right := torque_curve[index]
		if rpm <= right.x:
			var left := torque_curve[index - 1]
			return lerpf(left.y, right.y, clampf(inverse_lerp(left.x, right.x, rpm), 0.0, 1.0))
	return torque_curve[-1].y


func wheel_position(index: int) -> Vector3:
	var front := index < 2
	var track := track_front if front else track_rear
	return Vector3(track * (-0.5 if index % 2 == 0 else 0.5), 0.0, wheelbase * (-0.5 if front else 0.5))
