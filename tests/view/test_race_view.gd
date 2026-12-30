extends TestCase

const FRAME := 1.0 / 60.0

var _view: RaceView


func before_each() -> void:
	await tree.process_frame


func after_each() -> void:
	if _view != null:
		_view.queue_free()
		await tree.process_frame


func test_sample_race_matches_the_shared_shapes() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	check_shape("race_setup", race.setup)
	for t: float in [0.0, 30.0, 200.0]:
		check_shape("race_state", race.state(t))


func test_every_track_and_camera_can_be_shown() -> void:
	for file in DirAccess.get_files_at("res://data/tracks"):
		var race := SampleRace.new(SampleRace.real_track(file.get_basename()))
		_open(race)
		for camera: String in RaceCamera.MODES:
			_view.set_camera(camera)
			for i in 3:
				_view.show_state_after(race.state(30.0 + i * FRAME), FRAME)
			var pose := _camera().global_transform
			check(pose.is_finite() and pose.basis.determinant() > 0.5, "%s %s camera is broken" % [file, camera])
		_view.free()


## The whole way through a stop, including the pit lane's joins with the road.
func test_cars_move_smoothly_through_a_pit_stop() -> void:
	for id: String in ["cinder_quay", "narrowgate"]:
		var race := SampleRace.new(SampleRace.real_track(id))
		race.stops[2] = 1
		_open(race)
		var car: String = race.setup["entries"][2]["car_id"]
		var seen := {}
		var before := Vector3.INF
		var t := 1.0
		while t < 110.0:
			var state := race.state(t)
			for one: Dictionary in state["cars"]:
				if one["car_id"] == car:
					seen[one["status"]] = true
			_fleet().show_cars(state["cars"], t, FRAME)
			var now := _fleet().place_of(car).origin
			if before.is_finite():
				check(now.distance_to(before) < 1.9, "%s: jumped %.1f m at %.2f s" % [id, now.distance_to(before), t])
			before = now
			t += FRAME
		check(seen.has("pit_box") and seen.has("pit_lane"), "the car never stopped")
		_view.free()


## The race may call a car "pit_lane" a moment before it reaches the entry.
func test_a_car_told_to_pit_early_stays_on_the_road_until_the_entry() -> void:
	var places := CarPlaces.new(SampleRace.new(SampleRace.real_track("cinder_quay")).setup)
	var car := {"status": "pit_lane", "lap_m": places.pit_entry - 6.0}
	check(not places.in_pits(car), "6 m before the entry")
	car["lap_m"] = places.pit_entry + 6.0
	check(places.in_pits(car), "6 m after the entry")
	car["lap_m"] = places.pit_exit + 1.0
	check(not places.in_pits(car), "past the exit")


## The camera glides with the car, so the car should never lurch across the picture.
func test_the_camera_stays_steady_through_a_pit_stop() -> void:
	for camera: String in ["high", "chase"]:
		var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
		race.stops[2] = 1
		_open(race)
		_view.set_camera(camera)
		var car: String = race.setup["entries"][2]["car_id"]
		_view.follow(car)
		var before := Vector3.INF
		var t := 38.0
		while t < 64.0:
			_view.show_state_after(race.state(t), FRAME)
			var now := _camera().global_transform.affine_inverse() * _fleet().place_of(car).origin
			if before.is_finite():
				check(now.distance_to(before) < 0.9, "%s: lurched %.1f m at %.2f s" % [camera, now.distance_to(before), t])
			before = now
			t += FRAME
		_view.free()


func test_one_slow_frame_does_not_change_the_camera() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_open(race)
	_view.set_camera("auto")
	_camera().look_closer()
	var t := 30.0
	for i in 90:
		t += FRAME
		_view.show_state_after(race.state(t), FRAME)
	check_equal(_camera().shot(), "chase")
	t += FRAME * 4.0
	_view.show_state_after(race.state(t), FRAME)
	check_equal(_camera().shot(), "chase", "after a slow frame")


func test_a_race_can_be_set_up_before_it_is_on_screen() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_view = preload("res://view/race_view.tscn").instantiate()
	_view.setup(race.setup)
	_view.show_state(race.state(10.0))
	tree.root.add_child(_view)
	_view.show_state_after(race.state(10.0), FRAME)
	check(_camera().global_transform.is_finite(), "the camera is broken")


func test_a_car_stops_at_its_own_garage() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	var places := CarPlaces.new(race.setup)
	var track := TrackModel.create("cinder_quay")
	var garage := 0
	for team: String in places.boxes:
		var spot := places.pit.point_at(places.boxes[team], places.garage_side * CarPlaces.BOX_SIDE_M)
		check(spot.distance_to(track.pit_boxes[garage].origin) < 0.5, "garage %d is out of place" % garage)
		garage += 1
	track.free()


func test_pausing_freezes_everything() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	race.rain = 0.6
	_open(race)
	for i in 120:
		_view.show_state_after(race.state(30.0 + i * FRAME), FRAME)
	var held := race.state(32.0)
	_view.show_state_after(held, FRAME)
	var moment: float = _view.get("_moment")
	var car: String = held["cars"][3]["car_id"]
	var place := _fleet().place_of(car)
	for i in 30:
		_view.show_state_after(held, FRAME)
	check_equal(_view.get("_moment"), moment, "rain and spray")
	check(_fleet().place_of(car).is_equal_approx(place), "the car crept while paused")


func test_a_retired_car_leaves_the_road() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	race.failures[5] = 31.0
	_open(race)
	for i in 300:
		_view.show_state_after(race.state(30.0 + i * FRAME), FRAME)
	var places := CarPlaces.new(race.setup)
	var state := race.state(35.0)
	for car: Dictionary in state["cars"]:
		if car["status"] == "out":
			var center := places.road.point_at(car["lap_m"])
			var away := _fleet().place_of(car["car_id"]).origin.distance_to(center)
			check(away > places.road.half_width_at(car["lap_m"]) + 1.0, "still on the road, %.1f m out" % away)


func test_follow_and_tap() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_open(race)
	check_equal(_view.followed_car(), race.setup["entries"][0]["car_id"], "the player's car comes first")
	var car: String = race.setup["entries"][6]["car_id"]
	_view.follow(car)
	_view.set_camera("chase")
	for i in 90:
		_view.show_state_after(race.state(30.0 + i * FRAME), FRAME)
	check_equal(_view.followed_car(), car)
	var screen: SubViewport = _view.get("_screen")
	var spot := _camera().unproject_position(_fleet().place_of(car).origin) * _view.size.x / screen.size.x
	check_equal(_view.car_at(spot), car)
	check_equal(_view.car_at(Vector2(-900, -900)), "")


func test_a_second_race_replaces_the_first() -> void:
	_open(SampleRace.new(SampleRace.real_track("cinder_quay")))
	var small := SampleRace.new({}, 4)
	_view.setup(small.setup)
	_view.show_state_after(small.state(5.0), FRAME)
	await tree.process_frame
	check_equal(_fleet().car_ids().size(), 4)


func test_quality_levels_change_the_sharpness() -> void:
	_open(SampleRace.new())
	var widths := []
	for level: String in ["low", "medium", "high"]:
		_view.set_quality(level)
		widths.append((_view.get("_screen") as SubViewport).size.x)
	check(widths[0] < widths[1] and widths[1] < widths[2], "widths were %s" % [widths])


func test_engine_revs_stay_in_range() -> void:
	for speed in 130:
		check_between(RaceSound.revs_at(speed), 0.0, 1.0, "at %d m/s" % speed)


func test_the_race_opens_from_above_with_the_whole_circuit_in_view() -> void:
	for file in DirAccess.get_files_at("res://data/tracks"):
		var race := SampleRace.new(SampleRace.real_track(file.get_basename()))
		_open(race)
		_view.covered_top = 330.0
		_view.covered_bottom = 240.0
		_view.show_state_after(race.state(30.0), FRAME)
		check_equal(_camera().shot(), "overhead")
		var places := CarPlaces.new(race.setup)
		var open := Rect2(0, 330, 1280, 1500 - 330 - 240)
		var box := Rect2(_on_screen(places.road.points[0]), Vector2.ZERO)
		for point in places.road.points:
			box = box.expand(_on_screen(point))
		check(open.encloses(box), "%s spills out: %s" % [file, box])
		check(box.size.x > open.size.x * 0.85 or box.size.y > open.size.y * 0.85, "%s is small: %s" % [file, box])
		_view.free()


func test_pinching_and_dragging_keep_the_ground_under_the_fingers() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_open(race)
	_view.show_state_after(race.state(30.0), FRAME)
	var overhead := _camera().overhead
	var told: Array[bool] = []
	_view.whole_track_shown.connect(func(whole: bool) -> void: told.append(whole))
	_touch(0, Vector2(600, 700), true)
	_touch(1, Vector2(700, 800), true)
	var held := overhead.ground_under(Vector2(650, 750) / _view.size)
	_drag(0, Vector2(450, 550))
	_drag(1, Vector2(850, 950))
	check(overhead.zoom > 0.3, "zoom is %.2f" % overhead.zoom)
	check(overhead.ground_under(Vector2(650, 750) / _view.size).distance_to(held) < 1.0, "the ground slid during a pinch")
	_touch(1, Vector2(850, 950), false)
	held = overhead.ground_under(Vector2(450, 550) / _view.size)
	_drag(0, Vector2(500, 640))
	check(overhead.ground_under(Vector2(500, 640) / _view.size).distance_to(held) < 1.0, "the ground slid during a drag")
	_touch(0, Vector2(500, 640), false)
	_view.show_state_after(race.state(30.0), FRAME)
	_view.show_whole_track()
	for i in 240:
		_view.show_state_after(race.state(30.0), FRAME)
	check_equal(overhead.zoom, 0.0)
	check_equal(told, [false, true] as Array[bool])


func test_following_from_above_centers_the_car_until_dragged() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_open(race)
	var car: String = race.setup["entries"][4]["car_id"]
	_view.show_state_after(race.state(30.0), FRAME)
	_view.follow(car)
	check(not _camera().chasing, "the whole circuit should stay in view")
	_view.call("_double_tap", _on_screen(_fleet().place_of(car).origin))
	check(_camera().chasing, "a double tap on the followed car should keep up with it")
	for i in 180:
		_view.show_state_after(race.state(30.0 + i * FRAME), FRAME)
	var away := _on_screen(_fleet().place_of(car).origin).distance_to(Vector2(640, 750))
	check(away < 200.0, "the car is %.0f px from the middle" % away)
	_touch(0, Vector2(600, 700), true)
	_drag(0, Vector2(700, 700))
	check(not _camera().chasing, "a drag should let go of the car")
	_touch(0, Vector2(700, 700), false)
	# The race screen picks a car by itself when a question comes up about it.
	_view.follow(race.setup["entries"][1]["car_id"])
	check(not _camera().chasing, "only a tap should move a view the player has dragged")
	_view.car_tapped.connect(_view.follow)
	_view.show_state_after(race.state(33.0), FRAME)
	_view.call("_tap", _on_screen(_fleet().place_of(car).origin))
	check(_camera().chasing and _view.followed_car() == car, "a tap should follow the car")


func test_the_old_map_camera_shows_the_view_from_above() -> void:
	_open(SampleRace.new())
	_view.set_camera("chase")
	_view.set_camera("map")
	check_equal(_camera().mode(), "overhead")


func test_a_double_tap_glides_instead_of_jumping() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_open(race)
	_view.show_state_after(race.state(30.0), FRAME)
	var spot := _on_screen(_fleet().place_of(_view.followed_car()).origin) + Vector2(60, 60)
	var before := _camera().overhead.ground_under(Vector2(0.5, 0.5))
	_view.call("_double_tap", spot)
	_view.show_state_after(race.state(30.0), 0.0001)
	var moved := _camera().overhead.ground_under(Vector2(0.5, 0.5)).distance_to(before)
	check(moved < 2.0, "the picture jumped %.0f m" % moved)


func test_nothing_covers_the_low_ground_by_day() -> void:
	for id: String in ["thimble_ring", "stannick_quarry", "kestrel_downs", "hollin_cut"]:
		_open(SampleRace.new(SampleRace.real_track(id)))
		var far: MeshInstance3D = null
		for piece: MeshInstance3D in (_view.get("_daylight") as Node).find_children("*", "MeshInstance3D", true, false):
			if piece.mesh is PlaneMesh:
				far = piece
		check(far != null, "%s has no ground past its edge" % id)
		for piece: MeshInstance3D in (_view.get("_made_track") as Node).find_children("ground_*", "MeshInstance3D", true, false):
			check(far == null or piece.get_aabb().position.y > far.position.y, "%s is buried" % id)
		_view.free()


func test_a_second_race_starts_clean_after_changing_camera() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_open(race)
	_view.show_state_after(race.state(5.0), FRAME)
	_view.set_camera("chase")
	_view.setup(race.setup)
	_view.show_state_after(race.state(5.0), FRAME)
	check((_view.get("_picture") as TextureRect).material == null, "the miniature blur was left on")
	check((_view.get("_environment") as Environment).fog_enabled, "the night haze is missing")


func test_every_track_has_its_own_daytime_colors() -> void:
	for file in DirAccess.get_files_at("res://data/tracks"):
		check(Daylight.LOOKS.has(file.get_basename()), "%s has no daytime colors" % file)


func test_changing_camera_swaps_day_and_night() -> void:
	var race := SampleRace.new(SampleRace.real_track("cinder_quay"))
	_open(race)
	for i in 2:
		_view.set_camera("overhead")
		_view.show_state_after(race.state(30.0), FRAME)
		check(not _fleet().visible and (_view.get("_discs") as Control).visible, "discs should replace the cars")
		_view.set_camera("chase")
		_view.show_state_after(race.state(30.0), FRAME)
		check(_fleet().visible and not (_view.get("_discs") as Control).visible, "cars should replace the discs")
		check_equal(_camera().near, 0.5, "near limit")
		for piece: GeometryInstance3D in (_view.get("_made_track") as Node).find_children("*", "GeometryInstance3D", true, false):
			if piece.material_override != null or not piece.visible:
				check(false, "%s still looks like day" % piece.name)


func test_name_plates_stay_on_screen_and_apart() -> void:
	var race := SampleRace.new(SampleRace.real_track("narrowgate"))
	_open(race)
	_view.covered_top = 330.0
	var plates: Array = _view.get("_discs").get("_plates")
	var t := 5.0
	var overlapping := 0
	var frames := 0
	while t < 60.0:
		_view.show_state_after(race.state(t), FRAME * 3.0)
		check_equal(plates.size(), 2, "only the player's cars have plates")
		for plate: Dictionary in plates:
			check(Rect2(0, 330, 1280, 1170).encloses(plate["box"]), "off screen at %.1f s" % t)
		frames += 1
		overlapping += int((plates[0]["box"] as Rect2).intersects(plates[1]["box"]))
		t += FRAME * 3.0
	# They may brush past each other while one moves to a clearer spot.
	check(overlapping < frames * 0.05, "plates overlapped in %d of %d frames" % [overlapping, frames])


func _touch(finger: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = down
	_view._gui_input(event)


func _drag(finger: int, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = to
	_view._gui_input(event)


func _on_screen(spot: Vector3) -> Vector2:
	var screen: SubViewport = _view.get("_screen")
	return _camera().unproject_position(spot) * _view.size.x / screen.size.x


func _open(race: SampleRace) -> void:
	_view = preload("res://view/race_view.tscn").instantiate()
	tree.root.add_child(_view)
	_view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_view.size = Vector2(1280, 1500)
	_view.setup(race.setup)


func _camera() -> RaceCamera:
	return _view.get("_camera")


func _fleet() -> CarFleet:
	return _view.get("_fleet")
