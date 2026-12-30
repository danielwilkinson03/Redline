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
			cars.append(CarRules.overall(CarRules.car_ratings(t, 0)))
			for d: Dictionary in p.w.team_drivers(t.id):
				drivers.append(DriverRules.overall(d.skills))
			check(t.money > -TeamBalance.money(0.3, t.tier), "%s is deep in debt" % t.name)
		check_between(_average(cars), ranges[id][0], ranges[id][1], id + " cars")
		check_between(_average(drivers), ranges[id][2], ranges[id][3], id + " drivers")
	check(p.w.state.drivers.size() < 200, "the driver list should not keep growing")
	check(p.w.state.staff.size() < 200, "the staff list should not keep growing")


## Doing nothing should hurt but not kill in one season; good management should do clearly better.
func test_choices_matter() -> void:
	var places := {"idle": [], "managed": []}
	for world_seed in [21, 22, 23]:
		for style: String in places:
			var p := SeasonPlayer.new(world_seed)
			var me: String = p.w.ranked_teams("low")[5]
			p.w.set_player_team(me)
			if style == "managed":
				p.manager = func(w: TeamWorld, _week: int) -> void: TeamAI.run_week(w, w.team(me))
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
		for area: String in TeamBalance.AREAS:
			w.start_project(me, area, true)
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
