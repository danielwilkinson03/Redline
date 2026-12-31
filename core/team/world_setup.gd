class_name WorldSetup
extends RefCounted
## Builds the starting teams and people, from the files in data/ or made up.


static func fill(w: TeamWorld, series: Array, world: Dictionary) -> void:
	for s: Dictionary in world.get("sponsors", []):
		w.state.sponsor_book.append({"id": s.id, "name": s.name, "kind": s.kind, "min_tier": int(s.get("min_tier", 1))})
	for given: Dictionary in world.get("drivers", []):
		_given_driver(w, given)
	for given: Dictionary in world.get("staff", []):
		_given_staff(w, given)
	var given_teams: Array = world.get("teams", [])
	for i in series.size():
		var entry: Dictionary = series[i]
		var mine := given_teams.filter(func(t): return t.series_id == entry.id)
		for given: Dictionary in mine:
			_given_team(w, given)
		var count := int(entry.get("team_count", mine.size()))
		for n in range(mine.size(), count):
			_made_up_team(w, entry.id, (float(n) / count + i * 0.03))
	if world.get("drivers", []).is_empty():
		DriverRules.refill_market(w)
		# A few experienced drivers looking for work, so the first market isn't only teenagers.
		for tier: int in [1, 2, 3]:
			for i in 3:
				var skill := w.rng.randfn(TeamBalance.DRIVER_MEAN[tier] - 3.0, 4.0)
				DriverRules.create(w, w.rng.randi_range(22, 33), skill, skill + w.rng.randf_range(0.0, 8.0))
	StaffRules.refill_market(w)
	for person: Dictionary in w.state.drivers.values() + w.state.staff.values():
		person.erase("start_seasons")


static func _blank_team(w: TeamWorld, id: String, name: String, series_id: String) -> Dictionary:
	var tier: int = w.state.series[series_id].tier
	var team := {
		"id": id, "name": name, "short_name": name, "code": TeamNames.code(name), "series_id": series_id, "tier": tier,
		"colors": {}, "habits": {}, "money": 0, "ledger": {}, "last_ledger": {}, "popularity": 50.0,
		"base": {}, "building": {}, "cars": [], "car": {},
		"sponsors": {"main": {}, "side_a": {}, "side_b": {}}, "sponsor_offers": [],
		"pit_crew": TeamBalance.STAFF_MEAN[tier], "loan": 0, "loan_weekly": 0, "debt_weeks": 0, "season_races": 0,
	}
	team.merge(RivalRules.new_team_fields())
	team.merge(DepartmentRules.new_team_fields(tier))
	team.merge(MoneyRules.new_team_fields())
	for facility: String in TeamBalance.FACILITIES:
		team.base[facility] = TeamBalance.START_FACILITY[tier]
	team.money = TeamBalance.money(TeamBalance.START_MONEY, tier)
	w.state.teams[id] = team
	return team


static func _build_cars(w: TeamWorld, team: Dictionary, ratings: Dictionary, driver_ids: Array) -> void:
	for area: String in TeamBalance.AREAS:
		team.car[area] = float(ratings[area])
	for i in 2:
		team.cars.append({"car_id": "%s_%d" % [team.id, i + 1], "driver_id": ""})
	for i in 2:
		var d: Dictionary = w.state.drivers[driver_ids[i]]
		var pay := DriverMarket.market_pay(DriverRules.overall(d.skills), d.age, DriverRules.overall(d.potential))
		var seasons: int = d.get("start_seasons", w.rng.randi_range(1, 3))
		d.erase("start_seasons")
		DriverMarket.join(w, team, i, d, {"salary": pay, "seasons_left": seasons, "lead": false, "stand_in": false})


static func _employ(w: TeamWorld, team: Dictionary, s: Dictionary) -> void:
	s.team_id = team.id
	s.salary = StaffRules.market_pay(s.skill, s.role)
	s.seasons_left = s.get("start_seasons", w.rng.randi_range(1, 3))
	s.erase("start_seasons")


static func _made_up_team(w: TeamWorld, series_id: String, hue: float) -> void:
	var team := _blank_team(w, w.new_id("t"), TeamNames.team(w.state.names, w.rng), series_id)
	var tier: int = team.tier
	team.colors = {
		"primary": "#" + Color.from_hsv(fmod(hue, 1.0), 0.7, 0.5).to_html(false),
		"secondary": "#" + Color.from_hsv(fmod(hue + 0.5, 1.0), 0.3, 0.9).to_html(false),
		"ribbon": "#" + Color.from_hsv(fmod(hue, 1.0), 0.75, 1.0).to_html(false),
	}
	for habit: String in ["early_pit", "rain_gamble", "aggression", "team_orders", "adapts"]:
		team.habits[habit] = w.rng.randf()
	var ratings := {}
	var level := w.rng.randfn(0.0, 3.0)
	var middle := lerpf(TeamBalance.CAR_FLOOR[tier], TeamBalance.CAR_CEILING[tier], 0.45)
	for area: String in TeamBalance.AREAS:
		ratings[area] = clampf(middle + level + w.rng.randfn(0.0, 3.0), 5.0, 97.0)
	var ids: Array = []
	for i in 2:
		var skill := TeamBalance.DRIVER_MEAN[tier] + w.rng.randfn(0.0, 5.0)
		var age := w.rng.randi_range(19, 34)
		var room := maxf(0.0, w.rng.randfn((29 - age) * 2.0, 5.0))
		ids.append(DriverRules.create(w, age, skill, minf(97.0, skill + room)).id)
	_build_cars(w, team, ratings, ids)
	for role: String in ["race_engineer", "crew_chief"]:
		_employ(w, team, StaffRules.create(w, role, w.rng.randfn(TeamBalance.STAFF_MEAN[tier], 6.0)))
	fill_departments(w, team)


## Finds someone for each department that has nobody in charge.
static func fill_departments(w: TeamWorld, team: Dictionary) -> void:
	for role: String in TeamBalance.DEPARTMENTS:
		if w.staff_in(team.id, role).is_empty():
			_employ(w, team, StaffRules.create(w, role, w.rng.randfn(TeamBalance.STAFF_MEAN[team.tier], 6.0)))


# Pay and starting money come from TeamBalance, not the data files, so money is balanced in one place.

static func _given_driver(w: TeamWorld, given: Dictionary) -> void:
	var skills := {}
	var limits := {}
	var room := maxf(0.0, float(given.potential) - float(given.ratings.speed))
	for key: String in TeamBalance.SKILLS:
		skills[key] = float(given.ratings[key])
		limits[key] = minf(99.0, skills[key] + room * (1.0 if key == "speed" else w.rng.randf_range(0.6, 1.1)))
	var name := "%s %s" % [given.first_name, given.last_name]
	w.state.names[name] = true
	DriverRules.add(w, {
		"id": given.id, "name": name, "code": given.code, "age": int(given.age), "skills": skills,
		"potential": limits, "honesty": float(given.get("honesty", 60.0)),
		"start_seasons": clampi(int(given.get("contract_seasons", 1)), 1, 3),
	})


static func _given_staff(w: TeamWorld, given: Dictionary) -> void:
	var name := "%s %s" % [given.first_name, given.last_name]
	w.state.names[name] = true
	w.state.staff[given.id] = {
		"id": given.id, "name": name, "role": given.role, "skill": float(given.skill),
		"team_id": "", "salary": 0, "seasons_left": 0, "trait": given.get("trait", ""),
		"start_seasons": clampi(int(given.get("contract_seasons", 1)), 1, 3),
	}
	if given.role == "designer":
		TeamMigration.to_department(w.state.staff[given.id])


static func _given_team(w: TeamWorld, given: Dictionary) -> void:
	var team := _blank_team(w, given.id, given.name, given.series_id)
	w.state.names[given.name] = true
	team.short_name = given.get("short_name", given.name)
	team.code = given.get("code", team.code)
	team.colors = given.colors.duplicate()
	for habit: String in ["early_pit", "rain_gamble", "aggression", "team_orders", "adapts"]:
		team.habits[habit] = float(given.habits.get(habit, 0.5))
	team.pit_crew = float(given.get("pit_crew", team.pit_crew))
	_build_cars(w, team, given.car, given.driver_ids)
	for staff_id: String in given.staff_ids.values():
		if w.state.staff.has(staff_id):
			_employ(w, team, w.state.staff[staff_id])
	fill_departments(w, team)
