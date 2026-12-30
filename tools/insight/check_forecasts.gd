extends SceneTree
## Runs many races without a screen and compares the engineer's forecasts with what happened.
##   tools/godot.sh --headless --script res://tools/insight/check_forecasts.gd -- [rain races] [full races] [first seed]

const Field := preload("res://tests/race/race_field.gd")
const Doubt := preload("res://core/insight/insight_doubt.gd")
const Rain := preload("res://core/insight/rain_forecast.gd")
const Weather := preload("res://core/race/weather_model.gd")


var off: Array[float] = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var races := int(args[0]) if args.size() > 0 else 400
	var full := int(args[1]) if args.size() > 1 else 20
	var first := int(args[2]) if args.size() > 2 else 1
	for doubt: float in [0.9, 0.55, 0.2]:
		if races > 0:
			_rain(races, first, doubt)
	for engineer: int in [15, 85]:
		if full > 0:
			_stops_and_tires(full, first, engineer)
	quit()


func _rain(races: int, first: int, doubt: float) -> void:
	var climate := {"rain_chance": 0.45, "changeability": 0.5, "rain_intensity": [0.3, 0.9]}
	for now: float in [-1.0, 0.0, 200.0]:
		var said := PackedFloat64Array()
		var rained := PackedFloat64Array()
		var count := PackedFloat64Array()
		for list: PackedFloat64Array in [said, rained, count]:
			list.resize(10)
		var brier := 0.0
		var width := 0.0
		var n := 0
		var windows := 0
		var hits := 0
		var window_s := 0.0
		var started := Time.get_ticks_msec()
		for i in races:
			var truth: Weather = Weather.create(first * 100000 + i, climate, 420.0, 1.0)
			var f: Rain = Rain.create(first * 100000 + i, climate, 420.0, truth, doubt)
			var view := f.look(now, truth.rain_at(maxf(now, 0.0)))
			for k in range(1, view["times"].size()):
				if view["times"][k] > 420.0:
					break
				var p: float = view["chance"][k]
				var wet := 1.0 if truth.rain_at(view["times"][k]) > Rain.RAINING else 0.0
				var bin := mini(9, int(p * 10))
				said[bin] += p
				rained[bin] += wet
				count[bin] += 1
				brier += (p - wet) * (p - wet)
				width += view["high"][k] - view["low"][k]
				n += 1
			if not view["change"].is_empty():
				var was := now >= 0.0 and truth.rain_at(now) > Rain.RAINING
				for s in range(int(maxf(0.0, now)) + 1, 420):
					if (truth.rain_at(s) > Rain.RAINING) != was:
						windows += 1
						window_s += view["change"]["until_s"] - view["change"]["from_s"]
						if s >= view["change"]["from_s"] - 1.0 and s <= view["change"]["until_s"] + 1.0:
							hits += 1
						break
		var text: Array[String] = []
		for b in 10:
			if count[b] > 0:
				text.append("%d>%d(%d)" % [100 * said[b] / count[b], 100 * rained[b] / count[b], count[b]])
		print("rain doubt %.2f now %4d: score %.3f, band %.2f, change window %3.0f s right %d%% | said>happened %s | %d ms each" % [doubt, now,
			brier / n, width / n, window_s / maxi(1, windows), 100 * hits / maxi(1, windows), " ".join(text), (Time.get_ticks_msec() - started) / races])


func _stops_and_tires(races: int, first: int, engineer: int) -> void:
	var ids := Field.track_ids()
	var hit := {}
	var all := {}
	var wide := {}
	var tally := func(what: String, value: float, low: float, high: float) -> void:
		all[what] = all.get(what, 0) + 1
		wide[what] = wide.get(what, 0.0) + high - low
		if value >= low - 0.001 and value <= high + 0.001:
			hit[what] = hit.get(what, 0) + 1
		elif value < low:
			hit[what + " (below)"] = hit.get(what + " (below)", 0) + 1
	for i in races:
		var setup := Field.setup(first * 1000 + i, ids[i % ids.size()])
		for entry: Dictionary in setup["entries"]:
			entry["crew"]["engineer"] = engineer
		var sim := RaceSim.create(setup)
		var forecasts := {}
		var fresh := {}
		for car in sim.cars:
			fresh[car.car_id] = EngineerForecast.create(sim, car.car_id).tires_left()
		while not sim.is_finished():
			sim.advance(0.25)
			for car in sim.cars:
				var id: String = car.car_id
				if fresh.has(id) and car.wear >= 0.95:
					tally.call("tire life", car.tire_m / sim.track.length, fresh[id]["low"], fresh[id]["high"])
					fresh.erase(id)
			for event in sim.take_events():
				if event["type"] == "pit_out":
					fresh.erase(event["car_id"])
		_lone_stops(sim.setup, tally, i)
	off.sort()
	print("   time lost against the middle of the forecast: 10%% %.1f, half %.1f, 90%% %.1f" % [off[off.size() / 10], off[off.size() / 2], off[off.size() * 9 / 10]])
	off.clear()
	for what: String in ["tire life", "time stopped", "time lost", "rejoin"]:
		print("engineer %d: %s right %d%% of %d, below %d%%, width %.1f" % [engineer, what, 100 * hit.get(what, 0) / maxi(1, all.get(what, 0)),
			all.get(what, 0), 100 * hit.get(what + " (below)", 0) / maxi(1, all.get(what, 0)), wide.get(what, 0.0) / maxi(1, all.get(what, 0))])


## A race in which nobody stops unless told to, so each stop's effect stands alone.
func _lone_stops(setup: Dictionary, tally: Callable, i: int) -> void:
	for entry: Dictionary in setup["entries"]:
		entry["is_player"] = true
		entry["start_tire"] = "steady"
	Field.set_weather(setup, 0.0)
	var sim := RaceSim.create(setup)
	var told := {}
	var said := {}
	var called := 0.0
	while not sim.is_finished():
		sim.advance(0.25)
		if said.is_empty() and sim.t > sim.track.lap_time * 1.5 and called < sim.t:
			var car: RefCounted = sim.cars[(told.size() * 7 + i) % 20]
			told[told.size()] = true
			if sim.command({"type": "pit", "car_id": car.car_id, "tire": "steady", "crew": "careful"}):
				said = EngineerForecast.create(sim, car.car_id).pit_stop(false)
				said["car"] = car
				said["t"] = sim.t
				said["clocks"] = sim.cars.map(func(c: RefCounted) -> float: return sim.track.clock_at(c.dist))
		for event in sim.take_events():
			if said.is_empty():
				continue
			if event["type"] in ["safety_car_out", "retired"] or event.get("reason", "") == "crew_error":
				called = sim.t + 60.0
				said = {}
			elif event["type"] == "pit_stop":
				tally.call("time stopped", event["data"]["seconds"], said["stop_low"], said["stop_high"])
			elif event["type"] == "pit_out":
				# Time lost is measured against what the rest of the field covered meanwhile.
				var covered: Array = []
				for car in sim.cars:
					if car != said["car"]:
						covered.append(sim.track.clock_at(car.dist) - said["clocks"][car.index])
				covered.sort()
				var lost: float = covered[covered.size() / 2] - (sim.track.clock_at(said["car"].dist) - said["clocks"][said["car"].index])
				off.append(lost - (said["loss_low"] + said["loss_high"]) * 0.5)
				tally.call("time lost", lost, said["loss_low"], said["loss_high"])
				tally.call("rejoin", event["data"]["position"], said["rejoin_low"], said["rejoin_high"])
				said = {}
