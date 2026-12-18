extends "res://tests/smoke.gd"

const Stage := preload("res://scripts/rally_stage.gd")


func _run() -> void:
	game = MAIN.instantiate()
	game.record_path = OS.get_temp_dir().path_join("northline-stages-test-%d.cfg" % OS.get_process_id())
	var previous_records := ConfigFile.new()
	for index in range(1, Stage.STAGE_IDS.size()):
		previous_records.set_value(Stage.STAGE_IDS[index], "best_seconds", 45.0)
		previous_records.set_value(Stage.STAGE_IDS[index] + "_v2", "best_seconds", 55.0)
		previous_records.set_value(Stage.STAGE_IDS[index] + "_v3", "best_seconds", 65.0)
	_check(previous_records.save(game.record_path) == OK, "Seed records from the previous route layouts")
	root.add_child(game)
	_check_pending_selection()
	var visited: Array[Stage] = []
	for index in Stage.STAGE_IDS.size():
		if index > 0:
			game._command(&"stage_next")
			var deadline := Time.get_ticks_msec() + 30000
			while game.stage_index != index and Time.get_ticks_msec() < deadline:
				await process_frame
			if game.stage_index != index:
				_check(false, "Stage %d preparation completes" % (index + 1))
				game._quit_game(1)
				return
		await _frames(3)
		_check(game.stage_index == index and game.gates.size() == 5, "Select stage %d from the menu" % (index + 1))
		visited.append(game.stage)
		_check_road_geometry()
		_check_full_width_obstacles()
		if index == 0:
			continue
		_check_technical_layout()
		_check_macro_layout()
		_check_landscape_seams()
		_check_roadblocks()
		if index == 4:
			await _check_shortcut_recovery()
		_check(game.best_time == 0.0 and not game.ghost.has_replay(), "Redesigned route starts its own record table")
		await _check_stage_drive()
		game._go_to_menu()
	for index in Stage.STAGE_IDS.size():
		game.hud.buttons[&"stage_next"].pressed.emit()
		_check(game.stage == visited[index] and game.stage_index == index and not game.hud._stage_loading,
			"Cached stage %d is reused immediately, including wraparound" % (index + 1))
		_check(game._stage_cache.all(func(candidate: Stage) -> bool:
			return candidate.is_inside_tree() == (candidate == game.stage)),
			"Only the selected stage contributes scenery and collisions")
		if index > 0:
			_check(game.best_time > 0.0 and game.ghost.has_replay(), "Cached stage restores its own record and ghost")
		await _frames(3)
	var saved := ConfigFile.new()
	_check(saved.load(game.record_path) == OK, "Load the stage records")
	for index in range(1, Stage.STAGE_IDS.size()):
		_check(is_equal_approx(float(saved.get_value(Stage.STAGE_IDS[index], "best_seconds", 0.0)), 45.0)
			and is_equal_approx(float(saved.get_value(Stage.STAGE_IDS[index] + "_v2", "best_seconds", 0.0)), 55.0)
			and is_equal_approx(float(saved.get_value(Stage.STAGE_IDS[index] + "_v3", "best_seconds", 0.0)), 65.0)
			and float(saved.get_value(Stage.RECORD_SECTIONS[index], "best_seconds", 0.0)) > 0.0,
			"Old and redesigned stage %d records are both preserved" % (index + 1))
	DirAccess.remove_absolute(game.record_path)
	print("Stage design test failures: %d" % failures)
	game._quit_game(1 if failures else 0)


func _check_pending_selection() -> void:
	var initial := game.stage
	game.hud.buttons[&"stage_next"].pressed.emit()
	_check(game.stage == initial and game.hud._stage_index == 1 and game.hud._stage_loading
		and game.hud.buttons[&"primary"].disabled and game.hud.route_length == game._stage_cache[1].length,
		"An uncached selection immediately updates the name and map and shows preparation")
	game._command(&"primary")
	_check(game.phase == Rally.Phase.MENU, "A pending stage cannot start the previous course")
	game.hud.buttons[&"stage_next"].pressed.emit()
	_check(game.hud._stage_index == 2, "The menu accepts another selection during preparation")
	game._command(&"settings")
	_check(game.phase == Rally.Phase.SETTINGS, "Settings remain accessible during preparation")
	game._command(&"back")
	game.hud.buttons[&"stage_prev"].pressed.emit()
	game.hud.buttons[&"stage_prev"].pressed.emit()
	_check(game.stage == initial and game.hud._stage_index == 0 and not game.hud._stage_loading
		and not game.hud.buttons[&"primary"].disabled, "Returning to the cached stage cancels the pending selection")


func _check_road_geometry() -> void:
	var space := game.stage.get_world_3d().direct_space_state
	var max_gap := 0.0
	var projection_error := 0.0
	var misses := 0
	for distance in range(40, floori(game.stage.length) - 30, 31):
		if game.stage.features.any(func(feature: Dictionary) -> bool:
			return feature.has("block_side") and absf(float(feature.distance) - distance) < 5.0):
			continue
		for offset in [-game.stage.road_half_width, 0.0, game.stage.road_half_width]:
			var point := _road_probe(distance, offset)
			var expected := game.stage.ground_height(point.x, point.z)
			projection_error = maxf(projection_error, absf(game.stage.project(point).x - distance))
			var query := PhysicsRayQueryParameters3D.create(Vector3(point.x, expected + 4.0, point.z),
				Vector3(point.x, expected - 4.0, point.z), 1)
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				misses += 1
			else:
				max_gap = maxf(max_gap, absf(hit.position.y - expected))
	_check(misses == 0 and max_gap < 0.25 and projection_error < 0.75,
		"Stage %d: both road edges and center are solid (gap %.3f m, projection error %.2f m)" %
		[game.stage_index + 1, max_gap, projection_error])


func _check_technical_layout() -> void:
	var turns := game.pace_notes.filter(func(note) -> bool: return note.kind == "turn").size()
	var longest_straight := 0
	var straight := 0
	for distance in range(55, floori(game.stage.length) - 55, 8):
		var before := game.stage.tangent_at(distance - 20.0).slide(Vector3.UP)
		var after := game.stage.tangent_at(distance + 20.0).slide(Vector3.UP)
		straight = straight + 8 if rad_to_deg(before.angle_to(after)) < 10.0 else 0
		longest_straight = maxi(longest_straight, straight)
	var obstacles := game.stage.features.filter(func(feature: Dictionary) -> bool:
		return feature.has("depth") or feature.has("block_side")).size()
	_check(turns >= 20 and longest_straight <= 56 and obstacles >= 18,
		"Stage %d: %d turns, longest low-curvature section %d m, %d physical obstacles" %
		[game.stage_index + 1, turns, longest_straight, obstacles])


func _check_macro_layout() -> void:
	var route := game.stage.points
	var bounds := Rect2(Vector2(route[0].x, route[0].z), Vector2.ZERO)
	var northward := 0.0
	var southward := 0.0
	var samples := PackedVector3Array()
	for index in range(1, route.size()):
		bounds = bounds.expand(Vector2(route[index].x, route[index].z))
		var change := route[index].z - route[index - 1].z
		northward += maxf(-change, 0.0)
		southward += maxf(change, 0.0)
	for distance in range(0, floori(game.stage.length), 20):
		samples.append(game.stage._base_sample(distance))
	var separation := INF
	for first in samples.size():
		for second in range(first + 10, samples.size()):
			var a := Vector2(samples[first].x, samples[first].z)
			var b := Vector2(samples[second].x, samples[second].z)
			separation = minf(separation, a.distance_to(b))
	_check(bounds.size.x > 400.0 and bounds.size.y > 400.0 and northward > 180.0 and southward > 180.0
		and separation > 60.0, "Stage %d: %.0f × %.0f m plan, north/south %.0f/%.0f m, nonlocal clearance %.0f m" %
		[game.stage_index + 1, bounds.size.x, bounds.size.y, northward, southward, separation])
	_check(game.stage._access_roads.size() >= 1, "Stage %d: closed access-road junctions" % (game.stage_index + 1))


func _check_landscape_seams() -> void:
	var missing := 0
	var intrusions := 0
	var gap := 0.0
	for distance in range(40, floori(game.stage.length) - 30, 17):
		for side in [-1.0, 1.0]:
			var outer := _road_probe(distance, side * 20.3)
			if not is_finite(game.stage._field_height(outer.x, outer.z)):
				missing += 1
	# Compare coincident boundary vertices. On a mountain terrace a steep bank
	# is intentional, so comparing heights half a metre apart measures its
	# slope, rather than whether the two meshes actually meet.
	for row in range(0, game.stage._rows.size(), 9):
		for side in [-1.0, 1.0]:
			var edge := game.stage._ribbon_vertex(row, side * game.stage._road_columns[-1])
			var height := game.stage._field_height(edge.x, edge.z)
			if not is_finite(height):
				missing += 1
			else:
				gap = maxf(gap, absf(edge.y - height))
	for distance in range(4, floori(game.stage.length) - 4, 4):
		for side in [-1.0, 0.0, 1.0]:
			var point := _road_probe(distance, side * game.stage.road_half_width)
			if is_finite(game.stage._field_height(point.x, point.z)):
				intrusions += 1
	_check(missing == 0 and intrusions == 0 and gap < 0.04,
		"Stage %d: surrounding terrain joins the road (missing %d, intrusions %d, seam %.2f m)" %
		[game.stage_index + 1, missing, intrusions, gap])


func _check_shortcut_recovery() -> void:
	game._command(&"primary")
	await _frames(185)
	var start := game.distance_along
	var far := game.stage.length * 0.5
	game.car.reset_at(game.stage.sample_at(far), game.stage.tangent_at(far))
	await _frames(4)
	_check(absf(game.distance_along - start) < 2.0 and game.next_gate == 0,
		"Crossing directly onto a different terrace cannot advance progress")
	await _frames(125)
	_check(is_equal_approx(game.penalty, 3.0) and absf(game.distance_along - start) < 5.0,
		"Wrong-route recovery returns to the last legitimate stretch")
	game._go_to_menu()


func _check_roadblocks() -> void:
	var space := game.stage.get_world_3d().direct_space_state
	var count := 0
	var clear := true
	for feature in game.stage.features:
		if not feature.has("block_side"):
			continue
		count += 1
		var distance: float = feature.distance
		var side: float = feature.block_side
		var blocked := _road_probe(distance, side * 0.72)
		blocked.y = game.stage.ground_height(blocked.x, blocked.z)
		var blocked_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(blocked + Vector3.UP * 4.0, blocked - Vector3.UP, 1))
		var passage := _road_probe(distance, -side * game.stage.road_half_width * 0.63)
		passage.y = game.stage.ground_height(passage.x, passage.z)
		var passage_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(passage + Vector3.UP * 4.0, passage - Vector3.UP, 1))
		if blocked_hit.is_empty() or not blocked_hit.collider.is_in_group(&"roadblock") or passage_hit.is_empty() or passage_hit.collider.is_in_group(&"roadblock"):
			clear = false
		if game.stage.safe_recovery_distance(distance + 1.0) >= distance - 6.0:
			clear = false
	_check(count >= 7 and clear, "Stage %d: %d collidable lane obstructions leave a safe passage and recovery point" %
		[game.stage_index + 1, count])


func _check_full_width_obstacles() -> void:
	for feature in game.stage.features:
		if feature.kind != "jump" and feature.kind != "water_pit":
			continue
		var center: float = feature.distance
		var mesh := game.stage.get_node_or_null("RoadWater_%d" % roundi(center)) as MeshInstance3D
		var covered := true
		for relative in [-1.0, 0.0, 1.0]:
			var distance: float = center + relative
			for fraction in [-1.0, -0.8, -0.4, 0.0, 0.4, 0.8, 1.0]:
				var lateral: float = game.stage.road_half_width * fraction
				var point := _road_probe(distance, lateral)
				if feature.kind == "jump":
					covered = covered and is_equal_approx(game.stage._feature_height(distance, lateral),
						game.stage._feature_height(distance, 0.0))
				else:
					point.y = game.stage.ground_height(point.x, point.z)
					covered = covered and game.stage.is_wet_at(point + Vector3.UP * 0.05) and _water_covers(mesh, point)
		_check(covered, "Stage %d: %s at %.0f m covers the full drivable road width" %
			[game.stage_index + 1, feature.kind, center])


func _road_probe(distance: float, lateral: float) -> Vector3:
	var forward := game.stage.tangent_at(distance)
	return game.stage._base_sample(distance) + Vector3(-forward.z, 0.0, forward.x).normalized() * lateral


func _water_covers(mesh: MeshInstance3D, point: Vector3) -> bool:
	if mesh == null:
		return false
	var vertices: PackedVector3Array = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var p := Vector2(point.x, point.z)
	for index in range(0, vertices.size(), 3):
		var a := Vector2(vertices[index].x, vertices[index].z)
		var b := Vector2(vertices[index + 1].x, vertices[index + 1].z)
		var c := Vector2(vertices[index + 2].x, vertices[index + 2].z)
		if Geometry2D.point_is_inside_triangle(p, a, b, c):
			return true
	return false


func _check_stage_drive() -> void:
	top_speed = 0.0
	largest_road_offset = 0.0
	worst_contact_gap = 0
	longest_jump = 0
	wet_ticks = 0
	game._command(&"primary")
	await _frames(185)
	await _drive_stage()
	_check(game.phase == Rally.Phase.FINISHED and game.next_gate == game.gates.size() and game.penalty == 0.0,
		"Stage %d: drive from start to finish without recovery" % (game.stage_index + 1))
	_check(largest_road_offset <= game.stage.road_half_width and worst_contact_gap < 12,
		"Stage %d: stays on the road and grounded through ordinary terrain" % (game.stage_index + 1))
	if game.stage.features.any(func(feature: Dictionary) -> bool: return feature.kind == "jump"):
		_check(longest_jump >= 3 and longest_jump < 90, "Ramps launch and land safely")
	if game.stage.features.any(func(feature: Dictionary) -> bool: return feature.kind == "water_pit"):
		_check(wet_ticks > 0, "Water crossings activate wet handling")
	_check(game.best_time > 0.0 and game.ghost.has_replay(), "Finished route saves a new ghost")
	_check(game.spoken_notes.count(1) == game.pace_notes.size(), "Every pace note is announced during the stage with voice pacing")
	print("  %.1f m | %.2f s | %.1f km/h | lateral %.2f m | jump %d ticks | wet %d ticks" %
		[game.stage.length, game.elapsed, top_speed, largest_road_offset, longest_jump, wet_ticks])
