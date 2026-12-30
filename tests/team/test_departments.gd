extends TestCase
## Three departments, their budget, their engineers and their buildings.

var w: TeamWorld
var me: String
var t: Dictionary


func before_each() -> void:
	w = SeasonPlayer.new(7).w
	me = w.teams_in("low")[4].id
	w.set_player_team(me)
	t = w.team(me)


func _week(week: int) -> Array:
	return w.advance_week({"season": 1, "week": week, "season_weeks": 24, "races_by_series": {"low": 10}})


func _only(department: String) -> Dictionary:
	var split := {"aero": 0, "design": 0, "manufacturing": 0}
	split[department] = 100
	return split


func test_each_department_improves_its_own_part_of_the_car() -> void:
	t.money = 9_000_000
	for department: String in TeamBalance.DEPARTMENTS:
		check(w.set_budget(me, 300_000, _only(department)).ok, "the budget should be set")
		var before: Dictionary = t.car.duplicate()
		_week(1)
		for area: String in TeamBalance.AREAS:
			var its_own: bool = area in TeamBalance.DEPARTMENT_AREAS[department]
			check((t.car[area] > before[area]) == its_own, "%s: %s" % [department, area])


func test_the_outlook_is_what_happens() -> void:
	t.money = 9_000_000
	w.set_budget(me, 200_000, {"aero": 50, "design": 30, "manufacturing": 20})
	var outlook := w.budget_outlook(me, t.budget, t.split)
	check_equal(outlook.aero.spend, 100_000)
	var before: Dictionary = t.car.duplicate()
	for week in 4:
		_week(week + 1)
	for department: String in outlook:
		for area: String in outlook[department].gains:
			var gained: float = t.car[area] - before[area]
			check_between(gained, outlook[department].gains[area] * 0.55, outlook[department].gains[area] * 1.45, area)
	check_equal(t.ledger.development, -200_000, "a month costs a month's budget")


func test_more_money_helps_less_and_less() -> void:
	var one: float = DepartmentRules.weekly_gains(w, t, "aero", 50_000).grip
	var two: float = DepartmentRules.weekly_gains(w, t, "aero", 100_000).grip
	var three: float = DepartmentRules.weekly_gains(w, t, "aero", 150_000).grip
	check(one > 0.0 and two > one and three > two, "more should always help")
	check(two - one < one and three - two < two - one, "but by less each time")
	check_equal(DepartmentRules.weekly_gains(w, t, "aero", 0.0).grip, 0.0)


func test_what_each_score_and_the_building_do() -> void:
	var plain := {"leadership": 40.0, "technical": 40.0}
	var leader := {"leadership": 70.0, "technical": 40.0}
	var technician := {"leadership": 40.0, "technical": 70.0}
	var gain := func(money: float, person: Dictionary, level := 0) -> float: return DepartmentRules.weekly_gains(w, t, "aero", money, person, level).grip
	check(gain.call(30_000.0, technician) > gain.call(30_000.0, leader), "on little money, technical skill wins")
	check(gain.call(30_000.0, leader) > gain.call(30_000.0, plain), "leadership always helps a little")
	var rich: float = gain.call(200_000.0, leader) / gain.call(200_000.0, plain)
	check(rich > gain.call(30_000.0, leader) / gain.call(30_000.0, plain) + 0.05, "leadership matters most with a big budget")
	check(gain.call(50_000.0, plain, 3) > gain.call(50_000.0, plain, 0), "a bigger building helps")


func test_a_budget_has_to_make_sense() -> void:
	check(not w.set_budget(me, -1, DepartmentRules.even_split()).ok, "below nothing")
	check(not w.set_budget(me, DepartmentRules.most_budget(1) + 1, DepartmentRules.even_split()).ok, "past the most")
	check(not w.set_budget(me, 1000, {"aero": 50, "design": 50, "manufacturing": 50}).ok, "too much")
	check(not w.set_budget(me, 1000, {"aero": 50, "design": 50}).ok, "a department left out")
	check(not w.set_budget(me, 1000, {"aero": 150, "design": -50, "manufacturing": 0}).ok, "less than nothing")
	check(w.to_do(me).any(func(j: Dictionary) -> bool: return j.type == "budget"), "nothing decided yet")
	check(w.set_budget(me, 0, DepartmentRules.even_split()).ok, "nothing at all is a choice")
	check(not w.to_do(me).any(func(j: Dictionary) -> bool: return j.type == "budget"), "decided")


func test_work_stops_without_money() -> void:
	w.set_budget(me, 200_000, DepartmentRules.even_split())
	t.money = -1
	var before: Dictionary = t.car.duplicate()
	_week(1)
	check_equal(t.car, before)
	check(not t.month.has("development"), "work that stopped is not paid for")


func test_engineers_have_two_scores() -> void:
	for s: Dictionary in w.state.staff.values():
		if s.role in TeamBalance.DEPARTMENTS:
			check_near(s.skill, (s.leadership + s.technical) / 2.0, 0.001, s.name)


func test_the_player_hires_from_a_short_list() -> void:
	t.money = 9_000_000
	var list := w.candidates(me, "design")
	check_between(list.size(), 1, TeamBalance.SHORTLIST)
	var other: Dictionary = w.state.staff.values().filter(func(s: Dictionary) -> bool:
		return s.team_id == "" and s.role == "design" and s not in list)[0]
	check(not w.hire_staff(me, other.id, 1).ok, "not on the list")
	check(w.reject_candidates(me, "design").ok, "should be turned down")
	check(w.candidates(me, "design").is_empty(), "the list is gone")
	check(not w.reject_candidates(me, "design").ok, "nobody left to turn down")
	check(not w.candidates(me, "aero").is_empty(), "other lists stay")
	for week in 4:
		_week(week + 1)
	list = w.candidates(me, "design")
	check(not list.is_empty(), "a new month brings a new list")
	check(w.hire_staff(me, list[0].id, 2).ok, "should be hired")
	check_equal(w.staff_in(me, "design").id, list[0].id)


func test_an_old_season_leaves_rivals_closer() -> void:
	t.car.power = 50.0
	w.on_season_end({"standings": {}, "next_rules": {"car_effects": {"power": 0.9}}})
	check_near(t.car.power, lerpf(50.0, TeamBalance.CAR_FLOOR[1], TeamBalance.SEASON_CATCH_UP) * 0.9, 0.001)


func test_scores_for_the_home_screen() -> void:
	var scores := w.scores(me)
	for key: String in ["drivers", "young_drivers", "engineers", "car", "headquarters"]:
		check_between(scores[key], 0.0, 100.0, key)
	check_equal(scores.young_drivers, 0.0, "no academy, nobody in it")
	t.base.academy = 5
	w.join_academy(me, DriverRules.rookie(w).id)
	var after := w.scores(me)
	check(after.young_drivers > 0.0 and after.headquarters > scores.headquarters, "both should rise")
