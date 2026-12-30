extends TestCase
## The engineer's forecasts must be right as often as they claim, and never peek.

const Field := preload("res://tests/race/race_field.gd")
const Rain := preload("res://core/insight/rain_forecast.gd")
const Doubt := preload("res://core/insight/insight_doubt.gd")
const Weather := preload("res://core/race/weather_model.gd")

const CLIMATE := {"rain_chance": 0.45, "changeability": 0.5, "rain_intensity": [0.3, 0.9]}
const RACE_S := 420.0


## Forecasts for many made-up races: how often rain was promised and how often it came.
func _tally(doubt: float, now: float, races: int) -> Dictionary:
	var said := [0.0, 0.0, 0.0]
	var came := [0.0, 0.0, 0.0]
	var count := [0, 0, 0]
	var miss := 0.0
	var width := 0.0
	for i in races:
		var truth: Weather = Weather.create(900000 + i, CLIMATE, RACE_S, 1.0)
		var f: Rain = Rain.create(900000 + i, CLIMATE, RACE_S, truth, doubt)
		var view := f.look(now, truth.rain_at(maxf(0.0, now)))
		for k in range(1, view["times"].size()):
			var p: float = view["chance"][k]
			var wet := 1.0 if truth.rain_at(view["times"][k]) > Rain.RAINING else 0.0
			var group := 0 if p < 0.25 else (1 if p < 0.6 else 2)
			said[group] += p
			came[group] += wet
			count[group] += 1
			miss += (p - wet) * (p - wet)
			width += view["high"][k] - view["low"][k]
	var all: int = count[0] + count[1] + count[2]
	return {"said": said, "came": came, "count": count, "miss": miss / all, "width": width / all}


func test_rain_comes_as_often_as_promised() -> void:
	for now: float in [-1.0, 150.0]:
		var t := _tally(0.55, now, 200)
		for group in 3:
			var n: int = t["count"][group]
			check(n > 100, "too few forecasts to judge")
			check_near(t["came"][group] / n, t["said"][group] / n, 0.12, "group %d at %d s" % [group, now])


func test_a_better_engineer_sees_rain_more_clearly() -> void:
	var weak := _tally(0.9, -1.0, 80)
	var strong := _tally(0.2, -1.0, 80)
	check(strong["miss"] < weak["miss"] * 0.7, "a strong engineer should be right more often")
	check(strong["width"] < weak["width"] * 0.5, "a strong engineer should give narrower ranges")


func test_doubt_shrinks_with_skill_trait_and_practice() -> void:
	var plain := Doubt.of(50.0, "", "rain")
	check(Doubt.of(80.0, "", "rain") < plain, "skill")
	check(Doubt.of(50.0, "rain_reader", "rain") < plain, "the matching trait")
	check_equal(Doubt.of(50.0, "tire_reader", "rain"), plain, "another trait does nothing for rain")
	check(Doubt.of(50.0, "", "rain", 2) < Doubt.of(50.0, "", "rain", 1), "practice")
	check(Doubt.of(100.0, "rain_reader", "rain", 3) > 0.0, "nobody is ever certain")


func _forecast(engineer: int, practice := {}) -> EngineerForecast:
	var setup := Field.setup(3)
	setup["entries"][5]["crew"]["engineer"] = engineer
	setup["entries"][5]["practice"] = practice
	return EngineerForecast.create(RaceSim.create(setup), "t3_2")


func _width(view: Dictionary, what: String) -> float:
	return view[what + "high"] - view[what + "low"]


func test_ranges_narrow_with_staff_and_practice() -> void:
	for tire: String in ["sprint", "steady", "wet"]:
		var weak := _width(_forecast(20).tire_life(tire), "")
		check(_width(_forecast(90).tire_life(tire), "") < weak, "staff, " + tire)
		check(_width(_forecast(20, {"tires": 3}).tire_life(tire), "") < weak, "practice, " + tire)
	var before := _width(_forecast(20).pit_stop(false), "loss_")
	check(_width(_forecast(20, {"pit": 3}).pit_stop(false), "loss_") < before, "practice narrows a stop")


func test_tires_last_about_as_long_as_forecast() -> void:
	var right := 0
	var total := 0
	for i in 3:
		var setup := Field.setup(50 + i)
		Field.set_weather(setup, 0.0)
		for car in 20:
			Field.give_player(setup, car, "sprint")
		var sim := RaceSim.create(setup)
		var said := {}
		for car in sim.cars:
			said[car.index] = EngineerForecast.create(sim, car.car_id).tires_left()
		while sim.t < 260.0:
			sim.advance(1.0)
			for car in sim.cars:
				if said.has(car.index) and car.wear >= 0.95:
					var laps: float = car.tire_m / sim.track.length
					total += 1
					right += int(laps >= said[car.index]["low"] - 0.05 and laps <= said[car.index]["high"] + 0.05)
					said.erase(car.index)
	check(total > 30, "most sprint tires should have worn out, not %d" % total)
	check(right >= total * 0.8, "only %d of %d in range" % [right, total])


func test_the_live_race_shows_the_same_tire_range() -> void:
	var sim := RaceSim.create(Field.setup(8))
	sim.advance(70.0)
	for row: Dictionary in sim.state()["cars"]:
		var said := EngineerForecast.create(sim, row["car_id"]).tires_left()
		check_near(row["tire_laps_low"], said["low"], 0.0001)
		check_near(row["tire_laps_high"], said["high"], 0.0001)


func test_the_stop_forecast_ignores_hidden_luck() -> void:
	var sim := RaceSim.create(Field.setup(8))
	sim.advance(90.0)
	var f := EngineerForecast.create(sim, "t3_2")
	var before := [f.pit_stop(true), f.pit_stop(false)]
	sim.race_seed = 999  # every coming mistake, pit error and failure changes
	check_equal([f.pit_stop(true), f.pit_stop(false)], before)


func test_a_dry_race_can_still_be_threatened_with_rain() -> void:
	# If forecasts for dry races always said "no rain", the engineer would be cheating.
	var warned := 0
	var dry := 0
	for i in 60:
		var truth: Weather = Weather.create(500 + i, CLIMATE, RACE_S, 1.0)
		if truth.showers.is_empty():
			dry += 1
			var change: Dictionary = Rain.create(500 + i, CLIMATE, RACE_S, truth, 0.7).look(-1.0, 0.0)["change"]
			warned += int(change.get("chance", 0.0) > 0.2)
	check(warned > dry / 5, "warned of rain in %d of %d dry races" % [warned, dry])


func test_rain_has_one_range_for_each_lap_left() -> void:
	var setup := Field.setup(4)
	Field.set_weather(setup, 0.6)
	var sim := RaceSim.create(setup)
	var f := EngineerForecast.create(sim, "t3_2")
	var view := f.rain()
	check_equal(view["first_lap"], 1)
	check_equal(view["low"].size(), sim.laps)
	sim.advance(150.0)
	view = f.rain()
	check_equal(view["low"].size(), sim.laps - view["first_lap"] + 1)
	for i in view["low"].size():
		check(view["low"][i] <= view["high"][i] and view["low"][i] >= 0.0 and view["high"][i] <= 1.0, "a range on lap %d" % i)
	check(view["words"] != "", "words for the player")
	sim.run_to_end()
	check(f.rain()["words"] != "", "still works at the finish")


func test_a_wet_start_is_no_secret() -> void:
	for race_seed in 200:
		var setup := Field.setup(race_seed, "mirewater")
		Field.set_weather(setup, 1.0)
		var sim := RaceSim.create(setup)
		if sim.rain > 0.1:
			var view := EngineerForecast.create(sim, "t3_2").rain()
			check(view["words"].begins_with("It is raining at the start."), view["words"])
			check(view["high"][0] > 0.6, "lap 1 is likely wet, not %s" % view["high"][0])
			return
	check(false, "no race started in the rain")


func test_only_a_teammate_ahead_makes_a_queue() -> void:
	var sim := RaceSim.create(Field.setup(8))
	sim.advance(60.0)
	var pair := [sim.cars[4], sim.cars[5]]
	pair.sort_custom(func(a: RefCounted, b: RefCounted) -> bool: return a.dist > b.dist)
	pair[1].dist = pair[0].dist - 100.0
	for i in 2:
		var f := EngineerForecast.create(sim, pair[i].car_id)
		pair[1 - i].pit_tire = -1
		var alone: float = f.pit_stop(false)["loss_high"]
		pair[1 - i].pit_tire = 1
		check_near(f.pit_stop(false)["loss_high"] - alone, 3.0 * i, 0.001, "car %d of the pair" % i)


func test_a_stop_costs_less_when_the_field_laps_slowly() -> void:
	var sim := RaceSim.create(Field.setup(8))
	sim.advance(sim.track.lap_time * 4.0)
	var f := EngineerForecast.create(sim, sim.cars[4].car_id)
	var normal: float = f.pit_stop(false)["loss_high"]
	_add_laps(sim, 1.3)
	var slow: float = f.pit_stop(false)["loss_high"]
	check(slow < normal - 2.0, "%s then %s" % [normal, slow])


func test_only_clean_laps_show_the_pace_of_the_field() -> void:
	var sim := RaceSim.create(Field.setup(8))
	sim.advance(sim.track.lap_time * 4.0)
	var f := EngineerForecast.create(sim, sim.cars[4].car_id)
	_add_laps(sim, 1.2)
	var normal: float = f.pit_stop(false)["loss_high"]
	# Everyone stops at once, so their next lap is slow for another reason.
	for car in sim.cars:
		sim.events.append({"t": sim.t + 5.0, "lap": 5, "type": "pit_in", "car_id": car.car_id})
		sim.events.append({"t": sim.t + 25.0, "lap": 5, "type": "pit_out", "car_id": car.car_id})
	_add_laps(sim, 1.6)
	check_near(f.pit_stop(false)["loss_high"], normal, 0.001, "laps with a stop count")
	sim.events.append({"t": sim.t + 1.0, "lap": 6, "type": "safety_car_out", "car_id": ""})
	_add_laps(sim, 1.6)
	sim.events.append({"t": sim.t + 1.0, "lap": 7, "type": "safety_car_in", "car_id": ""})
	_add_laps(sim, 1.6)
	check_near(f.pit_stop(false)["loss_high"], normal, 0.001, "laps behind the safety car count")


## One more lap for every car, this many times slower than the ideal one.
func _add_laps(sim: RaceSim, pace: float) -> void:
	sim.t += sim.track.lap_time * pace
	for car in sim.cars:
		sim.lap_log.append({"car_id": car.car_id, "lap": car.laps_done + 1, "t": sim.t, "time": sim.track.lap_time * pace})


func test_the_time_a_stop_costs_is_mostly_inside_the_range() -> void:
	_check_stops(false)


func test_the_range_also_holds_behind_the_safety_car() -> void:
	_check_stops(true)


func test_a_stop_never_promises_a_better_place() -> void:
	var sim := RaceSim.create(Field.setup(8))
	sim.advance(sim.track.lap_time * 3.5)
	sim._call_safety_car("debris", -1)
	var last: RefCounted = sim.cars[sim._race_order[-1]]
	last.dist -= sim.track.length
	var said := EngineerForecast.create(sim, last.car_id).pit_stop(false)
	check(said["loss_low"] >= 0.0, "a stop gains %.1f s" % -said["loss_low"])
	check(said["rejoin_low"] >= last.position, "from %d to %d" % [last.position, said["rejoin_low"]])


## The best engineer gives the narrowest range, so it is the easiest to get wrong.
func _check_stops(behind_safety_car: bool) -> void:
	var right := 0
	var stops := 0
	for i in 12:
		var ids := Field.track_ids()
		var setup := Field.setup(500 + i, ids[i % ids.size()])
		for entry: Dictionary in setup["entries"]:
			entry.merge({"is_player": true, "start_tire": "steady", "practice": {"pit": 3}}, true)
			entry["crew"]["engineer"] = 95
		Field.set_weather(setup, 0.0)
		var sim := RaceSim.create(setup)
		sim.advance(sim.track.lap_time * (2.5 + i % 4))
		if behind_safety_car:
			sim._call_safety_car("debris", -1)
			sim.advance(5.0 + 3.0 * i)
		var car: RefCounted = sim.cars[(i * 7) % 20]
		if sim.safety_car != behind_safety_car or not sim.command({"type": "pit", "car_id": car.car_id, "tire": "steady", "crew": "careful"}):
			continue
		var said := EngineerForecast.create(sim, car.car_id).pit_stop(false)
		var before: Array = sim.cars.map(func(c: RefCounted) -> float: return sim.track.clock_at(c.dist))
		var out := false
		var spoiled := false
		sim.take_events()
		while not out and not spoiled and not sim.is_finished():
			sim.advance(0.25)
			for event in sim.take_events():
				spoiled = spoiled or event["type"] in ["safety_car_out", "retired"] or event.get("reason", "") == "crew_error"
				out = out or (event["type"] == "pit_out" and event["car_id"] == car.car_id)
		if spoiled or not out:
			continue
		var covered: Array = []
		for other in sim.cars:
			if other != car:
				covered.append(sim.track.clock_at(other.dist) - before[other.index])
		covered.sort()
		var lost: float = covered[covered.size() / 2] - (sim.track.clock_at(car.dist) - before[car.index])
		stops += 1
		if lost >= said["loss_low"] and lost <= said["loss_high"]:
			right += 1
	check(stops >= 6, "only %d clean stops" % stops)
	check(right >= stops * 0.7, "right for %d of %d" % [right, stops])


func test_a_track_without_rain_says_so() -> void:
	var setup := Field.setup(4)
	Field.set_weather(setup, 0.0)
	var view := EngineerForecast.create(RaceSim.create(setup), "t3_2").rain()
	check_equal(view["words"], "No rain expected.")
	check_equal(view["high"].max(), 0.0)
	check_equal(EngineerForecast.create(RaceSim.create(setup), "nobody"), null)
