extends TestCase


func test_every_track_keeps_its_shape() -> void:
	for file in DirAccess.get_files_at("res://data/tracks"):
		var track := SampleRace.real_track(file.get_basename())
		var road := TrackPath.from_track(track)
		var spacing := float(track["spacing_m"])
		var worst := 0.0
		for i in track["points"].size():
			var raw: Array = track["points"][i]
			worst = maxf(worst, road.point_at(i * spacing).distance_to(Vector3(raw[0], raw[1], raw[2])))
		check(worst < 0.1, "%s is %.2f m off its data" % [file, worst])


func test_the_road_has_no_jumps_even_at_the_start_line() -> void:
	var road := TrackPath.from_track(SampleRace.real_track("cinder_quay"))
	var along := -20.0
	while along < road.length + 20.0:
		check_between(road.point_at(along).distance_to(road.point_at(along + 0.5)), 0.4, 0.6, "at %.1f m" % along)
		check(road.forward_at(along).dot(road.forward_at(along + 0.5)) > 0.99, "sharp turn at %.1f m" % along)
		along += 0.5


func test_banking_drops_the_inside_of_a_right_hander() -> void:
	var track := SampleData.track()
	for point: Array in track["points"]:
		point[4] = 10.0
	var road := TrackPath.from_track(track)
	check(road.bends[10] > 0.0, "the sample track turns right")
	check(road.point_at(100.0, 5.0).y < road.point_at(100.0).y - 0.5, "the right side should be lower")


func test_frames_face_along_the_road() -> void:
	var road := TrackPath.from_track(SampleData.track())
	var frame := road.frame_at(300.0, 2.0)
	check((-frame.basis.z).dot(road.forward_at(300.0)) > 0.999, "-Z should point ahead")
	check(frame.basis.is_conformal(), "the frame is skewed")
	check(frame.basis.determinant() > 0.0, "the frame is mirrored")
