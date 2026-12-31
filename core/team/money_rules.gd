class_name MoneyRules
extends RefCounted
## Paying, earning, borrowing and going broke.
##
## Regular money (wages, bills, the departments' budget, sponsors' retainers) builds up every week in
## team.month and moves the balance when the month ends. Everything else moves it straight away.


static func new_team_fields() -> Dictionary:
	return {"month": {}, "last_month": {}}


static func book(team: Dictionary, amount: int, category: String) -> void:
	team.money += amount
	team.ledger[category] = team.ledger.get(category, 0) + amount


## A week's regular money by category. Costs are below zero.
static func weekly(w: TeamWorld, team: Dictionary) -> Dictionary:
	var weeks := float(w.season_weeks())
	var lines := {"sponsors": 0, "driver_wages": 0, "staff_wages": 0}
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		if not team.sponsors[slot].is_empty():
			lines.sponsors += _weekly_share(w, team.sponsors[slot].monthly)
	for d: Dictionary in w.team_drivers(team.id) + w.academy_drivers(team.id):
		lines.driver_wages -= int(round(d.contract.salary / weeks))
	for s: Dictionary in w.state.staff.values():
		if s.team_id == team.id:
			lines.staff_wages -= int(round(s.salary / weeks))
	lines.development = 0 if DepartmentRules.stopped(team) else -_weekly_share(w, team.budget)
	lines.running = -int(round(TeamBalance.money(TeamBalance.RUNNING_COST, team.tier) / weeks))
	lines.upkeep = -int(round(BaseRules.upkeep(team) / weeks))
	lines.loan = -mini(team.loan, team.loan_weekly)
	return lines


static func _weekly_share(w: TeamWorld, monthly: int) -> int:
	return int(round(monthly * TeamBalance.MONTHS / float(w.season_weeks())))


## True if a month closes at the end of this week. The last month always closes with the season.
static func is_month_end(w: TeamWorld, week: int) -> bool:
	for month in range(1, TeamBalance.MONTHS + 1):
		if week == roundi(float(month) * w.season_weeks() / TeamBalance.MONTHS):
			return true
	return false


static func weeks_to_month_end(w: TeamWorld) -> int:
	for week in range(w.week() + 1, w.season_weeks() + 1):
		if is_month_end(w, week):
			return week - w.week()
	return 0


static func pass_week(w: TeamWorld, team: Dictionary) -> void:
	var lines := weekly(w, team)
	for category: String in lines:
		if lines[category] != 0:
			team.month[category] = team.month.get(category, 0) + lines[category]
	team.loan += lines.loan
	if lines.loan < 0 and team.loan <= 0:
		w.note("loan_repaid", team.id, "%s paid off its loan." % team.name)


## Settle what has built up.
static func close_month(w: TeamWorld, team: Dictionary) -> void:
	if team.month.is_empty():
		return
	var total := 0
	for category: String in team.month:
		book(team, team.month[category], category)
		total += team.month[category]
	team.last_month = team.month
	team.month = {}
	w.note("month_end", team.id, "The month's bills and sponsors are settled.", {"profit": total})


## This month's regular money, for the bar at the top of the screens:
## {lines: {category: amount}, income, costs, profit, weeks_left}. Race money comes on top.
static func month(w: TeamWorld, team: Dictionary) -> Dictionary:
	var lines := weekly(w, team)
	var view := {"lines": {}, "income": 0, "costs": 0, "profit": 0, "weeks_left": weeks_to_month_end(w)}
	for category: String in lines:
		var amount := int(round(lines[category] * w.season_weeks() / float(TeamBalance.MONTHS)))
		view.lines[category] = amount
		view["income" if amount > 0 else "costs"] += absi(amount)
		view.profit += amount
	return view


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


## Why the bank won't lend to this team now, or "".
static func loan_refusal(w: TeamWorld, team: Dictionary) -> String:
	if team.loan > 0:
		return "Pay off the current loan first."
	if w.state.season <= int(team.get("no_loan_until", 0)):
		return "After your last team ran out of money, no bank will lend to you before season %d." % (team.no_loan_until + 1)
	return ""


static func take_loan(w: TeamWorld, team: Dictionary) -> Dictionary:
	var refusal := loan_refusal(w, team)
	if refusal != "":
		return w.refuse(refusal)
	var terms := loan_terms(w, team)
	team.loan = terms.owed
	team.loan_weekly = terms.weekly
	book(team, terms.amount, "loan")
	return {"ok": true, "amount": terms.amount, "owed": terms.owed, "weekly": terms.weekly}


## What the balance is likely to be when the season ends, before final prize money.
## Low assumes no sponsor's goal is met; high assumes they all are.
static func forecast(w: TeamWorld, team: Dictionary) -> Dictionary:
	var lines := weekly(w, team)
	var costs := 0
	var regular := 0
	for category: String in lines:
		if category != "loan":
			regular += lines[category]
		costs -= mini(0, lines[category])
	var weeks_left := maxi(0, w.season_weeks() - w.week())
	var loan_left: int = mini(team.loan, team.loan_weekly * weeks_left)
	var races_left := maxi(0, w.season_races(team.series_id) - int(team.season_races))
	var purse := race_purse(w, team) * TeamBalance.position_share(w.strength_rank(team.id), w.teams_in(team.series_id).size(), 1.6)
	var hoped := 0
	var most := 0
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		var worth := SponsorRules.goals_worth(team.sponsors[slot], races_left)
		hoped += worth.expected
		most += worth.high
	var base: int = team.money + regular * weeks_left - loan_left + int(purse * races_left)
	for amount: int in team.month.values():
		base += amount
	return {"weekly_costs": costs, "low": base, "expected": base + hoped, "high": base + most}


## Money that can be spent now without the season ending in the red.
static func spare(w: TeamWorld, team: Dictionary) -> int:
	var reserve := TeamBalance.money(TeamBalance.RESERVE, team.tier)
	return mini(team.money, forecast(w, team).expected) - reserve


## Average purse for one team in one race.
static func race_purse(w: TeamWorld, team: Dictionary) -> float:
	return TeamBalance.money(TeamBalance.RACE_PURSE, team.tier) / float(w.season_races(team.series_id))
