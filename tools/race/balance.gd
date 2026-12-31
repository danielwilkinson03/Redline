extends SceneTree
## Runs many races without a screen and reports whether they are balanced.
##   tools/godot.sh --headless --script res://tools/race/balance.gd -- [races] [track ids...]
## ONLY=overview, plans, calls, setup or qualifying runs one part.
## For each track: lap and race time, what usually happens, and how fixed strategies compare
## when an average car uses each one against the same field with the same luck.

const Field := preload("res://tests/race/race_field.gd")
const CAR := 9


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var races := int(args[0]) if args.size() > 0 else 20
	var ids: Array[String] = []
	ids.assign(args.slice(1) if args.size() > 1 else PackedStringArray(Field.track_ids()))
	var only := OS.get_environment("ONLY")
	for id in ids:
		if only in ["", "overview"]:
			_overview(id, races)
		if only in ["", "plans"]:
			_strategies(id, races)
		if only in ["", "calls"]:
			_calls(id, races)
		if only in ["", "setup"]:
			_setups(id, races)
		if only in ["", "qualifying"]:
			_qualifying(id, races)
	quit()


func _overview(id: String, races: int) -> void:
	var count := {}
	var stops := {}
	var winners := {}
	var minutes := 0.0
	var spread := 0.0
	var started := Time.get_ticks_msec()
	var sim: RaceSim
	for i in races:
		sim = RaceSim.create(Field.setup(1000 + i, id))
		sim.run_to_end()
		minutes += sim.flag_time / 60.0
		for event in sim.events:
			var key: String = event["type"]
			if key == "retired":
				key = "out_" + event["data"]["cause"]
			count[key] = count.get(key, 0) + 1
		var last := 0.0
		for row: Dictionary in sim.result()["classification"]:
			if row["dnf"]:
				continue
			if row["laps"] == sim.laps:
				last = row["time"]
			stops[row["stops"]] = stops.get(row["stops"], 0) + 1
			if row["position"] == 1:
				winners[row["grid"]] = winners.get(row["grid"], 0) + 1
		spread += last - sim.flag_time
	var ms := float(Time.get_ticks_msec() - started) / races
	print("\n== %s: %d laps, normal lap %.1f s, race %.1f min, stop costs %.1f s, last car +%.0f s, %.0f ms to run" % [
		id, sim.laps, sim.track.lap_time, minutes / races, sim.pit_loss, spread / races, ms])
	var parts: Array[String] = []
	for key: String in ["overtake", "mistake", "trouble", "out_crash", "out_mechanical", "safety_car_out", "rain_start", "fuel_short"]:
		parts.append("%s %.1f" % [key, float(count.get(key, 0)) / races])
	print("   per race: ", ", ".join(parts))
	stops.sort()
	winners.sort()
	print("   stops made: ", stops, "  winner's grid place: ", winners)


func _strategies(id: String, races: int) -> void:
	var laps := int(Field.track(id)["race_laps"])
	var third := roundi(laps / 3.0)
	var half := roundi(laps / 2.0)
	var plans := {
		"no stop": ["steady", []],
		"steady-steady": ["steady", [[half, "steady"]]],
		"sprint-steady": ["sprint", [[roundi(laps * 0.38), "steady"]]],
		"steady-sprint": ["steady", [[roundi(laps * 0.62), "sprint"]]],
		"sprint-sprint": ["sprint", [[half, "sprint"]]],
		"3 x sprint": ["sprint", [[third, "sprint"], [laps - third, "sprint"]]],
		"sprint-steady-sprint": ["sprint", [[roundi(laps * 0.29), "steady"], [roundi(laps * 0.71), "sprint"]]],
	}
	var dry := {}
	for plan_name: String in plans:
		dry[plan_name] = [0.0, 0]
	var rows := {}
	for i in races:
		var best := ""
		var low := INF
		for plan_name: String in plans:
			var setup := Field.setup(5000 + i, id)
			Field.set_weather(setup, 0.0)
			var stops: Array = []
			for stop: Array in plans[plan_name][1]:
				stops.append({"lap": stop[0], "tire": stop[1]})
			Field.give_player(setup, CAR, plans[plan_name][0], stops)
			setup["entries"][CAR]["car"]["reliability"] = 100
			var sim := RaceSim.create(setup)
			sim.run_to_end()
			var car: RefCounted = sim.cars[CAR]
			var time: float = car.finish_time if car.done else NAN
			if is_nan(time):
				continue
			time += (sim.laps - car.laps_done) * sim.track.lap_time
			rows.get_or_add(plan_name, []).append(time)
			if time < low:
				low = time
				best = plan_name
		if best != "":
			dry[best][1] += 1
	var text: Array[String] = []
	var floor_time := INF
	for plan_name: String in rows:
		rows[plan_name].sort()
		floor_time = minf(floor_time, rows[plan_name][rows[plan_name].size() / 2])
	for plan_name: String in rows:
		text.append("%s +%.1f (best %d)" % [plan_name, rows[plan_name][rows[plan_name].size() / 2] - floor_time, dry[plan_name][1]])
	print("   dry plans, middle time: ", ", ".join(text))


## The same car and plan, changing only one call at a time.
func _calls(id: String, races: int) -> void:
	var advice: Dictionary = RaceSim.create(Field.setup(1, id)).suggest_plans("t5_2")[0]
	var policies := {
		"steady": func(_sim: RaceSim, _car: RefCounted) -> String: return "steady",
		"save": func(_sim: RaceSim, _car: RefCounted) -> String: return "save",
		"attack": func(_sim: RaceSim, _car: RefCounted) -> String: return "attack",
		"attack late": func(sim: RaceSim, car: RefCounted) -> String:
			return "attack" if car.laps_done >= sim.laps - 3 else "steady",
		"attack on fresh tires": func(sim: RaceSim, car: RefCounted) -> String:
			return "attack" if car.wear < 0.45 and car.fuel > sim.laps - car.dist / sim.track.length else "steady",
		"quick crew": func(_sim: RaceSim, _car: RefCounted) -> String: return "quick",
	}
	var text: Array[String] = []
	for policy_name: String in policies:
		var total := 0.0
		var places := 0.0
		var finished := 0
		for i in races:
			var setup := Field.setup(7000 + i, id)
			Field.set_weather(setup, 0.0)
			Field.give_player(setup, CAR, advice["start_tire"], advice["stops"])
			var sim := RaceSim.create(setup)
			var car: RefCounted = sim.cars[CAR]
			while not sim.is_finished():
				sim.advance(5.0)
				var want: String = policies[policy_name].call(sim, car)
				if want == "quick":
					if car.pit_tire >= 0 and not car.pit_quick:
						sim.command({"type": "pit", "car_id": car.car_id, "tire": sim.Rules.TIRES[car.pit_tire], "crew": "quick"})
				elif sim.Rules.PACES[car.pace] != want:
					sim.command({"type": "pace", "car_id": car.car_id, "value": want})
			if car.done:
				finished += 1
				total += car.finish_time + (sim.laps - car.laps_done) * sim.track.lap_time
				places += car.position
		text.append("%s %.1f s, place %.1f, finished %d%%" % [policy_name, total / maxi(1, finished), places / maxi(1, finished), 100 * finished / races])
	print("   one call changed from plan %s %s: " % [advice["start_tire"], advice["stops"]], "; ".join(text))


## The same car and plan with every setup, against the one its engineer picks.
func _setups(id: String, races: int) -> void:
	var advice: Dictionary = RaceSim.create(Field.setup(1, id)).suggest_plans("t5_2")[0]
	var text: Array[String] = []
	for gears: String in RaceSim.Rules.GEARS:
		for aero: String in RaceSim.Rules.AEROS:
			var total := 0.0
			var places := 0.0
			var finished := 0
			for i in races:
				var setup := Field.setup(7000 + i, id)
				Field.set_weather(setup, 0.0)
				Field.give_player(setup, CAR, advice["start_tire"], advice["stops"])
				setup["entries"][CAR].merge({"gears": gears, "aero": aero})
				var sim := RaceSim.create(setup)
				sim.run_to_end()
				var car: RefCounted = sim.cars[CAR]
				if car.done:
					finished += 1
					total += car.finish_time + (sim.laps - car.laps_done) * sim.track.lap_time
					places += car.position
			text.append("%s/%s %.1f s, place %.1f" % [gears, aero, total / maxi(1, finished), places / maxi(1, finished)])
	var road := RaceSim.create(Field.setup(1, id)).track
	print("   setups at %s (ideal gears %.1f, aero %.1f): " % [id, RaceSim.Rules.ideal_gears(road.gear_need, 0.0), RaceSim.Rules.ideal_aero(road.power_share, 0.0)], "; ".join(text))


## Where an average car qualifies when its runs start at these shares of the session, and whether
## leaving it to the engineer or picking the wrong setup changes that.
func _qualifying(id: String, races: int) -> void:
	var ways := {"early": [0.02, 0.2, 0.45], "middle": [0.06, 0.4, 0.7], "late": [0.1, 0.5, 0.93], "two runs": [0.1, 0.9],
		"middle, pushing": [0.06, 0.4, 0.7], "middle, neutral setup": [0.06, 0.4, 0.7], "middle, setup reversed": [0.06, 0.4, 0.7], "engineer": []}
	for rain: float in [0.0, 1.0]:
		var places := {}
		for way: String in ways:
			for i in races:
				var setup := Field.setup(9000 + i, id)
				Field.set_weather(setup, rain)
				Field.give_player(setup, CAR)
				var sim := QualifyingSim.create(setup)
				if way == "engineer":
					sim.command({"type": "auto", "car_id": "t5_2", "value": "on"})
				if way == "middle, pushing":
					sim.command({"type": "pace", "car_id": "t5_2", "value": "attack"})
				var runs: Array = ways[way].duplicate()
				while not runs.is_empty() and not sim.is_finished():
					if sim.t >= runs[0] * sim.last_call:
						var call_ := {"type": "send", "car_id": "t5_2"}.merged(QualifyingAdvice.run(sim, "t5_2"))
						var advice := QualifyingAdvice.setup(sim, "t5_2")
						if way.contains("reversed"):
							advice = {"gears": _far_from(sim.Rules.GEARS, advice["gears"]), "aero": _far_from(sim.Rules.AEROS, advice["aero"])}
						if way.contains("neutral"):
							call_.merge({"gears": "neutral", "aero": "neutral"})
						else:
							call_.merge({"gears": advice["gears"], "aero": advice["aero"]})
						if sim.command(call_):
							runs.pop_front()
					sim.advance(1.0)
				sim.run_to_end()
				places[way] = places.get(way, 0.0) + float(sim.result()["grid"].find("t5_2") + 1) / races
		print("   qualifying, %s: " % ("rain about" if rain > 0.0 else "dry"),
			", ".join(places.keys().map(func(way: String) -> String: return "%s place %.1f" % [way, places[way]])))


static func _far_from(names: Array[String], value: String) -> String:
	return names[0] if value == names[2] else names[2]
