class_name MoneyRules
extends RefCounted
## Paying, earning, borrowing and going broke.


## How often a bold sponsor's target is counted on, in the middle forecast.
const BONUS_ODDS := 0.45


static func book(team: Dictionary, amount: int, category: String) -> void:
	team.money += amount
	team.ledger[category] = team.ledger.get(category, 0) + amount


static func weekly_bills(w: TeamWorld, team: Dictionary) -> Dictionary:
	var weeks := float(w.season_weeks())
	var bills := {"driver_wages": 0, "staff_wages": 0, "running": 0, "upkeep": 0, "loan": 0}
	for d: Dictionary in w.team_drivers(team.id):
		bills.driver_wages += int(round(d.contract.salary / weeks))
	for d: Dictionary in w.academy_drivers(team.id):
		bills.driver_wages += int(round(d.contract.salary / weeks))
	for role: String in TeamBalance.STAFF_ROLES:
		var s := w.staff_in(team.id, role)
		if not s.is_empty():
			bills.staff_wages += int(round(s.salary / weeks))
	bills.running = int(round(TeamBalance.money(TeamBalance.RUNNING_COST, team.tier) / weeks))
	bills.upkeep = int(round(BaseRules.upkeep(team) / weeks))
	if team.loan > 0:
		bills.loan = mini(team.loan, team.loan_weekly)
	return bills


static func pay_week(w: TeamWorld, team: Dictionary) -> void:
	var bills := weekly_bills(w, team)
	for category: String in bills:
		if bills[category] != 0:
			book(team, -bills[category], category)
	team.loan -= bills.loan
	if bills.loan > 0 and team.loan <= 0:
		w.note("loan_repaid", team.id, "%s paid off its loan." % team.name)


## Called after everything else in a week. Counts weeks spent past the debt limit.
static func check_debt(w: TeamWorld, team: Dictionary) -> void:
	var limit := debt_limit(team)
	if team.money >= -limit:
		team.debt_weeks = 0
		return
	if team.id != w.player_team_id():
		# Computer teams have an owner who covers losses, so a series never loses a team.
		book(team, -limit / 2 - team.money, "owner_help")
		team.debt_weeks = 0
		return
	team.debt_weeks += 1
	var left: int = TeamBalance.DEBT_WEEKS - team.debt_weeks
	if left > 0:
		w.note("debt_warning", team.id,
			"The team is past its debt limit. It folds in %d week%s unless the balance recovers." % [left, "" if left == 1 else "s"],
			{"weeks_left": left, "limit": limit})
	elif left == 0:
		w.note("broke", team.id, "%s has run out of money." % team.name)


static func debt_limit(team: Dictionary) -> int:
	return TeamBalance.money(TeamBalance.DEBT_LIMIT, team.tier)


static func is_broke(team: Dictionary) -> bool:
	return team.debt_weeks >= TeamBalance.DEBT_WEEKS


## What a new loan would bring and cost: {amount, owed, weekly}.
static func loan_terms(w: TeamWorld, team: Dictionary) -> Dictionary:
	var amount := TeamBalance.money(TeamBalance.LOAN_SIZE, team.tier)
	var owed := int(round(amount * (1.0 + TeamBalance.LOAN_INTEREST)))
	return {"amount": amount, "owed": owed, "weekly": int(ceil(owed / float(w.season_weeks())))}


static func take_loan(w: TeamWorld, team: Dictionary) -> Dictionary:
	if team.loan > 0:
		return w.refuse("Pay off the current loan first.")
	var terms := loan_terms(w, team)
	team.loan = terms.owed
	team.loan_weekly = terms.weekly
	book(team, terms.amount, "loan")
	return {"ok": true, "amount": terms.amount, "owed": terms.owed, "weekly": terms.weekly}


## What is still to pay this season to finish testing a design. 0 for "".
static func testing_bill(w: TeamWorld, team: Dictionary, design_id: String) -> int:
	if not team.designs.has(design_id):
		return 0
	var test := CarRules.testing(team, team.designs[design_id])
	return test.weekly * mini(test.weeks, maxi(0, w.season_weeks() - w.week()))


## What the balance is likely to be when the season ends, before final prize money.
## Low assumes bold sponsors never pay; high assumes they always do.
static func forecast(w: TeamWorld, team: Dictionary) -> Dictionary:
	var weekly := 0
	var bills := weekly_bills(w, team)
	for amount: int in bills.values():
		weekly += amount
	var weeks_left := maxi(0, w.season_weeks() - w.week())
	var loan_left: int = mini(team.loan, team.loan_weekly * weeks_left)
	var races_left := maxi(0, w.season_races(team.series_id) - int(team.season_races))
	var rank := w.strength_rank(team.id)
	var count := w.teams_in(team.series_id).size()
	var purse := race_purse(w, team) * TeamBalance.position_share(rank, count, 1.6)
	var flat := 0
	var bonus := 0
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		var deal: Dictionary = team.sponsors[slot]
		if not deal.is_empty():
			flat += deal.per_race
			# Season targets pay at the end, so they can't be counted on before then.
			if deal.target.get("kind", "") != "season_position":
				bonus += deal.bonus
	var base: int = team.money - (weekly - bills.loan) * weeks_left - loan_left - testing_bill(w, team, team.testing) + int((purse + flat) * races_left)
	return {
		"weekly_costs": weekly,
		"low": base,
		"expected": base + int(bonus * races_left * BONUS_ODDS),
		"high": base + bonus * races_left,
	}


## Money that can be spent now without the season ending in the red.
static func spare(w: TeamWorld, team: Dictionary) -> int:
	var reserve := TeamBalance.money(TeamBalance.RESERVE, team.tier)
	return mini(team.money, forecast(w, team).expected) - reserve


## Average purse for one team in one race.
static func race_purse(w: TeamWorld, team: Dictionary) -> float:
	return TeamBalance.money(TeamBalance.RACE_PURSE, team.tier) / float(w.season_races(team.series_id))
