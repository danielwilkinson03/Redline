extends TestCase


func test_steady_60_is_smooth() -> void:
	var recorder := _record({1.0 / 60.0: 3600})
	check_near(recorder.average_fps(), 60.0, 0.01)
	check_near(recorder.low_fps(), 60.0, 0.01)
	check(recorder.is_smooth(60.0), "a steady 60 should pass")


func test_faster_screen_is_smooth() -> void:
	check(_record({1.0 / 120.0: 7200}).is_smooth(60.0), "a steady 120 should pass")


func test_steady_50_is_not_smooth() -> void:
	check(not _record({1.0 / 50.0: 3000}).is_smooth(60.0), "50 frames per second should fail")


func test_stutters_fail_even_when_the_average_is_high() -> void:
	var recorder := _record({1.0 / 120.0: 6000, 0.05: 100})
	check(recorder.average_fps() > 60.0, "this case needs a good average")
	check_near(recorder.low_fps(), 20.0, 0.01)
	check(not recorder.is_smooth(60.0), "regular stutters should fail")


func test_one_long_freeze_fails() -> void:
	var recorder := _record({1.0 / 120.0: 6960, 2.0: 1})
	check(recorder.average_fps() > 60.0, "this case needs a good average")
	check(not recorder.is_smooth(60.0), "a two second freeze should fail")


func test_a_few_dropped_frames_are_fine() -> void:
	check(_record({1.0 / 120.0: 7000, 1.0 / 30.0: 10}).is_smooth(60.0), "ten dropped frames should pass")


func test_slow_frames_are_counted_by_moment() -> void:
	var recorder := FrameRecorder.new()
	recorder.add(1.0 / 60.0, "high")
	recorder.add(0.05, "chase")
	recorder.add(0.04, "chase")
	recorder.add(0.03, "map")
	check_equal(recorder.late_by_moment(60.0), {"chase": 2, "map": 1})
	check_near(recorder.longest(), 0.05, 0.0001)


func test_nothing_recorded_is_not_smooth() -> void:
	var recorder := FrameRecorder.new()
	check_equal(recorder.average_fps(), 0.0)
	check_equal(recorder.low_fps(), 0.0)
	check(not recorder.is_smooth(60.0), "no frames should fail")


## Keys are seconds per frame, values are how many of those frames.
func _record(frames: Dictionary) -> FrameRecorder:
	var recorder := FrameRecorder.new()
	for seconds: float in frames:
		for index in int(frames[seconds]):
			recorder.add(seconds)
	return recorder
