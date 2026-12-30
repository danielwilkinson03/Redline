extends SceneTree
## Runs races for a made-up player, prints a few debriefs, and checks that the places always add up
## and how steady the "what if" answers are when the luck is rolled again.
##   tools/godot.sh --headless --script res://tools/insight/check_debriefs.gd -- [races] [first seed] [what-ifs: 0 or 1]

const Field := preload("res://tests/race/race_field.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var races := int(args[0]) if args.size() > 0 else 20
	var first := int(args[1]) if args.size() > 1 else 1
	var ask := args.size() > 2 and args[2] == "1"
	var ids := Field.track_ids()
	var wrong := 0
	var kinds := {}
	var verdicts := {}
	var opinions := {}
	var ms := 0
	for i in races:
		var setup := Field.setup(first * 1000 + i, ids[i % ids.size()])
		setup["player_team_id"] = "t4"
		var sim := RaceSim.create(setup)
		for index: int in [6, 7]:
			var plan: Dictionary = sim.suggest_plans(sim.cars[index].car_id)[index % 2]
			Field.give_player(setup, index, plan["start_tire"], plan["stops"])
		sim = RaceSim.create(setup)
		while not sim.is_finished():
			sim.advance(20.0)
			if sim.tick % 640 == 0:
				sim.command({"type": "pace", "car_id": sim.cars[6].car_id, "value": ["attack", "steady", "save"][sim.tick / 640 % 3]})
		var result := sim.result()
		var debrief := RaceDebrief.create(setup, result)
		for car_id in debrief.player_cars():
			var sum := 0
			for moment in debrief.moments_of(car_id):
				sum += moment["places"]
				kinds[moment["kind"] + " " + moment["reason"]] = kinds.get(moment["kind"] + " " + moment["reason"], 0) + absi(moment["places"])
			var row: Dictionary = result["classification"].filter(func(r: Dictionary) -> bool: return r["car_id"] == car_id)[0]
			if sum != row["grid"] - row["position"]:
				wrong += 1
				print("does not add up: race %d %s, %d against %d" % [i, car_id, sum, row["grid"] - row["position"]])
		if ask:
			var started := Time.get_ticks_msec()
			var asking := debrief.what_if
			var firsts: Array[Dictionary] = []
			if asking.prepare():
				for q in asking.questions.size():
					asking.put(q, asking.work_out(q))
					firsts.append(asking.details(asking.questions[q]["car_id"], asking.questions[q]["stop"]))
			ms += Time.get_ticks_msec() - started
			for q in firsts.size():
				asking.put(q, asking.work_out(q, 100))
				var again := asking.details(asking.questions[q]["car_id"], asking.questions[q]["stop"])
				var pair: String = " then ".join([firsts[q]["verdict"], again["verdict"]])
				opinions[pair] = opinions.get(pair, 0) + 1
				print("   lap %d %s: %s own %s other %s" % [asking.questions[q]["stops"][asking.questions[q]["stop"]]["lap"], asking.questions[q]["stops"].map(func(x: Dictionary) -> String: return "%d %s" % [x["lap"], x["tire"]]), firsts[q]["title"], firsts[q]["own"], firsts[q]["other"]])
			for question in debrief.what_if.questions:
				var d := debrief.what_if.details(question["car_id"], question["stop"])
				verdicts[d.get("verdict", "none")] = verdicts.get(d.get("verdict", "none"), 0) + 1
			if debrief.what_if.questions.is_empty():
				verdicts["no questions"] = verdicts.get("no questions", 0) + 1
		if i < 2:
			var report := debrief.report()
			print("\n%s | %s" % [report["headline"], report["cars"].map(func(c: Dictionary) -> String: return "%s %d>%d %s" % [c["driver"], c["grid"], c["position"], c["status"]])])
			for m: Dictionary in report["moments"]:
				print("  %+d lap %d  %s. %s %s" % [m["places"], m["lap"], m["title"], m["text"], m["what_if"]])
	print("\n%d races, %d cars whose places do not add up" % [races, wrong])
	print("places by cause: ", kinds)
	if ask:
		print("answers: %s, %.1f s a race" % [verdicts, ms / 1000.0 / races])
		print("a second opinion: ", opinions)
	quit()
