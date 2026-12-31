extends TestCase
## Whole seasons, to see that the rules hold together over a career.


func _average(list: Array) -> float:
	return list.reduce(func(a, b): return a + b, 0.0) / list.size()


func test_a_reloaded_game_carries_on_exactly_the_same() -> void:
	var a := SeasonPlayer.new(3)
	a.w.set_player_team(a.w.teams_in("low")[0].id)
	a.play_season()
	var b := SeasonPlayer.new(3)
	b.w = TeamWorld.from_dict(JSON.parse_string(JSON.stringify(a.w.to_dict(), "", false, true)))
	check_equal(typeof(b.w.team(b.w.player_team_id()).money), TYPE_INT, "money stays whole")
	b.season = a.season
	b.luck.seed = a.luck.seed
	b.luck.state = a.luck.state
	a.play_season()
	b.play_season()
	# JSON may change a rating's last decimal place, so compare what a player would see.
	for id: String in a.w.team_ids():
		check_equal(b.w.team(id).money, a.w.team(id).money, id)
		check_equal(b.w.team(id).cars, a.w.team(id).cars, id)


func test_the_world_stays_healthy_for_twelve_seasons() -> void:
	var p := SeasonPlayer.new(11)
	for year in 12:
		p.play_season()
		check_equal(p.w.validate(), [] as Array[String], "season %d" % year)
	var ranges := {"low": [30, 48, 34, 54], "mid": [48, 64, 50, 70], "top": [66, 84, 68, 88]}
	for id: String in ranges:
		var cars: Array = []
		var drivers: Array = []
		for t: Dictionary in p.w.teams_in(id):
			cars.append(CarRules.overall(t.car))
			for d: Dictionary in p.w.team_drivers(t.id):
				drivers.append(DriverRules.overall(d.skills))
			check(t.money > -TeamBalance.money(0.3, t.tier), "%s is deep in debt" % t.name)
		check_between(_average(cars), ranges[id][0], ranges[id][1], id + " cars")
		check_between(_average(drivers), ranges[id][2], ranges[id][3], id + " drivers")
	check(p.w.state.drivers.size() < 200, "the driver list should not keep growing")
	check(p.w.state.staff.size() < 260, "the staff list should not keep growing")


## Doing nothing should hurt but not kill in one season; good management should do clearly better.
func test_choices_matter() -> void:
	var places := {"idle": [], "managed": []}
	for world_seed in range(21, 27):
		for style: String in places:
			var p := SeasonPlayer.new(world_seed)
			var me: String = p.w.ranked_teams("low")[5]
			p.w.set_player_team(me)
			if style == "managed":
				# Small computer teams play safe, so this one also spends more on its car than they would.
				p.manager = func(w: TeamWorld, _week: int) -> void:
					TeamAI.run_week(w, w.team(me))
					w.set_budget(me, TeamBalance.round_money(DepartmentRules.usual_budget(w.team(me).tier) * 1.1), DepartmentRules.even_split())
			p.play_season()
			check(not p.w.is_broke(me), "%s team went broke in one season" % style)
			var second := p.play_season()
			for id: String in second:
				if me in second[id]:
					places[style].append(second[id].find(me) + 1 - 10 * p.w.state.series[id].tier)
	check(_average(places.managed) < _average(places.idle) - 1.5, "managed %s, idle %s" % [places.managed, places.idle])


## Spending on everything as soon as it's affordable is a mistake that hurts, with warning.
func test_reckless_spending_leads_to_debt() -> void:
	var p := SeasonPlayer.new(31)
	var me: String = p.w.ranked_teams("low")[4]
	p.w.set_player_team(me)
	p.manager = func(w: TeamWorld, _week: int) -> void:
		w.take_loan(me)
		for facility: String in TeamBalance.FACILITIES:
			w.start_building(me, facility)
		w.set_budget(me, DepartmentRules.most_budget(w.team(me).tier), DepartmentRules.even_split())
	var broke := false
	for year in 3:
		p.play_season()
		broke = broke or p.w.is_broke(me) or p.events.any(func(e): return e.type == "debt_warning")
	check(broke, "expected a debt warning")


func test_the_real_teams_and_drivers_play_a_sound_career() -> void:
	var world := {}
	for list: String in ["teams", "drivers", "staff", "sponsors"]:
		world[list] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % list))[list]
	var p := SeasonPlayer.new(5, ["foundry_cup", "meridian_series", "world_title"], world)
	check_equal(p.w.team_ids().size(), 30)
	for id: String in p.w.team_ids():
		for role: String in TeamBalance.STAFF_ROLES:
			check(not p.w.staff_in(id, role).is_empty(), "%s has no %s" % [id, role])
		for entry: Dictionary in p.w.race_entries([id]):
			check_shape("entry", entry)
	for year in 2:
		p.play_season()
		check_equal(p.w.validate(), [] as Array[String])


## A player who presses everything, in any order, can't break the world.
func test_random_choices_never_break_the_rules() -> void:
	for world_seed in [41, 42]:
		var p := SeasonPlayer.new(world_seed)
		var me: String = p.w.ranked_teams("low")[3]
		p.w.set_player_team(me)
		var pick := RandomNumberGenerator.new()
		pick.seed = world_seed
		var any := func(list: Array) -> Variant: return list[pick.randi_range(0, list.size() - 1)]
		p.manager = func(w: TeamWorld, _week: int) -> void:
			if pick.randf() < 0.3:
				w.team(me).money += 3_000_000
			for i in 8:
				var seats: Array = w.team(me).cars.map(func(c): return c.driver_id)
				match pick.randi_range(0, 11):
					0: w.set_budget(me, pick.randi_range(-1, 400) * 1000, {"aero": pick.randi_range(0, 50), "design": 50, "manufacturing": pick.randi_range(0, 50)})
					1: w.answer_dilemma(pick.randi_range(-1, 2))
					2: w.start_building(me, any.call(TeamBalance.FACILITIES))
					3: w.release_driver(me, any.call(seats + w.academy_drivers(me).map(func(d): return d.id)))
					4: w.join_academy(me, any.call(w.state.drivers.keys()))
					5: w.hire_staff(me, any.call(w.state.staff.keys()), pick.randi_range(0, 4))
					6: w.take_loan(me)
					7: w.renew_staff(me, any.call(w.state.staff.keys()), 1)
					8: w.sign_sponsor(me, any.call(w.team(me).sponsor_offers.map(func(o): return o.id) + ["x"]))
					9: w.reject_candidates(me, any.call(TeamBalance.STAFF_ROLES))
					_:
						var offer := {"start": any.call(["now", "next"]), "seasons": pick.randi_range(1, 3),
							"lead": pick.randf() < 0.3, "replaces": any.call(seats)}
						var id: String = any.call(w.state.drivers.keys())
						offer.salary = w.ask_driver(me, id, offer).get("salary", 1)
						w.offer_driver(me, id, offer)
				check(DriverMarket.next_lineup(w, me).size() <= 2, "too many drivers next season")
				check(w.team_drivers(me).size() == 2, "an empty seat")
				check(w.team_drivers(me).filter(func(d): return d.contract.lead).size() < 2, "two number ones")
		for year in 3:
			p.play_season()
			check_equal(p.w.validate(), [] as Array[String], "season %d" % year)
