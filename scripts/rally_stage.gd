extends Node3D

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
const ROAD_COLUMNS: Array[float] = [
	-20.0, -13.0, -9.0, -6.2, -5.2, -4.1, -2.8, -1.4,
	0.0, 1.4, 2.8, 4.1, 5.2, 6.2, 9.0, 13.0, 20.0,
]
const STRIP_LIMIT := 480.0
const RUNUP := 38.0
const RUNOFF := 55.0
const CHUNK_ROWS := 30
const SIDE_OFFSETS: Array[float] = [0.0, 5.0, 10.0, 16.0, 24.0, 36.0, 50.0, 67.0, 84.0]
const SCENERY_SECTOR_LENGTH := 92
const FIR_DETAIL_DISTANCE := 110.0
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

var _rows := PackedVector3Array()
var _row_right := PackedVector3Array()
var _row_distance := PackedFloat32Array()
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


func _ready() -> void:
	_prepare_route()
	_prepare_materials()
	_relief = ALPINE_RELIEF.get_image()
	_random.seed = 7203
	_terrain_noise.seed = 5112
	_terrain_noise.frequency = 0.023
	_terrain_noise.fractal_octaves = 3
	_ridge_noise.seed = 2304
	_ridge_noise.frequency = 0.0034
	_ridge_noise.fractal_octaves = 4
	_build_terrain()
	_build_horizon()
	_decorate_landscape()
	_build_event()


func sample_at(distance: float) -> Vector3:
	var distance_on_route := clampf(distance, 0.0, length)
	var index := _segment_at_distance(distance_on_route)
	var fraction := inverse_lerp(distances[index], distances[index + 1], distance_on_route)
	return points[index].lerp(points[index + 1], fraction)


func tangent_at(distance: float) -> Vector3:
	return (sample_at(distance + 2.0) - sample_at(distance - 2.0)).normalized()


func project(position: Vector3) -> Vector2:
	var location := _project_rows(position.x, position.z)
	return Vector2(clampf(location.x, 0.0, length), absf(location.y))


func ground_height(x: float, z: float) -> float:
	var row := _row_for_z(z)
	if absf(x - _rows[row].x) > 115.0 or z > _rows[0].z + 6.0 or z < _rows[-1].z - 6.0:
		return _outer_height(x, z)
	var location := _project_rows(x, z)
	return _height(x, z, location.x, location.y, location.z)


func update_car_contact(pose: Transform3D) -> void:
	var center := pose.origin
	var car_right := Vector2(pose.basis.x.x, pose.basis.x.z).normalized()
	var footprint := Vector4(center.x, center.z, car_right.x, car_right.y)
	var clearance := center.y - ground_height(center.x, center.z)
	var strength := 1.0 - smoothstep(0.10, 0.48, clearance)
	if footprint == _contact_pose and strength == _contact_strength:
		return
	_contact_pose = footprint
	_contact_strength = strength
	_road_material.set_shader_parameter("car_contact_pose", footprint)
	_road_material.set_shader_parameter("car_contact_strength", strength)
	_field_material.set_shader_parameter("car_contact_pose", footprint)
	_field_material.set_shader_parameter("car_contact_strength", strength)


func _prepare_route() -> void:
	var last := WAYPOINTS[0]
	for i in range(WAYPOINTS.size() - 1):
		var p0 := WAYPOINTS[maxi(i - 1, 0)]
		var p1 := WAYPOINTS[i]
		var p2 := WAYPOINTS[i + 1]
		var p3 := WAYPOINTS[mini(i + 2, WAYPOINTS.size() - 1)]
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
	length += last.distance_to(WAYPOINTS[-1])
	points.append(WAYPOINTS[-1])
	distances.append(length)

	var first_tangent := tangent_at(0.0)
	for i in range(15, 0, -1):
		var behind := -RUNUP * i / 15.0
		_rows.append(points[0] + first_tangent * behind)
		_row_distance.append(behind)
	_rows.append_array(points)
	_row_distance.append_array(distances)
	var last_tangent := tangent_at(length)
	for i in range(1, 22):
		var ahead := RUNOFF * i / 21.0
		_rows.append(points[-1] + last_tangent * ahead)
		_row_distance.append(length + ahead)

	for i in range(_rows.size()):
		var direction := _rows[mini(i + 1, _rows.size() - 1)] - _rows[maxi(i - 1, 0)]
		_row_right.append(Vector3(-direction.z, 0.0, direction.x).normalized())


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
	_road_material = _field_material.duplicate()
	_road_material.set_shader_parameter("road_corridor", true)
	_mountain_material = _field_material.duplicate()
	_mountain_material.set_shader_parameter("highland", true)
	_steel = _mat(Color("#202c31"))
	_yellow = _mat(Color("#f4c64a"))
	_white = _mat(Color("#f1e9d4"))


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.88
	return mat


func _height(x: float, z: float, distance: float, lateral: float, altitude: float) -> float:
	var road_offset := clampf(lateral, -6.1, 6.1)
	var crossfall := sin(distance * 0.025) * 0.024
	var crown := -0.083 * pow(absf(road_offset) / road_half_width, 1.55)
	var paved := altitude + crossfall * road_offset + crown
	var berm_distance := maxf(0.0, absf(lateral) - road_half_width)
	var bank := smoothstep(0.0, 8.0, berm_distance)
	var sheltered := (_terrain_noise.get_noise_2d(x, z) * 3.2 + 0.45) * bank
	var ditch := -0.53 * sin(smoothstep(0.0, 7.5, berm_distance) * PI)
	return lerpf(paved + sheltered + ditch, _outer_height(x, z), smoothstep(10.0, 40.0, berm_distance))


func _outer_height(x: float, z: float) -> float:
	var right := smoothstep(46.0, 430.0, x)
	var left := smoothstep(61.0, 460.0, -x)
	var valley := 8.0 + 37.0 * smoothstep(80.0, 1320.0, -z)
	var ridge := _ridge_noise.get_noise_2d(x, z)
	var soil := _terrain_noise.get_noise_2d(x, z)
	return valley + right * (73.0 + ridge * 65.0) + left * (42.0 + ridge * 56.0) + soil * 5.0


func _ribbon_vertex(row: int, lateral: float) -> Vector3:
	var middle := _rows[row]
	var vertex := middle + _row_right[row] * lateral
	vertex.y = _height(vertex.x, vertex.z, _row_distance[row], lateral, middle.y)
	return vertex


func _side_vertex(row: int, column: int, side: int) -> Vector3:
	var lateral := ROAD_COLUMNS[-1] * side
	var start := _ribbon_vertex(row, lateral)
	if column == 0:
		return start
	if column < SIDE_OFFSETS.size():
		var offset := SIDE_OFFSETS[column]
		var x := start.x + offset * side
		var z := lerpf(start.z, _rows[row].z, smoothstep(0.0, 42.0, offset))
		return Vector3(x, ground_height(x, z), z)
	var fraction := float(column - SIDE_OFFSETS.size() + 1) / 16.0
	var x := lerpf(start.x + SIDE_OFFSETS[-1] * side, STRIP_LIMIT * side, fraction)
	var z := _rows[row].z
	return Vector3(x, _outer_height(x, z), z)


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
			for lateral in ROAD_COLUMNS:
				route.set_uv(Vector2(lateral, _row_distance[row]))
				route.add_vertex(_ribbon_vertex(row, lateral))
			for column in range(25):
				west.add_vertex(_side_vertex(row, 24 - column, -1))
				east.add_vertex(_side_vertex(row, column, 1))
		_grid_indices(route, ROAD_COLUMNS.size(), last + 1 - first)
		_grid_indices(west, 25, last + 1 - first)
		_grid_indices(east, 25, last + 1 - first)
		_commit_ground(route, _road_material, true)
		_commit_ground(west, _field_material, true)
		_commit_ground(east, _field_material, true)


func _commit_ground(tool: SurfaceTool, mat: Material, has_collision: bool) -> void:
	tool.generate_normals()
	var mesh := tool.commit()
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
		clampf(inverse_lerp(-3400.0, 102.0, z), 0.0, 1.0))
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
	_build_highlands(-1880.0, -STRIP_LIMIT, 102.0, -2930.0)
	_build_highlands(STRIP_LIMIT, 1820.0, 100.0, -2950.0)
	_build_highlands(-STRIP_LIMIT, STRIP_LIMIT, _rows[-1].z, -3400.0)

	# Backfill behind the starting grid so the rear camera sees a continuous slope.
	var tool := _begin_surface()
	for row in range(8):
		var z := lerpf(230.0, _rows[0].z, row / 7.0)
		for column in range(49):
			var x := lerpf(-STRIP_LIMIT, STRIP_LIMIT, column / 48.0)
			var h := lerpf(_outer_height(x, z), ground_height(x, z), smoothstep(35.0, 0.0, z - _rows[0].z))
			tool.add_vertex(Vector3(x, h - 0.03, z))
	_grid_indices(tool, 49, 8)
	_commit_ground(tool, _field_material, false)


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
	_commit_ground(tool, _mountain_material, false)


func _random_basis(scale_factor: Vector3) -> Basis:
	return Basis(Vector3.UP, _random.randf_range(0.0, TAU)).scaled(scale_factor)


func _place_multimesh(mesh: Mesh, transforms: Array, label: String,
		casts_shadows := false, range_begin := 0.0, range_end := 0.0) -> void:
	if transforms.is_empty():
		return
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


func _decorate_landscape() -> void:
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

	# Each sector shares the seeded random stream. Keep its placement order stable.
	for sector_start in range(4, ceili(length), SCENERY_SECTOR_LENGTH):
		_place_sector_trees(sector_start, trees, distant)
		_place_sector_grass(sector_start, grass)
		_place_sector_rocks(sector_start, rocks, boulder)
	_place_cliff_outcrops(cliff)


func _place_sector_trees(sector_start: int, trees: Array[Mesh], impostors: Array[Mesh]) -> void:
	var roadside := [[], []]
	var forest := [[], []]
	for attempt in 132:
		var distance := _random_sector_distance(sector_start)
		var lateral := _random.randf_range(8.9, 107.0)
		var side := -1.0 if attempt % 2 == 0 else 1.0
		var tree_position := _scenery_position(distance, lateral * side)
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
	for attempt in 252:
		var distance := _random_sector_distance(sector_start)
		var side := -1.0 if attempt % 2 == 0 else 1.0
		var lateral := lerpf(5.45, 25.0, pow(_random.randf(), 2.4))
		var tuft := _scenery_position(distance, lateral * side)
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
	for attempt in 34:
		var distance := _random_sector_distance(sector_start)
		var side := -1.0 if attempt % 2 == 0 else 1.0
		var lateral := _random.randf_range(6.75, 35.0)
		var position_on_bank := _scenery_position(distance, side * lateral)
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
	for site in CLIFF_OUTCROPS:
		var outcrop := MeshInstance3D.new()
		outcrop.name = "ScannedCliff"
		outcrop.mesh = cliff
		var scale_factor := site.z
		var position_on_slope := _scenery_position(site.x, site.y)
		position_on_slope.y -= 0.48 * scale_factor
		outcrop.transform = Transform3D(_random_basis(Vector3.ONE * scale_factor), position_on_slope)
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
	_build_gate(21.0, "START", "HIGH  PASS    /    STAGE  01")
	_build_gate(length - 12.0, "FINISH", "HIGH  PASS    /    STAGE  01")
	_build_start_camp()
	for distance in [238.0, 334.0, 490.0, 630.0, 755.0, 901.0, 1089.0, 1255.0, 1423.0, 1540.0]:
		_build_warning(distance)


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
		_sign_text(panel, "HIGH PASS", Vector3(0.0, 0.0, 0.049), 0.23, Color("#f4c64a"))


func _build_warning(distance: float) -> void:
	var frame := _trackside_root(distance)
	var heading := tangent_at(distance)
	var ahead := tangent_at(distance + 31.0)
	var direction := -1.0 if heading.cross(ahead).y > 0.0 else 1.0
	var x := -direction * 6.55
	var offset := frame.to_global(Vector3(x, 0.0, 0.0))
	var base := ground_height(offset.x, offset.z) - frame.position.y
	_box(frame, Vector3(0.10, 1.43, 0.10), Vector3(x, base + 0.65, 0.0), _steel)
	var panel := _box(frame, Vector3(0.92, 0.56, 0.075), Vector3(x, base + 1.29, 0.0), _steel)
	for arm in [-1.0, 1.0]:
		var y: float = arm * 0.095
		var arrow := _box(panel, Vector3(0.29, 0.061, 0.026), Vector3(direction * 0.10, y, 0.045), _yellow)
		arrow.rotation.z = -arm * direction * 0.69
