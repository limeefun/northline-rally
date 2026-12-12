extends "res://scripts/rally_car_model.gd"

const DELTA_ASSET := preload("res://assets/vehicles/lancia_delta/lancia_delta.glb")
const WHEEL_NAMES: Array[StringName] = [&"WheelFrontLeft", &"WheelFrontRight", &"WheelRearLeft", &"WheelRearRight"]
const HEADLIGHT_NAMES: Array[StringName] = [&"HeadlightLeft", &"HeadlightRight"]
const VISUAL_RIDE_OFFSET := -0.015

var _delta: Node3D
var _delta_wheel_radius := WHEEL_RADIUS


func _ready() -> void:
	_delta = DELTA_ASSET.instantiate()
	super._ready()


func _build_body() -> void:
	_delta.position.y += VISUAL_RIDE_OFFSET
	_shell.add_child(_delta)
	var meshes := _delta.find_children("*", "MeshInstance3D", true, false)
	for child in meshes:
		var geometry := child as MeshInstance3D
		geometry.layers = CAR_RENDER_LAYER
	_headlight_lens = _configure_lenses(meshes, "DeltaHeadlights", Color("#ffebbe"), 0.0)
	_brake = _configure_lenses(meshes, "DeltaTaillights", Color("#ef2c1c"), 0.32)


func _build_wheels() -> void:
	var radius_sum := 0.0
	for index in WHEEL_NAMES.size():
		var imported := _asset_node(WHEEL_NAMES[index])
		if imported == null:
			continue
		var steering := Node3D.new()
		var spin := Node3D.new()
		steering.position = to_local(imported.global_position)
		radius_sum += steering.position.y - VISUAL_RIDE_OFFSET
		add_child(steering)
		steering.add_child(spin)
		imported.reparent(spin)
		_wheel_spin.append(spin)
		if index < 2:
			_front_steering.append(steering)
	if not _wheel_spin.is_empty():
		_delta_wheel_radius = maxf(0.1, radius_sum / _wheel_spin.size())


func _build_headlights() -> void:
	super._build_headlights()
	for index in _headlight_beams.size():
		var marker := _asset_node(HEADLIGHT_NAMES[index])
		if marker != null:
			_headlight_beams[index].position = _shell.to_local(marker.global_position) + Vector3.FORWARD * 0.035


func _asset_node(node_name: StringName) -> Node3D:
	var required := _delta.find_child(node_name, true, false) as Node3D
	if required == null:
		push_error("Lancia Delta asset is missing node " + node_name)
	return required


func update_motion(
	delta: float,
	forward_speed: float,
	steering_angle: float,
	acceleration: float,
	cornering: float,
	braking: bool
) -> void:
	var spin_speed := forward_speed * WHEEL_RADIUS / _delta_wheel_radius
	super.update_motion(delta, spin_speed, steering_angle, acceleration, cornering, braking)


func _configure_lenses(
	meshes: Array[Node],
	material_name: String,
	emission_color: Color,
	initial_energy: float
) -> StandardMaterial3D:
	var lens: StandardMaterial3D
	for child in meshes:
		var geometry := child as MeshInstance3D
		if geometry.mesh == null:
			continue
		for index in geometry.mesh.get_surface_count():
			var source := geometry.get_active_material(index) as StandardMaterial3D
			if source == null or not source.resource_name.begins_with(material_name):
				continue
			if lens == null:
				lens = source.duplicate() as StandardMaterial3D
			geometry.set_surface_override_material(index, lens)
	if lens == null:
		push_error("Lancia Delta asset is missing material " + material_name)
		lens = StandardMaterial3D.new()
	lens.emission_enabled = true
	lens.emission = emission_color
	lens.emission_energy_multiplier = initial_energy
	return lens
