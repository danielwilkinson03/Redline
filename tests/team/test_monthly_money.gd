extends TestCase
## Regular money is settled by the month, and sponsors set a goal for every race.

var p: SeasonPlayer
var w: TeamWorld
var me: String
var t: Dictionary


func before_each() -> void:
	p = SeasonPlayer.new(7)
	w = p.w
	me = w.teams_in("low")[4].id
	w.set_player_team(me)
	t = w.team(me)


func _week(week: int, weeks := 26) -> Array:
	return w.advance_week({"season": 1, "week": week, "season_weeks": weeks, "races_by_series": {"low": 8}})


func test_a_season_has_six_months_and_ends_with_one() -> void:
	for weeks: int in [24, 26]:
		w.state.season_weeks = weeks
		var ends := range(1, weeks + 1).filter(func(week: int) -> bool: return MoneyRules.is_month_end(w, week))
		check_equal(ends.size(), 6)
		check_equal(ends[-1], weeks)


func test_the_balance_only_moves_when_the_month_ends() -> void:
	w.state.dilemma_week = 99  # A question left alone can cost money in any week.
	var before: int = t.money
	var promised := w.money_month(me)
	var events := []
	for week in 3:
		_week(week + 1)
		check_equal(t.money, before)
	check(not t.month.is_empty(), "bills are building up")
	events = _week(4)
	check(t.money < before, "the bills are paid")
	check_equal(t.month, {})
	check_equal(t.money - before, t.last_month.values().reduce(func(a: int, b: int) -> int: return a + b))
	check(events.any(func(e: Dictionary) -> bool: return e.type == "month_end" and e.data.profit == t.money - before), "the player hears of it")
	check(promised.profit < 0 and promised.income == 0, "no sponsor yet")


func test_the_monthly_figure_is_a_sixth_of_the_season() -> void:
	for offer: Dictionary in t.sponsor_offers.filter(func(o: Dictionary) -> bool: return o.kind == "safe"):
		w.sign_sponsor(me, offer.id)
	t.money = 9_000_000
	var month := w.money_month(me)
	check_equal(month.income - month.costs, month.profit)
	for week in 26:
		_week(week + 1)
	var regular := 0
	for category: String in month.lines:
		regular += t.ledger.get(category, 0)
	check_near(regular, month.profit * 6, 200.0)


func test_the_forecast_counts_what_is_not_yet_settled() -> void:
	t.budget = 0
	_week(1)
	var early := w.money_forecast(me)
	_week(2)
	var later := w.money_forecast(me)
	check_near(later.low, early.low, 30.0, "a week passing changes nothing by itself")


func test_every_sponsor_sets_a_goal_for_every_race() -> void:
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		w.sign_sponsor(me, t.sponsor_offers.filter(func(o: Dictionary) -> bool: return o.slot == slot)[1].id)
	for race in 6:
		var goals := w.race_goals(me)
		check_equal(goals.size(), 3)
		check_equal(goals[0].slot, "main")
		var kinds := {}
		for slot: String in t.sponsors:
			var goal: Dictionary = t.sponsors[slot].goal
			check(goal.pay > 0 and goal.text != "", "a goal needs words and pay")
			kinds[goal.kind] = true
		check_equal(kinds.size(), 3, "no two ask for the same thing")
		var before: int = t.ledger.get("sponsor_bonuses", 0)
		var hits: int = t.sponsors.values().reduce(func(n: int, d: Dictionary) -> int: return n + d.hits, 0)
		var pays := goals.map(func(g: Dictionary) -> int: return g.pay)
		w.on_race_result({"classification": p.race("low")})
		var met: int = t.sponsors.values().reduce(func(n: int, d: Dictionary) -> int: return n + d.hits, 0) - hits
		check((t.ledger.get("sponsor_bonuses", 0) > before) == (met > 0), "paid when met, and only then")
		check(t.ledger.get("sponsor_bonuses", 0) - before <= pays.reduce(func(a: int, b: int) -> int: return a + b), "never more than agreed")


func test_goals_are_judged_by_their_words() -> void:
	var finishes := {me: [3, 9], "x": [4]}
	var met := func(goal: Dictionary, places := finishes, starts := {}) -> bool: return SponsorRules.goal_met(goal, me, places, starts)
	check(met.call({"kind": "best_finish", "place": 3}), "third is third or higher")
	check(not met.call({"kind": "both_finish", "place": 8}), "ninth is not eighth or higher")
	check(met.call({"kind": "beat_rival", "rival_id": "x"}), "third beats fourth")
	check(met.call({"kind": "beat_rival", "rival_id": "x"}, {me: [12], "x": []}), "a rival who retires is beaten")
	check(not met.call({"kind": "best_finish", "place": 20}, {me: []}), "a retired car meets no goal")
	check(met.call({"kind": "qualify", "place": 5}, {me: []}, {me: 5}), "qualifying counts even if the race goes wrong")
	check(not met.call({"kind": "qualify", "place": 5}), "no qualifying, no reward")


func test_goals_can_be_met_by_every_team() -> void:
	for id: String in ["low", "top"]:
		for team: Dictionary in w.teams_in(id):
			for kind: String in SponsorRules.GOAL_KINDS:
				for difficulty: String in SponsorRules.GOAL_PAY:
					var goal := SponsorRules.make_goal(w, team, kind, difficulty)
					check(goal.get("rival_id", "") != team.id, "a team can't beat itself")
					check(goal.kind == "beat_rival" or goal.place >= (2 if kind == "both_finish" else 1), "%s %s" % [difficulty, kind])


func test_one_sponsor_for_each_space() -> void:
	var main: Array = t.sponsor_offers.filter(func(o: Dictionary) -> bool: return o.slot == "main")
	check(w.sign_sponsor(me, main[0].id).ok, "should sign")
	check(not w.sign_sponsor(me, main[1].id).ok, "the space is sold")


func test_reward_money_fits_the_number_of_races() -> void:
	var offer: Dictionary = t.sponsor_offers[1]
	var season: int = offer.bonus * w.season_races("low")
	w.advance_week({"races_by_series": {"low": 16}})
	check_near(offer.bonus * 16.0, season, 16_000.0)


## Borrowing out of debt also starts the departments' bills again.
func test_the_loan_forecast_counts_departments_starting_again() -> void:
	t.money = -10_000
	w.set_budget(me, DepartmentRules.usual_budget(t.tier), DepartmentRules.even_split())
	var promised := WhatIf.loan(w, t)
	w.take_loan(me)
	check(t.money > 0, "out of debt")
	check_near(w.money_forecast(me).expected, promised.expected, 100.0)
