extends Node3D

const VehicleSpec := preload("res://scripts/vehicles/vehicle_spec.gd")

const GroundShader = preload("res://assets/stage/ground.gdshader")
const GRAVEL = preload("res://assets/stage/gravel.jpg")
const GRAVEL_NORMAL = preload("res://assets/stage/gravel_normal.jpg")
const GRAVEL_ROUGHNESS = preload("res://assets/stage/gravel_roughness.jpg")
const MEADOW = preload("res://assets/stage/meadow.jpg")
const MEADOW_NORMAL = preload("res://assets/stage/meadow_normal.jpg")
const FOREST_FLOOR = preload("res://assets/stage/forest_floor.jpg")
const FOREST_FLOOR_NORMAL = preload("res://assets/stage/forest_floor_normal.jpg")
const ALPINE_RELIEF = preload("res://assets/stage/scenery/mont_blanc_relief.png")
const SCENERY = preload("res://assets/stage/scenery/high_pass_nature.glb")
const FIR_DISTANCE = preload("res://assets/stage/scenery/fir_distance.png")
const YOUNG_FIR_DISTANCE = preload("res://assets/stage/scenery/youngfir_distance.png")
const WaterShader = preload("res://assets/stage/water.gdshader")
const WATER_NORMAL_A = preload("res://assets/stage/water_normal_a.png")
const WATER_NORMAL_B = preload("res://assets/stage/water_normal_b.png")

const STAGE_NAMES := ["High Pass", "Pine Ridge", "Slate Gorge", "Clearwater Basin", "Summit Run"]
const STAGE_NAMES_RU := ["Высокий перевал", "Сосновый хребет", "Сланцевое ущелье", "Озёрная долина", "Путь к вершине"]
const STAGE_IDS := ["high_pass", "pine_ridge", "slate_gorge", "clearwater_basin", "summit_run"]
const RECORD_SECTIONS := ["high_pass", "pine_ridge_v4", "slate_gorge_v4", "clearwater_basin_v4", "summit_run_v4"]
const ROAD_HALF_WIDTHS := [5.1, 4.65, 3.5, 4.35, 4.0]
const RIDGE_SCALES := [1.0, 0.78, 1.42, 0.61, 1.23]

const WAYPOINTS: Array[Vector3] = [
	Vector3(0, 8, 30), Vector3(0, 9, -95), Vector3(16, 13, -175),
	Vector3(64, 17, -251), Vector3(71, 22, -331), Vector3(28, 28, -415),
	Vector3(-60, 34, -488), Vector3(-123, 37, -558), Vector3(-102, 42, -625),
	Vector3(-27, 47, -679), Vector3(61, 48, -742), Vector3(83, 50, -834),
	Vector3(32, 55, -903), Vector3(-42, 59, -957), Vector3(-82, 66, -1025),
	Vector3(-64, 68, -1091), Vector3(12, 65, -1168), Vector3(104, 60, -1233),
	Vector3(132, 59, -1306), Vector3(102, 56, -1373), Vector3(22, 50, -1435),
	Vector3(-10, 48, -1515), Vector3(-10, 49, -1549),
]
# Each section specifies its exit heading in degrees, horizontal length in metres,
# and exit grade. Smooth heading transitions keep the road edges tangent through corners.
const ROUTE_START_HEIGHTS := [8.0, 49.0, 10.0, 16.0]
const ROUTE_SECTIONS := [
	# Pine Ridge: a broad zigzag between three forest roads, with two major changes of bearing.
	[
		Vector3(0, 46, 0.020), Vector3(38, 75, 0.090), Vector3(7, 78, -0.050),
		Vector3(83, 82, 0.020), Vector3(45, 57, 0.100), Vector3(-18, 82, -0.110),
		Vector3(20, 53, -0.020), Vector3(79, 81, 0.080), Vector3(-3, 86, -0.100),
		Vector3(-30, 48, -0.030), Vector3(65, 92, 0.050), Vector3(90, 52, 0.120),
		Vector3(132, 92, -0.090), Vector3(174, 55, -0.040), Vector3(87, 78, 0.080),
		Vector3(178, 91, -0.040), Vector3(199, 45, 0.090), Vector3(92, 100, -0.070),
		Vector3(120, 55, -0.040), Vector3(175, 72, 0.110), Vector3(81, 96, -0.120),
		Vector3(123, 58, -0.030), Vector3(180, 80, 0.050), Vector3(100, 88, -0.020),
		Vector3(77, 65, 0.080), Vector3(114, 55, -0.020), Vector3(10, 100, -0.050),
		Vector3(54, 59, 0.010), Vector3(96, 62, 0.040), Vector3(30, 75, -0.020),
		Vector3(113, 84, 0.060), Vector3(11, 89, -0.090), Vector3(78, 69, 0.060),
		Vector3(25, 65, 0.000), Vector3(58, 50, 0.010), Vector3(58, 22, 0.000),
	],
	# Slate Gorge: an asymmetric arc around the ridge, followed by a technical return down the valley.
	[
		Vector3(0, 44, -0.020), Vector3(-47, 66, -0.070), Vector3(64, 78, -0.130),
		Vector3(-60, 87, -0.040), Vector3(-18, 42, 0.020), Vector3(46, 70, 0.060),
		Vector3(-94, 98, -0.010), Vector3(-56, 43, -0.120), Vector3(34, 68, -0.050),
		Vector3(-81, 81, 0.020), Vector3(43, 87, 0.080), Vector3(7, 44, 0.130),
		Vector3(-93, 76, 0.050), Vector3(-33, 84, -0.060), Vector3(-133, 71, -0.100),
		Vector3(-160, 40, -0.020), Vector3(-27, 93, 0.060), Vector3(-155, 90, 0.130),
		Vector3(-19, 95, 0.030), Vector3(-70, 47, -0.040), Vector3(-148, 66, -0.090),
		Vector3(-37, 78, -0.060), Vector3(-159, 86, 0.040), Vector3(-33, 88, 0.100),
		Vector3(-193, 111, 0.040), Vector3(-99, 69, -0.070), Vector3(-206, 79, -0.080),
		Vector3(-85, 85, 0.030), Vector3(-224, 97, 0.060), Vector3(-118, 75, 0.010),
		Vector3(-217, 74, -0.060), Vector3(-150, 81, -0.090), Vector3(-235, 62, -0.020),
		Vector3(-205, 55, 0.000), Vector3(-205, 22, 0.000),
	],
	# Clearwater Basin: a lakeside horseshoe over winding embankments and fords.
	[
		Vector3(0, 48, 0.000), Vector3(-18, 85, 0.015), Vector3(48, 75, -0.010),
		Vector3(-30, 70, 0.000), Vector3(14, 48, 0.025), Vector3(-23, 52, -0.020),
		Vector3(70, 72, 0.000), Vector3(-30, 71, 0.010), Vector3(25, 54, -0.010),
		Vector3(139, 80, 0.000), Vector3(73, 72, 0.010), Vector3(159, 68, -0.015),
		Vector3(113, 58, 0.010), Vector3(162, 67, 0.000), Vector3(60, 74, -0.010),
		Vector3(145, 85, 0.010), Vector3(107, 55, 0.000), Vector3(25, 73, -0.020),
		Vector3(75, 58, 0.010), Vector3(228, 107, 0.000), Vector3(105, 86, 0.010),
		Vector3(95, 48, -0.020), Vector3(188, 95, 0.010), Vector3(115, 84, 0.000),
		Vector3(172, 75, 0.015), Vector3(222, 75, -0.015), Vector3(135, 96, 0.000),
		Vector3(205, 82, 0.010), Vector3(122, 90, 0.000), Vector3(218, 79, 0.020),
		Vector3(105, 83, -0.020), Vector3(249, 101, 0.010), Vector3(150, 78, 0.000),
		Vector3(225, 65, -0.010), Vector3(260, 63, 0.010), Vector3(198, 70, 0.000),
		Vector3(210, 51, 0.000), Vector3(210, 24, 0.000),
	],
	# Summit Run: ascending switchbacks across several distinct mountain terraces.
	[
		Vector3(0, 48, 0.050), Vector3(48, 72, 0.110), Vector3(103, 84, 0.120),
		Vector3(70, 58, 0.080), Vector3(118, 76, 0.130), Vector3(82, 52, 0.090),
		Vector3(32, 67, 0.100), Vector3(-58, 124, 0.120), Vector3(-122, 78, 0.080),
		Vector3(-80, 58, 0.120), Vector3(-115, 52, 0.110), Vector3(-67, 75, 0.140),
		Vector3(-112, 76, 0.080), Vector3(-74, 63, 0.120), Vector3(-35, 58, 0.130),
		Vector3(38, 86, 0.110), Vector3(100, 82, 0.090), Vector3(59, 62, 0.100),
		Vector3(114, 78, 0.140), Vector3(77, 58, 0.120), Vector3(123, 76, 0.090),
		Vector3(64, 70, 0.130), Vector3(17, 67, 0.120), Vector3(-56, 132, 0.120),
		Vector3(-121, 78, 0.090), Vector3(-74, 75, 0.140), Vector3(-120, 73, 0.110),
		Vector3(-70, 70, 0.100), Vector3(-25, 64, 0.120), Vector3(50, 83, 0.070),
		Vector3(95, 75, 0.120), Vector3(50, 70, 0.090), Vector3(100, 77, 0.070),
		Vector3(35, 85, 0.050), Vector3(12, 60, 0.020), Vector3(12, 25, 0.000),
	],
]
const ROAD_COLUMNS: Array[float] = [
	-20.0, -13.0, -9.0, -6.2, -5.2, -4.1, -3.5, -2.8, -2.1, -1.4, -0.7,
	0.0, 0.7, 1.4, 2.1, 2.8, 3.5, 4.1, 5.2, 6.2, 9.0, 13.0, 20.0,
]
const STRIP_LIMIT := 480.0
const RUNUP := 38.0
const RUNOFF := 55.0
const CHUNK_ROWS := 30
const SIDE_OFFSETS: Array[float] = [0.0, 5.0, 10.0, 16.0, 24.0, 36.0, 50.0, 67.0, 84.0]
const FIELD_STEP := 18.0
const FIELD_MARGIN := 252.0
const HORIZON_MARGIN := 1080.0
const FIELD_CELL := 36.0
const SCENERY_SECTOR_LENGTH := 92
const FIR_DETAIL_DISTANCE := 110.0
const BASIN_LAKE_CENTER := Vector2(360.0, -50.0)
const BASIN_LAKE_RADII := Vector2(250.0, 220.0)
const BASIN_LAKE_LEVEL := 7.4
const CLIFF_OUTCROPS: Array[Vector3] = [
	Vector3(311.0, -34.0, 7.4),
	Vector3(601.0, 45.0, 10.5),
	Vector3(962.0, -46.0, 9.4),
	Vector3(1280.0, 39.0, 11.8),
	Vector3(1668.0, -40.0, 10.8),
]

var points := PackedVector3Array()
var distances := PackedFloat32Array()
var length := 0.0
var road_half_width := 5.1
var stage_index := 0
var features: Array[Dictionary] = []

var _rows := PackedVector3Array()
var _row_right := PackedVector3Array()
var _row_distance := PackedFloat32Array()
var _road_columns: Array[float] = []
var _terrain_noise := FastNoiseLite.new()
var _ridge_noise := FastNoiseLite.new()
var _random := RandomNumberGenerator.new()
var _road_material: ShaderMaterial
var _field_material: ShaderMaterial
var _mountain_material: ShaderMaterial
var _relief: Image
var _contact_pose := Vector4.ZERO
var _contact_strength := 0.0
var _steel: StandardMaterial3D
var _yellow: StandardMaterial3D
var _white: StandardMaterial3D
var _water_material: ShaderMaterial
var _mountain_south := -3400.0
var _route_tree: RoadBranch
var _field_bounds := Rect2()
var _elevation_sites := PackedVector3Array()
var _field_vertices := PackedVector3Array()
var _field_triangles: Dictionary = {}
var _access_roads: Array[Vector4] = []
var _build_jobs: Array[Callable] = []
var _build_job_index := 0
var _road_faces := PackedVector3Array()
var _built := false


class RoadBranch:
	var bounds: Rect2
	var first: int
	var last: int
	var left: RoadBranch
	var right: RoadBranch


func _ready() -> void:
	if not _built:
		prepare_route()
		build_geometry(prepare_build())
		finish_build(0)


func prepare_route() -> void:
	road_half_width = ROAD_HALF_WIDTHS[stage_index]
	for lateral in ROAD_COLUMNS:
		_road_columns.append(lateral * road_half_width / ROAD_HALF_WIDTHS[0] if absf(lateral) <= 6.2 else lateral)
	_prepare_route()


# Rendering resources are prepared and scene nodes are created on the main thread.
# The detached stage's geometry and placement calculations can run on a worker.
func prepare_build() -> Dictionary:
	_prepare_materials()
	_relief = ALPINE_RELIEF.get_image()
	_random.seed = 7203 + stage_index * 1093
	_terrain_noise.seed = 5112 + stage_index * 433
	_terrain_noise.frequency = 0.023
	_terrain_noise.fractal_octaves = 3
	_ridge_noise.seed = 2304 + stage_index * 227
	_ridge_noise.frequency = 0.0034
	_ridge_noise.fractal_octaves = 4
	return _scenery_assets()


func build_geometry(scenery: Dictionary) -> void:
	_build_terrain()
	_build_water()
	_build_horizon()
	if stage_index != 0:
		_build_access_roads()
	_decorate_landscape(scenery)
	_build_jobs.append(_build_event)


func finish_build(budget_usec: int) -> bool:
	var deadline := Time.get_ticks_usec() + budget_usec
	while _build_job_index < _build_jobs.size():
		_build_jobs[_build_job_index].call()
		_build_jobs[_build_job_index] = Callable()
		_build_job_index += 1
		if budget_usec > 0 and Time.get_ticks_usec() >= deadline:
			return false
	_build_jobs.clear()
	_built = true
	return true


func sample_at(distance: float) -> Vector3:
	var point := _base_sample(distance)
	point.y += _feature_height(clampf(distance, 0.0, length), 0.0)
	return point


func _base_sample(distance: float) -> Vector3:
	var distance_on_route := clampf(distance, 0.0, length)
	var index := _segment_at_distance(distance_on_route)
	var fraction := inverse_lerp(distances[index], distances[index + 1], distance_on_route)
	return points[index].lerp(points[index + 1], fraction)


func tangent_at(distance: float) -> Vector3:
	return (_base_sample(distance + 2.0) - _base_sample(distance - 2.0)).normalized()


func project(position: Vector3) -> Vector2:
	var location := _project_rows(position.x, position.z)
	return Vector2(clampf(location.x, 0.0, length), absf(location.y))


func safe_recovery_distance(distance: float) -> float:
	for feature in features:
		if feature.has("block_side") and absf(distance - float(feature.distance)) < 6.0:
			return float(feature.distance) - 7.0
	return distance


func ground_height(x: float, z: float) -> float:
	if stage_index != 0:
		var location := _project_rows(x, z)
		if absf(location.y) > _road_columns[-1] - 0.1 or location.x <= -RUNUP or location.x >= length + RUNOFF:
			var field_y := _field_height(x, z)
			if is_finite(field_y):
				return field_y
		return _height(x, z, location.x, location.y, location.z)
	var row := _row_for_z(z)
	if absf(x - _rows[row].x) > 115.0 or z > _rows[0].z + 6.0 or z < _rows[-1].z - 6.0:
		return _outer_height(x, z)
	var location := _project_rows(x, z)
	return _height(x, z, location.x, location.y, location.z)


func is_wet_at(position: Vector3) -> bool:
	return _is_wet_at_location(position, _project_rows(position.x, position.z))


func surface_at(position: Vector3) -> int:
	var location := _project_rows(position.x, position.z)
	if _is_wet_at_location(position, location):
		return VehicleSpec.Surface.WATER
	return VehicleSpec.Surface.GRAVEL if absf(location.y) <= road_half_width else VehicleSpec.Surface.GRASS


func _is_wet_at_location(position: Vector3, location: Vector3) -> bool:
	for feature in features:
		if not feature.has("water_level") or _basin_weight(feature, location.x, location.y) <= 0.0025:
			continue
		var water_y := _water_height(feature, position)
		var ground_y := _height(position.x, position.z, location.x, location.y, location.z)
		if ground_y < water_y and position.y < water_y + 0.43:
			return true
	return false


func update_car_contact(pose: Transform3D, wet_speed := 0.0) -> void:
	var center := pose.origin
	var car_right := Vector2(pose.basis.x.x, pose.basis.x.z).normalized()
	var footprint := Vector4(center.x, center.z, car_right.x, car_right.y)
	var clearance := center.y - ground_height(center.x, center.z)
	var strength := 1.0 - smoothstep(0.10, 0.48, clearance)
	_water_material.set_shader_parameter("car_contact_pose", footprint)
	_water_material.set_shader_parameter("wake_strength", strength * clampf(wet_speed / 14.0, 0.0, 1.0))
	if footprint == _contact_pose and strength == _contact_strength:
		return
	_contact_pose = footprint
	_contact_strength = strength
	_road_material.set_shader_parameter("car_contact_pose", footprint)
	_road_material.set_shader_parameter("car_contact_strength", strength)
	_field_material.set_shader_parameter("car_contact_pose", footprint)
	_field_material.set_shader_parameter("car_contact_strength", strength)


func _build_high_pass_points() -> void:
	var waypoints := WAYPOINTS
	var last: Vector3 = waypoints[0]
	for i in range(waypoints.size() - 1):
		var p0: Vector3 = waypoints[maxi(i - 1, 0)]
		var p1: Vector3 = waypoints[i]
		var p2: Vector3 = waypoints[i + 1]
		var p3: Vector3 = waypoints[mini(i + 2, waypoints.size() - 1)]
		var steps := ceili(p1.distance_to(p2) / 2.65)
		for step in range(steps):
			var t := float(step) / steps
			var point := 0.5 * ((2.0 * p1) + (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t)
			length += last.distance_to(point)
			points.append(point)
			distances.append(length)
			last = point
	length += last.distance_to(waypoints[-1])
	points.append(waypoints[-1])
	distances.append(length)


func _build_section_points() -> void:
	var point := Vector3(0.0, ROUTE_START_HEIGHTS[stage_index - 1], 30.0)
	var heading := 0.0
	var grade := 0.0
	points.append(point)
	distances.append(0.0)
	for section: Vector3 in ROUTE_SECTIONS[stage_index - 1]:
		var exit_heading := deg_to_rad(section.x)
		var steps := ceili(section.y / 2.5)
		var step_length := section.y / steps
		for step in steps:
			var fraction := (float(step) + 0.5) / steps
			var blend := smoothstep(0.0, 1.0, fraction)
			var angle := lerpf(heading, exit_heading, blend)
			var rise := lerpf(grade, section.z, blend)
			var displacement := Vector3(sin(angle), rise, -cos(angle)) * step_length
			point += displacement
			length += displacement.length()
			points.append(point)
			distances.append(length)
		heading = exit_heading
		grade = section.z


func _prepare_route() -> void:
	if stage_index == 0:
		_build_high_pass_points()
	else:
		_build_section_points()
	_prepare_features()

	var first_tangent := tangent_at(0.0)
	for i in range(15, 0, -1):
		var behind := -RUNUP * i / 15.0
		_rows.append(points[0] + first_tangent * behind)
		_row_distance.append(behind)
	# Preserve the nominal spline and add resolution where short terrain features need it.
	for i in range(points.size() - 1):
		_rows.append(points[i])
		_row_distance.append(distances[i])
		if _near_obstacle(distances[i], 20.0):
			_rows.append(points[i].lerp(points[i + 1], 0.5))
			_row_distance.append(lerpf(distances[i], distances[i + 1], 0.5))
	_rows.append(points[-1])
	_row_distance.append(length)
	var last_tangent := tangent_at(length)
	for i in range(1, 22):
		var ahead := RUNOFF * i / 21.0
		_rows.append(points[-1] + last_tangent * ahead)
		_row_distance.append(length + ahead)
	_mountain_south = minf(-3400.0, _rows[-1].z - 1200.0)

	for i in range(_rows.size()):
		var direction := _rows[mini(i + 1, _rows.size() - 1)] - _rows[maxi(i - 1, 0)]
		_row_right.append(Vector3(-direction.z, 0.0, direction.x).normalized())
	if stage_index != 0:
		_route_tree = _build_road_branch(0, _rows.size() - 1)
		var bounds := _route_tree.bounds.grow(FIELD_MARGIN)
		var corner := (bounds.position / FIELD_STEP).floor() * FIELD_STEP
		var opposite := (bounds.end / FIELD_STEP).ceil() * FIELD_STEP
		_field_bounds = Rect2(corner, opposite - corner)
		for distance in range(0, floori(length), 170):
			_elevation_sites.append(_base_sample(distance))
		_elevation_sites.append(points[-1])


func _prepare_features() -> void:
	# Fractional anchors determine the order; the final placement finds a suitable road section.
	var layouts := [
		[[0.27, "pit"], [0.48, "water_pit"], [0.63, "jump"], [0.85, "puddle"]],
		[[0.06, "keep_left"], [0.11, "jump"], [0.16, "pit"], [0.21, "keep_right"],
			[0.26, "jump"], [0.31, "puddle"], [0.36, "keep_left"], [0.41, "water_pit"],
			[0.46, "keep_right"], [0.51, "pit"], [0.56, "jump"], [0.61, "keep_left"],
			[0.66, "water_pit"], [0.71, "keep_right"], [0.76, "jump"], [0.81, "pit"],
			[0.86, "keep_left"], [0.91, "puddle"], [0.95, "keep_right"]],
		[[0.06, "pit"], [0.11, "keep_right"], [0.16, "keep_left"], [0.21, "water_pit"],
			[0.26, "keep_right"], [0.31, "pit"], [0.36, "keep_left"], [0.41, "keep_right"],
			[0.46, "puddle"], [0.51, "keep_left"], [0.56, "pit"], [0.61, "keep_right"],
			[0.66, "water_pit"], [0.71, "keep_left"], [0.76, "keep_right"], [0.81, "pit"],
			[0.86, "keep_left"], [0.92, "jump"], [0.96, "keep_right"]],
		[[0.06, "keep_right"], [0.11, "puddle"], [0.16, "water_pit"], [0.21, "keep_left"],
			[0.26, "pit"], [0.31, "water_pit"], [0.36, "keep_right"], [0.41, "puddle"],
			[0.46, "keep_left"], [0.51, "water_pit"], [0.56, "keep_right"], [0.61, "pit"],
			[0.66, "water_pit"], [0.71, "keep_left"], [0.76, "puddle"], [0.81, "keep_right"],
			[0.86, "water_pit"], [0.91, "keep_left"], [0.95, "pit"]],
		[[0.06, "keep_left"], [0.11, "jump"], [0.16, "keep_right"], [0.21, "pit"],
			[0.26, "keep_left"], [0.31, "jump"], [0.36, "pit"], [0.41, "keep_right"],
			[0.46, "jump"], [0.51, "keep_left"], [0.56, "pit"], [0.61, "keep_right"],
			[0.66, "jump"], [0.71, "keep_left"], [0.76, "pit"], [0.81, "keep_right"],
			[0.86, "jump"], [0.91, "keep_left"], [0.95, "puddle"]],
	]
	var holes := 0
	for item in layouts[stage_index]:
		var kind: String = item[1]
		var center := _obstacle_anchor(float(item[0]) * length, kind)
		var feature := {"distance": center, "kind": kind, "span": 8.0, "width": 4.2, "offset": 0.45, "depth": 0.72}
		match kind:
			"jump":
				feature.span = 17.0
				feature.depth = [1.45, 1.65, 1.15, 1.45, 1.65][stage_index]
			"pit":
				feature.depth = 0.62 if stage_index == 0 else 0.90
				if stage_index != 0:
					feature.width = road_half_width * 0.72
					feature.offset = road_half_width * (0.52 if holes % 2 == 0 else -0.52)
					holes += 1
			"water_pit":
				feature.span = 10.5 if stage_index != 3 else 13.5
				feature.width = road_half_width + 2.4
				feature.offset = 0.0
				feature.depth = 0.80 if stage_index != 3 else 0.72
				_prepare_water_level(feature, false)
			"puddle":
				feature.span = 6.0
				feature.depth = 0.24
				feature.offset = 0.65
				if stage_index != 0:
					feature.width = road_half_width * 0.72
					feature.offset = road_half_width * (0.48 if holes % 2 == 0 else -0.48)
					holes += 1
				_prepare_water_level(feature, true)
			"keep_left", "keep_right":
				feature.erase("depth")
				feature.span = 4.0
				feature.block_side = 1.0 if kind == "keep_left" else -1.0
		features.append(feature)
	var grade_count: int = [1, 1, 2, 0, 2][stage_index]
	for i in grade_count:
		_add_grade("uphill", length * (0.32 if i == 0 else 0.76), 1.0)
		_add_grade("downhill", length * (0.59 if i == 0 else 0.87), -1.0)
	features.sort_custom(func(a: Dictionary, b: Dictionary): return a.distance < b.distance)


func _obstacle_anchor(target: float, kind: String) -> float:
	var best := target
	var best_score := INF
	var search := 160 if kind == "water_pit" else 72
	if stage_index != 0:
		search = 65 if kind == "water_pit" else 46
	for candidate in range(roundi(target) - search, roundi(target) + search + 1, 3):
		if candidate < 95.0 or candidate > length - 40.0 or _near_obstacle(candidate, 46.0 if stage_index != 0 else 38.0):
			continue
		var a := tangent_at(candidate - 12.0)
		var b := tangent_at(candidate + 12.0)
		var curvature := Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z))
		var grade := absf(a.y) + absf(b.y)
		var score := absf(curvature) * 4.0 + grade * 0.60 + absf(candidate - target) * 0.004
		if kind == "jump":
			score += maxf(0.0, -a.y) * 2.5 + maxf(0.0, -b.y) * 1.5
		elif kind in ["keep_left", "keep_right"]:
			# Put rocks where a driver can see them while entering a bend.
			score = absf(absf(curvature) - 0.27) * 1.5 + grade * 0.6 + absf(candidate - target) * 0.008
		elif stage_index != 0 and kind in ["pit", "puddle"]:
			score = absf(absf(curvature) - 0.38) + grade * 0.6 + absf(candidate - target) * 0.006
		elif kind == "water_pit":
			var span := 13.5 if stage_index == 3 else 10.5
			var center_height := _base_sample(candidate).y
			var rim_height := minf(_base_sample(candidate - span).y, _base_sample(candidate + span).y)
			var rim_drop := maxf(0.0, center_height - rim_height)
			score = absf(curvature) * 1.5 + rim_drop * 6.0 + grade * 2.0 + absf(candidate - target) * 0.002
		if score < best_score:
			best_score = score
			best = candidate
	return best


func _near_obstacle(distance: float, margin: float) -> bool:
	for feature in features:
		if absf(distance - float(feature.distance)) < margin:
			return true
	return false


func _add_grade(kind: String, target: float, direction: float) -> void:
	var best := -1.0
	var best_score := 0.015
	for candidate in range(360 if stage_index == 0 else 90, floori(length) - 60, 10):
		if _near_obstacle(candidate, 47.0):
			continue
		var adjacent_grade := false
		for feature in features:
			if feature.kind in ["uphill", "downhill"] and absf(float(feature.distance) - candidate) < 105.0:
				adjacent_grade = true
				break
		if adjacent_grade:
			continue
		var rise := (_base_sample(candidate + 22.0).y - _base_sample(candidate - 22.0).y) * direction / 44.0
		var score := rise - absf(candidate - target) / length * 0.12
		if score > best_score:
			best_score = score
			best = candidate
	if best > 0.0:
		features.append({"distance": best, "kind": kind, "span": 28.0})


func _basin_weight(feature: Dictionary, distance: float, lateral: float) -> float:
	var along := (distance - float(feature.distance)) / float(feature.span)
	if feature.kind == "water_pit":
		# A flooded rut is a ford across both lanes, with its banks on the shoulders.
		var bank := smoothstep(road_half_width * 0.62, float(feature.width), absf(lateral))
		var irregularity := (0.5 + 0.5 * sin(lateral * 0.82 + float(feature.distance) * 0.014)) * 0.045
		along /= 1.0 - bank * 0.24 - irregularity
		var section := maxf(0.0, 1.0 - along * along)
		return section * section * (1.0 - smoothstep(road_half_width, float(feature.width), absf(lateral)))
	var across := (lateral - float(feature.offset)) / float(feature.width)
	var bowl := maxf(0.0, 1.0 - along * along - across * across)
	return bowl * bowl


func _feature_height(distance: float, lateral: float) -> float:
	for feature in features:
		var relative := distance - float(feature.distance)
		var span: float = feature.span
		if absf(relative) >= span or not feature.has("depth"):
			continue
		if feature.kind == "jump":
			var section := pow(1.0 + relative / span, 1.65) if relative < 0.0 else 1.0 - smoothstep(0.0, span, relative)
			return float(feature.depth) * section * (1.0 - smoothstep(road_half_width, road_half_width + 3.4, absf(lateral)))
		return -float(feature.depth) * _basin_weight(feature, distance, lateral)
	return 0.0


func _prepare_water_level(feature: Dictionary, shallow: bool) -> void:
	var center: float = feature.distance
	var offset: float = feature.offset
	var tangent := tangent_at(center)
	var forward := Vector2(tangent.x, tangent.z).normalized()
	var right := Vector2(-forward.y, forward.x)
	var point := _base_sample(center)
	var origin := Vector2(point.x, point.z) + right * offset
	var crossfall := sin(center * 0.025) * 0.024
	var gradient := forward * tangent.y / maxf(Vector2(tangent.x, tangent.z).length(), 0.1) + right * crossfall if shallow else Vector2.ZERO
	var level := point.y + crossfall * offset - 0.083 * pow(absf(offset) / road_half_width, 1.55) - float(feature.depth) * 0.28
	if not shallow:
		# Keep the standing water horizontal on an undulating road. Sample the
		# rectangular rim at both ends and along the outside shoulders.
		for longitudinal in range(-4, 5):
			var distance := center + float(feature.span) * longitudinal / 4.0
			var altitude := _base_sample(distance).y
			var edge := float(feature.width)
			var offsets := [-edge, edge]
			if absi(longitudinal) == 4:
				offsets.append_array([-road_half_width, 0.0, road_half_width])
			for lateral: float in offsets:
				var road_offset := clampf(lateral, -road_half_width - 1.0, road_half_width + 1.0)
				var crown := -0.083 * pow(absf(road_offset) / road_half_width, 1.55)
				var ditch := -0.53 * sin(smoothstep(0.0, 7.5, maxf(0.0, absf(lateral) - road_half_width)) * PI)
				level = minf(level, altitude + sin(distance * 0.025) * 0.024 * road_offset + crown + ditch - 0.04)
		# Give the entire road a submerged floor even at the low side of the rim.
		feature.depth = maxf(float(feature.depth), point.y - level + 0.44)
		feature.water_origin = origin
		feature.water_level = level
		feature.water_gradient = Vector2.ZERO
		return
	# Keep the plane within the rim at its lowest point.
	for angle_step in 16:
		var angle := TAU * angle_step / 16.0
		var d := center + cos(angle) * float(feature.span)
		var l := offset + sin(angle) * float(feature.width)
		var at := _base_sample(d)
		var t := tangent_at(d)
		var across := Vector3(-t.z, 0.0, t.x).normalized() * l
		var bank := at.y + sin(d * 0.025) * 0.024 * l - 0.083 * pow(absf(l) / road_half_width, 1.55)
		var plane_shift := gradient.dot(Vector2(at.x + across.x, at.z + across.z) - origin)
		level = minf(level, bank - plane_shift - 0.023)
	feature.water_origin = origin
	feature.water_level = level
	feature.water_gradient = gradient


func _water_height(feature: Dictionary, position: Vector3) -> float:
	return float(feature.water_level) + Vector2(feature.water_gradient).dot(Vector2(position.x, position.z) - Vector2(feature.water_origin))


func _segment_at_distance(distance: float) -> int:
	var low := 0
	var high := distances.size() - 1
	while low + 1 < high:
		var middle := (low + high) >> 1
		if distances[middle] <= distance:
			low = middle
		else:
			high = middle
	return low


func _row_for_z(z: float) -> int:
	var low := 0
	var high := _rows.size() - 1
	while low + 1 < high:
		var middle := (low + high) >> 1
		if _rows[middle].z >= z:
			low = middle
		else:
			high = middle
	return low


# Components are distance along the road, signed sideways offset and road elevation.
func _project_rows(x: float, z: float) -> Vector3:
	if _route_tree != null:
		var result := _nearest_road(_route_tree, Vector2(x, z), Vector4(0.0, 0.0, 0.0, INF))
		return Vector3(result.x, result.y, result.z)
	var row := _row_for_z(z)
	var closest := _project_segment(row, x, z)
	# The rows run in decreasing Z order, so the Z gap bounds any farther segment.
	for i in range(row - 1, -1, -1):
		var z_gap := _rows[i + 1].z - z
		if z_gap * z_gap >= closest.w:
			break
		var candidate := _project_segment(i, x, z)
		if candidate.w < closest.w:
			closest = candidate
	for i in range(row + 1, _rows.size() - 1):
		var z_gap := z - _rows[i].z
		if z_gap * z_gap >= closest.w:
			break
		var candidate := _project_segment(i, x, z)
		if candidate.w < closest.w:
			closest = candidate
	return Vector3(closest.x, closest.y, closest.z)


func _build_road_branch(first: int, last: int) -> RoadBranch:
	var branch := RoadBranch.new()
	branch.first = first
	branch.last = last
	branch.bounds = Rect2(Vector2(_rows[first].x, _rows[first].z), Vector2.ZERO)
	for index in range(first + 1, last + 1):
		branch.bounds = branch.bounds.expand(Vector2(_rows[index].x, _rows[index].z))
	if last - first > 8:
		var middle := (first + last) >> 1
		branch.left = _build_road_branch(first, middle)
		branch.right = _build_road_branch(middle, last)
	return branch


func _bounds_gap(bounds: Rect2, point: Vector2) -> float:
	var nearest := point.clamp(bounds.position, bounds.end)
	return point.distance_squared_to(nearest)


func _nearest_road(branch: RoadBranch, point: Vector2, best: Vector4) -> Vector4:
	if _bounds_gap(branch.bounds, point) >= best.w:
		return best
	if branch.left == null:
		for index in range(branch.first, branch.last):
			var candidate := _project_segment(index, point.x, point.y)
			if candidate.w < best.w:
				best = candidate
		return best
	var left_gap := _bounds_gap(branch.left.bounds, point)
	var right_gap := _bounds_gap(branch.right.bounds, point)
	var near := branch.left if left_gap <= right_gap else branch.right
	var far := branch.right if near == branch.left else branch.left
	best = _nearest_road(near, point, best)
	return _nearest_road(far, point, best)


func _project_segment(index: int, x: float, z: float) -> Vector4:
	var a := _rows[index]
	var b := _rows[index + 1]
	var dx := b.x - a.x
	var dz := b.z - a.z
	var fraction := clampf(((x - a.x) * dx + (z - a.z) * dz) / (dx * dx + dz * dz), 0.0, 1.0)
	var x_gap := x - (a.x + dx * fraction)
	var z_gap := z - (a.z + dz * fraction)
	var distance_squared := x_gap * x_gap + z_gap * z_gap
	var side := -1.0 if -dz * x_gap + dx * z_gap < 0.0 else 1.0
	# W stores squared horizontal distance for the nearest-segment search.
	return Vector4(lerpf(_row_distance[index], _row_distance[index + 1], fraction),
		side * sqrt(distance_squared), lerpf(a.y, b.y, fraction), distance_squared)


func _prepare_materials() -> void:
	_field_material = ShaderMaterial.new()
	_field_material.shader = GroundShader
	_field_material.set_shader_parameter("gravel", GRAVEL)
	_field_material.set_shader_parameter("gravel_normal", GRAVEL_NORMAL)
	_field_material.set_shader_parameter("gravel_roughness", GRAVEL_ROUGHNESS)
	_field_material.set_shader_parameter("meadow", MEADOW)
	_field_material.set_shader_parameter("meadow_normal", MEADOW_NORMAL)
	_field_material.set_shader_parameter("forest_floor", FOREST_FLOOR)
	_field_material.set_shader_parameter("forest_floor_normal", FOREST_FLOOR_NORMAL)
	var turf_tints := [Vector3.ONE, Vector3(0.86, 1.03, 0.92), Vector3(0.86, 0.89, 0.90),
		Vector3(0.89, 1.08, 0.96), Vector3(1.01, 1.02, 0.88)]
	_field_material.set_shader_parameter("stage_turf_tint", turf_tints[stage_index])
	_field_material.set_shader_parameter("stage_rock_tint", [Vector3.ONE, Vector3.ONE, Vector3(0.59, 0.64, 0.75),
		Vector3.ONE, Vector3(0.78, 0.81, 0.83)][stage_index])
	_field_material.set_shader_parameter("stage_rockiness", [0.0, -0.035, 0.12, -0.055, 0.065][stage_index])
	_road_material = _field_material.duplicate()
	_road_material.set_shader_parameter("road_corridor", true)
	_road_material.set_shader_parameter("road_half_width", road_half_width)
	_mountain_material = _field_material.duplicate()
	_mountain_material.set_shader_parameter("highland", true)
	_steel = _mat(Color("#202c31"))
	_yellow = _mat(Color("#f4c64a"))
	_white = _mat(Color("#f1e9d4"))
	_water_material = ShaderMaterial.new()
	_water_material.shader = WaterShader
	_water_material.set_shader_parameter("ripple_a", WATER_NORMAL_A)
	_water_material.set_shader_parameter("ripple_b", WATER_NORMAL_B)
	_water_material.render_priority = -1


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.88
	return mat


func _height(x: float, z: float, distance: float, lateral: float, altitude: float) -> float:
	var road_offset := clampf(lateral, -road_half_width - 1.0, road_half_width + 1.0)
	var crossfall := sin(distance * 0.025) * 0.024
	var crown := -0.083 * pow(absf(road_offset) / road_half_width, 1.55)
	var paved := altitude + crossfall * road_offset + crown
	if absf(lateral) < 9.0:
		paved += _feature_height(distance, lateral)
	var berm_distance := maxf(0.0, absf(lateral) - road_half_width)
	var bank := smoothstep(0.0, 8.0, berm_distance)
	var sheltered := (_terrain_noise.get_noise_2d(x, z) * 3.2 + 0.45) * bank
	var ditch := -0.53 * sin(smoothstep(0.0, 7.5, berm_distance) * PI)
	var blend := smoothstep(10.0, 40.0, berm_distance)
	if blend == 0.0:
		return paved + sheltered + ditch
	var outer := _outer_height(x, z) if stage_index == 0 else _land_height(x, z, lateral)
	return lerpf(paved + sheltered + ditch, outer, blend)


func _outer_height(x: float, z: float) -> float:
	if stage_index != 0:
		var lateral := 300.0
		if _field_bounds.grow(0.5).has_point(Vector2(x, z)):
			lateral = _project_rows(x, z).y
		return _land_height(x, z, lateral)
	var right := smoothstep(46.0, 430.0, x)
	var left := smoothstep(61.0, 460.0, -x)
	var valley := 8.0 + 37.0 * smoothstep(80.0, 1320.0, -z)
	var ridge := _ridge_noise.get_noise_2d(x, z)
	var soil := _terrain_noise.get_noise_2d(x, z)
	return valley + RIDGE_SCALES[0] * (right * (73.0 + ridge * 65.0) + left * (42.0 + ridge * 56.0)) + soil * 5.0


func _land_height(x: float, z: float, lateral: float) -> float:
	# Interpolating a few elevation sites creates a continuous landscape even where
	# two neighboring switchbacks have different heights and opposite headings.
	var sum := 0.0
	var weight_sum := 0.0
	var position := Vector2(x, z)
	for site in _elevation_sites:
		var distance_squared := position.distance_squared_to(Vector2(site.x, site.z)) + 3600.0
		var weight := 1.0 / (distance_squared * distance_squared)
		sum += site.y * weight
		weight_sum += weight
	var valley := sum / weight_sum
	var ridge := _ridge_noise.get_noise_2d(x, z)
	var soil := _terrain_noise.get_noise_2d(x, z)
	var separation := absf(lateral)
	var height := valley + soil * 4.0 + smoothstep(30.0, 190.0, separation) * (16.0 + ridge * 24.0)
	match stage_index:
		2:
			height += smoothstep(17.0, 76.0, separation) * (25.0 + ridge * 22.0)
		3:
			var lake_radius := ((Vector2(x, z) - BASIN_LAKE_CENTER) / BASIN_LAKE_RADII).length()
			lake_radius += ridge * 0.15 + soil * 0.07
			var meadow_height := valley + soil * 2.1 + smoothstep(140.0, 300.0, separation) * (9.0 + ridge * 14.0)
			height = lerpf(3.6 + soil * 0.6, meadow_height, smoothstep(0.62, 1.02, lake_radius))
		4:
			height += smoothstep(30.0, 160.0, separation) * (23.0 + ridge * 25.0)
	return height


func _ribbon_vertex(row: int, lateral: float) -> Vector3:
	var middle := _rows[row]
	var vertex := middle + _row_right[row] * lateral
	vertex.y = _height(vertex.x, vertex.z, _row_distance[row], lateral, middle.y)
	return vertex


func _side_vertex(row: int, column: int, side: int) -> Vector3:
	var lateral := _road_columns[-1] * side
	var start := _ribbon_vertex(row, lateral)
	if column == 0:
		return start
	# Each ribbon edge remains monotonic in Z, including on the long transverse
	# legs. Extend its terrain sideways at the edge's own Z to avoid folded banks.
	var edge_z := _rows[row].z if stage_index == 0 else start.z
	if column < SIDE_OFFSETS.size():
		var offset := SIDE_OFFSETS[column]
		var x := start.x + offset * side
		var z := lerpf(start.z, edge_z, smoothstep(0.0, 42.0, offset))
		return Vector3(x, ground_height(x, z), z)
	var fraction := float(column - SIDE_OFFSETS.size() + 1) / 16.0
	var x := lerpf(start.x + SIDE_OFFSETS[-1] * side, STRIP_LIMIT * side, fraction)
	return Vector3(x, _outer_height(x, edge_z), edge_z)


func _begin_surface() -> SurfaceTool:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


func _grid_indices(tool: SurfaceTool, columns: int, rows: int) -> void:
	for row in range(rows - 1):
		for column in range(columns - 1):
			var near_left := row * columns + column
			var near_right := near_left + 1
			var far_left := near_left + columns
			var far_right := far_left + 1
			tool.add_index(near_left)
			tool.add_index(far_left)
			tool.add_index(near_right)
			tool.add_index(near_right)
			tool.add_index(far_left)
			tool.add_index(far_right)


func _build_terrain() -> void:
	for first in range(0, _rows.size() - 1, CHUNK_ROWS):
		var last := mini(first + CHUNK_ROWS, _rows.size() - 1)
		var route := _begin_surface()
		var west := _begin_surface()
		var east := _begin_surface()
		for row in range(first, last + 1):
			for lateral in _road_columns:
				route.set_uv(Vector2(lateral, _row_distance[row]))
				route.set_color(_road_tint(_row_distance[row], lateral))
				route.add_vertex(_ribbon_vertex(row, lateral))
			if stage_index == 0:
				for column in range(25):
					west.add_vertex(_side_vertex(row, 24 - column, -1))
					east.add_vertex(_side_vertex(row, column, 1))
		_grid_indices(route, _road_columns.size(), last + 1 - first)
		_queue_ground(route, _road_material, stage_index == 0, stage_index != 0)
		if stage_index == 0:
			_grid_indices(west, 25, last + 1 - first)
			_grid_indices(east, 25, last + 1 - first)
			_queue_ground(west, _field_material, true)
			_queue_ground(east, _field_material, true)
	if stage_index != 0:
		_build_jobs.append(_commit_road_collision)
		_build_field()


func _commit_road_collision() -> void:
	# The drawn road stays chunked for culling, while the physical surface
	# is continuous across the whole route, including tight bends and seams.
	var road_body := StaticBody3D.new()
	road_body.name = "ContinuousRoadCollision"
	road_body.collision_layer = 1
	road_body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_road_faces)
	_road_faces.clear()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	road_body.add_child(collider)
	add_child(road_body)


func _build_field() -> void:
	# Clip a regular landscape mesh to the exact outline of the road ribbon.
	# This leaves a shared boundary even when the route doubles back on itself.
	var edge := _road_columns[-1]
	var boundary := PackedVector3Array()
	for row in _rows.size():
		boundary.append(_ribbon_vertex(row, -edge))
	for column in range(1, _road_columns.size() - 1):
		boundary.append(_ribbon_vertex(_rows.size() - 1, _road_columns[column]))
	for row in range(_rows.size() - 1, -1, -1):
		boundary.append(_ribbon_vertex(row, edge))
	for column in range(_road_columns.size() - 2, 0, -1):
		boundary.append(_ribbon_vertex(0, _road_columns[column]))
	var outline := PackedVector2Array()
	for vertex in boundary:
		outline.append(Vector2(vertex.x, vertex.z))
	var boundary_cells: Dictionary = {}
	for index in outline.size():
		var next := (index + 1) % outline.size()
		var bounds := Rect2(outline[index], Vector2.ZERO).expand(outline[next]).grow(0.05)
		var bottom := Vector2i((bounds.position / FIELD_CELL).floor())
		var top := Vector2i((bounds.end / FIELD_CELL).floor())
		for y in range(bottom.y, top.y + 1):
			for x in range(bottom.x, top.x + 1):
				var cell := Vector2i(x, y)
				if not boundary_cells.has(cell):
					boundary_cells[cell] = []
				var bucket: Array = boundary_cells[cell]
				bucket.append(index)
	var columns := roundi(_field_bounds.size.x / FIELD_STEP) + 1
	var rows := roundi(_field_bounds.size.y / FIELD_STEP) + 1
	for row in rows:
		for column in columns:
			var point := _field_bounds.position + Vector2(column, row) * FIELD_STEP
			var location := _project_rows(point.x, point.y)
			_field_vertices.append(Vector3(point.x, _height(point.x, point.y, location.x, location.y, location.z), point.y))
	var chunks: Dictionary = {}
	for row in range(rows - 1):
		for column in range(columns - 1):
			var index := row * columns + column
			_clip_field_triangle(index, index + 1, index + columns, outline, boundary, boundary_cells, chunks)
			_clip_field_triangle(index + 1, index + columns + 1, index + columns, outline, boundary, boundary_cells, chunks)
	for tool: SurfaceTool in chunks.values():
		tool.index()
		_queue_ground(tool, _field_material, true)


func _clip_field_triangle(a: int, b: int, c: int, outline: PackedVector2Array,
		boundary: PackedVector3Array, boundary_cells: Dictionary, chunks: Dictionary) -> void:
	var va := _field_vertices[a]
	var vb := _field_vertices[b]
	var vc := _field_vertices[c]
	var pa := Vector2(va.x, va.z)
	var pb := Vector2(vb.x, vb.z)
	var pc := Vector2(vc.x, vc.z)
	var center := (pa + pb + pc) / 3.0
	var location := _project_rows(center.x, center.y)
	var edge := _road_columns[-1]
	var radius := maxf(center.distance_to(pa), maxf(center.distance_to(pb), center.distance_to(pc))) + 0.5
	if absf(location.y) > edge + radius:
		_add_field_triangle(a, b, c, chunks)
		return
	if absf(location.y) < edge - radius and location.x > -RUNUP + radius and location.x < length + RUNOFF - radius:
		return
	var triangle := PackedVector2Array([pa, pb, pc])
	for polygon in Geometry2D.clip_polygons(triangle, outline):
		if polygon.size() < 3:
			continue
		var indices := Geometry2D.triangulate_polygon(polygon)
		var first := _field_vertices.size()
		for point in polygon:
			var on_edge := _boundary_vertex(point, boundary, boundary_cells)
			if is_finite(on_edge.y):
				_field_vertices.append(on_edge)
			else:
				# Reuse the original triangle plane for every uncut field vertex,
				# so neighboring terrain cells also agree along shared edges.
				var delta := point - pa
				var u := pb - pa
				var v := pc - pa
				var area := u.cross(v)
				var height := va.y + (vb.y - va.y) * delta.cross(v) / area + (vc.y - va.y) * u.cross(delta) / area
				_field_vertices.append(Vector3(point.x, height, point.y))
		for index in range(0, indices.size(), 3):
			_stitch_field_triangle(first + indices[index], first + indices[index + 1], first + indices[index + 2],
				boundary, boundary_cells, chunks)


func _boundary_vertex(point: Vector2, boundary: PackedVector3Array, cells: Dictionary) -> Vector3:
	var cell := Vector2i((point / FIELD_CELL).floor())
	var best := 0.0025
	var result := Vector3(point.x, INF, point.y)
	for index: int in cells.get(cell, []):
		var a := boundary[index]
		var b := boundary[(index + 1) % boundary.size()]
		var start := Vector2(a.x, a.z)
		var direction := Vector2(b.x - a.x, b.z - a.z)
		var fraction := clampf((point - start).dot(direction) / maxf(direction.length_squared(), 0.0001), 0.0, 1.0)
		var gap := point.distance_squared_to(start + direction * fraction)
		if gap < best:
			best = gap
			result = a.lerp(b, fraction)
	return result


func _stitch_field_triangle(a: int, b: int, c: int, boundary: PackedVector3Array,
		boundary_cells: Dictionary, chunks: Dictionary) -> void:
	# Polygon clipping removes collinear points in the horizontal plane. Road
	# elevation can still vary along those straight edges, so restore every
	# omitted boundary vertex before building the terrain triangles.
	var corners := [a, b, c]
	var ring: Array[int] = []
	for side in 3:
		var first: int = corners[side]
		var last: int = corners[(side + 1) % 3]
		ring.append(first)
		var va := _field_vertices[first]
		var vb := _field_vertices[last]
		var start := Vector2(va.x, va.z)
		var finish := Vector2(vb.x, vb.z)
		var direction := finish - start
		var extent := direction.length_squared()
		if extent < 0.01:
			continue
		if not is_finite(_boundary_vertex(start, boundary, boundary_cells).y) or not is_finite(_boundary_vertex(finish, boundary, boundary_cells).y):
			continue
		var bounds := Rect2(start, Vector2.ZERO).expand(finish).grow(0.05)
		var bottom := Vector2i((bounds.position / FIELD_CELL).floor())
		var top := Vector2i((bounds.end / FIELD_CELL).floor())
		var extras: Array[Vector2] = []
		var seen: Dictionary = {}
		for y in range(bottom.y, top.y + 1):
			for x in range(bottom.x, top.x + 1):
				for index: int in boundary_cells.get(Vector2i(x, y), []):
					if seen.has(index):
						continue
					seen[index] = true
					var vertex := boundary[index]
					var point := Vector2(vertex.x, vertex.z)
					var along := (point - start).dot(direction) / extent
					if along > 0.001 and along < 0.999 and point.distance_squared_to(start + direction * along) < 0.0001:
						extras.append(Vector2(along, index))
		extras.sort_custom(func(left: Vector2, right: Vector2) -> bool: return left.x < right.x)
		for entry in extras:
			ring.append(_field_vertices.size())
			_field_vertices.append(boundary[int(entry.y)])
	if ring.size() == 3:
		_add_field_triangle(a, b, c, chunks)
		return
	var center := _field_vertices.size()
	_field_vertices.append((_field_vertices[a] + _field_vertices[b] + _field_vertices[c]) / 3.0)
	for index in ring.size():
		_add_field_triangle(center, ring[index], ring[(index + 1) % ring.size()], chunks)


func _add_field_triangle(a: int, b: int, c: int, chunks: Dictionary) -> void:
	var va := _field_vertices[a]
	var vb := _field_vertices[b]
	var vc := _field_vertices[c]
	var pa := Vector2(va.x, va.z)
	var pb := Vector2(vb.x, vb.z)
	var pc := Vector2(vc.x, vc.z)
	var area := (pb - pa).cross(pc - pa)
	if absf(area) < 0.00001:
		return
	var center := (pa + pb + pc) / 3.0
	var chunk := Vector2i((center / (FIELD_STEP * 10.0)).floor())
	if not chunks.has(chunk):
		chunks[chunk] = _begin_surface()
	var tool: SurfaceTool = chunks[chunk]
	tool.add_vertex(va)
	tool.add_vertex(vb if area > 0.0 else vc)
	tool.add_vertex(vc if area > 0.0 else vb)
	var bottom := Vector2i((pa.min(pb).min(pc) / FIELD_CELL).floor())
	var top := Vector2i((pa.max(pb).max(pc) / FIELD_CELL).floor())
	for y in range(bottom.y, top.y + 1):
		for x in range(bottom.x, top.x + 1):
			var cell := Vector2i(x, y)
			if not _field_triangles.has(cell):
				_field_triangles[cell] = []
			var bucket: Array = _field_triangles[cell]
			bucket.append_array([a, b, c])


func _field_height(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var cell := Vector2i((point / FIELD_CELL).floor())
	var triangles: Array = _field_triangles.get(cell, [])
	var result := INF
	var best_margin := -INF
	for index in range(0, triangles.size(), 3):
		var a := _field_vertices[triangles[index]]
		var b := _field_vertices[triangles[index + 1]]
		var c := _field_vertices[triangles[index + 2]]
		var delta := point - Vector2(a.x, a.z)
		var u := Vector2(b.x - a.x, b.z - a.z)
		var v := Vector2(c.x - a.x, c.z - a.z)
		var area := u.cross(v)
		if absf(area) < 0.0001:
			continue
		var weight_b := delta.cross(v) / area
		var weight_c := u.cross(delta) / area
		var margin := minf(weight_b, minf(weight_c, 1.0 - weight_b - weight_c))
		if margin >= -0.0001 and margin > best_margin:
			best_margin = margin
			result = a.y + (b.y - a.y) * weight_b + (c.y - a.y) * weight_c
	return result


func _road_tint(distance: float, lateral: float) -> Color:
	for feature in features:
		if not feature.has("depth") or absf(distance - float(feature.distance)) >= float(feature.span):
			continue
		if feature.kind == "jump":
			var slope := _feature_height(distance, lateral) / float(feature.depth)
			return Color.WHITE.lerp(Color(0.88, 0.74, 0.57), slope)
		var bowl := _basin_weight(feature, distance, lateral)
		var tint := Color(0.56, 0.43, 0.31) if feature.kind == "pit" else Color(0.46, 0.39, 0.31)
		return Color.WHITE.lerp(tint, clampf(bowl * 1.7, 0.0, 1.0))
	return Color.WHITE


func _build_water() -> void:
	for feature in features:
		if not feature.has("water_level"):
			continue
		var tool := _begin_surface()
		var count := 0
		var center: float = feature.distance
		var span: float = feature.span
		for row in range(_rows.size() - 1):
			if _row_distance[row + 1] < center - span or _row_distance[row] > center + span:
				continue
			for column in range(_road_columns.size() - 1):
				var left := _road_columns[column]
				var right := _road_columns[column + 1]
				var edge := float(feature.width) + absf(float(feature.offset))
				if left > edge or right < -edge:
					continue
				var a := _ribbon_vertex(row, left)
				var b := _ribbon_vertex(row, right)
				var c := _ribbon_vertex(row + 1, left)
				var d := _ribbon_vertex(row + 1, right)
				var wa := _basin_weight(feature, _row_distance[row], left)
				var wb := _basin_weight(feature, _row_distance[row], right)
				var wc := _basin_weight(feature, _row_distance[row + 1], left)
				var wd := _basin_weight(feature, _row_distance[row + 1], right)
				if maxf(maxf(wa, wb), maxf(wc, wd)) <= 0.0025:
					continue
				count += _clip_water_triangle(tool, feature, [a, c, b], [wa, wc, wb])
				count += _clip_water_triangle(tool, feature, [b, c, d], [wb, wc, wd])
		if count == 0:
			continue
		tool.generate_normals()
		_build_jobs.append(_commit_water.bind(tool.commit_to_arrays(), "RoadWater_%d" % roundi(center)))
	if stage_index == 3:
		_build_basin_lake()


func _build_basin_lake() -> void:
	var feature := {"water_origin": BASIN_LAKE_CENTER, "water_gradient": Vector2.ZERO, "water_level": BASIN_LAKE_LEVEL}
	var tool := _begin_surface()
	var bounds := BASIN_LAKE_RADII * 1.17
	var columns := ceili(bounds.x * 2.0 / 6.0)
	var rows := ceili(bounds.y * 2.0 / 6.0)
	var vertices := PackedVector3Array()
	for row in range(rows + 1):
		for column in range(columns + 1):
			var xz := BASIN_LAKE_CENTER + Vector2(lerpf(-bounds.x, bounds.x, float(column) / columns),
				lerpf(bounds.y, -bounds.y, float(row) / rows))
			vertices.append(Vector3(xz.x, ground_height(xz.x, xz.y), xz.y))
	for row in rows:
		for column in columns:
			var i := row * (columns + 1) + column
			_clip_water_triangle(tool, feature, [vertices[i], vertices[i + columns + 1], vertices[i + 1]])
			_clip_water_triangle(tool, feature, [vertices[i + 1], vertices[i + columns + 1], vertices[i + columns + 2]])
	tool.generate_normals()
	_build_jobs.append(_commit_water.bind(tool.commit_to_arrays(), "BasinLake"))


func _commit_water(arrays: Array, label: String) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var surface := MeshInstance3D.new()
	surface.name = label
	surface.mesh = mesh
	surface.material_override = _water_material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)


func _clip_water_triangle(tool: SurfaceTool, feature: Dictionary, triangle: Array[Vector3], weights: Array[float] = []) -> int:
	var polygon: Array[Vector3] = []
	var depths: Array[float] = []
	for i in triangle.size():
		var a := triangle[i]
		var next := (i + 1) % triangle.size()
		var b := triangle[next]
		var a_depth := _water_height(feature, a) - a.y
		var b_depth := _water_height(feature, b) - b.y
		if not weights.is_empty():
			# A low ditch outside the depression must not extend the water mesh.
			a_depth = minf(a_depth, weights[i] * 4.0 - 0.01)
			b_depth = minf(b_depth, weights[next] * 4.0 - 0.01)
		if a_depth >= 0.0:
			polygon.append(a)
			depths.append(clampf(a_depth, 0.0, 1.0))
		if (a_depth >= 0.0) != (b_depth >= 0.0):
			polygon.append(a.lerp(b, a_depth / (a_depth - b_depth)))
			depths.append(0.0)
	for i in range(1, polygon.size() - 1):
		for vertex: int in [0, i, i + 1]:
			var point := polygon[vertex]
			tool.set_color(Color(depths[vertex], 0.0, 0.0, 1.0))
			point.y = _water_height(feature, point) + 0.009
			tool.add_vertex(point)
	return maxi(0, polygon.size() - 2) * 3


func _queue_ground(tool: SurfaceTool, mat: Material, has_collision: bool, collect_road_faces := false) -> void:
	tool.generate_normals()
	_build_jobs.append(_commit_ground.bind(tool.commit_to_arrays(), mat, has_collision, collect_road_faces))


func _commit_ground(arrays: Array, mat: Material, has_collision: bool, collect_road_faces: bool) -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if collect_road_faces:
		_road_faces.append_array(mesh.get_faces())
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.material_override = mat
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	if has_collision:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		body.add_child(shape)
		surface.add_child(body)


func _mountain_height(x: float, z: float) -> float:
	var uv := Vector2(
		clampf(inverse_lerp(-1880.0, 1820.0, x), 0.0, 1.0),
		clampf(inverse_lerp(_mountain_south, 102.0, z), 0.0, 1.0))
	if stage_index != 0:
		var bounds := _field_bounds.grow(HORIZON_MARGIN)
		uv = ((Vector2(x, z) - bounds.position) / bounds.size).clamp(Vector2.ZERO, Vector2.ONE)
	var pixel := uv * Vector2(_relief.get_size() - Vector2i.ONE)
	var cell := Vector2i(pixel).clamp(Vector2i.ZERO, _relief.get_size() - Vector2i(2, 2))
	var weight := pixel - Vector2(cell)
	var top := lerpf(_elevation(cell), _elevation(cell + Vector2i.RIGHT), weight.x)
	var bottom := lerpf(_elevation(cell + Vector2i.DOWN), _elevation(cell + Vector2i.ONE), weight.x)
	return _outer_height(x, z) + 555.0 * lerpf(top, bottom, weight.y)


func _elevation(pixel: Vector2i) -> float:
	# The red and green channels contain the high and low bytes of the sampled elevation.
	var value := _relief.get_pixelv(pixel)
	return (value.r8 * 256.0 + value.g8) / 65535.0


func _build_horizon() -> void:
	if stage_index != 0:
		var outer := _field_bounds.grow(HORIZON_MARGIN)
		_build_field_horizon(Rect2(outer.position, Vector2(HORIZON_MARGIN, outer.size.y)))
		_build_field_horizon(Rect2(Vector2(_field_bounds.end.x, outer.position.y), Vector2(HORIZON_MARGIN, outer.size.y)))
		_build_field_horizon(Rect2(Vector2(_field_bounds.position.x, outer.position.y), Vector2(_field_bounds.size.x, HORIZON_MARGIN)))
		_build_field_horizon(Rect2(Vector2(_field_bounds.position.x, _field_bounds.end.y), Vector2(_field_bounds.size.x, HORIZON_MARGIN)))
		return
	_build_highlands(-1880.0, -STRIP_LIMIT, 102.0, _mountain_south + 470.0)
	_build_highlands(STRIP_LIMIT, 1820.0, 100.0, _mountain_south + 450.0)
	_build_highlands(-STRIP_LIMIT, STRIP_LIMIT, _rows[-1].z, _mountain_south)

	# Backfill behind the starting grid so the rear camera sees a continuous slope.
	var tool := _begin_surface()
	for row in range(8):
		var z := lerpf(230.0, _rows[0].z, row / 7.0)
		for column in range(49):
			var x := lerpf(-STRIP_LIMIT, STRIP_LIMIT, column / 48.0)
			var h := lerpf(_outer_height(x, z), ground_height(x, z), smoothstep(35.0, 0.0, z - _rows[0].z))
			tool.add_vertex(Vector3(x, h - 0.03, z))
	_grid_indices(tool, 49, 8)
	_queue_ground(tool, _field_material, false)


func _build_field_horizon(bounds: Rect2) -> void:
	var tool := _begin_surface()
	var columns := roundi(bounds.size.x / FIELD_STEP) + 1
	var rows := roundi(bounds.size.y / FIELD_STEP) + 1
	for row in rows:
		var z := bounds.end.y - FIELD_STEP * row
		for column in columns:
			var x := bounds.position.x + FIELD_STEP * column
			var separation := sqrt(_bounds_gap(_field_bounds, Vector2(x, z)))
			var near_height := _outer_height(x, z)
			var h := lerpf(near_height, _mountain_height(x, z), smoothstep(0.0, 360.0, separation))
			tool.add_vertex(Vector3(x, h, z))
	_grid_indices(tool, columns, rows)
	_queue_ground(tool, _mountain_material, false)


func _build_highlands(west: float, east: float, north: float, south: float) -> void:
	var tool := _begin_surface()
	var columns := ceili((east - west) / 18.0) + 1
	var rows := ceili((north - south) / 18.0) + 1
	for row in range(rows):
		var z := lerpf(north, south, float(row) / (rows - 1))
		for column in range(columns):
			var x := lerpf(west, east, float(column) / (columns - 1))
			var separation := maxf(absf(x) - STRIP_LIMIT, _rows[-1].z - z)
			var h := lerpf(_outer_height(x, z) - 0.4, _mountain_height(x, z),
				smoothstep(0.0, 290.0, separation))
			tool.add_vertex(Vector3(x, h, z))
	_grid_indices(tool, columns, rows)
	_queue_ground(tool, _mountain_material, false)


func _build_access_roads() -> void:
	# At major bends, minor forestry or service roads lead away from the
	# timed route, like the closed junctions found on real rally maps.
	var anchors := [[0.30, 0.70, 0.86], [0.19, 0.40, 0.72], [0.23, 0.47, 0.78], [0.23, 0.49, 0.75]]
	for fraction: float in anchors[stage_index - 1]:
		var target := fraction * length
		var best_score := INF
		var best_start := Vector3.ZERO
		var best_direction := Vector3.ZERO
		var best_barrier := Vector3.ZERO
		for distance in range(roundi(target) - 75, roundi(target) + 76, 5):
			if _near_obstacle(distance, 26.0):
				continue
			var before := tangent_at(distance - 18.0).slide(Vector3.UP).normalized()
			var after := tangent_at(distance + 18.0).slide(Vector3.UP).normalized()
			var turn := before.signed_angle_to(after, Vector3.UP)
			if absf(turn) < 0.25:
				continue
			var forward := tangent_at(distance).slide(Vector3.UP).normalized()
			var right := Vector3(-forward.z, 0.0, forward.x)
			var direction := (forward * 0.65 + right * signf(turn) * 0.76).normalized()
			var start := _base_sample(distance)
			var barrier := start + direction * 17.0
			barrier.y = ground_height(barrier.x, barrier.z)
			var cross := Vector3(-direction.z, 0.0, direction.x) * 2.4
			if minf(project(barrier + cross).y, project(barrier - cross).y) < road_half_width + 2.0:
				continue
			var valid := true
			var previous_height := start.y
			for along: float in [14.0, 28.0, 42.0, 56.0]:
				var point := start + direction * along
				point.y = ground_height(point.x, point.z)
				if absf(point.y - previous_height) > 7.0 or (along > 17.0 and project(point).y < road_half_width + 4.0):
					valid = false
					break
				if stage_index == 3 and point.y < BASIN_LAKE_LEVEL + 0.4:
					valid = false
					break
				previous_height = point.y
			var score := absf(distance - target) * 0.008 - absf(turn)
			if valid and score < best_score:
				best_score = score
				best_start = start
				best_direction = direction
				best_barrier = barrier
		if not is_finite(best_score):
			continue
		var end := best_start + best_direction * 56.0
		_access_roads.append(Vector4(best_start.x, best_start.z, end.x, end.z))
		_build_jobs.append(_build_access_barrier.bind(best_barrier, best_direction))
	_build_jobs.append(_apply_access_roads)


func _apply_access_roads() -> void:
	for material in [_field_material, _road_material]:
		material.set_shader_parameter("access_count", _access_roads.size())
		for index in _access_roads.size():
			material.set_shader_parameter("access_road_%d" % index, _access_roads[index])


func _build_access_barrier(position: Vector3, direction: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "ClosedAccessRoad"
	body.transform = Transform3D(Basis.looking_at(direction), position)
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.6, 0.78, 0.24)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.58
	body.add_child(collider)
	var red := _mat(Color("#bd4435"))
	_box(body, Vector3(4.6, 0.46, 0.22), Vector3(0.0, 0.75, 0.0), _white)
	for index in range(-2, 3):
		_box(body, Vector3(0.46, 0.46, 0.24), Vector3(index * 0.92, 0.75, 0.0), red)
	for side in [-1.0, 1.0]:
		_box(body, Vector3(0.12, 1.05, 0.12), Vector3(side * 2.1, 0.45, 0.0), _steel)
	add_child(body)


func _on_access_road(position: Vector3) -> bool:
	var xz := Vector2(position.x, position.z)
	for road in _access_roads:
		var nearest := Geometry2D.get_closest_point_to_segment(xz, Vector2(road.x, road.y), Vector2(road.z, road.w))
		if xz.distance_squared_to(nearest) < 12.25:
			return true
	return false


func _random_basis(scale_factor: Vector3) -> Basis:
	return Basis(Vector3.UP, _random.randf_range(0.0, TAU)).scaled(scale_factor)


func _place_multimesh(mesh: Mesh, transforms: Array, label: String,
		casts_shadows := false, range_begin := 0.0, range_end := 0.0) -> void:
	if transforms.is_empty():
		return
	_build_jobs.append(_commit_multimesh.bind(mesh, transforms, label, casts_shadows, range_begin, range_end))


func _commit_multimesh(mesh: Mesh, transforms: Array, label: String,
		casts_shadows: bool, range_begin: float, range_end: float) -> void:
	var anchor: Vector3 = transforms[0].origin
	var data := MultiMesh.new()
	data.transform_format = MultiMesh.TRANSFORM_3D
	data.mesh = mesh
	data.instance_count = transforms.size()
	for i in transforms.size():
		var placement: Transform3D = transforms[i]
		placement.origin -= anchor
		data.set_instance_transform(i, placement)
	var batch := MultiMeshInstance3D.new()
	batch.name = label
	batch.position = anchor
	batch.multimesh = data
	batch.visibility_range_begin = range_begin
	batch.visibility_range_end = range_end
	batch.visibility_range_begin_margin = 8.0 if range_begin > 0.0 else 0.0
	batch.visibility_range_end_margin = 8.0 if range_end > 0.0 else 0.0
	if not casts_shadows:
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)


func _scenery_mesh(scene: Node, model_name: String) -> Mesh:
	var model := scene.find_child(model_name, true, false) as MeshInstance3D
	assert(model != null, "Missing High Pass model: " + model_name)
	return model.mesh


func _fir_impostor(texture: Texture2D, height: float) -> Mesh:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = 0.32
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var tool := _begin_surface()
	var half_width := height * 1.09 * 0.625 * 0.5
	var half_height := height * 1.09 * 0.5
	var center := Vector3.UP * height * 0.5
	for axis in [Vector3.RIGHT, Vector3.FORWARD]:
		var left: Vector3 = center - axis * half_width
		var right: Vector3 = center + axis * half_width
		var top := Vector3.UP * half_height
		tool.add_triangle_fan(
			PackedVector3Array([left + top, right + top, right - top, left - top]),
			PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]))
	tool.generate_normals()
	tool.set_material(material)
	return tool.commit()


func _scenery_assets() -> Dictionary:
	var assets := SCENERY.instantiate()
	var trees: Array[Mesh] = [_scenery_mesh(assets, "Fir"), _scenery_mesh(assets, "YoungFir")]
	var distant: Array[Mesh] = [_fir_impostor(FIR_DISTANCE, 13.8), _fir_impostor(YOUNG_FIR_DISTANCE, 8.7)]
	var grass: Array[Mesh] = [_scenery_mesh(assets, "GrassA"), _scenery_mesh(assets, "GrassB"),
		_scenery_mesh(assets, "GrassC"), _scenery_mesh(assets, "GrassD")]
	var rocks: Array[Mesh] = [_scenery_mesh(assets, "MossRockA"), _scenery_mesh(assets, "MossRockB"),
		_scenery_mesh(assets, "MossRockC")]
	var boulder := _scenery_mesh(assets, "Boulder")
	var cliff := _scenery_mesh(assets, "Cliff")
	assets.free()
	return {"trees": trees, "distant": distant, "grass": grass, "rocks": rocks, "boulder": boulder, "cliff": cliff}


func _decorate_landscape(scenery: Dictionary) -> void:
	# Each sector shares the seeded random stream. Keep its placement order stable.
	for sector_start in range(4, ceili(length), SCENERY_SECTOR_LENGTH):
		_place_sector_trees(sector_start, scenery.trees, scenery.distant)
		_place_sector_grass(sector_start, scenery.grass)
		_place_sector_rocks(sector_start, scenery.rocks, scenery.boulder)
	_place_cliff_outcrops(scenery.cliff)
	_build_jobs.append(_place_roadblocks.bind(scenery.boulder))


func _place_roadblocks(boulder: Mesh) -> void:
	var shape := boulder.create_convex_shape()
	for feature in features:
		if not feature.has("block_side"):
			continue
		var distance: float = feature.distance
		var side: float = feature.block_side
		var direction := tangent_at(distance).slide(Vector3.UP).normalized()
		var basis := Basis.looking_at(direction)
		# The inner boulder reaches the centerline. Two smaller rocks close the
		# rest of that lane, leaving a continuous passage on the indicated side.
		for index in 3:
			var lateral := lerpf(0.72, road_half_width + 0.10, float(index) / 2.0) * side
			var scale_factor := 1.48 if index == 0 else 1.24
			var position_on_road := _scenery_position(distance + index * 0.55, lateral)
			position_on_road.y -= 0.06
			var body := StaticBody3D.new()
			body.name = "Roadblock_%d_%d" % [roundi(distance), index]
			body.collision_layer = 1
			body.collision_mask = 0
			body.transform = Transform3D((basis * Basis(Vector3.UP, index * 0.46)).scaled(Vector3.ONE * scale_factor), position_on_road)
			body.add_to_group(&"roadblock")
			var collider := CollisionShape3D.new()
			collider.shape = shape
			body.add_child(collider)
			var model := MeshInstance3D.new()
			model.mesh = boulder
			body.add_child(model)
			add_child(body)
		var frame := _trackside_root(distance - 1.2)
		var marker_x := side * 1.4
		_box(frame, Vector3(0.12, 2.0, 0.12), Vector3(marker_x, 0.95, 0.0), _steel)
		var panel := _box(frame, Vector3(1.12, 0.72, 0.10), Vector3(marker_x, 1.9, 0.10), _yellow)
		_sign_text(panel, "←" if side > 0.0 else "→", Vector3(0.0, 0.0, 0.06), 0.47, Color("#202c31"))


func _place_sector_trees(sector_start: int, trees: Array[Mesh], impostors: Array[Mesh]) -> void:
	var roadside := [[], []]
	var forest := [[], []]
	var attempts: int = [132, 184, 62, 47, 75][stage_index]
	if stage_index == 4:
		attempts = roundi(lerpf(94.0, 12.0, smoothstep(0.30, 0.88, sector_start / length)))
	for attempt in attempts:
		var distance := _random_sector_distance(sector_start)
		var lateral := _random.randf_range(road_half_width + 3.8, 107.0)
		var side := -1.0 if attempt % 2 == 0 else 1.0
		var tree_position := _scenery_position(distance, lateral * side)
		if _on_access_road(tree_position):
			continue
		if stage_index != 0 and lateral > 20.0 and project(tree_position).y < road_half_width + 3.5:
			continue
		if stage_index == 3 and tree_position.y < BASIN_LAKE_LEVEL:
			continue
		var density := _terrain_noise.get_noise_2d(tree_position.x * 0.32, tree_position.z * 0.32)
		if lateral > 20.0 and density < -0.26:
			continue
		var variant := 0 if _random.randf() < 0.61 else 1
		var height := _random.randf_range(0.74, 1.34)
		var width := height * _random.randf_range(0.83, 1.15)
		var model_basis := _random_basis(Vector3(width, height, width))
		tree_position.y -= 0.09
		var placement := Transform3D(model_basis, tree_position)
		if lateral < 30.0:
			roadside[variant].append(placement)
			if lateral < 13.8:
				var trunk_center := tree_position + Vector3.UP * height * 0.70
				_add_cylinder_collision(trunk_center, width * 0.29, height * 1.55)
		else:
			forest[variant].append(placement)

	for i in trees.size():
		_place_multimesh(trees[i], roadside[i], "RoadsideFir", true, 0.0, FIR_DETAIL_DISTANCE)
		_place_multimesh(impostors[i], roadside[i], "RoadsideFirLOD", false, FIR_DETAIL_DISTANCE)
		_place_multimesh(impostors[i], forest[i], "DistantForest")


func _place_sector_grass(sector_start: int, grass: Array[Mesh]) -> void:
	var grass_batches := [[], [], [], []]
	var attempts: int = [252, 230, 122, 274, 159][stage_index]
	for attempt in attempts:
		var distance := _random_sector_distance(sector_start)
		var side := -1.0 if attempt % 2 == 0 else 1.0
		var lateral := lerpf(road_half_width + 0.35, 25.0, pow(_random.randf(), 2.4))
		var tuft := _scenery_position(distance, lateral * side)
		if _on_access_road(tuft):
			continue
		if stage_index != 0 and lateral > 12.0 and project(tuft).y < road_half_width + 0.25:
			continue
		if stage_index == 3 and tuft.y < BASIN_LAKE_LEVEL:
			continue
		tuft.y -= 0.025
		var height := _random.randf_range(0.58, 1.58)
		var width := _random.randf_range(0.65, 1.48)
		var variant := _random.randi_range(0, grass.size() - 1)
		var basis := _random_basis(Vector3(width, height, width))
		grass_batches[variant].append(Transform3D(basis, tuft))

	for i in grass.size():
		_place_multimesh(grass[i], grass_batches[i], "ScannedGrass", false, 0.0, 112.0)


func _place_sector_rocks(sector_start: int, rocks: Array[Mesh], boulder: Mesh) -> void:
	var rock_batches := [[], [], []]
	var boulders: Array[Transform3D] = []
	var attempts: int = [34, 23, 68, 18, 53][stage_index]
	for attempt in attempts:
		var distance := _random_sector_distance(sector_start)
		var side := -1.0 if attempt % 2 == 0 else 1.0
		var lateral := _random.randf_range(road_half_width + 1.65, 35.0)
		var position_on_bank := _scenery_position(distance, side * lateral)
		if _on_access_road(position_on_bank):
			continue
		if stage_index != 0 and lateral > 14.0 and project(position_on_bank).y < road_half_width + 1.5:
			continue
		var size := pow(_random.randf(), 2.1) * 1.15 + 0.14
		position_on_bank.y -= size * 0.14
		var rock_scale := Vector3(size * _random.randf_range(0.83, 1.42), size * 0.77, size)
		var placement := Transform3D(_random_basis(rock_scale), position_on_bank)
		if size > 0.99 and attempt % 7 == 1:
			boulders.append(placement)
		else:
			rock_batches[attempt % rocks.size()].append(placement)
		if size > 0.86 and lateral < 11.0:
			var collision_center := position_on_bank + Vector3.UP * size * 0.30
			_add_cylinder_collision(collision_center, size * 0.68, size * 0.83)

	for i in rocks.size():
		_place_multimesh(rocks[i], rock_batches[i], "MossyStones", false, 0.0, 174.0)
	_place_multimesh(boulder, boulders, "ScannedBoulders", true, 0.0, 164.0)


func _place_cliff_outcrops(cliff: Mesh) -> void:
	# Each outcrop entry gives distance along the road, lateral offset and scale.
	var sites := CLIFF_OUTCROPS
	match stage_index:
		1:
			sites = [Vector3(1020.0, -47.0, 8.5), Vector3(1450.0, 43.0, 7.0)]
		2:
			sites = [Vector3(185.0, -26.0, 10.5), Vector3(358.0, 24.0, 9.0), Vector3(528.0, -34.0, 12.0),
				Vector3(721.0, 30.0, 11.5), Vector3(910.0, -29.0, 10.0), Vector3(1080.0, 23.0, 9.3),
				Vector3(1310.0, -34.0, 13.0), Vector3(1470.0, 26.0, 11.0), Vector3(1620.0, 32.0, 9.5)]
		3:
			sites = [Vector3(1250.0, -59.0, 8.4)]
		4:
			sites = [Vector3(260.0, 35.0, 10.0), Vector3(580.0, 31.0, 11.5), Vector3(830.0, 27.0, 11.0),
				Vector3(1110.0, 33.0, 13.5), Vector3(1380.0, 31.0, 10.4), Vector3(1630.0, 25.0, 12.8)]
	for site in sites:
		var scale_factor := site.z
		var position_on_slope := _scenery_position(site.x * length / 1780.0 if stage_index != 0 else site.x, site.y)
		position_on_slope.y -= 0.48 * scale_factor
		var placement := Transform3D(_random_basis(Vector3.ONE * scale_factor), position_on_slope)
		_build_jobs.append(_commit_cliff.bind(cliff, placement))


func _commit_cliff(cliff: Mesh, placement: Transform3D) -> void:
	var outcrop := MeshInstance3D.new()
	outcrop.name = "ScannedCliff"
	outcrop.mesh = cliff
	outcrop.transform = placement
	outcrop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outcrop)


func _random_sector_distance(sector_start: int) -> float:
	return minf(length, sector_start + _random.randf_range(0.0, SCENERY_SECTOR_LENGTH - 1.0))


func _scenery_position(distance: float, offset: float) -> Vector3:
	var direction := tangent_at(distance)
	var right := Vector3(-direction.z, 0.0, direction.x).normalized()
	var point := sample_at(distance) + right * offset
	point.y = ground_height(point.x, point.z)
	return point


func _add_cylinder_collision(center: Vector3, radius: float, height: float) -> void:
	_build_jobs.append(_commit_cylinder_collision.bind(center, radius, height))


func _commit_cylinder_collision(center: Vector3, radius: float, height: float) -> void:
	var obstacle := StaticBody3D.new()
	obstacle.position = center
	obstacle.collision_layer = 1
	obstacle.collision_mask = 0
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	var collider := CollisionShape3D.new()
	collider.shape = cylinder
	obstacle.add_child(collider)
	add_child(obstacle)


func _box(parent: Node3D, box_size: Vector3, offset: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	node.position = offset
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	return node


func _sign_text(parent: Node3D, content: String, offset: Vector3, size: float, tint: Color) -> void:
	var label := Label3D.new()
	label.text = content
	label.font_size = 64
	label.pixel_size = size / 64.0
	label.modulate = tint
	label.outline_size = 0
	label.position = offset
	label.no_depth_test = false
	label.double_sided = false
	parent.add_child(label)


func _trackside_root(distance: float) -> Node3D:
	var frame := Node3D.new()
	var direction := tangent_at(distance)
	frame.position = sample_at(distance)
	frame.basis = Basis.looking_at(Vector3(direction.x, 0.0, direction.z))
	add_child(frame)
	return frame


func _build_event() -> void:
	var subtitle := "%s    /    STAGE  %02d" % [String(STAGE_NAMES[stage_index]).to_upper(), stage_index + 1]
	_build_gate(21.0, "START", subtitle)
	_build_gate(length - 12.0, "FINISH", subtitle)
	_build_start_camp()
	if stage_index == 0:
		for distance in [238.0, 334.0, 490.0, 630.0, 755.0, 901.0, 1089.0, 1255.0, 1423.0, 1540.0]:
			_build_warning(distance)
	else:
		var last_warning := 0.0
		for cursor in range(130, floori(length) - 65, 16):
			var before := tangent_at(cursor)
			var ahead := tangent_at(cursor + 31.0)
			if cursor - last_warning > 85.0 and absf(Vector2(before.x, before.z).angle_to(Vector2(ahead.x, ahead.z))) > 0.21:
				_build_warning(cursor)
				last_warning = cursor
	for feature in features:
		_build_feature_warning(feature)


func _build_gate(distance: float, title: String, subhead: String) -> void:
	var frame := _trackside_root(distance)
	frame.name = title.capitalize() + "Gantry"
	for side in [-1.0, 1.0]:
		var x: float = side * 5.94
		_box(frame, Vector3(0.22, 5.51, 0.24), Vector3(x, 2.56, 0.0), _steel)
		_box(frame, Vector3(0.66, 0.28, 0.82), Vector3(x, 0.15, 0.0), _steel)
		_box(frame, Vector3(0.23, 1.86, 0.25), Vector3(x, 1.30, 0.0), _yellow)
		_box(frame, Vector3(0.31, 0.61, 0.33), Vector3(x, 3.98, 0.0), _white)
		_box(frame, Vector3(0.20, 0.11, 1.26), Vector3(x, 4.13, 0.0), _steel)
	var fascia := _box(frame, Vector3(12.30, 1.20, 0.35), Vector3(0.0, 4.92, 0.0), _steel)
	_box(frame, Vector3(12.30, 0.09, 0.36), Vector3(0.0, 4.36, 0.0), _yellow)
	_box(frame, Vector3(2.40, 1.08, 0.02), Vector3(-4.89, 4.93, 0.181), _yellow)
	_box(frame, Vector3(2.40, 1.08, 0.02), Vector3(4.89, 4.93, 0.181), _yellow)
	_sign_text(fascia, "NORTHLINE", Vector3(0.0, 0.17, 0.185), 0.54, Color("#f7eed3"))
	_sign_text(fascia, subhead, Vector3(0.0, -0.28, 0.185), 0.20, Color("#f4c64a"))
	_sign_text(fascia, title, Vector3(-4.89, 0.0, 0.193), 0.42, Color("#202c31"))
	_sign_text(fascia, "RALLY", Vector3(4.89, 0.0, 0.193), 0.42, Color("#202c31"))


func _build_start_camp() -> void:
	var base := _trackside_root(14.0)
	for orientation in [-1.0, 1.0]:
		var side: float = orientation
		for row in range(4):
			var x := side * 6.43
			var z := 9.5 - row * 3.45
			_box(base, Vector3(0.10, 1.05, 0.10), Vector3(x, 0.48, z), _steel)
			if row < 3:
				_box(base, Vector3(0.028, 0.092, 3.44), Vector3(x, 0.89, z - 1.73), _yellow)
		var panel := _box(base, Vector3(1.57, 0.64, 0.09), Vector3(side * 7.7, 0.73, -3.5), _steel)
		var stage_title := String(STAGE_NAMES[stage_index]).to_upper()
		var title_size := minf(0.23, 1.95 / stage_title.length())
		_sign_text(panel, stage_title, Vector3(0.0, 0.0, 0.049), title_size, Color("#f4c64a"))


func _build_feature_warning(feature: Dictionary) -> void:
	var frame := _trackside_root(float(feature.distance) - (43.0 if feature.has("block_side") else 29.0))
	var x := road_half_width + 1.5
	var position_on_bank := frame.transform * Vector3(x, 0.0, 0.0)
	var base := ground_height(position_on_bank.x, position_on_bank.z) - frame.position.y
	_box(frame, Vector3(0.10, 1.58, 0.10), Vector3(x, base + 0.74, 0.0), _steel)
	var panel := _box(frame, Vector3(1.24, 0.68, 0.09), Vector3(x, base + 1.47, 0.0), _yellow)
	var label: String = {"jump": "JUMP", "pit": "DIP", "water_pit": "WATER", "puddle": "WET",
		"downhill": "DESCENT", "uphill": "ASCENT", "keep_left": "ROCKS ←", "keep_right": "ROCKS →"}[feature.kind]
	_sign_text(panel, label, Vector3(0.0, 0.0, 0.05), 0.17, Color("#202c31"))


func _build_warning(distance: float) -> void:
	var frame := _trackside_root(distance)
	var heading := tangent_at(distance)
	var ahead := tangent_at(distance + 31.0)
	var direction := -1.0 if heading.cross(ahead).y > 0.0 else 1.0
	var x := -direction * (road_half_width + 1.45)
	var offset := frame.transform * Vector3(x, 0.0, 0.0)
	var base := ground_height(offset.x, offset.z) - frame.position.y
	_box(frame, Vector3(0.10, 1.43, 0.10), Vector3(x, base + 0.65, 0.0), _steel)
	var panel := _box(frame, Vector3(0.92, 0.56, 0.075), Vector3(x, base + 1.29, 0.0), _steel)
	for arm in [-1.0, 1.0]:
		var y: float = arm * 0.095
		var arrow := _box(panel, Vector3(0.29, 0.061, 0.026), Vector3(direction * 0.10, y, 0.045), _yellow)
		arrow.rotation.z = -arm * direction * 0.69
