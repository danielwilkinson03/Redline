extends TeamConnector
## The team's money: where it goes, where it is heading, and the loan.

const LABELS := {
	"driver_wages": "Drivers", "staff_wages": "Staff", "running": "Running the team", "upkeep": "Buildings", "loan": "Loan",
	"race_prizes": "Race prizes", "repairs": "Repairs", "final_prize": "Season prize", "promotion_grant": "Promotion grant",
	"relegation_support": "Relegation support", "owner_help": "Help from the owner", "development": "Departments",
	"dilemmas": "Decisions", "building": "Expanding the base", "sponsors": "Sponsors", "sponsor_bonuses": "Sponsors' goals",
	"payoffs": "Ending contracts", "event_fees": "Special event fees", "event_prizes": "Special event prizes", "transfer_fees": "Driver transfers",
}


func get_data() -> Dictionary:
	var t := team()
	var f := world().money_forecast(t.id)
	var month := world().money_month(t.id)
	var monthly := []
	for key: String in month.lines:
		if month.lines[key] != 0:
			monthly.append({"label": LABELS[key], "amount": month.lines[key]})
	monthly.sort_custom(_biggest_first)
	var season := []
	var total := 0
	for key: String in t.ledger:
		if t.ledger[key] != 0:
			season.append({"label": LABELS.get(key, key.capitalize()), "amount": t.ledger[key]})
			total += t.ledger[key]
	season.sort_custom(_biggest_first)
	var terms := WhatIf.loan(world(), t)
	return {
		"money": t.money, "forecast": f,
		"forecast_note": "Counts regular money, typical race prizes and sponsors' goals. %sThe prize for your final place comes on top." % (
			"" if t.sponsor_offers.is_empty() else "Sponsor spaces you haven't sold are not counted. "),
		"warning": _warning(t), "monthly": monthly, "monthly_total": month.profit,
		"month_note": "The month is settled in %s." % count(month.weeks_left, "week") if month.weeks_left > 0 else "This season's last month is settled.",
		"season": season, "season_total": total,
		"loan": {"owed": t.loan, "weekly": t.loan_weekly if t.loan > 0 else terms.weekly, "amount": terms.amount, "repay": terms.owed, "effect": terms,
			"refusal": MoneyRules.loan_refusal(world(), t)},
	}


## What came in, then what went out.
func _biggest_first(a: Dictionary, b: Dictionary) -> bool:
	if (a.amount > 0) != (b.amount > 0):
		return a.amount > 0
	return absi(a.amount) > absi(b.amount)


func on_action(name: String, _payload: Dictionary) -> bool:
	if name != "take_loan":
		return false
	if not race_running():
		done(world().take_loan(team_id()))
	return true


func _warning(t: Dictionary) -> String:
	var limit := MoneyRules.debt_limit(t)
	if t.money < -limit:
		return "You are past the debt limit of %s. The team folds in %s unless the balance recovers." % [
			Look.money(limit), count(maxi(1, TeamBalance.DEBT_WEEKS - t.debt_weeks), "week")]
	if t.money < 0:
		return "You are in debt. More than %s for %d weeks in a row and the team folds." % [Look.money(limit), TeamBalance.DEBT_WEEKS]
	return ""
