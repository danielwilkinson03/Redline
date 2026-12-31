class_name WhatIf
extends RefCounted
## What a choice would change, worked out before the player commits to it.
## Nothing here changes the world.


## The season-end forecast (see MoneyRules.forecast) after a choice, plus `now`, the balance
## straight after it, and `before`, the expected balance without it. change, all optional and all as the team feels them:
## - cost: paid now
## - season_pay: added to yearly bills, which are paid week by week
## - pay_from: weeks until those bills change, when it isn't straight away
## - monthly, goals: added sponsor income, sure and hoped for. `goals` comes from SponsorRules.goals_worth()
## - budget: the departments' new monthly budget
## - rank: where the team would then stand on paper, which sets the race prizes to expect
static func money(w: TeamWorld, team: Dictionary, change := {}) -> Dictionary:
	var f := MoneyRules.forecast(w, team)
	var weeks_left := maxi(0, w.season_weeks() - w.week())
	var races_left := maxi(0, w.season_races(team.series_id) - int(team.season_races))
	var cost := int(change.get("cost", 0))
	var sure := -cost
	sure -= int(round(float(change.get("season_pay", 0)) / w.season_weeks())) * maxi(0, weeks_left - int(change.get("pay_from", 0)))
	sure += _weeks_of(w, int(change.get("monthly", 0))) * weeks_left
	if change.has("budget") and not DepartmentRules.stopped(team):
		sure += (_weeks_of(w, team.budget) - _weeks_of(w, change.budget)) * weeks_left
	if change.has("rank"):
		var teams := w.teams_in(team.series_id).size()
		var gained := TeamBalance.position_share(change.rank, teams, 1.6) - TeamBalance.position_share(w.strength_rank(team.id), teams, 1.6)
		sure += int(MoneyRules.race_purse(w, team) * gained * races_left)
	var goals: Dictionary = change.get("goals", {"expected": 0, "high": 0})
	return {
		"now": team.money - cost,
		"before": f.expected,
		"low": f.low + sure,
		"expected": f.expected + sure + goals.expected,
		"high": f.high + sure + goals.high,
	}


static func _weeks_of(w: TeamWorld, monthly: int) -> int:
	return int(round(monthly * TeamBalance.MONTHS / float(w.season_weeks())))


## The balance forecast after borrowing.
static func loan(w: TeamWorld, team: Dictionary) -> Dictionary:
	var terms := MoneyRules.loan_terms(w, team)
	var after := money(w, team, {"cost": -terms.amount})
	var repaid := mini(terms.owed, terms.weekly * maxi(0, w.season_weeks() - w.week()))
	if DepartmentRules.stopped(team) and team.money + terms.amount > 0:
		# Out of debt, the departments start work again and have to be paid.
		repaid += _weeks_of(w, team.budget) * maxi(0, w.season_weeks() - w.week())
	for key: String in ["low", "expected", "high"]:
		after[key] -= repaid
	after.merge(terms)
	return after


## Rank in the series on paper if `driver` had this seat.
static func rank_with_driver(w: TeamWorld, team: Dictionary, car_index: int, driver: Dictionary) -> int:
	var other := 1 - car_index
	var car := CarRules.overall(team.car) * 0.55
	var mine := (car + DriverRules.overall(driver.skills) * 0.45 + w.car_rating(team, other)) / 2.0
	var rank := 1
	for t: Dictionary in w.teams_in(team.series_id):
		if t.id != team.id and w.strength(t) > mine:
			rank += 1
	return rank

