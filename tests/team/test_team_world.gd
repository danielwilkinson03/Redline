extends TestCase
## The rules for running a team: one behavior per test.

var p: SeasonPlayer
var w: TeamWorld
var me: String


func before_each() -> void:
	p = SeasonPlayer.new(7)
	w = p.w
	me = w.teams_in("low")[4].id
	w.set_player_team(me)


func _week(week: int) -> Array:
	return w.advance_week({"season": 1, "week": week, "season_weeks": 24, "races_by_series": {"low": 10}})


func _free_driver(max_overall := 45.0, min_age := 22) -> Dictionary:
	for d: Dictionary in w.free_agents():
		if d.age >= min_age and DriverRules.overall(d.skills) < max_overall:
			return d
	return {}


func test_new_world_is_sound_and_repeatable() -> void:
	check_equal(w.validate(), [] as Array[String])
	check_equal(w.team_ids().size(), 30)
	check_equal(JSON.stringify(SeasonPlayer.new(7).w.to_dict()), JSON.stringify(SeasonPlayer.new(7).w.to_dict()))


func test_race_entries_have_the_agreed_shape() -> void:
	var entries := w.race_entries(w.teams_in("low").map(func(t): return t.id))
	check_equal(entries.size(), 20)
	for entry: Dictionary in entries:
		check_shape("entry", entry)
	check_equal(entries.filter(func(e): return e.is_player).size(), 2)


func test_higher_series_are_stronger() -> void:
	var average := func(id: String) -> float:
		var total := 0.0
		for t: Dictionary in w.teams_in(id):
			total += w.strength(t) / 10.0
		return total
	check(average.call("mid") > average.call("low") + 8.0, "mid series should beat low")
	check(average.call("top") > average.call("mid") + 8.0, "top series should beat mid")


func test_a_new_part_is_quicker_but_unproven() -> void:
	var t := w.team(me)
	var before := CarRules.car_ratings(t, 0)
	var money: int = t.money
	var answer := w.start_project(me, "power", true)
	check(answer.ok, "project should start")
	check_equal(t.money, money - answer.cost)
	check(not w.start_project(me, "grip", false).ok, "a small workshop builds one part at a time")
	for i in answer.weeks:
		_week(i + 1)
	var design := CarRules.best_design(t, "power")
	check(design.rating > before.power, "the new part should be better")
	check_equal(CarRules.car_ratings(t, 0), before, "nothing changes until it is fitted")
	w.fit_part(me, 0, design.id)
	var after := CarRules.car_ratings(t, 0)
	check(after.power > before.power and after.reliability < before.reliability, "quicker, less reliable")
	check_equal(CarRules.car_ratings(t, 1), before, "the other car keeps its old part")
	w.test_part(me, design.id)
	for i in 12:
		_week(i + 8)
	check(CarRules.car_ratings(t, 0).reliability > after.reliability, "testing should restore reliability")


func test_racing_proves_parts_on_the_car() -> void:
	var t := w.team(me)
	var design := CarRules.add_design(w, t, "grip", 50.0, 10.0)
	w.fit_part(me, 0, design.id)
	w.on_race_result({"classification": p.race("low")})
	check(design.proven > 10.0, "a race should teach something")


func test_signing_a_free_driver_now() -> void:
	var t := w.team(me)
	var old: String = t.cars[0].driver_id
	var d := _free_driver()
	var offer := {"start": "now", "seasons": 1, "replaces": old}
	var wants := w.ask_driver(me, d.id, offer)
	check(wants.ok, wants.get("reason", ""))
	offer.salary = wants.salary
	var answer := w.offer_driver(me, d.id, offer)
	check(answer.ok and answer.accepted, "meeting the asking price always works")
	check_equal(t.cars[0].driver_id, d.id)
	check_equal(w.driver(old).status, "free")
	check(t.ledger.payoffs < 0, "the old driver is paid off")
	check_equal(w.validate(), [] as Array[String])


func test_low_offers_run_out_of_patience() -> void:
	var d := _free_driver()
	var offer := {"start": "now", "seasons": 1, "replaces": w.team(me).cars[0].driver_id, "salary": 1000}
	for i in 3:
		check(not w.offer_driver(me, d.id, offer).get("accepted", false), "an insulting offer is refused")
	var answer := w.offer_driver(me, d.id, offer)
	check(not answer.ok, "talks should have broken off")


func test_rival_drivers_only_sign_once_the_market_opens() -> void:
	var rival: Dictionary = w.teams_in("low")[0]
	var target: String = rival.cars[0].driver_id
	w.driver(target).contract.seasons_left = 2
	for d: Dictionary in w.team_drivers(me):
		d.contract.seasons_left = 1
	var offer := {"start": "next", "seasons": 2}
	w.state.week = 3
	check(not w.ask_driver(me, target, offer).ok, "too early in the season")
	w.state.week = 14
	var wants := w.ask_driver(me, target, offer)
	check(wants.ok, wants.get("reason", ""))
	check(wants.fee > 0, "breaking a longer contract costs a fee")
	w.team(me).money = 5_000_000
	var before: int = rival.money
	offer.salary = wants.salary
	check(w.offer_driver(me, target, offer).accepted, "should sign")
	check_equal(rival.money, before + wants.fee)
	check_equal(w.driver(target).team_id, rival.id, "stays put until the season ends")


func test_never_more_than_two_seats_next_season() -> void:
	w.state.week = 14
	var mine := w.team_drivers(me)
	mine[0].contract.seasons_left = 3
	mine[1].contract.seasons_left = 3
	var d := _free_driver()
	check(not w.ask_driver(me, d.id, {"start": "next", "seasons": 1}).ok, "both seats are taken")
	mine[0].contract.seasons_left = 1
	d.next = {"team_id": me, "salary": 1, "seasons_left": 1, "lead": false, "stand_in": false}
	var other: Dictionary = w.free_agents().filter(func(f): return f.id != d.id and DriverRules.overall(f.skills) < 45.0)[0]
	w.team(me).money = 9_000_000
	check(not w.offer_driver(me, other.id, {"start": "now", "seasons": 2, "replaces": mine[0].id}).ok,
		"a long deal now would make three drivers next season")


func test_only_one_number_one_driver() -> void:
	var mine := w.team_drivers(me)
	for d: Dictionary in mine:
		d.contract.seasons_left = 1
	var terms := {"start": "next", "seasons": 1, "lead": true}
	var plain := w.ask_driver(me, mine[0].id, {"start": "next", "seasons": 1})
	var wants := w.ask_driver(me, mine[0].id, terms)
	check(wants.salary < plain.salary, "the promise is worth something")
	terms.salary = wants.salary
	check(w.offer_driver(me, mine[0].id, terms).accepted, "should sign")
	check(not w.ask_driver(me, mine[1].id, terms).ok, "can't promise it twice")


func test_trust_moves_with_results_and_orders() -> void:
	var d: Dictionary = w.team_drivers(me)[0]
	var row := {"position": 1, "dnf": false, "orders_against": 0}
	DriverRules.after_race(d, row, 5, false)
	check(d.trust > 50.0, "beating expectations builds trust")
	d.trust = 50.0
	DriverRules.after_race(d, {"position": 5, "dnf": false, "orders_against": 1}, 5, false)
	check(d.trust < 50.0, "being told to give way costs trust")


func test_young_drivers_improve_and_old_ones_fade() -> void:
	var young := DriverRules.create(w, 18, 40.0, 80.0)
	var old := DriverRules.create(w, 37, 60.0, 62.0)
	var before := [DriverRules.overall(young.skills), DriverRules.overall(old.skills)]
	for i in 24:
		_week(i + 1)
	check(DriverRules.overall(young.skills) > before[0] + 3.0, "young driver should improve")
	check(DriverRules.overall(old.skills) < before[1] - 1.0, "old driver should fade")


func test_scouting_range_always_holds_the_truth() -> void:
	for d: Dictionary in w.state.drivers.values():
		var report := w.driver_report(me, d.id)
		check_between(DriverRules.overall(d.potential), report.potential.low, report.potential.high, d.id)


func test_sponsors_pay_by_their_terms() -> void:
	var t := w.team(me)
	var safe: Dictionary = t.sponsor_offers.filter(func(o): return o.slot == "main" and o.kind == "safe")[0]
	var other: Dictionary = t.sponsor_offers.filter(func(o): return o.slot == "main" and o.kind == "bold")[0]
	check(w.sign_sponsor(me, safe.id).ok, "should sign")
	check(not w.sign_sponsor(me, other.id).ok, "one sponsor per space")
	w.on_race_result({"classification": p.race("low")})
	check_equal(t.ledger.sponsors, safe.per_race)
	var finishes := {me: [3, 9], "x": [4]}
	check(SponsorRules.target_met({"kind": "best_finish", "place": 3}, me, finishes), "third is top three")
	check(not SponsorRules.target_met({"kind": "both_finish", "place": 8}, me, finishes), "ninth is not top eight")
	check(SponsorRules.target_met({"kind": "beat_rival", "rival_id": "x"}, me, finishes), "third beats fourth")
	check(not SponsorRules.target_met({"kind": "best_finish", "place": 20}, me, {me: []}), "a retired car hits no target")


func test_buildings_take_money_and_time() -> void:
	var t := w.team(me)
	var answer := w.start_building(me, "academy")
	check(answer.ok, "should start")
	check(not w.start_building(me, "workshop").ok, "one building at a time")
	for i in 5:
		_week(i + 1)
	check_equal(t.base.academy, 1)


func test_academy_driver_can_be_promoted_to_the_car() -> void:
	var youth := DriverRules.rookie(w)
	check(not w.join_academy(me, youth.id).ok, "needs an academy first")
	w.team(me).base.academy = 2
	check(w.join_academy(me, youth.id).ok, "should join")
	check(not w.ask_driver(w.teams_in("low")[0].id, youth.id, {"start": "next"}).ok, "rivals can't take academy drivers")
	var offer := {"start": "now", "seasons": 1, "replaces": w.team(me).cars[1].driver_id}
	offer.salary = w.ask_driver(me, youth.id, offer).salary
	check(w.offer_driver(me, youth.id, offer).accepted, "should sign")
	check_equal(w.driver(youth.id).status, "race")
	check_equal(w.validate(), [] as Array[String])


func test_staff_can_be_hired_and_change_the_numbers() -> void:
	var best := {}
	for s: Dictionary in w.state.staff.values():
		if s.team_id == "" and s.role == "crew_chief" and StaffRules.ask(w, w.team(me), s).ok and (best.is_empty() or s.skill > best.skill):
			best = s
	var answer := w.hire_staff(me, best.id, 2)
	check(answer.ok, answer.get("reason", ""))
	check_near(w.race_entries([me])[0].crew.pit_crew, (best.skill + w.team(me).pit_crew) / 2.0, 0.001)


func test_debt_warns_then_finishes_the_team() -> void:
	w.team(me).money = -2_000_000
	var warnings := 0
	for i in 6:
		check(not w.is_broke(me), "not yet")
		for event: Dictionary in _week(i + 1):
			warnings += int(event.type == "debt_warning")
	check(w.is_broke(me), "six weeks past the limit is the end")
	check_equal(warnings, 5)
	var smaller: String = w.teams_in("low")[9].id
	w.change_player_team(me, smaller)
	check(not w.is_broke(smaller) and not w.is_broke(me), "both teams carry on")
	check(w.team(smaller).money >= TeamBalance.money(TeamBalance.START_MONEY, 1), "a clean start")
	check_equal(w.player_team_id(), smaller)


func test_a_loan_is_repaid_with_interest() -> void:
	var t := w.team(me)
	_week(1)
	var loan := w.take_loan(me)
	check(loan.ok and not w.take_loan(me).ok, "one loan at a time")
	for i in 24:
		_week(i + 2)
	check_equal(t.loan, 0)
	check_equal(t.ledger.loan, loan.amount - loan.owed)


func test_world_files_fill_the_world() -> void:
	var driver := func(id: String, speed: int) -> Dictionary:
		return {"id": id, "first_name": "Test", "last_name": id.to_upper(), "code": "TST", "age": 20, "potential": speed + 10,
			"ratings": {"speed": speed, "tire_care": 40, "racecraft": 40, "wet": 40, "nerve": 40}, "honesty": 70, "contract_seasons": 2}
	var world := {
		"drivers": [driver.call("aa", 45), driver.call("bb", 41), driver.call("cc", 30)],
		"staff": [{"id": "eng", "first_name": "Test", "last_name": "Engineer", "role": "race_engineer", "skill": 44, "trait": "calm_voice"}],
		"sponsors": [{"id": "tea", "name": "Test Tea", "kind": "safe", "min_tier": 1}],
		"teams": [{"id": "paper", "name": "Paper Racing", "short_name": "Paper", "code": "PAP", "series_id": "low",
			"colors": {"primary": "#112233", "secondary": "#445566", "ribbon": "#77aaff"},
			"car": {"power": 40, "grip": 38, "cooling": 35, "reliability": 42}, "driver_ids": ["aa", "bb"],
			"staff_ids": {"race_engineer": "eng", "designer": "", "crew_chief": ""}, "habits": {"early_pit": 0.9}}],
	}
	var made := TeamWorld.create(1, [{"id": "low", "tier": 1, "team_count": 4}], JSON.parse_string(JSON.stringify(world)))
	check_equal(made.validate(), [] as Array[String])
	check_equal(made.team_ids().size(), 4)
	var entry: Dictionary = made.race_entries(["paper"])[0]
	check_shape("entry", entry)
	check_equal(entry.driver.id, "aa")
	check_equal(entry.driver.nerve, 46.0, "a calm engineer steadies the driver")
	check_equal(made.driver("cc").status, "free")
	check_equal(made.team("paper").sponsor_offers[0].name, "Test Tea")


func test_race_money_follows_each_series_calendar() -> void:
	w.advance_week({"season": 1, "week": 1, "season_weeks": 26, "races_by_series": {"low": 8, "mid": 10, "top": 12}})
	var low := MoneyRules.race_purse(w, w.team(me))
	check_near(low * 8.0, TeamBalance.money(TeamBalance.RACE_PURSE, 1), 1.0)
	var top: Dictionary = w.teams_in("top")[0]
	check_near(MoneyRules.race_purse(w, top) * 12.0, TeamBalance.money(TeamBalance.RACE_PURSE, 3), 1.0)


func test_dropping_a_driver_pays_what_they_were_promised() -> void:
	var d: Dictionary = w.team_drivers(me)[0]
	d.contract = {"salary": 100_000, "seasons_left": 3, "lead": false, "stand_in": false}
	check_equal(DriverMarket.severance(w, d), 150_000)
	d.next = {"team_id": me, "salary": 200_000, "seasons_left": 2, "lead": false, "stand_in": false}
	check_equal(DriverMarket.severance(w, d), 250_000, "a renewal is a promise too")
	d.next.team_id = w.teams_in("low")[0].id
	check_equal(DriverMarket.severance(w, d), 50_000, "a rival takes over after this season")
	d.next = {}
	var free := _free_driver()
	var wants := w.ask_driver(me, free.id, {"start": "now", "seasons": 1, "replaces": d.id})
	check_equal(wants.payoff, 150_000, "the cost is shown before signing")


func test_number_one_promise_covers_next_season_too() -> void:
	var mine := w.team_drivers(me)
	mine[0].next = {"team_id": me, "salary": 1000, "seasons_left": 1, "lead": true, "stand_in": false}
	mine[1].contract.seasons_left = 1
	var free := _free_driver()
	var terms := {"start": "now", "seasons": 2, "lead": true, "replaces": mine[1].id}
	check(not w.ask_driver(me, free.id, terms).ok, "next season's number one is promised already")
	terms.seasons = 1
	check(w.ask_driver(me, free.id, terms).ok, "this season is still open")


func test_letting_an_academy_driver_go_cancels_their_seat() -> void:
	var youth := DriverRules.rookie(w)
	w.team(me).base.academy = 1
	w.join_academy(me, youth.id)
	youth.next = {"team_id": me, "salary": 50_000, "seasons_left": 2, "lead": false, "stand_in": false}
	check(w.release_driver(me, youth.id).cost >= 50_000, "the promised seat is paid off")
	check(youth.id not in DriverMarket.next_lineup(w, me), "the seat is free again")


func test_wet_races_teach_wet_driving() -> void:
	var d := DriverRules.create(w, 20, 40.0, 80.0)
	var before: float = d.skills.wet
	DriverRules.after_race(d, {"position": 5}, 5, false)
	check_equal(d.skills.wet, before)
	DriverRules.after_race(d, {"position": 5}, 5, true)
	check(d.skills.wet > before, "wet skill should grow")


func test_forecast_stops_counting_a_loan_once_repaid() -> void:
	var t := w.team(me)
	var before: int = w.money_forecast(me).low
	t.loan = 10_000
	t.loan_weekly = 5_000
	check_equal(w.money_forecast(me).low, before - 10_000)


func test_sponsor_money_fits_the_number_of_races() -> void:
	var t := w.team(me)
	var offer: Dictionary = t.sponsor_offers[0]
	var season: int = offer.per_race * 8
	w.advance_week({"races_by_series": {"low": 16}})
	check_near(offer.per_race * 16.0, season, 16_000.0)


func test_damaged_saves_are_reported_not_crashed_on() -> void:
	var saved := w.to_dict()
	for key: String in saved:
		if key == "rng":
			continue
		var broken := saved.duplicate(true)
		broken.erase(key)
		check(not TeamWorld.from_dict(broken).validate().is_empty(), "missing %s went unnoticed" % key)
	for list: String in ["teams", "drivers", "staff"]:
		var id: String = saved[list].keys()[0]
		for key: String in saved[list][id]:
			if key in ["short_name", "code"]:
				continue
			var broken := saved.duplicate(true)
			broken[list][id][key] = null
			check(not TeamWorld.from_dict(broken).validate().is_empty(), "damaged %s %s went unnoticed" % [list, key])


## Otherwise the two teams coming down win both promotion places back every year.
func test_a_relegated_team_starts_level_with_its_new_rivals() -> void:
	var w := TeamWorld.create(9, [{"id": "low", "tier": 1, "team_count": 4}, {"id": "mid", "tier": 2, "team_count": 4}])
	var standings := {}
	for id: String in ["low", "mid"]:
		standings[id] = w.teams_in(id).map(func(t: Dictionary) -> String: return t.id)
	var down: String = standings.mid[-1]
	var before: Array = w.team_drivers(down).map(func(d: Dictionary) -> String: return d.id)
	var overall_gap := func(d: Dictionary) -> float: return DriverMarket.above_team(w.team(down), DriverRules.overall(d.skills))
	w.on_season_end({"season": 1, "standings": standings, "next_series_of": {down: "low"}})
	for id: String in before:
		check(not w.team_drivers(down).any(func(d: Dictionary) -> bool: return d.id == id and overall_gap.call(d) > TeamBalance.RELEGATION_LEAVE), "left, then came straight back")
	var most := lerpf(TeamBalance.CAR_FLOOR[1], TeamBalance.CAR_CEILING[1], TeamBalance.RELEGATION_PARTS)
	check(CarRules.overall(CarRules.car_ratings(w.team(down), 0)) <= most + 0.01, "kept a car from the higher series")
	check_equal(w.team_drivers(down).size(), 2, "an empty seat")
	for d: Dictionary in w.team_drivers(down):
		check(DriverMarket.above_team(w.team(down), DriverRules.overall(d.skills)) <= 20.0, "kept a driver far above the series")
