extends TestCase

const FRAME := 1.0 / 60.0


func test_starts_paused() -> void:
	check_equal(RaceClock.new().tick(FRAME), 0.0)


func test_speeds_ease_in_and_settle_exactly() -> void:
	var clock := RaceClock.new()
	clock.resume()
	var previous := 0.0
	for i in 60:
		clock.tick(FRAME)
		check(clock.rate >= previous, "the race should only speed up")
		check(clock.rate - previous < 0.15, "the race should not lurch")
		previous = clock.rate
	check_equal(clock.rate, 1.0)
	clock.set_speed(4.0)
	for i in 60:
		clock.tick(FRAME)
	check_near(clock.tick(FRAME), 4.0 * FRAME, 0.0001)


func test_pausing_stops_completely() -> void:
	var clock := RaceClock.new()
	clock.resume()
	for i in 60:
		clock.tick(FRAME)
	clock.pause()
	var coasted := 0.0
	for i in 60:
		coasted += clock.tick(FRAME)
	check_between(coasted, 0.05, 0.4, "seconds covered while stopping")
	check_equal(clock.tick(FRAME), 0.0)


func test_a_long_stall_does_not_skip_the_race_ahead() -> void:
	var clock := RaceClock.new()
	clock.resume()
	for i in 60:
		clock.tick(FRAME)
	check(clock.tick(600.0) <= RaceClock.LONGEST_FRAME, "a ten minute sleep should not be raced")
